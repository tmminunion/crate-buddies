extends Node3D

const VictoryShowcase = preload("res://scripts/VictoryShowcase.gd")
# Mode SURVIVAL WAVE (Co-op 4 Skuad vs Gelombang Robot & Boss Mega Welder + Sistem Rank Permanen).

const BuddyModel: PackedScene = preload("res://assets/models/buddy.glb")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")
const SurvivalLobby = preload("res://modes/survival/SurvivalLobby.gd")
const UnifiedTouchPad = preload("res://scripts/UnifiedTouchPad.gd")
const QuickCommandBar = preload("res://scripts/QuickCommandBar.gd")
const FLOOR_TEX: Texture2D = preload("res://assets/arenas/survival_floor.png")
const ArenaEvents = preload("res://modes/survival/ArenaEvents.gd")

const MatchStatsScript = preload("res://scripts/MatchStats.gd")
signal exit_requested
signal restart_requested

const ARENA_RADIUS: float = 34.0
const CORE_MAX_HP: float = 400.0
const SAVE_PATH: String = "user://cup_progress.json"

const THEME_COLORS: Dictionary = {
	"island": {"floor": Color(0.24, 0.54, 0.26), "ring": Color(0.20, 0.86, 1.0)},
	"canyon": {"floor": Color(0.68, 0.40, 0.22), "ring": Color(1.0, 0.64, 0.16)},
	"factory": {"floor": Color(0.14, 0.18, 0.26), "ring": Color(0.18, 0.90, 1.0)},
	"arctic": {"floor": Color(0.76, 0.86, 0.94), "ring": Color(0.20, 0.62, 1.0)},
}

var map_id: String = "island"
var difficulty: String = "normal"
var player_color_idx: int = 0
var _sfx_owner: Node = null

var _cam: Camera3D
var _core_node: Node3D
var _core_hp: float = CORE_MAX_HP
var _wave: int = 1
var _score: int = 0
var _wave_intermission: float = 2.0
var _pending_spawns: int = 0
var _spawn_cd: float = 0.0
var _game_over: bool = false

var _allies: Array = []      # {node, pos, yaw, hp, max_hp, is_player, fire_cd, dash_cd, rapid_t}
var _enemies: Array = []     # {node, pos, hp, max_hp, speed, dmg, is_boss, atk_cd}
var _bullets: Array = []     # {node, pos, dir, dmg, life, is_ally}
var _orbs: Array = []        # {node, pos, kind, life}
var _spinners: Array = []    # Gangsing raksasa berputar di arena: {node, spin, pos, vel, hit_cd}
var _drops: Array = []       # Supply Drop parasut: {node, chute, beam, pos, kind, falling, active}
var _drop_cd: float = 1.6
var _events: ArenaEvents = null      # ArenaEvents.gd: lingkaran dinamis, portal, efek
var _rim_node: MeshInstance3D = null
var _floor_col: Color = Color(0.24, 0.54, 0.26)
var _arena_r: float = ARENA_RADIUS
var _streak: int = 0
var _streak_t: float = 0.0
var _wave_mod: String = "normal"
var _crowd_mmi: MultiMeshInstance3D = null
var _crowd_base: Array = []
var _crowd_t: float = 0.0
var _active_idx: int = 0
var _squad_btns: Array = []
var _active_slot: int = 0    # 0 = Plasma Rifle, 1 = Rocket Launcher
var _ammo_slots: Array = [24, 4]
var _gun_plasma: Node3D = null
var _gun_rocket: Node3D = null
var _no_ammo_cd: float = 0.0

# Kontrol sentuh
var _joy_vec: Vector2 = Vector2.ZERO
var _joy_touch_id: int = -1
var _joy_origin: Vector2 = Vector2.ZERO
var _hold_fire: bool = false

# HUD
var _canvas: CanvasLayer
var _wave_lbl: Label
var _enemy_lbl: Label
var _score_lbl: Label
var _core_lbl: Label
var _hp_lbl: Label
var _banner_lbl: Label
var _banner_t: float = 0.0
var _touch_pad: Control
var _cmd_bar: PanelContainer
var _squad_order: String = "follow"
var _end_overlay: Control
var _end_title: Label
var _end_stats: Label

func start_mode(cfg: Dictionary) -> void:
	map_id = String(cfg.get("map", "island"))
	difficulty = String(cfg.get("difficulty", "normal"))
	player_color_idx = int(cfg.get("player_color", 0))
	_sfx_owner = cfg.get("sfx_owner", null)

	_build_arena()
	_build_stadium_surround()
	_spawn_spinners()
	_spawn_squad()
	_events = ArenaEvents.new()
	add_child(_events)
	_events.setup(self, ARENA_RADIUS, _rim_node, _floor_col, CORE_MAX_HP)
	_setup_camera()
	_build_hud()
	_start_wave(1)

func _play_sfx(sfx_name: String, vol: float = 0.0) -> void:
	if _sfx_owner != null and _sfx_owner.has_method("play_sfx"):
		_sfx_owner.play_sfx(sfx_name, vol)

func _show_banner(txt: String) -> void:
	if _banner_lbl != null:
		_banner_lbl.text = txt
		_banner_lbl.visible = true
		_banner_t = 2.6

func _build_arena() -> void:
	var mdef: Dictionary = MapLoader.load_map(map_id)
	var th: Dictionary = {
		"floor": MapLoader.color(mdef["menu"]["ground"], Color(0.24, 0.54, 0.26)),
		"ring": MapLoader.color(mdef["palette"].get("center", [0.20, 0.86, 1.0]), Color(0.20, 0.86, 1.0)),
	}
	_floor_col = th["floor"]
	var floor_mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = ARENA_RADIUS + 2.0
	cyl.bottom_radius = ARENA_RADIUS + 4.0
	cyl.height = 1.0
	cyl.radial_segments = 48
	floor_mi.mesh = cyl
	floor_mi.position = Vector3(0, -0.5, 0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.11, 0.15, 0.22)
	fmat.roughness = 0.72
	floor_mi.material_override = fmat
	add_child(floor_mi)

	# Lapisan lantai tekstur modern hexagonal tech-grid gelap (kontras tajam terhadap armor putih & efek)
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = ARENA_RADIUS + 1.6
	dm.bottom_radius = ARENA_RADIUS + 1.6
	dm.height = 0.04
	dm.radial_segments = 64
	disc.mesh = dm
	disc.position = Vector3(0, 0.01, 0)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_texture = FLOOR_TEX
	dmat.albedo_color = Color(0.82, 0.88, 0.96).lerp(th["floor"], 0.52)
	dmat.roughness = 0.48
	dmat.metallic = 0.28
	dmat.uv1_triplanar = true
	dmat.uv1_world_triplanar = true
	var uv_s: float = 1.0 / 22.0
	dmat.uv1_scale = Vector3(uv_s, uv_s, uv_s)
	disc.material_override = dmat
	add_child(disc)

	# Cincin perimeter bercahaya
	var rim := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = ARENA_RADIUS - 0.35
	tor.outer_radius = ARENA_RADIUS + 0.35
	tor.rings = 56
	rim.mesh = tor
	rim.position = Vector3(0, 0.25, 0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = th["ring"]
	rmat.emission_enabled = true
	rmat.emission = th["ring"]
	rmat.emission_energy_multiplier = 1.4
	rim.material_override = rmat
	add_child(rim)
	_rim_node = rim

	# Inti Piala (Cup Core) di tengah arena
	_core_node = Node3D.new()
	add_child(_core_node)
	var ped := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 2.0
	pm.bottom_radius = 2.4
	pm.height = 0.7
	ped.mesh = pm
	ped.position = Vector3(0, 0.35, 0)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.14, 0.18, 0.28)
	ped.material_override = pmat
	_core_node.add_child(ped)

	var crystal := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.6, 2.2, 1.6)
	crystal.mesh = cm
	crystal.position = Vector3(0, 2.2, 0)
	crystal.rotation_degrees = Vector3(18, 45, 18)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(1.0, 0.82, 0.16)
	cmat.emission_enabled = true
	cmat.emission = Color(1.0, 0.72, 0.12)
	cmat.emission_energy_multiplier = 1.6
	crystal.material_override = cmat
	_core_node.add_child(crystal)

	# Portal spawn musuh dibangun oleh ArenaEvents.gd (hidup & ikut radius arena)
	_build_map_atmosphere(mdef, th)


func _build_map_atmosphere(mdef: Dictionary, th: Dictionary) -> void:
	var env_d: Dictionary = mdef.get("environment", {})
	var sky_top: Color = MapLoader.color(env_d.get("sky_top", [0.12, 0.24, 0.48]))
	var sky_hor: Color = MapLoader.color(env_d.get("sky_hor", [0.45, 0.68, 0.88]))
	var fog_c: Color = MapLoader.color(env_d.get("fog_col", [0.45, 0.65, 0.85]))

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = sky_top
	sky_mat.sky_horizon_color = sky_hor
	sky_mat.ground_bottom_color = sky_top.darkened(0.55)
	sky_mat.ground_horizon_color = sky_hor.darkened(0.25)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.65
	env.fog_enabled = true
	env.fog_light_color = fog_c
	env.fog_density = 0.0045
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = MapLoader.color(env_d.get("sun_col", [1.0, 0.94, 0.84]))
	sun.light_energy = float(env_d.get("sun_energy", 0.9))
	sun.rotation_degrees = Vector3(-52, 36, 0)
	sun.shadow_enabled = true
	add_child(sun)

	# Lantai dasar laut/gurun/kota/es di bawah platform agar 4 peta terasa beda total
	var outer := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(360, 360)
	outer.mesh = pm
	outer.position = Vector3(0, -1.2, 0)
	var omat := StandardMaterial3D.new()
	omat.albedo_color = MapLoader.color(mdef["palette"].get("water", mdef["menu"]["ground"]), th["floor"]).darkened(0.18)
	omat.roughness = 0.78
	outer.material_override = omat
	add_child(outer)

	# 4 Pilar energi bertema peta di dalam arena
	var pil_mat := StandardMaterial3D.new()
	pil_mat.albedo_color = th["floor"].darkened(0.35)
	pil_mat.metallic = 0.45
	var neon_mat := StandardMaterial3D.new()
	neon_mat.albedo_color = th["ring"]
	neon_mat.emission_enabled = true
	neon_mat.emission = th["ring"]
	neon_mat.emission_energy_multiplier = 1.8
	for k in range(4):
		var a: float = float(k) * (TAU * 0.25) + PI * 0.25
		var px: float = cos(a) * 14.5
		var pz: float = sin(a) * 14.5
		var pnode := Node3D.new()
		pnode.position = Vector3(px, 0.0, pz)
		add_child(pnode)
		var col_m := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = 0.75; cm.bottom_radius = 0.95; cm.height = 3.2; cm.radial_segments = 8
		col_m.mesh = cm; col_m.position = Vector3(0, 1.6, 0); col_m.material_override = pil_mat
		pnode.add_child(col_m)
		var cap := MeshInstance3D.new()
		var tm := TorusMesh.new(); tm.inner_radius = 0.72; tm.outer_radius = 0.94; tm.rings = 16
		cap.mesh = tm; cap.position = Vector3(0, 3.15, 0); cap.material_override = neon_mat
		pnode.add_child(cap)

	# 16 Landmark dekorasi khas tiap peta di sekeliling luar cincin arena
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(map_id) + 912
	for i in range(16):
		var ang: float = float(i) / 16.0 * TAU + rng.randf_range(-0.12, 0.12)
		var rad: float = ARENA_RADIUS + rng.randf_range(7.0, 22.0)
		var lx: float = cos(ang) * rad
		var lz: float = sin(ang) * rad
		var sc: float = rng.randf_range(0.9, 1.7)
		if map_id == "canyon":
			var mesa := MeshInstance3D.new()
			var bm := CylinderMesh.new(); bm.top_radius = 2.4 * sc; bm.bottom_radius = 4.2 * sc; bm.height = 7.5 * sc; bm.radial_segments = 7
			mesa.mesh = bm; mesa.position = Vector3(lx, 2.2 * sc, lz)
			var mm := StandardMaterial3D.new(); mm.albedo_color = Color(0.76, 0.42, 0.24)
			mesa.material_override = mm; add_child(mesa)
		elif map_id == "factory":
			var bldg := MeshInstance3D.new()
			var bm := BoxMesh.new(); bm.size = Vector3(4.5 * sc, 9.0 * sc, 4.5 * sc)
			bldg.mesh = bm; bldg.position = Vector3(lx, 3.2 * sc, lz)
			var bm_mat := StandardMaterial3D.new(); bm_mat.albedo_color = Color(0.14, 0.18, 0.26); bm_mat.metallic = 0.6
			bldg.material_override = bm_mat; add_child(bldg)
			var strip := MeshInstance3D.new()
			var sm2 := BoxMesh.new(); sm2.size = Vector3(4.7 * sc, 0.45, 4.7 * sc)
			strip.mesh = sm2; strip.position = Vector3(lx, 7.2 * sc, lz); strip.material_override = neon_mat
			add_child(strip)
		elif map_id == "arctic":
			var ice := MeshInstance3D.new()
			var im := CylinderMesh.new(); im.top_radius = 0.15; im.bottom_radius = 2.6 * sc; im.height = 8.5 * sc; im.radial_segments = 6
			ice.mesh = im; ice.position = Vector3(lx, 2.8 * sc, lz)
			var imat := StandardMaterial3D.new(); imat.albedo_color = Color(0.76, 0.92, 1.0); imat.emission_enabled = true; imat.emission = Color(0.24, 0.72, 1.0); imat.emission_energy_multiplier = 0.45
			ice.material_override = imat; add_child(ice)
		else:
			var trunk := MeshInstance3D.new()
			var tm2 := CylinderMesh.new(); tm2.top_radius = 0.35 * sc; tm2.bottom_radius = 0.55 * sc; tm2.height = 4.2 * sc; tm2.radial_segments = 6
			trunk.mesh = tm2; trunk.position = Vector3(lx, 1.0 * sc, lz)
			var tr_m := StandardMaterial3D.new(); tr_m.albedo_color = Color(0.45, 0.28, 0.14)
			trunk.material_override = tr_m; add_child(trunk)
			var leaf := MeshInstance3D.new()
			var lm := SphereMesh.new(); lm.radius = 2.2 * sc; lm.height = 3.0 * sc; lm.radial_segments = 7
			leaf.mesh = lm; leaf.position = Vector3(lx, 3.6 * sc, lz)
			var lf_m := StandardMaterial3D.new(); lf_m.albedo_color = Color(0.16, 0.62, 0.26)
			leaf.material_override = lf_m; add_child(leaf)

func _spawn_squad() -> void:
	_allies.clear()
	var pal: Dictionary = TeamColors.palette(player_color_idx)
	var offsets: Array = [Vector3(0, 0, 5.5), Vector3(-5.0, 0, 3.0), Vector3(5.0, 0, 3.0), Vector3(0, 0, -5.5)]
	for i in range(4):
		var root := Node3D.new()
		root.position = offsets[i]
		add_child(root)
		if BuddyModel != null:
			var b := BuddyModel.instantiate()
			b.rotation.y = PI
			_apply_team_mats(b, pal["main"], pal["plate"], pal["glow"])
			root.add_child(b)
		if i == 0:
			var ring := MeshInstance3D.new()
			var rt := TorusMesh.new()
			rt.inner_radius = 0.9
			rt.outer_radius = 1.08
			ring.mesh = rt
			ring.position = Vector3(0, 0.1, 0)
			var rm := StandardMaterial3D.new()
			rm.albedo_color = Color(1.0, 0.86, 0.16)
			rm.emission_enabled = true
			rm.emission = Color(1.0, 0.82, 0.14)
			rm.emission_energy_multiplier = 1.4
			ring.material_override = rm
			root.add_child(ring)
			_attach_player_weapons(root)
		_allies.append({
			"node": root,
			"pos": offsets[i],
			"yaw": 0.0,
			"hp": 220.0,
			"max_hp": 220.0,
			"is_player": (i == 0),
			"fire_cd": 0.0,
			"dash_cd": 0.0,
			"rapid_t": 0.0,
		})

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

func _build_stadium_surround() -> void:
	var wall_mat := _mat_monster(Color(0.10, 0.14, 0.24), Color(0, 0, 0), 0.0, 0.72, 0.30)
	var tier_mat := _mat_monster(Color(0.14, 0.20, 0.34), Color(0, 0, 0), 0.0, 0.78, 0.20)
	var neon_cyan := _mat_monster(Color(0.18, 0.88, 1.0), Color(0.18, 0.88, 1.0), 1.8, 0.2, 0.1)
	var neon_gold := _mat_monster(Color(1.0, 0.80, 0.16), Color(1.0, 0.76, 0.12), 1.6, 0.2, 0.1)
	var mast_mat := _mat_monster(Color(0.24, 0.28, 0.38), Color(0, 0, 0), 0.0, 0.5, 0.6)
	var lamp_mat := _mat_monster(Color(1.0, 0.98, 0.90), Color(1.0, 0.96, 0.84), 2.8, 0.1, 0.0)

	for t_idx in range(3):
		var r_in: float = ARENA_RADIUS + 2.8 + float(t_idx) * 3.8
		var h_tier: float = 2.6 + float(t_idx) * 2.4
		var segs: int = 24
		for i in range(segs):
			var a: float = (float(i) / float(segs)) * TAU
			var seg_w: float = (TAU * r_in / float(segs)) * 1.06
			var blk := BoxMesh.new()
			blk.size = Vector3(seg_w, h_tier, 3.6)
			var pos := Vector3(cos(a) * (r_in + 1.8), h_tier * 0.5 - 0.5, sin(a) * (r_in + 1.8))
			_add_part(self, blk, pos, tier_mat if t_idx % 2 == 0 else wall_mat, Vector3(0, -a + PI * 0.5, 0))
		var led := TorusMesh.new()
		led.inner_radius = r_in - 0.15
		led.outer_radius = r_in + 0.15
		led.rings = 48
		_add_part(self, led, Vector3(0, h_tier - 0.45, 0), neon_cyan if t_idx % 2 == 0 else neon_gold)

	var mast_m := CylinderMesh.new()
	mast_m.top_radius = 0.45; mast_m.bottom_radius = 0.72; mast_m.height = 20.0; mast_m.radial_segments = 8
	var head_m := BoxMesh.new()
	head_m.size = Vector3(4.2, 1.8, 1.2)
	for i in range(6):
		var a: float = float(i) / 6.0 * TAU + 0.25
		var r_m: float = ARENA_RADIUS + 14.5
		var mx: float = cos(a) * r_m
		var mz: float = sin(a) * r_m
		_add_part(self, mast_m, Vector3(mx, 10.0, mz), mast_mat)
		_add_part(self, head_m, Vector3(mx, 20.4, mz), lamp_mat, Vector3(0.35, -a + PI * 0.5, 0))

	_crowd_base.clear()
	var fan_mesh := CapsuleMesh.new()
	fan_mesh.radius = 0.36; fan_mesh.height = 1.25; fan_mesh.radial_segments = 6; fan_mesh.rings = 2
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = fan_mesh
	var palette: Array = [
		Color(0.22, 0.86, 1.0), Color(1.0, 0.78, 0.16), Color(0.96, 0.28, 0.36),
		Color(0.22, 0.90, 0.48), Color(0.76, 0.36, 1.0), Color(0.98, 0.98, 1.0),
	]
	mm.instance_count = 240
	var f_idx: int = 0
	for tier in range(3):
		var rf: float = ARENA_RADIUS + 4.4 + float(tier) * 3.8
		var yf: float = 2.6 + float(tier) * 2.4
		for k in range(80):
			var a: float = (float(k) / 80.0) * TAU + float(tier) * 0.04
			var fp := Vector3(cos(a) * rf, yf, sin(a) * rf)
			var fyaw: float = atan2(-fp.x, -fp.z)
			mm.set_instance_transform(f_idx, Transform3D(Basis(Vector3.UP, fyaw), fp))
			mm.set_instance_color(f_idx, palette[(k + tier * 2) % palette.size()])
			_crowd_base.append({"pos": fp, "yaw": fyaw, "phase": randf() * TAU})
			f_idx += 1
	_crowd_mmi = MultiMeshInstance3D.new()
	_crowd_mmi.multimesh = mm
	var cmat := StandardMaterial3D.new()
	cmat.vertex_color_use_as_albedo = true
	cmat.roughness = 0.6
	_crowd_mmi.material_override = cmat
	add_child(_crowd_mmi)

func _spawn_spinners() -> void:
	_spinners.clear()
	var specs: Array = [
		{"pos": Vector3(14.0, 0.0, 10.0),  "vel": Vector3(-7.8, 0.0, 5.4),  "col": Color(0.18, 0.90, 1.0)},
		{"pos": Vector3(-15.0, 0.0, -11.0), "vel": Vector3(6.8, 0.0, -6.5), "col": Color(1.0, 0.46, 0.14)},
	]
	for sp in specs:
		var root := Node3D.new()
		root.position = sp["pos"]
		add_child(root)
		var spin_node := Node3D.new()
		root.add_child(spin_node)
		var metal := _mat_monster(Color(0.22, 0.26, 0.34), Color(0, 0, 0), 0.0, 0.25, 0.85)
		var glow := _mat_monster(sp["col"], sp["col"], 2.2, 0.2, 0.2)
		var tip := CylinderMesh.new()
		tip.top_radius = 1.45; tip.bottom_radius = 0.05; tip.height = 0.95; tip.radial_segments = 14
		_add_part(spin_node, tip, Vector3(0, 0.50, 0), metal)
		var disc := CylinderMesh.new()
		disc.top_radius = 1.85; disc.bottom_radius = 1.75; disc.height = 0.26; disc.radial_segments = 16
		_add_part(spin_node, disc, Vector3(0, 1.05, 0), glow)
		var blade := BoxMesh.new(); blade.size = Vector3(3.9, 0.16, 0.36)
		_add_part(spin_node, blade, Vector3(0, 1.08, 0), metal)
		_add_part(spin_node, blade, Vector3(0, 1.08, 0), metal, Vector3(0, PI * 0.5, 0))
		var cap := CylinderMesh.new()
		cap.top_radius = 0.55; cap.bottom_radius = 0.95; cap.height = 0.48; cap.radial_segments = 10
		_add_part(spin_node, cap, Vector3(0, 1.40, 0), metal)
		_spinners.append({"node": root, "spin": spin_node, "pos": sp["pos"], "vel": sp["vel"], "hit_cd": 0.0})

func _attach_player_weapons(root: Node3D) -> void:
	var gun_dark := _mat_monster(Color(0.14, 0.17, 0.24), Color(0, 0, 0), 0.0, 0.35, 0.7)
	var cyan_g := _mat_monster(Color(0.20, 0.94, 1.0), Color(0.20, 0.94, 1.0), 2.2, 0.2, 0.1)
	var gold_g := _mat_monster(Color(1.0, 0.56, 0.14), Color(1.0, 0.50, 0.10), 2.0, 0.25, 0.3)

	_gun_plasma = Node3D.new()
	_gun_plasma.position = Vector3(0.58, 1.05, 0.45)
	var p_body := BoxMesh.new(); p_body.size = Vector3(0.22, 0.26, 1.15)
	_add_part(_gun_plasma, p_body, Vector3(0, 0, 0.25), gun_dark)
	var p_core := BoxMesh.new(); p_core.size = Vector3(0.26, 0.10, 0.75)
	_add_part(_gun_plasma, p_core, Vector3(0, 0.08, 0.35), cyan_g)
	root.add_child(_gun_plasma)

	_gun_rocket = Node3D.new()
	_gun_rocket.position = Vector3(0.62, 1.24, 0.35)
	var r_tube := CylinderMesh.new(); r_tube.top_radius = 0.20; r_tube.bottom_radius = 0.22; r_tube.height = 1.55; r_tube.radial_segments = 10
	_add_part(_gun_rocket, r_tube, Vector3(0, 0, 0.25), gun_dark, Vector3(PI * 0.5, 0, 0))
	var r_tip := CylinderMesh.new(); r_tip.top_radius = 0.24; r_tip.bottom_radius = 0.24; r_tip.height = 0.28; r_tip.radial_segments = 10
	_add_part(_gun_rocket, r_tip, Vector3(0, 0, 0.95), gold_g, Vector3(PI * 0.5, 0, 0))
	root.add_child(_gun_rocket)
	_sync_weapon_mesh()

func _sync_weapon_mesh() -> void:
	var has_cur: bool = int(_ammo_slots[_active_slot]) > 0
	if _gun_plasma != null:
		_gun_plasma.visible = (_active_slot == 0 and has_cur)
	if _gun_rocket != null:
		_gun_rocket.visible = (_active_slot == 1 and has_cur)

var _loot_mats: Dictionary = {}

func _get_loot_crate_mat(kind: String) -> StandardMaterial3D:
	if _loot_mats.has(kind):
		return _loot_mats[kind]
	var sz: int = 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var bg := Color(0.92, 0.96, 0.94) if kind == "health" else (Color(0.08, 0.16, 0.28) if kind == "plasma" else Color(0.24, 0.20, 0.14))
	var border := Color(0.12, 0.68, 0.34) if kind == "health" else (Color(0.16, 0.88, 1.0) if kind == "plasma" else Color(0.96, 0.56, 0.12))
	var acc := Color(0.92, 0.16, 0.22) if kind == "health" else (Color(0.32, 0.96, 1.0) if kind == "plasma" else Color(1.0, 0.82, 0.16))
	img.fill(bg)
	for y in range(sz):
		for x in range(sz):
			# Bingkai baja tebal + sudut baut
			if x < 6 or x >= sz - 6 or y < 6 or y >= sz - 6:
				img.set_pixel(x, y, border)
			elif x < 9 or x >= sz - 9 or y < 9 or y >= sz - 9:
				img.set_pixel(x, y, Color(0.06, 0.08, 0.12))
			elif kind == "health":
				# Palang medis tebal di tengah peti
				if (absi(x - 32) <= 6 and absi(y - 32) <= 18) or (absi(y - 32) <= 6 and absi(x - 32) <= 18):
					img.set_pixel(x, y, acc)
			elif kind == "plasma":
				# Pola energi cyan futuristik (garis petir & kotak inti)
				if absi((x - 32) + (y - 32)) <= 3 or absi((x - 32) - (y - 32)) <= 3:
					img.set_pixel(x, y, acc)
				elif absi(x - 32) <= 8 and absi(y - 32) <= 8:
					img.set_pixel(x, y, Color(0.88, 1.0, 1.0))
			else:
				# Pola hazard diagonal oranye-hitam untuk peti Rocket
				if ((x + y) / 8) % 2 == 0 and (y < 20 or y > 44):
					img.set_pixel(x, y, acc)
				elif absi(x - 32) <= 14 and absi(y - 32) <= 5:
					img.set_pixel(x, y, acc)
				elif absi(x - 32) <= 6 and absi(y - 32) <= 12:
					img.set_pixel(x, y, Color(1.0, 0.36, 0.10))
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.42
	mat.metallic = 0.22
	mat.emission_enabled = true
	mat.emission = border
	mat.emission_energy_multiplier = 0.38
	_loot_mats[kind] = mat
	return mat

func _spawn_parachute_drop() -> void:
	var kinds: Array = ["plasma", "rocket", "health"]
	for i in range(2):
		var ang: float = randf() * TAU
		var rad: float = randf_range(7.0, _arena_r - 6.0)
		var kind: String = String(kinds[randi() % kinds.size()]) if i == 1 else ("plasma" if randf() < 0.58 else "rocket")
		var start_pos := Vector3(cos(ang) * rad, 34.0, sin(ang) * rad)
		var col: Color = Color(0.18, 0.96, 0.46) if kind == "health" else (Color(0.20, 0.92, 1.0) if kind == "plasma" else Color(1.0, 0.56, 0.14))
		var node := Node3D.new()
		node.position = start_pos
		# Kotak loot bertekstur unik tanpa garis laser vertikal ke atas
		var bm := BoxMesh.new(); bm.size = Vector3(1.55, 1.25, 1.55)
		_add_part(node, bm, Vector3(0, 0.15, 0), _get_loot_crate_mat(kind))
		var lbl := Label3D.new()
		lbl.text = "HEALTH +110" if kind == "health" else ("PLASMA +28" if kind == "plasma" else "ROCKET +6")
		lbl.position = Vector3(0, 1.45, 0)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 34; lbl.outline_size = 6; lbl.modulate = col
		node.add_child(lbl)

		var chute := Node3D.new()
		chute.position = Vector3(0, 2.7, 0)
		var sph := SphereMesh.new(); sph.radius = 1.9; sph.height = 1.6; sph.is_hemisphere = true
		_add_part(chute, sph, Vector3.ZERO, _mat_monster(col, col, 0.45, 0.4, 0.1))
		node.add_child(chute)

		add_child(node)
		_drops.append({"node": node, "chute": chute, "pos": start_pos, "kind": kind, "falling": true, "active": true})
	_show_banner("LOADOUT PARASUT TURUN! AMBIL PETI SENJATA & HEALTH!")
	_play_sfx("build", 0.5)

func _setup_camera() -> void:
	_cam = Camera3D.new()
	_cam.fov = 46.0
	_cam.far = 350.0
	add_child(_cam)
	_cam.current = true
	_cam.position = Vector3(0, 22.0, 24.0)
	_cam.look_at(Vector3.ZERO, Vector3.UP)

func _start_wave(w: int) -> void:
	_wave = w
	var diff_mult: float = 0.85 if difficulty == "easy" else (1.25 if difficulty == "hard" else 1.0)
	_pending_spawns = int(roundf((5 + w * 2) * diff_mult))
	_spawn_cd = 0.5
	# Pulihkan skuad sedikit tiap pergantian wave
	for a in _allies:
		if float(a["hp"]) > 0.0:
			a["hp"] = minf(float(a["max_hp"]), float(a["hp"]) + 65.0)
	_wave_mod = "normal"
	if w >= 3 and w % 3 != 0:
		var mods: Array = ["horde", "armored", "ghost", "normal"]
		_wave_mod = String(mods[randi() % mods.size()])
	if _wave_mod == "horde":
		_pending_spawns = int(roundf(float(_pending_spawns) * 1.4))
	elif _wave_mod == "armored":
		_pending_spawns = int(roundf(float(_pending_spawns) * 0.8))
	var pat_name: String = ""
	if _events != null:
		pat_name = String(_events.on_wave(w, w % 3 == 0))
	var mod_txt: String = ""
	if _wave_mod == "horde":
		mod_txt = " · GERUDUK STALKER!"
	elif _wave_mod == "armored":
		mod_txt = " · BRUTE BERLAPIS BAJA!"
	elif _wave_mod == "ghost":
		mod_txt = " · PASUKAN PHANTOM!"
	if w % 3 == 0:
		_spawn_enemy(true)
		_show_banner("WAVE %d — BOSS MEGA WELDER! · %s" % [w, pat_name])
		_play_sfx("explosion", 0.5)
	else:
		_show_banner("WAVE %d · %s%s" % [w, pat_name, mod_txt])
		_play_sfx("build", 0.5)

func _mat_monster(col: Color, emit: Color = Color(0, 0, 0), emit_e: float = 0.0, rough: float = 0.45, metal: float = 0.35) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_e
	return m

func _add_part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _build_monster_visual(root: Node3D, kind: String) -> Dictionary:
	var vis := Node3D.new()
	root.add_child(vis)
	var spin_ring: Node3D = null
	var hp_fill: MeshInstance3D = null

	var dark_armor := _mat_monster(Color(0.09, 0.09, 0.12), Color(0, 0, 0), 0.0, 0.38, 0.55)
	var bone_mat := _mat_monster(Color(0.84, 0.80, 0.72), Color(0, 0, 0), 0.0, 0.60, 0.10)

	if kind == "boss":
		# BOSS DREAD OVERLORD: raksasa bertanduk 4, mata merah menyala, tungku lava dada, cakar plasma & aura api!
		var sc: float = 1.65
		var lava := _mat_monster(Color(1.0, 0.24, 0.08), Color(1.0, 0.30, 0.06), 2.4, 0.2, 0.1)
		var crimson := _mat_monster(Color(0.32, 0.05, 0.08), Color(0.65, 0.08, 0.12), 0.45, 0.35, 0.6)
		var torso := BoxMesh.new(); torso.size = Vector3(1.5 * sc, 1.55 * sc, 1.15 * sc)
		_add_part(vis, torso, Vector3(0, 1.45 * sc, 0), dark_armor)
		var core := SphereMesh.new(); core.radius = 0.44 * sc; core.height = 0.88 * sc
		_add_part(vis, core, Vector3(0, 1.45 * sc, 0.52 * sc), lava)
		# Kepala tengkorak iblis + 4 tanduk melengkung tajam
		var head := BoxMesh.new(); head.size = Vector3(0.95 * sc, 0.82 * sc, 0.90 * sc)
		_add_part(vis, head, Vector3(0, 2.52 * sc, 0.08 * sc), crimson)
		var visor := BoxMesh.new(); visor.size = Vector3(0.76 * sc, 0.18 * sc, 0.14 * sc)
		_add_part(vis, visor, Vector3(0, 2.58 * sc, 0.50 * sc), lava)
		var horn := CylinderMesh.new(); horn.top_radius = 0.02; horn.bottom_radius = 0.16 * sc; horn.height = 0.95 * sc; horn.radial_segments = 7
		for sx in [-1.0, 1.0]:
			_add_part(vis, horn, Vector3(sx * 0.52 * sc, 3.05 * sc, 0.12 * sc), bone_mat, Vector3(0.35, 0.0, -sx * 0.55))
			_add_part(vis, horn, Vector3(sx * 0.34 * sc, 2.98 * sc, -0.22 * sc), lava, Vector3(-0.30, 0.0, -sx * 0.30))
			# Bahu berduri + lengan cakar plasma
			var sh := BoxMesh.new(); sh.size = Vector3(0.72 * sc, 0.65 * sc, 0.85 * sc)
			_add_part(vis, sh, Vector3(sx * 1.05 * sc, 2.02 * sc, 0), crimson)
			_add_part(vis, horn, Vector3(sx * 1.18 * sc, 2.52 * sc, 0), bone_mat, Vector3(0, 0, -sx * 0.45))
			var arm := BoxMesh.new(); arm.size = Vector3(0.45 * sc, 1.35 * sc, 0.48 * sc)
			_add_part(vis, arm, Vector3(sx * 1.12 * sc, 1.15 * sc, 0.22 * sc), dark_armor, Vector3(-0.35, 0, 0))
			var claw := CylinderMesh.new(); claw.top_radius = 0.02; claw.bottom_radius = 0.14 * sc; claw.height = 0.72 * sc; claw.radial_segments = 6
			_add_part(vis, claw, Vector3(sx * 1.12 * sc, 0.52 * sc, 0.58 * sc), lava, Vector3(1.1, 0, 0))
			var leg := BoxMesh.new(); leg.size = Vector3(0.50 * sc, 0.85 * sc, 0.58 * sc)
			_add_part(vis, leg, Vector3(sx * 0.45 * sc, 0.42 * sc, 0), dark_armor)
		# Cincin aura api berputar di tanah
		var aura := TorusMesh.new(); aura.inner_radius = 1.65 * sc; aura.outer_radius = 1.95 * sc; aura.rings = 24
		spin_ring = _add_part(root, aura, Vector3(0, 0.14, 0), lava)
		# Label & HP bar 3D Boss
		var lbl := Label3D.new()
		lbl.text = "☠ BOSS DREAD OVERLORD ☠"
		lbl.position = Vector3(0, 3.85 * sc, 0)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 44
		lbl.outline_size = 8
		lbl.modulate = Color(1.0, 0.32, 0.18)
		root.add_child(lbl)
		var bar_bg := BoxMesh.new(); bar_bg.size = Vector3(3.4, 0.24, 0.08)
		_add_part(root, bar_bg, Vector3(0, 3.45 * sc, 0), dark_armor)
		var bar_fg := BoxMesh.new(); bar_fg.size = Vector3(3.32, 0.18, 0.11)
		hp_fill = _add_part(root, bar_fg, Vector3(0, 3.45 * sc, 0), lava)
	elif kind == "stalker":
		# SHADOW STALKER: laba-laba siber hitam berkaki 4, 3 mata merah neon, taring energi & duri punggung!
		var red_glow := _mat_monster(Color(1.0, 0.12, 0.22), Color(1.0, 0.10, 0.20), 2.5, 0.2, 0.1)
		var body := SphereMesh.new(); body.radius = 0.62; body.height = 0.85; body.radial_segments = 10; body.rings = 6
		_add_part(vis, body, Vector3(0, 0.72, 0), dark_armor)
		var eye := SphereMesh.new(); eye.radius = 0.13; eye.height = 0.26
		_add_part(vis, eye, Vector3(0, 0.88, 0.56), red_glow)
		_add_part(vis, eye, Vector3(-0.24, 0.78, 0.52), red_glow)
		_add_part(vis, eye, Vector3(0.24, 0.78, 0.52), red_glow)
		var fang := CylinderMesh.new(); fang.top_radius = 0.015; fang.bottom_radius = 0.09; fang.height = 0.48; fang.radial_segments = 6
		var leg_m := CylinderMesh.new(); leg_m.top_radius = 0.05; leg_m.bottom_radius = 0.09; leg_m.height = 0.98; leg_m.radial_segments = 6
		for sx in [-1.0, 1.0]:
			_add_part(vis, fang, Vector3(sx * 0.22, 0.54, 0.64), red_glow, Vector3(1.35, 0, -sx * 0.2))
			_add_part(vis, leg_m, Vector3(sx * 0.68, 0.46, 0.36), dark_armor, Vector3(0.25, 0, -sx * 0.65))
			_add_part(vis, leg_m, Vector3(sx * 0.72, 0.46, -0.34), dark_armor, Vector3(-0.25, 0, -sx * 0.65))
		for bz in [-0.25, 0.05, 0.30]:
			_add_part(vis, fang, Vector3(0, 1.24, bz), red_glow, Vector3(-0.35, 0, 0))
	elif kind == "phantom":
		# WRAITH PHANTOM: tengkorak melayang ungu gelap, mata hijau beracun, rahang bergerigi & cincin spektral!
		var toxic := _mat_monster(Color(0.28, 1.0, 0.32), Color(0.22, 1.0, 0.30), 2.4, 0.2, 0.1)
		var cloak_m := _mat_monster(Color(0.16, 0.06, 0.28), Color(0.36, 0.10, 0.62), 0.55, 0.5, 0.2)
		var robe := CylinderMesh.new(); robe.top_radius = 0.46; robe.bottom_radius = 0.10; robe.height = 1.35; robe.radial_segments = 8
		_add_part(vis, robe, Vector3(0, 1.05, 0), cloak_m)
		var skull := SphereMesh.new(); skull.radius = 0.48; skull.height = 0.92; skull.radial_segments = 10; skull.rings = 6
		_add_part(vis, skull, Vector3(0, 1.88, 0.05), bone_mat)
		var eye := SphereMesh.new(); eye.radius = 0.12; eye.height = 0.22
		for sx in [-0.18, 0.18]:
			_add_part(vis, eye, Vector3(sx, 1.94, 0.42), toxic)
		var halo := TorusMesh.new(); halo.inner_radius = 0.72; halo.outer_radius = 0.84; halo.rings = 20
		spin_ring = _add_part(vis, halo, Vector3(0, 1.55, 0), toxic, Vector3(0.45, 0, 0.25))
	else:
		# IRON BRUTE: monster lapis baja bertanduk iblis, bahu berduri & tinju magma menyala!
		var magma := _mat_monster(Color(1.0, 0.48, 0.08), Color(1.0, 0.44, 0.06), 2.1, 0.25, 0.15)
		var iron := _mat_monster(Color(0.20, 0.18, 0.24), Color(0.45, 0.12, 0.10), 0.25, 0.42, 0.65)
		var torso := BoxMesh.new(); torso.size = Vector3(1.18, 1.15, 0.88)
		_add_part(vis, torso, Vector3(0, 1.12, 0), iron)
		var head := BoxMesh.new(); head.size = Vector3(0.72, 0.64, 0.68)
		_add_part(vis, head, Vector3(0, 1.96, 0.06), dark_armor)
		var slit := BoxMesh.new(); slit.size = Vector3(0.56, 0.14, 0.12)
		_add_part(vis, slit, Vector3(0, 2.00, 0.38), magma)
		var horn := CylinderMesh.new(); horn.top_radius = 0.02; horn.bottom_radius = 0.11; horn.height = 0.62; horn.radial_segments = 6
		for sx in [-1.0, 1.0]:
			_add_part(vis, horn, Vector3(sx * 0.38, 2.38, 0.06), bone_mat, Vector3(0.25, 0, -sx * 0.55))
			var arm := BoxMesh.new(); arm.size = Vector3(0.36, 0.98, 0.38)
			_add_part(vis, arm, Vector3(sx * 0.82, 0.98, 0.16), iron, Vector3(-0.3, 0, 0))
			var fist := SphereMesh.new(); fist.radius = 0.24; fist.height = 0.48
			_add_part(vis, fist, Vector3(sx * 0.82, 0.48, 0.36), magma)
			var leg := BoxMesh.new(); leg.size = Vector3(0.38, 0.64, 0.44)
			_add_part(vis, leg, Vector3(sx * 0.32, 0.32, 0), dark_armor)
	return {"vis": vis, "ring": spin_ring, "hp_fill": hp_fill}

func _spawn_enemy(is_boss: bool) -> void:
	var ang: float = randf() * TAU
	var pos := Vector3(cos(ang) * (_arena_r - 2.4), 0.0, sin(ang) * (_arena_r - 2.4))
	if _events != null:
		pos = _events.pick_spawn()
	var root := Node3D.new()
	root.position = pos
	add_child(root)

	var kind: String = "boss"
	if not is_boss:
		kind = _pick_kind()
	var parts: Dictionary = _build_monster_visual(root, kind)

	var diff_m: float = 0.85 if difficulty == "easy" else (1.22 if difficulty == "hard" else 1.0)
	var base_hp: float = 280.0 + float(_wave) * 58.0 if is_boss else (36.0 + float(_wave) * 8.0 if kind == "stalker" else (62.0 + float(_wave) * 14.0 if kind == "brute" else 46.0 + float(_wave) * 10.0))
	var base_spd: float = 4.5 if is_boss else (7.6 if kind == "stalker" else (4.9 if kind == "brute" else 6.1))
	var hp: float = base_hp * diff_m
	if not is_boss:
		if _wave_mod == "armored":
			hp *= 1.3
		elif _wave_mod == "horde":
			hp *= 0.8
	_enemies.append({
		"node": root,
		"vis": parts["vis"],
		"ring": parts["ring"],
		"hp_fill": parts["hp_fill"],
		"kind": kind,
		"anim_phase": randf() * TAU,
		"pos": pos,
		"hp": hp,
		"max_hp": hp,
		"speed": base_spd * (1.0 + float(_wave) * 0.025),
		"dmg": (24.0 if is_boss else (14.0 if kind == "brute" else 10.0)) * diff_m,
		"is_boss": is_boss,
		"atk_cd": 0.0,
	})

# jenis musuh dipilih menurut modifikator wave
func _pick_kind() -> String:
	var r: float = randf()
	if _wave_mod == "horde":
		return "stalker" if r < 0.72 else ("phantom" if r < 0.88 else "brute")
	elif _wave_mod == "armored":
		return "brute" if r < 0.65 else ("stalker" if r < 0.85 else "phantom")
	elif _wave_mod == "ghost":
		return "phantom" if r < 0.65 else ("stalker" if r < 0.85 else "brute")
	var pool: Array = ["stalker", "brute", "phantom"]
	return String(pool[randi() % pool.size()])

func _spawn_bullet(pos: Vector3, dir: Vector3, dmg: float, is_ally: bool, is_rocket: bool = false) -> void:
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.26 if is_ally else 0.30
	sph.height = sph.radius * 2.0
	mi.mesh = sph
	var mat := StandardMaterial3D.new()
	if is_rocket:
		sph.radius = 0.38
		sph.height = 0.76
	var col: Color = Color(1.0, 0.56, 0.14) if is_rocket else (Color(0.20, 0.94, 1.0) if is_ally else Color(1.0, 0.30, 0.22))
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.0
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	_bullets.append({"node": mi, "pos": pos, "dir": dir.normalized(), "dmg": dmg, "life": 1.6, "is_ally": is_ally, "is_rocket": is_rocket})

func _spawn_orb(pos: Vector3) -> void:
	var kind: String = "heal" if randf() < 0.55 else "rapid"
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.48
	sph.height = 0.96
	mi.mesh = sph
	var mat := StandardMaterial3D.new()
	var col: Color = Color(0.16, 0.95, 0.44) if kind == "heal" else Color(1.0, 0.78, 0.14)
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.6
	mi.material_override = mat
	mi.position = Vector3(pos.x, 0.75, pos.z)
	add_child(mi)
	_orbs.append({"node": mi, "pos": Vector3(pos.x, 0.75, pos.z), "kind": kind, "life": 14.0})

func _process(delta: float) -> void:
	if _banner_t > 0.0:
		_banner_t -= delta
		if _banner_t <= 0.0 and _banner_lbl != null:
			_banner_lbl.visible = false
	_crowd_t += delta
	if _crowd_mmi != null and not _crowd_base.is_empty():
		var mm_c: MultiMesh = _crowd_mmi.multimesh
		for ci in range(_crowd_base.size()):
			var ce: Dictionary = _crowd_base[ci]
			var bp: Vector3 = ce["pos"]
			var bounce: float = absf(sin(_crowd_t * 3.8 + float(ce["phase"]))) * 0.20
			mm_c.set_instance_transform(ci, Transform3D(Basis(Vector3.UP, float(ce["yaw"])), bp + Vector3(0.0, bounce, 0.0)))

	if _events != null:
		_events.tick(delta)
		_arena_r = _events.arena_r
	_streak_t = maxf(0.0, _streak_t - delta)
	if _streak_t <= 0.0:
		_streak = 0

	for sp in _spinners:
		var spos: Vector3 = sp["pos"]
		var svel: Vector3 = sp["vel"]
		sp["hit_cd"] = maxf(0.0, float(sp["hit_cd"]) - delta)
		spos += svel * delta
		var r_sp: float = Vector2(spos.x, spos.z).length()
		if r_sp > _arena_r - 2.2:
			var nrm := Vector3(spos.x / r_sp, 0.0, spos.z / r_sp)
			svel = svel.bounce(nrm)
			spos = nrm * (_arena_r - 2.3)
		elif r_sp < 3.8 and r_sp > 0.01:
			var nrm2 := Vector3(spos.x / r_sp, 0.0, spos.z / r_sp)
			svel = svel.bounce(nrm2)
			spos = nrm2 * 3.9
		sp["pos"] = spos
		sp["vel"] = svel
		(sp["node"] as Node3D).position = spos
		(sp["spin"] as Node3D).rotation.y += delta * 18.0
		if float(sp["hit_cd"]) <= 0.0:
			for e in _enemies:
				if spos.distance_to(e["pos"]) < 2.4:
					e["hp"] = float(e["hp"]) - 28.0
					sp["hit_cd"] = 0.25
					break
			for a in _allies:
				if float(a["hp"]) > 0.0 and spos.distance_to(a["pos"]) < 2.2:
					a["hp"] = maxf(0.0, float(a["hp"]) - 16.0)
					var push_d: Vector3 = ((a["pos"] as Vector3) - spos)
					push_d.y = 0.0
					if push_d.length_squared() > 0.01:
						a["pos"] = (a["pos"] as Vector3) + push_d.normalized() * 3.0
					sp["hit_cd"] = 0.55
					if bool(a["is_player"]):
						_play_sfx("hit", 0.2)
					break

	if _no_ammo_cd > 0.0:
		_no_ammo_cd -= delta
	_drop_cd -= delta
	if _drop_cd <= 0.0:
		_drop_cd = 11.5
		_spawn_parachute_drop()
	for dr in _drops:
		if not bool(dr["active"]):
			continue
		var dp: Vector3 = dr["pos"]
		if bool(dr["falling"]):
			dp.y = maxf(0.65, dp.y - 7.0 * delta)
			dr["pos"] = dp
			(dr["node"] as Node3D).position = dp
			if dp.y <= 0.70:
				dr["falling"] = false
				if dr["chute"] != null and is_instance_valid(dr["chute"]):
					(dr["chute"] as Node3D).visible = false
		else:
			# Semua 4 anggota skuad (Pemain + 3 AI) bisa mengambil peti loot!
			var picker: Dictionary = {}
			for al in _allies:
				if float(al["hp"]) <= 0.0:
					continue
				var ap: Vector3 = al["pos"]
				if Vector2(ap.x - dp.x, ap.z - dp.z).length() < 2.9:
					picker = al
					break
			if not picker.is_empty():
				dr["active"] = false
				(dr["node"] as Node3D).visible = false
				var dk: String = String(dr["kind"])
				if dk == "health":
					for a in _allies:
						if float(a["hp"]) > 0.0:
							a["hp"] = minf(float(a["max_hp"]), float(a["hp"]) + 110.0)
					_show_banner("HEALTH LOADOUT! (+110 HP SKUAD)")
				elif dk == "plasma":
					_ammo_slots[0] = mini(90, int(_ammo_slots[0]) + 28)
					picker["weapon"] = "plasma"
					if bool(picker["is_player"]):
						_active_slot = 0
						_sync_weapon_mesh()
					_show_banner("PLASMA RIFLE +28 PELURU!")
				else:
					_ammo_slots[1] = mini(24, int(_ammo_slots[1]) + 6)
					picker["weapon"] = "rocket"
					if bool(picker["is_player"]):
						_active_slot = 1
						_sync_weapon_mesh()
					_show_banner("ROCKET LAUNCHER +6 ROKET!")
				_play_sfx("build", 0.6)

	if _core_node != null:
		_core_node.rotation.y += delta * 1.1
	if _game_over:
		return

	# Wave spawner
	if _pending_spawns > 0:
		_spawn_cd -= delta
		if _spawn_cd <= 0.0:
			_pending_spawns -= 1
			_spawn_enemy(false)
			_spawn_cd = maxf(0.45, 1.35 - float(_wave) * 0.06)
	elif _enemies.is_empty():
		_wave_intermission -= delta
		if _wave_intermission <= 0.0:
			_wave_intermission = 3.2
			_start_wave(_wave + 1)

	# Update Allies (Player + 3 AI)
	# Jika karakter aktif gugur, otomatis pindah kendali ke rekan AI yang masih hidup!
	if _active_idx < 0 or _active_idx >= _allies.size() or float(_allies[_active_idx]["hp"]) <= 0.0:
		_switch_active_ally(-1)
	var player_entry: Dictionary = _allies[clampi(_active_idx, 0, _allies.size() - 1)]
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

	var alive_allies: int = 0
	for a in _allies:
		if float(a["hp"]) <= 0.0:
			continue
		alive_allies += 1
		a["fire_cd"] = maxf(0.0, float(a["fire_cd"]) - delta)
		a["dash_cd"] = maxf(0.0, float(a["dash_cd"]) - delta)
		a["rapid_t"] = maxf(0.0, float(a["rapid_t"]) - delta)
		var pos: Vector3 = a["pos"]
		var nearest_e: Dictionary = _nearest_enemy(pos)

		if bool(a["is_player"]):
			var v := Vector3(move_in.x, 0.0, move_in.y) * 9.2
			pos += v * delta
			if v.length_squared() > 0.05:
				a["yaw"] = atan2(v.x, v.z)
			elif not nearest_e.is_empty():
				var td: Vector3 = nearest_e["pos"] - pos
				a["yaw"] = atan2(td.x, td.z)
			if ((_touch_pad != null and _touch_pad.is_held("fire")) or Input.is_key_pressed(KEY_SPACE)) and float(a["fire_cd"]) <= 0.0:
				var fdir := Vector3(sin(float(a["yaw"])), 0.0, cos(float(a["yaw"])))
				if not nearest_e.is_empty():
					var td2: Vector3 = nearest_e["pos"] - pos
					td2.y = 0.0
					if td2.length() < 24.0 and td2.length_squared() > 0.01:
						fdir = td2.normalized()
						a["yaw"] = atan2(fdir.x, fdir.z)
				if int(_ammo_slots[_active_slot]) <= 0:
					var alt: int = 1 - _active_slot
					if int(_ammo_slots[alt]) > 0:
						_active_slot = alt
						_sync_weapon_mesh()
				if int(_ammo_slots[_active_slot]) > 0:
					_ammo_slots[_active_slot] = int(_ammo_slots[_active_slot]) - 1
					if _active_slot == 0:
						var dmg: float = 28.0 + float(_wave) * 3.0
						_spawn_bullet(pos + Vector3(0, 1.1, 0) + fdir * 1.2, fdir, dmg, true, false)
						a["fire_cd"] = 0.13 if float(a["rapid_t"]) > 0.0 else 0.22
						_play_sfx("switch", -6.0)
					else:
						var rdmg: float = 78.0 + float(_wave) * 8.0
						_spawn_bullet(pos + Vector3(0, 1.2, 0) + fdir * 1.3, fdir, rdmg, true, true)
						a["fire_cd"] = 0.58 if float(a["rapid_t"]) > 0.0 else 0.72
						_play_sfx("explosion", -4.0)
					_sync_weapon_mesh()
				else:
					a["fire_cd"] = 0.45
					if not nearest_e.is_empty() and pos.distance_to(nearest_e["pos"]) < 3.4:
						nearest_e["hp"] = float(nearest_e["hp"]) - 22.0
						_play_sfx("hit", -2.0)
					elif _no_ammo_cd <= 0.0:
						_no_ammo_cd = 2.0
						_show_banner("PELURU HABIS! KEJAR LOADOUT PARASUT!")
		else:
			# AI Rekan mengikuti perintah taktis: IKUTI / SERANG / FOKUS BOSS / BERTAHAN / MUNDUR
			var tgt_e: Dictionary = nearest_e
			if _squad_order == "boss":
				for en in _enemies:
					if bool(en["is_boss"]):
						tgt_e = en
						break
			var ally_idx: int = _allies.find(a)
			var form_ang: float = float(ally_idx) * 2.094
			# 1. Prioritas ambil peti loot jatuh terdekat (< 26m) agar AI tidak bengong!
			var loot_p := Vector3.ZERO
			var loot_d: float = 26.0
			for dr in _drops:
				if bool(dr["active"]) and not bool(dr["falling"]):
					var d_dr: float = pos.distance_to(dr["pos"])
					if d_dr < loot_d:
						loot_d = d_dr
						loot_p = dr["pos"]
			if loot_p != Vector3.ZERO:
				var to_l: Vector3 = loot_p - pos
				to_l.y = 0.0
				if to_l.length_squared() > 0.04:
					pos += to_l.normalized() * 8.4 * delta
					a["yaw"] = atan2(to_l.x, to_l.z)
			elif _squad_order == "follow" and float(player_entry["hp"]) > 0.0 and not tgt_e.is_empty():
				# Ikuti pemain sambil aktif mendekat ke jarak tembak musuh
				var ep_f: Vector3 = tgt_e["pos"]
				var to_ef: Vector3 = ep_f - pos
				to_ef.y = 0.0
				if to_ef.length() > 14.0:
					pos += to_ef.normalized() * 7.8 * delta
				elif to_ef.length() < 6.5:
					pos -= to_ef.normalized() * 5.8 * delta
			elif _squad_order == "follow" and float(player_entry["hp"]) > 0.0:
				var fp: Vector3 = (player_entry["pos"] as Vector3) + Vector3(cos(form_ang) * 5.0, 0.0, sin(form_ang) * 5.0)
				var to_f: Vector3 = fp - pos
				to_f.y = 0.0
				if to_f.length() > 2.2:
					pos += to_f.normalized() * 7.4 * delta
			elif _squad_order == "defend" and not tgt_e.is_empty():
				var ep_d: Vector3 = tgt_e["pos"]
				var to_ed: Vector3 = ep_d - pos
				to_ed.y = 0.0
				if to_ed.length() > 15.0:
					pos += to_ed.normalized() * 7.2 * delta
			elif _squad_order == "hide":
				if not tgt_e.is_empty():
					var away: Vector3 = pos - (tgt_e["pos"] as Vector3)
					away.y = 0.0
					if away.length() < 15.0 and away.length_squared() > 0.01:
						pos += away.normalized() * 7.0 * delta
			elif not tgt_e.is_empty():
				var ep2: Vector3 = tgt_e["pos"]
				var d2: float = pos.distance_to(ep2)
				var dir2: Vector3 = (ep2 - pos)
				dir2.y = 0.0
				if dir2.length_squared() > 0.01:
					dir2 = dir2.normalized()
					if d2 > 13.0:
						pos += dir2 * 7.0 * delta
					elif d2 < 6.5:
						pos -= dir2 * 5.0 * delta

			if not tgt_e.is_empty():
				var ep: Vector3 = tgt_e["pos"]
				var d_e: float = pos.distance_to(ep)
				var dir_e: Vector3 = ep - pos
				dir_e.y = 0.0
				if dir_e.length_squared() > 0.01:
					dir_e = dir_e.normalized()
					a["yaw"] = atan2(dir_e.x, dir_e.z)
					if float(a["fire_cd"]) <= 0.0 and d_e < 26.0:
						var is_rkt: bool = String(a.get("weapon", "plasma")) == "rocket"
						_spawn_bullet(pos + Vector3(0, 1.1, 0) + dir_e * 1.1, dir_e, (42.0 if is_rkt else 22.0) + float(_wave) * 2.5, true, is_rkt)
						a["fire_cd"] = 0.65 if is_rkt else (0.30 if _squad_order == "boss" else 0.36)
			elif _squad_order != "follow":
				var to_c: Vector3 = Vector3(0, 0, 0) - pos
				to_c.y = 0.0
				if to_c.length() > 8.0:
					pos += to_c.normalized() * 5.5 * delta

		# Batasi dalam arena
		var r2: float = Vector2(pos.x, pos.z).length()
		if r2 > _arena_r - 1.2:
			pos.x = pos.x / r2 * (_arena_r - 1.2)
			pos.z = pos.z / r2 * (_arena_r - 1.2)
		var prev_pos: Vector3 = a["pos"]
		var moved_spd: float = pos.distance_to(prev_pos) / maxf(delta, 0.0001)
		a["pos"] = pos
		var nd: Node3D = a["node"]
		var bob: float = absf(sin(_crowd_t * 14.0 + float(_allies.find(a)))) * 0.14 if moved_spd > 1.5 else 0.0
		nd.position = pos + Vector3(0.0, bob, 0.0)
		nd.rotation.y = float(a["yaw"])

	# Update Enemies
	for e in _enemies:
		var ep: Vector3 = e["pos"]
		e["atk_cd"] = maxf(0.0, float(e["atk_cd"]) - delta)
		# Target terdekat: pemain/rekan dalam jarak 9m atau Inti Piala di (0,0)
		var tgt_pos := Vector3.ZERO
		var tgt_ally: Dictionary = {}
		var best_d: float = 9.5
		for a in _allies:
			if float(a["hp"]) <= 0.0:
				continue
			var d: float = ep.distance_to(a["pos"])
			if d < best_d:
				best_d = d
				tgt_ally = a
				tgt_pos = a["pos"]
		var to_t: Vector3 = tgt_pos - ep
		to_t.y = 0.0
		var dist: float = to_t.length()
		if dist > 2.2:
			ep += to_t.normalized() * float(e["speed"]) * delta
		elif float(e["atk_cd"]) <= 0.0:
			e["atk_cd"] = 1.0
			if not tgt_ally.is_empty():
				tgt_ally["hp"] = maxf(0.0, float(tgt_ally["hp"]) - float(e["dmg"]))
				if float(tgt_ally["hp"]) <= 0.0:
					(tgt_ally["node"] as Node3D).visible = false
			else:
				_core_hp = maxf(0.0, _core_hp - float(e["dmg"]))
		for e2 in _enemies:
			if e2 == e:
				continue
			var op: Vector3 = e2["pos"]
			var sep := Vector3(ep.x - op.x, 0.0, ep.z - op.z)
			var sl: float = sep.length()
			if sl < 1.3 and sl > 0.001:
				ep += sep / sl * (1.3 - sl) * 0.5
		e["pos"] = ep
		var enode: Node3D = e["node"]
		if dist > 0.1:
			enode.rotation.y = atan2(to_t.x, to_t.z)
		var ph: float = float(e.get("anim_phase", 0.0)) + float(Time.get_ticks_msec()) * 0.001
		var vis: Node3D = e.get("vis", null)
		var ek: String = String(e.get("kind", "brute"))
		if vis != null:
			if ek == "phantom":
				vis.position.y = 0.35 + sin(ph * 3.8) * 0.25
				vis.rotation.z = sin(ph * 2.2) * 0.12
			elif ek == "stalker":
				vis.position.y = absf(sin(ph * 11.0)) * 0.14
				vis.rotation.z = sin(ph * 11.0) * 0.10
			elif ek == "boss":
				vis.position.y = absf(sin(ph * 4.5)) * 0.18
				vis.rotation.z = sin(ph * 4.5) * 0.06
			else:
				vis.position.y = absf(sin(ph * 6.5)) * 0.12
				vis.rotation.z = sin(ph * 6.5) * 0.08
		var rng_n: Node3D = e.get("ring", null)
		if rng_n != null:
			rng_n.rotation.y += delta * (2.8 if ek == "phantom" else 1.6)
		var hpf: MeshInstance3D = e.get("hp_fill", null)
		if hpf != null:
			hpf.scale.x = clampf(float(e["hp"]) / maxf(float(e["max_hp"]), 1.0), 0.01, 1.0)
		enode.position = ep
		if dist > 0.1:
			enode.rotation.y = atan2(to_t.x, to_t.z)

	# Update Bullets
	var keep_b: Array = []
	for b in _bullets:
		b["life"] = float(b["life"]) - delta
		var bnode: Node3D = b["node"]
		var hit: bool = false
		if float(b["life"]) > 0.0 and is_instance_valid(bnode):
			var bpos: Vector3 = b["pos"] + (b["dir"] as Vector3) * 34.0 * delta
			b["pos"] = bpos
			bnode.position = bpos
			if bool(b["is_ally"]):
				for e in _enemies:
					var rad: float = 2.0 if bool(e["is_boss"]) else 1.25
					if Vector2(bpos.x - (e["pos"] as Vector3).x, bpos.z - (e["pos"] as Vector3).z).length() < rad:
						e["hp"] = float(e["hp"]) - float(b["dmg"])
						if _events != null:
							_events.popup(e["pos"], "%d" % int(float(b["dmg"])), Color(1.0, 0.95, 0.4))
						if bool(b.get("is_rocket", false)):
							if _events != null:
								_events.burst(bpos, false, Color(1.0, 0.56, 0.14))
							for e2 in _enemies:
								if e2 != e and bpos.distance_to(e2["pos"]) < 4.6:
									e2["hp"] = float(e2["hp"]) - float(b["dmg"]) * 0.60
							_play_sfx("explosion", -3.0)
						hit = true
						break
		if hit or float(b["life"]) <= 0.0:
			if is_instance_valid(bnode):
				bnode.queue_free()
		else:
			keep_b.append(b)
	_bullets = keep_b

	# Prune dead enemies
	var keep_e: Array = []
	for e in _enemies:
		if float(e["hp"]) <= 0.0:
			var is_b: bool = bool(e["is_boss"])
			_score += 250 if is_b else 40
			_streak += 1
			_streak_t = 3.0
			if _streak >= 5 and _streak % 5 == 0:
				_score += _streak * 4
				_show_banner("COMBO x%d! +%d" % [_streak, _streak * 4])
			if _events != null:
				_events.burst(e["pos"], is_b, Color(1.0, 0.55, 0.16) if is_b else Color(1.0, 0.32, 0.28))
			if is_b or randf() < 0.25:
				_spawn_orb(e["pos"])
			if is_instance_valid(e["node"]):
				(e["node"] as Node3D).queue_free()
			_play_sfx("explosion", 0.4 if is_b else -5.0)
		else:
			keep_e.append(e)
	_enemies = keep_e

	# Update Orbs
	var keep_o: Array = []
	for o in _orbs:
		o["life"] = float(o["life"]) - delta
		var onode: Node3D = o["node"]
		var picked: bool = false
		if float(o["life"]) > 0.0 and is_instance_valid(onode):
			onode.rotation.y += delta * 3.0
			if float(player_entry["hp"]) > 0.0 and Vector2((player_entry["pos"] as Vector3).x - (o["pos"] as Vector3).x, (player_entry["pos"] as Vector3).z - (o["pos"] as Vector3).z).length() < 2.1:
				picked = true
				if String(o["kind"]) == "heal":
					player_entry["hp"] = minf(float(player_entry["max_hp"]), float(player_entry["hp"]) + 75.0)
					_core_hp = minf(CORE_MAX_HP, _core_hp + 45.0)
					_show_banner("ORB HEAL! (+75 HP & +45 CORE)")
				else:
					player_entry["rapid_t"] = 8.0
					_show_banner("RAPID FIRE 8 DETIK!!")
				_play_sfx("build", 0.2)
		if picked or float(o["life"]) <= 0.0:
			if is_instance_valid(onode):
				onode.queue_free()
		else:
			keep_o.append(o)
	_orbs = keep_o

	# Kamera mengikuti player
	var cam_focus: Vector3 = player_entry["pos"] if float(player_entry["hp"]) > 0.0 else Vector3.ZERO
	_cam.position = _cam.position.lerp(cam_focus + Vector3(0, 19.5, 16.5), minf(1.0, 6.0 * delta))
	_cam.look_at(cam_focus + Vector3(0, 0.8, 0), Vector3.UP)
	if _events != null:
		var shk: float = _events.get_shake()
		_cam.h_offset = randf_range(-shk, shk) * 0.6
		_cam.v_offset = randf_range(-shk, shk) * 0.4

	# Cek kalah (Core hancur atau seluruh skuad tumbang)
	if _core_hp <= 0.0 or alive_allies == 0:
		_trigger_game_over()

	_update_hud()

func _nearest_enemy(pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = INF
	for e in _enemies:
		var d: float = pos.distance_squared_to(e["pos"])
		if d < best_d:
			best_d = d
			best = e
	return best

func _trigger_game_over() -> void:
	_game_over = true
	_play_sfx("defeat", 0.8)
	var prog: Dictionary = SurvivalLobby.load_progress()
	var prev_w: int = int(prog.get("best_wave", 0))
	var prev_s: int = int(prog.get("best_score", 0))
	var new_rec: bool = (_wave > prev_w or _score > prev_s)
	prog["best_wave"] = maxi(prev_w, _wave)
	prog["best_score"] = maxi(prev_s, _score)
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(prog))
		f.close()
	var rk: Dictionary = SurvivalLobby.rank_for_wave(int(prog["best_wave"]))
	_end_title.text = "REKOR BARU! WAVE %d" % _wave if new_rec else "SURVIVAL BERAKHIR · WAVE %d" % _wave
	_end_stats.text = "Skor: %d   ·   Rekor Wave: %d\nPeringkat Saat Ini: %s" % [_score, int(prog["best_wave"]), String(rk["name"])]
	_end_stats.text += "\n" + MatchStatsScript.report(self, _wave >= 5, _wave, {"wave": _wave, "score": _score})
	VictoryShowcase.hide_hud_except(_end_overlay)
	if new_rec or _wave >= 5:
		_end_overlay.anchor_top = 0.58
		VictoryShowcase.launch(self, Color(0.16, 0.84, 0.56), Color(0.22, 0.92, 1.0), 4)
	_end_overlay.visible = true

func _switch_active_ally(target_idx: int = -1) -> void:
	if _allies.is_empty():
		return
	var nxt: int = -1
	if target_idx >= 0 and target_idx < _allies.size() and float(_allies[target_idx]["hp"]) > 0.0:
		nxt = target_idx
	else:
		for step in range(1, _allies.size() + 1):
			var cand: int = (_active_idx + step) % _allies.size()
			if float(_allies[cand]["hp"]) > 0.0:
				nxt = cand
				break
	if nxt < 0 or nxt == _active_idx:
		return
	_active_idx = nxt
	for i in range(_allies.size()):
		_allies[i]["is_player"] = (i == _active_idx)
	_show_banner("GANTI KARAKTER → SKUAD #%d!" % (_active_idx + 1))
	_play_sfx("switch", 0.3)

func _update_hud() -> void:
	var p: Dictionary = _allies[clampi(_active_idx, 0, _allies.size() - 1)]
	_wave_lbl.text = "WAVE %d" % _wave
	_enemy_lbl.text = "MUSUH: %d" % (_enemies.size() + _pending_spawns)
	_score_lbl.text = "SKOR: %d" % _score
	_core_lbl.text = "CORE: %d" % int(ceilf(_core_hp))
	_hp_lbl.text = "HP:%d · PLS:%d | RKT:%d" % [int(ceilf(float(p["hp"]))), int(_ammo_slots[0]), int(_ammo_slots[1])] if (int(_ammo_slots[0]) + int(_ammo_slots[1])) > 0 else "HP:%d · PELURU HABIS!" % int(ceilf(float(p["hp"])))
	for i in range(mini(_allies.size(), _squad_btns.size())):
		var al: Dictionary = _allies[i]
		var btn: Button = _squad_btns[i]
		var hp_c: int = int(ceilf(maxf(0.0, float(al["hp"]))))
		var hp_m: int = maxi(1, int(roundf(float(al["max_hp"]))))
		var is_act: bool = (i == _active_idx)
		var w_ico: String = "✋"
		if is_act:
			w_ico = "🚀" if (_active_slot == 1 and int(_ammo_slots[1]) > 0) else ("🔫" if int(_ammo_slots[0]) > 0 else "✋")
		else:
			var aw: String = String(al.get("weapon", "plasma"))
			w_ico = "🚀" if aw == "rocket" else ("🔫" if aw == "plasma" else "✋")
		if hp_c <= 0:
			btn.text = "💀 SKUAD %d · GUGUR" % (i + 1)
			btn.add_theme_stylebox_override("normal", _make_box(Color(0.20, 0.08, 0.10, 0.78), 10, Color(0.65, 0.22, 0.24), 2))
		else:
			var tag: String = "★ KAMU" if is_act else ("AI %d" % (i + 1))
			btn.text = "%s %s · HP %d/%d" % [w_ico, tag, hp_c, hp_m]
			var bcol: Color = Color(1.0, 0.82, 0.18) if is_act else Color(0.22, 0.78, 1.0)
			btn.add_theme_stylebox_override("normal", _make_box(Color(0.08, 0.14, 0.26, 0.88), 10, bcol, 3 if is_act else 2))

func _make_box(bg: Color, r: int, border: Color = Color(0.05, 0.08, 0.14), bw: int = 4) -> StyleBoxFlat:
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

	var top := HBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 18
	top.offset_right = -18
	top.offset_top = 14
	top.offset_bottom = 64
	top.add_theme_constant_override("separation", 12)
	root.add_child(top)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_box(Color(0.07, 0.11, 0.22, 0.90), 18, Color(1.0, 0.80, 0.14), 3))
	top.add_child(panel)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 16)
	panel.add_child(ph)
	_wave_lbl = _hud_lbl("WAVE 1", 22, Color(1.0, 0.84, 0.16))
	_enemy_lbl = _hud_lbl("MUSUH: 0", 18, Color(1.0, 0.36, 0.28))
	_core_lbl = _hud_lbl("CORE: 400", 18, Color(0.22, 0.92, 1.0))
	_hp_lbl = _hud_lbl("HP: 220", 18, Color(0.18, 0.94, 0.48))
	_score_lbl = _hud_lbl("SKOR: 0", 18, Color(0.96, 0.98, 1.0))
	for lb in [_wave_lbl, _enemy_lbl, _core_lbl, _hp_lbl, _score_lbl]:
		lb.custom_minimum_size = Vector2(106, 0)
		ph.add_child(lb)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	var exit_btn := Button.new()
	exit_btn.text = "◀ Lobi"
	exit_btn.focus_mode = Control.FOCUS_NONE
	exit_btn.custom_minimum_size = Vector2(114, 46)
	exit_btn.add_theme_font_size_override("font_size", 18)
	exit_btn.add_theme_stylebox_override("normal", _make_box(Color(0.24, 0.30, 0.44, 0.92), 18))
	exit_btn.pressed.connect(func(): exit_requested.emit())
	top.add_child(exit_btn)

	# Panel 4 anggota skuad (HP + ikon tangan/senjata, ketuk untuk ganti karakter!)
	var sq_box := VBoxContainer.new()
	sq_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	sq_box.offset_left = 18
	sq_box.offset_top = 74
	sq_box.add_theme_constant_override("separation", 5)
	root.add_child(sq_box)
	_squad_btns.clear()
	for si in range(4):
		var sb_btn := Button.new()
		sb_btn.focus_mode = Control.FOCUS_NONE
		sb_btn.custom_minimum_size = Vector2(196, 30)
		sb_btn.add_theme_font_size_override("font_size", 13)
		sb_btn.text = "🔫 SKUAD %d" % (si + 1)
		var idx_cap: int = si
		sb_btn.pressed.connect(func(): _switch_active_ally(idx_cap))
		sq_box.add_child(sb_btn)
		_squad_btns.append(sb_btn)

	_banner_lbl = _hud_lbl("", 24, Color(1.0, 0.86, 0.18))
	_banner_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner_lbl.offset_left = -300
	_banner_lbl.offset_right = 300
	_banner_lbl.offset_top = 78
	_banner_lbl.visible = false
	root.add_child(_banner_lbl)

	# Kontrol Sentuh Multi-Touch seragam gaya Deathmatch
	_touch_pad = UnifiedTouchPad.new()
	root.add_child(_touch_pad)
	_touch_pad.setup_buttons([
		{"id": "fire",   "icon": "fire",   "col": Color(0.92, 0.22, 0.20), "r": 58.0, "off": Vector2(-112.0, -118.0)},
		{"id": "dash",   "icon": "dash",   "col": Color(0.16, 0.72, 0.96), "r": 46.0, "off": Vector2(-244.0, -104.0)},
		{"id": "switch", "icon": "switch", "label": "SENJATA", "col": Color(0.96, 0.64, 0.14), "r": 44.0, "off": Vector2(-104.0, -248.0)},
		{"id": "order",  "icon": "order",  "label": "IKUTI", "col": Color(0.16, 0.78, 0.40), "r": 42.0, "off": Vector2(-360.0, -104.0)},
	], true)
	_cmd_bar = QuickCommandBar.new()
	_cmd_bar.anchor_left = 1.0
	_cmd_bar.anchor_right = 1.0
	_cmd_bar.anchor_top = 1.0
	_cmd_bar.anchor_bottom = 1.0
	_cmd_bar.offset_left = -560
	_cmd_bar.offset_right = -24
	_cmd_bar.offset_top = -318
	_cmd_bar.offset_bottom = -254
	root.add_child(_cmd_bar)
	_cmd_bar.setup([
		{"id": "follow", "label": "IKUTI",      "col": Color(0.16, 0.78, 0.40)},
		{"id": "attack", "label": "SERANG",     "col": Color(0.96, 0.44, 0.14)},
		{"id": "boss",   "label": "FOKUS BOSS", "col": Color(0.92, 0.18, 0.24)},
		{"id": "defend", "label": "JAGA INTI",  "col": Color(0.20, 0.50, 0.94)},
		{"id": "hide",   "label": "MUNDUR",     "col": Color(0.58, 0.26, 0.88)},
	], "follow")
	_cmd_bar.command_selected.connect(func(cid: String, lbl: String, col: Color):
		_squad_order = cid
		_touch_pad.update_button("order", lbl, col)
		_play_sfx("switch", 0.5)
	)
	_touch_pad.button_pressed.connect(func(btn_id: String):
		if btn_id == "order":
			_cmd_bar.cycle_next()
		elif btn_id == "switch":
			_active_slot = 1 - _active_slot
			_sync_weapon_mesh()
			_play_sfx("switch", 0.4)
			_show_banner("SENJATA: %s (%d PELURU)" % ["PLASMA RIFLE" if _active_slot == 0 else "ROCKET LAUNCHER", int(_ammo_slots[_active_slot])])
		elif btn_id == "dash":
			var p: Dictionary = _allies[0]
			if float(p["hp"]) > 0.0 and float(p["dash_cd"]) <= 0.0:
				var d := Vector3(sin(float(p["yaw"])), 0.0, cos(float(p["yaw"])))
				p["pos"] = (p["pos"] as Vector3) + d * 5.2
				p["dash_cd"] = 2.0
				_play_sfx("switch", 0.6)
	)

	# Overlay Game Over
	_end_overlay = CenterContainer.new()
	_end_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_overlay.visible = false
	root.add_child(_end_overlay)
	var ep := PanelContainer.new()
	ep.custom_minimum_size = Vector2(520, 0)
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
	_end_title = _hud_lbl("SURVIVAL BERAKHIR", 30, Color(1.0, 0.82, 0.16))
	ev.add_child(_end_title)
	_end_stats = _hud_lbl("", 18, Color(0.95, 0.97, 1.0))
	ev.add_child(_end_stats)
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

