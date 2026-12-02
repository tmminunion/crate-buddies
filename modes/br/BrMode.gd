extends Node3D
# Mode BATTLE ROYALE 2.0 (CODM / PUBG / Fortnite / Free Fire Style):
#   - Medan 3D berbukit asli dari Terrain.gd (diperluas 1.35x) + 2 pulau terpisah berjembatan!
#   - 0 Markas / 0 Pad — 32 Pemain (8 Skuad x 4) atau 16 Pemain (4 Skuad x 4), Last Squad Standing
#   - Supply Drop jatuh dari langit dengan PARASUT 3D + SINAR ORANYE KE LANGIT!
#   - NPC Netral (Boss Mega Welder, Cargo Bot, Scrap Raider) berkeliaran membawa loot langka
#   - Kontrol Sentuh Multi-Touch seragam gaya Deathmatch (UnifiedTouchPad.gd)

const BuddyModel: PackedScene = preload("res://assets/models/buddy.glb")
const TerrainScript = preload("res://scripts/Terrain.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")
const BrSceneryScript = preload("res://modes/br/BrScenery.gd")
const UnifiedTouchPad = preload("res://scripts/UnifiedTouchPad.gd")
const QuickCommandBar = preload("res://scripts/QuickCommandBar.gd")
const VictoryShowcase = preload("res://scripts/VictoryShowcase.gd")

const MatchStatsScript = preload("res://scripts/MatchStats.gd")
signal exit_requested
signal restart_requested

const SQUAD_SIZE: int = 4
const AIR_PLANE: int = 0   # di pesawat
const AIR_FALL: int = 1    # jatuh bebas
const AIR_CHUTE: int = 2   # parasut terbuka
const AIR_LAND: int = 3    # sudah mendarat
const PLANE_ALT: float = 96.0
const PHASE_COUNTS: Dictionary = {"slow": 5, "normal": 4, "fast": 3}
# Satu fase = tunggu (lingkaran baru DITANDAI di peta) + menyempit. Normal = 60 dtk tunggu + 60 dtk menyempit.
const WAIT_TIMES: Dictionary = {"slow": 90.0, "normal": 60.0, "fast": 40.0}
const SHRINK_TIMES: Dictionary = {"slow": 90.0, "normal": 60.0, "fast": 30.0}
# Peluru maksimum per senjata (1 peluru per tembakan; shotgun 1 per tembakan walau 4 pelet)
const AMMO_MAX: Dictionary = {"smg": 120, "ar": 90, "lmg": 150, "shotgun": 28, "arctic": 14, "bazooka": 8, "heavy": 130}
# Tier senjata: loot di tanah hanya menggantikan slot aktif bila tier-nya lebih tinggi
const WEAPON_TIER: Dictionary = {"smg": 1, "shotgun": 2, "ar": 2, "lmg": 3, "arctic": 3, "bazooka": 3, "heavy": 4}

const SQUAD_COLORS: Array = [
	Color(0.09, 0.24, 0.62),  # 0 Biru
	Color(0.88, 0.18, 0.20),  # 1 Merah
	Color(0.96, 0.76, 0.12),  # 2 Kuning
	Color(0.14, 0.76, 0.36),  # 3 Hijau
	Color(0.62, 0.20, 0.88),  # 4 Ungu
	Color(0.98, 0.46, 0.12),  # 5 Oranye
	Color(0.12, 0.80, 0.88),  # 6 Cyan
	Color(0.92, 0.28, 0.68),  # 7 Magenta
]

const WEAPON_STATS: Dictionary = {
	"smg":     {"name": "MP5 SMG",    "dmg": 18.0, "cd": 0.10, "spd": 46.0, "range": 24.0, "pellets": 1, "col": Color(0.22, 0.88, 1.0)},
	"ar":      {"name": "M4 AR",      "dmg": 24.0, "cd": 0.15, "spd": 50.0, "range": 32.0, "pellets": 1, "col": Color(0.18, 0.96, 0.50)},
	"lmg":     {"name": "CHOPPER LMG","dmg": 26.0, "cd": 0.12, "spd": 48.0, "range": 34.0, "pellets": 1, "col": Color(1.0, 0.68, 0.14)},
	"shotgun": {"name": "BY15 SG",    "dmg": 18.0, "cd": 0.58, "spd": 42.0, "range": 17.0, "pellets": 4, "col": Color(0.96, 0.26, 0.32)},
	"arctic":  {"name": "ARCTIC .50", "dmg": 92.0, "cd": 0.92, "spd": 74.0, "range": 54.0, "pellets": 1, "col": Color(0.58, 0.94, 1.0)},
	"bazooka": {"name": "BAZOOKA",    "dmg": 74.0, "cd": 0.95, "spd": 34.0, "range": 36.0, "pellets": 1, "col": Color(1.0, 0.44, 0.12)},
	"heavy":   {"name": "MINIGUN",    "dmg": 34.0, "cd": 0.18, "spd": 48.0, "range": 34.0, "pellets": 1, "col": Color(1.0, 0.86, 0.18)},
}

var map_id: String = "island"
var difficulty: String = "normal"
var player_color_idx: int = 0
var total_squads: int = 8
var squad_size: int = 4        # 1 = Solo, 2 = Duo, 4 = Skuad
var total_players: int = 32
var loot_level: String = "normal"
var _sfx_owner: Node = null

var _terrain = null
var _arena_half: Vector2 = Vector2(92.0, 92.0)
var _cam: Camera3D
var _units: Array = []
var _active_unit: Dictionary = {}
var _bullets: Array = []
var _loots: Array = []       # {node, chute, beam, pos, ground_y, falling, kind, active}
var _npcs: Array = []        # {node, pos, hp, max_hp, kind, speed, dmg, cd}
var _obstacles: Array = []
var _obs_grid: Dictionary = {}   # hash grid rintangan (ratusan objek tanpa membebani loop per-unit)
const OBS_CELL: float = 40.0
const UNIT_CELL: float = 36.0           # hash grid unit (pencarian musuh, separasi, peluru) untuk 100 pemain
const LOOT_CELL: float = 40.0
const LOD_DETAIL_D2: float = 85.0 * 85.0    # lebih jauh dari 85 m: proxy ringan
const LOD_HIDE_D2: float = 340.0 * 340.0    # lebih jauh dari 340 m: tidak digambar
var _ugrid: Dictionary = {}
var _lgrid: Dictionary = {}
var _lgrid_t: float = 0.0
var _lod_t: float = 0.0
var _lite_body_m: CapsuleMesh = null
var _lite_head_m: SphereMesh = null
var _lite_gun_m: BoxMesh = null
var _lite_gun_mat: StandardMaterial3D = null
var _bullet_assets: Dictionary = {}
var _armories: Array = []    # Daftar titik Weapon Center / Armory tetap
var _aim_lock_ring: MeshInstance3D = null   # Cincin neon penanda target terkunci Auto-Aim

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
var _airdrop_t: float = 1.2
var _opening_drop_done: bool = false
var _no_gun_warn_cd: float = 0.0
var _wall_mesh: MeshInstance3D
var _ring_mesh: MeshInstance3D
var _safe_ring_mesh: MeshInstance3D
var _zone_plan: Array = []        # per fase: {"c": Vector2, "r": float}; tiap lingkaran baru ada DI DALAM yang lama
var _slot_cards: Array = []       # HUD 2 slot senjata
var _squad_rows: Array = []       # HUD HP skuad (kiri)
var _squad_panel: PanelContainer = null
var _squad_title: Label = null
var _sb_slot_on: StyleBoxFlat = null
var _sb_slot_off: StyleBoxFlat = null
var _sb_row_me: StyleBoxFlat = null
var _sb_row: StyleBoxFlat = null
var _sb_hp: Array = []

var _kills: int = 0
var _match_over: bool = false
var _anim_t: float = 0.0
var _cam_mode: int = 0            # 0 = TPS (di belakang pemain + geser jempol kanan), 1 = ATAS (klasik)
var _cam_yaw: float = 0.0
var _cam_pitch: float = 0.34
var _cam_drag_id: int = -1
var _cam_idle: float = 0.0       # detik sejak geser kamera terakhir (untuk pemulihan otomatis)
var _cam_btn: Button = null

# Fase terjun: pesawat melintas pulau, tiap pemain lompat sendiri & turun dengan parasut
var _plane: Node3D = null
var _plane_active: bool = false
var _plane_pos: Vector3 = Vector3.ZERO
var _plane_start: Vector3 = Vector3.ZERO
var _plane_dir: Vector3 = Vector3.FORWARD
var _plane_speed: float = 11.0
var _flight_t: float = 0.0
var _flight_dur: float = 17.0
var _player_jump_req: bool = false
var _jump_btn: Button = null
var _squad_land: Dictionary = {}

# HUD & Unified Multi-Touch Pad
var _canvas: CanvasLayer
var _touch_pad: Control
var _cmd_bar: PanelContainer
var _squad_order: String = "follow"
var _zone_lbl: Label
var _alive_lbl: Label
var _squad_cnt_lbl: Label
var _kill_lbl: Label
var _banner_lbl: Label
var _banner_t: float = 0.0
var _danger_rect: ColorRect
var _radar: BrRadar
var _end_overlay: Control
var _end_title: Label
var _end_sub: Label


class BrRadar extends Control:
	var half_size: float = 500.0
	var cur_c: Vector2 = Vector2.ZERO
	var cur_r: float = 200.0
	var tgt_c: Vector2 = Vector2.ZERO
	var tgt_r: float = 140.0
	var me_pos: Vector2 = Vector2.ZERO
	var me_yaw: float = 0.0
	var me_valid: bool = false
	var dots: Array = []
	var drop_dots: Array = []
	var armory_dots: Array = []
	var weapon_dots: Array = []

	func _init() -> void:
		custom_minimum_size = Vector2(220, 220)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var ctr := size * 0.5
		var r: float = minf(size.x, size.y) * 0.48
		draw_circle(ctr, r, Color(0.05, 0.09, 0.17, 0.88))
		draw_arc(ctr, r, 0.0, TAU, 56, Color(0.22, 0.88, 1.0, 0.88), 2.8, true)
		draw_line(Vector2(ctr.x - r + 6.0, ctr.y), Vector2(ctr.x + r - 6.0, ctr.y), Color(0.22, 0.88, 1.0, 0.12), 1.0)
		draw_line(Vector2(ctr.x, ctr.y - r + 6.0), Vector2(ctr.x, ctr.y + r - 6.0), Color(0.22, 0.88, 1.0, 0.12), 1.0)
		var sc: float = (r - 6.0) / maxf(half_size, 1.0)
		# Isi lembut zona aman + cincin zona aman & badai
		var safe_p: Vector2 = ctr + tgt_c * sc
		var safe_r: float = minf(r - 3.0, tgt_r * sc)
		draw_circle(safe_p, safe_r, Color(0.20, 0.92, 1.0, 0.09))
		draw_arc(ctr + cur_c * sc, minf(r - 2.0, cur_r * sc), 0.0, TAU, 56, Color(1.0, 0.28, 0.24, 0.95), 2.5, true)
		draw_arc(safe_p, safe_r, 0.0, TAU, 56, Color(0.92, 0.98, 1.0, 0.95), 2.0, true)
		# Tanda (+) pusat zona aman
		draw_line(safe_p + Vector2(-4.0, 0.0), safe_p + Vector2(4.0, 0.0), Color(0.24, 0.96, 1.0, 0.85), 1.5)
		draw_line(safe_p + Vector2(0.0, -4.0), safe_p + Vector2(0.0, 4.0), Color(0.24, 0.96, 1.0, 0.85), 1.5)
		for wd in weapon_dots:
			var wp: Vector2 = wd * sc
			if wp.length() <= r - 5.0:
				draw_circle(ctr + wp, 1.8, Color(0.55, 1.0, 0.42, 0.65))
		for ad in armory_dots:
			var ap: Vector2 = ad * sc
			if ap.length() <= r - 5.0:
				draw_rect(Rect2(ctr + ap - Vector2(3.5, 3.5), Vector2(7.0, 7.0)), Color(0.20, 0.96, 1.0))
		for dd in drop_dots:
			var rp: Vector2 = dd * sc
			if rp.length() <= r - 5.0:
				draw_circle(ctr + rp, 3.8, Color(1.0, 0.62, 0.12))
		for d in dots:
			if bool(d["me"]):
				continue
			var rp: Vector2 = (d["p"] as Vector2) * sc
			if rp.length() > r - 5.0:
				continue
			draw_circle(ctr + rp, 2.6, d["c"])
		# Posisi diri sendiri selalu digambar PALING ATAS + garis pandu ke zona aman + panah arah
		if me_valid:
			var mp: Vector2 = me_pos * sc
			if mp.length() > r - 6.0:
				mp = mp.normalized() * (r - 6.0)
			var me_pt: Vector2 = ctr + mp
			# Garis pandu putih-cyan dari pemain ke pusat zona aman jika di luar zona aman
			if me_pos.distance_to(tgt_c) > tgt_r * 0.92:
				draw_line(me_pt, safe_p, Color(1.0, 1.0, 1.0, 0.72), 1.8, true)
			# Halo limau menyala + segitiga panah arah hadap
			draw_circle(me_pt, 9.0, Color(0.22, 1.0, 0.48, 0.28))
			draw_arc(me_pt, 9.0, 0.0, TAU, 24, Color(0.32, 1.0, 0.56, 0.95), 1.6, true)
			var fwd := Vector2(sin(me_yaw), cos(me_yaw)).normalized()
			var side := Vector2(-fwd.y, fwd.x)
			var tri := PackedVector2Array([
				me_pt + fwd * 8.5,
				me_pt - fwd * 5.0 + side * 5.2,
				me_pt - fwd * 5.0 - side * 5.2,
			])
			draw_colored_polygon(tri, Color(1.0, 0.96, 0.20))
			draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0.05, 0.08, 0.12), 1.6, true)


func start_mode(cfg: Dictionary) -> void:
	map_id = String(cfg.get("map", "island"))
	difficulty = String(cfg.get("difficulty", "normal"))
	player_color_idx = int(cfg.get("player_color", 0))
	var opts: Dictionary = cfg.get("options", {})
	var z_key: String = String(opts.get("zone", "normal"))
	loot_level = String(opts.get("loot", "normal"))
	var p_cnt: int = int(opts.get("players", 32))
	var team_key: String = String(opts.get("team", "squad"))
	squad_size = 1 if team_key == "solo" else (2 if team_key == "duo" else 4)
	total_players = p_cnt
	total_squads = maxi(2, int(ceilf(float(p_cnt) / float(squad_size))))
	_sfx_owner = cfg.get("sfx_owner", null)

	_total_phases = int(PHASE_COUNTS.get(z_key, 4))
	_wait_dur = float(WAIT_TIMES.get(z_key, 18.0))
	_shrink_dur = float(SHRINK_TIMES.get(z_key, 13.0))

	_build_br_terrain()
	_init_random_zone()
	_spawn_loot_field()
	_spawn_neutral_npcs()
	_spawn_squads()
	_setup_camera()
	_build_hud()
	_setup_flight()
	_show_banner("BATTLE ROYALE %d PEMAIN (%s) — NAIK PESAWAT, TEKAN LOMPAT!" % [total_squads * squad_size, _team_noun().to_upper()])

# Zona geser kamera TPS: sisi kanan layar, di luar tombol aksi kanan bawah & top bar.
# Batas kiri 46% (sedikit di kanan area joystick 45%) supaya satu jari tidak dipakai dua kontrol sekaligus.
func _cam_zone_ok(pos: Vector2, vp: Vector2) -> bool:
	if pos.x < vp.x * 0.46 or pos.y < 76.0:
		return false
	return not (pos.x > vp.x - 410.0 and pos.y > vp.y - 310.0)

func _input(event: InputEvent) -> void:
	if _cam_mode != 0 or _match_over:
		_cam_drag_id = -1   # jangan biarkan sentuhan "tersangkut" saat kamera ganti mode / pertandingan selesai
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			if _cam_drag_id == -1 and _cam_zone_ok(st.position, vp):
				_cam_drag_id = st.index
				_cam_idle = 0.0
		elif st.index == _cam_drag_id:
			_cam_drag_id = -1   # jari dilepas ATAU sentuhan dibatalkan sistem (mis. gestur tepi layar Android)
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		# Pemulihan: bila awal sentuhan terlewat / dicuri sistem tetapi jari tetap menggeser di zona kamera, adopsi sebagai kamera
		if _cam_drag_id == -1 and _cam_zone_ok(sd.position, vp):
			var owned: bool = _touch_pad != null and _touch_pad.has_method("owns_touch") and _touch_pad.owns_touch(sd.index)
			if not owned:
				_cam_drag_id = sd.index
		if sd.index == _cam_drag_id:
			# batasi lonjakan delta (mis. sesudah sentuhan terputus) agar pandangan tidak melompat
			var rx: float = clampf(sd.relative.x, -60.0, 60.0)
			var ry: float = clampf(sd.relative.y, -60.0, 60.0)
			_cam_yaw -= rx * 0.0065
			_cam_pitch = clampf(_cam_pitch + ry * 0.0040, 0.20, 0.68)
			_cam_idle = 0.0

func _play_sfx(sfx_name: String, vol: float = 0.0) -> void:
	if _sfx_owner != null and _sfx_owner.has_method("play_sfx"):
		_sfx_owner.play_sfx(sfx_name, vol)

func _show_banner(txt: String) -> void:
	if _banner_lbl != null:
		_banner_lbl.text = txt
		_banner_lbl.visible = true
		_banner_t = 2.6

func _gh(x: float, z: float) -> float:
	if _terrain != null:
		var h: float = _terrain.height_at(x, z)
		return maxf(h, _terrain.water_y + 0.15)
	return 0.0

func _build_br_terrain() -> void:
	var raw_def: Dictionary = MapLoader.load_map(map_id)
	var d: Dictionary = MapLoader.scale_for_br(raw_def)

	_terrain = TerrainScript.new()
	_terrain.build(d)
	_arena_half = _terrain.arena_half()
	var pal: Dictionary = _terrain.get_palette()

	# Laut luar + permukaan bukit halus dari Terrain.gd
	var outer := MeshInstance3D.new()
	var oplane := PlaneMesh.new()
	oplane.size = Vector2(1150, 1150)
	outer.mesh = oplane
	outer.position = Vector3(0, -2.6, 0)
	var omat := StandardMaterial3D.new()
	omat.albedo_color = pal["outer"]
	outer.material_override = omat
	add_child(outer)

	var ground := MeshInstance3D.new()
	ground.mesh = _terrain.make_mesh()
	var gmat := StandardMaterial3D.new()
	gmat.vertex_color_use_as_albedo = true
	gmat.vertex_color_is_srgb = true
	gmat.roughness = 0.88
	gmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ground.material_override = gmat
	add_child(ground)

	var water := MeshInstance3D.new()
	var wplane := PlaneMesh.new()
	wplane.size = Vector2(_terrain.hx * 2.4, _terrain.hz * 2.4)
	water.mesh = wplane
	water.position = Vector3(0, _terrain.water_y, 0)
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = pal["water"]
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.roughness = 0.14
	water.material_override = wmat
	add_child(water)

	# 2 Pulau Terpisah di luar tepi Timur & Barat + Jembatan Penghubung!
	var islet_mat := StandardMaterial3D.new()
	islet_mat.albedo_color = MapLoader.color(d["menu"]["ground"])
	var bridge_mat := StandardMaterial3D.new()
	bridge_mat.albedo_color = Color(0.46, 0.32, 0.18)
	for sx in [-1.0, 1.0]:
		var ix: float = sx * (_arena_half.x + 12.0)
		var isl := MeshInstance3D.new()
		var icyl := CylinderMesh.new()
		icyl.top_radius = 11.0
		icyl.bottom_radius = 13.5
		icyl.height = 3.2
		icyl.radial_segments = 20
		isl.mesh = icyl
		isl.position = Vector3(ix, -1.0, 0.0)
		isl.material_override = islet_mat
		add_child(isl)

		var br := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(14.0, 0.45, 4.4)
		br.mesh = bm
		br.position = Vector3(sx * (_arena_half.x + 1.0), 0.35, 0.0)
		br.material_override = bridge_mat
		add_child(br)

	# desa, pos jaga, reruntuhan, peternakan, menara radio, hutan, batu, rumput & bunga (lihat BrScenery.gd)
	_obstacles.clear()
	_obs_grid.clear()
	var scenery = BrSceneryScript.new()
	var obs_list: Array = scenery.build(self, _terrain, d, pal, map_id)
	for o in obs_list:
		_add_obstacle(o["pos"], float(o["r"]))

func _add_obstacle(p: Vector2, r: float) -> void:
	var o: Dictionary = {"pos": p, "r": r}
	_obstacles.append(o)
	var key := Vector2i(int(floorf(p.x / OBS_CELL)), int(floorf(p.y / OBS_CELL)))
	if not _obs_grid.has(key):
		_obs_grid[key] = []
	(_obs_grid[key] as Array).append(o)

# rintangan di sekitar titik (sel 3x3, cakupan >= OBS_CELL)
func _obstacles_near(p: Vector2) -> Array:
	var out: Array = []
	var cx: int = int(floorf(p.x / OBS_CELL))
	var cz: int = int(floorf(p.y / OBS_CELL))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var key := Vector2i(cx + dx, cz + dz)
			if _obs_grid.has(key):
				out.append_array(_obs_grid[key])
	return out

func _hits_obstacle(p: Vector2, pad: float) -> bool:
	for o in _obstacles_near(p):
		if p.distance_to(o["pos"]) < float(o["r"]) + pad:
			return true
	return false

func _init_random_zone() -> void:
	_init_r = maxf(_arena_half.x, _arena_half.y) * 1.10
	_final_r = minf(_arena_half.x, _arena_half.y) * 0.14
	_plan_zones()
	_cur_c = Vector2.ZERO
	_start_c = Vector2.ZERO
	_cur_r = _init_r
	_start_r = _init_r
	_phase = 1
	_shrinking = false
	_tgt_r = float(_zone_plan[0]["r"])
	_tgt_c = _zone_plan[0]["c"]
	_phase_t = _wait_dur

	_wall_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 110.0
	cyl.radial_segments = 72
	cyl.cap_top = false
	cyl.cap_bottom = false
	_wall_mesh.mesh = cyl
	_wall_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.14, 0.02, 0.12, 0.42)
	wmat.emission_enabled = true
	wmat.emission = Color(0.95, 0.14, 0.26)
	wmat.emission_energy_multiplier = 1.05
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
	var scyl := CylinderMesh.new()
	scyl.top_radius = 1.0
	scyl.bottom_radius = 1.0
	scyl.height = 28.0
	scyl.radial_segments = 72
	scyl.cap_top = false
	scyl.cap_bottom = false
	_safe_ring_mesh.mesh = scyl
	_safe_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.75, 0.96, 1.0, 0.20)
	smat.emission_enabled = true
	smat.emission = Color(0.85, 0.98, 1.0)
	smat.emission_energy_multiplier = 1.35
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_safe_ring_mesh.material_override = smat
	add_child(_safe_ring_mesh)
	_sync_zone_visuals()

func _sync_zone_visuals() -> void:
	_wall_mesh.position = Vector3(_cur_c.x, 52.0, _cur_c.y)
	_wall_mesh.scale = Vector3(_cur_r, 1.0, _cur_r)
	_ring_mesh.position = Vector3(_cur_c.x, 1.4, _cur_c.y)
	_ring_mesh.scale = Vector3(_cur_r, 1.0, _cur_r)
	_safe_ring_mesh.position = Vector3(_tgt_c.x, 14.0, _tgt_c.y)
	_safe_ring_mesh.scale = Vector3(_tgt_r, 1.0, _tgt_r)
	_safe_ring_mesh.visible = (_phase <= _total_phases and _cur_r > _tgt_r + 0.5)

func _spawn_loot_item(p: Vector2, kind: String, from_sky: bool, sky_h: float = 42.0, ammo_amt: int = -1) -> void:
	var is_mine: bool = (kind == "mine")
	var gy: float = _gh(p.x, p.y) + (0.14 if is_mine else 0.64)
	var start_y: float = gy + sky_h if from_sky else gy
	var node := Node3D.new()
	node.position = Vector3(p.x, start_y, p.y)
	var is_wep: bool = WEAPON_STATS.has(kind)
	var col: Color = Color(0.98, 0.22, 0.24) if is_mine else (Color(0.18, 0.94, 0.46) if kind == "medkit" else (Color(0.20, 0.86, 1.0) if kind == "shield" else (Color(1.0, 0.84, 0.20) if kind == "ammo" else WEAPON_STATS[kind]["col"])))

	if is_mine:
		# Jebakan Ranjau: cakram baja gelap rendah + lampu LED merah menyala
		var disc := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = 0.78; cm.bottom_radius = 0.86; cm.height = 0.22; cm.radial_segments = 16
		disc.mesh = cm
		var dmat := StandardMaterial3D.new(); dmat.albedo_color = Color(0.14, 0.16, 0.20); dmat.metallic = 0.7; dmat.roughness = 0.35
		disc.material_override = dmat
		node.add_child(disc)
		var led := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = 0.24; sm.height = 0.22
		led.mesh = sm; led.position = Vector3(0, 0.16, 0)
		var lmat := StandardMaterial3D.new(); lmat.albedo_color = Color(1.0, 0.16, 0.18); lmat.emission_enabled = true; lmat.emission = Color(1.0, 0.14, 0.14); lmat.emission_energy_multiplier = 2.6
		led.material_override = lmat
		node.add_child(led)
	elif kind == "medkit":
		# Kotak Medis Putih + Palang Merah 3D
		var box := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(1.16, 0.68, 0.90)
		box.mesh = bm
		var wmat := StandardMaterial3D.new(); wmat.albedo_color = Color(0.96, 0.98, 0.98); wmat.emission_enabled = true; wmat.emission = Color(0.18, 0.88, 0.42); wmat.emission_energy_multiplier = 0.35
		_apply_loot_tex(wmat, kind, col)
		box.material_override = wmat
		node.add_child(box)
		var rmat := StandardMaterial3D.new(); rmat.albedo_color = Color(0.95, 0.16, 0.20); rmat.emission_enabled = true; rmat.emission = Color(1.0, 0.18, 0.22); rmat.emission_energy_multiplier = 1.4
		for sz in [Vector3(0.62, 0.12, 0.20), Vector3(0.20, 0.12, 0.62)]:
			var cr := MeshInstance3D.new()
			var cm2 := BoxMesh.new(); cm2.size = sz
			cr.mesh = cm2; cr.position = Vector3(0, 0.38, 0); cr.material_override = rmat
			node.add_child(cr)
	elif kind == "shield":
		# Peti Armor Biru Gelap + Inti Energi Cyan
		var box := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(1.06, 0.72, 1.06)
		box.mesh = bm
		var smat := StandardMaterial3D.new(); smat.albedo_color = Color(0.10, 0.20, 0.38); smat.metallic = 0.55; smat.roughness = 0.3
		_apply_loot_tex(smat, kind, col)
		box.material_override = smat
		node.add_child(box)
		var core := MeshInstance3D.new()
		var cm3 := CylinderMesh.new(); cm3.top_radius = 0.40; cm3.bottom_radius = 0.44; cm3.height = 0.26; cm3.radial_segments = 6
		core.mesh = cm3; core.position = Vector3(0, 0.46, 0)
		var cmat2 := StandardMaterial3D.new(); cmat2.albedo_color = col; cmat2.emission_enabled = true; cmat2.emission = col; cmat2.emission_energy_multiplier = 2.0
		core.material_override = cmat2
		node.add_child(core)
	elif kind == "ammo":
		# Peti Amunisi Militer Hijau-Zaitun + Strip Kuning Emas
		var box := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(1.10, 0.64, 0.76)
		box.mesh = bm
		var amat := StandardMaterial3D.new(); amat.albedo_color = Color(0.22, 0.28, 0.16); amat.roughness = 0.6
		_apply_loot_tex(amat, kind, col)
		box.material_override = amat
		node.add_child(box)
		var band := MeshInstance3D.new()
		var bbm := BoxMesh.new(); bbm.size = Vector3(1.14, 0.16, 0.80)
		band.mesh = bbm; band.position = Vector3(0, 0.22, 0)
		var ymat := StandardMaterial3D.new(); ymat.albedo_color = col; ymat.emission_enabled = true; ymat.emission = col; ymat.emission_energy_multiplier = 1.4
		band.material_override = ymat
		node.add_child(band)
	else:
		# Koper Senjata Taktis + Rel Neon Warna Senjata
		var box := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.55, 0.92, 1.35) if from_sky else Vector3(1.46, 0.56, 0.84)
		box.mesh = bm
		var wcase := StandardMaterial3D.new()
		wcase.albedo_color = col if from_sky else Color(0.14, 0.18, 0.26)
		wcase.metallic = 0.45; wcase.roughness = 0.35
		if from_sky:
			wcase.emission_enabled = true; wcase.emission = col; wcase.emission_energy_multiplier = 1.15
		_apply_loot_tex(wcase, kind, col, 0.6 if from_sky else 0.22)
		box.material_override = wcase
		node.add_child(box)
		var trim := MeshInstance3D.new()
		var tbm := BoxMesh.new(); tbm.size = Vector3(1.52, 0.14, 0.90) if not from_sky else Vector3(1.62, 0.18, 1.42)
		trim.mesh = tbm; trim.position = Vector3(0, 0.24 if not from_sky else 0.38, 0)
		var tmat := StandardMaterial3D.new(); tmat.albedo_color = col; tmat.emission_enabled = true; tmat.emission = col; tmat.emission_energy_multiplier = 1.85
		trim.material_override = tmat
		node.add_child(trim)

	if not is_mine:
		# tumpuan logam gelap mengisi celah ke tanah: kotak tidak tampak tenggelam di salju maupun melayang
		var ped := MeshInstance3D.new()
		var pbm := BoxMesh.new()
		pbm.size = Vector3(0.78, 0.66, 0.62)
		ped.mesh = pbm
		ped.position = Vector3(0, -0.34, 0)
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(0.09, 0.11, 0.15)
		pmat.metallic = 0.6
		pmat.roughness = 0.45
		ped.material_override = pmat
		node.add_child(ped)

	var lbl := Label3D.new()
	lbl.text = ("⚠ RANJAU" if is_mine else ("+ MEDKIT" if kind == "medkit" else (("AIRDROP: " + kind.to_upper()) if from_sky else kind.to_upper())))
	lbl.position = Vector3(0, 0.95 if is_mine else 1.25, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 38 if from_sky else (26 if is_mine else 30)
	lbl.outline_size = 6
	lbl.modulate = col
	node.add_child(lbl)

	# Parasut 3D untuk Supply Drop (tanpa sinar ke langit)
	var chute: Node3D = null
	var beam: MeshInstance3D = null
	if from_sky:
		chute = Node3D.new()
		chute.position = Vector3(0, 2.8, 0)
		var dome := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 2.0
		sph.height = 1.8
		sph.is_hemisphere = true
		dome.mesh = sph
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(1.0, 0.56, 0.14)
		cmat.emission_enabled = true
		cmat.emission = Color(1.0, 0.48, 0.12)
		cmat.emission_energy_multiplier = 0.5
		dome.material_override = cmat
		chute.add_child(dome)
		node.add_child(chute)


	add_child(node)
	_loots.append({
		"node": node,
		"chute": chute,
		"beam": beam,
		"pos": Vector3(p.x, start_y, p.y),
		"ground_y": gy,
		"falling": from_sky,
		"is_drop": from_sky,
		"kind": kind,
		"ammo_amt": ammo_amt,   # sisa peluru senjata yang dijatuhkan (-1 = penuh)
		"active": true,
		"fall": 9.0 if sky_h > 60.0 else 7.5,
	})
	_lgrid_add(_loots[_loots.size() - 1])

func _build_weapon_center(center_p: Vector2, label_txt: String) -> void:
	var gy: float = _gh(center_p.x, center_p.y)
	var root := Node3D.new()
	root.position = Vector3(center_p.x, gy, center_p.y)
	add_child(root)

	var floor_m := MeshInstance3D.new()
	var fbm := BoxMesh.new(); fbm.size = Vector3(11.0, 0.35, 11.0)
	floor_m.mesh = fbm; floor_m.position = Vector3(0, 0.18, 0)
	var fmat := StandardMaterial3D.new(); fmat.albedo_color = Color(0.16, 0.22, 0.32); fmat.roughness = 0.5
	floor_m.material_override = fmat
	root.add_child(floor_m)

	var roof_m := MeshInstance3D.new()
	var rbm := BoxMesh.new(); rbm.size = Vector3(11.4, 0.45, 11.4)
	roof_m.mesh = rbm; roof_m.position = Vector3(0, 5.2, 0)
	var rmat := StandardMaterial3D.new(); rmat.albedo_color = Color(0.10, 0.16, 0.28); rmat.metallic = 0.5
	roof_m.material_override = rmat
	root.add_child(roof_m)

	var neon_m := MeshInstance3D.new()
	var ntor := TorusMesh.new(); ntor.inner_radius = 4.6; ntor.outer_radius = 5.1; ntor.rings = 24
	neon_m.mesh = ntor; neon_m.position = Vector3(0, 5.55, 0)
	var nmat := StandardMaterial3D.new()
	nmat.albedo_color = Color(0.20, 0.94, 1.0); nmat.emission_enabled = true
	nmat.emission = Color(0.20, 0.94, 1.0); nmat.emission_energy_multiplier = 2.0
	neon_m.material_override = nmat
	root.add_child(neon_m)

	var pil_m := CylinderMesh.new(); pil_m.top_radius = 0.32; pil_m.bottom_radius = 0.38; pil_m.height = 5.0
	for sx in [-4.8, 4.8]:
		for sz in [-4.8, 4.8]:
			var pil := MeshInstance3D.new()
			pil.mesh = pil_m; pil.position = Vector3(sx, 2.6, sz); pil.material_override = fmat
			root.add_child(pil)

	var lbl := Label3D.new()
	lbl.text = label_txt
	lbl.position = Vector3(0, 6.8, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 52; lbl.outline_size = 8; lbl.modulate = Color(0.24, 0.96, 1.0)
	root.add_child(lbl)

	# 4 Fix Weapon Crate + Medkit/Shield tertata rapi di dalam Weapon Center!
	var rack_weps: Array = ["smg", "ar", "lmg", "shotgun", "arctic"]
	var offsets: Array = [Vector2(-3.0, -2.5), Vector2(3.0, -2.5), Vector2(-3.0, 2.5), Vector2(3.0, 2.5)]
	for i in range(offsets.size()):
		var kind: String = String(rack_weps[randi() % rack_weps.size()]) if i < 3 else String(["shield", "medkit", "ammo"][randi() % 3])
		_spawn_loot_item(center_p + (offsets[i] as Vector2), kind, false)
	_armories.append(center_p)

func _spawn_loot_field() -> void:
	_loots.clear()
	_armories.clear()
	# 1. Bangun 9 Fix Weapon Center / Armory (1 Pusat + 8 Wilayah) di pulau luas
	_build_weapon_center(Vector2.ZERO, "ARMORY PUSAT")
	var arm_names: Array = [
		"ARMORY UTARA", "ARMORY TIMUR LAUT", "ARMORY TIMUR", "ARMORY TENGGARA",
		"ARMORY SELATAN", "ARMORY BARAT DAYA", "ARMORY BARAT", "ARMORY BARAT LAUT"
	]
	var arm_r: float = minf(_arena_half.x, _arena_half.y) * 0.56
	for i in range(8):
		var a: float = (float(i) / 8.0) * TAU + 0.18
		var ap := Vector2(cos(a) * arm_r, sin(a) * arm_r)
		_build_weapon_center(ap, String(arm_names[i]))
	# 100 pemain: tambahan Armory acak di daratan datar (jarak antar armory >= 90 m)
	if _eq_squads() >= 16:
		var extra_n: int = 6 if _eq_squads() < 25 else 10
		var placed_x: int = 0
		for _j in range(extra_n * 8):
			if placed_x >= extra_n:
				break
			var ea: float = randf() * TAU
			var er: float = randf_range(arm_r * 0.25, arm_r * 1.25)
			var ep := Vector2(cos(ea) * er, sin(ea) * er)
			var eh: float = _terrain.height_at(ep.x, ep.y)
			var es: float = _terrain._slope_at(ep.x, ep.y)
			if eh < float(_terrain.water_y) + 1.5 or es > 0.35 or _hits_obstacle(ep, 8.0):
				continue
			var too_close: bool = false
			for ap2 in _armories:
				if ep.distance_to(ap2) < 90.0:
					too_close = true
					break
			if too_close:
				continue
			placed_x += 1
			_build_weapon_center(ep, "ARMORY %d" % (9 + placed_x))

	# 2. Senjata, Medkit, Shield, Ammo & Jebakan Ranjau tersebar melimpah di seluruh pulau
	var cnt: int = 70 if loot_level == "low" else (120 if loot_level == "high" else 95)
	cnt = mini(480, int(roundf(float(cnt) * _size_k() * _pop_k())))
	var kinds: Array = [
		"smg", "ar", "shotgun", "lmg", "arctic",
		"medkit", "medkit", "medkit", "shield", "shield",
		"ammo", "ammo", "mine", "mine"
	]
	for _i in range(cnt):
		var p := Vector2(randf_range(-_arena_half.x + 12.0, _arena_half.x - 12.0), randf_range(-_arena_half.y + 12.0, _arena_half.y - 12.0))
		if _hits_obstacle(p, 1.6) or _terrain.is_water(p.x, p.y):
			continue
		_spawn_loot_item(p, String(kinds[randi() % kinds.size()]), false)

func _ensure_landing_loot(land_p: Vector2) -> void:
	# Pastikan ada minimal 2 senjata lantai di sekitar titik mendarat pemain (radius 15m)
	var near_weps: int = 0
	for lt in _loots:
		if not bool(lt["active"]) or bool(lt["falling"]):
			continue
		if not WEAPON_STATS.has(String(lt["kind"])):
			continue
		var lp: Vector3 = lt["pos"]
		if Vector2(lp.x - land_p.x, lp.z - land_p.y).length() <= 15.0:
			near_weps += 1
	if near_weps >= 2:
		return
	var starter_weps: Array = ["ar", "smg", "shotgun"]
	var offs: Array = [Vector2(4.2, 2.4), Vector2(-4.4, 2.8), Vector2(0.0, -4.6), Vector2(3.6, -3.2)]
	for i in range(offs.size()):
		var sp: Vector2 = land_p + (offs[i] as Vector2)
		sp.x = clampf(sp.x, -_arena_half.x + 8.0, _arena_half.x - 8.0)
		sp.y = clampf(sp.y, -_arena_half.y + 8.0, _arena_half.y - 8.0)
		var kind: String = String(starter_weps[i % starter_weps.size()]) if i < 2 else ("ammo" if i == 2 else "medkit")
		_spawn_loot_item(sp, kind, false)

func _spawn_sky_supply_drops(is_opening: bool = false) -> void:
	var drop_cnt: int = (12 if loot_level == "low" else (20 if loot_level == "high" else 16)) if is_opening else (4 if _eq_squads() <= 8 else 4 + int(_eq_squads() / 6))
	if is_opening:
		drop_cnt = mini(28 if _eq_squads() <= 8 else 56, int(roundf(float(drop_cnt) * _size_k() * (1.0 if _eq_squads() <= 8 else 1.6))))
	var kinds: Array = ["smg", "ar", "lmg", "shotgun", "arctic", "bazooka", "heavy"] if is_opening else ["arctic", "lmg", "bazooka", "heavy"]
	for i in range(drop_cnt):
		var ang: float = (float(i) / float(drop_cnt)) * TAU + randf_range(-0.22, 0.22)
		var max_rad: float = minf(_arena_half.x, _arena_half.y) * 0.68 if is_opening else maxf(12.0, _tgt_r * 0.72)
		var rad: float = randf_range(10.0, max_rad)
		var base_c: Vector2 = Vector2.ZERO if is_opening else _tgt_c
		var p: Vector2 = base_c + Vector2(cos(ang) * rad, sin(ang) * rad)
		if _hits_obstacle(p, 1.5) or _terrain.is_water(p.x, p.y):
			p = base_c + Vector2(cos(ang) * (rad * 0.65), sin(ang) * (rad * 0.65))
		_spawn_loot_item(p, String(kinds[i % kinds.size()]), true, 90.0 if is_opening else 42.0)
	_show_banner("PETI SENJATA TURUN DARI LANGIT! REBUT SEBELUM PERANG!" if is_opening else "SUPPLY DROP JATUH DARI LANGIT! IKUTI SINAR ORANYE!")
	_play_sfx("build", 0.6)

func _spawn_neutral_npcs() -> void:
	_npcs.clear()
	var specs: Array = [
		{"kind": "boss",   "pos": Vector2(0.0, 0.0),   "hp": 420.0, "spd": 4.2, "dmg": 22.0, "sc": 2.0, "col": Color(0.92, 0.16, 0.24)},
		{"kind": "cargo",  "pos": Vector2(28.0, -24.0), "hp": 160.0, "spd": 6.4, "dmg": 0.0,  "sc": 1.3, "col": Color(0.18, 0.74, 1.0)},
		{"kind": "cargo",  "pos": Vector2(-30.0, 26.0), "hp": 160.0, "spd": 6.4, "dmg": 0.0,  "sc": 1.3, "col": Color(0.18, 0.74, 1.0)},
		{"kind": "raider", "pos": Vector2(-24.0, -26.0),"hp": 130.0, "spd": 7.6, "dmg": 14.0, "sc": 1.0, "col": Color(0.68, 0.22, 0.96)},
		{"kind": "raider", "pos": Vector2(32.0, 22.0),  "hp": 130.0, "spd": 7.6, "dmg": 14.0, "sc": 1.0, "col": Color(0.68, 0.22, 0.96)},
	]
	if _eq_squads() > 8:
		specs.append({"kind": "cargo",  "pos": Vector2(-52.0, -10.0), "hp": 160.0, "spd": 6.4, "dmg": 0.0,  "sc": 1.3, "col": Color(0.18, 0.74, 1.0)})
		specs.append({"kind": "cargo",  "pos": Vector2(50.0, 12.0),   "hp": 160.0, "spd": 6.4, "dmg": 0.0,  "sc": 1.3, "col": Color(0.18, 0.74, 1.0)})
		specs.append({"kind": "raider", "pos": Vector2(14.0, -52.0),  "hp": 130.0, "spd": 7.6, "dmg": 14.0, "sc": 1.0, "col": Color(0.68, 0.22, 0.96)})
		specs.append({"kind": "raider", "pos": Vector2(-16.0, 50.0),  "hp": 130.0, "spd": 7.6, "dmg": 14.0, "sc": 1.0, "col": Color(0.68, 0.22, 0.96)})
	for sp in specs:
		var p2: Vector2 = (sp["pos"] as Vector2) * _size_k()
		var gy: float = _gh(p2.x, p2.y)
		var root := Node3D.new()
		root.position = Vector3(p2.x, gy, p2.y)
		var sc: float = float(sp["sc"])
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.2 * sc, 1.6 * sc, 1.2 * sc)
		mi.mesh = bm
		mi.position = Vector3(0, 0.8 * sc, 0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = sp["col"]
		mat.emission_enabled = true
		mat.emission = sp["col"]
		mat.emission_energy_multiplier = 0.6
		mi.material_override = mat
		root.add_child(mi)
		var lbl := Label3D.new()
		lbl.text = "BOSS MEGA WELDER" if String(sp["kind"]) == "boss" else ("CARGO BOT" if String(sp["kind"]) == "cargo" else "SCRAP RAIDER")
		lbl.position = Vector3(0, 2.0 * sc, 0)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 34
		lbl.outline_size = 6
		lbl.modulate = sp["col"].lightened(0.35)
		root.add_child(lbl)
		add_child(root)
		_npcs.append({
			"node": root,
			"pos": Vector3(p2.x, gy, p2.y),
			"hp": float(sp["hp"]),
			"max_hp": float(sp["hp"]),
			"kind": String(sp["kind"]),
			"speed": float(sp["spd"]),
			"dmg": float(sp["dmg"]),
			"cd": 0.0,
			"alive": true,
		})

func _spawn_squads() -> void:
	_units.clear()
	var spawn_r: float = minf(_arena_half.x, _arena_half.y) * 0.76
	for sq in range(total_squads):
		var base_ang: float = float(sq) / float(total_squads) * TAU + randf_range(-0.12, 0.12)
		var drop_c := Vector2(cos(base_ang) * spawn_r, sin(base_ang) * spawn_r)
		var main_col: Color = _squad_color(sq)
		var mats: Dictionary = _squad_mats(main_col)

		for m in range(squad_size):
			var sp_ang: float = float(m) * (PI * 0.5)
			var up := drop_c + Vector2(cos(sp_ang) * 4.8, sin(sp_ang) * 4.8)
			for _try in range(12):
				if not _hits_obstacle(up, 1.4) and not _terrain.is_water(up.x, up.y):
					break
				sp_ang += 0.55
				up = drop_c + Vector2(cos(sp_ang) * (5.2 + float(_try) * 1.4), sin(sp_ang) * (5.2 + float(_try) * 1.4))
			up.x = clampf(up.x, -_arena_half.x + 6.0, _arena_half.x - 6.0)
			up.y = clampf(up.y, -_arena_half.y + 6.0, _arena_half.y - 6.0)
			var gy: float = _gh(up.x, up.y)
			var root := Node3D.new()
			root.position = Vector3(up.x, gy, up.y)
			add_child(root)
			# model detail (55 mesh) hanya langsung dibuat untuk skuad pemain / match kecil; sisanya on-demand via LOD
			var detail: Node3D = null
			if BuddyModel != null and (sq == 0 or total_players <= 32):
				detail = _make_detail(root, mats)
			var lite: Node3D = _make_lite(root, mats)
			lite.visible = false
			var gun_nodes: Dictionary = _attach_br_weapons(root)
			var is_p: bool = (sq == 0 and m == 0)
			var chute_n := MeshInstance3D.new()
			var dome_m := SphereMesh.new()
			dome_m.radius = 2.3
			dome_m.height = 2.2
			dome_m.is_hemisphere = true
			chute_n.mesh = dome_m
			chute_n.position = Vector3(0, 3.6, 0)
			var chute_mat := StandardMaterial3D.new()
			chute_mat.albedo_color = main_col.lightened(0.15)
			chute_mat.emission_enabled = true
			chute_mat.emission = main_col
			chute_mat.emission_energy_multiplier = 0.35
			chute_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			chute_n.material_override = chute_mat
			chute_n.visible = false
			root.add_child(chute_n)
			if is_p:
				var ring := MeshInstance3D.new()
				var rt := TorusMesh.new()
				rt.inner_radius = 0.9
				rt.outer_radius = 1.1
				ring.mesh = rt
				ring.position = Vector3(0, 0.12, 0)
				var rm := StandardMaterial3D.new()
				rm.albedo_color = Color(1.0, 0.86, 0.16)
				rm.emission_enabled = true
				rm.emission = Color(1.0, 0.82, 0.14)
				rm.emission_energy_multiplier = 1.4
				ring.material_override = rm
				root.add_child(ring)
			var u := {
				"node": root,
				"pos": Vector3(up.x, gy, up.y),
				"yaw": atan2(-up.x, -up.y),
				"squad": sq,
				"color": main_col,
				"is_player": is_p,
				"hp": 1000.0,
				"max_hp": 1000.0,
				"shield": 0.0,
				"weapon": "none",
				"slots": ["none", "none"],   # 2 slot senjata
				"ammo": [0, 0],
				"slot": 0,
				"pick_slot": 0,
				"guns": gun_nodes,
				"fire_cd": 0.0,
				"dash_cd": 0.0,
				"flank_ang": float(m) * 1.57 + randf_range(-0.4, 0.4),
				"steer_sign": 1.0 if (m % 2 == 0) else -1.0,
				"strafe_sign": 1.0 if ((sq + m) % 2 == 0) else -1.0,
				"strafe_t": randf_range(2.0, 4.0),
				"stuck_t": 0.0,
				"sidestep_t": 0.0,
				"last_pos": Vector3(up.x, gy, up.y),
				"alive": true,
				"air": AIR_LAND,
				"jump_t": 1e9,
				"land": Vector3.ZERO,
				"drift": Vector3.ZERO,
				"chute": chute_n,
				"detail": detail,
				"lite": lite,
				"lod": -1,
				"mats": mats,
				"bob_phase": randf() * TAU,
				"recoil_t": 0.0,
				"leg_l": null,
				"leg_r": null,
				"arm_l": null,
				"arm_r": null,
				"head": null,
			}
			if detail != null:
				_bind_limbs(u, detail)
			_units.append(u)
			if is_p:
				_active_unit = u
	if _aim_lock_ring == null:
		_aim_lock_ring = MeshInstance3D.new()
		var lr_mesh := TorusMesh.new()
		lr_mesh.inner_radius = 1.05
		lr_mesh.outer_radius = 1.34
		_aim_lock_ring.mesh = lr_mesh
		var lr_mat := StandardMaterial3D.new()
		lr_mat.albedo_color = Color(1.0, 0.24, 0.28)
		lr_mat.emission_enabled = true
		lr_mat.emission = Color(1.0, 0.32, 0.18)
		lr_mat.emission_energy_multiplier = 2.2
		_aim_lock_ring.material_override = lr_mat
		_aim_lock_ring.visible = false
		add_child(_aim_lock_ring)

# warna skuad: 8 pertama dari palet tetap (sq 0 = warna pilihan pemain), selebihnya hue emas-rasio agar 25 skuad tetap beda
func _squad_color(sq: int) -> Color:
	if sq < SQUAD_COLORS.size():
		var idx: int = player_color_idx if sq == 0 else ((player_color_idx + sq) % SQUAD_COLORS.size())
		return SQUAD_COLORS[idx]
	var hue: float = fposmod(float(sq) * 0.3819 + 0.07, 1.0)
	return Color.from_hsv(hue, 0.78 if sq % 2 == 0 else 0.55, 0.96 if sq % 3 != 0 else 0.78)

# material dibagi 1x per skuad (bukan per unit) -> hemat memori & state change
func _squad_mats(main_col: Color) -> Dictionary:
	var d1 := StandardMaterial3D.new()
	d1.albedo_color = main_col
	var d2 := StandardMaterial3D.new()
	d2.albedo_color = main_col.darkened(0.25)
	var glow_col: Color = main_col.lightened(0.35)
	var d3 := StandardMaterial3D.new()
	d3.albedo_color = glow_col
	d3.emission_enabled = true
	d3.emission = glow_col
	d3.emission_energy_multiplier = 1.4
	var lb := StandardMaterial3D.new()
	lb.albedo_color = main_col
	lb.roughness = 0.7
	var lh := StandardMaterial3D.new()
	lh.albedo_color = Color(0.96, 0.82, 0.68)
	lh.roughness = 0.8
	return {"team": d1, "plate": d2, "glow": d3, "lite_body": lb, "lite_head": lh}

func _apply_team_mats(node: Node, mats: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s_i in range(mi.mesh.get_surface_count()):
				var m := mi.mesh.surface_get_material(s_i)
				if m == null:
					continue
				if m.resource_name.contains("TeamColor"):
					mi.set_surface_override_material(s_i, mats["team"])
				elif m.resource_name.contains("Plate"):
					mi.set_surface_override_material(s_i, mats["plate"])
				elif m.resource_name.contains("Glow"):
					mi.set_surface_override_material(s_i, mats["glow"])
	for ch in node.get_children():
		_apply_team_mats(ch, mats)

func _make_detail(root: Node3D, mats: Dictionary) -> Node3D:
	var b: Node3D = BuddyModel.instantiate()
	b.rotation.y = PI   # Hadap +Z agar sesuai dengan atan2(vx, vz) -> SELALU HADAP DEPAN!
	_apply_team_mats(b, mats)
	root.add_child(b)
	return b

# proxy ringan (3 mesh, mesh & material dibagi) untuk unit jauh
func _make_lite(root: Node3D, mats: Dictionary) -> Node3D:
	if _lite_body_m == null:
		_lite_body_m = CapsuleMesh.new()
		_lite_body_m.radius = 0.42
		_lite_body_m.height = 1.6
		_lite_body_m.radial_segments = 8
		_lite_body_m.rings = 2
		_lite_head_m = SphereMesh.new()
		_lite_head_m.radius = 0.3
		_lite_head_m.height = 0.6
		_lite_head_m.radial_segments = 8
		_lite_head_m.rings = 4
		_lite_gun_m = BoxMesh.new()
		_lite_gun_m.size = Vector3(0.16, 0.16, 0.9)
		_lite_gun_mat = _mk_gun_mat(Color(0.14, 0.16, 0.22))
	var lite := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = _lite_body_m
	body.material_override = mats["lite_body"]
	body.position = Vector3(0, 0.85, 0)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lite.add_child(body)
	var head := MeshInstance3D.new()
	head.mesh = _lite_head_m
	head.material_override = mats["lite_head"]
	head.position = Vector3(0, 1.82, 0)
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lite.add_child(head)
	var gun := MeshInstance3D.new()
	gun.mesh = _lite_gun_m
	gun.material_override = _lite_gun_mat
	gun.position = Vector3(0.5, 1.05, 0.45)
	gun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lite.add_child(gun)
	root.add_child(lite)
	return lite

# LOD tiap 0.2 dtk: detail (<85 m) / proxy ringan (<340 m) / disembunyikan; model detail dibuat on-demand (maks 3 per putaran)
func _update_lod() -> void:
	if _cam == null or not is_instance_valid(_cam):
		return
	var cp: Vector3 = _cam.global_position
	var built: int = 0
	for u in _units:
		if not bool(u["alive"]) or int(u["air"]) == AIR_PLANE:
			continue
		var d2: float = cp.distance_squared_to(u["pos"])
		var want: int = 0
		if not bool(u["is_player"]):
			if d2 > LOD_HIDE_D2:
				want = 2
			elif d2 > LOD_DETAIL_D2:
				want = 1
		if want == 0 and u["detail"] == null:
			if BuddyModel == null or built >= 3:
				want = 1
			else:
				u["detail"] = _make_detail(u["node"], u["mats"])
				_bind_limbs(u, u["detail"])
				built += 1
		if want == int(u["lod"]):
			continue
		u["lod"] = want
		if u["detail"] != null:
			(u["detail"] as Node3D).visible = (want == 0)
		(u["lite"] as Node3D).visible = (want == 1)
		var g: Dictionary = u["guns"]
		if g.has("_holder"):
			(g["_holder"] as Node3D).visible = (want == 0)

# ---------- hash grid unit & loot
func _rebuild_unit_grid() -> void:
	_ugrid.clear()
	for u in _units:
		if not bool(u["alive"]) or int(u["air"]) != AIR_LAND:
			continue
		var p: Vector3 = u["pos"]
		var key := Vector2i(int(floorf(p.x / UNIT_CELL)), int(floorf(p.z / UNIT_CELL)))
		if not _ugrid.has(key):
			_ugrid[key] = []
		(_ugrid[key] as Array).append(u)

func _units_near(p: Vector3) -> Array:
	var out: Array = []
	var cx: int = int(floorf(p.x / UNIT_CELL))
	var cz: int = int(floorf(p.z / UNIT_CELL))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var key := Vector2i(cx + dx, cz + dz)
			if _ugrid.has(key):
				out.append_array(_ugrid[key])
	return out

func _lgrid_add(lt: Dictionary) -> void:
	var p: Vector3 = lt["pos"]
	var key := Vector2i(int(floorf(p.x / LOOT_CELL)), int(floorf(p.z / LOOT_CELL)))
	if not _lgrid.has(key):
		_lgrid[key] = []
	(_lgrid[key] as Array).append(lt)

func _rebuild_loot_grid() -> void:
	_lgrid.clear()
	for lt in _loots:
		if bool(lt["active"]):
			_lgrid_add(lt)

func _loots_in_radius(p: Vector3, r: float) -> Array:
	var out: Array = []
	var rc: int = int(ceilf(r / LOOT_CELL))
	var cx: int = int(floorf(p.x / LOOT_CELL))
	var cz: int = int(floorf(p.z / LOOT_CELL))
	for dz in range(-rc, rc + 1):
		for dx in range(-rc, rc + 1):
			var key := Vector2i(cx + dx, cz + dz)
			if _lgrid.has(key):
				out.append_array(_lgrid[key])
	return out

# faktor populasi untuk jumlah loot/armory/NPC (100 pemain butuh jauh lebih banyak senjata)
func _pop_k() -> float:
	return 1.0 if _eq_squads() <= 8 else pow(float(_eq_squads()) / 8.0, 0.8)

# jumlah skuad setara bila semua pemain dibagi tim 4 orang (skala loot/NPC mengikuti jumlah PEMAIN, bukan jumlah tim)
func _eq_squads() -> int:
	return maxi(1, int(roundf(float(total_players) / float(SQUAD_SIZE))))

func _team_noun() -> String:
	return "Solo" if squad_size == 1 else ("Duo" if squad_size == 2 else "Skuad")

func _mk_gun_mat(col: Color, emit_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col; m.roughness = 0.35; m.metallic = 0.65
	if emit_e > 0.0:
		m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = emit_e
	return m

func _attach_br_weapons(root: Node3D) -> Dictionary:
	# senjata dibuat on-demand per jenis (hemat node untuk 100 pemain); holder = pegangan tangan
	var holder := Node3D.new()
	holder.position = Vector3(0.56, 1.05, 0.38)
	root.add_child(holder)
	return {"_holder": holder}

func _make_gun(k: String) -> Node3D:
	# 7 Model Senjata 3D (SMG, AR, LMG, Shotgun, Arctic .50, Bazooka, Heavy)
	var dark := _mk_gun_mat(Color(0.14, 0.16, 0.22))

	if k == "smg":
		# 1. SMG (pendek, lincah, aksen cyan)
		var n_smg := Node3D.new()
		var m1 := MeshInstance3D.new(); var b1 := BoxMesh.new(); b1.size = Vector3(0.18, 0.22, 0.78); m1.mesh = b1; m1.position = Vector3(0, 0, 0.20); m1.material_override = dark; n_smg.add_child(m1)
		var m1g := MeshInstance3D.new(); var b1g := BoxMesh.new(); b1g.size = Vector3(0.20, 0.08, 0.42); m1g.mesh = b1g; m1g.position = Vector3(0, 0.08, 0.24); m1g.material_override = _mk_gun_mat(Color(0.22, 0.88, 1.0), 1.8); n_smg.add_child(m1g)
		n_smg.visible = false
		return n_smg

	if k == "ar":
		# 2. AR (laras menengah, aksen hijau)
		var n_ar := Node3D.new()
		var m2 := MeshInstance3D.new(); var b2 := BoxMesh.new(); b2.size = Vector3(0.18, 0.24, 1.18); m2.mesh = b2; m2.position = Vector3(0, 0, 0.34); m2.material_override = dark; n_ar.add_child(m2)
		var m2g := MeshInstance3D.new(); var b2g := BoxMesh.new(); b2g.size = Vector3(0.21, 0.09, 0.68); m2g.mesh = b2g; m2g.position = Vector3(0, 0.09, 0.42); m2g.material_override = _mk_gun_mat(Color(0.18, 0.96, 0.50), 1.8); n_ar.add_child(m2g)
		n_ar.visible = false
		return n_ar

	if k == "lmg":
		# 3. LMG (bodi tebal + drum magazine amber!)
		var n_lmg := Node3D.new()
		var m3 := MeshInstance3D.new(); var b3 := BoxMesh.new(); b3.size = Vector3(0.28, 0.30, 1.32); m3.mesh = b3; m3.position = Vector3(0, 0, 0.38); m3.material_override = dark; n_lmg.add_child(m3)
		var m3d := MeshInstance3D.new(); var c3 := CylinderMesh.new(); c3.top_radius = 0.24; c3.bottom_radius = 0.24; c3.height = 0.26; m3d.mesh = c3; m3d.position = Vector3(0, -0.20, 0.32); m3d.material_override = _mk_gun_mat(Color(1.0, 0.68, 0.14), 1.6); n_lmg.add_child(m3d)
		n_lmg.visible = false
		return n_lmg

	if k == "shotgun":
		# 4. SHOTGUN (laras lebar ganda merah)
		var n_sg := Node3D.new()
		var m4 := MeshInstance3D.new(); var b4 := BoxMesh.new(); b4.size = Vector3(0.24, 0.24, 1.05); m4.mesh = b4; m4.position = Vector3(0, 0, 0.28); m4.material_override = dark; n_sg.add_child(m4)
		var m4g := MeshInstance3D.new(); var b4g := BoxMesh.new(); b4g.size = Vector3(0.28, 0.14, 0.42); m4g.mesh = b4g; m4g.position = Vector3(0, -0.02, 0.48); m4g.material_override = _mk_gun_mat(Color(0.96, 0.26, 0.32), 1.8); n_sg.add_child(m4g)
		n_sg.visible = false
		return n_sg

	if k == "arctic":
		# 5. ARCTIC .50 SNIPER (laras super panjang + scope es biru!)
		var n_arc := Node3D.new()
		var m5 := MeshInstance3D.new(); var b5 := BoxMesh.new(); b5.size = Vector3(0.16, 0.20, 1.85); m5.mesh = b5; m5.position = Vector3(0, 0.02, 0.62); m5.material_override = dark; n_arc.add_child(m5)
		var m5s := MeshInstance3D.new(); var c5 := CylinderMesh.new(); c5.top_radius = 0.10; c5.bottom_radius = 0.10; c5.height = 0.65; m5s.mesh = c5; m5s.rotation.x = PI * 0.5; m5s.position = Vector3(0, 0.22, 0.35); m5s.material_override = _mk_gun_mat(Color(0.58, 0.94, 1.0), 2.0); n_arc.add_child(m5s)
		n_arc.visible = false
		return n_arc

	if k == "bazooka":
		# 6. BAZOOKA (tabung roket besar di bahu)
		var n_baz := Node3D.new()
		var m6 := MeshInstance3D.new(); var c6 := CylinderMesh.new(); c6.top_radius = 0.20; c6.bottom_radius = 0.22; c6.height = 1.55; m6.mesh = c6; m6.rotation.x = PI * 0.5; m6.position = Vector3(0.06, 0.22, 0.30); m6.material_override = dark; n_baz.add_child(m6)
		var m6t := MeshInstance3D.new(); var c6t := CylinderMesh.new(); c6t.top_radius = 0.25; c6t.bottom_radius = 0.25; c6t.height = 0.26; m6t.mesh = c6t; m6t.rotation.x = PI * 0.5; m6t.position = Vector3(0.06, 0.22, 1.02); m6t.material_override = _mk_gun_mat(Color(1.0, 0.44, 0.12), 2.0); n_baz.add_child(m6t)
		n_baz.visible = false
		return n_baz

	if k == "heavy":
		# 7. HEAVY MINIGUN (tabung gatling emas)
		var n_hvy := Node3D.new()
		var m7 := MeshInstance3D.new(); var c7 := CylinderMesh.new(); c7.top_radius = 0.22; c7.bottom_radius = 0.24; c7.height = 1.35; m7.mesh = c7; m7.rotation.x = PI * 0.5; m7.position = Vector3(0.04, -0.02, 0.42); m7.material_override = _mk_gun_mat(Color(1.0, 0.86, 0.18), 1.5); n_hvy.add_child(m7)
		n_hvy.visible = false
		return n_hvy

	return null

func _sync_unit_gun(u: Dictionary) -> void:
	var guns: Dictionary = u.get("guns", {})
	var cur: String = String(u.get("weapon", "none"))
	if cur != "none" and not guns.has(cur) and guns.has("_holder"):
		var made: Node3D = _make_gun(cur)
		if made != null:
			(guns["_holder"] as Node3D).add_child(made)
			guns[cur] = made
	for k in guns.keys():
		if String(k) == "_holder":
			continue
		var gn: Node3D = guns[k]
		if gn != null and is_instance_valid(gn):
			gn.visible = (String(k) == cur)

func _setup_camera() -> void:
	_cam = Camera3D.new()
	_cam.fov = 46.0
	_cam.far = 1600.0
	add_child(_cam)
	_cam.current = true

func _bullet_asset(w_key: String) -> Dictionary:
	if _bullet_assets.has(w_key):
		return _bullet_assets[w_key]
	var ws: Dictionary = WEAPON_STATS[w_key]
	var sph := SphereMesh.new()
	sph.radius = 0.36 if w_key == "bazooka" else (0.18 if w_key == "smg" or w_key == "shotgun" else 0.25)
	sph.height = sph.radius * 2.0
	sph.radial_segments = 8
	sph.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = ws["col"]
	mat.emission_enabled = true
	mat.emission = ws["col"]
	mat.emission_energy_multiplier = 2.2
	var a: Dictionary = {"mesh": sph, "mat": mat}
	_bullet_assets[w_key] = a
	return a

func _spawn_bullet(pos: Vector3, dir: Vector3, w_key: String, owner_sq: int, from_player: bool) -> void:
	var ws: Dictionary = WEAPON_STATS[w_key]
	var pellets: int = int(ws.get("pellets", 1))
	var base_dir: Vector3 = dir.normalized()
	for pi in range(pellets):
		var sdir: Vector3 = base_dir
		if pellets > 1:
			var ang: float = (float(pi) - float(pellets - 1) * 0.5) * 0.13
			sdir = base_dir.rotated(Vector3.UP, ang)
		var mi := MeshInstance3D.new()
		var asset: Dictionary = _bullet_asset(w_key)
		mi.mesh = asset["mesh"]
		mi.material_override = asset["mat"]
		mi.position = pos
		add_child(mi)
		_bullets.append({
			"node": mi,
			"pos": pos,
			"dir": sdir,
			"spd": float(ws["spd"]),
			"dmg": float(ws["dmg"]),
			"splash": 5.0 if w_key == "bazooka" else 0.0,
			"squad": owner_sq,
			"from_p": from_player,
			"life": 1.6 if w_key == "arctic" else (0.55 if w_key == "shotgun" else 1.4),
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
		if int(u["air"]) == AIR_LAND:
			_drop_death_weapons(u)
		if int(u["squad"]) != 0 and int(u["air"]) == AIR_LAND:
			var dp3: Vector3 = u["pos"]
			_spawn_loot_item(Vector2(dp3.x, dp3.z), "medkit" if randf() < 0.65 else "ammo", false)
		if u == _active_unit:
			_switch_to_living_teammate()
		_check_br_winner()

func _switch_to_living_teammate() -> void:
	var mates: Array = []
	for u in _units:
		if bool(u["alive"]) and int(u["squad"]) == 0:
			mates.append(u)
	if mates.is_empty():
		return
	var cur_i: int = -1
	for i in range(mates.size()):
		if bool((mates[i] as Dictionary)["is_player"]):
			cur_i = i
	var nxt: Dictionary = mates[(cur_i + 1) % mates.size()]
	if not _active_unit.is_empty():
		_active_unit["is_player"] = false
	nxt["is_player"] = true
	_active_unit = nxt
	_show_banner("GANTI KE REKAN SKUAD!" if mates.size() > 1 else "TIDAK ADA REKAN LAIN YANG HIDUP!")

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
		_end_title.text = "%s TERELIMINASI (#%d/%d)" % ["KAMU" if squad_size == 1 else _team_noun().to_upper(), alive_squads.size() + 1, total_squads]
		_end_sub.text = "Eliminasi: %d lawan  ·  Sisa %s: %d" % [_kills, "Pemain" if squad_size == 1 else _team_noun(), alive_squads.size()]
		_end_sub.text += "\n" + MatchStatsScript.report(self, false, 0, {"placement": alive_squads.size() + 1, "total_squads": total_squads, "squad_size": squad_size}, _kills)
		VictoryShowcase.hide_hud_except(_end_overlay)
		_end_overlay.visible = true
	elif alive_squads.size() == 1 and alive_squads.has(0):
		_match_over = true
		_play_sfx("victory", 1.2)
		_end_title.text = "🏆 BOOYAH! JUARA BATTLE ROYALE!"
		_end_sub.text = "%s bertahan terakhir dari %d pemain!\nTotal Eliminasi: %d" % ["Kamu" if squad_size == 1 else (_team_noun() + " kamu"), total_squads * squad_size, _kills]
		_end_sub.text += "\n" + MatchStatsScript.report(self, true, 0, {"placement": 1, "total_squads": total_squads, "squad_size": squad_size}, _kills)
		VictoryShowcase.hide_hud_except(_end_overlay)
		_end_overlay.anchor_top = 0.58
		_end_overlay.visible = true
		VictoryShowcase.launch(self, SQUAD_COLORS[0], Color(1.0, 0.84, 0.18), squad_size)

func _process(delta: float) -> void:
	_anim_t += delta
	if _banner_t > 0.0:
		_banner_t -= delta
		if _banner_t <= 0.0 and _banner_lbl != null:
			_banner_lbl.visible = false
	if _match_over:
		return

	# 0. Pesawat melintas pulau
	if _plane_active:
		_flight_t += delta
		_plane_pos = _plane_start + _plane_dir * _plane_speed * _flight_t
		if _plane != null and is_instance_valid(_plane):
			_plane.position = _plane_pos
		if _flight_t >= _flight_dur:
			_end_flight()

	# 1. Supply Drop berkala dari langit
	if _no_gun_warn_cd > 0.0:
		_no_gun_warn_cd -= delta
	_airdrop_t -= delta
	if _airdrop_t <= 0.0:
		if not _opening_drop_done:
			_opening_drop_done = true
			_airdrop_t = 20.0
			_spawn_sky_supply_drops(true)
		else:
			_airdrop_t = 22.0
			_spawn_sky_supply_drops(false)

	# Animasi peti Supply Drop turun perlahan dengan parasut
	var drop_dots: Array = []
	for lt in _loots:
		if not bool(lt["active"]) or String(lt["kind"]) == "mine":
			continue
		var lp: Vector3 = lt["pos"]
		if bool(lt["falling"]):
			lp.y = maxf(float(lt["ground_y"]), lp.y - float(lt["fall"]) * delta)
			lt["pos"] = lp
			(lt["node"] as Node3D).position = lp
			if lp.y <= float(lt["ground_y"]) + 0.05:
				lt["falling"] = false
				if lt["chute"] != null and is_instance_valid(lt["chute"]):
					(lt["chute"] as Node3D).visible = false
		if bool(lt["is_drop"]):
			drop_dots.append(Vector2(lp.x, lp.z))

	# 2. Update Zona Badai Acak
	if _phase <= _total_phases and not _plane_active:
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
					var zp: Dictionary = _zone_plan[_phase - 1]
					_tgt_r = float(zp["r"])
					_tgt_c = zp["c"]
					_phase_t = _wait_dur
					_show_banner("LINGKARAN ZONA #%d DITANDAI! MENYEMPIT %d DETIK LAGI" % [_phase, int(_wait_dur)])
				else:
					_tgt_r = _final_r
					_tgt_c = _final_c
		_sync_zone_visuals()

	_dmg_tick -= delta
	var do_storm_dmg: bool = (_dmg_tick <= 0.0)
	if do_storm_dmg:
		_dmg_tick = 0.80
	var storm_dmg: float = 24.0 + float(mini(_phase, _total_phases)) * 14.0

	# 3. Input Multi-Touch dari UnifiedTouchPad + Keyboard
	var move_in: Vector2 = _touch_pad.joystick_vector if _touch_pad != null else Vector2.ZERO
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
	var want_fire: bool = (_touch_pad != null and _touch_pad.is_held("fire")) or Input.is_key_pressed(KEY_SPACE)

	var ai_spd: float = 6.2 if difficulty == "easy" else (8.4 if difficulty == "hard" else 7.3)
	var player_in_storm: bool = false
	var alive_count: int = 0
	var alive_sq_map: Dictionary = {}
	var radar_dots: Array = []

	_rebuild_unit_grid()
	_lod_t -= delta
	if _lod_t <= 0.0:
		_lod_t = 0.2
		_update_lod()
	_lgrid_t -= delta
	if _lgrid_t <= 0.0:
		_lgrid_t = 0.5
		_rebuild_loot_grid()

	for u in _units:
		if not bool(u["alive"]):
			continue
		alive_count += 1
		var sq: int = int(u["squad"])
		alive_sq_map[sq] = true
		u["fire_cd"] = maxf(0.0, float(u["fire_cd"]) - delta)
		u["dash_cd"] = maxf(0.0, float(u["dash_cd"]) - delta)
		u["recoil_t"] = maxf(0.0, float(u["recoil_t"]) - delta)

		if int(u["air"]) != AIR_LAND:
			_update_air_unit(u, delta, move_in, want_fire)
			if bool(u["is_player"]) or int(u["air"]) != AIR_PLANE:
				radar_dots.append({"p": Vector2((u["pos"] as Vector3).x, (u["pos"] as Vector3).z), "c": Color(1.0, 0.90, 0.16) if bool(u["is_player"]) else u["color"], "me": bool(u["is_player"])})
			continue

		var pos: Vector3 = u["pos"]
		var prev_pos: Vector3 = pos
		var in_storm: bool = Vector2(pos.x - _cur_c.x, pos.z - _cur_c.y).length() > _cur_r
		if in_storm:
			if bool(u["is_player"]):
				player_in_storm = true
			if do_storm_dmg:
				_damage_unit(u, storm_dmg, false)
				if not bool(u["alive"]):
					continue

		var w_key: String = String(u["weapon"])
		var has_gun: bool = WEAPON_STATS.has(w_key)
		var ws: Dictionary = WEAPON_STATS[w_key] if has_gun else {}
		var det_r: float = 72.0 if _cur_r < 120.0 else 44.0
		if int(u["squad"]) == 0:
			det_r = maxf(det_r, 66.0)   # kawan skuad lebih peka melihat musuh
		var nearest_e: Dictionary = _find_nearest_enemy(u, det_r)

		if bool(u["is_player"]):
			var mv := Vector3(move_in.x, 0.0, move_in.y)
			if _cam_mode == 0 and mv.length_squared() > 0.001:
				var cf := Vector3(-sin(_cam_yaw), 0.0, -cos(_cam_yaw))
				var cr := Vector3(cos(_cam_yaw), 0.0, -sin(_cam_yaw))
				mv = cr * move_in.x + cf * (-move_in.y)
			var v: Vector3 = mv * 13.5
			pos += v * delta

			# Auto-Aim 3D cerdas: kunci musuh / NPC terdekat dalam jangkauan senjata + tampilkan cincin Lock-On!
			var aim_range: float = float(ws["range"]) if has_gun else 28.0
			var lock_tgt: Dictionary = _find_auto_aim_target(u, aim_range)
			if _aim_lock_ring != null:
				if has_gun and not lock_tgt.is_empty():
					var lp3: Vector3 = lock_tgt["pos"]
					_aim_lock_ring.visible = true
					_aim_lock_ring.position = Vector3(lp3.x, lp3.y + 0.18, lp3.z)
					_aim_lock_ring.rotation.y += delta * 4.2
					var pulse_s: float = 1.0 + sin(_anim_t * 8.0) * 0.08
					_aim_lock_ring.scale = Vector3(pulse_s, 1.0, pulse_s)
				else:
					_aim_lock_ring.visible = false

			# Rotasi halus: tetap kunci hadap musuh saat menembak (strafe auto-aim), atau ikuti arah jalan
			if (want_fire or float(u["recoil_t"]) > 0.0) and has_gun and not lock_tgt.is_empty():
				var td_l: Vector3 = (lock_tgt["pos"] as Vector3) - pos
				if td_l.x * td_l.x + td_l.z * td_l.z > 0.01:
					u["yaw"] = lerp_angle(float(u["yaw"]), atan2(td_l.x, td_l.z), minf(1.0, 22.0 * delta))
			elif v.length_squared() > 0.04:
				u["yaw"] = lerp_angle(float(u["yaw"]), atan2(v.x, v.z), minf(1.0, 16.0 * delta))
			elif not lock_tgt.is_empty():
				var td_i: Vector3 = (lock_tgt["pos"] as Vector3) - pos
				if td_i.x * td_i.x + td_i.z * td_i.z > 0.01:
					u["yaw"] = lerp_angle(float(u["yaw"]), atan2(td_i.x, td_i.z), minf(1.0, 12.0 * delta))

			if want_fire and float(u["fire_cd"]) <= 0.0:
				if not has_gun:
					if _no_gun_warn_cd <= 0.0:
						_no_gun_warn_cd = 1.8
						_show_banner("BELUM ADA SENJATA! KEJAR PETI YANG TURUN!")
				else:
					var muzzle: Vector3 = pos + Vector3(0, 1.15, 0)
					var fdir := Vector3(sin(float(u["yaw"])), 0.0, cos(float(u["yaw"])))
					if not lock_tgt.is_empty():
						var tgt_p: Vector3 = lock_tgt["pos"]
						var to_3d: Vector3 = (tgt_p + Vector3(0, 1.10, 0)) - muzzle
						if to_3d.length_squared() > 0.01:
							fdir = to_3d.normalized()
							u["yaw"] = atan2(to_3d.x, to_3d.z)
					_spawn_bullet(muzzle + fdir * 1.1, fdir, w_key, sq, true)
					u["fire_cd"] = float(ws["cd"])
					u["recoil_t"] = 0.14
					_play_sfx("switch", -6.0)
					_use_ammo(u)
		else:
			u["strafe_t"] = float(u["strafe_t"]) - delta
			if float(u["strafe_t"]) <= 0.0:
				u["strafe_t"] = randf_range(2.4, 4.2)
				u["strafe_sign"] = -float(u["strafe_sign"])
			if float(u["sidestep_t"]) > 0.0:
				u["sidestep_t"] = maxf(0.0, float(u["sidestep_t"]) - delta)

			var safe_c_ai: Vector2 = _cur_c if _phase > _total_phases else _tgt_c
			var safe_r_ai: float = _cur_r if _phase > _total_phases else _tgt_r
			var dist_safe: float = Vector2(pos.x - safe_c_ai.x, pos.z - safe_c_ai.y).length()
			var move_dir := Vector3.ZERO
			var hold_fire: bool = false
			var is_ally: bool = (sq == 0)

			# Prioritas 1: Perintah taktis skuad pemain (IKUTI / SERANG / SEMBUNYI / AIRDROP / ZONA AMAN)
			if is_ally and _squad_order == "zone":
				var fa_z: float = float(u["flank_ang"])
				var zp := Vector3(_tgt_c.x + cos(fa_z) * minf(10.0, _tgt_r * 0.35), 0.0, _tgt_c.y + sin(fa_z) * minf(10.0, _tgt_r * 0.35))
				if Vector2(pos.x - zp.x, pos.z - zp.z).length() > 3.0:
					move_dir = _flat_dir(pos, zp)
			elif is_ally and _squad_order == "drop":
				var dp: Vector3 = _find_nearest_loot(pos, 120.0, true, false, u)
				if dp == Vector3.ZERO:
					dp = _find_nearest_loot(pos, 60.0, false, false, u)
				if dp != Vector3.ZERO and Vector2(pos.x - dp.x, pos.z - dp.z).length() > 1.8:
					move_dir = _flat_dir(pos, dp)
			elif is_ally and _squad_order == "hide":
				var cp: Vector3 = _find_nearest_cover(pos, nearest_e)
				if Vector2(pos.x - cp.x, pos.z - cp.z).length() > 2.2:
					move_dir = _flat_dir(pos, cp)
				hold_fire = false   # sembunyi pun tetap membalas bila ada musuh dalam jangkauan
			elif is_ally and _squad_order == "follow" and not _active_unit.is_empty() and bool(_active_unit["alive"]):
				var lp: Vector3 = _active_unit["pos"]
				var fa_f: float = float(u["flank_ang"])
				var form_p := Vector3(lp.x + cos(fa_f) * 5.2, 0.0, lp.z + sin(fa_f) * 5.2)
				if Vector2(pos.x - form_p.x, pos.z - form_p.z).length() > 2.6:
					move_dir = _flat_dir(pos, form_p)

			# Prioritas 1b: kawan skuad ambil senjata dulu (tanpa senjata -> radius luas; slot kosong/upgrade -> radius dekat)
			if is_ally and dist_safe <= maxf(5.0, safe_r_ai - 4.0):
				var loot_r: float = 0.0
				var low_ammo: bool = false
				if not has_gun:
					loot_r = 30.0 if _squad_order == "zone" else 75.0
				else:
					# peluru menipis (<35% kapasitas slot aktif) -> cari kotak amunisi / senjata sejenis lebih jauh
					var cur_k: String = String(u["weapon"])
					var cur_cap: int = int(AMMO_MAX.get(cur_k, 60))
					if int((u["ammo"] as Array)[int(u["slot"])]) < int(cur_cap * 0.35):
						low_ammo = true
					var en_far: bool = nearest_e.is_empty() or Vector2(pos.x - (nearest_e["pos"] as Vector3).x, pos.z - (nearest_e["pos"] as Vector3).z).length() > 22.0
					if en_far:
						loot_r = 45.0 if low_ammo else 24.0
				if loot_r > 0.0:
					var loot_a: Vector3 = _find_nearest_loot(pos, loot_r, false, not has_gun, u, low_ammo)
					if loot_a != Vector3.ZERO and Vector2(loot_a.x - safe_c_ai.x, loot_a.z - safe_c_ai.y).length() <= safe_r_ai:
						if Vector2(pos.x - loot_a.x, pos.z - loot_a.z).length() > 1.2:
							move_dir = _flat_dir(pos, loot_a)

			# Prioritas 2: Masuk zona aman jika di luar/dekat tepi badai
			if move_dir == Vector3.ZERO and dist_safe > maxf(5.0, safe_r_ai - 4.0):
				var fa: float = float(u["flank_ang"])
				var aim_p := Vector3(safe_c_ai.x + cos(fa) * (safe_r_ai * 0.42), 0.0, safe_c_ai.y + sin(fa) * (safe_r_ai * 0.42))
				move_dir = _flat_dir(pos, aim_p)
			if has_gun:
				u["no_gun_t"] = 0.0
			# Prioritas 3: Jika BELUM punya senjata -> cari peti di DALAM zona aman; jika lama kosong -> ambil cadangan SMG
			if move_dir == Vector3.ZERO and not has_gun:
				u["no_gun_t"] = float(u.get("no_gun_t", 0.0)) + delta
				var loot_p: Vector3 = _find_nearest_loot(pos, minf(120.0, safe_r_ai), false, true, u)
				if loot_p != Vector3.ZERO and Vector2(loot_p.x - safe_c_ai.x, loot_p.z - safe_c_ai.y).length() <= safe_r_ai:
					if Vector2(pos.x - loot_p.x, pos.z - loot_p.z).length() > 1.8:
						move_dir = _flat_dir(pos, loot_p)
				elif float(u["no_gun_t"]) >= 5.0:
					_give_weapon(u, "smg")
					(u["ammo"] as Array)[int(u["slot"])] = 45
					u["no_gun_t"] = 0.0
					has_gun = true
					w_key = "smg"
					ws = WEAPON_STATS["smg"]
			elif move_dir == Vector3.ZERO and w_key == "smg" and (not is_ally or _squad_order == "attack"):
				var loot_p2: Vector3 = _find_nearest_loot(pos, 28.0, false, false, u)
				if loot_p2 != Vector3.ZERO:
					move_dir = _flat_dir(pos, loot_p2)

			# Prioritas 4: Pertempuran hanya jika SUDAH punya senjata!
			if move_dir == Vector3.ZERO and has_gun and not nearest_e.is_empty() and not (is_ally and _squad_order == "hide"):
				var ep: Vector3 = nearest_e["pos"]
				var dir_e: Vector3 = _flat_dir(pos, ep)
				var d_e: float = Vector2(ep.x - pos.x, ep.z - pos.z).length()
				var strafe := Vector3(-dir_e.z, 0.0, dir_e.x) * float(u["strafe_sign"])
				if d_e > 19.0 and is_ally and (_squad_order == "follow" or _squad_order == "zone"):
					move_dir = strafe   # tetap dekat formasi, jangan mengejar musuh jauh
				elif d_e > 19.0:
					move_dir = (dir_e + strafe * 0.35).normalized()
				elif d_e < 7.2:
					move_dir = (-dir_e + strafe * 0.70).normalized()
				else:
					move_dir = strafe
			elif move_dir == Vector3.ZERO and not (is_ally and (_squad_order == "hide" or _squad_order == "follow" or _squad_order == "zone")):
				var fa2: float = float(u["flank_ang"]) + _anim_t * 0.08
				var pat := Vector3(_tgt_c.x + cos(fa2) * (_tgt_r * 0.55), 0.0, _tgt_c.y + sin(fa2) * (_tgt_r * 0.55))
				if Vector2(pos.x - pat.x, pos.z - pat.z).length() > 4.0:
					move_dir = _flat_dir(pos, pat)

			# Anti-Stuck & Hindari Obstacle secara tangensial (mengitari gedung/pohon dengan mulus)
			if move_dir.length_squared() > 0.01:
				move_dir = _steer_around_obstacles(pos, move_dir, u)
				if float(u["sidestep_t"]) > 0.0:
					var lat := Vector3(-move_dir.z, 0.0, move_dir.x) * float(u["steer_sign"])
					move_dir = (move_dir * 0.25 + lat * 0.95).normalized()
				pos += move_dir * ai_spd * delta

				# Deteksi jika tertahan > 0.65 dtk -> balik arah hindar & sidestep!
				u["stuck_t"] = float(u["stuck_t"]) + delta
				if float(u["stuck_t"]) >= 0.65:
					var lp2: Vector3 = u["last_pos"]
					if Vector2(pos.x - lp2.x, pos.z - lp2.z).length() < 0.45:
						u["steer_sign"] = -float(u["steer_sign"])
						u["sidestep_t"] = 0.60
					u["last_pos"] = pos
					u["stuck_t"] = 0.0
			else:
				u["stuck_t"] = 0.0
				u["last_pos"] = pos

			# Soft separation agar antar unit tidak bertumpuk di titik sama
			for other in _units_near(pos):
				if other == u or not bool(other["alive"]) or int(other["air"]) != AIR_LAND:
					continue
				var op3: Vector3 = other["pos"]
				var sep := Vector2(pos.x - op3.x, pos.z - op3.z)
				var sd: float = sep.length()
				if sd > 0.001 and sd < 1.85:
					var push_v: Vector2 = sep.normalized() * (1.85 - sd) * 0.45
					pos.x += push_v.x
					pos.z += push_v.y

			if has_gun and not nearest_e.is_empty():
				var td3: Vector3 = _flat_dir(pos, nearest_e["pos"])
				var d3: float = Vector2((nearest_e["pos"] as Vector3).x - pos.x, (nearest_e["pos"] as Vector3).z - pos.z).length()
				if td3.length_squared() > 0.01:
					u["yaw"] = atan2(td3.x, td3.z)
				if not hold_fire and d3 < float(ws["range"]) and float(u["fire_cd"]) <= 0.0:
					_spawn_bullet(pos + Vector3(0, 1.15, 0) + td3 * 1.1, td3, w_key, sq, false)
					var cd_mul: float = 1.6 if difficulty == "easy" else (1.05 if difficulty == "hard" else 1.3)
					if is_ally:
						cd_mul = 1.0
					u["fire_cd"] = float(ws["cd"]) * cd_mul
					u["recoil_t"] = 0.14
					_use_ammo(u)
			elif move_dir.length_squared() > 0.04:
				u["yaw"] = atan2(move_dir.x, move_dir.z)

		# Batas pulau & tinggi bukit asli
		pos.x = clampf(pos.x, -_arena_half.x - 18.0, _arena_half.x + 18.0)
		pos.z = clampf(pos.z, -_arena_half.y + 2.0, _arena_half.y - 2.0)
		for o in _obstacles_near(Vector2(pos.x, pos.z)):
			var op: Vector2 = o["pos"]
			var d2 := Vector2(pos.x - op.x, pos.z - op.y)
			var mr: float = float(o["r"]) + 0.85
			if d2.length() < mr and d2.length_squared() > 0.001:
				var pushed: Vector2 = op + d2.normalized() * mr
				pos.x = pushed.x
				pos.z = pushed.y
		pos.y = _gh(pos.x, pos.z)

		# Ambil loot senjata / airdrop langsung
		for lt in _loots_in_radius(pos, 3.0):
			if not bool(lt["active"]) or bool(lt["falling"]):
				continue
			var lp: Vector3 = lt["pos"]
			if Vector2(pos.x - lp.x, pos.z - lp.z).length() < 2.6:
				var k: String = String(lt["kind"])
				if k == "mine":
					if Vector2(pos.x - lp.x, pos.z - lp.z).length() < 1.95:
						lt["active"] = false
						(lt["node"] as Node3D).visible = false
						_damage_unit(u, 240.0, false)
						if bool(u["is_player"]):
							_play_sfx("explosion", 0.8)
							_show_banner("💥 TERKENA RANJAU! -240 HP")
						break
					continue
				var taken: bool = false
				if k == "medkit" and float(u["hp"]) < float(u["max_hp"]):
					u["hp"] = minf(float(u["max_hp"]), float(u["hp"]) + 350.0)
					taken = true
				elif k == "shield" and float(u["shield"]) < 280.0:
					u["shield"] = 300.0
					taken = true
				elif k == "ammo" and _refill_ammo(u):
					taken = true
				elif WEAPON_STATS.has(k) and _can_take_weapon(u, k, bool(lt["is_drop"])):
					_give_weapon(u, k, int(lt.get("ammo_amt", -1)))
					taken = true
				elif WEAPON_STATS.has(k) and bool(u["is_player"]) and _no_gun_warn_cd <= 0.0:
					_no_gun_warn_cd = 2.0
					_show_banner("SLOT PENUH! HABISKAN PELURU ATAU AMBIL SENJATA TIER LEBIH TINGGI")
				if taken:
					lt["active"] = false
					(lt["node"] as Node3D).visible = false
					if bool(u["is_player"]):
						_play_sfx("build", 0.3)
						_show_banner(_pickup_msg(k, u))
					break

		u["pos"] = pos
		var nd: Node3D = u["node"]
		nd.position = pos
		nd.rotation.y = float(u["yaw"])
		var spd_xz: float = Vector2(pos.x - prev_pos.x, pos.z - prev_pos.z).length() / maxf(delta, 0.001)
		_animate_unit_limbs(u, spd_xz, delta)
		radar_dots.append({"p": Vector2(pos.x, pos.z), "c": Color(1.0, 0.90, 0.16) if bool(u["is_player"]) else u["color"], "me": bool(u["is_player"])})

	# 4. Update NPC Netral (Boss Mega Welder, Cargo Bot, Scrap Raider)
	for n in _npcs:
		if not bool(n["alive"]):
			continue
		var np: Vector3 = n["pos"]
		n["cd"] = maxf(0.0, float(n["cd"]) - delta)
		var kind: String = String(n["kind"])
		var target_u: Dictionary = _find_nearest_any_unit(np, 22.0)
		if kind == "cargo":
			# Berkeliling membawa loot
			var ca: float = _anim_t * 0.25 + np.x * 0.01
			var dest := Vector3(cos(ca) * 38.0, np.y, sin(ca) * 38.0)
			var dd: Vector3 = dest - np
			dd.y = 0.0
			if dd.length() > 1.0:
				np += dd.normalized() * float(n["speed"]) * delta
		elif not target_u.is_empty():
			var tp: Vector3 = target_u["pos"]
			var to_u: Vector3 = tp - np
			to_u.y = 0.0
			if to_u.length() > 3.2:
				np += to_u.normalized() * float(n["speed"]) * delta
			elif float(n["cd"]) <= 0.0 and float(n["dmg"]) > 0.0:
				n["cd"] = 1.1
				_damage_unit(target_u, float(n["dmg"]), false)
		np.y = _gh(np.x, np.z)
		n["pos"] = np
		(n["node"] as Node3D).position = np
		radar_dots.append({"p": Vector2(np.x, np.z), "c": Color(1.0, 0.25, 0.85), "me": false})

	# 5. Update Peluru (cek hit ke Unit + NPC Netral!)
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
				for n in _npcs:
					if not bool(n["alive"]):
						continue
					var nr: float = 2.1 if String(n["kind"]) == "boss" else 1.35
					if Vector2(bpos.x - (n["pos"] as Vector3).x, bpos.z - (n["pos"] as Vector3).z).length() < nr:
						n["hp"] = float(n["hp"]) - float(b["dmg"])
						if float(n["hp"]) <= 0.0:
							n["alive"] = false
							(n["node"] as Node3D).visible = false
							var np2 := Vector2((n["pos"] as Vector3).x, (n["pos"] as Vector3).z)
							_spawn_loot_item(np2, "heavy" if String(n["kind"]) == "boss" else "medkit", false)
							_spawn_loot_item(np2 + Vector2(2.0, 0.0), "shield", false)
							_play_sfx("explosion", 0.8)
							_show_banner("%s KALAH! REBUT LOOT LANGKA!" % String(n["kind"]).to_upper())
						hit = true
						break
				if not hit:
					for u in _units_near(bpos):
						if not bool(u["alive"]) or int(u["squad"]) == int(b["squad"]) or int(u["air"]) != AIR_LAND:
							continue
						if Vector2(bpos.x - (u["pos"] as Vector3).x, bpos.z - (u["pos"] as Vector3).z).length() < 1.30:
							_damage_unit(u, float(b["dmg"]), bool(b["from_p"]))
							if float(b["splash"]) > 0.0:
								for u2 in _units:
									if bool(u2["alive"]) and int(u2["squad"]) != int(b["squad"]) and u2 != u and int(u2["air"]) == AIR_LAND:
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

	# 6. Kamera & HUD (TPS di belakang pemain + geser jempol kanan, atau mode ATAS)
	if _cam_drag_id != -1:
		_cam_idle += delta
		if _cam_idle > 0.6:
			_cam_drag_id = -1   # jari tak bergerak / sentuhan hilang: lepas, geser berikutnya diadopsi ulang
	var focus: Vector3 = _active_unit["pos"] if (not _active_unit.is_empty() and bool(_active_unit["alive"])) else Vector3(_cur_c.x, 0.0, _cur_c.y)
	var cam_off := Vector3(0, 21.5, 18.0)
	var look_tgt: Vector3 = focus + Vector3(0, 0.8, 0)
	if not _active_unit.is_empty() and bool(_active_unit["alive"]):
		var cst: int = int(_active_unit["air"])
		if cst == AIR_PLANE:
			cam_off = Vector3(0, 30.0, 34.0)
		elif cst != AIR_LAND:
			cam_off = Vector3(0, 27.0, 26.0)
		elif _cam_mode == 0:
			var dist_c: float = 11.5
			var ch: float = 4.6 + sin(_cam_pitch) * 6.5
			var back := Vector3(sin(_cam_yaw), 0.0, cos(_cam_yaw))
			cam_off = back * (dist_c * cos(_cam_pitch)) + Vector3(0, ch, 0)
			look_tgt = focus + Vector3(0, 2.0, 0) - back * 5.0
	var desired_cam: Vector3 = focus + cam_off
	var cam_ground: float = _gh(desired_cam.x, desired_cam.z) + 1.8
	if desired_cam.y < cam_ground:
		desired_cam.y = cam_ground
	_cam.position = _cam.position.lerp(desired_cam, minf(1.0, 8.5 * delta))
	_cam.look_at(look_tgt, Vector3.UP)

	if _zone_lbl != null:
		if _phase > _total_phases:
			_zone_lbl.text = "ZONA AKHIR · R=%dm" % int(roundf(_cur_r))
		elif _shrinking:
			_zone_lbl.text = "BADAI %d/%d · %.0fd" % [_phase, _total_phases, ceilf(maxf(0.0, _phase_t))]
		else:
			_zone_lbl.text = "ZONA %d/%d · %.0fd" % [_phase, _total_phases, ceilf(maxf(0.0, _phase_t))]
	if _alive_lbl != null:
		_alive_lbl.text = "PLAYER: %d" % alive_count
	if _squad_cnt_lbl != null:
		_squad_cnt_lbl.visible = squad_size > 1
		_squad_cnt_lbl.text = "%s: %d/%d" % [_team_noun().to_upper(), alive_sq_map.size(), total_squads]
	if _kill_lbl != null:
		_kill_lbl.text = "KILL: %d" % _kills
	_update_inventory_hud()
	_update_squad_hud()
	if _danger_rect != null:
		var ta: float = (0.44 + 0.07 * sin(_anim_t * 4.5)) if player_in_storm else 0.0
		_danger_rect.color.a = lerpf(_danger_rect.color.a, ta, 8.0 * delta)
	if _radar != null:
		_radar.half_size = maxf(_arena_half.x, _arena_half.y)
		_radar.cur_c = _cur_c
		_radar.cur_r = _cur_r
		_radar.tgt_c = _tgt_c
		_radar.tgt_r = _tgt_r
		var wep_dots: Array = []
		for lt in _loots:
			if bool(lt["active"]) and not bool(lt["falling"]) and not bool(lt["is_drop"]) and WEAPON_STATS.has(String(lt["kind"])):
				var lp: Vector3 = lt["pos"]
				wep_dots.append(Vector2(lp.x, lp.z))
		if not _active_unit.is_empty() and bool(_active_unit["alive"]):
			var mp3: Vector3 = _active_unit["pos"]
			_radar.me_pos = Vector2(mp3.x, mp3.z)
			_radar.me_yaw = float(_active_unit["yaw"])
			_radar.me_valid = true
		else:
			_radar.me_valid = false
		_radar.dots = radar_dots
		_radar.drop_dots = drop_dots
		_radar.armory_dots = _armories
		_radar.weapon_dots = wep_dots
		_radar.queue_redraw()

# ------------------------------------------------------------------ fase terjun (pesawat + parasut)
func _setup_flight() -> void:
	var half: float = maxf(_arena_half.x, _arena_half.y)
	var ang: float = randf() * TAU
	_plane_dir = Vector3(cos(ang), 0.0, sin(ang))
	var perp := Vector3(-_plane_dir.z, 0.0, _plane_dir.x)
	var length: float = half * 2.5
	_plane_start = perp * (randf_range(-0.30, 0.30) * half) - _plane_dir * (length * 0.5)
	_plane_start.y = PLANE_ALT
	_flight_dur = clampf(17.0 * half / 118.0, 17.0, 34.0)
	_plane_speed = length / _flight_dur
	_flight_t = 0.0
	_plane_pos = _plane_start
	_plane_active = true
	_player_jump_req = false
	_plane = _build_plane_model()
	add_child(_plane)
	_plane.position = _plane_pos
	_plane.rotation.y = atan2(_plane_dir.x, _plane_dir.z)
	# waktu lompat tiap skuad AI tersebar sepanjang bagian jalur yang melintasi pulau
	var t_in: float = (length * 0.5 - half * 0.9) / _plane_speed
	var t_out: float = (length * 0.5 + half * 0.9) / _plane_speed
	for sq in range(total_squads):
		var base_t: float = randf_range(t_in, t_out)
		var k: int = 0
		for u in _units:
			if int(u["squad"]) != sq:
				continue
			u["jump_t"] = 1e9 if sq == 0 else base_t + float(k) * randf_range(0.25, 0.7)
			k += 1
	for u in _units:
		u["air"] = AIR_PLANE
		u["pos"] = _plane_pos
		(u["node"] as Node3D).visible = false

func _build_plane_model() -> Node3D:
	var n := Node3D.new()
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.93, 0.95, 0.98)
	white.roughness = 0.5
	var accent := StandardMaterial3D.new()
	accent.albedo_color = Color(1.0, 0.46, 0.16)
	accent.roughness = 0.6
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.25, 0.6, 0.95)
	glass.metallic = 0.4
	glass.roughness = 0.2
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 1.7
	cap.height = 13.0
	body.mesh = cap
	body.rotation_degrees = Vector3(90, 0, 0)
	body.material_override = white
	n.add_child(body)
	var wing := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(20.0, 0.4, 3.6)
	wing.mesh = wm
	wing.position = Vector3(0, -0.3, 0.6)
	wing.material_override = accent
	n.add_child(wing)
	var tail := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(7.0, 0.3, 2.0)
	tail.mesh = tm
	tail.position = Vector3(0, 0.3, -5.6)
	tail.material_override = accent
	n.add_child(tail)
	var fin := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.4, 3.2, 2.2)
	fin.mesh = fm
	fin.position = Vector3(0, 1.9, -5.4)
	fin.material_override = accent
	n.add_child(fin)
	var cock := MeshInstance3D.new()
	var cm := SphereMesh.new()
	cm.radius = 1.25
	cm.height = 2.2
	cock.mesh = cm
	cock.position = Vector3(0, 0.9, 3.4)
	cock.material_override = glass
	n.add_child(cock)
	return n

func _end_flight() -> void:
	_plane_active = false
	if _plane != null and is_instance_valid(_plane):
		_plane.queue_free()
	_plane = null
	if _jump_btn != null:
		_jump_btn.visible = false
	_phase_t = _wait_dur + 6.0   # badai baru mulai hitung setelah semua turun
	_show_banner("LINGKARAN ZONA #1 DITANDAI! MASUK SEBELUM BADAI MENYEMPIT")

func _pick_land_target(from_p: Vector3) -> Vector3:
	var cands: Array = []
	for lt in _loots:
		if bool(lt["active"]) and bool(lt["is_drop"]):
			var lp: Vector3 = lt["pos"]
			if Vector2(lp.x - from_p.x, lp.z - from_p.z).length() < 80.0:
				cands.append(lp)
	if cands.size() > 0 and randf() < 0.7:
		var c: Vector3 = cands[randi() % cands.size()]
		return Vector3(c.x, 0.0, c.z)
	var p := Vector3(from_p.x, 0.0, from_p.z)
	for _i in range(14):
		var a: float = randf() * TAU
		var r: float = randf_range(12.0, 70.0)
		p = Vector3(from_p.x + cos(a) * r, 0.0, from_p.z + sin(a) * r)
		p.x = clampf(p.x, -_arena_half.x + 12.0, _arena_half.x - 12.0)
		p.z = clampf(p.z, -_arena_half.y + 12.0, _arena_half.y - 12.0)
		if not _terrain.is_water(p.x, p.z) and not _hits_obstacle(Vector2(p.x, p.z), 2.0):
			return p
	return p

func _jump_unit(u: Dictionary) -> void:
	u["air"] = AIR_FALL
	u["pos"] = _plane_pos
	u["drift"] = _plane_dir * minf(_plane_speed * 0.45, 16.0)
	var nd: Node3D = u["node"]
	nd.visible = true
	nd.rotation.x = 1.0
	var sq: int = int(u["squad"])
	if bool(u["is_player"]):
		_player_jump_req = false
		if _jump_btn != null:
			_jump_btn.visible = false
		_show_banner("TERJUN! GESER JOYSTICK UNTUK MENGARAH, PARASUT TERBUKA OTOMATIS")
		_play_sfx("switch", 0.6)
		var k: int = 1
		for o in _units:
			if int(o["squad"]) == 0 and o != u and int(o["air"]) == AIR_PLANE:
				o["jump_t"] = _flight_t + 0.3 * float(k)
				k += 1
	elif sq != 0:
		if not _squad_land.has(sq):
			_squad_land[sq] = _pick_land_target(_plane_pos)
		var base: Vector3 = _squad_land[sq]
		var fa: float = float(u["flank_ang"])
		u["land"] = base + Vector3(cos(fa) * 4.5, 0.0, sin(fa) * 4.5)

func _update_air_unit(u: Dictionary, delta: float, move_in: Vector2, want_fire: bool) -> void:
	var pos: Vector3 = u["pos"]
	var st: int = int(u["air"])
	var is_p: bool = bool(u["is_player"])
	var nd: Node3D = u["node"]
	if st == AIR_PLANE:
		pos = _plane_pos
		u["pos"] = pos
		var want_jump: bool = not _plane_active
		if is_p:
			want_jump = want_jump or _player_jump_req or (want_fire and _flight_t > 0.8)
		else:
			want_jump = want_jump or _flight_t >= float(u["jump_t"])
		if not want_jump:
			return
		_jump_unit(u)
		st = AIR_FALL
	var gy: float = _gh(pos.x, pos.z)
	var agl: float = pos.y - gy
	var dir := Vector3.ZERO
	if is_p:
		dir = Vector3(move_in.x, 0.0, move_in.y)
	else:
		var tgt: Vector3 = u["land"]
		if int(u["squad"]) == 0 and not _active_unit.is_empty() and _active_unit != u:
			var lp: Vector3 = _active_unit["pos"]
			var fa: float = float(u["flank_ang"])
			tgt = Vector3(lp.x + cos(fa) * 5.0, 0.0, lp.z + sin(fa) * 5.0)
		var to_t := Vector3(tgt.x - pos.x, 0.0, tgt.z - pos.z)
		if to_t.length() > 1.5:
			dir = to_t.normalized() * minf(1.0, to_t.length() / 10.0)
	var hs: float = 16.0 if st == AIR_FALL else 11.5
	var drift: Vector3 = u["drift"]
	u["drift"] = drift * maxf(0.0, 1.0 - 0.55 * delta)
	pos += (dir * hs + drift) * delta
	if st == AIR_FALL:
		pos.y -= 17.0 * delta
		if agl <= 36.0:
			u["air"] = AIR_CHUTE
			(u["chute"] as Node3D).visible = true
			nd.rotation.x = 0.0
			if is_p:
				_show_banner("PARASUT TERBUKA!")
	else:
		pos.y -= 5.8 * delta
	pos.x = clampf(pos.x, -_arena_half.x - 18.0, _arena_half.x + 18.0)
	pos.z = clampf(pos.z, -_arena_half.y + 2.0, _arena_half.y - 2.0)
	if dir.length_squared() > 0.04:
		u["yaw"] = atan2(dir.x, dir.z)
	if pos.y <= _gh(pos.x, pos.z) + 0.05:
		pos.y = _gh(pos.x, pos.z)
		u["air"] = AIR_LAND
		(u["chute"] as Node3D).visible = false
		nd.rotation.x = 0.0
		if is_p:
			_ensure_landing_loot(Vector2(pos.x, pos.z))
			_play_sfx("build", 0.3)
			_show_banner("MENDARAT! AMBIL SENJATA DI LANTAI SEKITARMU!")
	u["pos"] = pos
	nd.position = pos
	nd.rotation.y = float(u["yaw"])


func _find_nearest_enemy(me: Dictionary, max_r: float) -> Dictionary:
	var my_sq: int = int(me["squad"])
	var mp: Vector3 = me["pos"]
	var best: Dictionary = {}
	var best_d2: float = max_r * max_r
	var rc: int = int(ceilf(max_r / UNIT_CELL))
	var cx: int = int(floorf(mp.x / UNIT_CELL))
	var cz: int = int(floorf(mp.z / UNIT_CELL))
	for dz in range(-rc, rc + 1):
		for dx in range(-rc, rc + 1):
			var key := Vector2i(cx + dx, cz + dz)
			if not _ugrid.has(key):
				continue
			for u in (_ugrid[key] as Array):
				if not bool(u["alive"]) or int(u["squad"]) == my_sq or int(u["air"]) != AIR_LAND:
					continue
				var d2: float = mp.distance_squared_to(u["pos"])
				if d2 < best_d2:
					best_d2 = d2
					best = u
	return best

func _bind_limbs(u: Dictionary, detail: Node3D) -> void:
	if detail == null:
		return
	u["leg_l"] = detail.find_child("LegL", true, false) as Node3D
	u["leg_r"] = detail.find_child("LegR", true, false) as Node3D
	u["arm_l"] = detail.find_child("ArmL", true, false) as Node3D
	u["arm_r"] = detail.find_child("ArmR", true, false) as Node3D
	u["head"] = detail.find_child("Head", true, false) as Node3D

func _animate_unit_limbs(u: Dictionary, spd_xz: float, delta: float) -> void:
	var detail: Node3D = u["detail"]
	if detail == null or int(u["lod"]) != 0:
		return
	var leg_l: Node3D = u["leg_l"]
	var leg_r: Node3D = u["leg_r"]
	var arm_l: Node3D = u["arm_l"]
	var arm_r: Node3D = u["arm_r"]
	var has_gun: bool = (String(u["weapon"]) != "none")
	var recoil_t: float = float(u["recoil_t"])
	var moving: bool = (spd_xz > 0.35)
	var phase: float = float(u["bob_phase"])

	if moving:
		phase += delta * 11.5 * clampf(spd_xz / 10.0, 0.5, 1.55)
		u["bob_phase"] = phase
		detail.position.y = absf(sin(phase)) * 0.14
		detail.rotation.z = lerpf(detail.rotation.z, sin(phase) * 0.045, minf(1.0, 10.0 * delta))
		var swing: float = sin(phase) * 0.68
		if leg_l != null:
			leg_l.rotation.x = swing
		if leg_r != null:
			leg_r.rotation.x = -swing
	else:
		detail.position.y = lerpf(detail.position.y, sin(_anim_t * 2.6 + phase) * 0.025, minf(1.0, 10.0 * delta))
		detail.rotation.z = lerpf(detail.rotation.z, 0.0, minf(1.0, 10.0 * delta))
		if leg_l != null:
			leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.0, minf(1.0, 12.0 * delta))
		if leg_r != null:
			leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.0, minf(1.0, 12.0 * delta))

	if has_gun:
		var kick: float = 0.36 if recoil_t > 0.0 else 0.0
		# Model BR diputar PI di sumbu-Y dan depan model = -Z lokal: ArmL ada di sisi pegangan senjata (+X),
		# dan sudut POSITIF mengayun tangan ke DEPAN (sebelumnya sudut negatif = tangan terus ke belakang).
		if arm_l != null:
			arm_l.rotation.x = lerpf(arm_l.rotation.x, 1.35 + kick, minf(1.0, 18.0 * delta))
		if arm_r != null:
			var r_tgt: float = (0.45 + sin(phase) * 0.28) if moving else 0.32
			arm_r.rotation.x = lerpf(arm_r.rotation.x, r_tgt, minf(1.0, 12.0 * delta))
	else:
		var arm_sw: float = (sin(phase) * 0.58) if moving else 0.0
		if arm_l != null:
			arm_l.rotation.x = lerpf(arm_l.rotation.x, -arm_sw, minf(1.0, 12.0 * delta))
		if arm_r != null:
			arm_r.rotation.x = lerpf(arm_r.rotation.x, arm_sw, minf(1.0, 12.0 * delta))

func _find_auto_aim_target(me: Dictionary, max_r: float) -> Dictionary:
	# Cari musuh hidup maupun NPC netral (Boss/Raider/Cargo) terbaik dalam jangkauan auto-aim
	var my_sq: int = int(me["squad"])
	var mp: Vector3 = me["pos"]
	var fwd_xz := Vector2(sin(float(me["yaw"])), cos(float(me["yaw"])))
	if _cam_mode == 0:
		fwd_xz = Vector2(-sin(_cam_yaw), -cos(_cam_yaw))
	var best: Dictionary = {}
	var best_score: float = INF

	var rc: int = int(ceilf(max_r / UNIT_CELL))
	var cx: int = int(floorf(mp.x / UNIT_CELL))
	var cz: int = int(floorf(mp.z / UNIT_CELL))
	for dz in range(-rc, rc + 1):
		for dx in range(-rc, rc + 1):
			var key := Vector2i(cx + dx, cz + dz)
			if not _ugrid.has(key):
				continue
			for u in (_ugrid[key] as Array):
				if not bool(u["alive"]) or int(u["squad"]) == my_sq or int(u["air"]) != AIR_LAND:
					continue
				var tp: Vector3 = u["pos"]
				var to_xz := Vector2(tp.x - mp.x, tp.z - mp.z)
				var d: float = to_xz.length()
				if d > max_r or d < 0.05:
					continue
				var align: float = maxf(0.0, fwd_xz.dot(to_xz / d))
				var score: float = d - align * (2.5 if d < 18.0 else 6.0)
				if score < best_score:
					best_score = score
					best = {"pos": tp, "d": d}

	for n in _npcs:
		if not bool(n["alive"]):
			continue
		var np: Vector3 = n["pos"]
		var to_n := Vector2(np.x - mp.x, np.z - mp.z)
		var dn: float = to_n.length()
		if dn > max_r or dn < 0.05:
			continue
		var align_n: float = maxf(0.0, fwd_xz.dot(to_n / dn))
		var score_n: float = dn + 2.5 - align_n * 5.0
		if score_n < best_score:
			best_score = score_n
			best = {"pos": np, "d": dn}
	return best

func _find_nearest_any_unit(pos: Vector3, max_r: float) -> Dictionary:
	var best: Dictionary = {}
	var best_d2: float = max_r * max_r
	for u in _units:
		if not bool(u["alive"]) or int(u["air"]) != AIR_LAND:
			continue
		var d2: float = pos.distance_squared_to(u["pos"])
		if d2 < best_d2:
			best_d2 = d2
			best = u
	return best

func _flat_dir(from_p: Vector3, to_p: Vector3) -> Vector3:
	var d := Vector3(to_p.x - from_p.x, 0.0, to_p.z - from_p.z)
	return d.normalized() if d.length_squared() > 0.0004 else Vector3.ZERO

func _steer_around_obstacles(pos: Vector3, dir: Vector3, u: Dictionary) -> Vector3:
	var p2 := Vector2(pos.x, pos.z)
	var d2 := Vector2(dir.x, dir.z).normalized()
	var steer := d2
	var sgn: float = float(u["steer_sign"])
	for o in _obstacles_near(p2):
		var op: Vector2 = o["pos"]
		var to_o: Vector2 = op - p2
		var dist: float = to_o.length()
		var avoid_r: float = float(o["r"]) + 3.0
		if dist < avoid_r and dist > 0.01:
			var fwd: float = to_o.dot(d2)
			if fwd > -0.4:
				var away: Vector2 = (-to_o / dist)
				var tang := Vector2(-away.y, away.x) * sgn
				var w: float = clampf((avoid_r - dist) / avoid_r, 0.15, 1.0)
				steer += (tang * 1.45 + away * 0.75) * w
	return Vector3(steer.x, 0.0, steer.y).normalized() if steer.length_squared() > 0.001 else dir

func _find_nearest_cover(pos: Vector3, enemy: Dictionary) -> Vector3:
	var p2 := Vector2(pos.x, pos.z)
	var e2 := Vector2((enemy["pos"] as Vector3).x, (enemy["pos"] as Vector3).z) if not enemy.is_empty() else _cur_c
	var best := pos
	var best_d2: float = 34.0 * 34.0
	for o in _obstacles_near(p2):
		var op: Vector2 = o["pos"]
		var d2: float = p2.distance_squared_to(op)
		if d2 < best_d2:
			best_d2 = d2
			var away: Vector2 = (op - e2).normalized() if op.distance_squared_to(e2) > 0.1 else Vector2(1, 0)
			var cp2: Vector2 = op + away * (float(o["r"]) + 1.8)
			best = Vector3(cp2.x, pos.y, cp2.y)
	return best

func _find_nearest_loot(pos: Vector3, max_r: float, drops_only: bool = false, include_falling: bool = false, who: Dictionary = {}, want_ammo: bool = false) -> Vector3:
	var best := Vector3.ZERO
	var best_d2: float = max_r * max_r
	for lt in _loots_in_radius(pos, max_r):
		if not bool(lt["active"]) or (not include_falling and bool(lt["falling"])):
			continue
		if drops_only and not bool(lt["is_drop"]):
			continue
		var lk: String = String(lt["kind"])
		if want_ammo and lk == "ammo":
			pass   # kotak amunisi: dicari AI saja bila peluru menipis
		elif not WEAPON_STATS.has(lk):
			continue
		elif not who.is_empty() and not _can_take_weapon(who, lk, bool(lt["is_drop"])):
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
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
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
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(root)

	_danger_rect = ColorRect.new()
	_danger_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_danger_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_danger_rect.color = Color(0.06, 0.02, 0.12, 0.0)
	root.add_child(_danger_rect)

	# Kontrol Sentuh Multi-Touch seragam gaya Deathmatch!
	_touch_pad = UnifiedTouchPad.new()
	root.add_child(_touch_pad)
	var pad_btns: Array = [
		{"id": "fire",   "icon": "fire",   "col": Color(0.92, 0.22, 0.20), "r": 58.0, "off": Vector2(-112.0, -118.0)},
		{"id": "dash",   "icon": "dash",   "col": Color(0.16, 0.72, 0.96), "r": 46.0, "off": Vector2(-244.0, -104.0)},
	]
	if squad_size > 1:   # Solo tidak punya rekan: tombol ganti karakter & perintah skuad disembunyikan
		pad_btns.append({"id": "switch", "icon": "switch", "col": Color(0.24, 0.44, 0.92), "r": 44.0, "off": Vector2(-104.0, -248.0)})
		pad_btns.append({"id": "order",  "icon": "order",  "label": "IKUTI", "col": Color(0.16, 0.78, 0.40), "r": 42.0, "off": Vector2(-360.0, -104.0)})
	_touch_pad.setup_buttons(pad_btns, true)
	_cmd_bar = QuickCommandBar.new()
	_cmd_bar.anchor_left = 1.0
	_cmd_bar.anchor_right = 1.0
	_cmd_bar.anchor_top = 1.0
	_cmd_bar.anchor_bottom = 1.0
	_cmd_bar.offset_left = -560
	_cmd_bar.offset_right = -24
	_cmd_bar.offset_top = -324
	_cmd_bar.offset_bottom = -260
	root.add_child(_cmd_bar)
	_cmd_bar.setup([
		{"id": "follow", "label": "IKUTI",     "col": Color(0.16, 0.78, 0.40)},
		{"id": "attack", "label": "SERANG",    "col": Color(0.96, 0.40, 0.14)},
		{"id": "hide",   "label": "SEMBUNYI",  "col": Color(0.58, 0.26, 0.88)},
		{"id": "drop",   "label": "AIRDROP",   "col": Color(0.96, 0.68, 0.12)},
		{"id": "zone",   "label": "ZONA AMAN", "col": Color(0.18, 0.62, 0.96)},
	], "follow")
	_cmd_bar.visible = false
	_cmd_bar.command_selected.connect(func(cid: String, lbl: String, col: Color):
		_squad_order = cid
		_touch_pad.update_button("order", lbl, col)
		_play_sfx("switch", 0.5)
	)
	_touch_pad.button_pressed.connect(func(btn_id: String):
		if btn_id == "order":
			_cmd_bar.cycle_next()
		elif btn_id == "switch":
			_switch_to_living_teammate()
		elif btn_id == "dash":
			if not _active_unit.is_empty() and bool(_active_unit["alive"]) and int(_active_unit["air"]) == AIR_LAND and float(_active_unit["dash_cd"]) <= 0.0:
				var d := Vector3(sin(float(_active_unit["yaw"])), 0.0, cos(float(_active_unit["yaw"])))
				_active_unit["pos"] = (_active_unit["pos"] as Vector3) + d * 8.5
				_active_unit["dash_cd"] = 1.8
				_play_sfx("switch", 0.5)
	)

	_jump_btn = Button.new()
	_jump_btn.text = "LOMPAT  ▼"
	_jump_btn.focus_mode = Control.FOCUS_NONE
	_jump_btn.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_jump_btn.offset_left = -120
	_jump_btn.offset_right = 120
	_jump_btn.offset_top = -200
	_jump_btn.offset_bottom = -128
	_jump_btn.add_theme_font_size_override("font_size", 28)
	_jump_btn.add_theme_color_override("font_color", Color(1, 1, 1))
	_jump_btn.add_theme_stylebox_override("normal", _make_box(Color(0.96, 0.46, 0.12), 24, Color(1.0, 0.86, 0.5), 4))
	_jump_btn.add_theme_stylebox_override("hover", _make_box(Color(1.0, 0.56, 0.20), 24, Color(1.0, 0.9, 0.6), 4))
	_jump_btn.add_theme_stylebox_override("pressed", _make_box(Color(0.80, 0.34, 0.06), 24, Color(1.0, 0.86, 0.5), 4))
	_jump_btn.pressed.connect(func(): _player_jump_req = true)
	root.add_child(_jump_btn)

	var top := HBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 16
	top.offset_right = -16
	top.offset_top = 12
	top.offset_bottom = 60
	top.add_theme_constant_override("separation", 12)
	root.add_child(top)

	var sp1 := Control.new()
	sp1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp1)

	var pill_z := PanelContainer.new()
	pill_z.add_theme_stylebox_override("panel", _make_box(Color(0.07, 0.11, 0.22, 0.90), 16, Color(1.0, 0.42, 0.26), 2))
	top.add_child(pill_z)
	_zone_lbl = _hud_lbl("ZONA 1/4 · 60d", 15, Color(1.0, 0.84, 0.20))
	pill_z.add_child(_zone_lbl)

	var pill_p := PanelContainer.new()
	pill_p.add_theme_stylebox_override("panel", _make_box(Color(0.07, 0.11, 0.22, 0.90), 16, Color(0.22, 0.88, 1.0), 2))
	top.add_child(pill_p)
	_alive_lbl = _hud_lbl("PLAYER: 32", 15, Color(0.24, 0.94, 1.0))
	pill_p.add_child(_alive_lbl)

	var pill_s := PanelContainer.new()
	pill_s.add_theme_stylebox_override("panel", _make_box(Color(0.07, 0.11, 0.22, 0.90), 16, Color(0.20, 0.88, 0.48), 2))
	top.add_child(pill_s)
	_squad_cnt_lbl = _hud_lbl("SKUAD: 8/8", 15, Color(0.32, 0.96, 0.56))
	pill_s.add_child(_squad_cnt_lbl)

	var pill_k := PanelContainer.new()
	pill_k.add_theme_stylebox_override("panel", _make_box(Color(0.07, 0.11, 0.22, 0.90), 16, Color(1.0, 0.78, 0.18), 2))
	top.add_child(pill_k)
	_kill_lbl = _hud_lbl("KILL: 0", 15, Color(1.0, 0.86, 0.28))
	pill_k.add_child(_kill_lbl)

	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp2)

	_cam_btn = Button.new()
	_cam_btn.text = "📷 TPS"
	_cam_btn.focus_mode = Control.FOCUS_NONE
	_cam_btn.custom_minimum_size = Vector2(104, 44)
	_cam_btn.add_theme_font_size_override("font_size", 16)
	_cam_btn.add_theme_stylebox_override("normal", _make_box(Color(0.10, 0.22, 0.38, 0.92), 16, Color(0.22, 0.88, 1.0), 2))
	_cam_btn.pressed.connect(func():
		_cam_mode = 1 - _cam_mode
		_cam_btn.text = "📷 TPS" if _cam_mode == 0 else "📷 ATAS"
		_show_banner("KAMERA TPS · GESER JEMPOL KANAN (mulai dari tengah kanan, bukan tepi layar)" if _cam_mode == 0 else "KAMERA ATAS KLASIK")
	)
	top.add_child(_cam_btn)

	var exit_btn := Button.new()
	exit_btn.text = "◀ Lobi"
	exit_btn.focus_mode = Control.FOCUS_NONE
	exit_btn.custom_minimum_size = Vector2(104, 44)
	exit_btn.add_theme_font_size_override("font_size", 17)
	exit_btn.add_theme_stylebox_override("normal", _make_box(Color(0.24, 0.30, 0.44, 0.92), 16))
	exit_btn.pressed.connect(func(): exit_requested.emit())
	top.add_child(exit_btn)

	_radar = BrRadar.new()
	_radar.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_radar.offset_right = -16
	_radar.offset_top = 68
	_radar.offset_left = -236
	_radar.offset_bottom = 288
	root.add_child(_radar)

	_build_inventory_hud(root)
	_build_squad_hud(root)
	
	_banner_lbl = _hud_lbl("", 22, Color(1.0, 0.86, 0.18))
	_banner_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner_lbl.offset_left = -320
	_banner_lbl.offset_right = 320
	_banner_lbl.offset_top = 72
	_banner_lbl.visible = false
	root.add_child(_banner_lbl)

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


# ------------------------------------------------------------------ ukuran pulau
func _size_k() -> float:
	return maxf(1.0, minf(_arena_half.x, _arena_half.y) / 118.0)

# ------------------------------------------------------------------ zona bersarang ala CODM
# Tiap fase ada lingkaran BARU yang seluruhnya berada di dalam lingkaran sebelumnya (pusat bergeser acak).
# Lingkaran berikutnya ditandai cincin putih selama fase tunggu, lalu badai menyempit mengikutinya.
func _zone_ok(c: Vector2, r: float) -> bool:
	var lim: float = minf(_arena_half.x, _arena_half.y) - 10.0
	if absf(c.x) > lim or absf(c.y) > lim:
		return false
	if _terrain.is_water(c.x, c.y) or _hits_obstacle(c, 3.0):
		return false
	var land: int = 0
	for i in range(6):
		var a: float = float(i) * TAU / 6.0
		var q: Vector2 = c + Vector2(cos(a), sin(a)) * (r * 0.5)
		if not _terrain.is_water(q.x, q.y):
			land += 1
	return land >= 3

func _plan_zones() -> void:
	_zone_plan.clear()
	var prev_c := Vector2.ZERO
	var prev_r: float = _init_r
	for k in range(1, _total_phases + 1):
		var f: float = float(k) / float(_total_phases)
		var r: float = lerpf(_init_r, _final_r, f)
		var room: float = maxf(0.0, prev_r - r - 2.0)   # pusat boleh bergeser sejauh ini dan tetap di dalam lingkaran lama
		var c: Vector2 = prev_c
		for _attempt in range(40):
			var ang: float = randf() * TAU
			var cand: Vector2 = prev_c + Vector2(cos(ang), sin(ang)) * (room * randf_range(0.5, 1.0))
			if _zone_ok(cand, r):
				c = cand
				break
		_zone_plan.append({"c": c, "r": r})
		prev_c = c
		prev_r = r
	_final_c = prev_c

# ------------------------------------------------------------------ 2 slot senjata + peluru
func _can_take_weapon(u: Dictionary, k: String, is_drop: bool) -> bool:
	var slots: Array = u["slots"]
	var ammo: Array = u["ammo"]
	for i in range(2):
		if String(slots[i]) == k:
			return int(ammo[i]) < int(AMMO_MAX.get(k, 60))   # senjata sama: hanya isi ulang bila belum penuh
	if slots.has("none") or is_drop:
		return true
	var cur: String = String(slots[int(u["slot"])])
	return int(WEAPON_TIER.get(k, 1)) > int(WEAPON_TIER.get(cur, 0))

func _give_weapon(u: Dictionary, k: String, amount: int = -1) -> void:
	var slots: Array = u["slots"]
	var ammo: Array = u["ammo"]
	var cap: int = int(AMMO_MAX.get(k, 60))
	var gain: int = cap if amount < 0 else clampi(amount, 1, cap)   # senjata jatuhan membawa sisa pelurunya
	for i in range(2):
		if String(slots[i]) == k:
			ammo[i] = cap if amount < 0 else mini(cap, int(ammo[i]) + gain)
			u["pick_slot"] = i
			return
	var idx: int = int(u["slot"])
	for i in range(2):
		if String(slots[i]) == "none":
			idx = i
			break
	slots[idx] = k
	ammo[idx] = gain
	u["slot"] = idx
	u["pick_slot"] = idx
	_apply_slot(u)

func _apply_slot(u: Dictionary) -> void:
	var slots: Array = u["slots"]
	u["weapon"] = String(slots[int(u["slot"])])
	_sync_unit_gun(u)

func _use_ammo(u: Dictionary) -> void:
	var slots: Array = u["slots"]
	var ammo: Array = u["ammo"]
	var s: int = int(u["slot"])
	ammo[s] = int(ammo[s]) - 1
	if int(ammo[s]) > 0:
		return
	var gone: String = String(slots[s])
	slots[s] = "none"
	ammo[s] = 0
	var other: int = 1 - s
	if String(slots[other]) != "none":
		u["slot"] = other
	_apply_slot(u)
	if bool(u["is_player"]):
		var nm: String = String(WEAPON_STATS[gone]["name"]) if WEAPON_STATS.has(gone) else gone.to_upper()
		if String(u["weapon"]) != "none":
			_show_banner("PELURU %s HABIS! PINDAH KE %s" % [nm, String(WEAPON_STATS[String(u["weapon"])]["name"])])
		else:
			_show_banner("PELURU %s HABIS! CARI SENJATA / AMUNISI" % nm)
		_play_sfx("switch", 0.2)

func _refill_ammo(u: Dictionary) -> bool:
	var slots: Array = u["slots"]
	var ammo: Array = u["ammo"]
	var did: bool = false
	for i in range(2):
		var k: String = String(slots[i])
		if k == "none":
			continue
		var cap: int = int(AMMO_MAX.get(k, 60))
		if int(ammo[i]) < cap:
			ammo[i] = mini(cap, int(ammo[i]) + int(ceilf(float(cap) * 0.6)))
			did = true
	return did

func _select_slot(i: int) -> void:
	if _active_unit.is_empty() or not bool(_active_unit["alive"]):
		return
	var slots: Array = _active_unit["slots"]
	if i < 0 or i > 1 or String(slots[i]) == "none" or int(_active_unit["slot"]) == i:
		return
	_active_unit["slot"] = i
	_apply_slot(_active_unit)
	_play_sfx("switch", 0.4)

func _pickup_msg(k: String, u: Dictionary) -> String:
	if k == "ammo":
		return "AMUNISI DIISI ULANG!"
	if WEAPON_STATS.has(k):
		return "%s  ·  SLOT %d" % [String(WEAPON_STATS[k]["name"]), int(u["pick_slot"]) + 1]
	return "LOADOUT: %s AKTIF!" % k.to_upper()

# ------------------------------------------------------------------ HUD: 2 slot senjata (kanan bawah) + HP skuad (kanan)
func _bar_style(col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(4)
	return sb

func _build_inventory_hud(root: Control) -> void:
	_sb_slot_on = _make_box(Color(0.10, 0.18, 0.34, 0.94), 14, Color(1.0, 0.84, 0.20), 3)
	_sb_slot_off = _make_box(Color(0.06, 0.09, 0.18, 0.80), 14, Color(0.30, 0.38, 0.52), 2)
	_sb_slot_on.set_content_margin_all(6)
	_sb_slot_off.set_content_margin_all(6)
	var row := HBoxContainer.new()
	row.anchor_left = 1.0
	row.anchor_right = 1.0
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.offset_left = -716.0
	row.offset_right = -420.0
	row.offset_top = -100.0
	row.offset_bottom = -24.0
	row.add_theme_constant_override("separation", 8)
	root.add_child(row)
	_slot_cards.clear()
	for i in range(2):
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(144, 76)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.add_theme_stylebox_override("panel", _sb_slot_off)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 1)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(v)
		var tag: Label = _hud_lbl("SLOT %d" % (i + 1), 11, Color(0.62, 0.72, 0.86))
		var nm: Label = _hud_lbl("KOSONG", 15, Color(0.96, 0.98, 1.0))
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 9)
		bar.min_value = 0.0
		bar.max_value = 100.0
		bar.value = 0.0
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_theme_stylebox_override("background", _bar_style(Color(0.03, 0.05, 0.10, 0.9)))
		bar.add_theme_stylebox_override("fill", _bar_style(Color(0.4, 0.5, 0.6)))
		var am: Label = _hud_lbl("-", 12, Color(0.96, 0.98, 1.0))
		v.add_child(tag)
		v.add_child(nm)
		v.add_child(bar)
		v.add_child(am)
		var idx: int = i
		card.gui_input.connect(func(ev: InputEvent):
			var mb := ev as InputEventMouseButton
			if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				_select_slot(idx)
		)
		row.add_child(card)
		_slot_cards.append({"panel": card, "name": nm, "ammo": am, "bar": bar, "on": false, "fill_key": ""})

func _update_inventory_hud() -> void:
	if _slot_cards.is_empty() or _active_unit.is_empty():
		return
	var slots: Array = _active_unit["slots"]
	var ammo: Array = _active_unit["ammo"]
	var act: int = int(_active_unit["slot"])
	for i in range(2):
		var c: Dictionary = _slot_cards[i]
		var k: String = String(slots[i])
		var has: bool = WEAPON_STATS.has(k)
		var cap: float = float(AMMO_MAX.get(k, 1)) if has else 1.0
		var am: float = float(ammo[i]) if has else 0.0
		(c["name"] as Label).text = String(WEAPON_STATS[k]["name"]) if has else "KOSONG"
		(c["ammo"] as Label).text = ("%d / %d" % [int(am), int(cap)]) if has else "-"
		var bar: ProgressBar = c["bar"]
		bar.max_value = cap
		bar.value = am
		var low: bool = has and am <= cap * 0.2
		var fk: String = k + ("!" if low else "")
		if String(c["fill_key"]) != fk:
			c["fill_key"] = fk
			var col: Color = Color(0.95, 0.24, 0.24) if low else (WEAPON_STATS[k]["col"] if has else Color(0.4, 0.5, 0.6))
			bar.add_theme_stylebox_override("fill", _bar_style(col))
		var is_on: bool = (i == act)
		if bool(c["on"]) != is_on:
			c["on"] = is_on
			(c["panel"] as PanelContainer).add_theme_stylebox_override("panel", _sb_slot_on if is_on else _sb_slot_off)

func _squad_members() -> Array:
	var members: Array = []
	for u in _units:
		if int(u["squad"]) == 0:
			members.append(u)
	return members

func _select_teammate(idx: int) -> void:
	var members: Array = _squad_members()
	if idx < 0 or idx >= members.size():
		return
	var t: Dictionary = members[idx]
	if not bool(t["alive"]) or bool(t["is_player"]):
		return
	if not _active_unit.is_empty():
		_active_unit["is_player"] = false
	t["is_player"] = true
	_active_unit = t
	_show_banner("KENDALI REKAN #%d" % (idx + 1))
	_play_sfx("switch", 0.4)

func _build_squad_hud(root: Control) -> void:
	_sb_hp = [
		_bar_style(Color(0.30, 0.32, 0.38)),   # tumbang
		_bar_style(Color(0.95, 0.26, 0.26)),   # rendah
		_bar_style(Color(0.98, 0.78, 0.18)),   # sedang
		_bar_style(Color(0.20, 0.86, 0.44)),   # penuh
	]
	_sb_row_me = StyleBoxFlat.new()
	_sb_row_me.bg_color = Color(1.0, 0.84, 0.20, 0.20)
	_sb_row_me.set_corner_radius_all(8)
	_sb_row_me.set_content_margin_all(3)
	_sb_row = StyleBoxFlat.new()
	_sb_row.bg_color = Color(1, 1, 1, 0.0)
	_sb_row.set_corner_radius_all(8)
	_sb_row.set_content_margin_all(3)

	_squad_panel = PanelContainer.new()
	_squad_panel.anchor_left = 0.0
	_squad_panel.anchor_right = 0.0
	_squad_panel.offset_left = 16.0
	_squad_panel.offset_right = 232.0
	_squad_panel.offset_top = 14.0
	var sb := _make_box(Color(0.07, 0.11, 0.22, 0.82), 14, Color(0.22, 0.88, 1.0, 0.75), 2)
	sb.set_content_margin_all(6)
	_squad_panel.add_theme_stylebox_override("panel", sb)
	root.add_child(_squad_panel)
	_squad_panel.visible = squad_size > 1   # Solo: tidak ada rekan
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	_squad_panel.add_child(v)
	_squad_title = _hud_lbl("%s KAMU" % _team_noun().to_upper(), 12, Color(0.24, 0.94, 1.0))
	v.add_child(_squad_title)
	_squad_rows.clear()
	for i in range(squad_size):
		var row := PanelContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.add_theme_stylebox_override("panel", _sb_row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 5)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(h)
		var nm: Label = _hud_lbl("#%d" % (i + 1), 12, Color(0.96, 0.98, 1.0))
		nm.custom_minimum_size = Vector2(30, 0)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.min_value = 0.0
		bar.max_value = 1000.0
		bar.value = 1000.0
		bar.custom_minimum_size = Vector2(64, 12)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_theme_stylebox_override("background", _bar_style(Color(0.03, 0.05, 0.10, 0.9)))
		bar.add_theme_stylebox_override("fill", _sb_hp[3])
		var hp: Label = _hud_lbl("1000", 12, Color(0.96, 0.98, 1.0))
		hp.custom_minimum_size = Vector2(54, 0)
		h.add_child(nm)
		h.add_child(bar)
		h.add_child(hp)
		var idx: int = i
		row.gui_input.connect(func(ev: InputEvent):
			var mb := ev as InputEventMouseButton
			if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				_select_teammate(idx)
		)
		v.add_child(row)
		_squad_rows.append({"panel": row, "name": nm, "bar": bar, "hp": hp, "me": false, "bucket": 3})

func _update_squad_hud() -> void:
	if _squad_rows.is_empty():
		return
	var members: Array = _squad_members()
	var alive_n: int = 0
	for i in range(_squad_rows.size()):
		var r: Dictionary = _squad_rows[i]
		var panel: Control = r["panel"]
		if i >= members.size():
			panel.visible = false
			continue
		panel.visible = true
		var u: Dictionary = members[i]
		var alive: bool = bool(u["alive"])
		var is_me: bool = bool(u["is_player"])
		var hp: float = float(u["hp"])
		var mx: float = maxf(1.0, float(u["max_hp"]))
		if alive:
			alive_n += 1
		var bucket: int = 0
		if alive:
			var ratio: float = hp / mx
			bucket = 1 if ratio < 0.3 else (2 if ratio < 0.6 else 3)
		var bar: ProgressBar = r["bar"]
		bar.max_value = mx
		bar.value = hp if alive else 0.0
		if int(r["bucket"]) != bucket:
			r["bucket"] = bucket
			bar.add_theme_stylebox_override("fill", _sb_hp[bucket])
		var sh: int = int(ceilf(float(u["shield"])))
		(r["hp"] as Label).text = ("%d" % int(ceilf(hp))) if alive else "X"
		if alive and sh > 0:
			(r["hp"] as Label).text = "%d+%d" % [int(ceilf(hp)), sh]
		(r["name"] as Label).text = ("\u25b6%d" % (i + 1)) if is_me else ("#%d" % (i + 1))
		(r["name"] as Label).add_theme_color_override("font_color", Color(1.0, 0.84, 0.20) if is_me else (Color(0.96, 0.98, 1.0) if alive else Color(0.55, 0.58, 0.66)))
		if bool(r["me"]) != is_me:
			r["me"] = is_me
			(panel as PanelContainer).add_theme_stylebox_override("panel", _sb_row_me if is_me else _sb_row)
	if _squad_title != null:
		_squad_title.text = "SKUAD KAMU  %d/%d" % [alive_n, members.size()]

# Unit yang tewas menjatuhkan senjata di kedua slotnya beserta sisa peluru (minimal 35% isi penuh agar tetap berguna)
func _drop_death_weapons(u: Dictionary) -> void:
	var dp: Vector3 = u["pos"]
	var slots: Array = u["slots"]
	var ammo: Array = u["ammo"]
	for i in range(2):
		var k: String = String(slots[i])
		if k == "none" or not WEAPON_STATS.has(k):
			continue
		var cap: int = int(AMMO_MAX.get(k, 60))
		var amt: int = maxi(int(ceilf(float(cap) * 0.35)), int(ammo[i]))
		var ang: float = randf() * TAU + float(i) * PI
		var off: Vector2 = Vector2(cos(ang), sin(ang)) * 1.6
		_spawn_loot_item(Vector2(dp.x, dp.z) + off, k, false, 42.0, amt)
		slots[i] = "none"
		ammo[i] = 0


# ------------------------------------------------------------------ tekstur prosedural kotak loot
var _loot_tex_cache: Dictionary = {}

func _apply_loot_tex(m: StandardMaterial3D, kind: String, col: Color, glow: float = 0.22) -> void:
	var tex: ImageTexture = _loot_tex(kind, col)
	m.albedo_texture = tex
	m.albedo_color = Color(1, 1, 1)
	m.emission_enabled = true
	m.emission_texture = tex
	m.emission = Color(1, 1, 1)
	m.emission_energy_multiplier = glow
	m.roughness = 0.55
	m.metallic = 0.15
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

# Satu sel 64x64 (bingkai aksen, paku keling, strip bahaya, lambang di tengah) diulang pada atlas 3x2
# sehingga keenam sisi BoxMesh memakai gambar yang sama. Hasil di-cache per jenis.
func _loot_tex(kind: String, col: Color) -> ImageTexture:
	if _loot_tex_cache.has(kind):
		return _loot_tex_cache[kind]
	var cs: int = 64
	var base: Color = Color(0.15, 0.19, 0.28)
	if kind == "medkit":
		base = Color(0.92, 0.95, 0.96)
	elif kind == "shield":
		base = Color(0.10, 0.20, 0.38)
	elif kind == "ammo":
		base = Color(0.24, 0.30, 0.17)
	var cell: Image = Image.create(cs, cs, false, Image.FORMAT_RGBA8)
	cell.fill(base)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	for _i in range(220):   # bintik / goresan halus
		var px: int = rng.randi_range(0, cs - 1)
		var py: int = rng.randi_range(0, cs - 1)
		var sh: float = rng.randf_range(-0.08, 0.08)
		cell.set_pixel(px, py, Color(clampf(base.r + sh, 0.0, 1.0), clampf(base.g + sh, 0.0, 1.0), clampf(base.b + sh, 0.0, 1.0)))
	var dk: Color = Color(0.03, 0.05, 0.10)
	cell.fill_rect(Rect2i(0, 0, cs, 4), col)
	cell.fill_rect(Rect2i(0, cs - 4, cs, 4), col)
	cell.fill_rect(Rect2i(0, 0, 4, cs), col)
	cell.fill_rect(Rect2i(cs - 4, 0, 4, cs), col)
	cell.fill_rect(Rect2i(4, 4, cs - 8, 2), dk)
	cell.fill_rect(Rect2i(4, cs - 6, cs - 8, 2), dk)
	cell.fill_rect(Rect2i(4, 4, 2, cs - 8), dk)
	cell.fill_rect(Rect2i(cs - 6, 4, 2, cs - 8), dk)
	for pt in [Vector2i(10, 10), Vector2i(cs - 11, 10), Vector2i(10, cs - 11), Vector2i(cs - 11, cs - 11)]:   # paku keling
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				if dx * dx + dy * dy <= 5:
					cell.set_pixel(pt.x + dx, pt.y + dy, Color(0.72, 0.76, 0.82))
	if kind != "medkit":   # strip bahaya kuning-hitam
		for x in range(8, cs - 8):
			for y in range(cs - 17, cs - 10):
				var on: bool = (floori(float(x + y) / 5.0) % 2) == 0
				cell.set_pixel(x, y, Color(0.96, 0.78, 0.12) if on else Color(0.06, 0.07, 0.10))
	var gold: Color = Color(1.0, 0.82, 0.22)
	if kind == "medkit":
		var rd: Color = Color(0.86, 0.14, 0.18)
		cell.fill_rect(Rect2i(26, 14, 12, 34), rd)
		cell.fill_rect(Rect2i(15, 25, 34, 12), rd)
	elif kind == "shield":
		for y in range(13, 49):
			var hw: float = 16.0 * (1.0 - float(y - 13) / 40.0)
			for x in range(int(32.0 - hw), int(32.0 + hw) + 1):
				var inner: bool = absf(float(x) - 32.0) < hw - 3.0 and y > 16 and y < 45
				cell.set_pixel(x, y, col.darkened(0.25) if inner else col.lightened(0.35))
	elif kind == "ammo":
		for x0 in [17, 28, 39]:
			cell.fill_rect(Rect2i(x0, 28, 8, 18), gold)
			cell.fill_rect(Rect2i(x0, 42, 8, 4), Color(0.80, 0.46, 0.20))
			for y in range(17, 28):
				var hw2: int = int(4.0 * float(y - 17) / 10.0)
				for x in range(x0 + 4 - hw2, x0 + 4 + hw2):
					cell.set_pixel(x, y, gold)
	else:   # siluet senjata
		cell.fill_rect(Rect2i(12, 24, 38, 7), col)
		cell.fill_rect(Rect2i(12, 24, 20, 14), col.darkened(0.15))
		cell.fill_rect(Rect2i(22, 36, 8, 12), col.darkened(0.30))
		cell.fill_rect(Rect2i(46, 21, 6, 4), col.lightened(0.3))
	var atlas: Image = Image.create(cs * 3, cs * 2, false, Image.FORMAT_RGBA8)
	for cy in range(2):
		for cx in range(3):
			atlas.blit_rect(cell, Rect2i(0, 0, cs, cs), Vector2i(cx * cs, cy * cs))
	atlas.generate_mipmaps()
	var tex: ImageTexture = ImageTexture.create_from_image(atlas)
	_loot_tex_cache[kind] = tex
	return tex
