extends RefCounted

const AFTER_HOURS := preload("res://assets/audio/after-hours.wav")
const FIRST_LIGHT := preload("res://assets/audio/first-light.wav")


static func play(owner: Node, stream: AudioStreamWAV, level: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = &"Music"
	player.volume_db = -55.0
	owner.add_child(player)
	if AudioServer.get_driver_name() != "Dummy":
		var loop := stream.duplicate() as AudioStreamWAV
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
		player.stream = loop
		player.play()
		owner.create_tween().tween_property(player, "volume_db", level, 1.1)
	return player
