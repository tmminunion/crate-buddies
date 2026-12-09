extends Node3D

const VictoryShowcase = preload("res://scripts/VictoryShowcase.gd")

const UnitScript = preload("res://scripts/Unit.gd")
const MabarSyncScript = preload("res://scripts/MabarSync.gd")
const CrateScript = preload("res://scripts/Crate.gd")
const StackingPadScript = preload("res://scripts/StackingPad.gd")
const TouchControlsScript = preload("res://scripts/TouchControls.gd")
const SfxScript = preload("res://scripts/Sfx.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const PlayerProfile = preload("res://scripts/PlayerProfile.gd")
const NeutralNpcScript = preload("res://scripts/NeutralNpc.gd")
const TurretScript = preload("res://scripts/Turret.gd")
const TerrainScript = preload("res://scripts/Terrain.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")
const CinematicLensShader = preload("res://shaders/cinematic_lens.gdshader")
const ModeRegistry = preload("res://scripts/ModeRegistry.gd")
const StormZoneScript = preload("res://modes/br/StormZone.gd")
const BombControllerScript = preload("res://modes/bomb/BombController.gd")
const FlagsControllerScript = preload("res://modes/flags/FlagsController.gd")
const KillControllerScript = preload("res://modes/kill/KillController.gd")
const FortressControllerScript = preload("res://modes/fortress/FortressController.gd")
const KothControllerScript = preload("res://modes/koth/KothController.gd")
const ZombieControllerScript = preload("res://modes/zombie/ZombieController.gd")
const BossRaidControllerScript = preload("res://modes/bossraid/BossRaidController.gd")
const TankControllerScript = preload("res://modes/tank/TankController.gd")

const NUM_TEAMS: int = 4
const TEAM_SQUAD_SIZE: int = 4
const RESPAWN_DELAY_SEC: float = 10.0
const SQUAD_ROLES: Array = ["soldier", "medic", "engineer", "soldier"]
const BASE_MAX_HP: float = 500.0
const FLAG_TOP_Y: float = 7.45
const FLAG_BOT_Y: float = 4.40
const MAX_CRATES: int = 40

var match_over: bool = false
var match_started: bool = false
var is_spectating: bool = false
var _player_eliminated_prompt: bool = false
var _spectate_target: Node3D = null
var _spec_cam_mode: String = "unit"       # "unit" | "host" | "free"
var _spec_free_pos: Vector3 = Vector3.ZERO
var _spec_free_zoom: float = 1.35
var _spec_hud_acc: float = 0.0
# Diplomasi AI: matriks dendam 4x4, target utama tiap tim AI, dan timer rotasi target
var _team_grudge: Array = []
var _ai_target_team: Array = [-1, -1, -1, -1]
var _ai_target_timer: Array = [0.0, 0.0, 0.0, 0.0]
var player_xp: int = 0
var _npc_spawn_timer: float = 14.0
var _boss_spawn_timer: float = 22.0
var current_map: String = "island"
var current_difficulty: String = "normal"
var match_mode: String = "tdm"          # "tdm" | "br" (dikirim dari lobi)
var match_options: Dictionary = {}      # aturan mode: BR -> zone / loot / respawn
var player_color_idx: int = 0   # indeks warna tim pemain (lihat TeamColors.gd)
var enemy_color_idx: int = 1    # warna tim lawan utama, otomatis berbeda dari pemain
var team_color_idx: Array = [0, 1, 2, 3]   # warna tiap tim (4 markas)

var base_hp: Array = [500.0, 500.0, 500.0, 500.0]
var team_alive: Array = [true, true, true, true]
var _match_ai_teams: Dictionary = {}        # team_id (1..3) -> Dictionary akun AI dari RankingClient
var _team_kills: Array = [0, 0, 0, 0]       # kill tiap tim (0..3)
var _team_bases_destroyed: Array = [0, 0, 0, 0]
var _team_elim_order: Array = []            # urutan team_id yang gugur lebih dulu
var _respawn_queues: Array = [[], [], [], []]
var _respawn_timers: Array = [0.0, 0.0, 0.0, 0.0]
var blue_order_attack: bool = false
var blue_order: String = "crate"

var _crate_timer: float = 2.0
var _crate_spawn_count: int = 0
var _airdrop_timer: float = 12.0          # hitung mundur Supply Drop berikutnya
var _airdrop_count: int = 0
var _radar_timer: float = 0.0
var _flag_phase: float = 0.0
var _camera: Camera3D
var _active_mode: Node3D = null
var _storm: Node3D = null
var _bomb_ctrl: Node3D = null             # kontroler modular Bomb Mode (modes/bomb/BombController.gd)
var _flags_ctrl: Node3D = null            # kontroler modular Flags Battle (modes/flags/FlagsController.gd)
var _kill_ctrl: Node3D = null             # kontroler modular Kill Mode (modes/kill/KillController.gd)
var _fortress_ctrl: Node3D = null         # kontroler modular Kuasai Benteng (modes/fortress/FortressController.gd)
var _extra_ctrl: Node3D = null            # kontroler modular (koth / zombie / bossraid)
var _br_no_respawn: bool = false          # BR: eliminasi tanpa respawn
var _max_crates: int = MAX_CRATES
var _crate_interval: float = 1.7
var _world_env: WorldEnvironment
var _sun: DirectionalLight3D
var _fill_light: DirectionalLight3D
var _lens_mat: ShaderMaterial
var _hud: Control
var _sfx: Node
var _arena_root: Node3D
var _terrain_root: Node3D
var _team_root: Node3D
var _entities_root: Node3D
var _flags: Array[Node3D] = []

var _terrain = null          # Terrain.gd (RefCounted) - tanpa tipe statis, hasil panggilan selalu diberi tipe eksplisit
var _terrain_key: String = ""
var _map_def: Dictionary = {}               # definisi peta aktif (maps/<id>.json)
var _water_mat: StandardMaterial3D = null
var _prop_rng := RandomNumberGenerator.new()
var _prop_body: StaticBody3D = null

var _active_player: Node3D = null
var _mabar_sync: Node = null
const MatchStatsScript = preload("res://scripts/MatchStats.gd")
var stats = MatchStatsScript.new()   # statistik pertandingan berjalan (untuk ranking/VP)
var _bases: Array = [null, null, null, null]
var _pads: Array = [null, null, null, null]
var _shake_strength: float = 0.0
var _menu_orbit_angle: float = 0.0
var _cam_yaw: float = 0.0
var _cam_ground: float = 0.0
var _cam_snap: bool = true

func _ready() -> void:
	randomize()
	_sfx = Node.new()
	_sfx.name = "Sfx"
	_sfx.set_script(SfxScript)
	add_child(_sfx)

	_setup_environment()
	_arena_root = Node3D.new()
	add_child(_arena_root)
	_terrain_root = Node3D.new()
	_arena_root.add_child(_terrain_root)
	_team_root = Node3D.new()
	_arena_root.add_child(_team_root)
	_entities_root = Node3D.new()
	add_child(_entities_root)

	_setup_camera()
	_setup_cinematic_lens()
	_setup_hud()
	_assign_team_colors()
	_hud.set_team_colors(team_color_idx)
	_build_arena(current_map)

func _setup_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.18, 0.42, 0.72)
	sky_mat.sky_horizon_color = Color(0.68, 0.80, 0.90)
	sky_mat.ground_bottom_color = Color(0.12, 0.24, 0.38)
	sky_mat.ground_horizon_color = Color(0.56, 0.68, 0.78)
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.70, 0.82)
	env.ambient_light_energy = 0.52
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.96
	env.tonemap_white = 4.0
	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.35
	env.adjustment_enabled = false
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.0022
	env.fog_sky_affect = 0.28
	env.fog_light_color = Color(0.62, 0.72, 0.84)
	env.fog_light_energy = 0.70

	_world_env = WorldEnvironment.new()
	_world_env.environment = env
	add_child(_world_env)

	# Clean natural key light with readable shadows (no pitch-black crush)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-44, 38, 0)
	_sun.light_energy = 0.88
	_sun.light_color = Color(1.0, 0.96, 0.90)
	_sun.shadow_enabled = true
	_sun.shadow_opacity = 0.56
	_sun.shadow_blur = 1.6
	_sun.shadow_bias = 0.04
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 70.0
	add_child(_sun)

	# Cool opposite rim/fill light for sculptural 3D depth without harsh contrast
	_fill_light = DirectionalLight3D.new()
	_fill_light.rotation_degrees = Vector3(-28, -142, 0)
	_fill_light.light_energy = 0.24
	_fill_light.light_color = Color(0.62, 0.78, 1.0)
	_fill_light.shadow_enabled = false
	add_child(_fill_light)

func _setup_cinematic_lens() -> void:
	var lens_layer := CanvasLayer.new()
	lens_layer.layer = 1
	add_child(lens_layer)

	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_lens_mat = ShaderMaterial.new()
	_lens_mat.shader = CinematicLensShader
	rect.material = _lens_mat
	lens_layer.add_child(rect)

func _clear_node_children(node: Node) -> void:
	for child in node.get_children():
		child.queue_free()

# ------------------------------------------------------------------ warna tim
func _assign_team_colors() -> void:
	var others: Array = []
	for c in range(TeamColors.NAMES.size()):
		if c != player_color_idx and c != enemy_color_idx:
			others.append(c)
	var c2: int = int(others[0]) if others.size() > 0 else 2
	var c3: int = int(others[1]) if others.size() > 1 else 3
	team_color_idx = [player_color_idx, enemy_color_idx, c2, c3]
	# Jika Mabar dalam mode MUSUH (enemy), tempatkan warna rival di tim 1 agar langsung berhadapan
	if MabarNet.is_online() and not MabarNet.is_spectator and MabarNet.mabar_role == "enemy":
		var rival_col: int = -1
		for p in MabarNet.peers:
			if p is Dictionary and not bool(p.get("spectator", false)) and int(p.get("peerId", 0)) != MabarNet.peer_id:
				var pcol: int = int(p.get("color", enemy_color_idx))
				if pcol != player_color_idx:
					rival_col = pcol
					break
		if rival_col < 0:
			rival_col = enemy_color_idx if enemy_color_idx != player_color_idx else TeamColors.enemy_for(player_color_idx)
		var rem: Array = []
		for c in range(TeamColors.NAMES.size()):
			if c != player_color_idx and c != rival_col:
				rem.append(c)
		team_color_idx = [
			player_color_idx,
			rival_col,
			int(rem[0]) if rem.size() > 0 else c2,
			int(rem[1]) if rem.size() > 1 else c3,
		]

func get_team_palette(team_id: int) -> Dictionary:
	return TeamColors.palette(int(team_color_idx[clampi(team_id, 0, NUM_TEAMS - 1)]))

# ------------------------------------------------------------------ arena
func _scale_map_for_br(raw_def: Dictionary) -> Dictionary:
	return MapLoader.scale_for_br(raw_def)

func _build_arena(map_key: String) -> void:
	var raw_def: Dictionary = MapLoader.load_map(map_key)
	var eff_key: String = map_key + "_br" if (match_started and match_mode == "br") else map_key
	_map_def = _scale_map_for_br(raw_def) if (match_started and match_mode == "br") else raw_def
	_apply_map_environment(_map_def)
	if _terrain == null or _terrain_key != eff_key:
		_build_terrain(eff_key)
	_build_team_objects()

func _apply_map_environment(def: Dictionary) -> void:
	var ev: Dictionary = def["environment"]
	var sky_top: Color = MapLoader.color(ev["sky_top"])
	var sky_hor: Color = MapLoader.color(ev["sky_hor"])
	var sun_col: Color = MapLoader.color(ev["sun_col"])
	var sun_energy: float = float(ev["sun_energy"])
	var amb_col: Color = MapLoader.color(ev["amb_col"])
	var amb_energy: float = float(ev["amb_energy"])
	var fill_col: Color = MapLoader.color(ev["fill_col"])
	var fog_col: Color = MapLoader.color(ev["fog_col"])
	var grade_tint: Color = MapLoader.color(ev["grade_tint"])

	if _world_env != null and _world_env.environment != null:
		var env := _world_env.environment
		env.ambient_light_color = amb_col
		env.ambient_light_energy = amb_energy * 0.95
		env.fog_light_color = fog_col
		if env.sky != null:
			var sm := env.sky.sky_material as ProceduralSkyMaterial
			if sm != null:
				sm.sky_top_color = sky_top
				sm.sky_horizon_color = sky_hor
				sm.ground_horizon_color = sky_hor.darkened(0.15)
				sm.ground_bottom_color = sky_top.darkened(0.35)
	if _sun != null:
		_sun.light_color = sun_col
		_sun.light_energy = sun_energy
	if _fill_light != null:
		_fill_light.light_color = fill_col
	if _lens_mat != null:
		_lens_mat.set_shader_parameter("grade_tint", grade_tint)

# medan: bukit, danau, jalan berliku, prop, penutup di depan markas, plato tengah
func _build_terrain(map_key: String) -> void:
	_clear_node_children(_terrain_root)
	_terrain = TerrainScript.new()
	_terrain.build(_map_def)
	_terrain_key = map_key
	var pal: Dictionary = _terrain.get_palette()

	# laut / dasar jurang di luar arena
	var outer := MeshInstance3D.new()
	var oplane := PlaneMesh.new()
	oplane.size = Vector2(700, 700)
	outer.mesh = oplane
	outer.position = Vector3(0, -3.2, 0)
	var omat := StandardMaterial3D.new()
	omat.albedo_color = pal["outer"]
	omat.roughness = 0.9
	outer.material_override = omat
	_terrain_root.add_child(outer)

	# permukaan tanah berbukit halus (smooth normals + vertex color + detail organik)
	var ground := MeshInstance3D.new()
	ground.mesh = _terrain.make_mesh()
	var gmat := StandardMaterial3D.new()
	gmat.vertex_color_use_as_albedo = true
	gmat.vertex_color_is_srgb = true
	gmat.albedo_texture = _make_terrain_detail_tex()
	gmat.uv1_scale = Vector3(16.0, 12.0, 1.0)
	gmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	gmat.roughness = 0.90
	gmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ground.material_override = gmat
	_terrain_root.add_child(ground)

	# air danau
	var water := MeshInstance3D.new()
	var wplane := PlaneMesh.new()
	wplane.size = Vector2(_terrain.hx * 2.0, _terrain.hz * 2.0)
	water.mesh = wplane
	water.position = Vector3(0, _terrain.water_y, 0)
	_water_mat = StandardMaterial3D.new()
	var wcol: Color = pal["water"]
	_water_mat.albedo_color = wcol
	_water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_water_mat.roughness = 0.12
	_water_mat.metallic = 0.2
	_water_mat.emission_enabled = true
	_water_mat.emission = Color(wcol.r, wcol.g, wcol.b)
	_water_mat.emission_energy_multiplier = 0.16
	water.material_override = _water_mat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_terrain_root.add_child(water)

	_build_center_pad(pal)
	_build_base_covers(pal)
	_build_props(map_key)

	# peta mini radar mengikuti kontur asli
	if _hud != null and _hud.has_method("set_radar_terrain"):
		var rimg: Image = _terrain.make_radar_image()
		var rbases: Array = []
		for rt in range(NUM_TEAMS):
			rbases.append(base_xz(rt))
		_hud.set_radar_terrain(ImageTexture.create_from_image(rimg), _terrain.arena_half(), rbases)

func _make_terrain_detail_tex() -> ImageTexture:
	var fn := FastNoiseLite.new()
	fn.seed = 42
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.09
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		for x in range(sz):
			var u := float(x) / float(sz) * TAU
			var v := float(y) / float(sz) * TAU
			var n := fn.get_noise_3d(cos(u) * 14.0, sin(u) * 14.0, cos(v) * 14.0 + sin(v) * 9.0)
			var shade := clampf(0.955 + n * 0.055, 0.88, 1.0)
			img.set_pixel(x, y, Color(shade, shade, shade, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _build_center_pad(pal: Dictionary) -> void:
	var ch: float = _terrain.center_h
	var center_col: Color = pal["center"]
	var center_pad := MeshInstance3D.new()
	var cbox := CylinderMesh.new()
	cbox.top_radius = 3.2
	cbox.bottom_radius = 3.7
	cbox.height = 0.22
	cbox.radial_segments = 28
	cbox.rings = 1
	center_pad.mesh = cbox
	center_pad.position = Vector3(0, ch + 0.11, 0)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = center_col
	cmat.roughness = 0.55
	center_pad.material_override = cmat
	_terrain_root.add_child(center_pad)

	var center_ring := MeshInstance3D.new()
	var crt := TorusMesh.new()
	crt.inner_radius = 2.4
	crt.outer_radius = 2.75
	crt.rings = 28
	crt.ring_segments = 10
	center_ring.mesh = crt
	center_ring.position = Vector3(0, ch + 0.24, 0)
	var crmat := StandardMaterial3D.new()
	crmat.albedo_color = Color(1.0, 0.9, 0.25)
	crmat.emission_enabled = true
	crmat.emission = Color(1.0, 0.78, 0.12)
	crmat.emission_energy_multiplier = 0.45
	center_ring.material_override = crmat
	_terrain_root.add_child(center_ring)

# 3 blok penutup (karung pasir) di depan tiap markas
func _build_base_covers(pal: Dictionary) -> void:
	var rock: Color = pal["rock"]
	var cover_mat := StandardMaterial3D.new()
	cover_mat.albedo_color = rock.lightened(0.12)
	cover_mat.roughness = 0.7
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = rock.lightened(0.32)
	cap_mat.roughness = 0.55
	var specs: Array = [Vector2(14.0, -8.0), Vector2(16.5, 0.0), Vector2(14.0, 8.0)]
	for t in range(NUM_TEAMS):
		var b: Vector2 = base_xz(t)
		var d: Vector2 = team_dir(t)
		var perp := Vector2(-d.y, d.x)
		var yaw: float = atan2(-d.y, d.x)
		for spec in specs:
			var sv: Vector2 = spec
			var sp: Vector2 = b + d * sv.x + perp * sv.y
			var gh: float = _terrain.height_at(sp.x, sp.y)
			var body := StaticBody3D.new()
			body.collision_layer = 3
			body.position = Vector3(sp.x, gh, sp.y)
			body.rotation.y = yaw
			var col := CollisionShape3D.new()
			var shp := BoxShape3D.new()
			shp.size = Vector3(1.8, 2.0, 3.8)
			col.shape = shp
			col.position = Vector3(0, 1.0, 0)
			body.add_child(col)
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.6, 1.7, 3.6)
			mi.mesh = bm
			mi.position = Vector3(0, 0.85, 0)
			mi.material_override = cover_mat
			body.add_child(mi)
			var cap := MeshInstance3D.new()
			var cb := BoxMesh.new()
			cb.size = Vector3(1.9, 0.28, 3.9)
			cap.mesh = cb
			cap.position = Vector3(0, 1.82, 0)
			cap.material_override = cap_mat
			body.add_child(cap)
			_terrain_root.add_child(body)
			_terrain.block_circle(sp.x, sp.y, 1.8)

# ------------------------------------------------------------------ prop (MultiMesh = hemat draw call di HP)
func _cyl_mesh(top: float, bottom: float, height: float, seg: int = 7) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = seg
	m.rings = 1
	return m

func _sph_mesh(radius: float, height: float, seg: int = 8, rings: int = 5) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = seg
	m.rings = rings
	return m

func _box_mesh(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m

func _part(mesh: Mesh, off: Vector3, cols: Array, mat: Material) -> Dictionary:
	return {"mesh": mesh, "off": off, "cols": cols, "mat": mat}

func _scatter_kind(parts: Array, count: int, smin: float, smax: float, coll_r: float, coll_h: float, min_h: float, max_h: float, max_slope: float, min_spacing: float = 0.0) -> void:
	var sp_req: float = min_spacing if min_spacing > 0.0 else (7.2 if coll_r > 0.0 else 3.8)
	var spots: Array = _terrain.scatter(count, min_h, max_h, max_slope, 9.0, sp_req)
	if spots.is_empty():
		return
	var xf_lists: Array = []
	var col_lists: Array = []
	for i in range(parts.size()):
		xf_lists.append([])
		col_lists.append([])
	for s in spots:
		var sp: Vector3 = s
		var sc: float = _prop_rng.randf_range(smin, smax)
		var sy: float = sc * _prop_rng.randf_range(0.85, 1.2)
		var yaw: float = _prop_rng.randf() * TAU
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3(sc, sy, sc))
		for i in range(parts.size()):
			var part: Dictionary = parts[i]
			var off: Vector3 = part["off"]
			var xf := Transform3D(basis, sp + basis * off)
			(xf_lists[i] as Array).append(xf)
			var cols: Array = part["cols"]
			(col_lists[i] as Array).append(cols[_prop_rng.randi() % cols.size()])
		if coll_r > 0.0:
			var cs := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = coll_r * sc
			cyl.height = coll_h * sy
			cs.shape = cyl
			cs.position = Vector3(sp.x, sp.y + coll_h * sy * 0.5, sp.z)
			_prop_body.add_child(cs)
			_terrain.block_circle(sp.x, sp.z, coll_r * sc)
	for i in range(parts.size()):
		var part2: Dictionary = parts[i]
		_add_multimesh(part2["mesh"], part2["mat"], xf_lists[i], col_lists[i])

func _add_multimesh(mesh: Mesh, mat: Material, xforms: Array, colors: Array) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = xforms.size()
	mm.mesh = mesh
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	_terrain_root.add_child(mmi)

func _build_props(map_key: String) -> void:
	_prop_rng = RandomNumberGenerator.new()
	_prop_rng.seed = hash(map_key)
	_prop_body = StaticBody3D.new()
	_prop_body.collision_layer = 3
	_terrain_root.add_child(_prop_body)

	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.85
	var mat_metal := StandardMaterial3D.new()
	mat_metal.vertex_color_use_as_albedo = true
	mat_metal.vertex_color_is_srgb = true
	mat_metal.roughness = 0.5
	mat_metal.metallic = 0.35
	var mat_beacon := StandardMaterial3D.new()
	mat_beacon.albedo_color = Color(0.0, 0.92, 1.0)
	mat_beacon.emission_enabled = true
	mat_beacon.emission = Color(0.0, 0.92, 1.0)
	mat_beacon.emission_energy_multiplier = 1.2
	var mats: Dictionary = {"base": mat, "metal": mat_metal, "beacon": mat_beacon}
	var wy: float = _terrain.water_y
	var prop_defs: Array = _map_def.get("props", [])
	for pdef in prop_defs:
		var pd: Dictionary = pdef
		var parts: Array = []
		for pt in pd["parts"]:
			parts.append(_part_from_def(pt, mats))
		var sc: Array = pd.get("scale", [1.0, 1.0])
		var cl: Array = pd.get("coll", [0.0, 0.0])
		var ht: Array = pd.get("height", [0.0, 5.0])
		var h0: float = wy if String(pd.get("height_ref", "ground")) == "water" else 0.0
		var sp_def: float = float(pd.get("min_spacing", 0.0))
		_scatter_kind(parts, int(pd.get("count", 0)), float(sc[0]), float(sc[1]), float(cl[0]), float(cl[1]),
			h0 + float(ht[0]), h0 + float(ht[1]), float(pd.get("max_slope", 0.8)), sp_def)

# satu bagian prop dari JSON -> {mesh, off, cols, mat}
func _part_from_def(pt: Dictionary, mats: Dictionary) -> Dictionary:
	var kind: String = String(pt.get("mesh", "sph"))
	var mesh: Mesh
	if kind == "cyl":
		mesh = _cyl_mesh(float(pt["top"]), float(pt["bottom"]), float(pt["h"]), int(pt.get("seg", 7)))
	elif kind == "box":
		mesh = _box_mesh(MapLoader.vec3(pt.get("size", [1, 1, 1]), Vector3.ONE))
	else:
		mesh = _sph_mesh(float(pt["r"]), float(pt["h"]), int(pt.get("seg", 8)), int(pt.get("rings", 5)))
	var mat: Material = mats.get(String(pt.get("mat", "base")), mats["base"])
	return _part(mesh, MapLoader.vec3(pt.get("off", [0, 0, 0])), MapLoader.colors(pt.get("colors", [[1, 1, 1]])), mat)

func _build_team_objects() -> void:
	_clear_node_children(_team_root)
	_flags.clear()
	_bases = [null, null, null, null]
	_pads = [null, null, null, null]
	for t in range(NUM_TEAMS):
		_create_base_core(t)
		var b: Vector2 = base_xz(t)
		var d: Vector2 = team_dir(t)
		var pp: Vector2 = b + d * 5.0
		var pad := Node3D.new()
		pad.set_script(StackingPadScript)
		pad.team = t
		pad.team_color = get_team_palette(t)["main"]
		pad.position = Vector3(pp.x, get_ground_height(pp.x, pp.y), pp.y)
		_team_root.add_child(pad)
		_pads[t] = pad
		_spawn_team_turret(t)
	if _hud != null and _hud.has_method("set_radar_bases"):
		var rbases: Array = []
		for rt in range(NUM_TEAMS):
			rbases.append(base_xz(rt))
		_hud.set_radar_bases(rbases)

func _spawn_team_turret(team_id: int) -> void:
	var b: Vector2 = base_xz(team_id)
	var d: Vector2 = team_dir(team_id)
	var perp := Vector2(-d.y, d.x)
	var tp: Vector2 = b + d * 8.5 + perp * 4.5
	var tur := Node3D.new()
	tur.set_script(TurretScript)
	tur.team = team_id
	var pal := get_team_palette(team_id)
	tur.team_color = pal["main"]
	tur.glow_color = pal["glow"]
	tur.position = Vector3(tp.x, get_ground_height(tp.x, tp.y), tp.y)
	_team_root.add_child(tur)

func ensure_team_turret(team_id: int) -> void:
	if not bool(team_alive[team_id]):
		return
	for tur in get_tree().get_nodes_in_group("turrets"):
		if is_instance_valid(tur) and not tur.is_dead and tur.team == team_id:
			return
	_spawn_team_turret(team_id)
	if team_id == 0:
		show_banner("AUTO-TURRET MARKAS AKTIF KEMBALI!")

func _create_base_core(team_id: int) -> void:
	var bxz: Vector2 = base_xz(team_id)
	var dir: Vector2 = team_dir(team_id)
	var base := Node3D.new()
	base.position = Vector3(bxz.x, get_ground_height(bxz.x, bxz.y), bxz.y)
	# sumbu +X lokal menghadap tengah arena
	base.rotation.y = atan2(-dir.y, dir.x)
	base.set_meta("team", team_id)
	base.add_to_group("bases")

	var pal := get_team_palette(team_id)
	var col: Color = pal["main"]
	var dark_col := col.darkened(0.35)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.42
	mat.metallic = 0.15

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = dark_col
	trim_mat.roughness = 0.55

	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = pal["glow"]
	core_mat.emission_enabled = true
	core_mat.emission = core_mat.albedo_color
	core_mat.emission_energy_multiplier = 0.95

	# Lower fortified plinth
	var plinth := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(3.9, 1.1, 5.2)
	plinth.mesh = pb
	plinth.position = Vector3(0, 0.55, 0)
	plinth.material_override = trim_mat
	base.add_child(plinth)

	# Main citadel tower
	var tower := MeshInstance3D.new()
	var tbox := BoxMesh.new()
	tbox.size = Vector3(3.1, 3.2, 4.2)
	tower.mesh = tbox
	tower.position = Vector3(0, 2.5, 0)
	tower.material_override = mat
	base.add_child(tower)

	# Battlements / crenellations on fortress roof
	for bx in [-1.25, 0.0, 1.25]:
		for bz in [-1.8, 1.8]:
			var merlon := MeshInstance3D.new()
			var mb := BoxMesh.new()
			mb.size = Vector3(0.65, 0.65, 0.65)
			merlon.mesh = mb
			merlon.position = Vector3(bx, 4.35, bz)
			merlon.material_override = trim_mat
			base.add_child(merlon)

	# Glowing energy crystal on arena-facing side
	var crystal := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.45, 1.4, 1.4)
	crystal.mesh = cm
	crystal.position = Vector3(1.55, 2.4, 0)
	crystal.rotation.x = PI * 0.25
	crystal.material_override = core_mat
	base.add_child(crystal)

	# Tall flagpole + HP-linked lowering team flag
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.08
	pm.bottom_radius = 0.11
	pm.height = 4.2
	pm.radial_segments = 8
	pm.rings = 1
	pole.mesh = pm
	pole.position = Vector3(0, 6.0, 0)
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.85, 0.88, 0.92)
	pole_mat.metallic = 0.7
	pole.material_override = pole_mat
	base.add_child(pole)

	# Golden finial ball on top of flagpole
	var finial := MeshInstance3D.new()
	var fin_m := SphereMesh.new()
	fin_m.radius = 0.18
	fin_m.height = 0.36
	finial.mesh = fin_m
	finial.position = Vector3(0, 8.15, 0)
	var fin_mat := StandardMaterial3D.new()
	fin_mat.albedo_color = Color(1.0, 0.82, 0.22)
	fin_mat.metallic = 0.75
	finial.material_override = fin_mat
	base.add_child(finial)

	var flag_pivot := Node3D.new()
	var hp_ratio := clampf(float(base_hp[team_id]) / BASE_MAX_HP, 0.0, 1.0)
	flag_pivot.position = Vector3(0, lerpf(FLAG_BOT_Y, FLAG_TOP_Y, hp_ratio), 0)
	var flag := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(2.3, 1.25, 0.09)
	flag.mesh = fm
	flag.position = Vector3(1.15, 0, 0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = col
	fmat.emission_enabled = true
	fmat.emission = col
	fmat.emission_energy_multiplier = 0.40
	flag.material_override = fmat
	flag_pivot.add_child(flag)
	base.add_child(flag_pivot)
	if _flags.size() < NUM_TEAMS:
		_flags.resize(NUM_TEAMS)
	_flags[team_id] = flag_pivot

	var lbl := Label3D.new()
	lbl.text = "MARKAS " + TeamColors.color_name(int(team_color_idx[team_id])).to_upper()
	lbl.position = Vector3(0, 8.8, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 48
	lbl.outline_size = 10
	base.add_child(lbl)

	_team_root.add_child(base)
	_bases[team_id] = base

	# nama markas hanya tampil di awal ronde lalu memudar, supaya tidak menumpuk di bawah tombol HUD
	var ltw := lbl.create_tween()
	ltw.tween_interval(8.0)
	ltw.tween_property(lbl, "modulate:a", 0.0, 1.5)
	ltw.tween_callback(lbl.hide)

func _setup_camera() -> void:
	_camera = Camera3D.new()
	_camera.fov = 44.0
	_camera.far = 600.0
	_camera.position = Vector3(0, 58.0, 78.0)
	add_child(_camera)
	_camera.look_at(Vector3(0, 2.0, 0), Vector3.UP)

func _setup_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 10
	add_child(canvas)

	_hud = Control.new()
	_hud.set_script(TouchControlsScript)
	canvas.add_child(_hud)

	_hud.fire_pressed.connect(_on_fire_pressed)
	_mabar_sync = MabarSyncScript.new()
	add_child(_mabar_sync)
	_mabar_sync.setup(self)
	_hud.crate_pressed.connect(_on_crate_pressed)
	_hud.build_pressed.connect(_on_build_pressed)
	_hud.switch_pressed.connect(_on_switch_pressed)
	_hud.order_toggled.connect(_on_order_toggled)
	_hud.order_changed.connect(_on_order_changed)
	_hud.mute_toggled.connect(_on_mute_toggled)
	_hud.bgm_toggled.connect(_on_bgm_toggled)
	_hud.menu_requested.connect(_on_menu_requested)
	_hud.start_match_requested.connect(_start_new_match)
	_hud.colors_changed.connect(_on_colors_changed)
	_hud.match_options_changed.connect(func(mode_id: String, opts: Dictionary):
		match_mode = mode_id
		match_options = opts
	)
	_hud.restart_pressed.connect(func(): _start_new_match(current_map, current_difficulty))
	_hud.spectate_pressed.connect(_on_spectate_pressed)
	_hud.spectate_prev_pressed.connect(func(): _cycle_spectate(-1))
	_hud.spectate_next_pressed.connect(func(): _cycle_spectate(1))
	_hud.spectate_cam_mode_changed.connect(_on_spectate_cam_mode_changed)
	_hud.spectate_free_pan.connect(_on_spectate_free_pan)
	_hud.spectate_free_zoom.connect(_on_spectate_free_zoom)
	_hud.camera_yaw_changed.connect(func(d: float): _cam_yaw = wrapf(_cam_yaw + d, -PI, PI))

func _stop_active_mode() -> void:
	if _active_mode != null and is_instance_valid(_active_mode):
		_active_mode.queue_free()
	_active_mode = null
	if _arena_root != null:
		_arena_root.visible = true
	if _hud != null:
		_hud.visible = true
	if _camera != null:
		_camera.current = true

func _start_new_match(map_key: String, difficulty: String, color_idx: int = -1, enemy_idx: int = -1) -> void:
	VictoryShowcase.clear_all(self)
	if _camera != null:
		_camera.current = true
	_stop_active_mode()
	_free_storm()
	_free_mode_ctrls()
	_cam_yaw = 0.0
	if color_idx >= 0:
		player_color_idx = color_idx
		enemy_color_idx = enemy_idx if (enemy_idx >= 0 and enemy_idx != color_idx) else TeamColors.enemy_for(color_idx)
	_assign_team_colors()
	current_map = map_key
	current_difficulty = difficulty
	stats.begin(match_mode, map_key, difficulty)
	_ranking_recorded = false
	var game_script_path: String = ModeRegistry.get_game_script(match_mode)
	if game_script_path != "":
		var mode_res := load(game_script_path)
		if mode_res != null:
			match_over = false
			match_started = true
			_clear_node_children(_entities_root)
			_map_def = MapLoader.load_map(current_map)
			_apply_map_environment(_map_def)
			if _arena_root != null:
				_arena_root.visible = false
			if _hud != null:
				_hud.set_menu_visible(false)
				_hud.visible = false
			_active_mode = Node3D.new()
			_active_mode.set_script(mode_res)
			add_child(_active_mode)
			_active_mode.exit_requested.connect(_on_menu_requested)
			_active_mode.restart_requested.connect(func(): _start_new_match(current_map, current_difficulty, player_color_idx, enemy_color_idx))
			_active_mode.start_mode({
				"map": current_map,
				"difficulty": current_difficulty,
				"player_color": player_color_idx,
				"enemy_color": enemy_color_idx,
				"options": match_options.duplicate(),
				"sfx_owner": self,
			})
			if _sfx != null:
				if match_mode == "ludo" and _sfx.has_method("set_ludo_map_bgm"):
					_sfx.set_ludo_map_bgm(String(match_options.get("board_id", "")))
				elif match_mode == "ludo" and _sfx.has_method("set_ludo_bgm_active"):
					_sfx.set_ludo_bgm_active(true)
				elif _sfx.has_method("set_bgm_active"):
					_sfx.set_bgm_active(match_mode != "ludo")
			return
	match_over = false
	match_started = true
	is_spectating = false
	_player_eliminated_prompt = false
	_spectate_target = null
	_spec_cam_mode = "unit"
	_spec_free_pos = Vector3.ZERO
	_spec_free_zoom = 1.35
	_spec_hud_acc = 0.0
	base_hp = [500.0, 500.0, 500.0, 500.0]
	team_alive = [true, true, true, true]
	_team_kills = [0, 0, 0, 0]
	_team_bases_destroyed = [0, 0, 0, 0]
	_team_elim_order.clear()
	_assign_match_ai_teams()
	_respawn_queues = [[], [], [], []]
	_respawn_timers = [0.0, 0.0, 0.0, 0.0]
	_init_ai_diplomacy()
	player_xp = 0
	_npc_spawn_timer = 12.0
	_boss_spawn_timer = 22.0
	blue_order_attack = false
	blue_order = "crate"
	if _hud != null and _hud.has_method("set_ai_order"):
		_hud.set_ai_order("crate")
	_crate_timer = 2.5
	_crate_spawn_count = 0
	_br_no_respawn = false
	_max_crates = MAX_CRATES
	_crate_interval = 1.7
	_airdrop_timer = 12.0
	_airdrop_count = 0
	_active_player = null
	_cam_snap = true

	_clear_node_children(_entities_root)
	_build_arena(current_map)
	_spawn_initial_teams()

	# peti awal: tersebar di arena + beberapa dekat tiap markas + 1 Golden Crate di plato tengah
	for i in range(10):
		_spawn_crate(false, false)
	for t in range(NUM_TEAMS):
		for i in range(3):
			_spawn_crate_near(t)
	_spawn_crate(true)

	_hud.set_team_colors(team_color_idx)
	_apply_hud_team_names()
	_hud.set_menu_visible(false)
	if is_spectating:
		_spec_cam_mode = "host" if MabarNet.is_online() else "unit"
		_pick_spectate_target(0)
		_hud.set_spectator_mode(true)
		_hud.set_spectator_cam_mode(_spec_cam_mode)
		_sync_spectator_hud()
	else:
		_hud.set_spectator_mode(false)
	if _sfx != null and _sfx.has_method("set_bgm_active"):
		_sfx.set_bgm_active(true)
	play_sfx("build")
	if match_mode == "br":
		_setup_battle_royale()
	elif match_mode == "bomb":
		_setup_bomb_mode()
	elif match_mode == "flags":
		_setup_flags_mode()
	elif match_mode == "kill":
		_setup_kill_mode()
	elif match_mode == "fortress":
		_setup_fortress_mode()
	elif match_mode == "koth":
		_setup_extra_mode(KothControllerScript)
	elif match_mode == "zombie":
		_setup_extra_mode(ZombieControllerScript)
	elif match_mode == "bossraid":
		_setup_extra_mode(BossRaidControllerScript)
	elif match_mode == "tank":
		_setup_extra_mode(TankControllerScript)
	else:
		show_banner("ARENA %s (%s) — 4 MARKAS! GOLDEN CRATE DI BUKIT TENGAH!" % [map_key.to_upper(), difficulty.to_upper()])

# ------------------------------------------------------------------ Modular Modes (modes/bomb, flags, kill)
func _free_mode_ctrls() -> void:
	if _bomb_ctrl != null and is_instance_valid(_bomb_ctrl):
		_bomb_ctrl.queue_free()
	_bomb_ctrl = null
	if _flags_ctrl != null and is_instance_valid(_flags_ctrl):
		_flags_ctrl.queue_free()
	_flags_ctrl = null
	if _kill_ctrl != null and is_instance_valid(_kill_ctrl):
		_kill_ctrl.queue_free()
	_kill_ctrl = null
	if _fortress_ctrl != null and is_instance_valid(_fortress_ctrl):
		_fortress_ctrl.queue_free()
	_fortress_ctrl = null
	if _extra_ctrl != null and is_instance_valid(_extra_ctrl):
		_extra_ctrl.queue_free()
	_extra_ctrl = null

func _setup_bomb_mode() -> void:
	_free_mode_ctrls()
	_bomb_ctrl = BombControllerScript.new()
	add_child(_bomb_ctrl)
	_bomb_ctrl.setup(self, match_options)

func _setup_flags_mode() -> void:
	_free_mode_ctrls()
	_flags_ctrl = FlagsControllerScript.new()
	add_child(_flags_ctrl)
	_flags_ctrl.setup(self, match_options)

func _setup_kill_mode() -> void:
	_free_mode_ctrls()
	_kill_ctrl = KillControllerScript.new()
	add_child(_kill_ctrl)
	_kill_ctrl.setup(self, match_options)

func _setup_fortress_mode() -> void:
	_free_mode_ctrls()
	_fortress_ctrl = FortressControllerScript.new()
	add_child(_fortress_ctrl)
	_fortress_ctrl.setup(self, match_options)

func _setup_extra_mode(ctrl_script: Script) -> void:
	_free_mode_ctrls()
	_extra_ctrl = ctrl_script.new()
	add_child(_extra_ctrl)
	_extra_ctrl.setup(self, match_options)

func get_mode_ai_target(unit: Node3D) -> Dictionary:
	if match_mode == "bomb" and _bomb_ctrl != null and is_instance_valid(_bomb_ctrl):
		return _bomb_ctrl.get_ai_target(unit)
	if match_mode == "flags" and _flags_ctrl != null and is_instance_valid(_flags_ctrl):
		return _flags_ctrl.get_ai_target(unit)
	if match_mode == "kill" and _kill_ctrl != null and is_instance_valid(_kill_ctrl):
		return _kill_ctrl.get_ai_target(unit)
	if match_mode == "fortress" and _fortress_ctrl != null and is_instance_valid(_fortress_ctrl):
		return _fortress_ctrl.get_ai_target(unit)
	if _extra_ctrl != null and is_instance_valid(_extra_ctrl) and _extra_ctrl.has_method("get_ai_target"):
		return _extra_ctrl.get_ai_target(unit)
	return {"active": false}

func get_bomb_ai_target(unit: Node3D) -> Dictionary:
	return get_mode_ai_target(unit)

# ------------------------------------------------------------------ Battle Royale
func _setup_battle_royale() -> void:
	var loot: String = String(match_options.get("loot", "normal"))
	if loot == "low":
		_max_crates = 22
		_crate_interval = 3.2
	elif loot == "high":
		_max_crates = 60
		_crate_interval = 0.9
	else:
		_max_crates = MAX_CRATES
		_crate_interval = 1.7
	_br_no_respawn = String(match_options.get("respawn", "off")) == "off"
	_airdrop_timer = 16.0
	# Loadout langsung di Battle Royale (tanpa perlu rakit di Pad):
	# 1) Bekali semua unit Pistol awal
	for u in get_tree().get_nodes_in_group("units"):
		if is_instance_valid(u) and not u.is_dead and u.has_method("equip_weapon"):
			u.equip_weapon("pistol")
	# 2) Sebar peti senjata langsung (Pistol, Bazooka, Heavy Cannon) di seluruh pulau luas
	var w_count: int = 12 if loot == "low" else (26 if loot == "high" else 18)
	var w_pool: Array = ["pistol", "bazooka", "bazooka", "heavy"]
	for _i in range(w_count):
		var wp: Vector2 = _random_crate_point()
		var wk: String = String(w_pool[randi() % w_pool.size()])
		_spawn_weapon_crate_at(wp, wk)

	_storm = Node3D.new()
	_storm.set_script(StormZoneScript)
	add_child(_storm)
	_storm.setup(self, match_options)
	show_banner("BATTLE ROYALE PULAU LUAS! REBUT SENJATA & MASUK ZONA AMAN!")

func _free_storm() -> void:
	if _storm != null and is_instance_valid(_storm):
		_storm.queue_free()
	_storm = null
	if _hud != null and _hud.has_method("clear_storm"):
		_hud.clear_storm()

func storm_is_outside(pos: Vector3, margin: float = 0.0) -> bool:
	if _storm == null or not is_instance_valid(_storm):
		return false
	var o: bool = _storm.ai_outside(pos, margin)
	return o

func get_storm_center() -> Vector3:
	if _storm == null or not is_instance_valid(_storm):
		return Vector3.ZERO
	var c: Vector2 = _storm.ai_center()
	return Vector3(c.x, get_ground_height(c.x, c.y), c.y)

func _spawn_initial_teams() -> void:
	_mabar_sync.reset()
	if MabarNet.is_online() and MabarNet.is_spectator:
		is_spectating = true
	var local_team: int = _mabar_sync.get_local_team()
	var local_slot: int = _mabar_sync.get_local_slot(TEAM_SQUAD_SIZE, local_team)
	var remote_slots: Dictionary = _mabar_sync.get_remote_slots(TEAM_SQUAD_SIZE)
	for t in range(NUM_TEAMS):
		for slot in range(TEAM_SQUAD_SIZE):
			var u_role: String = String(SQUAD_ROLES[slot % SQUAD_ROLES.size()])
			var is_player: bool = (not is_spectating and t == local_team and slot == local_slot)
			var u := spawn_unit(t, get_spawn_point(t, slot), is_player, u_role)
			if is_player:
				_active_player = u
			_mabar_sync.register_unit(u, t, slot, is_player, remote_slots)

func spawn_unit(team_id: int, pos: Vector3, player_ctrl: bool, unit_role: String = "soldier") -> Node3D:
	var unit := CharacterBody3D.new()
	unit.set_script(UnitScript)
	unit.team = team_id
	unit.role = unit_role
	unit.is_player_controlled = player_ctrl
	_entities_root.add_child(unit)
	unit.global_position = Vector3(pos.x, get_ground_height(pos.x, pos.z), pos.z)
	if match_mode == "kill" and _kill_ctrl != null and is_instance_valid(_kill_ctrl):
		_kill_ctrl.on_unit_spawned(unit)
	if _extra_ctrl != null and is_instance_valid(_extra_ctrl) and _extra_ctrl.has_method("on_unit_spawned"):
		_extra_ctrl.on_unit_spawned(unit)
	return unit

# titik spawn 4 pasukan di depan markas (formasi 2x2 rapi tanpa bertumpuk)
func get_spawn_point(team_id: int, slot: int = 0) -> Vector3:
	var b: Vector2 = base_xz(team_id)
	var d: Vector2 = team_dir(team_id)
	var perp := Vector2(-d.y, d.x)
	var fwd: float = 8.8
	var side: float = 0.0
	if slot == 0:
		side = -3.4
	elif slot == 1:
		side = 3.4
	elif slot == 2:
		fwd = 12.2
		side = -2.2
	else:
		fwd = 12.2
		side = 2.2
	var p: Vector2 = b + d * fwd + perp * side
	return Vector3(p.x, get_ground_height(p.x, p.y), p.y)

func _random_crate_point() -> Vector2:
	for i in range(30):
		var x: float = randf_range(-_terrain.hx + 9.0, _terrain.hx - 9.0)
		var z: float = randf_range(-_terrain.hz + 9.0, _terrain.hz - 9.0)
		if is_free_point(x, z):
			return Vector2(x, z)
	return Vector2(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0))

func _crate_point_near_base(team_id: int) -> Vector2:
	var b: Vector2 = base_xz(team_id)
	var d: Vector2 = team_dir(team_id)
	var perp := Vector2(-d.y, d.x)
	for i in range(20):
		var p: Vector2 = b + d * randf_range(9.0, 19.0) + perp * randf_range(-10.0, 10.0)
		if is_free_point(p.x, p.y):
			return p
	return _random_crate_point()

func _pick_variant_crate_type() -> String:
	var r := randf()
	if r < 0.50:
		return "normal"
	elif r < 0.66:
		return "health"
	elif r < 0.79:
		return "shield"
	elif r < 0.90:
		return "turbo"
	else:
		return "bomb"

func _spawn_crate_near(team_id: int) -> void:
	var p: Vector2 = _crate_point_near_base(team_id)
	var ctype := "health" if randf() < 0.22 else "normal"
	_spawn_crate_at(p, ctype)

var _crate_cid_seq: int = 0
# Mabar (Tamu): nilai HUD yang dikirim Host agar sama di semua pemain
var net_counts: Array = []
var net_rq: Array = []
var net_respawn_delay: float = 10.0

func _is_net_guest() -> bool:
	return _mabar_sync != null and MabarNet.is_online() and _mabar_sync.is_guest()

# unit boneka yang disembunyikan (mati menurut Host) dianggap mati di sisi Tamu
func _net_ghost(u: Node) -> bool:
	return u.is_remote_player and not u.visible and _is_net_guest()

# cid = id peti (Host menetapkan; Tamu memakai id dari Host agar 1:1). on_ground = langsung mendarat (rekonsiliasi).
func spawn_synced_crate(p: Vector2, ctype: String = "normal", cid: int = -1, on_ground: bool = false, wkind: String = "") -> Node3D:
	var crate := Node3D.new()
	crate.set_script(CrateScript)
	crate.crate_type = ctype
	crate.is_golden = (ctype == "golden")
	if ctype == "weapon" and wkind != "":
		crate.weapon_kind = wkind
	if cid < 0:
		_crate_cid_seq += 1
		cid = _crate_cid_seq
	crate.net_cid = cid
	_entities_root.add_child(crate)
	var drop_h: float = 38.0 if ctype == "weapon" else 14.0
	var gy: float = get_ground_height(p.x, p.y)
	crate.global_position = Vector3(p.x, gy if on_ground else gy + drop_h, p.y)
	if on_ground:
		crate.land_instantly()
	return crate

func _spawn_crate_at(p: Vector2, ctype: String = "normal") -> void:
	var c: Node3D = spawn_synced_crate(p, ctype)
	if _mabar_sync != null:
		_mabar_sync.notify_crate_spawned(p, ctype, c.net_cid, "")

# Mabar: daftar peti "lepas" (di tanah/jatuh, tidak dibawa, tidak di pad) untuk snapshot Host
func get_loose_crates_snapshot() -> Array:
	var out: Array = []
	for c in get_tree().get_nodes_in_group("crates"):
		if not is_instance_valid(c) or c.net_cid < 0 or c.is_carried or c.is_on_pad:
			continue
		out.append([c.net_cid, snappedf(c.global_position.x, 0.1), snappedf(c.global_position.z, 0.1), String(c.crate_type), String(c.weapon_kind)])
	return out

# Mabar (Tamu): samakan peti lepas dengan daftar Host — tambah yang kurang, buang yang sudah tidak ada di Host
func reconcile_crates(host_list: Array) -> void:
	var want: Dictionary = {}
	for it in host_list:
		if it is Array and it.size() >= 5:
			want[int(it[0])] = it
	var have: Dictionary = {}
	for c in get_tree().get_nodes_in_group("crates"):
		if is_instance_valid(c) and c.net_cid >= 0:
			have[int(c.net_cid)] = c
	for cid in want.keys():
		if not have.has(cid):
			var it2: Array = want[cid]
			spawn_synced_crate(Vector2(float(it2[1]), float(it2[2])), String(it2[3]), int(cid), true, String(it2[4]))
	for cid in have.keys():
		if want.has(cid):
			continue
		var lc: Node3D = have[cid]
		if not lc.is_carried and not lc.is_on_pad:
			lc.queue_free()

# Mabar (Tamu): buat unit sesuai net id (boneka rekan/AI, atau unit milik sendiri setelah respawn)
func spawn_net_unit(team_id: int, slot: int, pos: Vector3, as_player: bool, role: String = "") -> Node3D:
	var u_role: String = role if role != "" else String(SQUAD_ROLES[slot % SQUAD_ROLES.size()])
	var u: Node3D = spawn_unit(team_id, pos, as_player, u_role)
	if as_player:
		_active_player = u
	return u
func _spawn_crate(force_golden: bool = false, allow_near_base: bool = true) -> void:
	if get_tree().get_nodes_in_group("crates").size() >= _max_crates:
		return
	_crate_spawn_count += 1
	var make_golden: bool = force_golden or (_crate_spawn_count % 9 == 0)

	if make_golden:
		var gp := Vector2(randf_range(-2.2, 2.2), randf_range(-2.2, 2.2))
		_spawn_crate_at(gp, "golden")
		if match_started and not force_golden:
			show_banner("GOLDEN CRATE JATUH DI BUKIT TENGAH ARENA!")
		return

	# sebagian peti jatuh dekat markas yang masih hidup agar ekonomi tiap tim tetap jalan
	if allow_near_base and randf() < 0.4:
		var alive_teams: Array = []
		for t in range(NUM_TEAMS):
			if bool(team_alive[t]):
				alive_teams.append(t)
		if not alive_teams.is_empty():
			var pick: int = int(alive_teams[randi() % alive_teams.size()])
			_spawn_crate_near(pick)
			return
	_spawn_crate_at(_random_crate_point(), _pick_variant_crate_type())

# Supply Drop: 4 peti senjata turun dengan parasut, satu per kuadran (di antara dua markas), isi SAMA agar adil
func _pick_airdrop_kind() -> String:
	if _airdrop_count <= 1:
		return "bazooka"   # drop pertama: semua tim langsung bersenjata
	var r: float = randf()
	if r < 0.30:
		return "pistol"
	elif r < 0.80:
		return "bazooka"
	return "heavy"

func _spawn_airdrop_wave() -> void:
	_airdrop_count += 1
	var kind: String = _pick_airdrop_kind()
	var radius: float = base_xz(0).length() * 0.62
	var dropped: int = 0
	for q in range(4):
		var ang: float = PI * 0.25 + float(q) * PI * 0.5
		var center := Vector2(cos(ang), sin(ang)) * radius
		for attempt in range(14):
			var p: Vector2 = center + Vector2(randf_range(-5.0, 5.0), randf_range(-5.0, 5.0)) * (1.0 + float(attempt) * 0.25)
			if is_free_point(p.x, p.y):
				_spawn_weapon_crate_at(p, kind)
				dropped += 1
				break
	if dropped > 0:
		var title: String = "HEAVY CANNON" if kind == "heavy" else kind.to_upper()
		show_banner("SUPPLY DROP! %d PETI %s TURUN DARI LANGIT" % [dropped, title])

func _spawn_weapon_crate_at(p: Vector2, kind: String) -> void:
	var c: Node3D = spawn_synced_crate(p, "weapon", -1, false, kind)
	if _mabar_sync != null:
		_mabar_sync.notify_crate_spawned(p, "weapon", c.net_cid, kind)

# peti tenggelam di danau -> Golden Crate dijatuhkan ulang di tengah
func on_crate_lost(was_golden: bool) -> void:
	if was_golden and match_started and not match_over:
		_spawn_crate(true)

# slot markas tetap berdasarkan warna tim di semua peta:
# 0 = Biru (Utara / N), 1 = Merah (Timur / E), 2 = Kuning (Selatan / S), 3 = Hijau (Barat / W)
func base_slot(team_id: int) -> int:
	return clampi(int(team_color_idx[clampi(team_id, 0, NUM_TEAMS - 1)]), 0, NUM_TEAMS - 1)

# posisi & arah markas dari definisi peta aktif mengikuti warna tim
func base_xz(team_id: int) -> Vector2:
	var slot: int = base_slot(team_id)
	if _terrain != null:
		return _terrain.base_xz(slot)
	var bl: Array = _map_def.get("bases", [])
	if slot >= 0 and slot < bl.size():
		return Vector2(float(bl[slot][0]), float(bl[slot][1]))
	return Vector2.ZERO

func team_dir(team_id: int) -> Vector2:
	return (Vector2.ZERO - base_xz(team_id)).normalized()

# ------------------------------------------------------------------ kueri medan (dipakai Unit, Crate, Projectile, Pad)
func get_ground_height(x: float, z: float) -> float:
	if _terrain == null:
		return 0.0
	var h: float = _terrain.height_at(x, z)
	return h

func get_surface_height(x: float, z: float) -> float:
	if _terrain == null:
		return 0.0
	var h: float = _terrain.surface_at(x, z)
	return h

func is_water_at(x: float, z: float) -> bool:
	if _terrain == null:
		return false
	var w: bool = _terrain.is_water(x, z)
	return w

func get_water_level() -> float:
	if _terrain == null:
		return -0.55
	return _terrain.water_y

func has_line_of_sight(from_pos: Vector3, to_pos: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	if space == null:
		return true
	var q := PhysicsRayQueryParameters3D.create(from_pos, to_pos, 2)
	var hit: Dictionary = space.intersect_ray(q)
	return hit.is_empty()

func get_base_hp(team_id: int) -> float:
	if team_id < 0 or team_id >= NUM_TEAMS:
		return 0.0
	return float(base_hp[team_id])

func heal_base(_team_id: int, _amount: float) -> void:
	# Basecamp tidak memiliki auto-heal: kerusakan markas bersifat permanen
	return

func add_player_xp(delta_xp: int, popup_pos: Vector3 = Vector3.ZERO) -> void:
	player_xp = maxi(0, player_xp + delta_xp)
	if popup_pos != Vector3.ZERO and delta_xp != 0:
		var txt := "+%d XP" % delta_xp if delta_xp > 0 else "%d XP" % delta_xp
		var col := Color(1.0, 0.90, 0.28) if delta_xp > 0 else Color(1.0, 0.35, 0.30)
		spawn_text_popup(popup_pos, txt, col)

func is_walkable(x: float, z: float) -> bool:
	if _terrain == null:
		return true
	var ok: bool = _terrain.is_land(x, z)
	return ok

func is_free_point(x: float, z: float) -> bool:
	if _terrain == null:
		return true
	var ok: bool = _terrain.is_free_point(x, z)
	return ok

func is_line_walkable(a: Vector3, b: Vector3) -> bool:
	if _terrain == null:
		return true
	var ok: bool = _terrain.line_walkable(a, b)
	return ok

func find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	if _terrain == null:
		return PackedVector3Array()
	var p: PackedVector3Array = _terrain.find_path(from, to)
	return p

func get_arena_half() -> Vector2:
	if _terrain == null:
		return Vector2(72.0, 51.0)
	return _terrain.arena_half()

# ------------------------------------------------------------------ loop
func _process(delta: float) -> void:
	_flag_phase += delta * 3.2
	for i in range(_flags.size()):
		if is_instance_valid(_flags[i]):
			_flags[i].rotation.y = sin(_flag_phase + i * 1.4) * 0.24
	if _water_mat != null:
		_water_mat.emission_energy_multiplier = 0.16 + 0.05 * sin(_flag_phase * 0.5)

	if _shake_strength > 0.01:
		_shake_strength = lerpf(_shake_strength, 0.0, 9.0 * delta)
	else:
		_shake_strength = 0.0

	if _active_mode != null and is_instance_valid(_active_mode):
		return
	if not match_started:
		_menu_orbit_angle += delta * 0.12
		_camera.position = Vector3(sin(_menu_orbit_angle) * 78.0, 58.0, cos(_menu_orbit_angle) * 78.0)
		_camera.look_at(Vector3(0, 2.0, 0), Vector3.UP)
		return

	if match_over:
		return

	var is_online_guest: bool = (_mabar_sync != null and _mabar_sync.is_guest())
	if not is_online_guest:
		_update_ai_diplomacy(delta)
		_crate_timer -= delta
		if _crate_timer <= 0.0:
			_crate_timer = _crate_interval
			_spawn_crate()

		if match_started:
			_airdrop_timer -= delta
			if _airdrop_timer <= 0.0:
				_airdrop_timer = randf_range(32.0, 42.0)
				_spawn_airdrop_wave()

		_update_neutral_npcs(delta)
		_update_respawn_queues(delta)
	if _mabar_sync != null:
		_mabar_sync.tick(delta)

	var cam_unit: Node3D = null
	if is_spectating:
		_spec_hud_acc += delta
		if _spec_hud_acc >= 0.45:
			_spec_hud_acc = 0.0
			_sync_spectator_hud()
		if _spec_cam_mode == "free":
			var gy_f: float = get_ground_height(_spec_free_pos.x, _spec_free_pos.z)
			_cam_ground = lerpf(_cam_ground, gy_f, minf(1.0, 4.0 * delta))
			var cam_h_f: float = 26.0 * _spec_free_zoom
			var cam_z_f: float = 21.0 * _spec_free_zoom
			var cam_off_f := Vector3(sin(_cam_yaw) * cam_z_f, 0.0, cos(_cam_yaw) * cam_z_f)
			var target_cam_f := Vector3(_spec_free_pos.x + cam_off_f.x, cam_h_f + _cam_ground * 0.5, _spec_free_pos.z + cam_off_f.z)
			if _cam_snap:
				_camera.position = target_cam_f
				_cam_snap = false
			else:
				_camera.position = _camera.position.lerp(target_cam_f, 1.0 - exp(-6.5 * delta))
			_camera.look_at(Vector3(_spec_free_pos.x, gy_f + 0.5, _spec_free_pos.z), Vector3.UP)
		elif _spec_cam_mode == "host":
			var hu: Node3D = _mabar_sync.get_host_active_unit() if _mabar_sync != null else null
			if hu != null and is_instance_valid(hu) and not hu.is_dead:
				if _spectate_target != hu:
					_spectate_target = hu
					_sync_spectator_hud()
			elif _spectate_target == null or not is_instance_valid(_spectate_target) or _spectate_target.is_dead or _net_ghost(_spectate_target):
				_pick_spectate_target(0)
			cam_unit = _spectate_target
		else:
			if _spectate_target == null or not is_instance_valid(_spectate_target) or _spectate_target.is_dead or _net_ghost(_spectate_target):
				_pick_spectate_target(0)
			cam_unit = _spectate_target
	elif _active_player != null and is_instance_valid(_active_player):
		cam_unit = _active_player
	elif _player_eliminated_prompt:
		if _spectate_target == null or not is_instance_valid(_spectate_target) or _spectate_target.is_dead or _net_ghost(_spectate_target):
			_pick_spectate_target(0)
		cam_unit = _spectate_target

	if cam_unit != null and is_instance_valid(cam_unit):
		var shake_off := Vector3(
			randf_range(-_shake_strength, _shake_strength),
			randf_range(-_shake_strength * 0.6, _shake_strength * 0.6),
			randf_range(-_shake_strength, _shake_strength)
		)
		var pp: Vector3 = cam_unit.global_position
		_cam_ground = lerpf(_cam_ground, pp.y, minf(1.0, 3.0 * delta))
		var cam_h: float = 24.0 if is_spectating else 21.0
		var cam_z: float = 20.0 if is_spectating else 17.5
		var cam_off := Vector3(sin(_cam_yaw) * cam_z, 0.0, cos(_cam_yaw) * cam_z)
		var target_cam := Vector3(pp.x + cam_off.x, cam_h + _cam_ground * 0.7, pp.z + cam_off.z) + shake_off
		if _cam_snap:
			_camera.position = target_cam
			_cam_snap = false
		else:
			_camera.position = _camera.position.lerp(target_cam, 1.0 - exp(-4.2 * delta))
		_camera.look_at(pp + Vector3(0, 0.5, 0), Vector3.UP)

	var weapon_name := "none"
	var ammo := 0
	if _active_player != null and is_instance_valid(_active_player):
		weapon_name = _active_player.weapon
		ammo = _active_player.ammo

	var a_q: int = _active_player.armor_queue.size() if (_active_player != null and is_instance_valid(_active_player)) else 0
	var w_q: int = _active_player.weapon_queue.size() if (_active_player != null and is_instance_valid(_active_player)) else 0
	_hud.update_hud(
		base_hp,
		_unit_counts(),
		weapon_name,
		ammo,
		blue_order_attack,
		player_xp,
		a_q,
		w_q
	)
	if _hud.has_method("update_squad_status"):
		var sq_alive: Array = []
		for u in get_tree().get_nodes_in_group("units"):
			if is_instance_valid(u) and not u.is_dead and int(u.team) == 0 and not _net_ghost(u):
				sq_alive.append({
					"is_player": (u == _active_player),
					"role": String(u.role) if String(u.role) != "" else "SOLDIER",
					"hp": u.hp,
					"max_hp": u.max_hp,
					"xp": int(u.unit_xp) + (player_xp if u == _active_player else 0),
					"weapon": String(u.weapon),
				})
		sq_alive.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return bool(a["is_player"]) and not bool(b["is_player"])
		)
		if _is_net_guest() and net_rq.size() == 4:
			var fake_q: Array = []
			for qi in range(int((net_rq[0] as Array)[0])):
				fake_q.append("soldier")
			_hud.update_squad_status(sq_alive, fake_q, float((net_rq[0] as Array)[1]), net_respawn_delay)
		else:
			_hud.update_squad_status(sq_alive, _respawn_queues[0], float(_respawn_timers[0]), _respawn_delay())

	_radar_timer -= delta
	if _radar_timer <= 0.0:
		_radar_timer = 0.08
		_push_radar_snapshot()

func _unit_counts() -> Array:
	if _is_net_guest() and net_counts.size() == 4:
		return net_counts
	var counts: Array = [0, 0, 0, 0]
	for u in get_tree().get_nodes_in_group("units"):
		if is_instance_valid(u) and not u.is_dead:
			var t: int = u.team
			if t >= 0 and t < NUM_TEAMS:
				counts[t] = int(counts[t]) + 1
	return counts

func _push_radar_snapshot() -> void:
	var p_pos := Vector2.ZERO
	var p_face := Vector2(0.0, -1.0)
	var focus_u: Node3D = _spectate_target if is_spectating else _active_player
	if is_spectating and _spec_cam_mode == "free":
		p_pos = Vector2(_spec_free_pos.x, _spec_free_pos.z)
		p_face = Vector2(-sin(_cam_yaw), -cos(_cam_yaw)).normalized()
	elif focus_u != null and is_instance_valid(focus_u):
		p_pos = Vector2(focus_u.global_position.x, focus_u.global_position.z)
		var f3: Vector3 = focus_u._facing
		if f3.length_squared() > 0.001:
			p_face = Vector2(f3.x, f3.z).normalized()
	var udata: Array = []
	for u in get_tree().get_nodes_in_group("units"):
		if is_instance_valid(u) and not u.is_dead:
			udata.append({
				"x": u.global_position.x,
				"z": u.global_position.z,
				"team": u.team,
				"tank": u.is_tank,
				"player": u == focus_u,
			})
	var cdata: Array = []
	for c in get_tree().get_nodes_in_group("crates"):
		if is_instance_valid(c) and not c.is_carried and not c.is_on_pad:
			cdata.append({
				"x": c.global_position.x,
				"z": c.global_position.z,
				"golden": c.is_golden,
				"type": c.crate_type,
			})
	var ndata: Array = []
	for n in get_tree().get_nodes_in_group("neutral_npcs"):
		if is_instance_valid(n) and not n.is_dead:
			ndata.append({"x": n.global_position.x, "z": n.global_position.z, "type": n.npc_type})
	var tdata: Array = []
	for tur in get_tree().get_nodes_in_group("turrets"):
		if is_instance_valid(tur) and not tur.is_dead:
			tdata.append({"x": tur.global_position.x, "z": tur.global_position.z, "team": tur.team})
	_hud.update_radar(udata, cdata, p_pos, p_face, ndata, tdata)

func _on_colors_changed(player_idx: int, enemy_idx: int) -> void:
	player_color_idx = player_idx
	enemy_color_idx = enemy_idx if enemy_idx != player_idx else TeamColors.enemy_for(player_idx)
	_assign_team_colors()
	_hud.set_team_colors(team_color_idx)
	if not match_started:
		_build_team_objects()  # pratinjau warna markas & pad di latar menu (medan tidak dibangun ulang)

func is_match_active() -> bool:
	return match_started and not match_over

func get_ai_speed_mult() -> float:
	if current_difficulty == "easy":
		return 0.78
	elif current_difficulty == "hard":
		return 1.15
	return 1.0

func get_ai_fire_mult() -> float:
	if current_difficulty == "easy":
		return 1.4
	elif current_difficulty == "hard":
		return 0.78
	return 1.0

func play_sfx(sfx_name: String, vol_offset_db: float = 0.0) -> void:
	if _sfx != null and _sfx.has_method("play"):
		_sfx.play(sfx_name, vol_offset_db)

func add_camera_shake(amount: float) -> void:
	_shake_strength = minf(_shake_strength + amount, 1.2)

func spawn_text_popup(world_pos: Vector3, text_str: String, color: Color) -> void:
	var lbl := Label3D.new()
	lbl.text = text_str
	lbl.font_size = 42
	lbl.outline_size = 8
	lbl.modulate = color
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(lbl)
	lbl.global_position = world_pos

	var tw := lbl.create_tween()
	tw.tween_property(lbl, "global_position", world_pos + Vector3(0, 1.7, 0), 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.72)
	tw.tween_callback(lbl.queue_free)

func spawn_damage_popup(world_pos: Vector3, amount: int, color: Color) -> void:
	var lbl := Label3D.new()
	lbl.text = "-%d" % amount
	lbl.font_size = 44
	lbl.outline_size = 8
	lbl.modulate = color
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(lbl)
	lbl.global_position = world_pos

	var tw := lbl.create_tween()
	tw.tween_property(lbl, "global_position", world_pos + Vector3(0, 1.5, 0), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.55)
	tw.tween_callback(lbl.queue_free)

func get_joystick_vector() -> Vector2:
	if _hud != null:
		var jv: Vector2 = _hud.joystick_vector
		if absf(_cam_yaw) > 0.001 and jv.length_squared() > 0.0001:
			return jv.rotated(-_cam_yaw)
		return jv
	return Vector2.ZERO

func get_team_pad(team_id: int) -> Node3D:
	if team_id < 0 or team_id >= NUM_TEAMS:
		return null
	var p = _pads[team_id]
	if p != null and is_instance_valid(p):
		return p
	return null

func is_blue_order_attack() -> bool:
	return blue_order_attack or blue_order == "attack" or blue_order == "raid"

func get_blue_order() -> String:
	return blue_order

func get_active_player() -> Node3D:
	return _active_player

func get_team_unit_count(team_id: int) -> int:
	var count := 0
	for u in get_tree().get_nodes_in_group("units"):
		if is_instance_valid(u) and not u.is_dead and u.team == team_id and not _net_ghost(u):
			count += 1
	return count

# ------------------------------------------------------------------ diplomasi AI (dendam, random rival & anti-keroyokan)
# ------------------------------------------------------------------ NPC Netral Arena (Cargo Bot, Boss Tengah, Scrap Thief)
func _count_neutral_type(ntype: String) -> int:
	var cnt := 0
	for n in get_tree().get_nodes_in_group("neutral_npcs"):
		if is_instance_valid(n) and not n.is_dead and n.npc_type == ntype:
			cnt += 1
	return cnt

func _spawn_neutral_npc(ntype: String, pos: Vector3) -> void:
	var npc := CharacterBody3D.new()
	npc.set_script(NeutralNpcScript)
	npc.npc_type = ntype
	_entities_root.add_child(npc)
	npc.global_position = pos

func _update_neutral_npcs(delta: float) -> void:
	_npc_spawn_timer -= delta
	if _npc_spawn_timer <= 0.0:
		_npc_spawn_timer = randf_range(24.0, 32.0)
		if _count_neutral_type("cargo") == 0:
			var p := _random_crate_point()
			_spawn_neutral_npc("cargo", Vector3(p.x, get_ground_height(p.x, p.y), p.y))
			show_banner("CARGO BOT MELINTAS! TEMBAK UNTUK REBUT PETI SKILL!")
		elif _count_neutral_type("thief") == 0:
			var pt := _random_crate_point()
			_spawn_neutral_npc("thief", Vector3(pt.x, get_ground_height(pt.x, pt.y), pt.y))

	if _count_neutral_type("boss") == 0:
		_boss_spawn_timer -= delta
		if _boss_spawn_timer <= 0.0:
			_boss_spawn_timer = 55.0
			_spawn_neutral_npc("boss", Vector3(0.0, get_ground_height(0.0, 0.0), 0.0))
			show_banner("BOSS MEGA WELDER MUNCUL DI TENGAH ARENA!")

func on_neutral_npc_died(ntype: String, pos: Vector3, killer_team: int) -> void:
	spawn_explosion_fx(pos + Vector3(0, 1.2, 0), 2.8 if ntype == "boss" else 1.9, Color(1.0, 0.55, 0.12))
	play_sfx("explosion", 1.5 if ntype == "boss" else 0.0)
	if ntype == "cargo":
		for ctype in ["health", "shield", "turbo"]:
			var off := Vector2(randf_range(-2.6, 2.6), randf_range(-2.6, 2.6))
			_spawn_crate_at(Vector2(pos.x, pos.z) + off, ctype)
		if killer_team == 0:
			add_player_xp(40, pos + Vector3(0, 2.8, 0))
		show_banner("CARGO BOT JATUH! REBUT PETI HEALTH, SHIELD & TURBO!")
	elif ntype == "boss":
		_boss_spawn_timer = 55.0
		for i in range(2):
			var off := Vector2(randf_range(-2.4, 2.4), randf_range(-2.4, 2.4))
			_spawn_crate_at(Vector2(pos.x, pos.z) + off, "golden")
		if killer_team >= 0 and killer_team < NUM_TEAMS:
			for u in get_tree().get_nodes_in_group("units"):
				if is_instance_valid(u) and not u.is_dead and u.team == killer_team:
					u.activate_shield(100.0, 12.0)
			var kname := TeamColors.short_name(int(team_color_idx[killer_team])).to_upper()
			show_banner("BOSS KALAH! TIM %s DAPAT 2 GOLDEN CRATE + SHIELD!" % kname)
		if killer_team == 0:
			stats.add("boss_kills")
			add_player_xp(80, pos + Vector3(0, 3.2, 0))
	elif ntype == "thief":
		_spawn_crate_at(Vector2(pos.x, pos.z), "health")
		if killer_team == 0:
			add_player_xp(30, pos + Vector3(0, 2.5, 0))

func _init_ai_diplomacy() -> void:
	_team_grudge.clear()
	for i in range(NUM_TEAMS):
		_team_grudge.append([0.0, 0.0, 0.0, 0.0])
	_ai_target_team = [-1, -1, -1, -1]
	_ai_target_timer = [0.0, 0.0, 0.0, 0.0]
	# Pilih target awal secara acak untuk bot 1, 2, 3 agar langsung saling serang & tidak 1v3 ke player
	var order: Array = [1, 2, 3]
	order.shuffle()
	for t_val in order:
		var ti: int = int(t_val)
		_ai_target_team[ti] = _choose_ai_target(ti)
		_ai_target_timer[ti] = randf_range(16.0, 26.0)

func record_aggro(victim_team: int, attacker_team: int, amount: float) -> void:
	if match_over or not match_started:
		return
	if victim_team < 0 or victim_team >= NUM_TEAMS or attacker_team < 0 or attacker_team >= NUM_TEAMS:
		return
	if victim_team == attacker_team or not bool(team_alive[victim_team]) or not bool(team_alive[attacker_team]):
		return
	if _team_grudge.size() < NUM_TEAMS:
		return
	var row: Array = _team_grudge[victim_team]
	var next_val: float = minf(260.0, float(row[attacker_team]) + amount)
	row[attacker_team] = next_val
	# Jika dendam ke penyerang ini tinggi dan melebihi dendam target lama -> langsung balas dendam!
	if victim_team != 0:
		var cur_t: int = int(_ai_target_team[victim_team])
		var cur_g: float = float(row[cur_t]) if (cur_t >= 0 and cur_t < NUM_TEAMS) else 0.0
		if cur_t < 0 or not bool(team_alive[cur_t]) or (next_val >= 42.0 and next_val > cur_g + 16.0):
			_ai_target_team[victim_team] = attacker_team
			_ai_target_timer[victim_team] = randf_range(18.0, 28.0)

func _count_ai_targeting(target_team: int, exclude_team: int = -1) -> int:
	var cnt: int = 0
	for t in range(1, NUM_TEAMS):
		if t == exclude_team or not bool(team_alive[t]):
			continue
		if int(_ai_target_team[t]) == target_team:
			cnt += 1
	return cnt

func _choose_ai_target(team_id: int) -> int:
	var candidates: Array = []
	for t in range(NUM_TEAMS):
		if t != team_id and bool(team_alive[t]):
			candidates.append(t)
	if candidates.is_empty():
		return -1
	if candidates.size() == 1:
		return int(candidates[0])

	var row: Array = _team_grudge[team_id] if team_id < _team_grudge.size() else [0.0, 0.0, 0.0, 0.0]
	var weights: Array = []
	var total_w: float = 0.0
	for c_val in candidates:
		var ct: int = int(c_val)
		var grudge: float = float(row[ct])
		# Bobot dasar acak + faktor dendam
		var w: float = 1.0 + (grudge / 30.0)
		# Anti-keroyokan (anti-dogpile): jika tim ct sudah ditarget AI lain, kurangi bobotnya drastis
		var already_targeted: int = _count_ai_targeting(ct, team_id)
		if already_targeted > 0:
			if ct == 0 and grudge < 55.0:
				# Jangan keroyok player (tim 0) kecuali player sendiri yang memancing dendam berat!
				w *= 0.10
			else:
				w *= pow(0.32, float(already_targeted))
		# Sedikit dorongan agar sesama AI aktif saling serang markas
		if ct != 0 and grudge < 15.0:
			w *= 1.25
		# Bonus kecil untuk markas yang sudah sekarat agar pertarungan antar-AI cepat tuntas
		if float(base_hp[ct]) < BASE_MAX_HP * 0.45:
			w *= 1.35
		w = maxf(w, 0.05)
		weights.append(w)
		total_w += w

	var roll: float = randf() * total_w
	var acc: float = 0.0
	for i in range(candidates.size()):
		acc += float(weights[i])
		if roll <= acc:
			return int(candidates[i])
	return int(candidates[candidates.size() - 1])

func _update_ai_diplomacy(delta: float) -> void:
	if _team_grudge.size() < NUM_TEAMS:
		return
	# Peluruhan dendam perlahan tiap detik agar target tetap dinamis
	for i in range(NUM_TEAMS):
		var row: Array = _team_grudge[i]
		for j in range(NUM_TEAMS):
			var g: float = float(row[j])
			if g > 0.0:
				row[j] = maxf(0.0, g - 3.5 * delta)
	# Rotasi target berkala atau ganti instan jika target sudah hancur
	for t in range(1, NUM_TEAMS):
		if not bool(team_alive[t]):
			_ai_target_team[t] = -1
			continue
		var cur: int = int(_ai_target_team[t])
		_ai_target_timer[t] = float(_ai_target_timer[t]) - delta
		if cur < 0 or not bool(team_alive[cur]) or float(_ai_target_timer[t]) <= 0.0:
			_ai_target_team[t] = _choose_ai_target(t)
			_ai_target_timer[t] = randf_range(18.0, 30.0)

func get_ai_target_team(team_id: int) -> int:
	if team_id <= 0 or team_id >= NUM_TEAMS:
		return -1
	var cur: int = int(_ai_target_team[team_id])
	if cur >= 0 and cur < NUM_TEAMS and bool(team_alive[cur]):
		return cur
	var picked: int = _choose_ai_target(team_id)
	_ai_target_team[team_id] = picked
	return picked

# ------------------------------------------------------------------ markas hancur / kondisi menang
func damage_base(team_id: int, amount: float, attacker_team: int = -1) -> void:
	if match_over or not match_started:
		return
	if _is_net_guest():
		return
	if team_id < 0 or team_id >= NUM_TEAMS or not bool(team_alive[team_id]):
		return
	if (match_mode == "bomb" and attacker_team != -99) or (match_mode == "tank" and String(match_options.get("rule", "duel")) != "siege") or match_mode in ["flags", "kill", "fortress", "koth", "zombie", "bossraid"]:
		return
	if attacker_team >= 0 and attacker_team != team_id:
		record_aggro(team_id, attacker_team, amount * 1.6)

	var bxz: Vector2 = base_xz(team_id)
	var base_pos := Vector3(bxz.x, get_ground_height(bxz.x, bxz.y) + 5.2, bxz.y)
	spawn_damage_popup(base_pos, int(roundf(amount)), Color(1.0, 0.55, 0.15))

	# getar & suara hanya jika serangan terjadi dekat pemain (map luas, 4 tim)
	var near_player := true
	if _active_player != null and is_instance_valid(_active_player):
		near_player = _active_player.global_position.distance_to(base_pos) < 48.0
	if near_player:
		add_camera_shake(0.32)
		play_sfx("explosion", -2.0)

	base_hp[team_id] = maxf(0.0, float(base_hp[team_id]) - amount)
	var hp_ratio := clampf(float(base_hp[team_id]) / BASE_MAX_HP, 0.0, 1.0)
	var target_flag_y := lerpf(FLAG_BOT_Y, FLAG_TOP_Y, hp_ratio)

	# Lower the team flag proportionally to remaining HP with a hit jolt
	if team_id < _flags.size() and _flags[team_id] != null and is_instance_valid(_flags[team_id]):
		var fp: Node3D = _flags[team_id]
		var ftw := fp.create_tween()
		ftw.tween_property(fp, "position:y", target_flag_y, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		ftw.parallel().tween_property(fp, "rotation:z", -0.22 * (1.0 - hp_ratio), 0.25)

	if float(base_hp[team_id]) <= 0.0:
		if attacker_team >= 0 and attacker_team < NUM_TEAMS and attacker_team != team_id:
			_team_bases_destroyed[attacker_team] = int(_team_bases_destroyed[attacker_team]) + 1
		if attacker_team >= 0 and attacker_team != team_id and _mabar_sync != null and _mabar_sync.has_method("record_host_base_destroyed"):
			_mabar_sync.record_host_base_destroyed(attacker_team)
		if attacker_team == 0 and team_id != 0:
			stats.add("bases_destroyed")
			add_player_xp(100, base_pos + Vector3(0, 1.5, 0))
		_eliminate_team(team_id)

func sync_remote_base_destroyed(team_id: int) -> void:
	if team_id < 0 or team_id >= NUM_TEAMS or not bool(team_alive[team_id]):
		return
	_eliminate_team(team_id)

func _eliminate_team(team_id: int) -> void:
	base_hp[team_id] = 0.0
	team_alive[team_id] = false
	if not _team_elim_order.has(team_id):
		_team_elim_order.append(team_id)
	if team_id >= 0 and team_id < _respawn_queues.size():
		(_respawn_queues[team_id] as Array).clear()
		_respawn_timers[team_id] = 0.0

	var base_node = _bases[team_id]
	if base_node != null and is_instance_valid(base_node):
		base_node.remove_from_group("bases")
		var bpos: Vector3 = base_node.global_position
		var tcol: Color = get_team_palette(team_id)["main"]
		# Drop flag completely to bottom, then trigger dramatic chain-explosion & collapse!
		if team_id < _flags.size() and _flags[team_id] != null and is_instance_valid(_flags[team_id]):
			var fp: Node3D = _flags[team_id]
			var drop_tw := fp.create_tween()
			drop_tw.tween_property(fp, "position:y", FLAG_BOT_Y, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			drop_tw.parallel().tween_property(fp, "rotation:z", -0.55, 0.28)
			drop_tw.tween_callback(func():
				if is_instance_valid(self):
					_spawn_base_destruction_fx(bpos, tcol)
				if is_instance_valid(base_node):
					var tw: Tween = base_node.create_tween().set_parallel(true)
					tw.tween_property(base_node, "position:y", base_node.position.y - 5.0, 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
					tw.tween_property(base_node, "rotation:z", 0.28, 1.5)
			)
		else:
			_spawn_base_destruction_fx(bpos, tcol)
			var tw: Tween = base_node.create_tween()
			tw.tween_property(base_node, "position:y", base_node.position.y - 5.0, 1.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	var pad = _pads[team_id]
	if pad != null and is_instance_valid(pad):
		for c in get_tree().get_nodes_in_group("crates"):
			if is_instance_valid(c) and c.pad_owner == pad:
				c.queue_free()
		pad.queue_free()
	_pads[team_id] = null

	for u in get_tree().get_nodes_in_group("units"):
		if is_instance_valid(u) and not u.is_dead and u.team == team_id:
			u.eliminate()
	for tur in get_tree().get_nodes_in_group("turrets"):
		if is_instance_valid(tur) and not tur.is_dead and tur.team == team_id:
			tur.queue_free()

	play_sfx("explosion", 3.0)
	add_camera_shake(0.8)
	show_banner("MARKAS %s HANCUR!" % TeamColors.short_name(int(team_color_idx[team_id])).to_upper())
	_check_victory()

func spawn_explosion_fx(pos: Vector3, rad: float = 2.4, tint: Color = Color(1.0, 0.45, 0.08)) -> void:
	var fx := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = rad
	sph.height = rad * 2.0
	sph.radial_segments = 12
	sph.rings = 8
	fx.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.92)
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = 1.65
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fx.material_override = mat
	add_child(fx)
	fx.global_position = pos
	var tw := fx.create_tween()
	tw.tween_property(fx, "scale", Vector3(2.2, 2.2, 2.2), 0.42)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.42)
	tw.tween_callback(fx.queue_free)

	# Expanding shockwave ring
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.7
	tor.outer_radius = 1.05
	ring.mesh = tor
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 0.85, 0.30, 0.85)
	rmat.emission_enabled = true
	rmat.emission = tint
	rmat.emission_energy_multiplier = 1.4
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = rmat
	add_child(ring)
	ring.global_position = Vector3(pos.x, pos.y - 0.5, pos.z)
	var rtw := ring.create_tween()
	rtw.tween_property(ring, "scale", Vector3(rad * 2.1, 1.0, rad * 2.1), 0.45)
	rtw.parallel().tween_property(rmat, "albedo_color:a", 0.0, 0.45)
	rtw.tween_callback(ring.queue_free)

	# Flying burning debris cubes
	for i in range(8):
		var d := MeshInstance3D.new()
		var db := BoxMesh.new()
		var sz := randf_range(0.28, 0.55)
		db.size = Vector3(sz, sz, sz)
		d.mesh = db
		var dmat := StandardMaterial3D.new()
		dmat.albedo_color = tint.lerp(Color(1.0, 0.85, 0.2), randf())
		dmat.emission_enabled = true
		dmat.emission = dmat.albedo_color
		dmat.emission_energy_multiplier = 1.2
		d.material_override = dmat
		add_child(d)
		d.global_position = pos
		var ang := randf() * TAU
		var dist := randf_range(2.2, rad * 2.6)
		var target := pos + Vector3(cos(ang) * dist, randf_range(1.0, 3.8), sin(ang) * dist)
		var dtw := d.create_tween()
		dtw.tween_property(d, "global_position", target, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		dtw.parallel().tween_property(d, "scale", Vector3(0.05, 0.05, 0.05), 0.55)
		dtw.tween_callback(d.queue_free)

func _spawn_base_destruction_fx(bpos: Vector3, team_col: Color) -> void:
	# Multi-stage chain explosions + team rubble + rising smoke
	spawn_explosion_fx(bpos + Vector3(0, 2.6, 0), 3.4, Color(1.0, 0.48, 0.10))
	for k in range(2):
		var delay := 0.18 * float(k + 1)
		var off := Vector3(randf_range(-2.2, 2.2), randf_range(1.6, 4.2), randf_range(-2.2, 2.2))
		var ctw := create_tween()
		ctw.tween_interval(delay)
		ctw.tween_callback(func():
			if is_instance_valid(self):
				spawn_explosion_fx(bpos + off, 2.5, Color(1.0, 0.62, 0.15))
		)
	# Team-colored fortress rubble & dark smoke puffs
	for i in range(10):
		var puff := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = randf_range(0.85, 1.55)
		sm.height = sm.radius * 2.0
		sm.radial_segments = 8
		sm.rings = 6
		puff.mesh = sm
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(0.14, 0.15, 0.18, 0.78) if i % 2 == 0 else Color(team_col.r, team_col.g, team_col.b, 0.85)
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		puff.material_override = pmat
		add_child(puff)
		puff.global_position = bpos + Vector3(randf_range(-2.0, 2.0), randf_range(1.0, 3.0), randf_range(-2.0, 2.0))
		var ptw := puff.create_tween()
		ptw.tween_property(puff, "global_position", puff.global_position + Vector3(randf_range(-2.5, 2.5), randf_range(4.5, 8.0), randf_range(-2.5, 2.5)), 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		ptw.parallel().tween_property(puff, "scale", Vector3(2.2, 2.2, 2.2), 1.3)
		ptw.parallel().tween_property(pmat, "albedo_color:a", 0.0, 1.3)
		ptw.tween_callback(puff.queue_free)

func _spawn_explosion(pos: Vector3) -> void:
	var fx := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 3.2
	sph.height = 6.4
	sph.radial_segments = 12
	sph.rings = 8
	fx.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.6, 0.12, 0.9)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.45, 0.05)
	mat.emission_energy_multiplier = 1.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fx.material_override = mat
	add_child(fx)
	fx.global_position = pos
	var tw := fx.create_tween()
	tw.tween_property(fx, "scale", Vector3(2.4, 2.4, 2.4), 0.55)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.55)
	tw.tween_callback(fx.queue_free)

func _check_victory() -> void:
	if match_over:
		return
	var alive_list: Array = []
	for t in range(NUM_TEAMS):
		if bool(team_alive[t]):
			alive_list.append(t)

	var my_team: int = _mabar_sync.get_local_team() if _mabar_sync != null else 0

	# Last Base Standing: jika tinggal 1 (atau 0) markas berdiri, pertandingan berakhir!
	if alive_list.size() <= 1:
		var winner_t: int = int(alive_list[0]) if alive_list.size() == 1 else 0
		var win_name: String = TeamColors.color_name(int(team_color_idx[winner_t])).to_upper()
		if winner_t == my_team and bool(team_alive[my_team]):
			VictoryShowcase.launch(self, TeamColors.palette(int(team_color_idx[my_team]))["main"], Color(1.0, 0.84, 0.18), 4)
			_finish_match("KEMENANGAN TIM %s!" % win_name, true, winner_t)
		else:
			_finish_match("TIM %s MENANG!" % win_name, false, winner_t)
		return

	# Jika markas player hancur tapi masih ada >= 2 tim bertarung -> tawarkan Spectator / Lobi / Main Lagi
	if not bool(team_alive[my_team]) and not (MabarNet.is_online() and MabarNet.is_spectator) and not is_spectating and not _player_eliminated_prompt:
		_player_eliminated_prompt = true
		_active_player = null
		play_sfx("defeat", 0.5)
		if _hud != null:
			_hud.show_match_result("MARKAS HANCUR - KALAH!", true)

func _alive_units_list() -> Array:
	var out: Array = []
	for u in get_tree().get_nodes_in_group("units"):
		if is_instance_valid(u) and not u.is_dead and not _net_ghost(u):
			out.append(u)
	return out

func _spectate_units_sorted() -> Array:
	var units: Array = _alive_units_list()
	if not MabarNet.is_online() or _mabar_sync == null:
		return units
	units.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		var ia: Dictionary = _mabar_sync.get_unit_owner_info(a)
		var ib: Dictionary = _mabar_sync.get_unit_owner_info(b)
		var pa: int = int(ia.get("priority", 2))
		var pb: int = int(ib.get("priority", 2))
		if pa != pb:
			return pa < pb
		if int(a.team) != int(b.team):
			return int(a.team) < int(b.team)
		return int(a.net_id) < int(b.net_id)
	)
	return units

func _pick_spectate_target(step: int) -> void:
	var units: Array = _spectate_units_sorted()
	if units.is_empty():
		_spectate_target = null
		return
	var idx: int = units.find(_spectate_target)
	if idx < 0:
		idx = 0
	else:
		idx = (idx + step + units.size()) % units.size()
	_spectate_target = units[idx]
	_sync_spectator_hud()

func _sync_spectator_hud() -> void:
	if not is_spectating or _hud == null:
		return
	if _spec_cam_mode == "free":
		var z_tag: String = "OVERVIEW" if _spec_free_zoom >= 1.85 else ("%d%%" % int(roundf(100.0 / _spec_free_zoom)))
		_hud.set_spectator_target_info("🗺️ FREE-CAM · %s" % z_tag, Color(0.18, 0.84, 1.0))
		return
	if _spectate_target == null or not is_instance_valid(_spectate_target):
		_hud.set_spectator_target_info("MENUNGGU UNIT...", Color(0.2, 0.85, 1.0))
		return
	var t_id: int = clampi(int(_spectate_target.team), 0, NUM_TEAMS - 1)
	var cname: String = TeamColors.short_name(int(team_color_idx[t_id])).to_upper()
	var role: String = " (TANK)" if _spectate_target.is_tank else ""
	var col: Color = get_team_palette(t_id)["main"]
	var lock_pfx: String = "🔒 " if _spec_cam_mode == "host" else ""
	if MabarNet.is_online() and _mabar_sync != null:
		var owner_info: Dictionary = _mabar_sync.get_unit_owner_info(_spectate_target)
		var kind: String = String(owner_info.get("kind", "BOT"))
		var pname: String = String(owner_info.get("name", ""))
		if kind == "HOST":
			var txt_h: String = "%s👑 HOST · %s · %s%s" % [lock_pfx, pname, cname, role] if pname != "" else ("%s👑 HOST · %s%s" % [lock_pfx, cname, role])
			_hud.set_spectator_target_info(txt_h, col)
		elif kind == "GUEST":
			var g_lbl: String = pname if pname != "" else "GUEST"
			_hud.set_spectator_target_info("%s🎮 %s · %s%s" % [lock_pfx, g_lbl, cname, role], col)
		else:
			_hud.set_spectator_target_info("%s🤖 BOT · %s%s" % [lock_pfx, cname, role], col)
	else:
		_hud.set_spectator_target_info("TIM %s%s" % [cname, role], col)

func _on_spectate_pressed() -> void:
	if match_over or not match_started:
		return
	is_spectating = true
	_player_eliminated_prompt = false
	_spec_cam_mode = "host" if MabarNet.is_online() else "unit"
	_pick_spectate_target(0)
	play_sfx("switch")
	if _hud != null:
		_hud.set_spectator_mode(true)
		_hud.set_spectator_cam_mode(_spec_cam_mode)
		_sync_spectator_hud()

func _cycle_spectate(step: int) -> void:
	if not is_spectating or match_over:
		return
	if _spec_cam_mode != "unit":
		_spec_cam_mode = "unit"
		if _hud != null:
			_hud.set_spectator_cam_mode("unit")
	_pick_spectate_target(step)
	play_sfx("switch")

func _on_spectate_cam_mode_changed(mode: String) -> void:
	if not is_spectating or match_over:
		return
	_spec_cam_mode = mode
	if mode == "free":
		if _spectate_target != null and is_instance_valid(_spectate_target):
			_spec_free_pos = Vector3(_spectate_target.global_position.x, 0.0, _spectate_target.global_position.z)
		else:
			_spec_free_pos = Vector3.ZERO
		var ah: Vector2 = get_arena_half()
		_spec_free_pos.x = clampf(_spec_free_pos.x, -ah.x, ah.x)
		_spec_free_pos.z = clampf(_spec_free_pos.z, -ah.y, ah.y)
		_spec_free_zoom = clampf(_spec_free_zoom, 0.65, 2.4)
	elif mode == "host" and _mabar_sync != null:
		var hu: Node3D = _mabar_sync.get_host_active_unit()
		if hu != null and is_instance_valid(hu) and not hu.is_dead:
			_spectate_target = hu
	if _hud != null:
		_hud.set_spectator_cam_mode(_spec_cam_mode)
	_sync_spectator_hud()
	play_sfx("switch")

func _on_spectate_free_pan(delta_screen: Vector2) -> void:
	if not is_spectating or _spec_cam_mode != "free" or match_over:
		return
	var move_speed: float = 0.055 * _spec_free_zoom
	var local_dx: float = -delta_screen.x * move_speed
	var local_dz: float = -delta_screen.y * move_speed
	var cy: float = cos(_cam_yaw)
	var sy: float = sin(_cam_yaw)
	_spec_free_pos.x += local_dx * cy + local_dz * sy
	_spec_free_pos.z += -local_dx * sy + local_dz * cy
	var ah: Vector2 = get_arena_half()
	_spec_free_pos.x = clampf(_spec_free_pos.x, -ah.x, ah.x)
	_spec_free_pos.z = clampf(_spec_free_pos.z, -ah.y, ah.y)

func _on_spectate_free_zoom(delta_zoom: float) -> void:
	if not is_spectating or _spec_cam_mode != "free" or match_over:
		return
	_spec_free_zoom = clampf(_spec_free_zoom + delta_zoom * 0.25, 0.65, 2.4)
	_sync_spectator_hud()

func _respawn_delay() -> float:
	if match_mode == "bomb":
		return 30.0
	if match_mode == "flags":
		return 15.0
	if match_mode == "kill":
		return 3.0
	if match_mode == "tank":
		return 12.0 if String(match_options.get("rule", "duel")) == "siege" else 6.0
	if match_mode in ["koth", "bossraid"]:
		return 4.5
	return RESPAWN_DELAY_SEC

func on_unit_died(unit: Node3D) -> void:
	if match_over or not match_started:
		return
	if match_mode == "kill" and _kill_ctrl != null and is_instance_valid(_kill_ctrl):
		_kill_ctrl.on_unit_died(unit)
	if _extra_ctrl != null and is_instance_valid(_extra_ctrl) and _extra_ctrl.has_method("on_unit_died"):
		_extra_ctrl.on_unit_died(unit)
	var team_id: int = unit.team
	if _mabar_sync != null:
		_mabar_sync.on_unit_died(unit)
		if _mabar_sync.has_method("record_host_kill"):
			var k_att: Node3D = null
			if "_last_attacker_id" in unit and int(unit._last_attacker_id) != 0:
				var obj: Object = instance_from_id(int(unit._last_attacker_id))
				if obj is Node3D and is_instance_valid(obj):
					k_att = obj as Node3D
			_mabar_sync.record_host_kill(k_att, unit)
	if unit == _active_player:
		stats.add("deaths")
		_active_player = null
		_assign_next_blue_player()
	if _is_net_guest():
		return   # Tamu: eliminasi tim & antrean respawn sepenuhnya ditentukan Host (via snapshot)

	if not bool(team_alive[team_id]):
		return
	# Battle Royale (eliminasi): tanpa respawn, tim gugur saat semua unitnya habis
	if match_mode == "zombie":
		return
	if _br_no_respawn:
		if get_team_unit_count(team_id) <= 0:
			_eliminate_team(team_id)
		return
	var q: Array = _respawn_queues[team_id]
	# Antrean respawn berurutan (jeda 10 detik per unit agar tidak muncul bersamaan)
	if get_team_unit_count(team_id) + q.size() < TEAM_SQUAD_SIZE:
		var dead_role: String = String(unit.role) if unit.role != "" else "soldier"
		q.append(dead_role)
		if _mabar_sync != null:
			_mabar_sync.queue_respawn_nid(team_id, int(unit.net_id))
		if float(_respawn_timers[team_id]) <= 0.0:
			_respawn_timers[team_id] = _respawn_delay()

func _update_respawn_queues(delta: float) -> void:
	for t in range(NUM_TEAMS):
		if not bool(team_alive[t]):
			continue
		var q: Array = _respawn_queues[t]
		if q.is_empty():
			_respawn_timers[t] = 0.0
			continue
		_respawn_timers[t] = float(_respawn_timers[t]) - delta
		if float(_respawn_timers[t]) <= 0.0:
			var next_role: String = String(q.pop_front())
			var spawn_pos: Vector3 = get_spawn_point(t, randi() % TEAM_SQUAD_SIZE)
			var online: bool = MabarNet.is_online()
			var make_player: bool = (not online and t == 0 and (_active_player == null or not is_instance_valid(_active_player)))
			var nu := spawn_unit(t, spawn_pos, make_player, next_role)
			if make_player:
				_active_player = nu
			if _mabar_sync != null:
				var is_mine: bool = _mabar_sync.on_unit_respawned(t, nu, TEAM_SQUAD_SIZE)
				if is_mine and not is_spectating:
					# unit milik Host sendiri kembali -> kendalikan lagi (lepas dari unit AI yang sempat diambil alih)
					if _active_player != null and is_instance_valid(_active_player) and _active_player != nu:
						_active_player.is_player_controlled = false
					nu.is_player_controlled = true
					_active_player = nu
			if t == 0:
				show_banner("UNIT %s RESPAWN!" % next_role.to_upper())
			_respawn_timers[t] = _respawn_delay() if not q.is_empty() else 0.0

func _assign_next_blue_player() -> void:
	if MabarNet.is_online():
		# Mabar: Tamu menunggu respawn unitnya sendiri (tidak boleh mengambil unit orang lain / unit milik Host)
		if _mabar_sync != null and _mabar_sync.is_guest():
			show_banner("MENUNGGU RESPAWN...")
			return
	for u in get_tree().get_nodes_in_group("units"):
		# Mabar: jangan pernah mengendalikan unit yang dipegang pemain online lain
		if MabarNet.is_online() and u.is_remote_player:
			continue
		if is_instance_valid(u) and not u.is_dead and u.team == 0:
			u.is_player_controlled = true
			_active_player = u
			return

func _on_fire_pressed() -> void:
	if _active_player != null and is_instance_valid(_active_player):
		_active_player.action_fire()
		if _mabar_sync != null and _is_net_guest():
			_mabar_sync.on_local_action("fire")

func _on_crate_pressed() -> void:
	if _active_player != null and is_instance_valid(_active_player):
		_active_player.action_crate()
		if _mabar_sync != null:
			_mabar_sync.on_local_action("crate")

func _on_build_pressed() -> void:
	if _active_player != null and is_instance_valid(_active_player):
		_active_player.action_build()
		if _mabar_sync != null:
			_mabar_sync.on_local_action("build")

func _on_switch_pressed() -> void:
	if MabarNet.is_online() and _is_net_guest():
		return
	var blues: Array = []
	for u in get_tree().get_nodes_in_group("units"):
		if MabarNet.is_online() and u.is_remote_player:
			continue
		if is_instance_valid(u) and not u.is_dead and u.team == 0:
			blues.append(u)
	if blues.size() <= 1:
		return
	var idx := blues.find(_active_player)
	if _active_player != null and is_instance_valid(_active_player):
		_active_player.is_player_controlled = false
	var next_u: Node3D = blues[(idx + 1) % blues.size()]
	next_u.is_player_controlled = true
	_active_player = next_u
	if MabarNet.is_online() and MabarNet.is_host and _mabar_sync != null and _mabar_sync.has_method("set_host_active_nid"):
		_mabar_sync.set_host_active_nid(int(next_u.net_id))
	play_sfx("switch")
	show_banner("GANTI KARAKTER")

func _on_order_toggled() -> void:
	_on_order_changed("attack" if blue_order != "attack" else "crate")

func _on_order_changed(order_id: String) -> void:
	blue_order = order_id
	blue_order_attack = (order_id == "attack" or order_id == "raid")
	play_sfx("switch")
	var names: Dictionary = {
		"crate": "KUMPUL PETI!",
		"follow": "IKUTI SAYA (FOLLOW ME)!",
		"attack": "SERANG BEBAS!",
		"raid": "SERANG MARKAS MUSUH!",
		"defend": "KEMBALI & JAGA MARKAS!",
		"hide": "BERSEMBUNYI & AMBUSH!",
	}
	show_banner("SKUAD AI: " + String(names.get(order_id, order_id.to_upper())))

func _on_mute_toggled() -> void:
	if _sfx != null:
		_sfx.muted = not _sfx.muted
		_hud.set_muted(_sfx.muted)

func _on_bgm_toggled() -> void:
	if _sfx != null and _sfx.has_method("toggle_bgm_mute"):
		var is_muted: bool = _sfx.toggle_bgm_mute(is_match_active())
		_hud.set_bgm_muted(is_muted)

func _on_menu_requested() -> void:
	VictoryShowcase.clear_all(self)
	if _camera != null:
		_camera.current = true
	_stop_active_mode()
	match_started = false
	match_over = false
	is_spectating = false
	_player_eliminated_prompt = false
	_spectate_target = null
	_spec_cam_mode = "unit"
	_spec_free_pos = Vector3.ZERO
	_spec_free_zoom = 1.35
	_spec_hud_acc = 0.0
	if _sfx != null:
		if _sfx.has_method("set_bgm_active"):
			_sfx.set_bgm_active(false)
		if _sfx.has_method("set_lobby_bgm_active"):
			_sfx.set_lobby_bgm_active(true)
	_clear_node_children(_entities_root)
	_hud.set_menu_visible(true)

var _last_match_reward: Dictionary = {}
var _ranking_recorded: bool = false   # cegah pencatatan ganda dalam satu pertandingan

# Cup Ball turnamen: babak berikutnya dimulai tanpa lewat _start_new_match -> mulai statistik baru
func begin_next_round() -> void:
	VictoryShowcase.clear_all(self)
	stats.begin(match_mode, current_map, current_difficulty)
	_ranking_recorded = false

# Mode mandiri (BR, Survival, Racing, Cup Ball) memanggil ini saat selesai; kembalikan ringkasan hadiah
func report_mode_finish(won: bool, objectives_n: int = 0, extras: Dictionary = {}, kills_n: int = 0) -> Dictionary:
	if _ranking_recorded:
		return _last_match_reward
	_ranking_recorded = true
	if kills_n > 0:
		stats.add("kills", kills_n)
	stats.mode_result(objectives_n, extras)
	_last_match_reward = {}
	_record_ranking_match(0 if won else 1)
	return _last_match_reward

# Server mengonfirmasi hasil: perbarui angka di layar hasil bila match_id cocok
func _on_rank_synced(ok: bool, info: Dictionary) -> void:
	if not ok or _last_match_reward.is_empty() or _hud == null:
		return
	if String(info.get("match_id", "")) != String(_last_match_reward.get("match_id", "")):
		return
	for k in ["vp_delta", "rp_delta", "xp_delta", "streak"]:
		if info.has(k):
			_last_match_reward[k] = int(info[k])
	if info.has("tier"):
		_last_match_reward["tier"] = String(info["tier"])
	_last_match_reward["confirmed"] = true
	if _hud.has_method("set_match_rewards"):
		_hud.set_match_rewards(_last_match_reward)

func apply_authoritative_mabar_result(mine: Dictionary, pkt: Dictionary) -> void:
	if MabarNet.is_spectator or _ranking_recorded:
		return
	_ranking_recorded = true
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc == null or not rc.has_method("record_match_result"):
		return
	if rc.has_signal("sync_completed") and not rc.sync_completed.is_connected(_on_rank_synced):
		rc.sync_completed.connect(_on_rank_synced)
	var won_m: bool = bool(mine.get("won", false))
	var k_m: int = maxi(0, int(mine.get("kills", 0)))
	var d_m: int = maxi(0, int(mine.get("deaths", 0)))
	var a_m: int = maxi(0, int(mine.get("assists", 0)))
	var b_m: int = maxi(0, int(mine.get("bases_destroyed", 0)))
	var mvp_m: bool = bool(mine.get("mvp", false))
	var score_m: float = float(mine.get("mvp_score", 0.0))
	var my_team_id: int = int(mine.get("team_id", 0))
	var dur_m: int = maxi(0, int(pkt.get("duration_s", 0)))
	var base_mid: String = String(pkt.get("match_id", "")).strip_edges()
	var mid_s: String = ("%s:%s" % [base_mid, rc.player_id]) if base_mid != "" else ("%s-%d" % [rc.player_id, Time.get_ticks_msec()])

	var rivals_guest: Array = []
	var peers_pkt: Variant = pkt.get("peers", {})
	for p in MabarNet.peers:
		if not (p is Dictionary) or bool(p.get("spectator", false)):
			continue
		var pid: int = int(p.get("peerId", 0))
		if pid <= 0 or pid == MabarNet.peer_id:
			continue
		var opp_team: int = my_team_id
		if peers_pkt is Dictionary and (peers_pkt as Dictionary).has(str(pid)):
			var pd: Variant = (peers_pkt as Dictionary)[str(pid)]
			if pd is Dictionary:
				opp_team = int((pd as Dictionary).get("team_id", my_team_id))
		if opp_team != my_team_id:
			var opp_uid: String = String(p.get("uid", "")).strip_edges()
			rivals_guest.append({
				"opponent_id": opp_uid if opp_uid != "" else ("peer-%d" % pid),
				"opponent_name": String(p.get("name", "Rival")),
				"won": won_m,
				"kills_on_opp": 0,
				"deaths_by_opp": 0,
			})

	_last_match_reward = rc.record_match_result({
		"match_id": mid_s,
		"mode": String(pkt.get("mode", match_mode)),
		"map_id": String(pkt.get("map_id", current_map)),
		"won": won_m,
		"xp_delta": player_xp + (35 if won_m else 10),
		"kills": k_m,
		"team_kills": k_m,
		"deaths": d_m,
		"assists": a_m,
		"bases_destroyed": b_m,
		"boss_kills": 0,
		"objectives": b_m,
		"placement": 0,
		"mvp": mvp_m,
		"mvp_score": score_m,
		"difficulty": String(pkt.get("difficulty", current_difficulty)),
		"duration_s": dur_m,
		"rivals": rivals_guest,
	})
	if not _last_match_reward.is_empty():
		_last_match_reward["kills"] = k_m
		_last_match_reward["deaths"] = d_m
		_last_match_reward["assists"] = a_m
		_last_match_reward["bases_destroyed"] = b_m
		_last_match_reward["boss_kills"] = 0
		_last_match_reward["objectives"] = b_m
		_last_match_reward["duration_s"] = dur_m
	if not match_over:
		var win_t: int = clampi(int(pkt.get("winning_team", 0)), 0, NUM_TEAMS - 1)
		var win_name: String = TeamColors.color_name(int(team_color_idx[win_t])).to_upper()
		if won_m:
			VictoryShowcase.launch(self, TeamColors.palette(int(team_color_idx[win_t]))["main"], Color(1.0, 0.84, 0.18), 4)
			_finish_match("KEMENANGAN TIM %s!" % win_name, true, win_t)
		else:
			_finish_match("TIM %s MENANG!" % win_name, false, win_t)
	elif _hud != null and not _last_match_reward.is_empty() and _hud.has_method("set_match_rewards"):
		_hud.set_match_rewards(_last_match_reward)

func record_team_kill(attacker_team: int) -> void:
	if attacker_team >= 0 and attacker_team < NUM_TEAMS:
		_team_kills[attacker_team] = int(_team_kills[attacker_team]) + 1

func _assign_match_ai_teams() -> void:
	_match_ai_teams.clear()
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc == null or not rc.has_method("pick_match_ai_opponents"):
		return
	var human_teams: Dictionary = {0: true}
	if MabarNet.is_online() and _mabar_sync != null and "_peer_teams" in _mabar_sync:
		var pt_map: Dictionary = _mabar_sync._peer_teams as Dictionary
		for pid in pt_map.keys():
			human_teams[int(pt_map[pid])] = true
	var need_teams: Array = []
	for t in range(1, NUM_TEAMS):
		if not human_teams.has(t):
			need_teams.append(t)
	if need_teams.is_empty():
		return
	var opps: Array = rc.call("pick_match_ai_opponents", need_teams.size()) as Array
	for i in range(mini(need_teams.size(), opps.size())):
		var tid: int = int(need_teams[i])
		if opps[i] is Dictionary:
			_match_ai_teams[tid] = (opps[i] as Dictionary).duplicate(true)

func _apply_hud_team_names() -> void:
	if _hud == null or not _hud.has_method("set_team_display_names"):
		return
	var names: Array = []
	var my_name: String = PlayerProfile.player_name().strip_edges()
	if my_name == "":
		my_name = TeamColors.short_name(int(team_color_idx[0]))
	names.append(my_name.substr(0, 9).to_upper())
	for t in range(1, NUM_TEAMS):
		if _match_ai_teams.has(t) and _match_ai_teams[t] is Dictionary:
			var anick: String = String((_match_ai_teams[t] as Dictionary).get("nickname", "")).strip_edges()
			if anick != "":
				names.append(anick.substr(0, 9).to_upper())
				continue
		names.append(TeamColors.short_name(int(team_color_idx[t])).to_upper())
	_hud.call("set_team_display_names", names)

func _compute_team_placements(winning_team: int) -> Dictionary:
	var placements: Dictionary = {}
	var wt: int = clampi(winning_team, 0, NUM_TEAMS - 1)
	placements[wt] = 1
	var alive_rest: Array = []
	for t in range(NUM_TEAMS):
		if t == wt:
			continue
		if bool(team_alive[t]):
			alive_rest.append(t)
	alive_rest.sort_custom(func(a: int, b: int) -> bool:
		var hpa: float = float(base_hp[a])
		var hpb: float = float(base_hp[b])
		if not is_equal_approx(hpa, hpb):
			return hpa > hpb
		var ka: int = int(_team_kills[a])
		var kb: int = int(_team_kills[b])
		if ka != kb:
			return ka > kb
		return int(_team_bases_destroyed[a]) > int(_team_bases_destroyed[b])
	)
	var rank_cursor: int = 2
	for t in alive_rest:
		placements[int(t)] = rank_cursor
		rank_cursor += 1
	# Tim yang gugur lebih belakangan mendapat peringkat lebih tinggi
	for idx in range(_team_elim_order.size() - 1, -1, -1):
		var et: int = int(_team_elim_order[idx])
		if not placements.has(et):
			placements[et] = rank_cursor
			rank_cursor += 1
	for t in range(NUM_TEAMS):
		if not placements.has(t):
			placements[t] = rank_cursor
			rank_cursor += 1
	return placements

func _record_ranking_match(winning_team: int) -> void:
	if MabarNet.is_online() and (MabarNet.is_spectator or not MabarNet.is_host):
		return
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc == null or not rc.has_method("record_match_result"):
		return
	if rc.has_signal("sync_completed") and not rc.sync_completed.is_connected(_on_rank_synced):
		rc.sync_completed.connect(_on_rank_synced)
	var my_team: int = _mabar_sync.get_local_team() if _mabar_sync != null else 0
	var won_match: bool = (winning_team == my_team)
	var rivals_arr: Array = []
	if MabarNet.is_online():
		for p in MabarNet.peers:
			if not (p is Dictionary) or bool(p.get("spectator", false)):
				continue
			var pid: int = int(p.get("peerId", 0))
			if pid <= 0 or pid == MabarNet.peer_id:
				continue
			var is_opp: bool = false
			if _mabar_sync != null and "_peer_teams" in _mabar_sync and (_mabar_sync._peer_teams as Dictionary).has(pid):
				is_opp = (int((_mabar_sync._peer_teams as Dictionary)[pid]) != my_team)
			else:
				is_opp = (MabarNet.mabar_role == "enemy" or String(p.get("role", "")) == "enemy")
			if is_opp:
				var opp_uid: String = String(p.get("uid", "")).strip_edges()
				rivals_arr.append({
					"opponent_id": opp_uid if opp_uid != "" else ("peer-%d" % pid),
					"opponent_name": String(p.get("name", "Rival")),
					"won": won_match,
					"kills_on_opp": 0,
					"deaths_by_opp": 0,
				})
	var st: Dictionary = stats.snapshot()
	var placements_map: Dictionary = _compute_team_placements(winning_team)
	var placement_v: int = maxi(0, int(st.get("placement", 0)))
	if placement_v == 0 and not _match_ai_teams.is_empty():
		placement_v = int(placements_map.get(my_team, 1 if won_match else 4))
	var ai_participants: Array = []
	for t in range(1, NUM_TEAMS):
		if not _match_ai_teams.has(t) or not (_match_ai_teams[t] is Dictionary):
			continue
		var ad: Dictionary = _match_ai_teams[t] as Dictionary
		var ai_pid: String = String(ad.get("player_id", "")).strip_edges()
		if ai_pid == "":
			continue
		var ai_nick: String = String(ad.get("nickname", ai_pid))
		var ai_place: int = int(placements_map.get(t, 4))
		var ai_won: bool = (t == winning_team) or (ai_place == 1)
		ai_participants.append({
			"player_id": ai_pid,
			"nickname": ai_nick,
			"team": t,
			"color_idx": int(team_color_idx[t]),
			"won": ai_won,
			"placement": ai_place,
			"kills": int(_team_kills[t]),
			"bases_destroyed": int(_team_bases_destroyed[t]),
		})
		if not MabarNet.is_online():
			rivals_arr.append({
				"opponent_id": ai_pid,
				"opponent_name": ai_nick,
				"won": won_match,
				"kills_on_opp": 0,
				"deaths_by_opp": 0,
			})
	if MabarNet.is_online() and MabarNet.is_host and _mabar_sync != null and _mabar_sync.has_method("broadcast_host_match_result"):
		var host_mine: Dictionary = _mabar_sync.broadcast_host_match_result(winning_team, int(st["duration_s"]), String(st["difficulty"]), current_map, match_mode)
		if not host_mine.is_empty():
			var mabar_tok: String = String(_mabar_sync._match_token).strip_edges() if ("_match_token" in _mabar_sync) else ""
			var mid_host: String = ("%s:%s" % [mabar_tok, rc.player_id]) if mabar_tok != "" else ("%s-%d" % [rc.player_id, Time.get_ticks_msec()])
			var host_won: bool = bool(host_mine.get("won", won_match))
			var host_kills: int = maxi(int(st["kills"]), int(host_mine.get("kills", 0)))
			var host_deaths: int = maxi(int(st["deaths"]), int(host_mine.get("deaths", 0)))
			var host_assists: int = maxi(int(st["assists"]), int(host_mine.get("assists", 0)))
			var host_bases: int = maxi(int(st["bases_destroyed"]), int(host_mine.get("bases_destroyed", 0)))
			var host_objs: int = maxi(int(st["objectives"]), host_bases)
			_last_match_reward = rc.record_match_result({
				"match_id": mid_host,
				"mode": match_mode,
				"map_id": current_map,
				"won": host_won,
				"xp_delta": player_xp + (35 if host_won else 10),
				"kills": host_kills,
				"team_kills": maxi(int(st["team_kills"]), host_kills),
				"deaths": host_deaths,
				"assists": host_assists,
				"bases_destroyed": host_bases,
				"boss_kills": int(st["boss_kills"]),
				"objectives": host_objs,
				"placement": placement_v,
				"mvp": bool(host_mine.get("mvp", bool(st["mvp"]))),
				"mvp_score": maxf(float(st["mvp_score"]), float(host_mine.get("mvp_score", 0.0))),
				"difficulty": String(st["difficulty"]),
				"duration_s": int(st["duration_s"]),
				"rivals": rivals_arr,
				"ai_participants": ai_participants,
				"human_team_color": int(team_color_idx[my_team]),
			})
			if not _last_match_reward.is_empty():
				_last_match_reward["kills"] = host_kills
				_last_match_reward["deaths"] = host_deaths
				_last_match_reward["assists"] = host_assists
				_last_match_reward["bases_destroyed"] = host_bases
				_last_match_reward["boss_kills"] = int(st["boss_kills"])
				_last_match_reward["objectives"] = host_objs
				_last_match_reward["placement"] = placement_v
				_last_match_reward["duration_s"] = int(st["duration_s"])
			return

	_last_match_reward = rc.record_match_result({
		"match_id": "%s-%d" % [rc.player_id, Time.get_ticks_msec()],
		"mode": match_mode,
		"map_id": current_map,
		"won": won_match,
		"xp_delta": player_xp + (35 if won_match else 10),
		"kills": int(st["kills"]),               # kill pemain lokal (terisi penuh di M2)
		"team_kills": int(st["team_kills"]),
		"deaths": int(st["deaths"]),
		"assists": int(st["assists"]),
		"bases_destroyed": int(st["bases_destroyed"]),
		"boss_kills": int(st["boss_kills"]),
		"objectives": int(st["objectives"]),
		"placement": placement_v,
		"mvp": bool(st["mvp"]),
		"mvp_score": float(st["mvp_score"]),
		"difficulty": String(st["difficulty"]),
		"duration_s": int(st["duration_s"]),
		"rivals": rivals_arr,
		"ai_participants": ai_participants,
		"human_team_color": int(team_color_idx[my_team]),
	})
	if not _last_match_reward.is_empty():
		_last_match_reward["kills"] = int(st["kills"])
		_last_match_reward["deaths"] = int(st["deaths"])
		_last_match_reward["assists"] = int(st["assists"])
		_last_match_reward["bases_destroyed"] = int(st["bases_destroyed"])
		_last_match_reward["boss_kills"] = int(st["boss_kills"])
		_last_match_reward["objectives"] = int(st["objectives"])
		_last_match_reward["placement"] = placement_v
		_last_match_reward["duration_s"] = int(st["duration_s"])

func show_banner(msg: String) -> void:
	if _hud != null:
		_hud.show_banner(msg)

func _finish_match(title: String, player_won: bool, winning_team_override: int = -1) -> void:
	if not match_over and not _ranking_recorded:
		if not (MabarNet.is_online() and not MabarNet.is_host):
			_ranking_recorded = true
			_last_match_reward = {}
			var wt: int = winning_team_override if winning_team_override >= 0 else (0 if player_won else 1)
			_record_ranking_match(wt)
	match_over = true
	is_spectating = false
	_player_eliminated_prompt = false
	_spectate_target = null
	_spec_cam_mode = "unit"
	_spec_free_pos = Vector3.ZERO
	_spec_free_zoom = 1.35
	_spec_hud_acc = 0.0
	if _sfx != null and _sfx.has_method("set_bgm_active"):
		_sfx.set_bgm_active(false)
	play_sfx("victory" if player_won else "defeat", 1.0)
	for ctrl in [_bomb_ctrl, _flags_ctrl, _kill_ctrl, _fortress_ctrl, _extra_ctrl]:
		if ctrl != null and is_instance_valid(ctrl):
			for ch in ctrl.get_children():
				if ch is CanvasLayer:
					(ch as CanvasLayer).visible = false
	if _hud != null:
		_hud.show_match_result(title, false)
		if _hud.has_method("set_match_rewards"):
			var st_snap: Dictionary = stats.snapshot()
			var rew_info: Dictionary = _last_match_reward.duplicate()
			for sk in ["kills", "deaths", "assists", "bases_destroyed", "boss_kills", "objectives", "duration_s", "mode", "mvp"]:
				if not rew_info.has(sk):
					rew_info[sk] = st_snap.get(sk, 0)
			_hud.set_match_rewards(rew_info)
