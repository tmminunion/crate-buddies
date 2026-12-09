extends Node
# DlcManager.gd — Sistem DLC Hybrid (Tahap 1) untuk The Cup Tip.
# - Mengambil manifest paket aktif dari https://thecuptip.nufat.id/api/dlc.
# - Paket required=1 otomatis diunduh saat Startup Loading Screen (LauncherScreen.gd).
# - Paket required=0 siap diunduh on-demand dari Lobi (download_package).
# - Mendukung: map (JSON + thumbnail), cosmetic (.glb/.png/.json), config (.json), & pck (Godot .pck).
# - Verifikasi SHA-256 (opsional) + validasi JSON peta + atomic rename .tmp -> target + cache disk offline.

signal manifest_loaded(packages: Array)
signal package_installed(pkg_id: String, kind: String)
signal dlc_updated()

const DEFAULT_API_BASE: String = "https://thecuptip.nufat.id"
const GAME_ID: String = "cuptip"  # filter manifest: hanya paket untuk game ini (target_games kosong/memuat id)
const DLC_ROOT: String = "user://dlc"
const MANIFEST_PATH: String = "user://dlc/manifest.json"
const MapLoader = preload("res://scripts/MapLoader.gd")
const UiTheme = preload("res://scripts/UiTheme.gd")

var api_base: String = DEFAULT_API_BASE
var packages: Array = []
var last_debug_status: String = ""
var _server_time_offset: int = 0

var _installed: Dictionary = {}        # pkg_id -> {version, sha256, kind, path, thumb_path}
var _mounted_pcks: Dictionary = {}     # pkg_id -> true
var _http_manifest: HTTPRequest = null
var _http_ludo_bgm: HTTPRequest = null
var _http_dl: HTTPRequest = null
var _http_track: HTTPRequest = null

var _dl_queue: Array = []              # [{pkg, is_thumb, url, dest}]
var _dl_active: Dictionary = {}
var _track_queue: Array = []
var _track_busy: bool = false

var _sync_started: bool = false
var _manifest_done: bool = false
var _manifest_retries: int = 0
var _sync_total: int = 1
var _sync_done: int = 0


func _ready() -> void:
	_ensure_dirs()

	_http_manifest = HTTPRequest.new()
	_http_manifest.timeout = 18.0
	_http_manifest.accept_gzip = false
	add_child(_http_manifest)
	_http_manifest.request_completed.connect(_on_manifest_done)

	_http_ludo_bgm = HTTPRequest.new()
	_http_ludo_bgm.timeout = 18.0
	_http_ludo_bgm.accept_gzip = false
	add_child(_http_ludo_bgm)
	_http_ludo_bgm.request_completed.connect(_on_ludo_bgm_manifest_done)

	_http_dl = HTTPRequest.new()
	_http_dl.timeout = 25.0
	_http_dl.accept_gzip = false
	add_child(_http_dl)
	_http_dl.request_completed.connect(_on_dl_done)

	_http_track = HTTPRequest.new()
	_http_track.timeout = 8.0
	_http_track.accept_gzip = false
	add_child(_http_track)
	_http_track.request_completed.connect(_on_track_done)

	_load_local_manifest()
	_mount_all_installed_pcks()
	call_deferred("_bind_ranking_signals")


func _bind_ranking_signals() -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc == null:
		return
	if rc.has_signal("shop_loaded"):
		rc.connect("shop_loaded", func(_ok: bool, _d: Dictionary): dlc_updated.emit())
	if rc.has_signal("item_purchased"):
		rc.connect("item_purchased", func(_ok: bool, _id: String, _msg: String): dlc_updated.emit())
	if rc.has_signal("mission_claimed"):
		rc.connect("mission_claimed", func(_ok: bool, _mid: String, _xp: int, _rp: int): dlc_updated.emit())


func _ensure_dirs() -> void:
	for d in [DLC_ROOT, DLC_ROOT + "/maps", DLC_ROOT + "/tracks", DLC_ROOT + "/stadiums", DLC_ROOT + "/ludo", DLC_ROOT + "/dice", DLC_ROOT + "/flags", DLC_ROOT + "/bgm", DLC_ROOT + "/pawns", DLC_ROOT + "/cosmetics", DLC_ROOT + "/pcks", DLC_ROOT + "/config"]:
		DirAccess.make_dir_recursive_absolute(d)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(d))


func _safe_id(raw: String) -> String:
	var s: String = raw.strip_edges().to_lower()
	var out: String = ""
	for i in range(s.length()):
		var ch: String = s.substr(i, 1)
		var code: int = ch.unicode_at(0)
		var ok: bool = (code >= 48 and code <= 57) or (code >= 97 and code <= 122) or ch == "_" or ch == "-"
		out += ch if ok else "_"
	return out if out != "" else "dlc"


func _dest_path_for(pkg_id: String, kind: String, url: String) -> String:
	var sid: String = _safe_id(pkg_id)
	if kind == "map":
		return "%s/maps/%s.json" % [DLC_ROOT, sid]
	if kind == "track":
		return "%s/tracks/%s.json" % [DLC_ROOT, sid]
	if kind == "stadium":
		return "%s/stadiums/%s.json" % [DLC_ROOT, sid]
	if kind == "ludo":
		return "%s/ludo/%s.json" % [DLC_ROOT, sid]
	if kind == "dice":
		var c_url: String = url.split("?")[0].to_lower()
		if c_url.ends_with(".json"):
			return "%s/dice/%s.json" % [DLC_ROOT, sid]
		return "%s/dice/%s.img" % [DLC_ROOT, sid]
	if kind == "flag":
		var f_url: String = url.split("?")[0].to_lower()
		if f_url.ends_with(".json"):
			return "%s/flags/%s.json" % [DLC_ROOT, sid]
		return "%s/flags/%s.img" % [DLC_ROOT, sid]
	if kind == "bgm":
		var b_url: String = url.split("?")[0].to_lower()
		return "%s/bgm/%s.%s" % [DLC_ROOT, sid, "ogg" if b_url.ends_with(".ogg") else "mp3"]
	if kind == "pawn":
		return "%s/pawns/%s.glb" % [DLC_ROOT, sid]
	if kind == "pck":
		return "%s/pcks/%s.pck" % [DLC_ROOT, sid]
	if kind == "config":
		return "%s/config/%s.json" % [DLC_ROOT, sid]
	# cosmetic: pertahankan ekstensi bila dikenali
	var clean_url: String = url.split("?")[0].to_lower()
	var ext: String = "bin"
	for cand in ["glb", "gltf", "png", "jpg", "jpeg", "webp", "json"]:
		if clean_url.ends_with("." + cand):
			ext = cand
			break
	return "%s/cosmetics/%s.%s" % [DLC_ROOT, sid, ext]


func _thumb_path_for(pkg_id: String) -> String:
	return "%s/maps/%s.img" % [DLC_ROOT, _safe_id(pkg_id)]


func _load_local_manifest() -> void:
	if not FileAccess.file_exists(MANIFEST_PATH):
		return
	var txt: String = FileAccess.get_file_as_string(MANIFEST_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed as Dictionary
	if d.get("packages") is Array:
		packages = d["packages"] as Array
	if d.get("installed") is Dictionary:
		_installed = d["installed"] as Dictionary


func _write_bytes_safe(dest: String, data: PackedByteArray) -> bool:
	_ensure_dirs()
	var tmp: String = dest + ".tmp"
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f != null:
		f.store_buffer(data)
		f.close()
		var ren_err: int = DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(dest))
		if ren_err == OK:
			return true
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	var f2: FileAccess = FileAccess.open(dest, FileAccess.WRITE)
	if f2 != null:
		f2.store_buffer(data)
		f2.close()
		return true
	return false


func _save_local_manifest() -> void:
	_ensure_dirs()
	var payload: Dictionary = {
		"packages": packages,
		"installed": _installed,
		"updated_unix": int(Time.get_unix_time_from_system()),
	}
	var f: FileAccess = FileAccess.open(MANIFEST_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(payload))
	f.close()


func _mount_all_installed_pcks() -> void:
	for k in _installed.keys():
		var rec: Variant = _installed[k]
		if rec is Dictionary and String((rec as Dictionary).get("kind", "")) == "pck":
			var p: String = String((rec as Dictionary).get("path", ""))
			if p != "" and FileAccess.file_exists(p):
				_mount_pck(String(k), p)


func _mount_pck(pkg_id: String, path: String) -> bool:
	if _mounted_pcks.has(pkg_id):
		return true
	if not FileAccess.file_exists(path):
		return false
	var ok: bool = ProjectSettings.load_resource_pack(path, false)
	if ok:
		_mounted_pcks[pkg_id] = true
	else:
		push_warning("DlcManager: gagal mount .pck '%s' dari %s" % [pkg_id, path])
	return ok


func begin_startup_sync() -> void:
	_sync_started = true
	_manifest_done = false
	_manifest_retries = 0
	_sync_total = 1
	_sync_done = 0
	_request_manifest()


func _request_manifest() -> void:
	if _http_manifest == null:
		_manifest_done = true
		_sync_done = 1
		return
	_http_manifest.cancel_request()
	var url: String = "%s/api/dlc?game=%s" % [api_base.rstrip("/"), GAME_ID]
	var err: int = _http_manifest.request(url)
	if err != OK:
		_manifest_done = true
		_sync_done = 1


func _on_manifest_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		_manifest_retries = 0
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		if parsed is Dictionary and bool((parsed as Dictionary).get("ok", false)):
			var pd: Dictionary = parsed as Dictionary
			if pd.has("server_unix") and int(pd["server_unix"]) > 0:
				_server_time_offset = int(pd["server_unix"]) - int(Time.get_unix_time_from_system())
			var raw_list: Variant = pd.get("packages", [])
			if raw_list is Array:
				packages = raw_list as Array
				last_debug_status = "DLC manifest OK (%d)" % packages.size()
				_save_local_manifest()
				for item in packages:
					if item is Dictionary:
						var p: Dictionary = item as Dictionary
						var is_req: bool = int(p.get("required", 1)) == 1
						var is_act: bool = int(p.get("active", 1)) == 1
						if is_req and is_act:
							_enqueue_pkg_if_needed(p, false)
		else:
			last_debug_status = "DLC ERR manifest parse (b=%d)" % body.size()
			dlc_updated.emit()
	else:
		last_debug_status = "DLC ERR manifest r=%d c=%d" % [result, code]
		dlc_updated.emit()
		if _manifest_retries < 2 and is_inside_tree():
			_manifest_retries += 1
			get_tree().create_timer(1.5).timeout.connect(_request_manifest, CONNECT_ONE_SHOT)
			return
	_manifest_done = true
	_sync_done += 1
	_sync_total = maxi(_sync_total, _sync_done + _dl_queue.size() + (0 if _dl_active.is_empty() else 1))
	manifest_loaded.emit(packages)
	_pump_downloads()
	_request_ludo_bgm_manifest()


func _request_ludo_bgm_manifest() -> void:
	if _http_ludo_bgm == null:
		return
	_http_ludo_bgm.cancel_request()
	var url: String = "%s/api/dlc?game=ludo3d" % api_base.rstrip("/")
	_http_ludo_bgm.request(url)


func _on_ludo_bgm_manifest_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not (parsed is Dictionary) or not bool((parsed as Dictionary).get("ok", false)):
		return
	var raw_list: Variant = (parsed as Dictionary).get("packages", [])
	if not (raw_list is Array):
		return
	var existing_ids: Dictionary = {}
	for it in packages:
		if it is Dictionary:
			existing_ids[_safe_id(String((it as Dictionary).get("id", "")))] = true
	var added: int = 0
	var queued_any: bool = false
	for item in (raw_list as Array):
		if not (item is Dictionary):
			continue
		var p: Dictionary = (item as Dictionary).duplicate(true)
		var kind: String = String(p.get("kind", "")).strip_edges().to_lower()
		# Sharing common dari ludo3d: bgm, dice, flag, ludo (pawn tetap eksklusif The Cup Tip universe)
		if kind != "bgm" and kind != "dice" and kind != "flag" and kind != "ludo":
			continue
		var pid: String = _safe_id(String(p.get("id", "")))
		if pid == "" or existing_ids.has(pid):
			continue
		if kind == "bgm":
			# DLC BGM Ludo bersifat opsional (on-demand di Shop Music DLC)
			p["required"] = 0
		else:
			# Papan ludo, dadu, & bendera ringan (<100KB) -> sinkron otomatis ke user://dlc/ agar langsung tersedia di LudoCatalog
			var is_act: bool = int(p.get("active", 1)) == 1
			if is_act and _enqueue_pkg_if_needed(p, false):
				queued_any = true
		packages.append(p)
		existing_ids[pid] = true
		added += 1
	if added > 0:
		_save_local_manifest()
		manifest_loaded.emit(packages)
		dlc_updated.emit()
	if queued_any:
		_pump_downloads()


func _enqueue_pkg_if_needed(pkg: Dictionary, force: bool) -> bool:
	var pid: String = _safe_id(String(pkg.get("id", "")))
	var url: String = String(pkg.get("url", "")).strip_edges()
	var kind: String = String(pkg.get("kind", "map")).strip_edges().to_lower()
	var ver: int = maxi(1, int(pkg.get("version", 1)))
	if pid == "" or not url.begins_with("http"):
		return false

	var dest: String = _dest_path_for(pid, kind, url)
	var rec: Dictionary = _installed.get(pid, {}) as Dictionary
	var local_ver: int = int(rec.get("version", 0))
	var local_path: String = String(rec.get("path", dest))
	var needs_main: bool = force or local_ver < ver or not FileAccess.file_exists(local_path)

	var queued: bool = false
	if needs_main and not _is_queued_dest(dest):
		_dl_queue.append({
			"pkg": pkg,
			"pkg_id": pid,
			"is_thumb": false,
			"url": url,
			"dest": dest,
		})
		queued = true

	var thumb_url: String = String(pkg.get("thumb_url", "")).strip_edges()
	var skip_dup_thumb: bool = (kind == "flag" or kind == "dice") and thumb_url == url
	if not skip_dup_thumb and (kind == "map" or kind == "track" or kind == "stadium" or kind == "ludo" or kind == "dice" or kind == "flag") and thumb_url.begins_with("http"):
		var tdest: String = _thumb_path_for(pid)
		var local_turl: String = String(rec.get("thumb_url", ""))
		var needs_thumb: bool = force or local_ver < ver or local_turl != thumb_url or not FileAccess.file_exists(tdest)
		if needs_thumb and not _is_queued_dest(tdest):
			_dl_queue.append({
				"pkg": pkg,
				"pkg_id": pid,
				"is_thumb": true,
				"url": thumb_url,
				"dest": tdest,
			})
			queued = true

	return queued


func _is_queued_dest(dest: String) -> bool:
	if not _dl_active.is_empty() and String(_dl_active.get("dest", "")) == dest:
		return true
	for q in _dl_queue:
		if q is Dictionary and String((q as Dictionary).get("dest", "")) == dest:
			return true
	return false


func _pump_downloads() -> void:
	if not _dl_active.is_empty() or _dl_queue.is_empty():
		return
	if _http_dl == null:
		_dl_queue.clear()
		return
	var job: Dictionary = _dl_queue.pop_front() as Dictionary
	_dl_active = job
	var err: int = _http_dl.request(String(job.get("url", "")))
	if err != OK:
		_dl_active = {}
		_sync_done += 1
		_pump_downloads()


func _sha256_bytes(data: PackedByteArray) -> String:
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(data)
	return hc.finish().hex_encode().to_lower()


func _on_dl_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var job: Dictionary = _dl_active
	_dl_active = {}

	if not job.is_empty() and result == HTTPRequest.RESULT_SUCCESS and code == 200 and body.size() > 0:
		var pkg: Dictionary = job.get("pkg", {}) as Dictionary
		var pid: String = String(job.get("pkg_id", ""))
		var is_thumb: bool = bool(job.get("is_thumb", false))
		var dest: String = String(job.get("dest", ""))
		var kind: String = String(pkg.get("kind", "map")).strip_edges().to_lower()
		var ok_valid: bool = true

		if not is_thumb:
			var expected_sha: String = String(pkg.get("sha256", "")).strip_edges().to_lower()
			if expected_sha != "":
				var actual_sha: String = _sha256_bytes(body)
				if actual_sha != expected_sha:
					push_error("DlcManager: SHA-256 tidak cocok untuk '%s' (dapat %s, harap %s)" % [pid, actual_sha, expected_sha])
					last_debug_status = "DLC ERR sha %s (b=%d)" % [pid, body.size()]
					dlc_updated.emit()
					ok_valid = false
			if ok_valid and kind == "map":
				var err_msg: String = MapLoader.validate_json_text(body.get_string_from_utf8())
				if err_msg != "":
					push_error("DlcManager: JSON map '%s' tidak valid: %s" % [pid, err_msg])
					last_debug_status = "DLC ERR json %s: %s" % [pid, err_msg]
					dlc_updated.emit()
					ok_valid = false
			elif ok_valid and kind == "track":
				var parsed_trk: Variant = JSON.parse_string(body.get_string_from_utf8())
				if typeof(parsed_trk) != TYPE_DICTIONARY or not ((parsed_trk as Dictionary).get("pts") is Array):
					push_error("DlcManager: JSON track '%s' tidak valid (butuh pts Array)" % pid)
					last_debug_status = "DLC ERR track %s" % pid
					dlc_updated.emit()
					ok_valid = false
			elif ok_valid and kind == "stadium":
				var parsed_std: Variant = JSON.parse_string(body.get_string_from_utf8())
				if typeof(parsed_std) != TYPE_DICTIONARY or (not (parsed_std as Dictionary).has("title") and not (parsed_std as Dictionary).has("pitch_color") and not (parsed_std as Dictionary).has("outer_color")):
					push_error("DlcManager: JSON stadium '%s' tidak valid" % pid)
					last_debug_status = "DLC ERR stadium %s" % pid
					dlc_updated.emit()
					ok_valid = false
			elif ok_valid and kind == "config":
				var parsed_cfg: Variant = JSON.parse_string(body.get_string_from_utf8())
				if typeof(parsed_cfg) != TYPE_DICTIONARY and typeof(parsed_cfg) != TYPE_ARRAY:
					push_error("DlcManager: JSON config '%s' tidak valid" % pid)
					last_debug_status = "DLC ERR cfg %s" % pid
					dlc_updated.emit()
					ok_valid = false
			elif ok_valid and kind == "ludo":
				var parsed_ludo: Variant = JSON.parse_string(body.get_string_from_utf8())
				if typeof(parsed_ludo) != TYPE_DICTIONARY:
					push_error("DlcManager: JSON ludo '%s' tidak valid" % pid)
					last_debug_status = "DLC ERR ludo %s" % pid
					dlc_updated.emit()
					ok_valid = false
			elif ok_valid and kind == "dice":
				var is_png: bool = body.size() >= 8 and body[0] == 0x89 and body[1] == 0x50 and body[2] == 0x4E and body[3] == 0x47
				var is_jpg: bool = body.size() >= 3 and body[0] == 0xFF and body[1] == 0xD8
				var is_webp: bool = body.size() >= 12 and body[0] == 0x52 and body[1] == 0x49 and body[2] == 0x46 and body[3] == 0x46 and body[8] == 0x57 and body[9] == 0x45 and body[10] == 0x42 and body[11] == 0x50
				var is_json_d: bool = false
				if not (is_png or is_jpg or is_webp):
					var parsed_d: Variant = JSON.parse_string(body.get_string_from_utf8())
					is_json_d = (typeof(parsed_d) == TYPE_DICTIONARY)
				if not (is_png or is_jpg or is_webp or is_json_d):
					push_error("DlcManager: File dice '%s' bukan PNG/JPG/WEBP atau JSON valid" % pid)
					last_debug_status = "DLC ERR dice %s" % pid
					dlc_updated.emit()
					ok_valid = false
				elif is_json_d and not dest.ends_with(".json"):
					var old_img: String = dest
					dest = "%s/dice/%s.json" % [DLC_ROOT, _safe_id(pid)]
					if FileAccess.file_exists(old_img):
						DirAccess.remove_absolute(ProjectSettings.globalize_path(old_img))
			elif ok_valid and kind == "flag":
				var f_png: bool = body.size() >= 8 and body[0] == 0x89 and body[1] == 0x50 and body[2] == 0x4E and body[3] == 0x47
				var f_jpg: bool = body.size() >= 3 and body[0] == 0xFF and body[1] == 0xD8
				var f_webp: bool = body.size() >= 12 and body[0] == 0x52 and body[1] == 0x49 and body[2] == 0x46 and body[3] == 0x46 and body[8] == 0x57 and body[9] == 0x45 and body[10] == 0x42 and body[11] == 0x50
				var f_json: bool = false
				if not (f_png or f_jpg or f_webp):
					var parsed_f: Variant = JSON.parse_string(body.get_string_from_utf8())
					f_json = (typeof(parsed_f) == TYPE_DICTIONARY)
				if not (f_png or f_jpg or f_webp or f_json):
					push_error("DlcManager: File flag '%s' bukan PNG/JPG/WEBP atau JSON valid" % pid)
					last_debug_status = "DLC ERR flag %s" % pid
					dlc_updated.emit()
					ok_valid = false
				elif f_json and not dest.ends_with(".json"):
					var old_fimg: String = dest
					dest = "%s/flags/%s.json" % [DLC_ROOT, _safe_id(pid)]
					if FileAccess.file_exists(old_fimg):
						DirAccess.remove_absolute(ProjectSettings.globalize_path(old_fimg))

		if ok_valid:
			if _write_bytes_safe(dest, body):
				var rec: Dictionary = (_installed.get(pid, {}) as Dictionary).duplicate()
				if is_thumb:
					rec["thumb_path"] = dest
					rec["thumb_url"] = String(job.get("url", ""))
					_installed[pid] = rec
					_save_local_manifest()
					UiTheme.clear_dlc_thumb_cache(pid)
					dlc_updated.emit()
				else:
					rec["version"] = maxi(1, int(pkg.get("version", 1)))
					rec["sha256"] = String(pkg.get("sha256", "")).strip_edges().to_lower()
					rec["kind"] = kind
					rec["path"] = dest
					_installed[pid] = rec
					_save_local_manifest()
					last_debug_status = "DLC OK %s" % pid
					if kind == "pck":
						_mount_pck(pid, dest)
					elif kind == "map":
						MapLoader.clear_cache()
					package_installed.emit(pid, kind)
					dlc_updated.emit()
					_queue_track(pid)
			else:
				last_debug_status = "DLC ERR write %s" % pid
				dlc_updated.emit()
	elif not job.is_empty():
		var retries: int = int(job.get("retries", 0))
		last_debug_status = "DLC ERR dl %s r=%d c=%d b=%d" % [String(job.get("pkg_id", "")), result, code, body.size()]
		dlc_updated.emit()
		if retries < 2 and is_inside_tree():
			var retry_job: Dictionary = job.duplicate()
			retry_job["retries"] = retries + 1
			_dl_queue.append(retry_job)
			get_tree().create_timer(1.5).timeout.connect(_pump_downloads, CONNECT_ONE_SHOT)
			return

	_sync_done += 1
	_pump_downloads()


func _queue_track(pkg_id: String) -> void:
	if pkg_id == "":
		return
	_track_queue.append(pkg_id)
	_pump_track()


func _pump_track() -> void:
	if _track_busy or _track_queue.is_empty() or _http_track == null:
		return
	var pid: String = String(_track_queue.pop_front())
	_track_busy = true
	var url: String = "%s/api/dlc" % api_base.rstrip("/")
	var hdrs: PackedStringArray = PackedStringArray(["Content-Type: application/json"])
	var payload: String = JSON.stringify({"action": "track", "id": pid})
	var err: int = _http_track.request(url, hdrs, HTTPClient.METHOD_POST, payload)
	if err != OK:
		_track_busy = false


func _on_track_done(_result: int, _code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_track_busy = false
	_pump_track()


# ---------------------------------------------------------------- API Publik (On-Demand / Lobi)
func get_packages() -> Array:
	return packages.duplicate(true)


func notify_unlock_changed() -> void:
	dlc_updated.emit()


func get_package(pkg_id: String) -> Dictionary:
	var sid: String = _safe_id(pkg_id)
	for item in packages:
		if item is Dictionary and _safe_id(String((item as Dictionary).get("id", ""))) == sid:
			return item as Dictionary
	return {}


func _now_server_unix() -> int:
	return int(Time.get_unix_time_from_system()) + _server_time_offset


func _parse_iso_unix(raw: String) -> int:
	var s: String = raw.strip_edges()
	if s == "":
		return 0
	var clean: String = s.replace("Z", "")
	var plus_i: int = clean.find("+")
	if plus_i > 10:
		clean = clean.substr(0, plus_i)
	return int(Time.get_unix_time_from_datetime_string(clean))


func is_unlocked(pkg_id: String) -> bool:
	return bool(get_lock_info(pkg_id).get("unlocked", true))


func get_lock_info(pkg_id: String) -> Dictionary:
	var sid: String = _safe_id(pkg_id)
	var pkg: Dictionary = get_package(sid)
	if pkg.is_empty():
		return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false}
	var utype: String = String(pkg.get("unlock_type", "free")).strip_edges().to_lower()
	if utype == "" or utype == "free":
		return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false}
	var rc: Node = get_node_or_null("/root/RankingClient")
	var inv_key: String = "dlc_" + sid
	if rc != null and rc.has_method("is_cosmetic_owned") and bool(rc.call("is_cosmetic_owned", inv_key)):
		return {"unlocked": true, "unlock_type": utype, "badge": "", "hint": "", "cost_vp": 0, "can_buy": false}
	if utype == "shop":
		var cost: int = maxi(0, int(pkg.get("cost_vp", 0)))
		if cost <= 0:
			return {"unlocked": true, "unlock_type": "shop", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false}
		return {
			"unlocked": false,
			"unlock_type": "shop",
			"badge": "🔒 %d VP" % cost,
			"hint": "Beli DLC ini seharga %d VP untuk membuka!" % cost,
			"cost_vp": cost,
			"can_buy": true,
		}
	if utype == "timed":
		var now_u: int = _now_server_unix()
		var s_u: int = _parse_iso_unix(String(pkg.get("starts_at", "")))
		var e_u: int = _parse_iso_unix(String(pkg.get("ends_at", "")))
		var started: bool = (s_u <= 0 or now_u >= s_u)
		var ended: bool = (e_u > 0 and now_u > e_u)
		if started and not ended:
			var rem_txt: String = "⏱ EVENT"
			if e_u > now_u:
				var rem_h: int = maxi(1, int((e_u - now_u) / 3600))
				rem_txt = "⏱ %dh" % rem_h if rem_h < 48 else ("⏱ %dd" % int(rem_h / 24))
			return {"unlocked": true, "unlock_type": "timed", "badge": rem_txt, "hint": "", "cost_vp": 0, "can_buy": false}
		var msg_t: String = "Event DLC belum dimulai" if not started else "Event DLC sudah berakhir"
		return {"unlocked": false, "unlock_type": "timed", "badge": "🔒 EVENT", "hint": msg_t, "cost_vp": 0, "can_buy": false}
	if utype == "battlepass":
		var req_lv: int = maxi(1, int(pkg.get("unlock_param", "1")))
		var cur_lv: int = int(rc.call("get_player_level")) if (rc != null and rc.has_method("get_player_level")) else 1
		if cur_lv >= req_lv:
			return {"unlocked": true, "unlock_type": "battlepass", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false}
		return {
			"unlocked": false,
			"unlock_type": "battlepass",
			"badge": "🔒 Lv.%d" % req_lv,
			"hint": "Capai Battle Pass Lv.%d untuk membuka (sekarang Lv.%d)" % [req_lv, cur_lv],
			"cost_vp": 0,
			"can_buy": false,
		}
	if utype == "rank":
		var req_rp: int = maxi(1, int(pkg.get("unlock_param", "100")))
		var cur_rp: int = int(rc.get("rank_points")) if (rc != null and "rank_points" in rc) else 0
		if cur_rp >= req_rp:
			return {"unlocked": true, "unlock_type": "rank", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false}
		return {
			"unlocked": false,
			"unlock_type": "rank",
			"badge": "🔒 %d PTS" % req_rp,
			"hint": "Capai %d PTS di Rank untuk membuka DLC ini (sekarang %d PTS)" % [req_rp, cur_rp],
			"cost_vp": 0,
			"can_buy": false,
		}
	if utype == "mission":
		return {
			"unlocked": false,
			"unlock_type": "mission",
			"badge": "🔒 GIFT MISI",
			"hint": "Selesaikan & klaim Misi Harian untuk hadiah DLC ini!",
			"cost_vp": 0,
			"can_buy": false,
		}
	return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false}


func is_installed(pkg_id: String) -> bool:
	var sid: String = _safe_id(pkg_id)
	if not _installed.has(sid):
		return false
	var rec: Dictionary = _installed[sid] as Dictionary
	var p: String = String(rec.get("path", ""))
	return p != "" and FileAccess.file_exists(p)


func download_package(pkg_id: String) -> bool:
	var sid: String = _safe_id(pkg_id)
	for item in packages:
		if item is Dictionary and _safe_id(String((item as Dictionary).get("id", ""))) == sid:
			var queued: bool = _enqueue_pkg_if_needed(item as Dictionary, true)
			if queued:
				_sync_total += 1
				_pump_downloads()
			return queued
	return false


func remove_package(pkg_id: String) -> bool:
	var sid: String = _safe_id(pkg_id)
	if not _installed.has(sid):
		return false
	var rec: Dictionary = _installed[sid] as Dictionary
	var p: String = String(rec.get("path", ""))
	var tp: String = String(rec.get("thumb_path", ""))
	var kind: String = String(rec.get("kind", ""))
	if p != "" and FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	if tp != "" and FileAccess.file_exists(tp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tp))
	_installed.erase(sid)
	_save_local_manifest()
	if kind == "map":
		MapLoader.clear_cache()
		UiTheme.clear_dlc_thumb_cache(sid)
	dlc_updated.emit()
	return true


# ---------------------------------------------------------------- Helper Progress Startup (LauncherScreen)
func is_startup_sync_done() -> bool:
	if not _sync_started:
		return true
	return _manifest_done and _dl_active.is_empty() and _dl_queue.is_empty()


func get_startup_sync_counts() -> Vector2i:
	if not _sync_started:
		return Vector2i(1, 1)
	var tot: int = maxi(1, _sync_total)
	return Vector2i(mini(_sync_done, tot), tot)


func get_startup_sync_status_text() -> String:
	if not _sync_started:
		return ""
	if not _manifest_done:
		return "Mengecek paket DLC..."
	if not _dl_active.is_empty():
		var pkg: Dictionary = _dl_active.get("pkg", {}) as Dictionary
		var ttl: String = String(pkg.get("title", _dl_active.get("pkg_id", "DLC")))
		if bool(_dl_active.get("is_thumb", false)):
			return "Mengunduh pratinjau DLC: %s..." % ttl
		return "Mengunduh DLC: %s..." % ttl
	if not _dl_queue.is_empty():
		return "Menyinkronkan paket DLC..."
	return "DLC lokal siap"


# ---------------------------------------------------------------- Helper DLC Backsound (kind == "bgm")
func list_bgm_packages() -> Array:
	var out: Array = []
	for item in packages:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item as Dictionary
		if String(d.get("kind", "")).strip_edges().to_lower() != "bgm":
			continue
		var pid: String = _safe_id(String(d.get("id", "")))
		if pid == "":
			continue
		var li: Dictionary = get_lock_info(pid)
		out.append({
			"id": pid,
			"title": String(d.get("title", pid)),
			"description": String(d.get("description", "")),
			"installed": is_installed(pid),
			"path": get_bgm_path(pid),
			"unlocked": bool(li.get("unlocked", true)),
			"lock": li,
		})
	return out


func get_bgm_path(pkg_id: String) -> String:
	var sid: String = _safe_id(pkg_id)
	if not _installed.has(sid):
		return ""
	var rec: Dictionary = _installed[sid] as Dictionary
	if String(rec.get("kind", "")).strip_edges().to_lower() != "bgm":
		return ""
	var p: String = String(rec.get("path", ""))
	if p != "" and FileAccess.file_exists(p):
		return p
	return ""


func get_item_meta(item_id: String) -> Dictionary:
	var sid: String = _safe_id(item_id)
	for item in packages:
		if item is Dictionary and _safe_id(String((item as Dictionary).get("id", ""))) == sid:
			var raw_m: Variant = (item as Dictionary).get("meta_json", {})
			if raw_m is Dictionary:
				return raw_m as Dictionary
			if raw_m is String and String(raw_m).strip_edges() != "":
				var pm: Variant = JSON.parse_string(String(raw_m))
				if pm is Dictionary:
					return pm as Dictionary
	return {}
