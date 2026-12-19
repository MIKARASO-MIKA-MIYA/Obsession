extends Node2D


func _draw() -> void:
	# Coordinates use the original workroom plate (1600 x 900).
	draw_set_transform(Vector2.ZERO, 0, Vector2(0.8, 0.8))
	draw_rect(Rect2(848, 343, 186, 103), Color("333c3f"))
	draw_line(Vector2(861, 358), Vector2(1021, 358), Color("899d94"), 2, true)
	for y in [369, 378, 387]:
		draw_line(Vector2(878, y), Vector2(942, y), Color("647570"), 2, true)
	draw_colored_polygon(PackedVector2Array([Vector2(728, 505), Vector2(795, 500),
		Vector2(818, 521), Vector2(742, 529)]), Color("3c3a3b"))
	draw_line(Vector2(749, 516), Vector2(788, 508), Color("94867a"), 2, true)
	for leg in [499, 560]:
		draw_line(Vector2(530, 502), Vector2(leg, 741), Color("685447"), 6, true)
	draw_line(Vector2(502, 606), Vector2(554, 606), Color("816954"), 6, true)
	draw_rect(Rect2(489, 500, 82, 101), Color("b6a593"))
	draw_rect(Rect2(496, 507, 68, 87), Color("c7b6a0"))
	draw_polyline(PackedVector2Array([Vector2(502, 575), Vector2(522, 541), Vector2(540, 557),
		Vector2(553, 533), Vector2(562, 568)]), Color("807c74"), 3, true)
	for index in 2:
		var offset := Vector2(820 + index * 127, 196 + index * 15)
		draw_rect(Rect2(offset, Vector2(105, 86)), Color("7d6b5b"))
		draw_rect(Rect2(offset + Vector2(4, 4), Vector2(97, 78)), Color("c6b397"))
		draw_polyline(PackedVector2Array([offset + Vector2(12, 64), offset + Vector2(43, 23),
			offset + Vector2(61, 44), offset + Vector2(89, 29)]), Color("726f6b"), 3, true)
	for index in 3:
		draw_circle(Vector2(625 + index * 15, 483), 6, [Color("805b50"), Color("727e80"), Color("b39b72")][index])


var finished_art: Control
var seated: Sprite2D


func _ready() -> void:
	seated = Sprite2D.new()
	seated.texture = preload("res://assets/art/player/hero_idle.png")
	seated.region_enabled = true
	var size := seated.texture.get_size()
	seated.region_rect = Rect2(0, 0, size.x, size.y * 0.54)
	seated.scale = Vector2(0.64, 0.64)
	seated.position = Vector2(720, 366)
	seated.hide()
	add_child(seated)


func set_seated(value: bool) -> void:
	seated.visible = value


func refresh_picture() -> void:
	if is_instance_valid(finished_art):
		remove_child(finished_art)
		finished_art.queue_free()
		finished_art = null
	var catalog = preload("res://scripts/artist/catalog.gd")
	var latest := ""
	var completed_at := -1.0
	for id in catalog.ORDERS:
		var order := GameState.artist_order(id)
		if order.status in ["COMPLETED", "SUBMITTED", "APPROVED", "PAYMENT_PENDING", "PAID"]:
			var stamp := float(order.get("completed_at", 0))
			if completed_at <= stamp:
				completed_at = stamp
				latest = id
	if not latest.is_empty():
		finished_art = preload("res://scripts/artist/canvas.gd").new()
		add_child(finished_art)
		finished_art.position = Vector2(397, 407)
		finished_art.size = Vector2(55, 68)
		finished_art.configure(latest, {}, true)
