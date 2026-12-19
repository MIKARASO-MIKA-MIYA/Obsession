extends RefCounted

const RATE := 16000
const DURATIONS := {"door": 0.32, "chair": 0.26, "click": 0.047, "key": 0.056,
	"interact": 0.09, "finish": 0.47, "message": 0.22, "paid": 0.65,
	"room": 4.0, "music": 8.0, "computer": 2.0}
static var cache: Dictionary = {}


static func make(kind: String) -> AudioStreamWAV:
	if cache.has(kind):
		return cache[kind]
	var length := float(DURATIONS.get(kind, 0.10))
	var size := roundi(length * RATE)
	var pcm := PackedByteArray()
	pcm.resize(size * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4011 + kind.length() * 151
	var noise := 0.0
	for frame in size:
		var t := float(frame) / RATE
		var percent := t / length
		var raw := rng.randf_range(-1.0, 1.0)
		noise += (raw - noise) * 0.16
		var window := minf(t * 95, 1.0) * pow(1.0 - percent, 1.55)
		var value: float
		match kind:
			"room":
				# Distant street rumble and irregular rain behind closed glass.
				var seams := smoothstep(0.0, 0.23, percent) * (1.0 - smoothstep(0.76, 1.0, percent))
				value = seams * (noise * 0.20 + raw * 0.028) + sin(t * TAU * 52.0) * 0.024
			"computer":
				value = sin(t * TAU * 60.0) * 0.12 + sin(t * TAU * 180.0) * 0.011
			"music":
				var swell := 0.45 - 0.45 * cos(percent * TAU)
				value = (sin(t * TAU * 110.0) * 0.22 + sin(t * TAU * 164.75) * 0.12
					+ sin(t * TAU * 221.0) * 0.045) * swell
			"door":
				var latch := exp(-pow((t - 0.20) * 40.0, 2.0))
				value = window * (0.5 * noise + 0.21 * sin(t * TAU * 93.0)) + latch * raw * 0.18
			"chair":
				value = window * (noise * 0.40 + 0.22 * sin(TAU * (t * 195.0 - t * t * 210.0)))
			"finish", "paid", "message":
				var tone := 330.0 if kind == "finish" else 440.0 if kind == "paid" else 293.75
				var beat := t - (length * 0.34 if percent > 0.34 else 0.0)
				var frequency := tone * (1.5 if percent > 0.34 else 1.0)
				value = (sin(beat * TAU * frequency) + sin(beat * TAU * frequency * 2.0) * 0.19) \
					* minf(beat * 90.0, 1.0) * exp(-8.0 * beat) * window * 0.32
			_:
				var tone := 570.0 if kind == "click" else 255.0 if kind == "key" else 390.0
				value = window * (raw * 0.29 + noise * 0.31 + sin(t * TAU * tone) * 0.17)
		pcm.encode_s16(frame * 2, roundi(clampf(value, -1.0, 1.0) * 23000.0))
	var cue := AudioStreamWAV.new()
	cue.format = AudioStreamWAV.FORMAT_16_BITS
	cue.mix_rate = RATE
	cue.data = pcm
	if kind in ["room", "music", "computer"]:
		cue.loop_mode = AudioStreamWAV.LOOP_FORWARD
		cue.loop_end = size
	cache[kind] = cue
	return cue


static func play(owner: Node, kind: String, bus_name: String = "UI", level: float = -16.0) -> void:
	if AudioServer.get_driver_name() == "Dummy":
		return
	var cue := AudioStreamPlayer.new()
	var stream := make(kind)
	cue.stream = stream
	cue.bus = bus_name
	cue.volume_db = level
	owner.add_child(cue)
	if stream.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		cue.finished.connect(cue.queue_free, CONNECT_ONE_SHOT)
	cue.play()
