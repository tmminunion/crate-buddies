extends Node3D
# Sirkuit balapan arcade ala CTR dengan 4 layout terinspirasi sirkuit GP internasional:
#   - island:  Mandalika GP (sweeping S-curves + fast back straight)
#   - canyon:  Monza Temple of Speed (trek lurus panjang + Parabolica lebar)
#   - factory: Suzuka Flow (Esses ritmis lebar + Spoon sweeping curve)
#   - arctic:  Spa-Francorchamps (Kemmel straight + Pouhon double-apex)
# Dilengkapi smoothing spline otomatis agar setiap tikungan mulus, lebar, dan enak di-drift!

const CrateGoldModel: PackedScene = preload("res://assets/models/crate_gold.glb")
const MapLoader = preload("res://scripts/MapLoader.gd")
const TrackScenery = preload("res://modes/racing/TrackScenery.gd")
const TRACK_DIR: String = "res://modes/racing/tracks"

const ROAD_HALF_WIDTH: float = 8.4
const OFFROAD_LIMIT: float = 8.65   # road_half + 0.25m: sisakan ~1.4m dari pagar dalam agar bodi/roda mobil tidak pernah tembus pembatas
# Jumlah sampel kini adaptif (jarak antar-sampel ±SAMPLE_SPACING m, minimal MIN_SAMPLES) agar trek panjang tetap halus
const MIN_SAMPLES: int = 220
const SAMPLE_SPACING: float = 3.5
var SAMPLES: int = 220

const TRACK_THEMES: Dictionary = {
	"island": {
		"name": "Mandalika Island GP",
		"ground": Color(0.24, 0.58, 0.28),
		"road": Color(0.18, 0.20, 0.24),
		"curb_a": Color(0.92, 0.20, 0.20),
		"curb_b": Color(0.96, 0.96, 0.98),
		"prop_a": Color(0.16, 0.52, 0.22),
		"prop_b": Color(0.46, 0.34, 0.22),
		# Terinspirasi Mandalika: trek lurus utama -> T1 lebar -> S-curve mengalir -> back straight panjang
		"pts": [
			Vector3(0, 0, 74), Vector3(58, 0, 74), Vector3(106, 0, 56),
			Vector3(120, 0, 12), Vector3(96, 0, -28), Vector3(56, 0, -40),
			Vector3(24, 0, -72), Vector3(-28, 0, -82), Vector3(-84, 0, -64),
			Vector3(-114, 0, -20), Vector3(-104, 0, 34), Vector3(-62, 0, 68),
		],
	},
	"canyon": {
		"name": "Monza Canyon GP",
		"ground": Color(0.62, 0.66, 0.72),
		"road": Color(0.20, 0.22, 0.26),
		"curb_a": Color(0.98, 0.64, 0.12),
		"curb_b": Color(0.96, 0.96, 0.98),
		"prop_a": Color(0.42, 0.48, 0.56),
		"prop_b": Color(0.20, 0.64, 0.36),
		# Terinspirasi Monza: trek kecepatan tinggi, Curva Grande lebar, back straight & Parabolica mulus
		"pts": [
			Vector3(0, 0, 76), Vector3(72, 0, 76), Vector3(122, 0, 54),
			Vector3(132, 0, 4), Vector3(102, 0, -44), Vector3(44, 0, -64),
			Vector3(-24, 0, -74), Vector3(-88, 0, -64), Vector3(-124, 0, -24),
			Vector3(-118, 0, 32), Vector3(-76, 0, 70),
		],
	},
	"factory": {
		"name": "Suzuka Factory GP",
		"ground": Color(0.64, 0.69, 0.76),
		"road": Color(0.20, 0.23, 0.28),
		"curb_a": Color(0.18, 0.86, 1.0),
		"curb_b": Color(0.98, 0.80, 0.14),
		"prop_a": Color(0.32, 0.40, 0.52),
		"prop_b": Color(0.18, 0.78, 0.96),
		# Terinspirasi Suzuka: rangkaian Esses lebar yang ritmis -> Spoon sweeping curve -> straight cepat
		"pts": [
			Vector3(0, 0, 74), Vector3(64, 0, 74), Vector3(114, 0, 48),
			Vector3(112, 0, 2), Vector3(74, 0, -24), Vector3(84, 0, -68),
			Vector3(36, 0, -90), Vector3(-28, 0, -84), Vector3(-86, 0, -58),
			Vector3(-116, 0, -10), Vector3(-98, 0, 44), Vector3(-56, 0, 72),
		],
	},
	"arctic": {
		"name": "Spa Arctic GP",
		"ground": Color(0.80, 0.89, 0.96),
		"road": Color(0.24, 0.32, 0.44),
		"curb_a": Color(0.16, 0.58, 0.98),
		"curb_b": Color(0.96, 0.98, 1.0),
		"prop_a": Color(0.66, 0.82, 0.96),
		"prop_b": Color(0.22, 0.48, 0.56),
		# Terinspirasi Spa-Francorchamps: aliran cepat Eau Rouge -> Kemmel straight -> Pouhon double-apex lebar
		"pts": [
			Vector3(0, 0, 78), Vector3(62, 0, 76), Vector3(116, 0, 46),
			Vector3(124, 0, -8), Vector3(96, 0, -56), Vector3(44, 0, -86),
			Vector3(-18, 0, -76), Vector3(-76, 0, -82), Vector3(-120, 0, -44),
			Vector3(-118, 0, 16), Vector3(-84, 0, 62), Vector3(-42, 0, 76),
		],
	},
}

var track_id: String = "island"
var points: PackedVector3Array = PackedVector3Array()
var tangents: PackedVector3Array = PackedVector3Array()
var rights: PackedVector3Array = PackedVector3Array()
var jump_ramps: Array = []   # Array of {pos: Vector3, dir: Vector3, radius: float} (S7)
var boost_pads: Array = []   # Array of {pos: Vector3, dir: Vector3, radius: float}
var magnet_strips: Array = []   # R6: Array of {a: int, b: int} rentang sampel strip boost magnet
var item_boxes: Array = []   # Array of {node: Node3D, pos: Vector3, cooldown: float}

var _anim_t: float = 0.0

# Data 3D per sampel (format trek v2). Trek lama (hanya [x,z]) -> tinggi 0 & lebar standar
var heights: PackedFloat32Array = PackedFloat32Array()   # tinggi permukaan jalan (y)
var widths: PackedFloat32Array = PackedFloat32Array()    # setengah lebar jalan
var slopes: PackedFloat32Array = PackedFloat32Array()    # kemiringan dy/ds (+ = menanjak)
var section_kind: PackedStringArray = PackedStringArray()  # "", "bridge", "tunnel", "jump", "ramp" (visual: fitur F3+)
var track_length: float = 0.0
var ground_y: float = 0.0                    # permukaan tanah/air dasar (di bawah jembatan)
var tunnel_runs: Array = []                  # Array[Array[int]] indeks sampel tiap terowongan
var has_tunnel: bool = false
var bridge_runs: Array = []                  # Array[Array[int]] indeks sampel tiap jembatan
var _water_nodes: Array = []                 # MeshInstance3D air (bergoyang pelan)

var _active_name: String = "Mandalika Island GP"

# Variasi trek (tracks/<id>.json dengan "variant": true dan daftar "maps") yang bisa dipilih untuk peta tertentu.
# Hasil: [{"id": "hill_loop", "name": "HILL LOOP 3D"}, ...] (trek klasik = id peta, tidak termasuk daftar ini)
static var _variant_cache: Dictionary = {}

static func list_variants(map_key: String) -> Array:
	if _variant_cache.has(map_key):
		return _variant_cache[map_key]
	var out: Array = []
	var da := DirAccess.open(TRACK_DIR)
	if da != null:
		var files: Array = Array(da.get_files())
		files.sort()
		for fn in files:
			var f: String = String(fn)
			if f.ends_with(".remap"):
				f = f.trim_suffix(".remap")
			if not f.ends_with(".json"):
				continue
			var parsed = JSON.parse_string(FileAccess.get_file_as_string("%s/%s" % [TRACK_DIR, f]))
			if typeof(parsed) != TYPE_DICTIONARY:
				continue
			var d: Dictionary = parsed
			if bool(d.get("variant", false)) and (d.get("maps", []) as Array).has(map_key):
				out.append({"id": f.trim_suffix(".json"), "name": String(d.get("menu_name", d.get("name", f)))})
	_variant_cache[map_key] = out
	return out

func _load_track_cfg(key: String, theme_key: String = "") -> Dictionary:
	if theme_key == "":
		theme_key = key
	var dlc_path: String = "user://dlc/tracks/%s.json" % key
	var path: String = dlc_path if FileAccess.file_exists(dlc_path) else ("%s/%s.json" % [TRACK_DIR, key])
	var has_custom: bool = FileAccess.file_exists(path)
	if not has_custom:
		path = "%s/island.json" % TRACK_DIR
	if FileAccess.file_exists(path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(parsed) == TYPE_DICTIONARY:
			var d: Dictionary = parsed
			var pts_v: Array = []
			var wd_v: Array = []
			for pt in d.get("pts", []):
				# v1: [x, z]   v2: [x, z, y, setengah_lebar]
				pts_v.append(Vector3(float(pt[0]), float(pt[2]) if pt.size() > 2 else 0.0, float(pt[1])))
				wd_v.append(float(pt[3]) if pt.size() > 3 else ROAD_HALF_WIDTH)
			var mdef: Dictionary = MapLoader.load_map(theme_key)
			var themed: bool = bool(d.get("variant", false))   # variasi trek: warna tanah & tema mengikuti peta terpilih
			var own_look: bool = has_custom and not themed
			var g_col: Color = MapLoader.color(d.get("ground", []), Color(0.24, 0.58, 0.28)) if own_look else MapLoader.color(mdef["menu"]["ground"], Color(0.24, 0.58, 0.28))
			var tname: String = String(d.get("name", key.capitalize() + " GP")) if own_look else (String(mdef["menu"]["name"]) + (" · " + String(d.get("name", "")) if themed else " GP"))
			return {
				"name": tname,
				"ground": g_col,
				"road": MapLoader.color(d.get("road", [0.18, 0.20, 0.24])),
				"curb_a": MapLoader.color(d.get("curb_a", [0.92, 0.20, 0.20])),
				"curb_b": MapLoader.color(d.get("curb_b", [0.96, 0.96, 0.98])),
				"prop_a": MapLoader.color(d.get("prop_a", [0.16, 0.52, 0.22])),
				"prop_b": MapLoader.color(d.get("prop_b", [0.46, 0.34, 0.22])),
				"pts": pts_v,
				"wd": wd_v,
				"sections": d.get("sections", []),
			}
	return TRACK_THEMES.get(key, TRACK_THEMES["island"])

# key = id file trek (tracks/<key>.json); theme_key = peta untuk tema (air, dekor, warna) — default sama dengan key
func build_track(key: String, theme_key: String = "") -> void:
	if theme_key == "":
		theme_key = key
	track_id = key
	var cfg: Dictionary = _load_track_cfg(key, theme_key)
	_active_name = String(cfg.get("name", "GP Circuit"))
	var ctrl_pts: Array = cfg["pts"]
	_sample_closed_spline(ctrl_pts, cfg.get("wd", []), cfg.get("sections", []))
	_build_ground(cfg["ground"])
	_build_road_mesh(cfg["road"], cfg["curb_a"], cfg["curb_b"])
	_build_bridges(theme_key, cfg["curb_a"])
	_build_neon(cfg["curb_a"])
	_build_jump_ramps(cfg["curb_a"])
	_build_start_arch()
	_build_boost_pads()
	_build_magnet_strips()
	_build_item_boxes()
	# dekor tepi jalan kini dibangun TrackScenery.gd (MultiMesh, hemat draw call di HP)
	var scenery := TrackScenery.new()
	add_child(scenery)
	scenery.setup(points, tangents, rights, theme_key, cfg["ground"], cfg["prop_a"], cfg["prop_b"], cfg["curb_a"], widths, section_kind, ground_y)

func _catmull_rom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2: float = t * t
	var t3: float = t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)

func _catmull_f(p0: float, p1: float, p2: float, p3: float, t: float) -> float:
	var t2: float = t * t
	var t3: float = t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)

# titik spline pada parameter u (0..n); y ikut diinterpolasi dari titik kontrol
func _spline_at(ctrl: Array, u: float) -> Vector3:
	var n: int = ctrl.size()
	var seg: int = int(floor(u)) % n
	var t: float = u - floor(u)
	return _catmull_rom(ctrl[(seg - 1 + n) % n], ctrl[seg], ctrl[(seg + 1) % n], ctrl[(seg + 2) % n], t)

func _width_at(wd: Array, u: float, n: int) -> float:
	if wd.size() != n:
		return ROAD_HALF_WIDTH
	var seg: int = int(floor(u)) % n
	var t: float = u - floor(u)
	var w: float = _catmull_f(float(wd[(seg - 1 + n) % n]), float(wd[seg]), float(wd[(seg + 1) % n]), float(wd[(seg + 2) % n]), t)
	return clampf(w, 4.5, 16.0)

func _sample_closed_spline(ctrl: Array, wd: Array = [], secs: Array = []) -> void:
	points.clear()
	tangents.clear()
	rights.clear()
	heights = PackedFloat32Array()
	widths = PackedFloat32Array()
	slopes = PackedFloat32Array()
	var n: int = ctrl.size()

	# panjang horizontal perkiraan -> jumlah sampel adaptif
	var est_len: float = 0.0
	var prev_pt: Vector3 = _spline_at(ctrl, 0.0)
	var steps: int = n * 8
	for k in range(1, steps + 1):
		var cur_pt: Vector3 = _spline_at(ctrl, float(k) / float(steps) * float(n))
		est_len += Vector2(cur_pt.x - prev_pt.x, cur_pt.z - prev_pt.z).length()
		prev_pt = cur_pt
	track_length = est_len
	SAMPLES = maxi(MIN_SAMPLES, int(ceil(est_len / SAMPLE_SPACING)))

	for i in range(SAMPLES):
		var u: float = float(i) / float(SAMPLES) * float(n)
		points.append(_spline_at(ctrl, u))
		widths.append(_width_at(wd, u, n))

	# 4 pass Laplacian smoothing agar tidak ada satu pun tikungan patah / terlalu tajam (tinggi & lebar ikut halus)
	for _pass in range(4):
		var sm := PackedVector3Array()
		sm.resize(SAMPLES)
		var sw := PackedFloat32Array()
		sw.resize(SAMPLES)
		for i in range(SAMPLES):
			var pi: int = (i - 1 + SAMPLES) % SAMPLES
			var ni: int = (i + 1) % SAMPLES
			sm[i] = points[i] * 0.5 + (points[pi] + points[ni]) * 0.25
			sw[i] = widths[i] * 0.5 + (widths[pi] + widths[ni]) * 0.25
		points = sm
		widths = sw

	heights.resize(SAMPLES)
	slopes.resize(SAMPLES)
	for i in range(SAMPLES):
		var prev_p: Vector3 = points[(i - 1 + SAMPLES) % SAMPLES]
		var next_p: Vector3 = points[(i + 1) % SAMPLES]
		var tang: Vector3 = (next_p - prev_p)
		var horiz: float = Vector2(tang.x, tang.z).length()
		slopes[i] = tang.y / maxf(horiz, 0.001)
		heights[i] = points[i].y
		tang.y = 0.0
		tang = tang.normalized()
		var rgt: Vector3 = tang.cross(Vector3.UP).normalized()
		tangents.append(tang)
		rights.append(rgt)

	# tandai tipe section per sampel (indeks titik kontrol, melingkar)
	section_kind = PackedStringArray()
	section_kind.resize(SAMPLES)
	for sec in secs:
		var ca: int = int(sec.get("from", 0))
		var cb: int = int(sec.get("to", 0))
		var kind: String = String(sec.get("type", ""))
		var i0: int = int(floor(float(ca) / float(n) * float(SAMPLES)))
		var i1: int = int(ceil(float(cb) / float(n) * float(SAMPLES)))
		var cnt: int = ((i1 - i0) % SAMPLES + SAMPLES) % SAMPLES
		for k in range(cnt + 1):
			section_kind[(i0 + k) % SAMPLES] = kind

# ---- util trek 3D
func road_half(seg: int) -> float:
	return widths[clampi(seg, 0, widths.size() - 1)] if widths.size() > 0 else ROAD_HALF_WIDTH

func offroad_limit(seg: int) -> float:
	return road_half(seg) + (OFFROAD_LIMIT - ROAD_HALF_WIDTH)

# indeks sampel setara posisi di trek 220-sampel lama (agar boost pad / item box mengikuti panjang trek)
func _si(i: int) -> int:
	return int(round(float(i) / 220.0 * float(SAMPLES))) % SAMPLES

func _build_ground(col: Color) -> void:
	var mi := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	var bmin := Vector2(INF, INF)
	var bmax := Vector2(-INF, -INF)
	var ymin: float = 0.0
	for gp in points:
		bmin = Vector2(minf(bmin.x, gp.x), minf(bmin.y, gp.z))
		bmax = Vector2(maxf(bmax.x, gp.x), maxf(bmax.y, gp.z))
		ymin = minf(ymin, gp.y)
	var gsize: float = maxf(680.0, maxf(bmax.x - bmin.x, bmax.y - bmin.y) + 320.0)
	pl.size = Vector2(gsize, gsize)
	mi.mesh = pl
	ground_y = ymin - 0.06
	mi.position = Vector3((bmin.x + bmax.x) * 0.5, ground_y, (bmin.y + bmax.y) * 0.5)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.92
	mi.material_override = mat
	add_child(mi)

func _build_road_mesh(road_col: Color, curb_a: Color, curb_b: Color) -> void:
	var st_road := SurfaceTool.new()
	st_road.begin(Mesh.PRIMITIVE_TRIANGLES)

	var st_curb := SurfaceTool.new()
	st_curb.begin(Mesh.PRIMITIVE_TRIANGLES)

	var curb_w: float = 1.15
	for i in range(SAMPLES):
		var ni: int = (i + 1) % SAMPLES
		var p0: Vector3 = points[i]
		var p1: Vector3 = points[ni]
		var r0: Vector3 = rights[i]
		var r1: Vector3 = rights[ni]
		var w0: float = widths[i]
		var w1: float = widths[ni]

		# Aspal utama
		var l0 := p0 - r0 * w0 + Vector3(0, 0.04, 0)
		var rr0 := p0 + r0 * w0 + Vector3(0, 0.04, 0)
		var l1 := p1 - r1 * w1 + Vector3(0, 0.04, 0)
		var rr1 := p1 + r1 * w1 + Vector3(0, 0.04, 0)
		_add_quad(st_road, l0, rr0, rr1, l1, road_col)

		# Garis putus-putus tengah jalan
		if i % 2 == 0:
			var cl0 := p0 - r0 * 0.22 + Vector3(0, 0.07, 0)
			var cr0 := p0 + r0 * 0.22 + Vector3(0, 0.07, 0)
			var cl1 := p1 - r1 * 0.22 + Vector3(0, 0.07, 0)
			var cr1 := p1 + r1 * 0.22 + Vector3(0, 0.07, 0)
			_add_quad(st_road, cl0, cr0, cr1, cl1, Color(0.95, 0.95, 0.98))

		# Kerb kiri & kanan bergantian warna
		var ccol: Color = curb_a if ((i / 2) % 2 == 0) else curb_b
		var kl0 := p0 - r0 * (w0 + curb_w) + Vector3(0, 0.08, 0)
		var kl1 := p1 - r1 * (w1 + curb_w) + Vector3(0, 0.08, 0)
		_add_quad(st_curb, kl0, l0 + Vector3(0, 0.04, 0), l1 + Vector3(0, 0.04, 0), kl1, ccol)

		var kr0 := p0 + r0 * (w0 + curb_w) + Vector3(0, 0.08, 0)
		var kr1 := p1 + r1 * (w1 + curb_w) + Vector3(0, 0.08, 0)
		_add_quad(st_curb, rr0 + Vector3(0, 0.04, 0), kr0, kr1, rr1 + Vector3(0, 0.04, 0), ccol)

	st_road.generate_normals()
	var road_mi := MeshInstance3D.new()
	road_mi.mesh = st_road.commit()
	var rmat := StandardMaterial3D.new()
	rmat.vertex_color_use_as_albedo = true
	rmat.vertex_color_is_srgb = true
	rmat.roughness = 0.78
	rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	road_mi.material_override = rmat
	add_child(road_mi)

	st_curb.generate_normals()
	var curb_mi := MeshInstance3D.new()
	curb_mi.mesh = st_curb.commit()
	var cmat := StandardMaterial3D.new()
	cmat.vertex_color_use_as_albedo = true
	cmat.vertex_color_is_srgb = true
	cmat.roughness = 0.60
	cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	curb_mi.material_override = cmat
	add_child(curb_mi)

# ================= F3: JEMBATAN =================
const WATER_COLORS: Dictionary = {
	"island": Color(0.10, 0.44, 0.66, 0.86),
	"canyon": Color(0.10, 0.06, 0.05, 1.0),
	"factory": Color(0.30, 0.58, 0.12, 0.92),
	"arctic": Color(0.55, 0.80, 0.92, 0.90),
}

func _std_mat(col: Color, rough: float = 0.8, emit: float = 0.0, vcol: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if vcol:
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _runs_of(kind: String) -> Array:
	var runs: Array = []
	var base: int = -1
	for k in range(SAMPLES):
		if section_kind[k] != kind:
			base = k
			break
	if base < 0:
		return runs
	var cur: Array = []
	for off in range(1, SAMPLES + 1):
		var k: int = (base + off) % SAMPLES
		if section_kind[k] == kind:
			cur.append(k)
		elif cur.size() > 0:
			runs.append(cur)
			cur = []
	if cur.size() > 0:
		runs.append(cur)
	return runs

func _build_bridges(key: String, accent: Color) -> void:
	bridge_runs = _runs_of("bridge")
	for run in bridge_runs:
		_build_bridge_run(run, key, accent)
	tunnel_runs = _runs_of("tunnel")
	has_tunnel = not tunnel_runs.is_empty()
	for trun in tunnel_runs:
		_build_tunnel_run(trun, accent)

func is_tunnel(seg: int) -> bool:
	return has_tunnel and seg >= 0 and seg < section_kind.size() and section_kind[seg] == "tunnel"

# ================= F4: TEROWONGAN =================
const TUN_RY: float = 8.2          # tinggi atap dari jalan (kamera chase ±5 m di atas kart)
const TUN_SEG: int = 12            # jumlah segmen setengah-elips

func _tunnel_pt(idx: int, rx: float, ry: float, th: float) -> Vector3:
	return points[idx] + rights[idx] * (cos(th) * rx) + Vector3(0.0, sin(th) * ry + 0.04, 0.0)

func _tunnel_ring(idx: int, rx: float, ry: float) -> Array:
	var ring: Array = []
	var p: Vector3 = points[idx]
	var r: Vector3 = rights[idx]
	for k in range(TUN_SEG + 1):
		var th: float = PI - PI * float(k) / float(TUN_SEG)
		ring.append(p + r * (cos(th) * rx) + Vector3(0.0, sin(th) * ry + 0.04, 0.0))
	return ring

func _build_tunnel_run(run: Array, accent: Color) -> void:
	var shell_a := Color(0.27, 0.28, 0.33)
	var shell_b := Color(0.34, 0.35, 0.41)
	var concrete := Color(0.55, 0.56, 0.60)
	var st_shell := SurfaceTool.new()
	st_shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_light := SurfaceTool.new()
	st_light.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_acc := SurfaceTool.new()
	st_acc.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up := Vector3.UP
	for j in range(run.size() - 1):
		var a: int = int(run[j])
		var b: int = int(run[j + 1])
		var rxa: float = widths[a] + 2.2
		var rxb: float = widths[b] + 2.2
		var ra: Array = _tunnel_ring(a, rxa, TUN_RY)
		var rb: Array = _tunnel_ring(b, rxb, TUN_RY)
		var col: Color = shell_b if (j % 4 == 0) else shell_a    # rusuk beton tiap ±14 m
		for k in range(TUN_SEG):
			_add_quad(st_shell, ra[k], ra[k + 1], rb[k + 1], rb[k], col)
		# strip lampu langit-langit (putus-putus) di puncak
		if j % 3 != 0:
			var ca: Vector3 = ra[TUN_SEG / 2]
			var cb: Vector3 = rb[TUN_SEG / 2]
			var dl: Vector3 = rights[a] * 0.9
			var dl2: Vector3 = rights[b] * 0.9
			var dn: Vector3 = Vector3(0.0, -0.06, 0.0)
			_add_quad(st_light, ca - dl + dn, ca + dl + dn, cb + dl2 + dn, cb - dl2 + dn, Color.WHITE)
		# strip aksen neon di dinding kiri & kanan (rendah)
		for th_pair in [[PI - 0.10, PI - 0.17], [0.17, 0.10]]:
			var t1: float = th_pair[0]
			var t2: float = th_pair[1]
			_add_quad(st_acc, _tunnel_pt(a, rxa - 0.05, TUN_RY - 0.05, t1), _tunnel_pt(a, rxa - 0.05, TUN_RY - 0.05, t2), _tunnel_pt(b, rxb - 0.05, TUN_RY - 0.05, t2), _tunnel_pt(b, rxb - 0.05, TUN_RY - 0.05, t1), Color.WHITE)
	# portal masuk & keluar: cincin bercahaya + bingkai beton
	for e in [0, 1]:
		var idx: int = int(run[0]) if e == 0 else int(run[run.size() - 1])
		var out_dir: Vector3 = -tangents[idx] if e == 0 else tangents[idx]
		var rx: float = widths[idx] + 2.2
		var inner: Array = _tunnel_ring(idx, rx, TUN_RY)
		var outer: Array = _tunnel_ring(idx, rx + 1.1, TUN_RY + 1.1)
		for k in range(TUN_SEG):
			_add_quad(st_acc, inner[k], outer[k], outer[k + 1], inner[k + 1], Color.WHITE)
			var o2a: Vector3 = outer[k] + out_dir * 1.6
			var o2b: Vector3 = outer[k + 1] + out_dir * 1.6
			_add_quad(st_shell, outer[k], o2a, o2b, outer[k + 1], concrete)
			var i2a: Vector3 = inner[k] + out_dir * 1.6
			var i2b: Vector3 = inner[k + 1] + out_dir * 1.6
			_add_quad(st_shell, inner[k], i2a, i2b, inner[k + 1], shell_b)
	st_shell.generate_normals()
	var shell_mi := MeshInstance3D.new()
	shell_mi.mesh = st_shell.commit()
	shell_mi.material_override = _std_mat(Color.WHITE, 0.9, 0.0, true)
	add_child(shell_mi)
	st_light.generate_normals()
	var light_mi := MeshInstance3D.new()
	light_mi.mesh = st_light.commit()
	var lm: StandardMaterial3D = _std_mat(Color(1.0, 0.95, 0.80), 0.4, 2.6)
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light_mi.material_override = lm
	add_child(light_mi)
	st_acc.generate_normals()
	var acc_mi := MeshInstance3D.new()
	acc_mi.mesh = st_acc.commit()
	var am: StandardMaterial3D = _std_mat(accent.lightened(0.15), 0.4, 3.0)
	am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	acc_mi.material_override = am
	add_child(acc_mi)

func _build_bridge_run(run: Array, key: String, accent: Color) -> void:
	var water_y: float = ground_y + 0.16
	var up := Vector3.UP
	var conc := Color(0.60, 0.61, 0.66)
	var conc_d := Color(0.42, 0.43, 0.48)
	var rail_c := Color(0.88, 0.89, 0.93)
	var st_deck := SurfaceTool.new()
	st_deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_rail := SurfaceTool.new()
	st_rail.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rail_in: float = 1.55
	var rail_th: float = 0.22
	var rail_h: float = 1.05
	for j in range(run.size() - 1):
		var a: int = int(run[j])
		var b: int = int(run[j + 1])
		var p0: Vector3 = points[a]
		var p1: Vector3 = points[b]
		var r0: Vector3 = rights[a]
		var r1: Vector3 = rights[b]
		var e0: float = widths[a] + 2.0
		var e1: float = widths[b] + 2.0
		var tl0: Vector3 = p0 - r0 * e0 + up * -0.02
		var tr0: Vector3 = p0 + r0 * e0 + up * -0.02
		var tl1: Vector3 = p1 - r1 * e1 + up * -0.02
		var tr1: Vector3 = p1 + r1 * e1 + up * -0.02
		var bl0: Vector3 = p0 - r0 * (e0 - 0.6) + up * -1.0
		var br0: Vector3 = p0 + r0 * (e0 - 0.6) + up * -1.0
		var bl1: Vector3 = p1 - r1 * (e1 - 0.6) + up * -1.0
		var br1: Vector3 = p1 + r1 * (e1 - 0.6) + up * -1.0
		_add_quad(st_deck, bl0, br0, br1, bl1, conc_d)      # bawah
		_add_quad(st_deck, tl0, bl0, bl1, tl1, conc)         # sisi kiri
		_add_quad(st_deck, tr0, br0, br1, tr1, conc)         # sisi kanan
		# lantai pinggir (antara kerb dan tepi dek)
		for sd in [-1.0, 1.0]:
			var in0: Vector3 = p0 + r0 * sd * (widths[a] + 1.15) + up * 0.05
			var in1: Vector3 = p1 + r1 * sd * (widths[b] + 1.15) + up * 0.05
			var ou0: Vector3 = p0 + r0 * sd * e0 + up * 0.05
			var ou1: Vector3 = p1 + r1 * sd * e1 + up * 0.05
			_add_quad(st_deck, in0, ou0, ou1, in1, conc)
			# pagar
			var ri0: Vector3 = p0 + r0 * sd * (widths[a] + rail_in) + up * 0.05
			var ri1: Vector3 = p1 + r1 * sd * (widths[b] + rail_in) + up * 0.05
			var ro0: Vector3 = p0 + r0 * sd * (widths[a] + rail_in + rail_th) + up * 0.05
			var ro1: Vector3 = p1 + r1 * sd * (widths[b] + rail_in + rail_th) + up * 0.05
			var h: Vector3 = up * rail_h
			_add_quad(st_rail, ri0, ri0 + h, ri1 + h, ri1, rail_c)
			_add_quad(st_rail, ro0, ro0 + h, ro1 + h, ro1, rail_c)
			_add_quad(st_rail, ri0 + h, ro0 + h, ro1 + h, ri1 + h, accent)
	st_deck.generate_normals()
	var deck_mi := MeshInstance3D.new()
	deck_mi.mesh = st_deck.commit()
	deck_mi.material_override = _std_mat(Color.WHITE, 0.85, 0.0, true)
	add_child(deck_mi)
	st_rail.generate_normals()
	var rail_mi := MeshInstance3D.new()
	rail_mi.mesh = st_rail.commit()
	rail_mi.material_override = _std_mat(Color.WHITE, 0.55, 0.0, true)
	add_child(rail_mi)

	# ---- pilar + balok melintang (MultiMesh), tiap ±14 m
	var pil_x: Array = []
	var cap_x: Array = []
	var lamp_p: Array = []
	var lamp_h: Array = []
	for j in range(0, run.size(), 4):
		var idx: int = int(run[j])
		var p: Vector3 = points[idx]
		var yaw: float = atan2(tangents[idx].x, tangents[idx].z)
		var bot: float = water_y - 0.4
		var top: float = p.y - 1.0
		var hgt: float = top - bot
		if hgt > 0.8:
			pil_x.append(Transform3D(Basis().scaled(Vector3(1.0, hgt, 1.0)), Vector3(p.x, (top + bot) * 0.5, p.z)))
		cap_x.append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(widths[idx] * 1.7 + 1.2, 0.7, 1.8)), Vector3(p.x, p.y - 1.3, p.z)))
	for j in range(2, run.size(), 5):
		var idx2: int = int(run[j])
		var sd2: float = 1.0 if (j / 5) % 2 == 0 else -1.0
		var lp: Vector3 = points[idx2] + rights[idx2] * sd2 * (widths[idx2] + rail_in + 0.1)
		lamp_p.append(Transform3D(Basis().scaled(Vector3(0.16, 4.6, 0.16)), lp + up * 2.35))
		lamp_h.append(Transform3D(Basis(), lp + up * 4.75 - rights[idx2] * sd2 * 0.5))
	var pil_mesh := CylinderMesh.new()
	pil_mesh.top_radius = 0.75
	pil_mesh.bottom_radius = 1.0
	pil_mesh.height = 1.0
	pil_mesh.radial_segments = 8
	pil_mesh.rings = 1
	_bridge_mm(pil_mesh, _std_mat(conc, 0.9), pil_x)
	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3.ONE
	_bridge_mm(cap_mesh, _std_mat(conc_d, 0.9), cap_x)
	var pole_mesh := BoxMesh.new()
	pole_mesh.size = Vector3.ONE
	_bridge_mm(pole_mesh, _std_mat(Color(0.25, 0.27, 0.32), 0.6), lamp_p)
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.32
	head_mesh.height = 0.5
	head_mesh.radial_segments = 8
	head_mesh.rings = 4
	_bridge_mm(head_mesh, _std_mat(Color(1.0, 0.86, 0.55), 0.3, 3.0), lamp_h)

	# ---- air / jurang di bawah (pita mengikuti jembatan, diperpanjang 4 sampel)
	var wcol: Color = WATER_COLORS.get(key, WATER_COLORS["island"])
	var st_w := SurfaceTool.new()
	st_w.begin(Mesh.PRIMITIVE_TRIANGLES)
	var first: int = int(run[0])
	var last: int = int(run[run.size() - 1])
	var ids: Array = []
	for k in range(-4, 0):
		ids.append((first + k + SAMPLES) % SAMPLES)
	for k in run:
		ids.append(int(k))
	for k in range(1, 5):
		ids.append((last + k) % SAMPLES)
	for j in range(ids.size() - 1):
		var a2: int = int(ids[j])
		var b2: int = int(ids[j + 1])
		var hw0: float = widths[a2] + 26.0
		var hw1: float = widths[b2] + 26.0
		var q0: Vector3 = Vector3(points[a2].x, 0.0, points[a2].z) - rights[a2] * hw0
		var q1: Vector3 = Vector3(points[a2].x, 0.0, points[a2].z) + rights[a2] * hw0
		var q2: Vector3 = Vector3(points[b2].x, 0.0, points[b2].z) + rights[b2] * hw1
		var q3: Vector3 = Vector3(points[b2].x, 0.0, points[b2].z) - rights[b2] * hw1
		_add_quad(st_w, q0, q1, q2, q3, Color.WHITE)
	st_w.generate_normals()
	var wmi := MeshInstance3D.new()
	wmi.mesh = st_w.commit()
	var wm := StandardMaterial3D.new()
	wm.albedo_color = wcol
	wm.roughness = 0.12
	wm.metallic = 0.25
	wm.cull_mode = BaseMaterial3D.CULL_DISABLED
	if wcol.a < 0.99:
		wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmi.material_override = wm
	wmi.position = Vector3(0.0, water_y, 0.0)
	add_child(wmi)
	_water_nodes.append(wmi)

func _bridge_mm(mesh: Mesh, mat: Material, xforms: Array) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)


func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	st.set_normal(Vector3.UP)
	st.set_color(col)
	st.add_vertex(a)
	st.set_normal(Vector3.UP)
	st.set_color(col)
	st.add_vertex(c)
	st.set_normal(Vector3.UP)
	st.set_color(col)
	st.add_vertex(b)
	st.set_normal(Vector3.UP)
	st.set_color(col)
	st.add_vertex(a)
	st.set_normal(Vector3.UP)
	st.set_color(col)
	st.add_vertex(d)
	st.set_normal(Vector3.UP)
	st.set_color(col)
	st.add_vertex(c)

func _build_start_arch() -> void:
	var p: Vector3 = points[0]
	var t: Vector3 = tangents[0]
	var hw: float = widths[0]
	var arch := Node3D.new()
	arch.position = p
	arch.rotation.y = atan2(t.x, t.z)
	add_child(arch)

	var pillar_mat := StandardMaterial3D.new()
	pillar_mat.albedo_color = Color(0.95, 0.24, 0.18)
	pillar_mat.roughness = 0.45

	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.98, 0.98, 1.0)
	var black_mat := StandardMaterial3D.new()
	black_mat.albedo_color = Color(0.08, 0.09, 0.12)

	for sx in [-hw - 1.2, hw + 1.2]:
		var pil := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.1, 7.6, 1.1)
		pil.mesh = bm
		pil.position = Vector3(sx, 3.8, 0)
		pil.material_override = pillar_mat
		arch.add_child(pil)

	var top_bar := MeshInstance3D.new()
	var tbm := BoxMesh.new()
	tbm.size = Vector3((hw + 1.8) * 2.0, 1.4, 1.2)
	top_bar.mesh = tbm
	top_bar.position = Vector3(0, 7.4, 0)
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(1.0, 0.78, 0.14)
	gold_mat.emission_enabled = true
	gold_mat.emission = Color(1.0, 0.72, 0.10)
	gold_mat.emission_energy_multiplier = 0.45
	top_bar.material_override = gold_mat
	arch.add_child(top_bar)

	var cols: int = 12
	var cell_w: float = (hw * 2.0) / float(cols)
	for c_idx in range(cols):
		for row in range(2):
			var sq := MeshInstance3D.new()
			var sqm := BoxMesh.new()
			sqm.size = Vector3(cell_w, 0.05, 1.1)
			sq.mesh = sqm
			sq.position = Vector3(-hw + (float(c_idx) + 0.5) * cell_w, 0.09, (float(row) - 0.5) * 1.1)
			sq.material_override = white_mat if ((c_idx + row) % 2 == 0) else black_mat
			arch.add_child(sq)

	var lbl := Label3D.new()
	lbl.text = _active_name.to_upper()
	lbl.position = Vector3(0, 7.45, 0.7)
	lbl.font_size = 50
	lbl.outline_size = 10
	lbl.modulate = Color(1, 1, 1)
	arch.add_child(lbl)

# ================= S6: NEON & GERBANG HOLOGRAFIK =================
# Strip neon tepi jalan + garis tengah bergelombang (satu mesh, satu shader, hemat draw call)
# dan gerbang holografik tembus pandang di sepanjang trek (hanya visual, tidak menghalangi kart).
const NEON_SHADER: String = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float speed = 3.5;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float w = 0.5 + 0.5 * sin((wpos.x + wpos.z) * 0.07 - TIME * speed + wpos.y * 0.12);
	ALBEDO = COLOR.rgb * (0.55 + 0.45 * w);
}
"""
const HOLO_SHADER: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec4 col : source_color = vec4(0.2, 0.9, 1.0, 1.0);
void fragment() {
	float scan = 0.5 + 0.5 * sin(UV.y * 70.0 - TIME * 5.0);
	float edge = pow(abs(UV.x * 2.0 - 1.0), 4.0);
	float rim = pow(1.0 - UV.y, 6.0);
	float a = (0.07 + 0.20 * scan + 0.6 * edge + 0.5 * rim) * (1.0 - UV.y * 0.55);
	ALBEDO = col.rgb;
	ALPHA = clamp(a, 0.0, 1.0);
}
"""

func _build_neon(accent: Color) -> void:
	var neon_col: Color = accent.lightened(0.25)
	var cl_col: Color = Color(0.55, 0.95, 1.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge_in: float = 0.55
	var edge_out: float = 0.12
	for i in range(SAMPLES):
		var ni: int = (i + 1) % SAMPLES
		var p0: Vector3 = points[i]
		var p1: Vector3 = points[ni]
		var r0: Vector3 = rights[i]
		var r1: Vector3 = rights[ni]
		var w0: float = widths[i]
		var w1: float = widths[ni]
		var up := Vector3(0, 0.10, 0)
		for side in [-1.0, 1.0]:
			var sd: float = float(side)
			_add_quad(st, p0 + r0 * (sd * (w0 - edge_in)) + up, p0 + r0 * (sd * (w0 - edge_out)) + up,
				p1 + r1 * (sd * (w1 - edge_out)) + up, p1 + r1 * (sd * (w1 - edge_in)) + up, neon_col)
		# garis tengah menyala (putus-putus)
		if i % 3 != 2:
			var upc := Vector3(0, 0.11, 0)
			_add_quad(st, p0 - r0 * 0.16 + upc, p0 + r0 * 0.16 + upc, p1 + r1 * 0.16 + upc, p1 - r1 * 0.16 + upc, cl_col)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var sh := Shader.new()
	sh.code = NEON_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_build_holo_gates(accent)

func _build_holo_gates(accent: Color) -> void:
	var gate_every_m: float = 420.0
	var step_m: float = maxf(1.0, track_length / float(maxi(1, SAMPLES)))
	var every: int = maxi(20, int(gate_every_m / step_m))
	var sh := Shader.new()
	sh.code = HOLO_SHADER
	var post_mat := _std_mat(accent.lightened(0.3), 0.4, 2.2)
	var k: int = 0
	for i in range(every, SAMPLES - int(every * 0.5), every):
		if is_tunnel(i) or (i < section_kind.size() and section_kind[i] == "bridge"):
			continue
		var p: Vector3 = points[i]
		var r: Vector3 = rights[i]
		var hw: float = widths[i] + 0.9
		var yaw: float = atan2(tangents[i].x, tangents[i].z)
		var gate := Node3D.new()
		gate.position = p
		gate.rotation.y = yaw
		add_child(gate)
		var qm := QuadMesh.new()
		qm.size = Vector2(hw * 2.0, 6.4)
		var mat := ShaderMaterial.new()
		mat.shader = sh
		var gcol: Color = accent.lightened(0.35) if (k % 2 == 0) else Color(0.25, 0.92, 1.0)
		mat.set_shader_parameter("col", gcol)
		var panel := MeshInstance3D.new()
		panel.mesh = qm
		panel.material_override = mat
		panel.position = Vector3(0, 3.4, 0)
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gate.add_child(panel)
		for sd in [-1.0, 1.0]:
			var post := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.35, 6.6, 0.35)
			post.mesh = bm
			post.material_override = post_mat
			post.position = Vector3(float(sd) * hw, 3.3, 0)
			gate.add_child(post)
		var bar := MeshInstance3D.new()
		var bbm := BoxMesh.new()
		bbm.size = Vector3(hw * 2.0 + 0.35, 0.3, 0.35)
		bar.mesh = bbm
		bar.material_override = post_mat
		bar.position = Vector3(0, 6.6, 0)
		gate.add_child(bar)
		k += 1

# ================= S7: RAMP LOMPATAN =================
# Ramp otomatis di bagian lurus & datar (bukan jembatan/terowongan): kart yang melewati ujungnya terlontar (lihat KartRacer).
func _ramp_site_ok(i: int) -> bool:
	if is_tunnel(i) or (i < section_kind.size() and section_kind[i] != ""):
		return false
	var span: int = maxi(6, int(round(30.0 / maxf(1.0, track_length / float(SAMPLES)))))
	for k in range(-span, span + 1):
		var j: int = posmod(i + k, SAMPLES)
		if j < section_kind.size() and section_kind[j] != "":
			return false
		if absf(slopes[j]) > 0.035:
			return false
		if tangents[j].dot(tangents[i]) < 0.985:
			return false
	return true

func _build_jump_ramps(accent: Color) -> void:
	jump_ramps.clear()
	var step_m: float = maxf(1.0, track_length / float(SAMPLES))
	var win: int = int(60.0 / step_m)
	var mat := _std_mat(Color(1, 1, 1), 0.5, 0.0, true)
	for frac in [0.22, 0.47, 0.72, 0.9]:
		var center: int = int(float(SAMPLES) * float(frac))
		var best: int = -1
		for d in range(0, win + 1):
			for sg in [1, -1]:
				var c: int = posmod(center + d * sg, SAMPLES)
				if _ramp_site_ok(c):
					best = c
					break
			if best >= 0:
				break
		if best < 0:
			continue
		var p: Vector3 = points[best]
		var tg: Vector3 = tangents[best]
		var hw: float = widths[best] * 0.62
		var len_h: float = 4.2
		var hgt: float = 1.05
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var top_c: Color = accent.lightened(0.45)
		var side_c: Color = Color(0.10, 0.12, 0.18)
		var fl := Vector3(-hw, 0.06, -len_h)
		var fr := Vector3(hw, 0.06, -len_h)
		var bl := Vector3(-hw, hgt, len_h)
		var br := Vector3(hw, hgt, len_h)
		var gl := Vector3(-hw, 0.06, len_h)
		var gr := Vector3(hw, 0.06, len_h)
		_add_quad(st, fl, fr, br, bl, top_c)
		_add_quad(st, bl, br, gr, gl, side_c)
		_add_tri_col(st, fl, bl, gl, side_c)
		_add_tri_col(st, fr, gr, br, side_c)
		# garis neon melintang di permukaan
		for k in range(1, 5):
			var t: float = float(k) / 5.0
			var z: float = lerpf(-len_h, len_h, t)
			var y: float = lerpf(0.06, hgt, t) + 0.03
			_add_quad(st, Vector3(-hw, y, z - 0.18), Vector3(hw, y, z - 0.18), Vector3(hw, y + 0.02, z + 0.18), Vector3(-hw, y + 0.02, z + 0.18), Color(0.1, 0.1, 0.14))
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.position = p
		mi.rotation.y = atan2(tg.x, tg.z)
		add_child(mi)
		jump_ramps.append({"pos": p + tg * (len_h - 1.2), "dir": tg, "radius": 3.0})

func _add_tri_col(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	for v in [a, b, c]:
		st.set_normal(Vector3.UP)
		st.set_color(col)
		st.add_vertex(v)

func _build_boost_pads() -> void:
	boost_pads.clear()
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.14, 0.96, 0.62)
	pad_mat.emission_enabled = true
	pad_mat.emission = Color(0.12, 0.95, 0.55)
	pad_mat.emission_energy_multiplier = 1.6

	var indices: Array = [24, 62, 104, 148, 190]
	for idx_val in indices:
		var idx: int = _si(int(idx_val))
		var pos: Vector3 = points[idx] + Vector3(0, 0.11, 0)
		var tang: Vector3 = tangents[idx]
		var pad := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(3.8, 0.06, 5.8)
		pad.mesh = bm
		pad.position = pos
		pad.rotation.y = atan2(tang.x, tang.z)
		pad.material_override = pad_mat
		add_child(pad)
		boost_pads.append({"pos": pos, "dir": tang, "radius": 3.6})

# R6: strip boost magnet — pita panjang di tengah jalan; kart di atasnya terus ter-boost dan ditarik halus ke garis tengah
func _build_magnet_strips() -> void:
	magnet_strips.clear()
	var total_len: float = 0.0
	for i in range(SAMPLES):
		total_len += points[i].distance_to(points[(i + 1) % SAMPLES])
	var spacing: float = maxf(0.5, total_len / float(SAMPLES))
	var len_s: int = clampi(int(24.0 / spacing), 5, 40)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for frac in [0.14, 0.47, 0.80]:
		var a: int = int(float(SAMPLES) * float(frac))
		var tries: int = 0
		while tries < 80 and a + len_s < SAMPLES - 2:
			var clear: bool = true
			for k in range(a - 3, a + len_s + 4):
				if section_kind[clampi(k, 0, SAMPLES - 1)] != "":
					clear = false
					break
			if clear:
				break
			a += 3
			tries += 1
		var b: int = a + len_s
		if b >= SAMPLES - 2 or tries >= 80:
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(a, b):
			var c0: Vector3 = points[i] + Vector3(0, 0.14, 0)
			var c1: Vector3 = points[i + 1] + Vector3(0, 0.14, 0)
			var r0: Vector3 = rights[i] * 1.0
			var r1: Vector3 = rights[i + 1] * 1.0
			var col: Color = Color(0.25, 1.0, 1.0) if (i - a) % 4 < 2 else Color(0.05, 0.55, 0.85)
			for v in [c0 - r0, c0 + r0, c1 + r1, c0 - r0, c1 + r1, c1 - r1]:
				st.set_color(col)
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		add_child(mi)
		magnet_strips.append({"a": a, "b": b})

func _build_item_boxes() -> void:
	item_boxes.clear()
	var row_indices: Array = [42, 92, 140, 184]
	var offsets: Array = [-4.6, -1.5, 1.5, 4.6]
	for idx_val in row_indices:
		var idx: int = _si(int(idx_val))
		var p: Vector3 = points[idx]
		var r: Vector3 = rights[idx]
		for off_val in offsets:
			var bpos: Vector3 = p + r * float(off_val) + Vector3(0, 1.25, 0)
			var box_node := Node3D.new()
			box_node.position = bpos
			if CrateGoldModel != null:
				var m := CrateGoldModel.instantiate()
				m.scale = Vector3(1.15, 1.15, 1.15)
				box_node.add_child(m)
			else:
				var mi := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(1.2, 1.2, 1.2)
				mi.mesh = bm
				var mat := StandardMaterial3D.new()
				mat.albedo_color = Color(1.0, 0.82, 0.14)
				mat.emission_enabled = true
				mat.emission = Color(1.0, 0.72, 0.12)
				mat.emission_energy_multiplier = 0.85
				mi.material_override = mat
				box_node.add_child(mi)
			var q_lbl := Label3D.new()
			q_lbl.text = "?"
			q_lbl.position = Vector3(0, 1.15, 0)
			q_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			q_lbl.font_size = 56
			q_lbl.outline_size = 10
			q_lbl.modulate = Color(1.0, 0.94, 0.25)
			box_node.add_child(q_lbl)
			add_child(box_node)
			item_boxes.append({"node": box_node, "pos": bpos, "cooldown": 0.0})

func _build_roadside_props(col_a: Color, col_b: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(track_id) + 77
	var mat_a := StandardMaterial3D.new()
	mat_a.albedo_color = col_a
	mat_a.roughness = 0.82
	var mat_b := StandardMaterial3D.new()
	mat_b.albedo_color = col_b
	mat_b.roughness = 0.78

	var trunk_m := CylinderMesh.new()
	trunk_m.top_radius = 0.45
	trunk_m.bottom_radius = 0.65
	trunk_m.height = 3.2
	trunk_m.radial_segments = 6

	var crown_m := SphereMesh.new()
	crown_m.radius = 2.1
	crown_m.height = 3.6
	crown_m.radial_segments = 7
	crown_m.rings = 5

	for i in range(0, SAMPLES, 5):
		var p: Vector3 = points[i]
		var r: Vector3 = rights[i]
		for side in [-1.0, 1.0]:
			var dist: float = ROAD_HALF_WIDTH + rng.randf_range(6.5, 18.0)
			var cand: Vector3 = p + r * (side * dist)
			var too_close: bool = false
			for j in range(0, SAMPLES, 6):
				if cand.distance_squared_to(points[j]) < 160.0:
					too_close = true
					break
			if too_close:
				continue
			var sc: float = rng.randf_range(0.85, 1.45)
			var tr := MeshInstance3D.new()
			tr.mesh = trunk_m
			tr.position = Vector3(cand.x, 1.6 * sc, cand.z)
			tr.scale = Vector3(sc, sc, sc)
			tr.material_override = mat_b
			add_child(tr)
			var cr := MeshInstance3D.new()
			cr.mesh = crown_m
			cr.position = Vector3(cand.x, 4.1 * sc, cand.z)
			cr.scale = Vector3(sc, sc, sc)
			cr.material_override = mat_a
			add_child(cr)

func _process(delta: float) -> void:
	_anim_t += delta
	for wn in _water_nodes:
		if is_instance_valid(wn):
			wn.position.y = ground_y + 0.16 + sin(_anim_t * 0.9) * 0.06
	for entry in item_boxes:
		var box_node: Node3D = entry["node"]
		var cd: float = float(entry["cooldown"])
		if cd > 0.0:
			cd = maxf(0.0, cd - delta)
			entry["cooldown"] = cd
			if box_node != null and is_instance_valid(box_node):
				box_node.visible = (cd <= 0.0)
		elif box_node != null and is_instance_valid(box_node):
			box_node.rotation.y += delta * 2.2
			var base_p: Vector3 = entry["pos"]
			box_node.position.y = base_p.y + sin(_anim_t * 3.5 + base_p.x) * 0.22

func get_start_grid_transform(grid_idx: int) -> Dictionary:
	var row: int = grid_idx / 2
	var col: int = grid_idx % 2
	var seg: int = (SAMPLES - 2 - row * 2) % SAMPLES
	var side: float = -2.8 if col == 0 else 2.8
	var pos: Vector3 = points[seg] + rights[seg] * side + Vector3(0, 0.15, 0)
	var tang: Vector3 = tangents[seg]
	return {"pos": pos, "yaw": atan2(tang.x, tang.z), "seg": seg}

func project_position(pos: Vector3, hint_seg: int = -1) -> Dictionary:
	var best_i: int = 0
	var best_d2: float = INF
	if hint_seg >= 0 and hint_seg < SAMPLES:
		for off in range(-22, 23):
			var i: int = (hint_seg + off + SAMPLES) % SAMPLES
			var d2: float = Vector2(pos.x - points[i].x, pos.z - points[i].z).length_squared()
			if absf(pos.y - points[i].y) > 3.5:
				d2 += 10000.0   # overpass: abaikan segmen di lantai lain
			if d2 < best_d2:
				best_d2 = d2
				best_i = i
	else:
		for i in range(SAMPLES):
			var d2: float = Vector2(pos.x - points[i].x, pos.z - points[i].z).length_squared()
			if absf(pos.y - points[i].y) > 3.5:
				d2 += 10000.0
			if d2 < best_d2:
				best_d2 = d2
				best_i = i

	var center: Vector3 = points[best_i]
	var tang: Vector3 = tangents[best_i]
	var rgt: Vector3 = rights[best_i]
	var rel: Vector3 = pos - center
	var lat: float = rel.x * rgt.x + rel.z * rgt.z
	var along: float = rel.x * tang.x + rel.z * tang.z
	return {
		"height": center.y + slopes[best_i] * along,
		"slope": slopes[best_i],
		"half": widths[best_i],
		"seg": best_i,
		"progress": float(best_i) / float(SAMPLES),
		"lateral": lat,
		"center": center,
		"tangent": tang,
		"right": rgt,
	}
