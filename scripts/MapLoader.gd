extends RefCounted
# MapLoader.gd — memuat definisi peta dari res://maps/<id>.json (satu file per peta).
# Menambah peta = menambah satu file JSON di folder maps/ (lihat PLAN.md bagian "Sistem Peta").
#
# Pemakaian:
#   const MapLoader = preload("res://scripts/MapLoader.gd")
#   var ids: Array = MapLoader.list_ids()          # urut berdasarkan "order" lalu id
#   var def: Dictionary = MapLoader.load_map("island")
#   var col: Color = MapLoader.color(def["palette"]["g1"])

const DIR: String = "res://maps"
const DLC_DIR: String = "user://dlc/maps"
const DEFAULT_ID: String = "island"
const BUILTIN_IDS: Array = ["island", "canyon", "factory"]   # cadangan jika folder gagal dibaca
const PALETTE_KEYS: Array = ["g1", "g2", "sand", "rock", "high", "bed", "road", "roadedge", "plaza", "center", "water", "outer"]

static var _cache: Dictionary = {}
static var _ids_cache: Array = []

static func clear_cache() -> void:
	_cache.clear()
	_ids_cache.clear()

static func validate_json_text(txt: String) -> String:
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return "JSON peta bukan objek Dictionary"
	var def: Dictionary = _merge(_defaults(), parsed as Dictionary)
	return validate(def)

# nilai bawaan; field yang tidak ada di JSON diisi dari sini
static func _defaults() -> Dictionary:
	return {
		"version": 1,
		"order": 100,
		"menu": {"name": "Peta", "desc": "", "sky": [0.28, 0.68, 0.96], "ground": [0.30, 0.62, 0.27]},
		"arena": {"half_x": 72.0, "half_z": 51.0, "cell": 2.0},
		"water_y": -0.55,
		"bases": [[0.0, -35.0], [54.0, 0.0], [0.0, 35.0], [-54.0, 0.0]],
		"base_flat_r": 13.0,
		"base_blend_r": 23.0,
		"center": {"height": 2.4, "flat_r": 7.0, "blend_r": 20.0},
		"terrain": {"seed": 1, "amp": 0.9, "freq": 0.05, "rim": 6.5, "land_h": 0.75, "flat_h": 0.6, "terrace_step": 0.0, "terrace_amt": 0.0, "clump": 0.6},
		"lakes": [],
		"hills": [],
		"roads": [[0, 1], [1, 2], [2, 3], [3, 0], [0, 2], [1, 3]],
		"palette": {},
		"environment": {
			"sky_top": [0.18, 0.42, 0.72], "sky_hor": [0.66, 0.80, 0.90],
			"sun_col": [1.0, 0.94, 0.84], "sun_energy": 0.82,
			"amb_col": [0.56, 0.68, 0.82], "amb_energy": 0.46,
			"fill_col": [0.62, 0.78, 1.0], "fog_col": [0.68, 0.80, 0.90],
			"grade_tint": [1.0, 0.98, 0.94],
		},
		"props": [],
	}

# ---------------------------------------------------------------- daftar peta
static func _scan_dir_ids(dir_path: String, seen: Dictionary, out: Array) -> void:
	var da := DirAccess.open(dir_path)
	if da == null:
		return
	for fn in da.get_files():
		var f: String = fn
		if f.ends_with(".remap"):
			f = f.trim_suffix(".remap")
		if f.ends_with(".json"):
			var mid: String = f.trim_suffix(".json")
			if mid != "" and not seen.has(mid):
				seen[mid] = true
				out.append(mid)

static func list_ids() -> Array:
	if not _ids_cache.is_empty():
		return _ids_cache
	var seen: Dictionary = {}
	var found: Array = []
	_scan_dir_ids(DIR, seen, found)
	if found.is_empty():
		for bid in BUILTIN_IDS:
			seen[String(bid)] = true
			found.append(String(bid))
	_scan_dir_ids(DLC_DIR, seen, found)
	var entries: Array = []
	for id in found:
		var d: Dictionary = load_map(String(id))
		if d.is_empty() or String(d.get("id", "")) != String(id):
			continue   # peta rusak (jatuh ke fallback) tidak ditampilkan
		entries.append({"id": String(id), "order": int(d["order"])})
	entries.sort_custom(func(a, b):
		if a["order"] != b["order"]:
			return a["order"] < b["order"]
		return String(a["id"]) < String(b["id"]))
	for e in entries:
		_ids_cache.append(e["id"])
	if _ids_cache.is_empty():
		_ids_cache = [DEFAULT_ID]
	return _ids_cache

# ---------------------------------------------------------------- muat satu peta
static func _try_load_file(path: String, id: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var txt: String = FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("MapLoader: JSON peta tidak valid: " + path)
		return {}
	var def: Dictionary = _merge(_defaults(), parsed as Dictionary)
	def["id"] = id
	var err: String = validate(def)
	if err != "":
		push_error("MapLoader: peta '%s' ditolak (%s): %s" % [id, path, err])
		return {}
	return def

static func load_map(id: String) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	var dlc_path: String = "%s/%s.json" % [DLC_DIR, id]
	var def: Dictionary = _try_load_file(dlc_path, id)
	if def.is_empty():
		var path: String = "%s/%s.json" % [DIR, id]
		if not FileAccess.file_exists(path):
			push_warning("MapLoader: file peta tidak ada: " + path)
			return _fallback(id)
		def = _try_load_file(path, id)
		if def.is_empty():
			return _fallback(id)
	_cache[id] = def
	return def

static func _fallback(id: String) -> Dictionary:
	if id != DEFAULT_ID:
		return load_map(DEFAULT_ID)
	return {}

# gabung rekursif: nilai dari src menimpa dst; array/skalar diganti utuh
static func _merge(dst: Dictionary, src: Dictionary) -> Dictionary:
	var out: Dictionary = dst.duplicate(true)
	for k in src.keys():
		if out.has(k) and typeof(out[k]) == TYPE_DICTIONARY and typeof(src[k]) == TYPE_DICTIONARY:
			out[k] = _merge(out[k], src[k])
		else:
			out[k] = src[k]
	return out

# kembalikan "" jika valid, selain itu pesan kesalahan
static func validate(def: Dictionary) -> String:
	var bases: Array = def["bases"]
	if bases.size() != 4:
		return "bases harus 4 titik [x, z]"
	for b in bases:
		if typeof(b) != TYPE_ARRAY or (b as Array).size() < 2:
			return "tiap base harus [x, z]"
	var ar: Dictionary = def["arena"]
	if float(ar["half_x"]) < 30.0 or float(ar["half_z"]) < 20.0 or float(ar["cell"]) < 0.5:
		return "ukuran arena terlalu kecil"
	for lk in def["lakes"]:
		if typeof(lk) != TYPE_ARRAY or (lk as Array).size() < 5:
			return "danau harus [cx, cz, rx, rz, kedalaman]"
	for hl in def["hills"]:
		if typeof(hl) != TYPE_ARRAY or (hl as Array).size() < 7:
			return "bukit harus [cx, cz, rx, rz, tinggi, rata, rotasi]"
	var pal: Dictionary = def["palette"]
	for k in PALETTE_KEYS:
		if not pal.has(k):
			return "palet kekurangan warna: " + String(k)
	for pr in def["roads"]:
		if typeof(pr) != TYPE_ARRAY or (pr as Array).size() < 2:
			return "jalan harus [tim_a, tim_b]"
		if int(pr[0]) < 0 or int(pr[0]) > 3 or int(pr[1]) < 0 or int(pr[1]) > 3:
			return "indeks tim jalan harus 0..3"
	for pp in def["props"]:
		if typeof(pp) != TYPE_DICTIONARY or not (pp as Dictionary).has("parts"):
			return "tiap prop butuh daftar parts"
	return ""

# ---------------------------------------------------------------- util konversi
static func color(v, fallback: Color = Color.WHITE) -> Color:
	if typeof(v) == TYPE_ARRAY:
		var a: Array = v
		if a.size() >= 4:
			return Color(float(a[0]), float(a[1]), float(a[2]), float(a[3]))
		if a.size() == 3:
			return Color(float(a[0]), float(a[1]), float(a[2]))
	return fallback

static func vec3(v, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	if typeof(v) == TYPE_ARRAY and (v as Array).size() >= 3:
		var a: Array = v
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback

static func colors(v: Array) -> Array:
	var out: Array = []
	for c in v:
		out.append(color(c))
	return out

# peta untuk Battle Royale: pulau 1.35x lebih luas, dengan bukit tambahan agar tidak datar
# setengah sisi pulau Battle Royale (unit); 500 = pulau 1000 x 1000
const BR_HALF: float = 500.0

static func scale_for_br(raw_def: Dictionary) -> Dictionary:
	# Pulau BR lebih luas: semua elemen medan ikut diperbesar (jangan buang parameter ke-5 dst.
	# seperti kedalaman danau), lalu ditambah bukit/punggungan agar tidak datar.
	var d: Dictionary = raw_def.duplicate(true)
	var base_half: float = float(d["arena"]["half_x"]) if d.has("arena") else 55.0
	var sc: float = BR_HALF / maxf(base_half, 1.0)   # pulau BR selalu +-BR_HALF, tidak ikut mengecil bila peta TDM diubah
	if d.has("arena"):
		d["arena"]["half_x"] = float(d["arena"]["half_x"]) * sc
		d["arena"]["half_z"] = float(d["arena"]["half_z"]) * sc
		d["arena"]["cell"] = 6.5
	if d.has("bases"):
		var nb: Array = []
		for b in d["bases"]:
			nb.append([float(b[0]) * sc, float(b[1]) * sc])
		d["bases"] = nb
	var half: float = float(d["arena"]["half_x"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7741 + int(d["terrain"]["seed"])

	# --- danau: yang asli (diperbesar & diperdalam) + danau acak + 2 sungai berkelok
	var lakes: Array = []
	if d.has("lakes"):
		for l in d["lakes"]:
			var l2: Array = (l as Array).duplicate()
			for k in range(mini(4, l2.size())):
				l2[k] = float(l2[k]) * sc
			if l2.size() >= 5:
				l2[4] = maxf(float(l2[4]) + 5.0, 9.0)
			lakes.append(l2)
			if lakes.size() >= 4:   # danau dikurangi: hanya 4 dari peta asli
				break
	var tries: int = 0
	var added: int = 0
	while added < 3 and tries < 700:
		tries += 1
		var lx: float = rng.randf_range(-0.8, 0.8) * half
		var lz: float = rng.randf_range(-0.8, 0.8) * half
		var lrx: float = rng.randf_range(28.0, 75.0)
		var lrz: float = lrx * rng.randf_range(0.55, 1.0)
		if Vector2(lx, lz).length() < 100.0:
			continue
		var lok: bool = true
		for l in lakes:
			if Vector2(lx, lz).distance_to(Vector2(float(l[0]), float(l[1]))) < (maxf(lrx, lrz) + maxf(float(l[2]), float(l[3]))) * 0.9:
				lok = false
				break
		if lok:
			lakes.append([lx, lz, lrx, lrz, rng.randf_range(9.0, 13.0)])
			added += 1
	for rv in range(1):
		var rp := Vector2(rng.randf_range(-0.7, 0.7) * half, rng.randf_range(-0.7, 0.7) * half)
		var ang: float = rng.randf() * TAU
		for st in range(9):
			ang += sin(float(st) * 0.7 + float(rv)) * 0.45
			rp += Vector2(cos(ang), sin(ang)) * 36.0
			if absf(rp.x) > half * 0.9 or absf(rp.y) > half * 0.9:
				break
			if rp.length() < 80.0:
				continue
			var rr: float = rng.randf_range(16.0, 24.0)
			lakes.append([rp.x, rp.y, rr, rr * rng.randf_range(0.7, 1.0), 10.0])
	d["lakes"] = lakes

	# --- bukit: yang asli + punggungan, gunung, dataran tinggi (mesa) tersebar deterministik
	var hills: Array = []
	if d.has("hills"):
		for h in d["hills"]:
			var h2: Array = (h as Array).duplicate()
			for k in range(mini(4, h2.size())):
				h2[k] = float(h2[k]) * sc
			h2[4] = float(h2[4]) * 1.2
			hills.append(h2)
	var target: int = mini(70, int(roundf(20.0 * (half / 118.0))))   # hasil simulasi: >80 bukit saling menumpuk jadi tebing >100 m
	var placed: int = 0
	tries = 0
	while placed < target and tries < 5000:
		tries += 1
		var hx: float = rng.randf_range(-0.9, 0.9) * half
		var hz: float = rng.randf_range(-0.9, 0.9) * half
		var kind: float = rng.randf()
		var rx: float = 0.0
		var rz: float = 0.0
		var hh: float = 0.0
		var flat: float = 0.0
		if kind < 0.50:       # bukit landai
			rx = rng.randf_range(38.0, 82.0)
			rz = rx * rng.randf_range(0.60, 1.0)
			hh = rng.randf_range(3.5, 7.5)
			flat = rng.randf_range(0.0, 0.22)
		elif kind < 0.78:     # punggungan memanjang alami
			rx = rng.randf_range(80.0, 150.0)
			rz = rx * rng.randf_range(0.48, 0.85)
			hh = rng.randf_range(6.0, 11.0)
			flat = rng.randf_range(0.0, 0.24)
		elif kind < 0.92:     # gunung lebar (lereng bisa didaki)
			rx = rng.randf_range(125.0, 195.0)
			rz = rx * rng.randf_range(0.65, 1.0)
			hh = rng.randf_range(8.0, 14.0)
			flat = rng.randf_range(0.0, 0.08)
		else:                 # dataran tinggi landai
			rx = rng.randf_range(65.0, 115.0)
			rz = rx * rng.randf_range(0.65, 1.0)
			hh = rng.randf_range(3.5, 6.0)
			flat = rng.randf_range(0.22, 0.40)
		if Vector2(hx, hz).length() < 30.0:
			continue
		var ok: bool = true
		if d.has("bases"):
			for b in d["bases"]:
				if Vector2(hx, hz).distance_to(Vector2(float(b[0]), float(b[1]))) < 34.0 + rx * 0.5:
					ok = false
					break
		if ok:
			for l in lakes:
				if Vector2(hx, hz).distance_to(Vector2(float(l[0]), float(l[1]))) < maxf(float(l[2]), float(l[3])) * 1.15 + rx * 0.45:
					ok = false
					break
		if not ok:
			continue
		hills.append([hx, hz, rx, rz, hh, flat, rng.randf_range(0.0, 3.14)])
		placed += 1
	d["hills"] = hills
	if d.has("terrain"):
		d["terrain"]["amp"] = float(d["terrain"]["amp"]) * 2.0
		d["terrain"]["freq"] = float(d["terrain"]["freq"]) * 0.38
		d["terrain"]["land_h"] = 2.2      # dasar daratan lebih tinggi: tanpa genangan liar, danau hanya yang direncanakan
		d["terrain"]["flat_h"] = 2.2
		d["terrain"]["floor"] = 0.9       # lembah dilandaikan di atas permukaan air
	if d.has("center"):
		d["center"]["height"] = 5.0       # bukit tengah pulau
		d["center"]["flat_r"] = 16.0
		d["center"]["blend_r"] = 70.0
	if d.has("props"):
		for pr in d["props"]:
			pr["count"] = int(round(float(pr["count"]) * 2.8))
	return d
