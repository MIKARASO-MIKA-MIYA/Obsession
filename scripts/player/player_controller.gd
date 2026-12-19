extends Node2D

const SPEED := 235.0
const LEFT_MARGIN := 85.0
const RIGHT_MARGIN := 90.0
const ART_SCALE := 1.04
const BREATH_PERIOD := 3.2
const BREATH_SCALE := Vector2(0.004, 0.007)
const WALK_TRANSITION_TIME := 0.13
const IDLE := preload("res://assets/art/player/hero_idle.png")
const WALK := preload("res://assets/art/player/hero_walk_cycle.png")
const WALK_FRAME_SIZE := Vector2i(336, 424)
const WALK_COLUMNS := 4
const WALK_FRAME_COUNT := 8
const WALK_DISTANCE_PER_FRAME := 28.0
const WALK_START_DISTANCE := 2 * WALK_DISTANCE_PER_FRAME

var controls_enabled := true
var right_limit := 1190.0
var facing := 1
var animation_state := "Idle"
var idle_sprite: Sprite2D
var walk_sprite: Sprite2D
var walk_distance := WALK_START_DISTANCE
var walk_blend := 0.0
var breath_time := 0.0


func _ready() -> void:
	idle_sprite = Sprite2D.new()
	idle_sprite.name = "CharacterArt"
	idle_sprite.texture = IDLE
	idle_sprite.scale = Vector2.ONE * ART_SCALE
	idle_sprite.offset.y = -IDLE.get_height() * 0.5
	add_child(idle_sprite)

	walk_sprite = Sprite2D.new()
	walk_sprite.name = "WalkArt"
	walk_sprite.texture = WALK
	walk_sprite.scale = Vector2.ONE * ART_SCALE
	walk_sprite.offset.y = -WALK_FRAME_SIZE.y * 0.5
	walk_sprite.region_enabled = true
	walk_sprite.region_filter_clip_enabled = true
	walk_sprite.hide()
	add_child(walk_sprite)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, 66.0, Color(0.04, 0.05, 0.05, 0.22))


func _process(delta: float) -> void:
	var direction := Input.get_axis("move_left", "move_right") if controls_enabled else 0.0
	var previous := position.x
	if not is_zero_approx(direction):
		facing = 1 if direction > 0 else -1
		position.x = clampf(position.x + direction * SPEED * delta, LEFT_MARGIN, right_limit)
	var distance := absf(position.x - previous)
	var walking := not is_zero_approx(distance)
	animation_state = "Walk" if walking else "Idle"
	if walking:
		GameState.player_x = position.x
		walk_distance = fposmod(walk_distance + distance, WALK_DISTANCE_PER_FRAME * WALK_FRAME_COUNT)
		var frame := int(walk_distance / WALK_DISTANCE_PER_FRAME)
		@warning_ignore("integer_division")
		var cell := Vector2i(frame % WALK_COLUMNS, frame / WALK_COLUMNS)
		walk_sprite.region_rect = Rect2i(cell * WALK_FRAME_SIZE, WALK_FRAME_SIZE)
	_update_pose(delta, walking)


func _update_pose(delta: float, walking: bool) -> void:
	var reduced_motion: bool = GameState.settings.reduced_motion
	var target_blend := 1.0 if walking else 0.0
	walk_blend = target_blend if reduced_motion else move_toward(walk_blend, target_blend, delta / WALK_TRANSITION_TIME)
	var weight := smoothstep(0.0, 1.0, walk_blend)
	if is_zero_approx(walk_blend):
		walk_distance = WALK_START_DISTANCE

	idle_sprite.flip_h = facing < 0
	idle_sprite.visible = weight < 1.0
	idle_sprite.modulate.a = 1.0 - weight
	breath_time = fmod(breath_time + delta, BREATH_PERIOD)
	var breath := 0.0 if reduced_motion else sin(breath_time * TAU / BREATH_PERIOD)
	idle_sprite.scale = (Vector2.ONE + BREATH_SCALE * breath * (1.0 - weight)) * ART_SCALE

	walk_sprite.flip_h = idle_sprite.flip_h
	walk_sprite.visible = weight > 0.0
	walk_sprite.modulate.a = weight
