extends Node

var muted: bool = false
var bgm_muted: bool = false

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _bgm_player: AudioStreamPlayer
var _bgm_stream: AudioStreamWAV
var _lobby_player: AudioStreamPlayer
var _lobby_stream: AudioStream
var _ludo_player: AudioStreamPlayer
var _ludo_stream: AudioStream
var _ludo_bgm_wanted: bool = false
var _next_idx: int = 0

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 10

func _ready() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		_players.append(p)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -14.0
	add_child(_bgm_player)

	_generate_all_sfx()
	_bgm_stream = _make_retro_bgm()
	_bgm_player.stream = _bgm_stream

	_lobby_player = AudioStreamPlayer.new()
	_lobby_player.volume_db = -12.0
	_lobby_player.finished.connect(_on_lobby_finished)
	add_child(_lobby_player)
	_lobby_stream = _load_lobby_music()
	if _lobby_stream != null:
		_lobby_player.stream = _lobby_stream

	_ludo_player = AudioStreamPlayer.new()
	_ludo_player.volume_db = -12.0 # ~50% kebisingan agar tetap nyaman di bawah SFX langkah & kill
	_ludo_player.finished.connect(_on_ludo_finished)
	add_child(_ludo_player)
	_ludo_stream = _load_ludo_music()
	if _ludo_stream != null:
		_ludo_player.stream = _ludo_stream

func _generate_all_sfx() -> void:
	_streams["pistol"] = _make_sweep(0.11, 780.0, 220.0, 0.25, 0.55)
	_streams["bazooka"] = _make_sweep(0.26, 260.0, 55.0, 0.65, 0.72)
	_streams["tank"] = _make_sweep(0.32, 190.0, 42.0, 0.78, 0.85)
	_streams["explosion"] = _make_explosion(0.45)
	_streams["hit"] = _make_sweep(0.09, 320.0, 110.0, 0.4, 0.45)
	_streams["pickup"] = _make_arpeggio([440.0, 620.0], 0.055, 0.45)
	_streams["drop"] = _make_sweep(0.10, 240.0, 95.0, 0.25, 0.45)
	_streams["build"] = _make_arpeggio([392.0, 523.25, 659.25, 783.99], 0.065, 0.55)
	_streams["tank_build"] = _make_arpeggio([261.63, 329.63, 392.0, 523.25, 659.25], 0.075, 0.65)
	_streams["switch"] = _make_arpeggio([520.0, 740.0], 0.04, 0.35)
	_streams["victory"] = _make_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.11, 0.6)
	_streams["defeat"] = _make_arpeggio([392.0, 349.23, 311.13, 261.63], 0.14, 0.6)
	_streams["ludo_step"] = _make_arpeggio([523.25, 659.25], 0.036, 0.44)
	_streams["ludo_kill"] = _make_arpeggio([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.062, 0.68)
	_streams["ludo_dice_roll"] = _make_dice_rattle()
	_streams["ludo_dice_bounce"] = _make_dice_tap()

func play(sfx_name: String, volume_offset_db: float = 0.0) -> void:
	if muted:
		return
	if not _streams.has(sfx_name):
		return
	var p: AudioStreamPlayer = _players[_next_idx]
	_next_idx = (_next_idx + 1) % _players.size()
	p.stream = _streams[sfx_name]
	p.volume_db = -6.0 + volume_offset_db
	p.pitch_scale = randf_range(0.95, 1.06)
	p.play()

func _load_lobby_music() -> AudioStream:
	var paths: Array = [
		"res://assets/audio/lobby_theme.mp3",
		"res://assets/audio/lobby_theme.ogg",
	]
	for p in paths:
		if ResourceLoader.exists(p):
			var res: Resource = load(p)
			if res is AudioStream:
				var st: AudioStream = res as AudioStream
				if st is AudioStreamMP3:
					(st as AudioStreamMP3).loop = true
				return st
	return null

func _load_ludo_music() -> AudioStream:
	var paths: Array = [
		"res://assets/audio/ludo_theme.mp3",
		"res://assets/audio/ludo_theme.ogg",
	]
	for p in paths:
		if ResourceLoader.exists(p):
			var res: Resource = load(p)
			if res is AudioStream:
				var st: AudioStream = res as AudioStream
				if st is AudioStreamMP3:
					(st as AudioStreamMP3).loop = true
				return st
	return null

func _on_lobby_finished() -> void:
	if not bgm_muted and _lobby_player != null and _lobby_player.stream != null:
		_lobby_player.play()

func _on_ludo_finished() -> void:
	if not bgm_muted and _ludo_bgm_wanted and _ludo_player != null and _ludo_player.stream != null:
		_ludo_player.play()

func set_ludo_bgm_active(active: bool) -> void:
	_ludo_bgm_wanted = active
	if _ludo_player == null:
		return
	if active:
		set_lobby_bgm_active(false)
		set_bgm_active(false)
		if _ludo_stream == null:
			_ludo_stream = _load_ludo_music()
			if _ludo_stream != null:
				_ludo_player.stream = _ludo_stream
	if active and not bgm_muted and _ludo_player.stream != null:
		if not _ludo_player.playing:
			_ludo_player.play()
	else:
		if _ludo_player.playing:
			_ludo_player.stop()

func set_lobby_bgm_active(active: bool) -> void:
	if _lobby_player == null:
		return
	if active:
		_ludo_bgm_wanted = false
		if _ludo_player != null and _ludo_player.playing:
			_ludo_player.stop()
	if _lobby_stream == null:
		_lobby_stream = _load_lobby_music()
		if _lobby_stream != null:
			_lobby_player.stream = _lobby_stream
	if active and not bgm_muted and _lobby_player.stream != null:
		if not _lobby_player.playing:
			_lobby_player.play()
	else:
		if _lobby_player.playing:
			_lobby_player.stop()

func set_bgm_active(active: bool) -> void:
	if _bgm_player == null:
		return
	if active:
		set_lobby_bgm_active(false)
		_ludo_bgm_wanted = false
		if _ludo_player != null and _ludo_player.playing:
			_ludo_player.stop()
	if active and not bgm_muted:
		if not _bgm_player.playing:
			_bgm_player.play()
	else:
		if _bgm_player.playing:
			_bgm_player.stop()

func toggle_bgm_mute(match_active: bool) -> bool:
	bgm_muted = not bgm_muted
	if match_active and _ludo_bgm_wanted:
		set_ludo_bgm_active(true)
	else:
		set_bgm_active(match_active)
		set_lobby_bgm_active(not match_active)
	return bgm_muted

func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var n := samples.size()
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in range(n):
		var s := clampi(int(samples[i] * 32767.0), -32768, 32767)
		bytes[i * 2] = s & 0xFF
		bytes[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	return wav

func _make_retro_bgm() -> AudioStreamWAV:
	# 32-step upbeat PS1/arcade loop at 136 BPM (~7.05 sec seamless loop)
	var step_sec: float = 60.0 / 136.0 / 2.0 # eighth note
	var step_samples: int = int(step_sec * SAMPLE_RATE)
	var lead_notes: Array = [
		523.25, 0.0, 659.25, 783.99, 659.25, 587.33, 523.25, 0.0,
		587.33, 0.0, 659.25, 783.99, 880.0, 783.99, 659.25, 0.0,
		698.46, 0.0, 880.0, 783.99, 659.25, 587.33, 523.25, 587.33,
		659.25, 783.99, 659.25, 587.33, 523.25, 0.0, 392.0, 0.0,
	]
	var bass_notes: Array = [
		130.81, 130.81, 196.0, 130.81, 130.81, 196.0, 130.81, 146.83,
		146.83, 146.83, 220.0, 146.83, 146.83, 220.0, 146.83, 164.81,
		174.61, 174.61, 261.63, 174.61, 164.81, 164.81, 246.94, 164.81,
		146.83, 196.0, 196.0, 146.83, 130.81, 130.81, 196.0, 130.81,
	]

	var total := step_samples * lead_notes.size()
	var buf := PackedFloat32Array()
	buf.resize(total)

	var lead_phase := 0.0
	var bass_phase := 0.0
	for step in range(lead_notes.size()):
		var lf: float = float(lead_notes[step])
		var bf: float = float(bass_notes[step])
		var has_kick := (step % 4 == 0)
		var has_hat := (step % 2 == 1)

		for j in range(step_samples):
			var lt := float(j) / float(max(step_samples - 1, 1))
			var sample := 0.0

			# Square-ish arcade lead
			if lf > 1.0:
				lead_phase += TAU * lf / float(SAMPLE_RATE)
				var env_l := pow(1.0 - lt, 0.65)
				var sq := 1.0 if sin(lead_phase) >= 0.0 else -1.0
				sample += (sq * 0.5 + sin(lead_phase) * 0.5) * env_l * 0.22

			# Punchy triangle/sine bass
			bass_phase += TAU * bf / float(SAMPLE_RATE)
			var env_b := 1.0 - lt * 0.45
			sample += sin(bass_phase) * env_b * 0.34

			# Light retro drum pulse
			if has_kick and lt < 0.35:
				var kt := lt / 0.35
				var kfreq := lerpf(130.0, 42.0, kt)
				sample += sin(TAU * kfreq * (lt * step_sec)) * (1.0 - kt) * 0.32
			elif has_hat and lt < 0.18:
				var ht := lt / 0.18
				sample += randf_range(-1.0, 1.0) * (1.0 - ht) * 0.08

			buf[step * step_samples + j] = clampf(sample, -0.95, 0.95)

	return _make_wav(buf, true)

func _make_sweep(duration: float, f_start: float, f_end: float, noise_mix: float, gain: float) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(max(count - 1, 1))
		var freq := lerpf(f_start, f_end, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var osc := 1.0 if sin(phase) >= 0.0 else -1.0
		var noise := randf_range(-1.0, 1.0)
		var env := pow(1.0 - t, 1.6)
		buf[i] = (osc * (1.0 - noise_mix) + noise * noise_mix) * env * gain
	return _make_wav(buf)

func _make_explosion(duration: float) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp := 0.0
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(max(count - 1, 1))
		var raw_noise := randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw_noise, 0.16)
		var sub_freq := lerpf(110.0, 28.0, t)
		phase += TAU * sub_freq / float(SAMPLE_RATE)
		var env := pow(1.0 - t, 1.9)
		buf[i] = clampf((lp * 0.72 + sin(phase) * 0.45) * env * 0.95, -1.0, 1.0)
	return _make_wav(buf)

func _make_arpeggio(notes: Array, step_sec: float, gain: float) -> AudioStreamWAV:
	var step_samples := int(step_sec * SAMPLE_RATE)
	var total := step_samples * notes.size()
	var buf := PackedFloat32Array()
	buf.resize(total)
	for idx in range(notes.size()):
		var freq: float = float(notes[idx])
		var phase := 0.0
		for j in range(step_samples):
			var lt := float(j) / float(max(step_samples - 1, 1))
			phase += TAU * freq / float(SAMPLE_RATE)
			var env := (1.0 - lt * 0.55)
			var sample := (sin(phase) * 0.65 + (0.35 if sin(phase) >= 0.0 else -0.35)) * env * gain
			buf[idx * step_samples + j] = sample
	return _make_wav(buf)

func _make_dice_rattle() -> AudioStreamWAV:
	# 5 ketukan kocokan dadu kayu/akrilik cepat (0.34 dtk)
	var duration := 0.34
	var count := int(duration * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var hits := [
		[0.00, 1480.0, 0.62],
		[0.06, 1820.0, 0.74],
		[0.125, 1340.0, 0.68],
		[0.195, 1960.0, 0.80],
		[0.265, 1620.0, 0.72],
	]
	for h in hits:
		var start_i := int(float(h[0]) * SAMPLE_RATE)
		var base_f := float(h[1])
		var g := float(h[2])
		var hit_len := int(0.048 * SAMPLE_RATE)
		for j in range(hit_len):
			var idx := start_i + j
			if idx >= count:
				break
			var t := float(j) / float(max(hit_len - 1, 1))
			var env := pow(1.0 - t, 3.2)
			var tone := sin(TAU * base_f * (float(j) / float(SAMPLE_RATE))) * 0.58 + sin(TAU * (base_f * 1.47) * (float(j) / float(SAMPLE_RATE))) * 0.28
			var click := randf_range(-1.0, 1.0) * pow(1.0 - t, 5.0) * 0.55
			buf[idx] = clampf(buf[idx] + (tone + click) * env * g, -0.95, 0.95)
	return _make_wav(buf)

func _make_dice_tap() -> AudioStreamWAV:
	# Ketukan pantulan dadu di atas papan (0.055 dtk)
	var duration := 0.055
	var count := int(duration * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in range(count):
		var t := float(i) / float(max(count - 1, 1))
		var env := pow(1.0 - t, 3.6)
		var sec := float(i) / float(SAMPLE_RATE)
		var wood := sin(TAU * 1120.0 * sec) * 0.62 + sin(TAU * 1790.0 * sec) * 0.30
		var transient := randf_range(-1.0, 1.0) * pow(1.0 - t, 6.0) * 0.50
		buf[i] = clampf((wood + transient) * env * 0.78, -0.95, 0.95)
	return _make_wav(buf)
