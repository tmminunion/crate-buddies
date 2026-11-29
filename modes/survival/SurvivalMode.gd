extends Node3D
# Mode SURVIVAL WAVE (Co-op 4 Skuad vs Gelombang Robot & Boss Mega Welder + Sistem Rank Permanen).

const BuddyModel: PackedScene = preload("res://assets/models/buddy.glb")
const TeamColors = preload("res://scripts/TeamColors.gd")
const SurvivalLobby = preload("res://modes/survival/SurvivalLobby.gd")
const UnifiedTouchPad = preload("res://scripts/UnifiedTouchPad.gd")
const QuickCommandBar = preload("res://scripts/QuickCommandBar.gd")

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
	_spawn_squad()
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
	var th: Dictionary = THEME_COLORS.get(map_id, THEME_COLORS["island"])
	var floor_mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = ARENA_RADIUS + 2.0
	cyl.bottom_radius = ARENA_RADIUS + 4.0
	cyl.height = 1.0
	cyl.radial_segments = 48
	floor_mi.mesh = cyl
	floor_mi.position = Vector3(0, -0.5, 0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = th["floor"]
	fmat.roughness = 0.85
	floor_mi.material_override = fmat
	add_child(floor_mi)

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

	# 4 Portal Spawn Musuh di 4 arah mata angin
	var port_mat := StandardMaterial3D.new()
	port_mat.albedo_color = Color(0.92, 0.20, 0.26)
	port_mat.emission_enabled = true
	port_mat.emission = Color(1.0, 0.22, 0.28)
	port_mat.emission_energy_multiplier = 1.5
	for a in [0.0, PI * 0.5, PI, PI * 1.5]:
		var p_mi := MeshInstance3D.new()
		var ptor := TorusMesh.new()
		ptor.inner_radius = 1.4
		ptor.outer_radius = 1.75
		p_mi.mesh = ptor
		p_mi.position = Vector3(cos(a) * (ARENA_RADIUS - 2.2), 0.3, sin(a) * (ARENA_RADIUS - 2.2))
		p_mi.material_override = port_mat
		add_child(p_mi)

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
	if w % 3 == 0:
		_spawn_enemy(true)
		_show_banner("WAVE %d — BOSS MEGA WELDER MUNCUL!!" % w)
		_play_sfx("explosion", 0.5)
	else:
		_show_banner("WAVE %d DIMULAI! BERTAHAN!" % w)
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
	var pos := Vector3(cos(ang) * (ARENA_RADIUS - 2.4), 0.0, sin(ang) * (ARENA_RADIUS - 2.4))
	var root := Node3D.new()
	root.position = pos
	add_child(root)

	var kind: String = "boss"
	if not is_boss:
		var pool: Array = ["stalker", "brute", "phantom"]
		kind = String(pool[randi() % pool.size()])
	var parts: Dictionary = _build_monster_visual(root, kind)

	var diff_m: float = 0.85 if difficulty == "easy" else (1.22 if difficulty == "hard" else 1.0)
	var base_hp: float = 280.0 + float(_wave) * 58.0 if is_boss else (36.0 + float(_wave) * 8.0 if kind == "stalker" else (62.0 + float(_wave) * 14.0 if kind == "brute" else 46.0 + float(_wave) * 10.0))
	var base_spd: float = 4.5 if is_boss else (7.6 if kind == "stalker" else (4.9 if kind == "brute" else 6.1))
	var hp: float = base_hp * diff_m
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

func _spawn_bullet(pos: Vector3, dir: Vector3, dmg: float, is_ally: bool) -> void:
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.26 if is_ally else 0.30
	sph.height = sph.radius * 2.0
	mi.mesh = sph
	var mat := StandardMaterial3D.new()
	var col: Color = Color(0.20, 0.94, 1.0) if is_ally else Color(1.0, 0.30, 0.22)
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.0
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	_bullets.append({"node": mi, "pos": pos, "dir": dir.normalized(), "dmg": dmg, "life": 1.6, "is_ally": is_ally})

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
	var player_entry: Dictionary = _allies[0]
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
				var dmg: float = 28.0 + float(_wave) * 3.0
				_spawn_bullet(pos + Vector3(0, 1.1, 0) + fdir * 1.1, fdir, dmg, true)
				a["fire_cd"] = 0.14 if float(a["rapid_t"]) > 0.0 else 0.24
				_play_sfx("switch", -6.0)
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
			if _squad_order == "follow" and float(player_entry["hp"]) > 0.0:
				var fp: Vector3 = (player_entry["pos"] as Vector3) + Vector3(cos(form_ang) * 4.5, 0.0, sin(form_ang) * 4.5)
				var to_f: Vector3 = fp - pos
				to_f.y = 0.0
				if to_f.length() > 2.0:
					pos += to_f.normalized() * 7.2 * delta
			elif _squad_order == "defend":
				var gp := Vector3(cos(form_ang) * 6.0, 0.0, sin(form_ang) * 6.0)
				var to_g: Vector3 = gp - pos
				to_g.y = 0.0
				if to_g.length() > 2.2:
					pos += to_g.normalized() * 6.8 * delta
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
					if float(a["fire_cd"]) <= 0.0 and d_e < 22.0:
						_spawn_bullet(pos + Vector3(0, 1.1, 0) + dir_e * 1.1, dir_e, 18.0 + float(_wave) * 2.0, true)
						a["fire_cd"] = 0.36 if _squad_order == "boss" else 0.42
			elif _squad_order != "follow":
				var to_c: Vector3 = Vector3(0, 0, 0) - pos
				to_c.y = 0.0
				if to_c.length() > 8.0:
					pos += to_c.normalized() * 5.5 * delta

		# Batasi dalam arena
		var r2: float = Vector2(pos.x, pos.z).length()
		if r2 > ARENA_RADIUS - 1.2:
			pos.x = pos.x / r2 * (ARENA_RADIUS - 1.2)
			pos.z = pos.z / r2 * (ARENA_RADIUS - 1.2)
		a["pos"] = pos
		var nd: Node3D = a["node"]
		nd.position = pos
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
	_end_overlay.visible = true

func _update_hud() -> void:
	var p: Dictionary = _allies[0]
	_wave_lbl.text = "WAVE %d" % _wave
	_enemy_lbl.text = "MUSUH: %d" % (_enemies.size() + _pending_spawns)
	_score_lbl.text = "SKOR: %d" % _score
	_core_lbl.text = "CORE: %d" % int(ceilf(_core_hp))
	_hp_lbl.text = "HP: %d" % int(ceilf(float(p["hp"])))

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
		{"id": "fire",  "icon": "fire",  "col": Color(0.92, 0.22, 0.20), "r": 58.0, "off": Vector2(-112.0, -118.0)},
		{"id": "dash",  "icon": "dash",  "col": Color(0.16, 0.72, 0.96), "r": 46.0, "off": Vector2(-244.0, -104.0)},
		{"id": "order", "icon": "order", "label": "IKUTI", "col": Color(0.16, 0.78, 0.40), "r": 42.0, "off": Vector2(-360.0, -104.0)},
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
		_show_banner("PERINTAH SKUAD: " + lbl + "!")
	)
	_touch_pad.button_pressed.connect(func(btn_id: String):
		if btn_id == "order":
			_cmd_bar.cycle_next()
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

