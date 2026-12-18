extends SceneTree

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var wallet := root.get_node("WalletAdapter")
	wallet.refresh()
	while wallet.busy:
		await wallet.state_changed
	print("WALLET_STATUS=", wallet.status)
	print("BALANCE=", wallet.balance_text())
	var safe: bool = wallet.status in ["offline", "unconfigured"] and wallet.balance_zat == -1 and wallet.balance_text() == "Недоступен"
	quit(0 if safe else 1)
