extends RefCounted

const SCALE := 100_000_000
const MAX_AMOUNT_ZAT := 21_000_000 * SCALE
const SHIELDED_POOLS := ["orchard", "ironwood", "sapling", "sprout"]


static func whole(value: Variant, minimum: int, maximum: int) -> bool:
	return (value is int or value is float) and is_finite(value) \
		and value >= minimum and value <= maximum and value == floor(value)


static func amount_zat(value: Variant) -> int:
	if not (value is int or value is float) or not is_finite(value) \
			or value < 0 or value > 21_000_000:
		return -1
	var amount := roundi(float(value) * SCALE)
	# The canonical decimal amount must round-trip through Godot's JSON number.
	return amount if float(amount) / SCALE == float(value) else -1


static func hex_string(value: Variant, length: int) -> bool:
	return value is String and value.length() == length and value.is_valid_hex_number(false) \
		and not value.begins_with("+") and not value.begins_with("-")


static func test_address(value: Variant) -> bool:
	return value is String and value.length() >= 20 and value.length() <= 512 \
		and value == value.to_lower() and value.is_valid_identifier() \
		and not "_" in value and value.begins_with("utest1")


static func output(entry: Dictionary) -> Dictionary:
	var amount := amount_zat(entry.get("amount"))
	var pool: Variant = entry.get("pool")
	var address: Variant = entry.get("address")
	if amount <= 0 or not pool is String or pool not in SHIELDED_POOLS + ["transparent"] \
			or not address is String or address.is_empty() or address.length() > 512 \
			or not whole(entry.get("vout"), 0, 0xffffffff):
		return {}
	var memo: Variant = entry.get("memo", "")
	var memo_text: Variant = entry.get("memoStr", "")
	if not memo is String or memo.length() > 1024 or memo.length() % 2 != 0 \
			or (not memo.is_empty() and not hex_string(memo, memo.length())) \
			or not memo_text is String or memo_text.to_utf8_buffer().size() > 512:
		return {}
	return {"address": address, "amount_zat": amount, "pool": pool, "shielded": pool in SHIELDED_POOLS,
		"vout": int(entry.vout), "memo_hex": memo, "memo_text": memo_text}
