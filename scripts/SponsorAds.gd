extends Node
# SponsorAds.gd — Sistem Iklan Mandiri (Self-Hosted Sponsor & House Ads) untuk The Cup Tip.
# - 100% bebas SDK berat & bebas risiko invalid traffic AdMob.
# - Mengambil kampanye aktif dari /api/ads (fallback otomatis ke house promo saat offline).
# - Mendukung Rewarded Sponsor Card di Lobi + 3D LED Billboard Sponsor di arena (Cup Ball & Cup Racing).

signal ads_loaded(ads: Array)
signal texture_ready(ad_id: String, tex: Texture2D)

const DEFAULT_API_BASE: String = "https://thecuptip.nufat.id"
const IMAGE_PROXY_BASE: String = "https://dev.bungtemin.net/api/drive"
const CACHE_DIR: String = "user://ads_cache"
const CACHE_MANIFEST: String = "user://ads_cache/ads_manifest.json"

var api_base: String = DEFAULT_API_BASE
var ads: Array = []
var _tex_cache: Dictionary = {}        # ad_id -> Texture2D
var _cached_urls: Dictionary = {}      # ad_id -> image_url tersimpan di disk
var _http_list: HTTPRequest = null
var _http_track: HTTPRequest = null
var _http_img: HTTPRequest = null
var _img_queue: Array = []
var _img_busy_id: String = ""
var _img_busy_url: String = ""
var _list_synced: bool = false
var _track_queue: Array = []
var _track_busy: bool = false
var _rr_idx: int = 0
var _billboard_rr: int = 0
var _billboard_bindings: Array = []    # [{meshes, fallback, placement, ad_id, applied}]
var _session_impressions: Dictionary = {}

func _ready() -> void:
	_http_list = HTTPRequest.new()
	_http_list.timeout = 8.0
	add_child(_http_list)
	_http_list.request_completed.connect(_on_list_done)

	_http_track = HTTPRequest.new()
	_http_track.timeout = 8.0
	add_child(_http_track)
	_http_track.request_completed.connect(_on_track_done)

	_http_img = HTTPRequest.new()
	_http_img.timeout = 8.0
	add_child(_http_img)
	_http_img.request_completed.connect(_on_img_done)

	_load_disk_cache()
	_seed_fallback()
	_queue_images()
	fetch_ads()

func _normalize_img_url(url: String) -> String:
	var u: String = url.strip_edges()
	var idx: int = u.find("/gdrive/file/")
	if idx != -1:
		var fid: String = u.substr(idx + 13).split("?")[0].strip_edges()
		if fid != "":
			return "%s/%s" % [IMAGE_PROXY_BASE, fid]
	return u

func _normalize_ads_list(list: Array) -> void:
	for a in list:
		if a is Dictionary and a.has("image_url"):
			a["image_url"] = _normalize_img_url(String(a.get("image_url", "")))

func _safe_cache_key(aid: String) -> String:
	var out: String = ""
	for i in range(aid.length()):
		var ch: String = aid.substr(i, 1)
		var code: int = ch.unicode_at(0)
		var ok: bool = (code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122) or ch == "_" or ch == "-"
		out += ch if ok else "_"
	return out if out != "" else "ad"

func _cache_file_path(aid: String) -> String:
	return "%s/%s.img" % [CACHE_DIR, _safe_cache_key(aid)]

func _decode_image_bytes(body: PackedByteArray) -> ImageTexture:
	if body.size() <= 64:
		return null
	var img := Image.new()
	var ok: int = img.load_png_from_buffer(body)
	if ok != OK:
		ok = img.load_jpg_from_buffer(body)
	if ok != OK:
		ok = img.load_webp_from_buffer(body)
	if ok != OK:
		return null
	return ImageTexture.create_from_image(img)

func _load_disk_cache() -> void:
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)
	if not FileAccess.file_exists(CACHE_MANIFEST):
		return
	var f: FileAccess = FileAccess.open(CACHE_MANIFEST, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed as Dictionary
	if d.get("urls") is Dictionary:
		var raw_urls: Dictionary = d["urls"] as Dictionary
		for k in raw_urls.keys():
			_cached_urls[String(k)] = _normalize_img_url(String(raw_urls[k]))
	if d.get("ads") is Array and not (d["ads"] as Array).is_empty():
		ads = d["ads"] as Array
		_normalize_ads_list(ads)
	for a in ads:
		if a is Dictionary:
			var aid: String = String(a.get("id", ""))
			var iurl: String = String(a.get("image_url", "")).strip_edges()
			if aid == "" or not iurl.begins_with("http"):
				continue
			if String(_cached_urls.get(aid, "")) != iurl:
				continue
			var p: String = _cache_file_path(aid)
			if not FileAccess.file_exists(p):
				continue
			var bytes: PackedByteArray = FileAccess.get_file_as_bytes(p)
			var tex: ImageTexture = _decode_image_bytes(bytes)
			if tex != null:
				_tex_cache[aid] = tex

func _save_disk_manifest() -> void:
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)
	var f: FileAccess = FileAccess.open(CACHE_MANIFEST, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"ads": ads, "urls": _cached_urls}))
	f.close()

func _save_disk_image(aid: String, url: String, body: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)
	var f: FileAccess = FileAccess.open(_cache_file_path(aid), FileAccess.WRITE)
	if f != null:
		f.store_buffer(body)
		f.close()
		_cached_urls[aid] = url
		_save_disk_manifest()

func _seed_fallback() -> void:
	if not ads.is_empty():
		return
	ads = [
		{
			"id": "dummy_nufat_id",
			"title": "NUFAT.ID · DIGITAL STUDIO",
			"subtitle": "Kunjungi nufat.id untuk update The Cup Tip, turnamen, & kerja sama sponsor!",
			"placement": "all",
			"image_url": IMAGE_PROXY_BASE + "/1eKKHWYP6w1SHDQRy14yvgbTTHTVNHGlb",
			"click_url": "https://nufat.id",
			"reward_coins": 250,
		},
		{
			"id": "dummy_thecuptip",
			"title": "THE CUP TIP · 5v5 ARENA",
			"subtitle": "Mainkan 15 mode seru: Cup Ball 5v5, Cup Racing, Battle Royale 100P, & Mabar Online!",
			"placement": "all",
			"image_url": IMAGE_PROXY_BASE + "/1f8KseyaQXD5QOwkazYmCHRSNMOixT9d7",
			"click_url": "https://tmminunion.github.io/crate-buddies/",
			"reward_coins": 250,
		},
		{
			"id": "dummy_bungtemin",
			"title": "BUNGTEMIN.NET · COMMUNITY",
			"subtitle": "Portal komunitas & layanan digital terintegrasi — kunjungi bungtemin.net!",
			"placement": "all",
			"image_url": IMAGE_PROXY_BASE + "/1Q_8hq-1F_Eh5_CHQ0Vgj4fSGh2wJFJnv",
			"click_url": "https://bungtemin.net",
			"reward_coins": 250,
		},
		{
			"id": "dummy_mabar_online",
			"title": "MABAR ONLINE · OPEN ROOM",
			"subtitle": "Gabung Open Room TDM & mode Spectator langsung bareng teman tanpa biaya!",
			"placement": "all",
			"image_url": IMAGE_PROXY_BASE + "/1N9tkWP6G0rmQVYbqKFUXMJh55nMfXzNY",
			"click_url": "https://tmminunion.github.io/crate-buddies/",
			"reward_coins": 250,
		},
		{
			"id": "dummy_spot_welding_gp",
			"title": "SPOT WELDING GP · CUP RACING",
			"subtitle": "Uji kecepatan drift di 4 sirkuit ekstrem: Island, Canyon, Factory, & Arctic!",
			"placement": "all",
			"image_url": IMAGE_PROXY_BASE + "/17AafFfEisKRO7xA5q2NNqpEsg85GH8-J",
			"click_url": "https://tmminunion.github.io/crate-buddies/",
			"reward_coins": 250,
		},
	]
	for a in ads:
		var aid: String = String(a["id"])
		var iurl: String = String(a["image_url"])
		if not _tex_cache.has(aid) and String(_cached_urls.get(aid, "")) == iurl:
			var p: String = _cache_file_path(aid)
			if FileAccess.file_exists(p):
				var tex: ImageTexture = _decode_image_bytes(FileAccess.get_file_as_bytes(p))
				if tex != null:
					_tex_cache[aid] = tex

func fetch_ads(placement: String = "all") -> void:
	if _http_list == null:
		return
	_http_list.cancel_request()
	var url: String = "%s/api/ads?placement=%s" % [api_base.trim_suffix("/"), placement.uri_encode()]
	var err: int = _http_list.request(url)
	if err != OK:
		_list_synced = true

func _on_list_done(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_list_synced = true
	if code != 200:
		_seed_fallback()
		_queue_images()
		ads_loaded.emit(ads)
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if parsed is Dictionary and parsed.get("ads") is Array and not (parsed["ads"] as Array).is_empty():
		ads = parsed["ads"] as Array
		_normalize_ads_list(ads)
		for a in ads:
			if a is Dictionary:
				var aid: String = String(a.get("id", ""))
				var iurl: String = String(a.get("image_url", "")).strip_edges()
				if aid != "" and _tex_cache.has(aid) and String(_cached_urls.get(aid, "")) != iurl:
					_tex_cache.erase(aid)
		_save_disk_manifest()
		_queue_images()
	else:
		_seed_fallback()
		_queue_images()
	_refresh_billboards()
	ads_loaded.emit(ads)

func _queue_images() -> void:
	for a in ads:
		if a is Dictionary:
			var aid: String = String(a.get("id", ""))
			var iurl: String = _normalize_img_url(String(a.get("image_url", "")))
			if aid != "" and iurl.begins_with("http") and not _tex_cache.has(aid):
				var already: bool = (_img_busy_id == aid)
				if not already:
					for q in _img_queue:
						if String(q.get("id", "")) == aid:
							already = true
							break
				if not already:
					_img_queue.append({"id": aid, "url": iurl})
	_pump_img_queue()

func _pump_img_queue() -> void:
	if _img_busy_id != "" or _img_queue.is_empty() or _http_img == null:
		return
	var item: Dictionary = _img_queue.pop_front()
	_img_busy_id = String(item["id"])
	_img_busy_url = String(item["url"])
	var err: int = _http_img.request(_img_busy_url)
	if err != OK:
		_img_busy_id = ""
		_img_busy_url = ""
		_pump_img_queue()

func _on_img_done(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var aid: String = _img_busy_id
	var img_url: String = _img_busy_url
	_img_busy_id = ""
	_img_busy_url = ""
	if code == 200 and body.size() > 64:
		var tex: ImageTexture = _decode_image_bytes(body)
		if tex != null:
			_tex_cache[aid] = tex
			_save_disk_image(aid, img_url, body)
			texture_ready.emit(aid, tex)
			_refresh_billboards()
	_pump_img_queue()

func is_initial_sync_done() -> bool:
	return _list_synced and _img_busy_id == "" and _img_queue.is_empty()

func get_sync_counts() -> Vector2i:
	var total: int = 0
	var loaded: int = 0
	for a in ads:
		if a is Dictionary:
			var aid: String = String(a.get("id", ""))
			var iurl: String = String(a.get("image_url", "")).strip_edges()
			if aid != "" and iurl.begins_with("http"):
				total += 1
				if _tex_cache.has(aid):
					loaded += 1
	return Vector2i(loaded, total)

func get_sync_status_text() -> String:
	if not _list_synced:
		return "Sinkronisasi data server..."
	var c: Vector2i = get_sync_counts()
	if not is_initial_sync_done() and c.y > 0:
		return "Sinkronisasi banner (%d/%d)..." % [c.x, c.y]
	if c.y > 0:
		return "Cache lokal siap (%d/%d banner)" % [c.x, c.y]
	return "Data server siap"

func pick_ad(placement: String = "lobby") -> Dictionary:
	_seed_fallback()
	var pool: Array = []
	for a in ads:
		if a is Dictionary:
			var pl: String = String(a.get("placement", "all"))
			if pl == "all" or pl == placement:
				pool.append(a)
	if pool.is_empty():
		pool = ads
	_rr_idx = (_rr_idx + 1) % pool.size()
	return pool[_rr_idx]

func _pick_billboard_ad(placement: String = "billboard") -> Dictionary:
	var pool: Array = []
	for a in ads:
		if a is Dictionary:
			var pl: String = String(a.get("placement", "all"))
			var iurl: String = String(a.get("image_url", "")).strip_edges()
			if (pl == "all" or pl == placement) and iurl.begins_with("http"):
				pool.append(a)
	if pool.is_empty():
		return {}
	_billboard_rr = (_billboard_rr + 1) % pool.size()
	return pool[_billboard_rr]

func get_texture(ad_id: String) -> Texture2D:
	return _tex_cache.get(ad_id, null) as Texture2D

func get_billboard_items(placement: String = "billboard") -> Array:
	var out: Array = []
	for a in ads:
		if a is Dictionary:
			var pl: String = String(a.get("placement", "all"))
			var aid: String = String(a.get("id", ""))
			if (pl == "all" or pl == placement) and aid != "" and _tex_cache.has(aid):
				out.append({
					"id": aid,
					"tex": _tex_cache[aid] as Texture2D,
					"title": String(a.get("title", "")),
				})
	return out

func mark_billboard_impression(ad_id: String, placement: String = "billboard") -> void:
	if ad_id == "":
		return
	var key: String = "%s:%s" % [placement, ad_id]
	if not _session_impressions.has(key):
		_session_impressions[key] = true
		track_event(ad_id, "impression")

func track_event(ad_id: String, ev: String) -> void:
	if _http_track == null or ad_id == "":
		return
	_track_queue.append({"ad_id": ad_id, "event": ev})
	_pump_track_queue()

func _pump_track_queue() -> void:
	if _track_busy or _track_queue.is_empty() or _http_track == null:
		return
	var item: Dictionary = _track_queue.pop_front()
	_track_busy = true
	var headers := PackedStringArray(["Content-Type: application/json"])
	var payload: String = JSON.stringify({
		"action": "track",
		"ad_id": String(item["ad_id"]),
		"event": String(item["event"]),
	})
	var err: int = _http_track.request(api_base.trim_suffix("/") + "/api/ads", headers, HTTPClient.METHOD_POST, payload)
	if err != OK:
		_track_busy = false
		_pump_track_queue()

func _on_track_done(_result: int, _code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_track_busy = false
	_pump_track_queue()

# Helper modular untuk menempelkan gambar sponsor ke papan LED 3D di arena (Cup Ball / Cup Racing / TDM).
# - Otomatis menunggu jika gambar baru selesai diunduh setelah arena muncul.
# - Otomatis menyembunyikan fallback_nodes (mis. Label3D default) saat tekstur sponsor aktif.
# - Aman jika arena ditutup / node sudah di-free (dicek dengan is_instance_valid).
func apply_to_billboard(mesh_inst: MeshInstance3D, placement: String = "billboard", fallback_nodes: Array = [], extra_meshes: Array = []) -> void:
	if mesh_inst == null:
		return
	var meshes: Array = [mesh_inst]
	for em in extra_meshes:
		if em is MeshInstance3D:
			meshes.append(em)
	var ad: Dictionary = _pick_billboard_ad(placement)
	var aid: String = String(ad.get("id", ""))
	var binding: Dictionary = {
		"meshes": meshes,
		"fallback": fallback_nodes,
		"placement": placement,
		"ad_id": aid,
		"applied": false,
	}
	_billboard_bindings.append(binding)
	_try_apply_binding(binding)

func _refresh_billboards() -> void:
	var alive: Array = []
	for b in _billboard_bindings:
		var meshes: Array = b.get("meshes", [])
		var has_valid: bool = false
		for m in meshes:
			if is_instance_valid(m):
				has_valid = true
				break
		if not has_valid:
			continue
		if not bool(b.get("applied", false)):
			_try_apply_binding(b)
		alive.append(b)
	_billboard_bindings = alive

func _try_apply_binding(b: Dictionary) -> void:
	var aid: String = String(b.get("ad_id", ""))
	if aid == "":
		var ad: Dictionary = _pick_billboard_ad(String(b.get("placement", "billboard")))
		aid = String(ad.get("id", ""))
		b["ad_id"] = aid
	if aid == "":
		return
	var tex: Texture2D = get_texture(aid)
	if tex == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.emission_enabled = true
	mat.emission_texture = tex
	mat.emission_energy_multiplier = 0.72
	mat.roughness = 0.22
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for m in (b.get("meshes", []) as Array):
		if is_instance_valid(m):
			var mi := m as MeshInstance3D
			mi.material_override = mat
			mi.visible = true
	for fn in (b.get("fallback", []) as Array):
		if is_instance_valid(fn) and fn is Node3D:
			(fn as Node3D).visible = false
	b["applied"] = true
	var key: String = "%s:%s" % [String(b.get("placement", "billboard")), aid]
	if not _session_impressions.has(key):
		_session_impressions[key] = true
		track_event(aid, "impression")
