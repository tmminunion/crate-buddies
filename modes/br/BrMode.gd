extends Node3D
# Mode BATTLE ROYALE MANDIRI (32 Pemain / 8 Skuad × 4 · Tanpa Markas · Pulau Luas 190×190):
#   - 0 Markas / 0 Pad: murni Last Squad Standing!
#   - 8 titik drop tersebar + 6 kompleks loot POI (gedung/kontainer/cover)
#   - Loadout senjata langsung di tanah (Pistol, Rapid Rifle, Bazooka, Heavy, Medkit, Shield)
#   - Zona badai ACAK dengan pagar hologram rendah (2.4m) + damage badai aktif + minimap radar BR
#   - AI menyebar (anti-gerombol), mencari senjata, bertempur antar-skuad, & masuk ke zona aman

const BuddyModel: PackedScene = preload("res://assets/models/buddy.glb")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")

signal exit_requested
signal restart_requested

const ARENA_HALF: float = 95.0       # Pulau BR luas 190m x 190m!
const SQUAD_SIZE: int = 4
const PHASE_COUNTS: Dictionary = {"slow": 5, "normal": 4, "fast": 3}
const WAIT_TIMES: Dictionary = {"slow": 26.0, "normal": 18.0, "fast": 12.0}
const SHRINK_TIMES: Dictionary = {"slow": 18.0, "normal": 13.0, "fast": 9.0}

# 8 warna unik untuk 8 skuad (4 warna tim utama + 4 warna skuad tambahan)
const SQUAD_COLORS: Array = [
	Color(0.09, 0.24, 0.62),  # 0 Biru Dongker
	Color(0.88, 0.18, 0.20),  # 1 Merah
	Color(0.96, 0.76, 0.12),  # 2 Kuning
	Color(0.14, 0.76, 0.36),  # 3 Hijau
	Color(0.62, 0.20, 0.88),  # 4 Ungu
	Color(0.98, 0.46, 0.12),  # 5 Oranye
	Color(0.12, 0.80, 0.88),  # 6 Cyan
	Color(0.92, 0.28, 0.68),  # 7 Magenta
]

const WEAPON_STATS: Dictionary = {
	"pistol":  {"name": "PISTOL",  "dmg": 24.0, "cd": 0.30, "spd": 38.0, "range": 24.0, "col": Color(0.24, 0.90, 1.0)},
	"rifle":   {"name": "RIFLE",   "dmg": 20.0, "cd": 0.15, "spd": 42.0, "range": 27.0, "col": Color(0.18, 0.96, 0.50)},
	"bazooka": {"name": "BAZOOKA", "dmg": 58.0, "cd": 0.85, "spd": 28.0, "range": 30.0, "col": Color(1.0, 0.50, 0.14)},
	"heavy":   {"name": "HEAVY",   "dmg": 42.0, "cd": 0.42, "spd": 36.0, "range": 28.0, "col": Color(1.0, 0.82, 0.16)},
}

var map_id: String = "island"
var difficulty: String = "normal"
var player_color_idx: int = 0
var total_squads: int = 8            # 8 skuad = 32 pemain (atau 4 skuad = 16 pemain)
var loot_level: String = "normal"
var allow_respawn: bool = false
var _sfx_owner: Node = null

var _cam: Camera3D
var _units: Array = []               # Array of Dictionary
var _active_unit: Dictionary = {}
var _bullets: Array = []
var _loots: Array = []               # Array of {node, pos, kind, active}
var _obstacles: Array = []           # Array of {pos: Vector2, r: float}

# Zona Badai Acak
var _total_phases: int = 4
var _phase: int = 1
var _shrinking: bool = false
var _phase_t: float = 18.0
var _wait_dur: float = 18.0
var _shrink_dur: float = 13.0
var _init_r: float = 108.0
var _final_r: float = 13.0
var _cur_r: float = 108.0
var _tgt_r: float = 82.0
var _start_r: float = 108.0
var _final_c: Vector2 = Vector2.ZERO
var _cur_c: Vector2 = Vector2.ZERO
var _tgt_c: Vector2 = Vector2.ZERO
var _start_c: Vector2 = Vector2.ZERO
var _dmg_tick: float = 0.0
var _wall_mesh: MeshInstance3D
var _ring_mesh: MeshInstance3D
var _safe_ring_mesh: MeshInstance3D

var _kills: int = 0
var _match_over: bool = false
var _anim_t: float = 0.0

# Kontrol sentuh
var _joy_vec: Vector2 = Vector2.ZERO
var _joy_touch_id: int = -1
var _hold_fire: bool = false

# HUD
var _canvas: CanvasLayer
var _zone_lbl: Label
var _alive_lbl: Label
var _stats_lbl: Label
var _banner_lbl: Label
var _banner_t: float = 0.0
var _danger_rect: ColorRect
var _radar: BrRadar
var _joy_bg: Control
var _joy_knob: Control
var _end_overlay: Control
var _end_title: Label
var _end_sub: Label


# ---------------------------------------------------------------- Minimap Radar BR (Zona Acak + Skuad + Loot)
class BrRadar extends Control:
	var half_size: float = 95.0
	var cur_c: Vector2 = Vector2.ZERO
	var cur_r: float = 100.0
	var tgt_c: Vector2 = Vector2.ZERO
	var tgt_r: float = 70.0
	var p_pos: Vector2 = Vector2.ZERO
	var dots: Array = []

	func _init() -> void:
		custom_minimum_size = Vector2(148, 148)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var ctr := size * 0.5
		var r: float = minf(size.x, size.y) * 0.48
		draw_circle(ctr, r, Color(0.05, 0.09, 0.17, 0.84))
		draw_arc(ctr, r, 0.0, TAU, 48, Color(0.22, 0.88, 1.0, 0.85), 2.5, true)
		var sc: float = (r - 6.0) / half_size
		# Zona badai aktif (merah) & zona aman berikut (cyan)
		draw_arc(ctr + cur_c * sc, minf(r - 2.0, cur_r * sc), 0.0, TAU, 48, Color(1.0, 0.28, 0.24, 0.95), 2.2, true)
		draw_arc(ctr + tgt_c * sc, minf(r - 2.0, tgt_r * sc), 0.0, TAU, 48, Color(0.24, 0.94, 1.0, 0.85), 1.6, true)
		# Titik pemain & lawan
		for d in dots:
			var wp: Vector2 = d["p"]
			var rp: Vector2 = wp * sc
			if rp.length() > r - 4.0:
				continue
			draw_circle(ctr + rp, 3.8 if bool(d["me"]) else 2.4, d["c"])


func start_mode(cfg: Dictionary) -> void:
	map_id = String(cfg.get("map", "island"))
	difficulty = String(cfg.get("difficulty", "normal"))
	player_color_idx = int(cfg.get("player_color", 0))
	var opts: Dictionary = cfg.get("options", {})
	var z_key: String = String(opts.get("zone", "normal"))
	loot_level = String(opts.get("loot", "normal"))
	allow_respawn = (String(opts.get("respawn", "off")) == "on")
	var p_cnt: int = int(opts.get("players", 32))
	total_squads = 4 if p_cnt <= 16 else 8
	_sfx_owner = cfg.get("sfx_owner", null)

	_total_phases = int(PHASE_COUNTS.get(z_key, 4))
	_wait_dur = float(WAIT_TIMES.get(z_key, 18.0))
	_shrink_dur = float(SHRINK_TIMES.get(z_key, 13.0))

	_build_br_island()
	_init_random_zone()
	_spawn_loot_field()
	_spawn_squads()
	_setup_camera()
	_build_hud()
	_show_banner("BATTLE ROYALE %d PEMAIN (%d SKUAD) — TANPA MARKAS! BERTAHAN!" % [total_squads * SQUAD_SIZE, total_squads])

func _play_sfx(sfx_name: String, vol: float = 0.0) -> void:
	if _sfx_owner != null and _sfx_owner.has_method("play_sfx"):
		_sfx_owner.play_sfx(sfx_name, vol)

func _show_banner(txt: String) -> void:
	if _banner_lbl != null:
		_banner_lbl.text = txt
		_banner_lbl.visible = true
		_banner_t = 2.6

func _build_br_island() -> void:
	var def: Dictionary = MapLoader.load_map(map_id)
	var ground_col: Color = MapLoader.color(def["menu"]["ground"])
	var rock_col: Color = MapLoader.color(def["palette"].get("rock", [0.45, 0.45, 0.50]))

	# Laut luar pulau
	var sea := MeshInstance3D.new()
	var sp := PlaneMesh.new()
	sp.size = Vector2(520.0, 520.0)
	sea.mesh = sp
	sea.position = Vector3(0, -1.2, 0)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.10, 0.34, 0.58)
	sea.material_override = smat
	add_child(sea)

	# Daratan Pulau BR luas 190m x 190m
	var land := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(ARENA_HALF * 2.0, 1.4, ARENA_HALF * 2.0)
	land.mesh = lb
	land.position = Vector3(0, -0.7, 0)
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = ground_col
	lmat.roughness = 0.88
	land.material_override = lmat
	add_child(land)

	# 6 Kompleks POI (bangunan/kontainer/cover) + pohon/batu tersebar alami
	_obstacles.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(map_id) + 3200
	var bldg_mat := StandardMaterial3D.new()
	bldg_mat.albedo_color = rock_col.lightened(0.15)
	bldg_mat.roughness = 0.65
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.22, 0.30, 0.44)
	var tree_trunk := StandardMaterial3D.new()
	tree_trunk.albedo_color = Color(0.42, 0.28, 0.16)
	var tree_leaf := StandardMaterial3D.new()
	tree_leaf.albedo_color = ground_col.darkened(0.18)

	# 6 Kompleks POI di 6 sektor pulau
	for i in range(6):
		var a: float = float(i) / 6.0 * TAU + 0.35
		var dist: float = 48.0 if (i % 2 == 0) else 28.0
		var cx: float = cos(a) * dist
		var cz: float = sin(a) * dist
		for k in range(3):
			var ox: float = cx + rng.randf_range(-11.0, 11.0)
			var oz: float = cz + rng.randf_range(-11.0, 11.0)
			var bw: float = rng.randf_range(4.2, 7.2)
			var bd: float = rng.randf_range(3.6, 5.8)
			var bh: float = rng.randf_range(2.6, 4.0)
			var b := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(bw, bh, bd)
			b.mesh = bm
			b.position = Vector3(ox, bh * 0.5, oz)
			b.material_override = bldg_mat if k % 2 == 0 else roof_mat
			add_child(b)
			_obstacles.append({"pos": Vector2(ox, oz), "r": maxf(bw, bd) * 0.58})

	# 48 Pohon/batu low-poly tersebar di seluruh pulau
	var tr_m := CylinderMesh.new()
	tr_m.top_radius = 0.35
	tr_m.bottom_radius = 0.50
	tr_m.height = 2.6
	tr_m.radial_segments = 6
	var lf_m := SphereMesh.new()
	lf_m.radius = 1.8
	lf_m.height = 3.2
	lf_m.radial_segments = 7
	lf_m.rings = 5
	for _t in range(48):
		var tx: float = rng.randf_range(-ARENA_HALF + 8.0, ARENA_HALF - 8.0)
		var tz: float = rng.randf_range(-ARENA_HALF + 8.0, ARENA_HALF - 8.0)
		if _hits_obstacle(Vector2(tx, tz), 3.0):
			continue
		var tr := MeshInstance3D.new()
		tr.mesh = tr_m
		tr.position = Vector3(tx, 1.3, tz)
		tr.material_override = tree_trunk
		add_child(tr)
		var lf := MeshInstance3D.new()
		lf.mesh = lf_m
		lf.position = Vector3(tx, 3.3, tz)
		lf.material_override = tree_leaf
		add_child(lf)
		_obstacles.append({"pos": Vector2(tx, tz), "r": 1.1})

func _hits_obstacle(p: Vector2, pad: float) -> bool:
	for o in _obstacles:
		if p.distance_to(o["pos"]) < float(o["r"]) + pad:
			return true
	return false

func _init_random_zone() -> void:
	# Pusat zona akhir ACAK jauh dari pusat (0,0) agar tiap ronde beda lokasi!
	var ang: float = randf() * TAU
	var rad: float = randf_range(26.0, ARENA_HALF * 0.52)
	_final_c = Vector2(cos(ang) * rad, sin(ang) * rad)
	_cur_c = Vector2.ZERO
	_start_c = Vector2.ZERO
	_cur_r = _init_r
	_start_r = _init_r
	_phase = 1
	_shrinking = false
	_tgt_r = lerpf(_init_r, _final_r, 1.0 / float(_total_phases))
	_tgt_c = Vector2.ZERO.lerp(_final_c, 1.0 / float(_total_phases))
	_phase_t = _wait_dur

	# Pagar hologram RENDAH 2.4m (tidak menutupi kamera!) + cincin tanah merah & cyan
	_wall_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 2.4
	cyl.radial_segments = 64
	cyl.cap_top = false
	cyl.cap_bottom = false
	_wall_mesh.mesh = cyl
	_wall_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(1.0, 0.22, 0.32, 0.14)
	wmat.emission_enabled = true
	wmat.emission = Color(1.0, 0.24, 0.34)
	wmat.emission_energy_multiplier = 0.85
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_wall_mesh.material_override = wmat
	add_child(_wall_mesh)

	_ring_mesh = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.988
	tor.outer_radius = 1.012
	tor.rings = 64
	_ring_mesh.mesh = tor
	_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 0.26, 0.22, 0.95)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.28, 0.20)
	rmat.emission_energy_multiplier = 1.6
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mesh.material_override = rmat
	add_child(_ring_mesh)

	_safe_ring_mesh = MeshInstance3D.new()
	var stor := TorusMesh.new()
	stor.inner_radius = 0.992
	stor.outer_radius = 1.008
	stor.rings = 64
	_safe_ring_mesh.mesh = stor
	_safe_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.24, 0.94, 1.0, 0.72)
	smat.emission_enabled = true
	smat.emission = Color(0.24, 0.94, 1.0)
	smat.emission_energy_multiplier = 1.15
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_safe_ring_mesh.material_override = smat
	add_child(_safe_ring_mesh)
	_sync_zone_visuals()

func _sync_zone_visuals() -> void:
	_wall_mesh.position = Vector3(_cur_c.x, 1.2, _cur_c.y)
	_wall_mesh.scale = Vector3(_cur_r, 1.0, _cur_r)
	_ring_mesh.position = Vector3(_cur_c.x, 0.35, _cur_c.y)
	_ring_mesh.scale = Vector3(_cur_r, 1.0, _cur_r)
	_safe_ring_mesh.position = Vector3(_tgt_c.x, 0.28, _tgt_c.y)
	_safe_ring_mesh.scale = Vector3(_tgt_r, 1.0, _tgt_r)
	_safe_ring_mesh.visible = (_phase <= _total_phases and _cur_r > _tgt_r + 0.5)

func _spawn_loot_field() -> void:
	_loots.clear()
	var cnt: int = 24 if loot_level == "low" else (54 if loot_level == "high" else 38)
	var kinds: Array = ["rifle", "rifle", "bazooka", "heavy", "medkit", "shield"]
	for _i in range(cnt):
		var p := Vector2(randf_range(-ARENA_HALF + 10.0, ARENA_HALF - 10.0), randf_range(-ARENA_HALF + 10.0, ARENA_HALF - 10.0))
		if _hits_obstacle(p, 1.5):
			continue
		var kind: String = String(kinds[randi() % kinds.size()])
		var node := Node3D.new()
		node.position = Vector3(p.x, 0.65, p.y)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.1, 0.85, 1.1)
		mi.mesh = bm
		var mat := StandardMaterial3D.new()
		var col: Color = Color(0.16, 0.94, 0.44) if kind == "medkit" else (Color(0.20, 0.86, 1.0) if kind == "shield" else WEAPON_STATS[kind]["col"])
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 1.1
		mi.material_override = mat
		node.add_child(mi)
		var lbl := Label3D.new()
		lbl.text = kind.to_upper()
		lbl.position = Vector3(0, 1.1, 0)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 34
		lbl.outline_size = 6
		lbl.modulate = col
		node.add_child(lbl)
		add_child(node)
		_loots.append({"node": node, "pos": Vector3(p.x, 0.65, p.y), "kind": kind, "active": true})

func _spawn_squads() -> void:
	_units.clear()
	for sq in range(total_squads):
		# Sebar 8 skuad melingkar merata di pinggir pulau (radius 74m) agar tidak bergerombol!
		var base_ang: float = float(sq) / float(total_squads) * TAU + randf_range(-0.14, 0.14)
		var drop_c := Vector2(cos(base_ang) * 74.0, sin(base_ang) * 74.0)
		var col_idx: int = player_color_idx if sq == 0 else ((player_color_idx + sq) % SQUAD_COLORS.size())
		var main_col: Color = SQUAD_COLORS[col_idx]
		var glow_col: Color = main_col.lightened(0.35)
		var plate_col: Color = main_col.darkened(0.25)

		for m in range(SQUAD_SIZE):
			var sp_ang: float = float(m) * (PI * 0.5)
			var up := drop_c + Vector2(cos(sp_ang) * 4.5, sin(sp_ang) * 4.5)
			var root := Node3D.new()
			root.position = Vector3(up.x, 0.0, up.y)
			add_child(root)
			if BuddyModel != null:
				var b := BuddyModel.instantiate()
			b.rotation.y = PI
				_apply_team_mats(b, main_col, plate_col, glow_col)
				root.add_child(b)
			var is_p: bool = (sq == 0 and m == 0)
			if is_p:
				var ring := MeshInstance3D.new()
				var rt := TorusMesh.new()
				rt.inner_radius = 0.9
				rt.outer_radius = 1.1
				ring.mesh = rt
				ring.position = Vector3(0, 0.1, 0)
				var rm := StandardMaterial3D.new()
				rm.albedo_color = Color(1.0, 0.86, 0.16)
				rm.emission_enabled = true
				rm.emission = Color(1.0, 0.82, 0.14)
				rm.emission_energy_multiplier = 1.4
				ring.material_override = rm
				root.add_child(ring)
			var u := {
				"node": root,
				"pos": Vector3(up.x, 0.0, up.y),
				"yaw": atan2(-up.x, -up.y),
				"squad": sq,
				"color": main_col,
				"is_player": is_p,
				"hp": 180.0,
				"max_hp": 180.0,
				"shield": 0.0,
				"weapon": "pistol",
				"fire_cd": 0.0,
				"dash_cd": 0.0,
				"flank_ang": float(m) * 1.57 + randf_range(-0.4, 0.4),
				"alive": true,
			}
			_units.append(u)
			if is_p:
				_active_unit = u

func _apply_team_mats(node: Node, tcol: Color, pcol: Color, gcol: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var m := mi.mesh.surface_get_material(s)
				if m == null:
					continue
				if m.resource_name.contains("TeamColor"):
					var d1 := StandardMaterial3D.new()
					d1.albedo_color = tcol
					mi.set_surface_override_material(s, d1)
				elif m.resource_name.contains("Plate"):
					var d2 := StandardMaterial3D.new()
					d2.albedo_color = pcol
					mi.set_surface_override_material(s, d2)
				elif m.resource_name.contains("Glow"):
					var d3 := StandardMaterial3D.new()
					d3.albedo_color = gcol
					d3.emission_enabled = true
					d3.emission = gcol
					d3.emission_energy_multiplier = 1.4
					mi.set_surface_override_material(s, d3)
	for ch in node.get_children():
		_apply_team_mats(ch, tcol, pcol, gcol)

func _setup_camera() -> void:
	_cam = Camera3D.new()
	_cam.fov = 46.0
	_cam.far = 420.0
	add_child(_cam)
	_cam.current = true

func _spawn_bullet(pos: Vector3, dir: Vector3, w_key: String, owner_sq: int, from_player: bool) -> void:
	var ws: Dictionary = WEAPON_STATS[w_key]
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.34 if w_key == "bazooka" else 0.24
	sph.height = sph.radius * 2.0
	mi.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_color = ws["col"]
	mat.emission_enabled = true
	mat.emission = ws["col"]
	mat.emission_energy_multiplier = 2.0
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	_bullets.append({
		"node": mi,
		"pos": pos,
		"dir": dir.normalized(),
		"spd": float(ws["spd"]),
		"dmg": float(ws["dmg"]),
		"splash": 4.2 if w_key == "bazooka" else 0.0,
		"squad": owner_sq,
		"from_p": from_player,
		"life": 1.4,
	})

func _damage_unit(u: Dictionary, amount: float, attacker_from_player: bool = false) -> void:
	if not bool(u["alive"]):
		return
	var rem: float = amount
	if float(u["shield"]) > 0.0:
		var ab: float = minf(float(u["shield"]), rem)
		u["shield"] = float(u["shield"]) - ab
		rem -= ab
	u["hp"] = maxf(0.0, float(u["hp"]) - rem)
	if float(u["hp"]) <= 0.0:
		u["alive"] = false
		(u["node"] as Node3D).visible = false
		if attacker_from_player and int(u["squad"]) != 0:
			_kills += 1
		if u == _active_unit:
			_switch_to_living_teammate()
		_check_br_winner()

func _switch_to_living_teammate() -> void:
	if not _active_unit.is_empty():
		_active_unit["is_player"] = false
	for u in _units:
		if bool(u["alive"]) and int(u["squad"]) == 0:
			u["is_player"] = true
			_active_unit = u
			_show_banner("GANTI KE REKAN SKUAD!")
			return

func _check_br_winner() -> void:
	if _match_over:
		return
	var alive_squads: Dictionary = {}
	for u in _units:
		if bool(u["alive"]):
			alive_squads[int(u["squad"])] = true
	if not alive_squads.has(0):
		_match_over = true
		_play_sfx("defeat", 0.8)
		_end_title.text = "SKUAD TERELIMINASI (#%d/%d)" % [alive_squads.size() + 1, total_squads]
		_end_sub.text = "Eliminasi: %d lawan  ·  Sisa Skuad: %d" % [_kills, alive_squads.size()]
		_end_overlay.visible = true
	elif alive_squads.size() == 1 and alive_squads.has(0):
		_match_over = true
		_play_sfx("victory", 1.2)
		_end_title.text = "🏆 BOOYAH! JUARA BATTLE ROYALE!"
		_end_sub.text = "Skuad kamu bertahan terakhir dari %d pemain!\nTotal Eliminasi: %d" % [total_squads * SQUAD_SIZE, _kills]
		_end_overlay.visible = true

func _process(delta: float) -> void:
	_anim_t += delta
	if _banner_t > 0.0:
		_banner_t -= delta
		if _banner_t <= 0.0 and _banner_lbl != null:
			_banner_lbl.visible = false
	if _match_over:
		return

	# 1. Update Zona Badai Acak
	if _phase <= _total_phases:
		_phase_t -= delta
		if not _shrinking:
			if _phase_t <= 0.0:
				_shrinking = true
				_start_r = _cur_r
				_start_c = _cur_c
				_phase_t = _shrink_dur
				_show_banner("BADAI FASE %d/%d MENYEMPIT! CEK RADAR!" % [_phase, _total_phases])
				_play_sfx("switch", 0.8)
		else:
			var t: float = clampf(1.0 - (_phase_t / maxf(_shrink_dur, 0.01)), 0.0, 1.0)
			_cur_r = lerpf(_start_r, _tgt_r, t)
			_cur_c = _start_c.lerp(_tgt_c, t)
			if _phase_t <= 0.0:
				_cur_r = _tgt_r
				_cur_c = _tgt_c
				_shrinking = false
				_phase += 1
				if _phase <= _total_phases:
					var f: float = float(_phase) / float(_total_phases)
					_tgt_r = lerpf(_init_r, _final_r, f)
					_tgt_c = Vector2.ZERO.lerp(_final_c, f)
					_phase_t = _wait_dur
				else:
					_tgt_r = _final_r
					_tgt_c = _final_c
		_sync_zone_visuals()

	# 2. Damage badai berkala (tiap 0.8 detik)
	_dmg_tick -= delta
	var do_storm_dmg: bool = (_dmg_tick <= 0.0)
	if do_storm_dmg:
		_dmg_tick = 0.80
	var storm_dmg: float = 9.0 + float(mini(_phase, _total_phases)) * 4.5

	# 3. Input pemain
	var move_in := _joy_vec
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move_in.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move_in.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move_in.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move_in.x += 1.0
	if move_in.length() > 1.0:
		move_in = move_in.normalized()

	var ai_spd: float = 6.2 if difficulty == "easy" else (8.4 if difficulty == "hard" else 7.3)
	var player_in_storm: bool = false
	var alive_count: int = 0
	var alive_sq_map: Dictionary = {}
	var radar_dots: Array = []

	for u in _units:
		if not bool(u["alive"]):
			continue
		alive_count += 1
		var sq: int = int(u["squad"])
		alive_sq_map[sq] = true
		u["fire_cd"] = maxf(0.0, float(u["fire_cd"]) - delta)
		u["dash_cd"] = maxf(0.0, float(u["dash_cd"]) - delta)

		var pos: Vector3 = u["pos"]
		var in_storm: bool = Vector2(pos.x - _cur_c.x, pos.z - _cur_c.y).length() > _cur_r
		if in_storm:
			if bool(u["is_player"]):
				player_in_storm = true
			if do_storm_dmg:
				_damage_unit(u, storm_dmg, false)
				if not bool(u["alive"]):
					continue

		var ws: Dictionary = WEAPON_STATS[String(u["weapon"])]
		var nearest_e: Dictionary = _find_nearest_enemy(u, 32.0)

		if bool(u["is_player"]):
			var v := Vector3(move_in.x, 0.0, move_in.y) * 9.8
			pos += v * delta
			if v.length_squared() > 0.04:
				u["yaw"] = atan2(v.x, v.z)
			elif not nearest_e.is_empty():
				var td: Vector3 = (nearest_e["pos"] as Vector3) - pos
				u["yaw"] = atan2(td.x, td.z)
			if (_hold_fire or Input.is_key_pressed(KEY_SPACE)) and float(u["fire_cd"]) <= 0.0:
				var fdir := Vector3(sin(float(u["yaw"])), 0.0, cos(float(u["yaw"])))
				if not nearest_e.is_empty():
					var td2: Vector3 = (nearest_e["pos"] as Vector3) - pos
					td2.y = 0.0
					if td2.length() < float(ws["range"]) and td2.length_squared() > 0.01:
						fdir = td2.normalized()
						u["yaw"] = atan2(fdir.x, fdir.z)
				_spawn_bullet(pos + Vector3(0, 1.1, 0) + fdir * 1.1, fdir, String(u["weapon"]), sq, true)
				u["fire_cd"] = float(ws["cd"])
				_play_sfx("switch", -6.0)
		else:
			# AI BR Cerdas & Menyebar (anti-gerombol!):
			# 1) Prioritas utama: masuk zona aman jika di luar target zone
			var dist_safe: float = Vector2(pos.x - _tgt_c.x, pos.z - _tgt_c.y).length()
			var move_dir := Vector3.ZERO
			if dist_safe > maxf(4.0, _tgt_r - 2.0):
				var fa: float = float(u["flank_ang"])
				var aim_p := Vector3(_tgt_c.x + cos(fa) * (_tgt_r * 0.45), 0.0, _tgt_c.y + sin(fa) * (_tgt_r * 0.45))
				move_dir = (aim_p - pos).normalized()
			elif String(u["weapon"]) == "pistol":
				# 2) Cari loot senjata terdekat dulu
				var loot_p: Vector3 = _find_nearest_loot(pos, 26.0)
				if loot_p != Vector3.ZERO:
					move_dir = (loot_p - pos).normalized()
			if move_dir == Vector3.ZERO and not nearest_e.is_empty():
				# 3) Bertempur sambil menyebar/strafe (tidak berkerumun satu titik)
				var ep: Vector3 = nearest_e["pos"]
				var to_e: Vector3 = ep - pos
				var d_e: float = to_e.length()
				var dir_e: Vector3 = to_e.normalized()
				var strafe := Vector3(-dir_e.z, 0.0, dir_e.x) * sin(_anim_t * 1.4 + float(u["flank_ang"]))
				if d_e > 16.0:
					move_dir = (dir_e + strafe * 0.45).normalized()
				elif d_e < 8.5:
					move_dir = (-dir_e + strafe * 0.65).normalized()
				else:
					move_dir = strafe.normalized()
			elif move_dir == Vector3.ZERO:
				# Patroli menyebar di dalam zona aman
				var fa2: float = float(u["flank_ang"]) + _anim_t * 0.12
				var pat := Vector3(_tgt_c.x + cos(fa2) * (_tgt_r * 0.60), 0.0, _tgt_c.y + sin(fa2) * (_tgt_r * 0.60))
				if pos.distance_to(pat) > 3.5:
					move_dir = (pat - pos).normalized()

			pos += move_dir * ai_spd * delta
			if not nearest_e.is_empty():
				var td3: Vector3 = (nearest_e["pos"] as Vector3) - pos
				u["yaw"] = atan2(td3.x, td3.z)
				if td3.length() < float(ws["range"]) and float(u["fire_cd"]) <= 0.0:
					_spawn_bullet(pos + Vector3(0, 1.1, 0) + td3.normalized() * 1.1, td3.normalized(), String(u["weapon"]), sq, false)
					u["fire_cd"] = float(ws["cd"]) * (1.6 if difficulty == "easy" else (1.05 if difficulty == "hard" else 1.3))
			elif move_dir.length_squared() > 0.04:
				u["yaw"] = atan2(move_dir.x, move_dir.z)

		# Batas pulau + hindari obstacle
		pos.x = clampf(pos.x, -ARENA_HALF + 2.0, ARENA_HALF - 2.0)
		pos.z = clampf(pos.z, -ARENA_HALF + 2.0, ARENA_HALF - 2.0)
		for o in _obstacles:
			var op: Vector2 = o["pos"]
			var d2 := Vector2(pos.x - op.x, pos.z - op.y)
			var mr: float = float(o["r"]) + 0.85
			if d2.length() < mr and d2.length_squared() > 0.001:
				var pushed: Vector2 = op + d2.normalized() * mr
				pos.x = pushed.x
				pos.z = pushed.y

		# Ambil loot senjata / medkit / shield langsung tanpa Pad!
		for lt in _loots:
			if not bool(lt["active"]):
				continue
			var lp: Vector3 = lt["pos"]
			if Vector2(pos.x - lp.x, pos.z - lp.z).length() < 2.0:
				var k: String = String(lt["kind"])
				var taken: bool = false
				if k == "medkit" and float(u["hp"]) < float(u["max_hp"]):
					u["hp"] = minf(float(u["max_hp"]), float(u["hp"]) + 85.0)
					taken = true
				elif k == "shield" and float(u["shield"]) < 90.0:
					u["shield"] = 100.0
					taken = true
				elif WEAPON_STATS.has(k) and (bool(u["is_player"]) or String(u["weapon"]) == "pistol"):
					u["weapon"] = k
					taken = true
				if taken:
					lt["active"] = false
					(lt["node"] as Node3D).visible = false
					if bool(u["is_player"]):
						_play_sfx("build", 0.2)
						_show_banner("LOADOUT: %s DIAMBIL!" % k.to_upper())
					break

		u["pos"] = pos
		var nd: Node3D = u["node"]
		nd.position = pos
		nd.rotation.y = float(u["yaw"])
		radar_dots.append({"p": Vector2(pos.x, pos.z), "c": Color(1.0, 0.90, 0.16) if bool(u["is_player"]) else u["color"], "me": bool(u["is_player"])})

	# 4. Update Peluru
	var keep_b: Array = []
	for b in _bullets:
		b["life"] = float(b["life"]) - delta
		var bnode: Node3D = b["node"]
		var hit: bool = false
		if float(b["life"]) > 0.0 and is_instance_valid(bnode):
			var bpos: Vector3 = (b["pos"] as Vector3) + (b["dir"] as Vector3) * float(b["spd"]) * delta
			b["pos"] = bpos
			bnode.position = bpos
			if _hits_obstacle(Vector2(bpos.x, bpos.z), 0.2):
				hit = true
			else:
				for u in _units:
					if not bool(u["alive"]) or int(u["squad"]) == int(b["squad"]):
						continue
					if Vector2(bpos.x - (u["pos"] as Vector3).x, bpos.z - (u["pos"] as Vector3).z).length() < 1.25:
						_damage_unit(u, float(b["dmg"]), bool(b["from_p"]))
						if float(b["splash"]) > 0.0:
							for u2 in _units:
								if bool(u2["alive"]) and int(u2["squad"]) != int(b["squad"]) and u2 != u:
									if Vector2(bpos.x - (u2["pos"] as Vector3).x, bpos.z - (u2["pos"] as Vector3).z).length() < float(b["splash"]):
										_damage_unit(u2, float(b["dmg"]) * 0.55, bool(b["from_p"]))
						hit = true
						break
		if hit or float(b["life"]) <= 0.0:
			if is_instance_valid(bnode):
				bnode.queue_free()
		else:
			keep_b.append(b)
	_bullets = keep_b

	# 5. Kamera & HUD
	var focus: Vector3 = _active_unit["pos"] if (not _active_unit.is_empty() and bool(_active_unit["alive"])) else Vector3(_cur_c.x, 0.0, _cur_c.y)
	_cam.position = _cam.position.lerp(focus + Vector3(0, 21.5, 18.0), minf(1.0, 6.5 * delta))
	_cam.look_at(focus + Vector3(0, 0.8, 0), Vector3.UP)

	if _zone_lbl != null:
		if _phase > _total_phases:
			_zone_lbl.text = "ZONA AKHIR · R=%dm" % int(roundf(_cur_r))
		elif _shrinking:
			_zone_lbl.text = "BADAI %d/%d · %.0fd" % [_phase, _total_phases, ceilf(maxf(0.0, _phase_t))]
		else:
			_zone_lbl.text = "ZONA %d/%d · %.0fd" % [_phase, _total_phases, ceilf(maxf(0.0, _phase_t))]
	if _alive_lbl != null:
		_alive_lbl.text = "HIDUP: %d  ·  SKUAD: %d/%d  ·  KILL: %d" % [alive_count, alive_sq_map.size(), total_squads, _kills]
	if _stats_lbl != null and not _active_unit.is_empty():
		var wn: String = String(WEAPON_STATS[String(_active_unit["weapon"])]["name"])
		_stats_lbl.text = "HP: %d  ·  SHIELD: %d  ·  %s" % [int(ceilf(float(_active_unit["hp"]))), int(ceilf(float(_active_unit["shield"]))), wn]
	if _danger_rect != null:
		var ta: float = (0.14 + 0.06 * sin(_anim_t * 6.0)) if player_in_storm else 0.0
		_danger_rect.color.a = lerpf(_danger_rect.color.a, ta, 8.0 * delta)
	if _radar != null:
		_radar.cur_c = _cur_c
		_radar.cur_r = _cur_r
		_radar.tgt_c = _tgt_c
		_radar.tgt_r = _tgt_r
		_radar.dots = radar_dots
		_radar.queue_redraw()

func _find_nearest_enemy(me: Dictionary, max_r: float) -> Dictionary:
	var my_sq: int = int(me["squad"])
	var mp: Vector3 = me["pos"]
	var best: Dictionary = {}
	var best_d2: float = max_r * max_r
	for u in _units:
		if not bool(u["alive"]) or int(u["squad"]) == my_sq:
			continue
		var d2: float = mp.distance_squared_to(u["pos"])
		if d2 < best_d2:
			best_d2 = d2
			best = u
	return best

func _find_nearest_loot(pos: Vector3, max_r: float) -> Vector3:
	var best := Vector3.ZERO
	var best_d2: float = max_r * max_r
	for lt in _loots:
		if not bool(lt["active"]):
			continue
		var k: String = String(lt["kind"])
		if not WEAPON_STATS.has(k):
			continue
		var d2: float = pos.distance_squared_to(lt["pos"])
		if d2 < best_d2:
			best_d2 = d2
			best = lt["pos"]
	return best

func _make_box(bg: Color, r: int, border: Color = Color(0.05, 0.08, 0.14), bw: int = 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(r)
	sb.border_color = border
	sb.set_border_width_all(bw)
	return sb

func _hud_lbl(txt: String, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.12))
	l.add_theme_constant_override("outline_size", 5)
	return l

func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 15
	add_child(_canvas)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	_canvas.add_child(root)

	_danger_rect = ColorRect.new()
	_danger_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_danger_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_danger_rect.color = Color(0.95, 0.10, 0.16, 0.0)
	root.add_child(_danger_rect)

	var top := HBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 16
	top.offset_right = -16
	top.offset_top = 12
	top.offset_bottom = 60
	top.add_theme_constant_override("separation", 12)
	root.add_child(top)

	var pill_l := PanelContainer.new()
	pill_l.add_theme_stylebox_override("panel", _make_box(Color(0.07, 0.11, 0.22, 0.88), 16, Color(0.22, 0.88, 1.0), 2))
	top.add_child(pill_l)
	_stats_lbl = _hud_lbl("HP: 180 · SHIELD: 0 · PISTOL", 16, Color(0.96, 0.98, 1.0))
	_stats_lbl.custom_minimum_size = Vector2(260, 0)
	pill_l.add_child(_stats_lbl)

	var sp1 := Control.new()
	sp1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp1)

	var pill_c := PanelContainer.new()
	pill_c.add_theme_stylebox_override("panel", _make_box(Color(0.07, 0.11, 0.22, 0.90), 18, Color(1.0, 0.34, 0.28), 3))
	top.add_child(pill_c)
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 16)
	pill_c.add_child(ch)
	_zone_lbl = _hud_lbl("ZONA 1/4 · 18d", 16, Color(1.0, 0.84, 0.20))
	_alive_lbl = _hud_lbl("HIDUP: 32 · SKUAD: 8/8", 16, Color(0.24, 0.94, 1.0))
	ch.add_child(_zone_lbl)
	ch.add_child(_alive_lbl)

	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp2)

	var exit_btn := Button.new()
	exit_btn.text = "◀ Lobi"
	exit_btn.focus_mode = Control.FOCUS_NONE
	exit_btn.custom_minimum_size = Vector2(104, 44)
	exit_btn.add_theme_font_size_override("font_size", 17)
	exit_btn.add_theme_stylebox_override("normal", _make_box(Color(0.24, 0.30, 0.44, 0.92), 16))
	exit_btn.pressed.connect(func(): exit_requested.emit())
	top.add_child(exit_btn)

	# Minimap Radar BR di kanan atas
	_radar = BrRadar.new()
	_radar.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_radar.offset_right = -18
	_radar.offset_top = 70
	_radar.offset_left = -166
	_radar.offset_bottom = 218
	root.add_child(_radar)

	_banner_lbl = _hud_lbl("", 22, Color(1.0, 0.86, 0.18))
	_banner_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner_lbl.offset_left = -320
	_banner_lbl.offset_right = 320
	_banner_lbl.offset_top = 72
	_banner_lbl.visible = false
	root.add_child(_banner_lbl)

	# Joystick kiri bawah
	_joy_bg = Panel.new()
	_joy_bg.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_joy_bg.offset_left = 34
	_joy_bg.offset_bottom = -26
	_joy_bg.offset_top = -174
	_joy_bg.offset_right = 182
	_joy_bg.add_theme_stylebox_override("panel", _make_box(Color(0.08, 0.14, 0.26, 0.55), 74, Color(0.22, 0.86, 1.0, 0.7), 3))
	root.add_child(_joy_bg)
	_joy_knob = Panel.new()
	_joy_knob.size = Vector2(58, 58)
	_joy_knob.position = Vector2(45, 45)
	_joy_knob.add_theme_stylebox_override("panel", _make_box(Color(0.22, 0.86, 1.0, 0.90), 29, Color(1, 1, 1), 3))
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_bg.add_child(_joy_knob)
	_joy_bg.gui_input.connect(_on_joy_input)

	# Tombol Aksi Kanan Bawah: GANTI + DASH + TEMBAK
	var act := HBoxContainer.new()
	act.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	act.offset_right = -24
	act.offset_bottom = -24
	act.offset_left = -360
	act.offset_top = -142
	act.add_theme_constant_override("separation", 12)
	root.add_child(act)

	var sw_btn := Button.new()
	sw_btn.text = "GANTI\n🔄"
	sw_btn.focus_mode = Control.FOCUS_NONE
	sw_btn.custom_minimum_size = Vector2(92, 92)
	sw_btn.add_theme_font_size_override("font_size", 16)
	sw_btn.add_theme_stylebox_override("normal", _make_box(Color(0.22, 0.42, 0.88, 0.90), 46, Color(1, 1, 1), 3))
	sw_btn.pressed.connect(_switch_to_living_teammate)
	act.add_child(sw_btn)

	var dash_btn := Button.new()
	dash_btn.text = "DASH\n⚡"
	dash_btn.focus_mode = Control.FOCUS_NONE
	dash_btn.custom_minimum_size = Vector2(100, 100)
	dash_btn.add_theme_font_size_override("font_size", 18)
	dash_btn.add_theme_stylebox_override("normal", _make_box(Color(0.18, 0.62, 0.96, 0.90), 50, Color(1, 1, 1), 3))
	dash_btn.pressed.connect(func():
		if not _active_unit.is_empty() and bool(_active_unit["alive"]) and float(_active_unit["dash_cd"]) <= 0.0:
			var d := Vector3(sin(float(_active_unit["yaw"])), 0.0, cos(float(_active_unit["yaw"])))
			_active_unit["pos"] = (_active_unit["pos"] as Vector3) + d * 5.5
			_active_unit["dash_cd"] = 2.0
			_play_sfx("switch", 0.5)
	)
	act.add_child(dash_btn)

	var fire_btn := Button.new()
	fire_btn.text = "TEMBAK\n🔥"
	fire_btn.focus_mode = Control.FOCUS_NONE
	fire_btn.custom_minimum_size = Vector2(122, 116)
	fire_btn.add_theme_font_size_override("font_size", 19)
	fire_btn.add_theme_stylebox_override("normal", _make_box(Color(0.96, 0.30, 0.18, 0.92), 58, Color(1.0, 0.84, 0.16), 4))
	fire_btn.button_down.connect(func(): _hold_fire = true)
	fire_btn.button_up.connect(func(): _hold_fire = false)
	act.add_child(fire_btn)

	# Overlay Akhir
	_end_overlay = CenterContainer.new()
	_end_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_overlay.visible = false
	root.add_child(_end_overlay)
	var ep := PanelContainer.new()
	ep.custom_minimum_size = Vector2(540, 0)
	ep.add_theme_stylebox_override("panel", _make_box(Color(0.08, 0.13, 0.25, 0.96), 26, Color(1.0, 0.80, 0.14), 5))
	_end_overlay.add_child(ep)
	var em := MarginContainer.new()
	em.add_theme_constant_override("margin_left", 24)
	em.add_theme_constant_override("margin_right", 24)
	em.add_theme_constant_override("margin_top", 22)
	em.add_theme_constant_override("margin_bottom", 22)
	ep.add_child(em)
	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 14)
	em.add_child(ev)
	_end_title = _hud_lbl("SELESAI", 30, Color(1.0, 0.82, 0.16))
	ev.add_child(_end_title)
	_end_sub = _hud_lbl("", 18, Color(0.95, 0.97, 1.0))
	ev.add_child(_end_sub)
	var ebtns := HBoxContainer.new()
	ebtns.alignment = BoxContainer.ALIGNMENT_CENTER
	ebtns.add_theme_constant_override("separation", 14)
	ev.add_child(ebtns)
	var retry := Button.new()
	retry.text = "MAIN LAGI ▶"
	retry.focus_mode = Control.FOCUS_NONE
	retry.custom_minimum_size = Vector2(190, 54)
	retry.add_theme_font_size_override("font_size", 19)
	retry.add_theme_stylebox_override("normal", _make_box(Color(0.14, 0.82, 0.44), 20))
	retry.pressed.connect(func(): restart_requested.emit())
	ebtns.add_child(retry)
	var lob := Button.new()
	lob.text = "KEMBALI KE LOBI"
	lob.focus_mode = Control.FOCUS_NONE
	lob.custom_minimum_size = Vector2(190, 54)
	lob.add_theme_font_size_override("font_size", 18)
	lob.add_theme_stylebox_override("normal", _make_box(Color(0.26, 0.34, 0.48), 20))
	lob.pressed.connect(func(): exit_requested.emit())
	ebtns.add_child(lob)

func _on_joy_input(ev: InputEvent) -> void:
	var ctr := _joy_bg.size * 0.5
	if ev is InputEventScreenTouch:
		var st := ev as InputEventScreenTouch
		if st.pressed and _joy_touch_id == -1:
			_joy_touch_id = st.index
			_update_joy(st.position - ctr)
		elif not st.pressed and st.index == _joy_touch_id:
			_joy_touch_id = -1
			_reset_joy()
	elif ev is InputEventScreenDrag:
		var sd := ev as InputEventScreenDrag
		if sd.index == _joy_touch_id:
			_update_joy(sd.position - ctr)
	elif ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_joy_touch_id = 99
				_update_joy(mb.position - ctr)
			else:
				_joy_touch_id = -1
				_reset_joy()
	elif ev is InputEventMouseMotion and _joy_touch_id == 99:
		_update_joy((ev as InputEventMouseMotion).position - ctr)

func _update_joy(delta_v: Vector2) -> void:
	var max_r: float = 52.0
	var clamped: Vector2 = delta_v.limit_length(max_r)
	_joy_vec = clamped / max_r
	_joy_knob.position = _joy_bg.size * 0.5 + clamped - _joy_knob.size * 0.5

func _reset_joy() -> void:
	_joy_vec = Vector2.ZERO
	_joy_knob.position = _joy_bg.size * 0.5 - _joy_knob.size * 0.5
