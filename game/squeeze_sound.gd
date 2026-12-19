extends Node

enum Cue { TAP, COIN, CLEAR, CLOSE, POP }

const RATE := 22050
const MUSIC_TRACK = preload("res://audio/soft_sky.wav")
const Preferences = preload("res://squeeze_preferences.gd")
const MUSIC_MAX_DB := -13.0
const MUSIC_SILENT_DB := -60.0

var effects_enabled := true:
	set(value):
		if effects_enabled == value:
			return
		effects_enabled = value
		if not effects_enabled:
			for player in _players:
				player.stop()

var music_volume := Preferences.DEFAULT_MUSIC_VOLUME:
	set(value):
		var level := clampf(value, 0.0, 1.0)
		if is_equal_approx(music_volume, level):
			return
		music_volume = level
		_sync_music()

var _players: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _music_started := false
var _music_fade: Tween


func _ready() -> void:
	for spec in [
		Vector3(245, 224, 0.065),
		Vector3(410, 403, 0.125),
		Vector3(280, 269, 0.10),
		Vector3(350, 365, 0.154),
	]:
		_add_cue(_tone(spec))
	_add_cue(_balloon_snap())

	var track := MUSIC_TRACK.duplicate() as AudioStreamWAV
	track.loop_mode = AudioStreamWAV.LOOP_FORWARD
	track.loop_begin = 0
	track.loop_end = roundi(track.get_length() * track.mix_rate)
	_music = AudioStreamPlayer.new()
	_music.stream = track
	_music.volume_db = MUSIC_SILENT_DB
	add_child(_music)
	# Apply saved preferences before starting the track.
	_sync_music.call_deferred()


func play(cue: Cue) -> void:
	if effects_enabled:
		_players[cue].play()


func _exit_tree() -> void:
	if _music_fade != null:
		_music_fade.kill()
	if _music != null:
		_music.stop()
		_music.stream = null
	for player in _players:
		player.stop()
		player.stream = null


func _sync_music() -> void:
	if _music == null or (music_volume <= 0.0 and not _music_started):
		return
	if _music_fade != null:
		_music_fade.kill()
	_music_fade = create_tween()
	if music_volume > 0.0:
		var fade_time := 0.13 if _music_started else 0.35
		if not _music_started:
			_music_started = true
			_music.play()
		_music.stream_paused = false
		_music_fade.tween_property(_music, "volume_db", MUSIC_MAX_DB + linear_to_db(music_volume), fade_time)
	else:
		_music_fade.tween_property(_music, "volume_db", MUSIC_SILENT_DB, 0.15)
		_music_fade.tween_callback(func() -> void: _music.stream_paused = true)


func _add_cue(stream: AudioStreamWAV) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.max_polyphony = 2
	add_child(player)
	_players.append(player)


func _tone(spec: Vector3) -> AudioStreamWAV:
	var length := roundi(RATE * spec.z)
	var pcm := PackedByteArray()
	pcm.resize(length * 2)
	var angle := 0.0
	for sample in range(length):
		var time := float(sample) / RATE
		var progress := time / spec.z
		angle += TAU * lerpf(spec.x, spec.y, progress) / RATE
		var envelope := smoothstep(0.0, 0.011, time) * pow(1.0 - progress, 2.75)
		var body := sin(angle) * 0.87 + sin(angle * 2.0) * 0.08 * (1.0 - progress)
		pcm.encode_s16(sample * 2, roundi(body * envelope * 4900.0))
	return _wav(pcm)


func _balloon_snap() -> AudioStreamWAV:
	const LENGTH := 0.108
	var random := RandomNumberGenerator.new()
	random.seed = 91
	var count := roundi(RATE * LENGTH)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var fast_air := 0.0
	var soft_air := 0.0
	var pressure_phase := 0.0
	for sample in range(count):
		var time := float(sample) / RATE
		var raw := random.randf_range(-1.0, 1.0)
		fast_air = lerpf(fast_air, raw, 0.59)
		soft_air = lerpf(soft_air, fast_air, 0.13)
		var snap := (fast_air - soft_air) * exp(-time * 365.0)
		pressure_phase += TAU * lerpf(230.0, 122.0, minf(time / 0.035, 1.0)) / RATE
		var pressure := sin(pressure_phase) * exp(-time * 109.0)
		var release := soft_air * exp(-time * 50.0) * (0.70 + 0.30 * cos(TAU * 38.0 * time))
		var envelope := smoothstep(0.0, 0.0006, time) * smoothstep(0.0, 0.019, LENGTH - time)
		var sound := (snap * 0.78 + pressure * 0.25 + release * 0.44) * envelope
		pcm.encode_s16(sample * 2, roundi(sound * 10500.0))
	return _wav(pcm)


func _wav(pcm: PackedByteArray) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = pcm
	return stream
