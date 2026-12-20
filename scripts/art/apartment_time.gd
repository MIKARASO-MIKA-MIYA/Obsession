extends RefCounted

const MINUTES_PER_DAY := 1440.0
const SECONDS_PER_MINUTE := 1.0

# Keyframes cover a full day, including the same tone at both sides of midnight.
const LIGHTS := [
	[0.0, Vector3(0.64, 0.78, 0.99), 0.74, 0.56],
	[270.0, Vector3(0.64, 0.78, 0.99), 0.74, 0.56],
	[430.0, Vector3(1.10, 0.97, 0.89), 1.03, 1.10],
	[720.0, Vector3(1.08, 1.04, 0.98), 1.16, 1.30],
	[960.0, Vector3(1.05, 1.01, 0.96), 1.08, 1.15],
	[1110.0, Vector3(1.12, 0.93, 0.88), 0.99, 0.92],
	[1290.0, Vector3(0.64, 0.78, 0.99), 0.74, 0.56],
	[MINUTES_PER_DAY, Vector3(0.64, 0.78, 0.99), 0.74, 0.56],
]


static func label(minutes: float) -> String:
	var hour := floori(fposmod(minutes, MINUTES_PER_DAY) / 60.0)
	if hour < 5 or hour >= 21:
		return StoryContent.text("Ночь")
	if hour < 11:
		return StoryContent.text("Утро")
	return StoryContent.text("День") if hour < 17 else StoryContent.text("Вечер")


static func light_at(minutes: float) -> Vector4:
	var time := fposmod(minutes, MINUTES_PER_DAY)
	for index in range(1, LIGHTS.size()):
		var following: Array = LIGHTS[index]
		if time < float(following[0]):
			var previous: Array = LIGHTS[index - 1]
			var blend := smoothstep(float(previous[0]), float(following[0]), time)
			var tint: Vector3 = previous[1].lerp(following[1], blend) * lerpf(previous[2], following[2], blend)
			return Vector4(tint.x, tint.y, tint.z, lerpf(previous[3], following[3], blend))
	return Vector4.ONE
