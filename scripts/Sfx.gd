extends Node

signal bgm_track_changed(track_id: String, title: String)

var muted: bool = false
var bgm_muted: bool = false
var active_bgm_id: String = "default"
var _bgm_mode: String = "map" # "map" | "playlist"
var _bgm_playlist: Array = []
var _bgm_playlist_idx: int = 0
var _bgm_volume: float = 0.75
var _pending_dlc_bgm_id: String = ""
var _active_map_board_id: String = ""
var _map_bgm_queue: Array = []
var _map_bgm_idx: int = 0
var _dlc_stream_cache: Dictionary = {}
var _custom_bgm_stream: AudioStream = null
var _lobby_bgm_wanted: bool = false

const AUDIO_CFG_PATH: String = "user://audio_settings.cfg"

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

	_load_audio_settings()
	_apply_bgm_volume()
	call_deferred("_connect_dlc_bgm_signal")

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
	_streams["dice_hit"] = _streams["ludo_dice_bounce"]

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

func play_sfx(sfx_name: String, volume_offset_db: float = 0.0) -> void:
	play(sfx_name, volume_offset_db)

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
	if bgm_muted or not _lobby_bgm_wanted or _lobby_player == null:
		return
	if _bgm_mode == "playlist" and _bgm_playlist.size() > 1:
		play_next_playlist_track()
		return
	if _lobby_player.stream != null:
		_lobby_player.play()

func _on_ludo_finished() -> void:
	if bgm_muted or not _ludo_bgm_wanted or _ludo_player == null:
		return
	if _bgm_mode == "playlist" and _bgm_playlist.size() > 1:
		play_next_playlist_track()
		return
	if _map_bgm_queue.size() > 1:
		_map_bgm_idx = (_map_bgm_idx + 1) % _map_bgm_queue.size()
		_apply_map_bgm_pkg(String(_map_bgm_queue[_map_bgm_idx]))
		return
	if _ludo_player.stream != null:
		_ludo_player.play()

func set_ludo_bgm_active(active: bool) -> void:
	_ludo_bgm_wanted = active
	if _ludo_player == null:
		return
	if active:
		set_lobby_bgm_active(false)
		set_bgm_active(false)
		if _custom_bgm_stream != null and active_bgm_id != "default":
			_ludo_player.stream = _custom_bgm_stream
		elif _ludo_player.stream == null:
			_ludo_stream = _load_ludo_music()
			if _ludo_stream != null:
				_ludo_player.stream = _ludo_stream
		_apply_stream_loop_mode(_ludo_player.stream)
	if active and not bgm_muted and _ludo_player.stream != null:
		if not _ludo_player.playing:
			_ludo_player.play()
	else:
		if _ludo_player.playing:
			_ludo_player.stop()

func set_lobby_bgm_active(active: bool) -> void:
	_lobby_bgm_wanted = active
	if _lobby_player == null:
		return
	if active:
		_ludo_bgm_wanted = false
		if _ludo_player != null and _ludo_player.playing:
			_ludo_player.stop()
		if _custom_bgm_stream != null and active_bgm_id != "default":
			_lobby_player.stream = _custom_bgm_stream
		elif _lobby_stream == null:
			_lobby_stream = _load_lobby_music()
			if _lobby_stream != null:
				_lobby_player.stream = _lobby_stream
		else:
			_lobby_player.stream = _lobby_stream
		_apply_stream_loop_mode(_lobby_player.stream)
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
	_save_audio_settings()
	if match_active and _ludo_bgm_wanted:
		set_ludo_bgm_active(true)
	else:
		set_bgm_active(match_active)
		set_lobby_bgm_active(not match_active)
	return bgm_muted

func toggle_bgm_mute_auto() -> bool:
	bgm_muted = not bgm_muted
	_save_audio_settings()
	if _ludo_bgm_wanted:
		set_ludo_bgm_active(true)
	elif _lobby_bgm_wanted:
		set_lobby_bgm_active(true)
	elif _bgm_player != null:
		if bgm_muted and _bgm_player.playing:
			_bgm_player.stop()
		elif not bgm_muted:
			_bgm_player.play()
	return bgm_muted

func toggle_sfx_mute() -> bool:
	muted = not muted
	_save_audio_settings()
	return muted

func get_bgm_volume() -> float:
	return _bgm_volume

func set_bgm_volume(v: float) -> void:
	_bgm_volume = clampf(v, 0.0, 1.0)
	if _bgm_volume <= 0.01:
		bgm_muted = true
	elif bgm_muted:
		bgm_muted = false
	_apply_bgm_volume()
	_save_audio_settings()

func _apply_bgm_volume() -> void:
	var db: float = -80.0 if _bgm_volume <= 0.01 else lerpf(-28.0, -4.0, _bgm_volume)
	if _lobby_player != null:
		_lobby_player.volume_db = db
	if _ludo_player != null:
		_ludo_player.volume_db = db
	if _bgm_player != null:
		_bgm_player.volume_db = db - 2.0

func _connect_dlc_bgm_signal() -> void:
	var dlc: Node = get_node_or_null("/root/DlcManager")
	if dlc != null and dlc.has_signal("dlc_updated"):
		dlc.connect("dlc_updated", Callable(self, "_on_dlc_bgm_updated"))

func _on_dlc_bgm_updated() -> void:
	if _pending_dlc_bgm_id != "":
		var pid: String = _pending_dlc_bgm_id
		var dlc: Node = get_node_or_null("/root/DlcManager")
		if dlc != null and dlc.has_method("get_bgm_path"):
			var p: String = String(dlc.call("get_bgm_path", pid))
			if p != "" and FileAccess.file_exists(p):
				_pending_dlc_bgm_id = ""
				set_active_bgm(pid)

func _load_audio_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(AUDIO_CFG_PATH) != OK:
		return
	muted = bool(cfg.get_value("audio", "sfx_muted", false))
	bgm_muted = bool(cfg.get_value("audio", "bgm_muted", false))
	_bgm_volume = clampf(float(cfg.get_value("audio", "bgm_volume", 0.75)), 0.0, 1.0)
	active_bgm_id = String(cfg.get_value("audio", "active_bgm_id", "default")).strip_edges()
	if active_bgm_id == "":
		active_bgm_id = "default"
	_bgm_mode = String(cfg.get_value("audio", "bgm_mode", "map")).strip_edges().to_lower()
	if _bgm_mode != "playlist":
		_bgm_mode = "map"
	var pl_raw: Variant = cfg.get_value("audio", "bgm_playlist", [])
	_bgm_playlist = Array(pl_raw) if (pl_raw is Array or pl_raw is PackedStringArray) else []
	if active_bgm_id != "default":
		_custom_bgm_stream = _resolve_bgm_stream(active_bgm_id)

func _save_audio_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "sfx_muted", muted)
	cfg.set_value("audio", "bgm_muted", bgm_muted)
	cfg.set_value("audio", "bgm_volume", _bgm_volume)
	cfg.set_value("audio", "active_bgm_id", active_bgm_id)
	cfg.set_value("audio", "bgm_mode", _bgm_mode)
	cfg.set_value("audio", "bgm_playlist", _bgm_playlist)
	cfg.save(AUDIO_CFG_PATH)

func _should_loop_current_stream() -> bool:
	if _bgm_mode == "playlist" and _bgm_playlist.size() > 1:
		return false
	if _ludo_bgm_wanted and _map_bgm_queue.size() > 1:
		return false
	return true

func _apply_stream_loop_mode(st: AudioStream) -> void:
	if st == null:
		return
	var do_loop: bool = _should_loop_current_stream()
	if st is AudioStreamMP3:
		(st as AudioStreamMP3).loop = do_loop
	elif st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = do_loop

func _load_runtime_bgm_file(path: String) -> AudioStream:
	if path == "" or not FileAccess.file_exists(path):
		return null
	if _dlc_stream_cache.has(path):
		return _dlc_stream_cache[path] as AudioStream
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if bytes.size() < 256:
		return null
	var st: AudioStream = null
	if path.to_lower().ends_with(".ogg"):
		st = AudioStreamOggVorbis.load_from_buffer(bytes)
	else:
		var mp3 := AudioStreamMP3.new()
		mp3.data = bytes
		st = mp3
	if st != null:
		_dlc_stream_cache[path] = st
	return st

func _resolve_bgm_stream(bgm_id: String) -> AudioStream:
	var bid: String = bgm_id.strip_edges().to_lower()
	if bid == "" or bid == "default":
		return _load_lobby_music()
	if bid == "ludo_theme":
		return _load_ludo_music()
	var dlc: Node = get_node_or_null("/root/DlcManager")
	if dlc != null and dlc.has_method("get_bgm_path"):
		var p: String = String(dlc.call("get_bgm_path", bid))
		if p != "":
			return _load_runtime_bgm_file(p)
	return null

func list_available_bgms() -> Array:
	var out: Array = [
		{
			"id": "default",
			"title": "The Cup Tip Theme",
			"description": "Musik tema bawaan lobi The Cup Tip.",
			"installed": true,
			"builtin": true,
			"unlocked": true,
			"lock": {"unlocked": true, "unlock_type": "free", "cost_vp": 0, "hint": ""},
		},
		{
			"id": "ludo_theme",
			"title": "3D Ludo Party Theme",
			"description": "Musik tema bawaan mode Ludo 3D.",
			"installed": true,
			"builtin": true,
			"unlocked": true,
			"lock": {"unlocked": true, "unlock_type": "free", "cost_vp": 0, "hint": ""},
		},
	]
	var dlc: Node = get_node_or_null("/root/DlcManager")
	if dlc != null and dlc.has_method("list_bgm_packages"):
		var pkgs: Array = dlc.call("list_bgm_packages") as Array
		for p_v in pkgs:
			if not (p_v is Dictionary):
				continue
			var d: Dictionary = (p_v as Dictionary).duplicate(true)
			d["builtin"] = false
			out.append(d)
	return out

func get_active_bgm_title() -> String:
	for b in list_available_bgms():
		if b is Dictionary and String((b as Dictionary).get("id", "")) == active_bgm_id:
			return String((b as Dictionary).get("title", active_bgm_id))
	return active_bgm_id

func set_active_bgm(bgm_id: String) -> bool:
	var bid: String = bgm_id.strip_edges().to_lower()
	if bid == "":
		bid = "default"
	var st: AudioStream = _resolve_bgm_stream(bid)
	if st == null and bid != "default" and bid != "ludo_theme":
		var dlc: Node = get_node_or_null("/root/DlcManager")
		if dlc != null and dlc.has_method("download_package"):
			_pending_dlc_bgm_id = bid
			dlc.call("download_package", bid)
		return false
	active_bgm_id = bid
	_custom_bgm_stream = st if bid != "default" else null
	_save_audio_settings()
	_apply_stream_loop_mode(st)
	if _ludo_bgm_wanted and _ludo_player != null:
		_ludo_player.stream = st
		if not bgm_muted:
			_ludo_player.play()
	elif _lobby_player != null:
		_lobby_bgm_wanted = true
		_lobby_player.stream = st
		if not bgm_muted:
			_lobby_player.play()
	bgm_track_changed.emit(active_bgm_id, get_active_bgm_title())
	return true

func set_ludo_map_bgm(board_id: String) -> void:
	_active_map_board_id = board_id.strip_edges().to_lower()
	_ludo_bgm_wanted = true
	_map_bgm_queue.clear()
	_map_bgm_idx = 0
	if _bgm_mode == "playlist" and not _bgm_playlist.is_empty():
		set_ludo_bgm_active(true)
		_play_playlist_current()
		return
	var dlc: Node = get_node_or_null("/root/DlcManager")
	var chosen_id: String = ""
	if dlc != null and dlc.has_method("get_item_meta") and _active_map_board_id != "":
		var meta: Dictionary = dlc.call("get_item_meta", "board_" + _active_map_board_id) as Dictionary
		if meta.is_empty():
			meta = dlc.call("get_item_meta", _active_map_board_id) as Dictionary
		chosen_id = String(meta.get("bgm_id", "")).strip_edges().to_lower()
	if chosen_id != "" and chosen_id != "default":
		_map_bgm_queue.append(chosen_id)
	elif _active_map_board_id != "":
		var primary: String = "bgm_" + _active_map_board_id
		var party: String = "bgm_" + _active_map_board_id + "_ludo"
		if dlc != null and dlc.has_method("get_bgm_path"):
			if String(dlc.call("get_bgm_path", primary)) != "":
				_map_bgm_queue.append(primary)
			if String(dlc.call("get_bgm_path", party)) != "":
				_map_bgm_queue.append(party)
			if _map_bgm_queue.is_empty() and dlc.has_method("get_package"):
				if not (dlc.call("get_package", primary) as Dictionary).is_empty():
					_pending_dlc_bgm_id = primary
					dlc.call("download_package", primary)
	if not _map_bgm_queue.is_empty():
		_apply_map_bgm_pkg(String(_map_bgm_queue[0]))
		return
	set_ludo_bgm_active(true)

func _apply_map_bgm_pkg(pkg_id: String) -> void:
	var st: AudioStream = _resolve_bgm_stream(pkg_id)
	if st == null:
		set_ludo_bgm_active(true)
		return
	active_bgm_id = pkg_id
	_apply_stream_loop_mode(st)
	if _ludo_player != null:
		set_lobby_bgm_active(false)
		set_bgm_active(false)
		_ludo_bgm_wanted = true
		_ludo_player.stream = st
		if not bgm_muted:
			_ludo_player.play()
	bgm_track_changed.emit(active_bgm_id, get_active_bgm_title())

func get_bgm_mode() -> String:
	return _bgm_mode

func set_bgm_mode(mode: String) -> void:
	_bgm_mode = "playlist" if mode.strip_edges().to_lower() == "playlist" else "map"
	_save_audio_settings()
	if _bgm_mode == "playlist" and not _bgm_playlist.is_empty():
		_play_playlist_current()
	elif _ludo_bgm_wanted:
		set_ludo_map_bgm(_active_map_board_id)

func get_bgm_playlist() -> Array:
	return _bgm_playlist.duplicate()

func is_in_playlist(bgm_id: String) -> bool:
	return _bgm_playlist.has(bgm_id.strip_edges().to_lower())

func toggle_playlist_track(bgm_id: String) -> bool:
	var bid: String = bgm_id.strip_edges().to_lower()
	if bid == "":
		return false
	if _bgm_playlist.has(bid):
		_bgm_playlist.erase(bid)
		_save_audio_settings()
		return false
	_bgm_playlist.append(bid)
	_save_audio_settings()
	return true

func _play_playlist_current() -> Dictionary:
	if _bgm_playlist.is_empty():
		return {"ok": false, "id": active_bgm_id, "title": get_active_bgm_title()}
	_bgm_playlist_idx = clampi(_bgm_playlist_idx, 0, _bgm_playlist.size() - 1)
	var bid: String = String(_bgm_playlist[_bgm_playlist_idx])
	var ok: bool = set_active_bgm(bid)
	return {"ok": ok, "id": bid, "title": get_active_bgm_title()}

func play_next_playlist_track() -> Dictionary:
	if _bgm_playlist.is_empty():
		return {"ok": false, "id": active_bgm_id, "title": get_active_bgm_title()}
	_bgm_playlist_idx = (_bgm_playlist_idx + 1) % _bgm_playlist.size()
	return _play_playlist_current()

func play_prev_playlist_track() -> Dictionary:
	if _bgm_playlist.is_empty():
		return {"ok": false, "id": active_bgm_id, "title": get_active_bgm_title()}
	_bgm_playlist_idx = (_bgm_playlist_idx - 1 + _bgm_playlist.size()) % _bgm_playlist.size()
	return _play_playlist_current()

func play_playlist_track_by_id(bgm_id: String) -> Dictionary:
	var bid: String = bgm_id.strip_edges().to_lower()
	var idx: int = _bgm_playlist.find(bid)
	if idx >= 0:
		_bgm_playlist_idx = idx
	var ok: bool = set_active_bgm(bid)
	return {"ok": ok, "id": bid, "title": get_active_bgm_title()}

func get_gameplay_playlist_items() -> Array:
	var out: Array = []
	var all_b: Array = list_available_bgms()
	var by_id: Dictionary = {}
	for b in all_b:
		if b is Dictionary:
			by_id[String((b as Dictionary).get("id", ""))] = b
	for tid in _bgm_playlist:
		var k: String = String(tid)
		if by_id.has(k):
			out.append(by_id[k])
	return out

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
