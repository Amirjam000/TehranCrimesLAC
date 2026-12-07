class_name AudioSynth
extends Node

# ==============================================================================
# Native Godot 4 Real-Time Procedural Sound Synthesizer (100% Offline)
# ==============================================================================

var muted := false
var _sfx_player: AudioStreamPlayer
var _engine_player: AudioStreamPlayer
var _engine_gen: AudioStreamGenerator
var _engine_pb: AudioStreamGeneratorPlayback
var _phase := 0.0
var _engine_freq := 0.0
var _engine_vol := 0.0
var _engine_cat := ""

func _ready() -> void:
	_sfx_player = AudioStreamPlayer.new()
	add_child(_sfx_player)

	_engine_player = AudioStreamPlayer.new()
	_engine_gen = AudioStreamGenerator.new()
	_engine_gen.mix_rate = 22050.0
	_engine_gen.buffer_length = 0.12
	_engine_player.stream = _engine_gen
	add_child(_engine_player)
	_engine_player.play()
	_engine_pb = _engine_player.get_stream_playback()

func _process(_dt: float) -> void:
	if _engine_pb == null:
		return
	var frames := _engine_pb.get_frames_available()
	if frames <= 0:
		return
	var rate := 22050.0
	for i in range(frames):
		if muted or _engine_vol <= 0.002:
			_engine_pb.push_frame(Vector2.ZERO)
			continue
		_phase = fmod(_phase + _engine_freq / rate, 1.0)
		var s := 0.0
		if _engine_cat == "helicopter":
			s = (1.0 if _phase < 0.35 else -1.0) * 0.5 + sin(_phase * TAU * 2.0) * 0.35
		elif _engine_cat == "bike":
			s = (_phase * 2.0 - 1.0) * 0.7 + sin(_phase * TAU * 3.0) * 0.3
		else:
			s = (_phase * 2.0 - 1.0) * 0.55 + sin(_phase * TAU) * 0.45
		var v := s * _engine_vol
		_engine_pb.push_frame(Vector2(v, v))

func update_engine(category: String, speed_norm: float, boost: bool) -> void:
	if category == "" or muted:
		_engine_vol = 0.0
		_engine_cat = ""
		return
	_engine_cat = category
	var sn := clampf(speed_norm, 0.0, 1.4)
	if category == "helicopter":
		_engine_freq = 22.0 + sn * 24.0
		_engine_vol = 0.10
	elif category == "plane":
		_engine_freq = 75.0 + sn * 115.0
		_engine_vol = 0.09
	elif category == "bike":
		_engine_freq = 92.0 + sn * 210.0
		_engine_vol = 0.075
	else:
		_engine_freq = 56.0 + sn * 145.0
		_engine_vol = 0.08
	if boost:
		_engine_freq *= 1.32
		_engine_vol *= 1.35

func _play_burst(duration: float, f1: float, f2: float, noise_mix: float, vol: float) -> void:
	if muted:
		return
	var rate := 22050
	var count := maxi(100, int(rate * duration))
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var ph := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var env := pow(1.0 - t, 1.6)
		var freq := lerpf(f1, f2, t)
		ph += freq / float(rate)
		var tone := sin(ph * TAU)
		var nz := randf_range(-1.0, 1.0)
		var sample := (tone * (1.0 - noise_mix) + nz * noise_mix) * env * vol
		var iv := clampi(int(sample * 32767.0), -32767, 32767)
		pcm.encode_s16(i * 2, iv)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	_sfx_player.stream = wav
	_sfx_player.play()

func play_weapon(w_id: String) -> void:
	match w_id:
		"fist", "bat":
			_play_burst(0.11, 210.0, 75.0, 0.45, 0.45)
		"pistol":
			_play_burst(0.12, 340.0, 70.0, 0.65, 0.55)
		"smg":
			_play_burst(0.08, 300.0, 110.0, 0.60, 0.42)
		"ak47":
			_play_burst(0.14, 240.0, 62.0, 0.68, 0.58)
		"shotgun":
			_play_burst(0.24, 150.0, 40.0, 0.78, 0.72)
		"sniper":
			_play_burst(0.22, 420.0, 55.0, 0.72, 0.68)
		"rpg":
			_play_burst(0.40, 175.0, 65.0, 0.75, 0.65)
		_:
			_play_burst(0.12, 380.0, 220.0, 0.20, 0.35)

func play_explosion() -> void:
	_play_burst(0.65, 115.0, 28.0, 0.82, 0.85)

func play_hit() -> void:
	_play_burst(0.12, 165.0, 48.0, 0.55, 0.60)

func play_horn() -> void:
	_play_burst(0.26, 440.0, 440.0, 0.08, 0.38)

func play_upgrade() -> void:
	_play_burst(0.20, 520.0, 1120.0, 0.04, 0.38)

func play_goal() -> void:
	_play_burst(0.45, 440.0, 880.0, 0.08, 0.55)
