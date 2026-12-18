extends Node

signal state_changed

const SCALE := 100000000
const METHODS := ["getblockchaininfo", "getbalance"]

var status := "unconfigured"
var detail := "Укажите путь к локальному RPC cookie."
var height := -1
var balance_zat := -1
var busy := false
var last_verified := ""
var _http: HTTPRequest
var _endpoint := ""
var _authorization := ""


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 6.0
	_http.max_redirects = 0
	_http.body_size_limit = 1048576
	add_child(_http)


func refresh() -> void:
	if busy:
		return
	busy = true
	balance_zat = -1
	height = -1
	last_verified = ""
	var cookie_path := OS.get_environment("ZCASH_RPC_COOKIE_FILE")
	var port := OS.get_environment("ZCASH_RPC_PORT")
	if port.is_empty():
		port = "18232"
	if cookie_path.is_empty():
		_finish("unconfigured", "Локальный кошелёк не настроен.")
		return
	if not port.is_valid_int() or int(port) < 1 or int(port) > 65535:
		_finish("error", "Некорректный локальный RPC порт.")
		return
	if not FileAccess.file_exists(cookie_path):
		_finish("offline", "RPC cookie недоступен. Проверьте запуск zecd.")
		return
	var cookie := FileAccess.get_file_as_string(cookie_path).strip_edges()
	if cookie.is_empty() or not ":" in cookie:
		_finish("offline", "RPC cookie недоступен или некорректен.")
		return
	_endpoint = "http://127.0.0.1:" + str(int(port))
	_authorization = "Authorization: Basic " + Marshalls.utf8_to_base64(cookie)
	cookie = ""
	status = "connecting"
	detail = "Проверяем локальный zecd…"
	state_changed.emit()
	var chain_response: Dictionary = await _rpc("getblockchaininfo")
	if not chain_response.ok:
		_finish("offline", str(chain_response.error))
		return
	var chain = chain_response.value
	if not chain is Dictionary:
		_finish("error", "Некорректный ответ сети.")
		return
	if str(chain.get("chain", "")) != "test":
		_finish("wrong_network", "Разрешена только Zcash Testnet.")
		return
	height = int(chain.get("blocks", -1))
	if height < 0:
		_finish("error", "Не удалось определить высоту сети.")
		return
	if bool(chain.get("initialblockdownload", false)) or int(chain.get("headers", height)) > height:
		_finish("syncing", "Кошелёк синхронизируется. Баланс пока недоступен.")
		return
	var balance_response: Dictionary = await _rpc("getbalance")
	if not balance_response.ok:
		_finish("error", str(balance_response.error))
		return
	var value = balance_response.value
	if not (value is int or value is float) or not is_finite(float(value)) or float(value) < 0:
		_finish("error", "Некорректный ответ о балансе.")
		return
	balance_zat = roundi(float(value) * SCALE)
	last_verified = Time.get_datetime_string_from_system()
	_finish("ready", "Подключено к Zcash Testnet. Баланс получен из zecd.")


func _rpc(method: String) -> Dictionary:
	if method not in METHODS:
		return {"ok": false, "error": "RPC метод запрещён."}
	var payload := JSON.stringify({"jsonrpc": "1.0", "id": "zbw-read", "method": method, "params": []})
	var error := _http.request(_endpoint, PackedStringArray(["Content-Type: application/json", _authorization]), HTTPClient.METHOD_POST, payload)
	if error != OK:
		return {"ok": false, "error": "Не удалось открыть локальное соединение."}
	var response: Array = await _http.request_completed
	if response[0] != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "error": "Локальный zecd недоступен или истёк тайм-аут."}
	if response[1] != 200:
		return {"ok": false, "error": "RPC вернул HTTP %s. Проверьте доступ и состояние zecd." % response[1]}
	var parsed = JSON.parse_string(response[3].get_string_from_utf8())
	if not parsed is Dictionary or parsed.get("error") != null or not parsed.has("result"):
		return {"ok": false, "error": "RPC вернул ошибку."}
	return {"ok": true, "value": parsed.result}


func _finish(next_status: String, message: String) -> void:
	status = next_status
	detail = message
	busy = false
	_authorization = ""
	state_changed.emit()


func balance_text() -> String:
	if status != "ready" or balance_zat < 0:
		return "Недоступен"
	return "%d.%08d TAZ" % [floori(float(balance_zat) / SCALE), balance_zat % SCALE]
