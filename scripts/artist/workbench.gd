extends Node2D

const RoomPlate = preload("res://assets/art/redesign/workroom.png")
const Catalog = preload("res://scripts/artist/catalog.gd")
const Painter = preload("res://scripts/artist/canvas.gd")
const Poses = preload("res://scripts/art/redesign_poses.gd")
const SCALE := 720.0 / 941.0
const SEAT_FLOOR := Vector2(949, 800) * SCALE

var finished_art: Control
var seated: Sprite2D
var chair_back: Polygon2D
var seat_tween: Tween
var dust_time := 0.0


func _ready() -> void:
	seated = Sprite2D.new()
	Poses.action_pose(seated, Poses.SEATED)
	seated.scale = Vector2.ONE * 0.77
	seated.hide()
	add_child(seated)
	# Re-project only the wicker back in front of the seated actor.
	chair_back = Polygon2D.new()
	var silhouette := PackedVector2Array([Vector2(840, 584), Vector2(852, 551), Vector2(889, 533),
		Vector2(945, 525), Vector2(988, 533), Vector2(1020, 552), Vector2(1035, 580),
		Vector2(1022, 630), Vector2(992, 671), Vector2(881, 665), Vector2(857, 632)])
	chair_back.polygon = silhouette
	chair_back.uv = silhouette
	chair_back.texture = RoomPlate
	chair_back.scale = Vector2.ONE * SCALE
	chair_back.hide()
	add_child(chair_back)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or GameState.settings.reduced_motion:
		return
	dust_time = fposmod(dust_time + delta, 48.0)
	queue_redraw()


func _draw() -> void:
	_draw_privacy_print()
	if GameState.settings.reduced_motion:
		return
	for index in 10:
		var phase := fposmod(dust_time / 12.0 + float(index) * 0.371, 1.0)
		var glow := sin(phase * PI) * 0.16
		var point := Vector2(68 + index * 28 + phase * 16, 170 + phase * 304 + sin(index * 2.6) * 39)
		draw_circle(point, 0.9 + (index % 3) * 0.35, Color(1.0, 0.83, 0.57, glow), true, -1, true)


func _draw_privacy_print() -> void:
	# Small ink study pinned between the artist's sketches.
	draw_set_transform(Vector2(429, 225) * SCALE, -0.09, Vector2.ONE)
	draw_rect(Rect2(2, 3, 39, 49), Color("47392b"))
	draw_rect(Rect2(0, 0, 39, 49), Color("ad9270"))
	draw_rect(Rect2(2, 2, 35, 45), Color("c2a781"))
	var ink := Color("685240")
	var outline := PackedVector2Array([Vector2(19, 9), Vector2(29, 14), Vector2(28, 27),
		Vector2(24, 33), Vector2(19, 36), Vector2(13, 32), Vector2(9, 27), Vector2(8, 14), Vector2(19, 9)])
	draw_polyline(outline, ink, 1.2, true)
	draw_polyline(PackedVector2Array([Vector2(14, 17), Vector2(24, 17), Vector2(14, 27), Vector2(24, 27)]), ink, 1.45, true)
	draw_line(Vector2(19, 13), Vector2(19, 17), ink, 1.2, true)
	draw_line(Vector2(19, 27), Vector2(19, 31), ink, 1.2, true)
	draw_circle(Vector2(19, 4), 1.3, ink, true, -1, true)
	draw_set_transform(Vector2.ZERO)


func set_seated(value: bool) -> void:
	seated.visible = value
	chair_back.visible = value
	seated.position = SEAT_FLOOR
	Poses.action_pose(seated, Poses.SEATED)


func animate_seat(sitting: bool, completed: Callable) -> void:
	if seat_tween:
		seat_tween.kill()
	set_seated(true)
	if GameState.settings.reduced_motion:
		set_seated(sitting)
		completed.call()
		return
	Poses.action_pose(seated, Poses.REST if sitting else Poses.SEATED)
	seat_tween = create_tween()
	seat_tween.tween_interval(0.075)
	seat_tween.tween_callback(Poses.action_pose.bind(seated, Poses.LOWER if sitting else Poses.RISE))
	seat_tween.tween_interval(0.115)
	seat_tween.tween_callback(Poses.action_pose.bind(seated, Poses.SEATED if sitting else Poses.REST))
	seat_tween.tween_interval(0.075)
	seat_tween.finished.connect(func():
		set_seated(sitting)
		completed.call(), CONNECT_ONE_SHOT)


func refresh_picture() -> void:
	if is_instance_valid(finished_art):
		remove_child(finished_art)
		finished_art.queue_free()
		finished_art = null
	var latest := ""
	var completed_at := -1.0
	for id in Catalog.ORDERS:
		var order := GameState.artist_order(id)
		if order.status in ["COMPLETED", "SUBMITTED", "APPROVED", "PAYMENT_PENDING", "PAID"]:
			var stamp := float(order.get("completed_at", 0))
			if completed_at <= stamp:
				completed_at = stamp
				latest = id
	if not latest.is_empty():
		finished_art = Painter.new()
		add_child(finished_art)
		finished_art.position = Vector2(432, 359) * SCALE
		finished_art.size = Vector2(188, 142) * SCALE
		finished_art.configure(latest, {}, true)
