extends Node2D

const SPEED := 235.0
const LEFT_MARGIN := 85.0
const RIGHT_MARGIN := 90.0
const ART_SCALE := 1.04
const BREATH_PERIOD := 3.5
const WALK_TRANSITION_TIME := 0.14
const Poses = preload("res://scripts/art/redesign_poses.gd")
const Foley = preload("res://scripts/art/room_foley.gd")
const WALK_DISTANCE_PER_FRAME := 34.0
const WALK_START_DISTANCE := 0.0

var controls_enabled := true
var right_limit := 1190.0
var facing := 1
var animation_state := "Idle"
var idle_sprite: Sprite2D
var walk_sprite: Sprite2D
var walk_distance := WALK_START_DISTANCE
var breath_time := 0.0
var _walking := false
var _pose_time := 0.0
var _gesture := 0.0
var _last_walk_frame := -1
var _step: AudioStreamPlayer
var pose_hint := ""
var _pose_on_screen := -99


func _ready() -> void:
	idle_sprite = Sprite2D.new()
	idle_sprite.name = "CharacterArt"
	Poses.standing_pose(idle_sprite, Poses.STANDING)
	idle_sprite.scale = Vector2.ONE * ART_SCALE
	add_child(idle_sprite)

	walk_sprite = Sprite2D.new()
	walk_sprite.name = "WalkArt"
	Poses.standing_pose(walk_sprite, Poses.WALK[0])
	walk_sprite.scale = Vector2.ONE * ART_SCALE
	walk_sprite.region_enabled = true
	walk_sprite.region_filter_clip_enabled = true
	walk_sprite.hide()
	add_child(walk_sprite)

	_step = AudioStreamPlayer.new()
	_step.stream = Foley.make("step")
	_step.volume_db = -18
	_step.bus = &"SFX"
	add_child(_step)


func _draw() -> void:
	# Soft ground contact stays under the same world-space pivot as the shoes.
	draw_set_transform(Vector2(4, -1), 0, Vector2(1.0, 0.20))
	draw_circle(Vector2.ZERO, 51.0, Color(0.07, 0.06, 0.055, 0.10), true, -1, true)
	draw_circle(Vector2.ZERO, 42.0, Color(0.053, 0.043, 0.04, 0.13), true, -1, true)
	draw_circle(Vector2.ZERO, 33.0, Color(0.04, 0.035, 0.032, 0.14), true, -1, true)


func gesture() -> void:
	_gesture = 1.0


func _process(delta: float) -> void:
	var direction := Input.get_axis("move_left", "move_right") if controls_enabled else 0.0
	var previous := position.x
	var previous_facing := facing
	if not is_zero_approx(direction):
		facing = 1 if direction > 0 else -1
		position.x = clampf(position.x + direction * SPEED * delta, LEFT_MARGIN, right_limit)

	var distance := absf(position.x - previous)
	var walking := distance > 0.001
	animation_state = "Walk" if walking else "Idle"
	if walking != _walking or (walking and facing != previous_facing):
		_pose_time = 0.0
		if walking:
			walk_distance = WALK_START_DISTANCE
			_last_walk_frame = -1
	_walking = walking
	_pose_time += delta
	if walking:
		GameState.player_x = position.x
		walk_distance = fposmod(walk_distance + distance, WALK_DISTANCE_PER_FRAME * Poses.WALK.size())
		var frame := int(walk_distance / WALK_DISTANCE_PER_FRAME)
		if frame != _last_walk_frame:
			Poses.standing_pose(walk_sprite, Poses.WALK[frame])
			if frame in [0, 3] and is_visible_in_tree():
				_step.pitch_scale = 0.94 if frame == 0 else 1.04
				_step.play()
			_last_walk_frame = frame
	_update_pose(delta)


func _update_pose(delta: float) -> void:
	var reduced: bool = GameState.settings.reduced_motion
	var settle := 1.0 - smoothstep(0.0, WALK_TRANSITION_TIME, _pose_time)
	breath_time = fposmod(breath_time + delta, BREATH_PERIOD)
	_gesture = move_toward(_gesture, 0.0, delta * 4.0)
	var breath := sin(breath_time * TAU / BREATH_PERIOD) * 0.003
	var reach := sin(_gesture * PI) * 0.018
	var requested_pose := -1
	if pose_hint == "phone":
		requested_pose = Poses.PHONE
	elif pose_hint == "easel":
		requested_pose = Poses.PAINT
	elif _gesture < 0.33 and (_pose_time < WALK_TRANSITION_TIME or breath_time > 2.8):
		requested_pose = Poses.REST
	var standing := Poses.INTERACT if _gesture >= 0.33 else Poses.STANDING
	var pose_key := requested_pose if requested_pose >= 0 else -standing - 2
	if not _walking and pose_key != _pose_on_screen:
		if requested_pose >= 0:
			Poses.action_pose(idle_sprite, requested_pose)
			idle_sprite.scale = Vector2.ONE * 0.89 * ART_SCALE
		else:
			Poses.standing_pose(idle_sprite, standing)
			idle_sprite.scale = Vector2.ONE * ART_SCALE
		_pose_on_screen = pose_key

	# A single exposure keeps the painted silhouette crisp at starts and stops.
	idle_sprite.flip_h = facing < 0
	walk_sprite.flip_h = idle_sprite.flip_h
	idle_sprite.visible = not _walking
	walk_sprite.visible = _walking
	idle_sprite.rotation = 0.0 if reduced else (breath + (settle * 0.009 if controls_enabled else 0.0) + reach) * facing
	walk_sprite.rotation = 0.0 if reduced else settle * 0.012 * facing
