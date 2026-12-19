extends CanvasLayer

const ApartmentTime = preload("res://scripts/art/apartment_time.gd")
const Grade = preload("res://shaders/apartment_light.gdshader")

const LIGHTS := {
	"bedroom": [Vector2(320, 290), 0.23, Vector3(0.61, 0.22, 0.12)],
	"hallway": [Vector2(1060, 237), 0.28, Vector3(0.62, 0.15, 0.08)],
	"workroom": [Vector2(159, 213), 0.23, Vector3(0.64, 0.35, 0.13)],
	"kitchen": [Vector2(960, 206), 0.20, Vector3(0.48, 0.32, 0.13)],
}

var room := "bedroom"
var monitor_active := false
var material_grade: ShaderMaterial
var monitor_level := 0.0
var _light_minute := -1
var _light := Vector4.ONE


func _ready() -> void:
	layer = 1
	material_grade = ShaderMaterial.new()
	material_grade.shader = Grade
	var panel := ColorRect.new()
	panel.material = material_grade
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	var viewport := get_viewport()
	var size := viewport.get_visible_rect().size
	if size.x <= 0 or size.y <= 0:
		return
	var transform := viewport.get_canvas_transform()
	var source: Array = LIGHTS.get(room, LIGHTS.bedroom)
	var target := (0.27 if monitor_active else 0.12) if room == "workroom" else 0.0
	var reduced: bool = GameState.settings.reduced_motion
	monitor_level = target if reduced else move_toward(monitor_level, target, delta * 1.4)
	material_grade.set_shader_parameter("window_center", (transform * source[0]) / size)
	material_grade.set_shader_parameter("lamp_center", (transform * Vector2(756, 339)) / size)
	var minute := floori(GameState.apartment_minutes)
	if minute != _light_minute:
		_light_minute = minute
		_light = ApartmentTime.light_at(GameState.apartment_minutes)
		material_grade.set_shader_parameter("ambient_tint", Vector3(_light.x, _light.y, _light.z))
	material_grade.set_shader_parameter("window_strength", source[1] * _light.w)
	material_grade.set_shader_parameter("light_color", source[2])
	material_grade.set_shader_parameter("lamp_strength", monitor_level)
	material_grade.set_shader_parameter("grain_strength", 0.0 if reduced else 0.009)
