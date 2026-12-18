extends Node2D

const SPEED := 235.0
const IDLE := preload("res://assets/art/player/idle.svg")
const WALK := [preload("res://assets/art/player/walk_a.svg"), preload("res://assets/art/player/walk_b.svg")]

var controls_enabled := true
var facing := 1
var animation_state := "Idle"
var sprite: Sprite2D
var walk_time := 0.0


func _ready() -> void:
	sprite = Sprite2D.new()
	sprite.name = "CharacterArt"
	sprite.texture = IDLE
	sprite.position.y = -106
	add_child(sprite)
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, 37.0, Color(0.04, 0.05, 0.05, 0.32))


func _process(delta: float) -> void:
	var direction := Input.get_axis("move_left", "move_right") if controls_enabled else 0.0
	if not is_zero_approx(direction):
		facing = 1 if direction > 0 else -1
		sprite.flip_h = facing < 0
		var previous := position.x
		position.x = clampf(position.x + direction * SPEED * delta, 85.0, 1190.0)
		if not is_equal_approx(previous, position.x):
			animation_state = "Walk"
			walk_time += delta
			sprite.texture = WALK[int(walk_time * 6.0) % WALK.size()]
			GameState.player_x = position.x
			return
	animation_state = "Idle"
	walk_time = 0.0
	sprite.texture = IDLE
