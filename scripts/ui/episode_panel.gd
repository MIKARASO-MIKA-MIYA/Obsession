extends Control

signal menu_requested
signal resume_artist_requested

var resume_artist: Button
var resume_note: Label
var work_summary: Label
var ending: Label

func _ready() -> void:
	UiStyle.full_rect(self)
	var dimmer := UiStyle.screen_dimmer(0.88)
	add_child(dimmer)
	UiStyle.full_rect(dimmer)
	var center := CenterContainer.new()
	add_child(center)
	UiStyle.full_rect(center)
	var panel := UiStyle.panel()
	panel.custom_minimum_size.x = 490
	center.add_child(panel)
	var box := UiStyle.vbox(16)
	panel.add_child(UiStyle.margin(box))
	box.add_child(UiStyle.label(StoryContent.text("Эпизод завершён"), 32))
	ending = UiStyle.wrapped_label("", 22)
	box.add_child(ending)
	work_summary = UiStyle.wrapped_label("", 16, UiStyle.TEAL)
	box.add_child(work_summary)
	resume_note = UiStyle.wrapped_label("", 15)
	box.add_child(resume_note)
	resume_artist = UiStyle.button(StoryContent.text("Вернуться к заказу"))
	resume_artist.name = "EpisodeResumeArtist"
	resume_artist.pressed.connect(func(): resume_artist_requested.emit())
	box.add_child(resume_artist)
	var menu := UiStyle.button(StoryContent.text("В главное меню"), true)
	menu.name = "EpisodeMenuButton"
	menu.pressed.connect(func(): menu_requested.emit())
	box.add_child(menu)
	hide()


func show_episode(hint: String) -> void:
	var approved := 0
	var paid := 0
	for order in GameState.artist_orders.values():
		if order.status in ["APPROVED", "PAYMENT_PENDING", "PAID"]:
			approved += 1
		if order.status == "PAID":
			paid += 1
	if paid > 0:
		ending.text = StoryContent.text("Тестовая выплата подтверждена. Вчера я думал, что всё закончилось, а сегодня снова рисовал, и мою работу приняли. Надо только помнить, зачем я вообще взялся за кисть.")
	elif approved > 0:
		ending.text = StoryContent.text("Работу приняли. Оплата ещё не подтверждена, но я хотя бы знаю, что могу начать заново. Завтра снова придётся думать об аренде. Надеюсь, останется время рисовать и для себя.")
	else:
		ending.text = StoryContent.text("Сегодня работу так и не приняли. Счёт остался у двери, а в кабинете всё ещё горит экран. Может, завтра получится лучше. Главное — не бросать кисть.")
	work_summary.visible = not GameState.artist_orders.is_empty()
	work_summary.text = StoryContent.text("Мастерская · принято работ %d · подтверждено выплат %d\nTAZ предназначены для Testnet. Аренда остаётся отдельным вопросом.") % [approved, paid]
	resume_note.text = hint
	resume_note.visible = not hint.is_empty()
	resume_artist.visible = not hint.is_empty()
	show()


func show_save_error() -> void:
	resume_note.text = StoryContent.text("Ход игры не сохранён. Повторите или вернитесь в меню.")
	resume_note.show()
