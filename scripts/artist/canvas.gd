extends Control

signal checkpoint(group: int, point: int, seconds: float, started: bool)
signal clock_changed(seconds: float, started: bool)
signal brush_feedback(off_route: bool)

const Foley = preload("res://scripts/art/room_foley.gd")
const Catalog = preload("res://scripts/artist/catalog.gd")
const PAPER := Vector2(800, 440)
const HIT := 24.0
const PALETTES := {
	"mountains": ["353d4a", "a9b1ac", "252e34", "7e9292"],
	"city": ["30394e", "203443", "343949", "e5ad70", "839d9a"],
	"emotion": ["673e49", "bd8c78", "3b2e41", "76484e", "94a297", "ba725a"]
}

var id := ""
var paths: Array
var group := 0
var point := 0
var seconds := 0.0
var timed := false
var started := false
var preview := false
var dragging := false
var focused := true
var off_track := false
var _brush_sound: AudioStreamPlayer
var last := Vector2.ZERO
var cursor := Vector2(-1000, -1000)
var last_saved_second := -1


func configure(order_id: String, order: Dictionary, preview_only: bool) -> void:
	id = order_id
	paths = Catalog.PATHS[id]
	preview = preview_only
	timed = Catalog.ORDERS[id].seconds > 0
	group = paths.size() if preview else int(order.get("group", 0))
	point = int(order.get("point", 0))
	seconds = float(order.get("seconds", Catalog.ORDERS[id].seconds))
	started = order.get("started", false)
	mouse_filter = MOUSE_FILTER_IGNORE if preview else MOUSE_FILTER_STOP
	if not preview and not is_instance_valid(_brush_sound):
		_brush_sound = AudioStreamPlayer.new()
		_brush_sound.stream = Foley.make("brush")
		_brush_sound.volume_db = -21
		_brush_sound.bus = &"SFX"
		add_child(_brush_sound)
	set_process(not preview and timed)
	queue_redraw()


func _process(delta: float) -> void:
	if not started or not focused or not is_visible_in_tree() or group >= paths.size() or seconds <= 0:
		return
	seconds = maxf(0, seconds - delta)
	clock_changed.emit(seconds, true)
	if ceili(seconds) != last_saved_second:
		last_saved_second = ceili(seconds)
		flush()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		focused = false
		dragging = false
		flush()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		focused = true


func flush() -> void:
	if not preview and not paths.is_empty():
		checkpoint.emit(group, point, seconds, started)


func percent() -> int:
	var total := 0
	var done := point
	for i in paths.size():
		total += paths[i].size()
		if i < group:
			done += paths[i].size()
	return floori(float(done) * 100.0 / maxi(total, 1))


func _paper_scale() -> float:
	return minf(size.x / PAPER.x, size.y / PAPER.y)


func _paper_origin() -> Vector2:
	return (size - PAPER * _paper_scale()) * 0.5


func _gui_input(event: InputEvent) -> void:
	if preview or not focused or group >= paths.size() or (timed and seconds <= 0):
		return
	if not event is InputEventMouse or _paper_scale() <= 0:
		return
	cursor = (event.position - _paper_origin()) / _paper_scale()
	queue_redraw()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		dragging = false
		if event.pressed:
			var path: Array = paths[group]
			# At resume start at the previous committed anchor, then trace the next.
			var anchor := _vector(path[maxi(point - 1, 0)])
			_set_off_track(cursor.distance_to(anchor) > HIT)
			if not off_track:
				dragging = true
				last = cursor
				if point == 0:
					point = 1
				flush()
	elif event is InputEventMouseMotion and dragging:
		accept_event()
		if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			dragging = false
			return
		var path: Array = paths[group]
		var target := _vector(path[point])
		var anchor := _vector(path[point - 1])
		var length := cursor.distance_to(last)
		# Commit at most one anchor per mouse event. Reject off-route sweeps.
		var near_anchor := last.distance_to(Geometry2D.get_closest_point_to_segment(last, anchor, target)) <= HIT * 2
		_set_off_track(not near_anchor)
		if not started and length >= 2.0 and near_anchor \
				and cursor.distance_to(Geometry2D.get_closest_point_to_segment(cursor, anchor, target)) <= HIT:
			started = true
			flush()
		if length >= 2.0 and near_anchor \
				and target.distance_to(Geometry2D.get_closest_point_to_segment(target, last, cursor)) <= HIT:
			point += 1
			_brush_sound.pitch_scale = 0.94 + float(point % 4) * 0.04
			_brush_sound.play()
			if point == path.size():
				group += 1
				point = 0
				dragging = false
			flush()
		last = cursor


func _set_off_track(value: bool) -> void:
	if off_track != value:
		off_track = value
		brush_feedback.emit(value)


func _stroke(from: Vector2, to: Vector2, pigment: Color) -> void:
	var distance := from.distance_to(to)
	if distance < 0.1:
		return
	var across := (to - from).normalized().orthogonal()
	var count := ceili(distance / 5.0)
	for index in range(count + 1):
		var fraction := float(index) / count
		var center := from.lerp(to, fraction)
		var grain := sin(center.x * 1.19 + center.y * 0.79)
		var width := 2.6 + sin(fraction * PI) * 2.4 + grain * 0.7
		draw_circle(center, width + 1.5, Color(pigment, 0.20), true, -1, true)
		draw_circle(center + across * grain, width, Color(pigment, 0.65), true, -1, true)
		draw_circle(center + across * width * 0.55, 0.8, Color(pigment.lightened(0.24), 0.36), true, -1, true)


func _vector(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])


func _wash_paper(base: Color) -> void:
	var dark := Color(base.darkened(0.35), 0.21)
	var light := Color(base.lightened(0.42), 0.14)
	for i in 8:
		var y := float(i * 49)
		var variation := sin(i * 2.2) * 20.0
		draw_colored_polygon(PackedVector2Array([Vector2(0, y + 25), Vector2(270, y),
			Vector2(550, y + 19 + variation), Vector2(800, y + 1),
			Vector2(800, y + 30), Vector2(480, y + 51),
			Vector2(220, y + 24), Vector2(0, y + 55)]), light if i % 2 == 0 else dark)


func _draw() -> void:
	if paths.is_empty() or _paper_scale() <= 0:
		return
	if preview:
		var artwork: Texture2D = Catalog.ARTWORK[id]
		var fit := minf(size.x / artwork.get_width(), size.y / artwork.get_height())
		var picture := artwork.get_size() * fit
		var area := Rect2((size - picture) * 0.5, picture)
		draw_rect(area.grow(2), Color("232724"))
		draw_texture_rect(artwork, area, false)
		return
	draw_set_transform(_paper_origin(), 0, Vector2.ONE * _paper_scale())
	var base := Color("d4b594") if id == "mountains" else Color("1d2538") if id == "city" else Color("c9ad91")
	draw_rect(Rect2(Vector2(-8, -8), PAPER + Vector2(16, 16)), Color("141b22"))
	draw_rect(Rect2(Vector2.ZERO, PAPER), base)
	_wash_paper(base)
	for y in range(3, 440, 4):
		draw_line(Vector2(0, y), Vector2(800, y), Color(1, 0.94, 0.82, 0.025), 1)
	for x in range(2, 800, 5):
		draw_line(Vector2(x, 0), Vector2(x, 440), Color(0.13, 0.09, 0.1, 0.035), 1)
	if id == "mountains":
		draw_circle(Vector2(570, 126), 43, Color("ead6ae"))
	elif id == "city":
		draw_circle(Vector2(575, 85), 30, Color("b8bab3"))
	else:
		draw_circle(Vector2(398, 215), 160, Color("ad917e"))
	for index in paths.size():
		var path: Array = paths[index]
		var points := PackedVector2Array()
		for pair in path:
			points.append(_vector(pair))
		var tint := Color(PALETTES[id][index])
		if index < group:
			if (id == "mountains" and index < 3) or (id == "city" and index < 3) or (id == "emotion" and index < 2):
				var shape := points.duplicate()
				if id in ["mountains", "city"]:
					shape.append(Vector2(points[-1].x, 420 if id == "mountains" else 340))
					shape.append(Vector2(points[0].x, 420 if id == "mountains" else 340))
				draw_colored_polygon(shape, tint)
			for mark in range(1, points.size()):
				_stroke(points[mark - 1], points[mark], tint.lightened(0.14))
			if id == "city" and index == 3:
				for window in points:
					draw_rect(Rect2(window - Vector2(7, 9), Vector2(14, 18)), tint)
		elif index == group:
			if point > 0:
				draw_line(points[point - 1], points[point], Color(0.84, 0.77, 0.65, 0.37), 1.4, true)
			if point + 1 < points.size():
				draw_circle(points[point + 1], 3, Color(0.84, 0.77, 0.65, 0.64), true, -1, true)
			if point >= 2:
				for mark in range(1, point):
					_stroke(points[mark - 1], points[mark], tint)
			draw_arc(points[point], HIT * 0.67, 0, TAU, 32, Color("eaa58c") if off_track else Color("f7e0a8"), 3, true)
			draw_circle(points[point], 4, Color("f7e0a8"))
			if dragging and not off_track and point > 0:
				var anchor := points[point - 1]
				var tip := Geometry2D.get_closest_point_to_segment(cursor, anchor, points[point])
				if anchor.distance_squared_to(tip) > 1.0:
					_stroke(anchor, tip, tint)
			if Rect2(Vector2.ZERO, PAPER).has_point(cursor):
				draw_circle(cursor, 7 if dragging else 4, tint.lightened(0.35))
	draw_rect(Rect2(Vector2.ONE, PAPER - Vector2(2, 2)), Color("e3c99e"), false, 2)
