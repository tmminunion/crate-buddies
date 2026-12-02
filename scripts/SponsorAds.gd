extends Node
# SponsorAds.gd — Sistem Iklan Mandiri (Self-Hosted Sponsor & House Ads) untuk The Cup Tip.
# - 100% bebas SDK berat & bebas risiko invalid traffic AdMob.
# - Mengambil kampanye aktif dari /api/ads (fallback otomatis ke house promo saat offline).
# - Mendukung Rewarded Sponsor Card di Lobi + 3D Billboard Sponsor di dalam arena.

signal ads_loaded(ads: Array)
signal texture_ready(ad_id: String, tex: Texture2D)

const DEFAULT_API_BASE: String = "https://thecuptip-ranking.vercel.app"

var api_base: String = DEFAULT_API_BASE
var ads: Array = []
var _tex_cache: Dictionary = {}   # ad_id -> Texture2D
var _http_list: HTTPRequest = null
var _http_track: HTTPRequest = null
var _http_img: HTTPRequest = null
var _img_queue: Array = []
var _img_busy_id: String = ""
var _rr_idx: int = 0

func _ready() -> void:
	_http_list = HTTPRequest.new()
	add_child(_http_list)
	_http_list.request_completed.connect(_on_list_done)

	_http_track = HTTPRequest.new()
	add_child(_http_track)

	_http_img = HTTPRequest.new()
	add_child(_http_img)
	_http_img.request_completed.connect(_on_img_done)

	_seed_fallback()
	fetch_ads()

func _seed_fallback() -> void:
	if not ads.is_empty():
		return
	ads = [{
		"id": "nufat_house_01",
		"title": "THE CUP TIP · OFFICIAL PORTAL",
		"subtitle": "Kunjungi nufat.id/thecuptip untuk info turnamen, update season, & slot iklan sponsor!",
		"placement": "all",
		"image_url": "",
		"click_url": "https://nufat.id/thecuptip",
		"reward_coins": 250,
	}]

func fetch_ads(placement: String = "all") -> void:
	if _http_list == null:
		return
	_http_list.cancel_request()
	var url: String = "%s/api/ads?placement=%s" % [api_base.trim_suffix("/"), placement.uri_encode()]
	_http_list.request(url)

func _on_list_done(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if code != 200:
		_seed_fallback()
		ads_loaded.emit(ads)
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if parsed is Dictionary and parsed.get("ads") is Array and not (parsed["ads"] as Array).is_empty():
		ads = parsed["ads"] as Array
		_queue_images()
	else:
		_seed_fallback()
	ads_loaded.emit(ads)

func _queue_images() -> void:
	for a in ads:
		if a is Dictionary:
			var aid: String = String(a.get("id", ""))
			var iurl: String = String(a.get("image_url", "")).strip_edges()
			if aid != "" and iurl.begins_with("http") and not _tex_cache.has(aid):
				_img_queue.append({"id": aid, "url": iurl})
	_pump_img_queue()

func _pump_img_queue() -> void:
	if _img_busy_id != "" or _img_queue.is_empty() or _http_img == null:
		return
	var item: Dictionary = _img_queue.pop_front()
	_img_busy_id = String(item["id"])
	var err: int = _http_img.request(String(item["url"]))
	if err != OK:
		_img_busy_id = ""
		_pump_img_queue()

func _on_img_done(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var aid: String = _img_busy_id
	_img_busy_id = ""
	if code == 200 and body.size() > 64:
		var img := Image.new()
		var ok: int = img.load_png_from_buffer(body)
		if ok != OK:
			ok = img.load_jpg_from_buffer(body)
		if ok != OK:
			ok = img.load_webp_from_buffer(body)
		if ok == OK:
			var tex := ImageTexture.create_from_image(img)
			_tex_cache[aid] = tex
			texture_ready.emit(aid, tex)
	_pump_img_queue()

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

func get_texture(ad_id: String) -> Texture2D:
	return _tex_cache.get(ad_id, null) as Texture2D

func track_event(ad_id: String, ev: String) -> void:
	if _http_track == null or ad_id == "":
		return
	var headers := PackedStringArray(["Content-Type: application/json"])
	var payload: String = JSON.stringify({"action": "track", "ad_id": ad_id, "event": ev})
	_http_track.request(api_base.trim_suffix("/") + "/api/ads", headers, HTTPClient.METHOD_POST, payload)

# Helper modular untuk menempelkan gambar sponsor ke papan LED 3D di arena (Cup Ball / Cup Racing / TDM)
func apply_to_billboard(mesh_inst: MeshInstance3D, placement: String = "billboard") -> void:
	if mesh_inst == null:
		return
	var ad: Dictionary = pick_ad(placement)
	var aid: String = String(ad.get("id", ""))
	var tex: Texture2D = get_texture(aid)
	if tex != null:
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.emission_enabled = true
		mat.emission_texture = tex
		mat.emission_energy_multiplier = 0.65
		mat.roughness = 0.25
		mesh_inst.material_override = mat
		track_event(aid, "impression")
