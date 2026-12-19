extends RefCounted

static var sounds: Dictionary = {}


static func make(kind: String) -> AudioStreamWAV:
	if sounds.has(kind):
		return sounds[kind]
	const RATE := 22050
	var foot := kind == "step"
	var samples := int(RATE * (0.115 if foot else 0.072))
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3702 if foot else 5037
	var filtered := 0.0
	for i in samples:
		var time := float(i) / RATE
		var progress := float(i) / samples
		var grit := rng.randf_range(-1.0, 1.0)
		filtered = lerpf(filtered, grit, 0.16 if foot else 0.48)
		var envelope := minf(progress * 24.0, 1.0) * pow(1.0 - progress, 2.7)
		var sound := filtered * 0.50
		if foot:
			sound += sin(time * TAU * (103.0 - progress * 38.0)) * 0.20
		pcm.encode_s16(i * 2, roundi(sound * envelope * 20000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = pcm
	sounds[kind] = stream
	return stream
