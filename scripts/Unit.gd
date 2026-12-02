extends CharacterBody3D

const ProjectileScript = preload("res://scripts/Projectile.gd")
const BuddyModel: PackedScene = preload("res://assets/models/buddy.glb")
const BazookaModel: PackedScene = preload("res://assets/models/bazooka.glb")
const MiniTankModel: PackedScene = preload("res://assets/models/mini_tank.glb")
const TeamColors = preload("res://scripts/TeamColors.gd")
const StackingPadScript = preload("res://scripts/StackingPad.gd")
const BuddyCosmetics = preload("res://scripts/BuddyCosmetics.gd")

var team: int = 0 # 0 = tim pemain, 1 = tim lawan (warna ditentukan Main.get_team_palette)
var role: String = "soldier" # "soldier", "medic", "engineer"
var _glow_color: Color = Color(0.25, 0.95, 1.0)
var is_player_controlled: bool = false
var is_remote_player: bool = false
var remote_peer_id: int = 0
var net_id: int = -1
var _remote_target_pos: Vector3 = Vector3.ZERO
var _remote_target_yaw: float = 0.0
var _has_remote_pose: bool = false
var is_dead: bool = false
var unit_xp: int = 0
var is_tank: bool = false

var _in_water: bool = false
var _drown_timer: float = 0.0
var _ripple_timer: float = 0.0
var _drown_banner_cd: float = 0.0
var _role_cd: float = 1.5
var _last_attacker_team: int = -1
var _last_attacker_id: int = 0          # statistik ranking: penyerang terakhir (instance id) + waktunya
var _last_attacker_t: float = -99.0
var _hit_by: Dictionary = {}            # instance id penyerang -> waktu (detik) pukulan terakhir, untuk assist
const KILL_CREDIT_WINDOW: float = 6.0

const BASE_MAX_HP: float = 200.0
const HEAVY_MAX_HP: float = 260.0
const TANK_MAX_HP: float = 380.0
const TANK_ARMOR: float = 0.70            # tank menerima 70% damage (armor 30%)
const TANK_AMMO: int = 20                 # peluru tank (dulu 12 = hanya ~8,6 detik tembak)
const WEAPON_RANK: Dictionary = {"none": 0, "pistol": 1, "bazooka": 2, "heavy": 3, "tank": 4}

var max_hp: float = BASE_MAX_HP
var hp: float = BASE_MAX_HP
const MAX_ARMOR_QUEUE: int = 3
const MAX_WEAPON_QUEUE: int = 3
var shield_hp: float = 0.0
var shield_max_hp: float = 100.0
var shield_timer: float = 0.0
var armor_queue: Array = []    # Antrean hingga 3 slot Armor/Perisai cadangan
var weapon_queue: Array = []   # Antrean hingga 3 slot Senjata/Amunisi cadangan
var turbo_timer: float = 0.0
var _low_hp_warn_cd: float = 0.0
var move_speed: float = 5.8
var _vel_smooth: Vector3 = Vector3.ZERO   # kecepatan yang dihaluskan (percepatan & pengereman)
const ACCEL: float = 20.0                 # m/s^2 saat mulai bergerak
const DECEL: float = 26.0                 # m/s^2 saat berhenti / melepas joystick

var weapon: String = "none" # none, pistol, bazooka, heavy, tank
var ammo: int = 0
var fire_cooldown: float = 0.0
var carried_crate: Node3D = null

var _facing: Vector3 = Vector3.FORWARD
var _knockback: Vector3 = Vector3.ZERO
var _ai_timer: float = 0.0
var _ai_wander_dir: Vector3 = Vector3.ZERO
var _bob_phase: float = 0.0
var _recoil_timer: float = 0.0

# navigasi AI (jalur A* dari Main/Terrain)
var _path: PackedVector3Array = PackedVector3Array()
var _path_idx: int = 0
var _path_timer: float = 0.0
var _path_goal: Vector3 = Vector3.ZERO
var _idle_goal: Vector3 = Vector3.ZERO

var _body_root: Node3D
var _soldier_group: Node3D
var _tank_group: Node3D
var _weapon_holder: Node3D
var _pistol_node: Node3D
var _bazooka_node: Node3D
var _heavy_node: Node3D
var _select_ring: MeshInstance3D
var _hp_bar_fill: MeshInstance3D
var _shield_bar_fill: MeshInstance3D
var _shield_bubble: MeshInstance3D
var _turbo_ring: MeshInstance3D

# GLB bone/pivot references for procedural limb animation
var _leg_l: Node3D = null
var _leg_r: Node3D = null
var _arm_l: Node3D = null
var _arm_r: Node3D = null
var _head_node: Node3D = null
var _buddy_inst: Node3D = null
var _tank_barrel: Node3D = null
var _trail_acc: float = 0.0
var _active_trail_id: String = "trail_none"
var _cosmetics_applied: bool = false

func _ready() -> void:
	add_to_group("units")
	_build_visual()
	_update_visual_state()

func _apply_team_materials(root: Node, team_col: Color, plate_col: Color) -> void:
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var m := mi.mesh.surface_get_material(s)
				if m == null:
					continue
				var mname := m.resource_name
				if mname.contains("TeamColor"):
					var dup := (m.duplicate() as StandardMaterial3D) if (m is StandardMaterial3D) else StandardMaterial3D.new()
					dup.albedo_color = team_col
					mi.set_surface_override_material(s, dup)
				elif mname.contains("Plate"):
					var dup2 := (m.duplicate() as StandardMaterial3D) if (m is StandardMaterial3D) else StandardMaterial3D.new()
					dup2.albedo_color = plate_col
					mi.set_surface_override_material(s, dup2)
				elif mname.contains("Glow"):
					var dup3 := (m.duplicate() as StandardMaterial3D) if (m is StandardMaterial3D) else StandardMaterial3D.new()
					var glow_col: Color = _glow_color
					dup3.albedo_color = glow_col
					dup3.emission_enabled = true
					dup3.emission = glow_col
					dup3.emission_energy_multiplier = 1.6
					mi.set_surface_override_material(s, dup3)
	for child in root.get_children():
		_apply_team_materials(child, team_col, plate_col)

func _build_visual() -> void:
	var col_shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.55
	cap.height = 1.6
	col_shape.shape = cap
	col_shape.position = Vector3(0, 0.8, 0)
	add_child(col_shape)

	_body_root = Node3D.new()
	add_child(_body_root)

	var pal: Dictionary = TeamColors.palette(team)
	var scene_node := get_tree().current_scene
	if scene_node != null and scene_node.has_method("get_team_palette"):
		pal = scene_node.get_team_palette(team)
	_glow_color = pal["glow"]
	var team_col: Color = pal["main"]
	var plate_col: Color = pal["plate"]
	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.12, 0.14, 0.18)

	# 1. Soldier 3D Model (Blender GLB)
	_soldier_group = Node3D.new()
	_body_root.add_child(_soldier_group)

	if BuddyModel != null:
		var buddy_inst := BuddyModel.instantiate()
		_apply_team_materials(buddy_inst, team_col, plate_col)
		_soldier_group.add_child(buddy_inst)
		_buddy_inst = buddy_inst
		_leg_l = buddy_inst.find_child("LegL", true, false) as Node3D
		_leg_r = buddy_inst.find_child("LegR", true, false) as Node3D
		_arm_l = buddy_inst.find_child("ArmL", true, false) as Node3D
		_arm_r = buddy_inst.find_child("ArmR", true, false) as Node3D
		_head_node = buddy_inst.find_child("Head", true, false) as Node3D
		refresh_player_cosmetics()

	# Weapon holder on right side (aligned to forward-extended right hand)
	_weapon_holder = Node3D.new()
	_weapon_holder.position = Vector3(0.76, 1.08, -0.52)
	_soldier_group.add_child(_weapon_holder)

	# 1-Crate: Bright Sci-Fi Pistol Blaster
	_pistol_node = StackingPadScript._make_pistol_showcase(_glow_color)
	_pistol_node.position = Vector3(0.0, -0.06, -0.18)
	_pistol_node.scale = Vector3(1.18, 1.18, 1.18)
	_pistol_node.visible = false
	_weapon_holder.add_child(_pistol_node)

	# 2-Crate: Shoulder-mounted Bazooka (GLB scaled up for high visibility)
	if BazookaModel != null:
		_bazooka_node = BazookaModel.instantiate()
		_bazooka_node.position = Vector3(-0.06, 0.32, 0.14)
		_bazooka_node.scale = Vector3(1.32, 1.32, 1.32)
		_bazooka_node.visible = false
		_weapon_holder.add_child(_bazooka_node)

	# 3-Crate: Twin-Barrel Heavy Plasma Cannon
	_heavy_node = StackingPadScript._make_heavy_showcase(_glow_color)
	_heavy_node.position = Vector3(0.06, -0.02, -0.16)
	_heavy_node.scale = Vector3(1.08, 1.08, 1.08)
	_heavy_node.visible = false
	_weapon_holder.add_child(_heavy_node)

	# 2. Mini Tank 3D Model (Blender GLB)
	_tank_group = Node3D.new()
	_tank_group.visible = false
	_body_root.add_child(_tank_group)

	if MiniTankModel != null:
		var tank_inst := MiniTankModel.instantiate()
		_apply_team_materials(tank_inst, team_col, plate_col)
		_tank_group.add_child(tank_inst)
		_tank_barrel = tank_inst.find_child("Barrel", true, false) as Node3D

	# 3. Ground shadow disc for crisp visual grounding
	var shadow := MeshInstance3D.new()
	var smesh := CylinderMesh.new()
	smesh.top_radius = 0.65
	smesh.bottom_radius = 0.65
	smesh.height = 0.02
	shadow.mesh = smesh
	shadow.position = Vector3(0, 0.02, 0)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.0, 0.0, 0.0, 0.34)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.material_override = smat
	add_child(shadow)

	# 4. Active player glowing selection ring
	_select_ring = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.68
	ring.outer_radius = 0.86
	_select_ring.mesh = ring
	_select_ring.position = Vector3(0, 0.06, 0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.0, 0.95, 1.0)
	rmat.emission_enabled = true
	rmat.emission = Color(0.0, 0.95, 1.0)
	rmat.emission_energy_multiplier = 1.8
	_select_ring.material_override = rmat
	add_child(_select_ring)

	# 5. Overhead HP bar
	var hp_bg := MeshInstance3D.new()
	var bgm := BoxMesh.new()
	bgm.size = Vector3(1.24, 0.14, 0.08)
	hp_bg.mesh = bgm
	hp_bg.position = Vector3(0, 2.85, 0)
	hp_bg.material_override = dark_mat
	add_child(hp_bg)

	_hp_bar_fill = MeshInstance3D.new()
	var fbm := BoxMesh.new()
	fbm.size = Vector3(1.18, 0.16, 0.1)
	_hp_bar_fill.mesh = fbm
	_hp_bar_fill.position = Vector3(0, 2.85, 0)
	var hp_mat := StandardMaterial3D.new()
	hp_mat.albedo_color = Color(0.15, 0.95, 0.45) if team == 0 else Color(1.0, 0.3, 0.25)
	hp_mat.emission_enabled = true
	hp_mat.emission = hp_mat.albedo_color
	hp_mat.emission_energy_multiplier = 0.85
	_hp_bar_fill.material_override = hp_mat
	add_child(_hp_bar_fill)

	# 5b. Overhead Shield bar (visible when Shield Crate active)
	_shield_bar_fill = MeshInstance3D.new()
	var sbm := BoxMesh.new()
	sbm.size = Vector3(1.18, 0.11, 0.1)
	_shield_bar_fill.mesh = sbm
	_shield_bar_fill.position = Vector3(0, 3.04, 0)
	var shb_mat := StandardMaterial3D.new()
	shb_mat.albedo_color = Color(0.18, 0.90, 1.0)
	shb_mat.emission_enabled = true
	shb_mat.emission = Color(0.12, 0.85, 1.0)
	shb_mat.emission_energy_multiplier = 1.2
	_shield_bar_fill.material_override = shb_mat
	_shield_bar_fill.visible = false
	add_child(_shield_bar_fill)

	# 6. 3D Energy Shield Bubble (Shield Crate skill)
	_shield_bubble = MeshInstance3D.new()
	var b_sph := SphereMesh.new()
	b_sph.radius = 1.32
	b_sph.height = 2.64
	b_sph.radial_segments = 16
	b_sph.rings = 10
	_shield_bubble.mesh = b_sph
	_shield_bubble.position = Vector3(0, 1.22, 0)
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = Color(0.14, 0.88, 1.0, 0.24)
	b_mat.emission_enabled = true
	b_mat.emission = Color(0.10, 0.85, 1.0)
	b_mat.emission_energy_multiplier = 1.15
	b_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	b_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_shield_bubble.material_override = b_mat
	_shield_bubble.visible = false
	add_child(_shield_bubble)

	# 7. 3D Turbo Overdrive Ring (Turbo Crate skill)
	_turbo_ring = MeshInstance3D.new()
	var t_tor := TorusMesh.new()
	t_tor.inner_radius = 0.88
	t_tor.outer_radius = 1.04
	_turbo_ring.mesh = t_tor
	_turbo_ring.position = Vector3(0, 0.14, 0)
	var t_mat := StandardMaterial3D.new()
	t_mat.albedo_color = Color(0.95, 0.35, 1.0, 0.85)
	t_mat.emission_enabled = true
	t_mat.emission = Color(0.95, 0.32, 1.0)
	t_mat.emission_energy_multiplier = 1.6
	t_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_turbo_ring.material_override = t_mat
	_turbo_ring.visible = false
	add_child(_turbo_ring)

	# 8. Specialist Role Badge (Medic green cross / Engineer golden gear)
	if role == "medic":
		var m_mat := StandardMaterial3D.new()
		m_mat.albedo_color = Color(0.18, 0.98, 0.46)
		m_mat.emission_enabled = true
		m_mat.emission = Color(0.14, 0.95, 0.42)
		m_mat.emission_energy_multiplier = 1.5
		for sz in [Vector3(0.46, 0.14, 0.12), Vector3(0.14, 0.46, 0.12)]:
			var cm := MeshInstance3D.new()
			var cb := BoxMesh.new()
			cb.size = sz
			cm.mesh = cb
			cm.position = Vector3(0.0, 3.38, 0.0)
			cm.material_override = m_mat
			add_child(cm)
	elif role == "engineer":
		var e_mat := StandardMaterial3D.new()
		e_mat.albedo_color = Color(1.0, 0.80, 0.16)
		e_mat.emission_enabled = true
		e_mat.emission = Color(1.0, 0.72, 0.10)
		e_mat.emission_energy_multiplier = 1.5
		var gear := MeshInstance3D.new()
		var gm := TorusMesh.new()
		gm.inner_radius = 0.14
		gm.outer_radius = 0.25
		gear.mesh = gm
		gear.rotation.x = PI * 0.5
		gear.position = Vector3(0.0, 3.38, 0.0)
		gear.material_override = e_mat
		add_child(gear)

# ---- statistik ranking (hanya mencatat; tidak mengubah gameplay) ----
func _is_local_human(u: Object) -> bool:
	return u != null and is_instance_valid(u) and u is Node3D and bool(u.get("is_player_controlled")) and not bool(u.get("is_remote_player"))

func _is_player_team_unit(u: Object) -> bool:
	return u != null and is_instance_valid(u) and u is Node3D and (u as Node).is_in_group("units") and int(u.get("team")) == 0

func _stat_damage(main_node: Node, attacker: Node3D, dealt: float) -> void:
	if main_node == null or not ("stats" in main_node):
		return
	if team != 0 and _is_player_team_unit(attacker):
		main_node.stats.credit_unit(attacker.get_instance_id(), "damage", dealt, _is_local_human(attacker))
	if _is_local_human(attacker) and int(attacker.get("team")) != team:
		main_node.stats.add("damage", int(round(dealt)))

func _stat_credit_kill(main_node: Node) -> void:
	if main_node == null or not ("stats" in main_node) or _last_attacker_id == 0:
		return
	var now_s: float = float(Time.get_ticks_msec()) / 1000.0
	var killer_id: int = 0
	var killer: Object = instance_from_id(_last_attacker_id)
	if now_s - _last_attacker_t <= KILL_CREDIT_WINDOW and team != 0 and _is_player_team_unit(killer):
		killer_id = _last_attacker_id
		main_node.stats.credit_unit(killer_id, "kills", 1.0, _is_local_human(killer))
		if _is_local_human(killer):
			main_node.stats.add("kills")
	for hid in _hit_by.keys():
		if int(hid) == killer_id or now_s - float(_hit_by[hid]) > KILL_CREDIT_WINDOW:
			continue
		var helper: Object = instance_from_id(int(hid))
		if team != 0 and _is_player_team_unit(helper):
			main_node.stats.credit_unit(int(hid), "assists", 1.0, _is_local_human(helper))
			if _is_local_human(helper):
				main_node.stats.add("assists")

func equip_weapon(kind: String) -> void:
	weapon = kind
	if kind != "none":
		unit_xp += 15
	is_tank = (kind == "tank")
	if kind == "pistol":
		ammo = 18
		max_hp = maxf(max_hp, BASE_MAX_HP)
	elif kind == "bazooka":
		ammo = 8
	elif kind == "heavy":
		ammo = 14
		max_hp = HEAVY_MAX_HP
		hp = max_hp
	elif kind == "tank":
		ammo = TANK_AMMO
		max_hp = TANK_MAX_HP
		hp = max_hp
		if carried_crate != null and is_instance_valid(carried_crate):
			carried_crate.drop_or_throw(global_position + Vector3(0, 1.0, 0), Vector3(0, 3.0, 0))
			carried_crate = null
	else:
		ammo = 0
		is_tank = false
		max_hp = BASE_MAX_HP
		hp = minf(hp, max_hp)
	_update_visual_state()

# ambil isi peti Supply Drop: ganti senjata bila lebih baik / peluru habis, kalau tidak tambah amunisi
func collect_airdrop(kind: String) -> String:
	if weapon == "none" or ammo <= 0:
		equip_weapon(kind)
		return kind.to_upper()
	if weapon_queue.size() < MAX_WEAPON_QUEUE:
		weapon_queue.append(kind)
		return "%s → SLOT %d/3" % [kind.to_upper(), weapon_queue.size()]
	ammo += 8
	return "AMUNISI +8 (SLOT PENUH)"

func heal(amount: float) -> void:
	if is_dead:
		return
	var before := hp
	hp = minf(max_hp, hp + amount)
	var gained := int(roundf(hp - before))
	var main_node := get_tree().current_scene
	if main_node != null:
		if main_node.has_method("spawn_text_popup"):
			main_node.spawn_text_popup(global_position + Vector3(0, 3.1, 0), "+%d HP" % maxi(gained, int(roundf(amount))), Color(0.22, 1.0, 0.48))
		if main_node.has_method("play_sfx"):
			main_node.play_sfx("build", 0.5)
	_spawn_skill_ring(Color(0.18, 0.98, 0.45))
	_update_visual_state()

func activate_shield(amount: float = 100.0, duration: float = 11.0, force_now: bool = false) -> void:
	if is_dead:
		return
	var main_node := get_tree().current_scene
	if not force_now and shield_hp > 0.0 and shield_timer > 0.0:
		if armor_queue.size() < MAX_ARMOR_QUEUE:
			armor_queue.append({"amount": amount, "duration": duration})
			if main_node != null:
				if main_node.has_method("spawn_text_popup"):
					main_node.spawn_text_popup(global_position + Vector3(0, 3.2, 0), "ARMOR SLOT %d/3" % armor_queue.size(), Color(0.20, 0.92, 1.0))
				if main_node.has_method("play_sfx"):
					main_node.play_sfx("pickup", 1.0)
			return
	shield_max_hp = amount
	shield_hp = amount
	shield_timer = duration
	if main_node != null:
		if main_node.has_method("spawn_text_popup"):
			main_node.spawn_text_popup(global_position + Vector3(0, 3.2, 0), "SHIELD!", Color(0.20, 0.92, 1.0))
		if main_node.has_method("play_sfx"):
			main_node.play_sfx("build", 1.0)
	_spawn_skill_ring(Color(0.16, 0.90, 1.0))
	_update_visual_state()

func _try_pop_armor_queue() -> void:
	if is_dead or armor_queue.is_empty():
		return
	var slot: Dictionary = armor_queue.pop_front()
	activate_shield(float(slot.get("amount", 100.0)), float(slot.get("duration", 11.0)), true)
	var main_node := get_tree().current_scene
	if team == 0 and is_player_controlled and main_node != null and main_node.has_method("show_banner"):
		main_node.show_banner("ARMOR ANTREAN AKTIF! (Sisa: %d/3)" % armor_queue.size())

func activate_turbo(duration: float = 9.0) -> void:
	if is_dead:
		return
	turbo_timer = duration
	var main_node := get_tree().current_scene
	if main_node != null:
		if main_node.has_method("spawn_text_popup"):
			main_node.spawn_text_popup(global_position + Vector3(0, 3.2, 0), "TURBO!", Color(0.98, 0.42, 1.0))
		if main_node.has_method("play_sfx"):
			main_node.play_sfx("tank_build", -1.0)
	_spawn_skill_ring(Color(0.95, 0.35, 1.0))
	_update_visual_state()

func _spawn_skill_ring(col: Color) -> void:
	var root := get_tree().current_scene
	if root == null:
		return
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.65
	tor.outer_radius = 0.92
	ring.mesh = tor
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(col.r, col.g, col.b, 0.9)
	rmat.emission_enabled = true
	rmat.emission = col
	rmat.emission_energy_multiplier = 1.8
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = rmat
	root.add_child(ring)
	ring.global_position = global_position + Vector3(0, 0.25, 0)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector3(2.8, 1.0, 2.8), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ring, "global_position:y", global_position.y + 1.8, 0.35)
	tw.parallel().tween_property(rmat, "albedo_color:a", 0.0, 0.35)
	tw.tween_callback(ring.queue_free)

func refresh_player_cosmetics() -> void:
	if not is_player_controlled or is_remote_player:
		return
	var rc: Node = get_node_or_null("/root/RankingClient")
	var ld: Dictionary = rc.get_equipped_cosmetics() if (rc != null and rc.has_method("get_equipped_cosmetics")) else BuddyCosmetics.DEFAULT_LOADOUT
	BuddyCosmetics.apply_to_buddy(_buddy_inst, _head_node, ld)
	_active_trail_id = String(ld.get("trail", "trail_none"))
	_cosmetics_applied = true

func _update_visual_state() -> void:
	if is_player_controlled and not is_remote_player and not _cosmetics_applied:
		refresh_player_cosmetics()
	if _select_ring != null:
		_select_ring.visible = is_player_controlled
		var rscale := 1.55 if is_tank else 1.0
		_select_ring.scale = Vector3(rscale, 1.0, rscale)
	if _tank_group != null:
		_tank_group.visible = is_tank
	if _soldier_group != null:
		# Pilot peeks out of tank hatch when driving Mini Tank
		_soldier_group.position = Vector3(-0.22, 0.72, 0.25) if is_tank else Vector3.ZERO
		_soldier_group.scale = Vector3(0.62, 0.62, 0.62) if is_tank else Vector3.ONE

	var show_weapon := (not is_tank and weapon != "none" and carried_crate == null)
	if _pistol_node != null:
		_pistol_node.visible = show_weapon and weapon == "pistol"
	if _bazooka_node != null:
		_bazooka_node.visible = show_weapon and weapon == "bazooka"
	if _heavy_node != null:
		_heavy_node.visible = show_weapon and weapon == "heavy"

	if _hp_bar_fill != null:
		var ratio := clampf(hp / max_hp, 0.01, 1.0)
		_hp_bar_fill.scale.x = ratio
	if _shield_bar_fill != null:
		var has_sh := shield_hp > 0.0 and shield_timer > 0.0
		_shield_bar_fill.visible = has_sh
		if has_sh:
			_shield_bar_fill.scale.x = clampf(shield_hp / maxf(shield_max_hp, 1.0), 0.02, 1.0)
	if _shield_bubble != null:
		var show_sh := shield_hp > 0.0 and shield_timer > 0.0
		_shield_bubble.visible = show_sh
		if show_sh:
			var sc := 1.48 if is_tank else 1.0
			_shield_bubble.scale = Vector3(sc, sc, sc)
	if _turbo_ring != null:
		_turbo_ring.visible = turbo_timer > 0.0

func _animate_limbs(moving: bool, delta: float) -> void:
	if is_tank:
		if _tank_barrel != null:
			var target_z := 0.25 if _recoil_timer > 0.0 else 0.0
			_tank_barrel.position.z = lerpf(_tank_barrel.position.z, target_z, 14.0 * delta)
		return

	if moving:
		_bob_phase += delta * 10.5 * clampf(_vel_smooth.length() / maxf(move_speed, 0.1), 0.45, 1.5)
		_body_root.position.y = absf(sin(_bob_phase)) * 0.14
		var swing := sin(_bob_phase) * 0.65
		if _leg_l != null:
			_leg_l.rotation.x = swing
		if _leg_r != null:
			_leg_r.rotation.x = -swing
	else:
		_body_root.position.y = lerpf(_body_root.position.y, 0.0, 10.0 * delta)
		if _leg_l != null:
			_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, 10.0 * delta)
		if _leg_r != null:
			_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, 10.0 * delta)

	# Arm poses: carrying crate overhead, aiming weapon (+X rotates hanging arm forward toward -Z), or walking swing
	if carried_crate != null:
		if _arm_l != null:
			_arm_l.rotation.x = lerpf(_arm_l.rotation.x, 2.55, 14.0 * delta)
		if _arm_r != null:
			_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 2.55, 14.0 * delta)
	elif weapon != "none":
		var kick := 0.28 if _recoil_timer > 0.0 else 0.0
		var arm_r_tgt: float = (1.82 + kick * 0.6) if weapon == "bazooka" else (1.45 + kick)
		if _arm_r != null:
			_arm_r.rotation.x = lerpf(_arm_r.rotation.x, arm_r_tgt, 16.0 * delta)
		if _arm_l != null:
			var arm_l_tgt: float = 0.88 if weapon == "heavy" else (0.45 if weapon == "bazooka" else (-sin(_bob_phase) * 0.35 if moving else 0.0))
			_arm_l.rotation.x = lerpf(_arm_l.rotation.x, arm_l_tgt, 12.0 * delta)
		if _weapon_holder != null:
			_weapon_holder.position.z = lerpf(_weapon_holder.position.z, -0.34 if _recoil_timer > 0.0 else -0.52, 16.0 * delta)
	else:
		var arm_swing := sin(_bob_phase) * 0.55 if moving else 0.0
		if _arm_l != null:
			_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -arm_swing, 10.0 * delta)
		if _arm_r != null:
			_arm_r.rotation.x = lerpf(_arm_r.rotation.x, arm_swing, 10.0 * delta)

func get_facing_yaw() -> float:
	return _body_root.rotation.y if _body_root != null else rotation.y

func get_facing_dir() -> Vector3:
	return _facing.normalized() if _facing.length_squared() > 0.001 else Vector3.FORWARD

func set_facing_dir(dir: Vector3) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() > 0.001:
		_facing = flat.normalized()
		var yaw: float = atan2(-_facing.x, -_facing.z)
		_remote_target_yaw = yaw
		if _body_root != null:
			_body_root.rotation.y = yaw

func apply_remote_pose(pos: Vector3, yaw: float) -> void:
	_remote_target_pos = pos
	_remote_target_yaw = yaw
	_has_remote_pose = true

func apply_remote_state(pos: Vector3, yaw: float, hp_val: float, alive: bool = true, w_kind: String = "", sh_hp: float = -1.0, tank_flag: int = -1) -> void:
	_remote_target_pos = pos
	_remote_target_yaw = yaw
	_has_remote_pose = true
	visible = alive
	if alive:
		if tank_flag >= 0:
			var want_tank: bool = (tank_flag == 1)
			if is_tank != want_tank:
				is_tank = want_tank
				max_hp = TANK_MAX_HP if is_tank else BASE_MAX_HP
		if w_kind != "" and w_kind != weapon:
			equip_weapon(w_kind)
		if sh_hp >= 0.0:
			shield_hp = sh_hp
			shield_timer = 15.0 if sh_hp > 0.0 else 0.0
		hp = clampf(hp_val, 1.0, max_hp)
		_update_visual_state()

func apply_authoritative_local_state(hp_val: float, w_kind: String, ammo_val: int, sh_hp: float, tank_flag: bool) -> void:
	var prev_hp: float = hp
	if w_kind != "" and w_kind != weapon:
		equip_weapon(w_kind)
	if is_tank != tank_flag:
		is_tank = tank_flag
		max_hp = TANK_MAX_HP if is_tank else BASE_MAX_HP
	if w_kind != "" and w_kind != "none":
		ammo = ammo_val
	shield_hp = maxf(0.0, sh_hp)
	shield_timer = 15.0 if shield_hp > 0.0 else 0.0
	hp = clampf(hp_val, 1.0, max_hp)
	if prev_hp - hp >= 5.0:
		var main_node := get_tree().current_scene
		if main_node != null and main_node.has_method("spawn_damage_popup"):
			main_node.spawn_damage_popup(global_position + Vector3(0, 2.95, 0), int(roundf(prev_hp - hp)), Color(1.0, 0.4, 0.35))
	_update_visual_state()

func force_net_death() -> void:
	if is_dead:
		return
	hp = 0.0
	is_dead = true
	if carried_crate != null and is_instance_valid(carried_crate):
		carried_crate.drop_or_throw(global_position + Vector3(0, 1.0, 0), Vector3(0, 3.0, 0))
		carried_crate = null
	var main_node := get_tree().current_scene
	if main_node != null and main_node.has_method("on_unit_died"):
		main_node.on_unit_died(self)
	queue_free()

func _physics_process(delta: float) -> void:
	if is_dead:
		return

	var main_node := get_tree().current_scene
	if main_node != null and main_node.has_method("is_match_active") and not main_node.is_match_active():
		return

	if fire_cooldown > 0.0:
		fire_cooldown -= delta
	if _recoil_timer > 0.0:
		_recoil_timer -= delta
	if _low_hp_warn_cd > 0.0:
		_low_hp_warn_cd -= delta
	if shield_timer > 0.0:
		shield_timer -= delta
		if _shield_bubble != null and _shield_bubble.visible:
			_shield_bubble.rotation.y += delta * 1.4
		if shield_timer <= 0.0:
			shield_hp = 0.0
			_try_pop_armor_queue()
	if turbo_timer > 0.0:
		turbo_timer -= delta
		if _turbo_ring != null and _turbo_ring.visible:
			var tp := 1.0 + sin(Time.get_ticks_msec() * 0.015) * 0.14
			_turbo_ring.scale = Vector3(tp, 1.0, tp)

	if _knockback.length_squared() > 0.05:
		_knockback = _knockback.lerp(Vector3.ZERO, 8.0 * delta)
	else:
		_knockback = Vector3.ZERO

	if is_remote_player:
		var moving_r: bool = false
		if _has_remote_pose:
			var prev_p: Vector3 = global_position
			global_position = global_position.lerp(_remote_target_pos, minf(1.0, 14.0 * delta))
			if _body_root != null:
				_body_root.rotation.y = lerp_angle(_body_root.rotation.y, _remote_target_yaw, minf(1.0, 16.0 * delta))
			_facing = Vector3(-sin(_remote_target_yaw), 0.0, -cos(_remote_target_yaw))
			var step_v: Vector3 = (global_position - prev_p) / maxf(delta, 0.001)
			_vel_smooth = Vector3(step_v.x, 0.0, step_v.z)
			moving_r = _vel_smooth.length() > 0.6
		_animate_limbs(moving_r, delta)
		return

	var move_dir := Vector3.ZERO
	if is_player_controlled:
		move_dir = _get_player_input()
	else:
		move_dir = _run_ai(delta)

	var spd := move_speed
	if is_tank:
		spd = move_speed * 0.88
	elif carried_crate != null:
		spd = move_speed * 0.82
	if turbo_timer > 0.0:
		spd *= 1.42
	if _in_water:
		spd *= 0.52

	if not is_player_controlled and team != 0 and main_node != null and main_node.has_method("get_ai_speed_mult"):
		spd *= main_node.get_ai_speed_mult()

	# medan berbukit: menanjak melambat, menurun sedikit lebih cepat
	if move_dir.length_squared() > 0.04 and main_node != null and main_node.has_method("get_ground_height"):
		var h_now: float = main_node.get_ground_height(global_position.x, global_position.z)
		var ahead: Vector3 = move_dir.normalized() * 1.2
		var h_ahead: float = main_node.get_ground_height(global_position.x + ahead.x, global_position.z + ahead.z)
		var slope: float = (h_ahead - h_now) / 1.2
		spd *= clampf(1.0 - slope * 0.45, 0.6, 1.2)

	var want := Vector3(move_dir.x, 0.0, move_dir.z) * spd
	var rate: float = ACCEL if want.length_squared() > _vel_smooth.length_squared() else DECEL
	_vel_smooth = _vel_smooth.move_toward(want, rate * delta)
	velocity.x = _vel_smooth.x + _knockback.x
	velocity.z = _vel_smooth.z + _knockback.z
	velocity.y = 0.0

	var prev_pos: Vector3 = global_position
	move_and_slide()

	if is_player_controlled and not is_remote_player and not is_tank and not is_dead and _active_trail_id != "trail_none" and _vel_smooth.length_squared() > 2.2:
		_trail_acc += delta
		if _trail_acc >= 0.11:
			_trail_acc = 0.0
			BuddyCosmetics.spawn_trail_step(get_parent(), global_position, _active_trail_id)

	# batas arena, danau tidak bisa dimasuki, tinggi badan mengikuti kontur tanah
	var nx: float = global_position.x
	var nz: float = global_position.z
	var half_v := Vector2(21.0, 14.0)
	if main_node != null and main_node.has_method("get_arena_half"):
		var hv: Vector2 = main_node.get_arena_half()
		half_v = hv - Vector2(5.0, 5.0)
	nx = clampf(nx, -half_v.x, half_v.x)
	nz = clampf(nz, -half_v.y, half_v.y)
	# Player (dan unit yang terlempar) boleh masuk air & tenggelam; AI patroli tetap menghindar
	if not is_player_controlled and _knockback.length_squared() < 1.5 and main_node != null and main_node.has_method("is_walkable"):
		var walk_ok: bool = main_node.is_walkable(nx, nz)
		if not walk_ok:
			var ok_x: bool = main_node.is_walkable(nx, prev_pos.z)
			var ok_z: bool = main_node.is_walkable(prev_pos.x, nz)
			if ok_x:
				nz = prev_pos.z
			elif ok_z:
				nx = prev_pos.x
			else:
				nx = prev_pos.x
				nz = prev_pos.z

	var gy: float = 0.0
	if main_node != null and main_node.has_method("get_ground_height"):
		gy = main_node.get_ground_height(nx, nz)

	_in_water = (main_node != null and main_node.has_method("is_water_at") and main_node.is_water_at(nx, nz))
	if _in_water and main_node.has_method("get_water_level"):
		var wy: float = main_node.get_water_level()
		# Tenggelam sebagian di bawah permukaan air
		global_position = Vector3(nx, maxf(gy, wy - 0.65), nz)
		_process_water_drowning(delta, wy)
	else:
		global_position = Vector3(nx, gy, nz)
		_drown_timer = 0.0

	if _drown_banner_cd > 0.0:
		_drown_banner_cd -= delta
	_process_specialist_role(delta)

	var moving := move_dir.length_squared() > 0.04
	if moving:
		_facing = move_dir.normalized()
		var target_yaw := atan2(-_facing.x, -_facing.z)
		var turn_spd := 5.5 if is_tank else 9.0
		_body_root.rotation.y = lerp_angle(_body_root.rotation.y, target_yaw, turn_spd * delta)

	_animate_limbs(moving, delta)

	if carried_crate != null:
		if is_instance_valid(carried_crate):
			carried_crate.global_position = global_position + Vector3(0, 2.95, 0)
			carried_crate.rotation.y = _body_root.rotation.y
		else:
			carried_crate = null
			_update_visual_state()

	_update_visual_state()

func _process_water_drowning(delta: float, water_y: float) -> void:
	_drown_timer += delta
	_ripple_timer += delta
	var main_node := get_tree().current_scene
	if _ripple_timer >= 0.45:
		_ripple_timer = 0.0
		_spawn_water_ripple(Vector3(global_position.x, water_y + 0.04, global_position.z))
	if _drown_timer >= 0.65:
		_drown_timer = 0.0
		hp -= 16.0
		if main_node != null:
			if is_player_controlled:
				if main_node.has_method("add_player_xp"):
					main_node.add_player_xp(-5)
				if main_node.has_method("spawn_text_popup"):
					main_node.spawn_text_popup(global_position + Vector3(0, 3.0, 0), "TENGGELAM! -16 HP  -5 XP", Color(0.28, 0.82, 1.0))
				if _drown_banner_cd <= 0.0 and main_node.has_method("show_banner"):
					_drown_banner_cd = 4.0
					main_node.show_banner("AWAS TENGGELAM! NAIK KE DARAT! (-XP)")
			elif main_node.has_method("spawn_text_popup"):
				main_node.spawn_text_popup(global_position + Vector3(0, 3.0, 0), "TENGGELAM -16", Color(0.28, 0.82, 1.0))
		if hp <= 0.0:
			take_damage(1.0, Vector3.ZERO, -1)
		else:
			_update_visual_state()

func _spawn_water_ripple(pos: Vector3) -> void:
	var root := get_tree().current_scene
	if root == null:
		return
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.45
	tor.outer_radius = 0.60
	ring.mesh = tor
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.94, 1.0, 0.75)
	mat.emission_enabled = true
	mat.emission = Color(0.50, 0.88, 1.0)
	mat.emission_energy_multiplier = 0.8
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = mat
	root.add_child(ring)
	ring.global_position = pos
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector3(2.4, 1.0, 2.4), 0.50)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.50)
	tw.tween_callback(ring.queue_free)

func _process_specialist_role(delta: float) -> void:
	if role == "soldier" or is_dead:
		return
	_role_cd -= delta
	if _role_cd > 0.0:
		return
	var main_node := get_tree().current_scene
	if role == "medic":
		_role_cd = 2.6
		var healed_any := false
		for u in get_tree().get_nodes_in_group("units"):
			if not is_instance_valid(u) or u.is_dead or u.team != team:
				continue
			if u.hp < u.max_hp and global_position.distance_to(u.global_position) <= 6.5:
				u.heal(22.0)
				healed_any = true
		if healed_any:
			_spawn_skill_ring(Color(0.18, 0.98, 0.46))

func _get_player_input() -> Vector3:
	var main_node := get_tree().current_scene
	var joy := Vector2.ZERO
	if main_node != null and main_node.has_method("get_joystick_vector"):
		joy = main_node.get_joystick_vector()

	var kx := Input.get_axis("ui_left", "ui_right")
	var kz := Input.get_axis("ui_up", "ui_down")
	var vec := Vector2(joy.x + kx, joy.y + kz)
	var mag: float = vec.length()
	if mag > 1.0:
		vec = vec.normalized()
		mag = 1.0
	if mag < 0.1:
		return Vector3.ZERO
	var curved: float = pow((mag - 0.1) / 0.9, 1.2)
	vec = vec / mag * maxf(curved, 0.21)
	return Vector3(vec.x, 0.0, vec.y)

# arah menuju goal: lurus kalau jalur bersih, kalau tidak ikuti jalur A* (menghindari danau & rintangan)
func _nav_dir(goal: Vector3) -> Vector3:
	var to := goal - global_position
	to.y = 0.0
	var dist := to.length()
	if dist < 0.2:
		return Vector3.ZERO
	var main_node := get_tree().current_scene
	if main_node == null or not main_node.has_method("find_path"):
		return to / dist

	if dist < 24.0:
		var clear: bool = main_node.is_line_walkable(global_position, goal)
		if clear:
			_path = PackedVector3Array()
			return to / dist

	if _path.is_empty() or _path_timer <= 0.0 or _path_goal.distance_to(goal) > 5.0:
		_path = main_node.find_path(global_position, goal)
		_path_idx = 0
		_path_goal = goal
		_path_timer = 0.9
	if _path.is_empty():
		return to / dist

	# loncat ke titik terjauh di depan yang masih terlihat lurus (jalur lebih halus)
	var best := _path_idx
	var limit := mini(_path.size(), _path_idx + 7)
	for i in range(_path_idx, limit):
		if i == _path_idx:
			continue
		var seen: bool = main_node.is_line_walkable(global_position, _path[i])
		if seen:
			best = i
	_path_idx = best
	while _path_idx < _path.size() - 1:
		var wp0 := _path[_path_idx]
		if Vector2(global_position.x - wp0.x, global_position.z - wp0.z).length() < 1.5:
			_path_idx += 1
		else:
			break
	var wp := _path[_path_idx]
	var dir := wp - global_position
	dir.y = 0.0
	if dir.length() < 0.1:
		return to / dist
	return dir.normalized()

func _run_ai(delta: float) -> Vector3:
	_ai_timer -= delta
	_path_timer -= delta
	var main_node := get_tree().current_scene
	var pad: Node3D = null
	if main_node != null and main_node.has_method("get_team_pad"):
		pad = main_node.get_team_pad(team)

	var order_attack := false
	var blue_order := "crate"
	if team == 0 and main_node != null:
		if main_node.has_method("get_blue_order"):
			blue_order = String(main_node.get_blue_order())
		if main_node.has_method("is_blue_order_attack"):
			order_attack = main_node.is_blue_order_attack()

	# Perintah taktis skuad khusus tim pemain (team == 0): FOLLOW / RAID / DEFEND / HIDE
	if team == 0 and carried_crate == null:
		if blue_order == "follow":
			var leader: Node3D = main_node.get_active_player() if (main_node != null and main_node.has_method("get_active_player")) else null
			var near_en := _find_nearest_enemy_unit(-1)
			if near_en != null and global_position.distance_to(near_en.global_position) < 16.0:
				var aim_d := near_en.global_position - global_position
				aim_d.y = 0.0
				if aim_d.length_squared() > 0.01:
					_facing = aim_d.normalized()
					if weapon != "none" and ammo > 0 and _ai_timer <= 0.0:
						action_fire()
						_ai_timer = 0.35
			if leader != null and is_instance_valid(leader) and leader != self:
				var slot_ang: float = float(get_instance_id() % 6) * 1.05
				var form_p := leader.global_position + Vector3(cos(slot_ang) * 4.2, 0.0, sin(slot_ang) * 4.2)
				if global_position.distance_to(form_p) > 2.2:
					return _nav_dir(form_p)
				return Vector3.ZERO
		elif blue_order == "raid":
			var ebase := _find_enemy_base(-1)
			var near_en2 := _find_nearest_enemy_unit(-1)
			if near_en2 != null and global_position.distance_to(near_en2.global_position) < 12.0:
				var ad2 := near_en2.global_position - global_position
				ad2.y = 0.0
				if ad2.length_squared() > 0.01:
					_facing = ad2.normalized()
					if _ai_timer <= 0.0:
						action_fire()
						_ai_timer = 0.35
			if ebase != null:
				var to_b := ebase.global_position - global_position
				to_b.y = 0.0
				if to_b.length() > (12.0 if weapon != "none" else 3.2):
					return _nav_dir(ebase.global_position)
				_facing = to_b.normalized()
				if _ai_timer <= 0.0:
					action_fire()
					_ai_timer = 0.35
				return Vector3.ZERO
		elif blue_order == "defend":
			if pad != null:
				var near_en3 := _find_nearest_enemy_unit(-1)
				if near_en3 != null and near_en3.global_position.distance_to(pad.global_position) < 20.0:
					var to_e3 := near_en3.global_position - global_position
					to_e3.y = 0.0
					if to_e3.length_squared() > 0.01:
						_facing = to_e3.normalized()
						if to_e3.length() < (15.0 if weapon != "none" else 3.0) and _ai_timer <= 0.0:
							action_fire()
							_ai_timer = 0.35
						if to_e3.length() > (11.0 if weapon != "none" else 2.2):
							return _nav_dir(near_en3.global_position)
					return Vector3.ZERO
				var guard_ang: float = float(get_instance_id() % 6) * 1.05
				var guard_p := pad.global_position + Vector3(cos(guard_ang) * 6.0, 0.0, sin(guard_ang) * 6.0)
				if global_position.distance_to(guard_p) > 2.4:
					return _nav_dir(guard_p)
				return Vector3.ZERO
		elif blue_order == "hide":
			var near_en4 := _find_nearest_enemy_unit(-1)
			var cover_p := pad.global_position if pad != null else Vector3.ZERO
			if near_en4 != null:
				var away := global_position - near_en4.global_position
				away.y = 0.0
				if away.length_squared() > 0.01:
					cover_p = (pad.global_position if pad != null else global_position) + away.normalized() * 8.5
				# Ambush hanya jika musuh sangat dekat (< 11m)
				if global_position.distance_to(near_en4.global_position) < 11.0:
					var ad4 := near_en4.global_position - global_position
					ad4.y = 0.0
					_facing = ad4.normalized()
					if _ai_timer <= 0.0:
						action_fire()
						_ai_timer = 0.35
			if global_position.distance_to(cover_p) > 3.0:
				return _nav_dir(cover_p)
			return Vector3.ZERO

	# Battle Royale: dekat/di luar badai -> lari ke zona aman dulu
	if main_node != null and main_node.has_method("storm_is_outside"):
		var in_storm: bool = main_node.storm_is_outside(global_position, -4.0)
		if in_storm:
			var safe_c: Vector3 = main_node.get_storm_center()
			return _nav_dir(safe_c)

	# Mode Modular (Bomb / Flags / Kill): delegasikan tujuan AI ke kontroler mode
	if main_node != null and main_node.has_method("get_mode_ai_target"):
		var bt: Dictionary = main_node.get_mode_ai_target(self)
		if bool(bt.get("active", false)):
			var tgt_p: Vector3 = bt["pos"]
			if global_position.distance_to(tgt_p) > float(bt.get("stop_r", 2.0)):
				return _nav_dir(tgt_p)
			return Vector3.ZERO

	# 1. If carrying an armed prank bomb -> panic & throw it toward nearest enemy!
	if carried_crate != null and is_instance_valid(carried_crate):
		if carried_crate.has_method("is_armed_bomb") and carried_crate.is_armed_bomb():
			var en := _find_nearest_enemy_unit()
			if en != null:
				var d_en := en.global_position - global_position
				d_en.y = 0.0
				if d_en.length_squared() > 0.01:
					_facing = d_en.normalized()
			action_crate()
			return Vector3.ZERO
		if pad == null:
			action_crate()
			return Vector3.ZERO
		var to_pad := pad.global_position - global_position
		to_pad.y = 0.0
		if to_pad.length() < 2.2:
			action_crate()
			var pwr: int = pad.get_effective_power()
			if pwr >= 4 or (pwr >= 2 and randf() < 0.65) or (weapon == "none" and pwr >= 1 and randf() < 0.45):
				action_build()
			return Vector3.ZERO
		return _nav_dir(pad.global_position)

	# 2a. If pad already finished crafting a weapon/tank -> go claim it!
	if pad != null and not is_tank and carried_crate == null and pad.has_method("has_ready_item") and pad.has_ready_item():
		var wants_item: bool = (weapon == "none") or (pad.ready_item == "tank") or (pad.ready_item == "heavy" and weapon == "pistol")
		if wants_item:
			return _nav_dir(pad.global_position)

	# 2b. If pad has crates ready and is not busy -> trigger timed build
	if pad != null and not pad.is_busy() and weapon == "none" and pad.get_effective_power() >= 1:
		var to_pad2 := pad.global_position - global_position
		to_pad2.y = 0.0
		if to_pad2.length() < 2.5:
			action_build()
			return Vector3.ZERO
		return _nav_dir(pad.global_position)

	# 2c. Specialist Role AI: Medic escorts wounded ally (basecamp tidak bisa di-heal)
	if role == "medic" and carried_crate == null:
		var wounded_ally: Node3D = null
		var lowest_ratio: float = 0.80
		for u in get_tree().get_nodes_in_group("units"):
			if not is_instance_valid(u) or u.is_dead or u.team != team or u == self:
				continue
			var r_hp: float = u.hp / maxf(u.max_hp, 1.0)
			if r_hp < lowest_ratio:
				lowest_ratio = r_hp
				wounded_ally = u
		if wounded_ally != null and global_position.distance_to(wounded_ally.global_position) > 4.5:
			return _nav_dir(wounded_ally.global_position)

	# 3. Decide between ATTACK vs COLLECT_CRATE (pakai target diplomasi/dendam agar AI saling serang adil)
	var pref_team: int = -1
	if team != 0 and main_node != null and main_node.has_method("get_ai_target_team"):
		pref_team = main_node.get_ai_target_team(team)

	var any_enemy := _find_nearest_enemy_unit(-1)
	var pref_enemy := _find_nearest_enemy_unit(pref_team) if pref_team >= 0 else any_enemy
	var should_fight := (weapon != "none" and ammo > 0) or order_attack
	if team != 0 and weapon == "none" and any_enemy != null and global_position.distance_to(any_enemy.global_position) < 6.5:
		should_fight = true

	if should_fight:
		var target_pos := Vector3.ZERO
		var has_target := false
		var pref_base := _find_enemy_base(pref_team)
		# Cek ancaman jarak dekat / musuh menyerang markas sendiri -> bela diri dulu
		var threat_close := false
		if any_enemy != null:
			var d_any: float = global_position.distance_to(any_enemy.global_position)
			var near_own_base := (pad != null and any_enemy.global_position.distance_to(pad.global_position) < 16.0)
			if d_any < 11.5 or near_own_base:
				threat_close = true

		if threat_close and any_enemy != null:
			target_pos = any_enemy.global_position
			has_target = true
		elif pref_enemy != null and (pref_base == null or global_position.distance_to(pref_enemy.global_position) < 32.0):
			target_pos = pref_enemy.global_position
			has_target = true
		elif pref_base != null:
			target_pos = pref_base.global_position
			has_target = true
		elif any_enemy != null:
			target_pos = any_enemy.global_position
			has_target = true

		if has_target:
			var to_enemy := target_pos - global_position
			to_enemy.y = 0.0
			var dist := to_enemy.length()
			var attack_range := 11.5 if is_tank else (9.5 if weapon != "none" else 2.2)
			var has_los: bool = true
			if weapon != "none" and main_node != null and main_node.has_method("has_line_of_sight"):
				has_los = bool(main_node.has_line_of_sight(global_position + Vector3(0, 1.15, 0), target_pos + Vector3(0, 1.15, 0)))
			if dist <= attack_range and has_los:
				if dist > 0.05:
					_facing = to_enemy.normalized()
					_body_root.rotation.y = atan2(-_facing.x, -_facing.z)
				action_fire()
				if dist < attack_range * 0.55:
					return -to_enemy.normalized() * 0.35
				return Vector3.ZERO
			return _nav_dir(target_pos)

	# 4. Collect nearest free crate (prioritize Golden Crate if nearby)
	if not is_tank and pad != null and pad.has_space():
		var crate := _find_nearest_free_crate()
		if crate != null:
			var to_crate := crate.global_position - global_position
			to_crate.y = 0.0
			if to_crate.length() < 1.7:
				action_crate()
				return Vector3.ZERO
			return _nav_dir(crate.global_position)

	# 5. Jaga area markas sendiri
	if pad != null:
		if _ai_timer <= 0.0:
			_ai_timer = 3.0 + randf() * 2.0
			var ang := randf() * TAU
			var rad := randf_range(4.0, 10.0)
			_idle_goal = pad.global_position + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		if global_position.distance_to(_idle_goal) < 1.5:
			return Vector3.ZERO
		return _nav_dir(_idle_goal) * 0.55
	return Vector3.ZERO

func _find_nearest_free_crate() -> Node3D:
	var best: Node3D = null
	var best_score := 999.0
	var need_heal := hp < max_hp * 0.60
	for c in get_tree().get_nodes_in_group("crates"):
		if not is_instance_valid(c) or c.is_carried or c.is_on_pad or c.is_falling:
			continue
		if c.has_method("is_armed_bomb") and c.is_armed_bomb():
			continue
		var d := global_position.distance_to(c.global_position)
		var bonus := 0.0
		if c.is_golden:
			bonus = 4.5
		elif c.crate_type == "health" and need_heal:
			bonus = 10.0
		elif c.crate_type == "shield" or c.crate_type == "turbo":
			bonus = 3.5
		elif c.crate_type == "weapon":
			bonus = 16.0 if (weapon == "none" or ammo <= 2) else 5.0
		var score := d - bonus
		if score < best_score:
			best_score = score
			best = c
	return best

func _find_nearest_enemy_unit(filter_team: int = -1) -> Node3D:
	var best: Node3D = null
	var best_d := 999.0
	for u in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(u) or u.is_dead or u.team == team:
			continue
		if filter_team >= 0 and u.team != filter_team:
			continue
		var d := global_position.distance_to(u.global_position)
		if d < best_d:
			best_d = d
			best = u
	return best

func _find_enemy_base(filter_team: int = -1) -> Node3D:
	var best: Node3D = null
	var best_d := 99999.0
	for b in get_tree().get_nodes_in_group("bases"):
		if not is_instance_valid(b):
			continue
		var bt: int = int(b.get_meta("team", -1))
		if bt == team:
			continue
		if filter_team >= 0 and bt == filter_team:
			return b
		var d := global_position.distance_to(b.global_position)
		if d < best_d:
			best_d = d
			best = b
	return best

func _auto_aim_for_player() -> void:
	var max_range := 15.0 if is_tank else 13.0
	var best_pos := Vector3.ZERO
	var best_score := 999.0
	var found := false
	var main_node := get_tree().current_scene
	var eye := global_position + Vector3(0, 1.15, 0)

	for u in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(u) or u.is_dead or u.team == team:
			continue
		var d := global_position.distance_to(u.global_position)
		if d < max_range:
			var blocked: bool = (main_node != null and main_node.has_method("has_line_of_sight") and not bool(main_node.has_line_of_sight(eye, u.global_position + Vector3(0, 1.1, 0))))
			var sc: float = d + (12.0 if blocked else 0.0)
			if sc < best_score:
				best_score = sc
				best_pos = u.global_position
				found = true

	for npc in get_tree().get_nodes_in_group("neutral_npcs"):
		if not is_instance_valid(npc) or npc.is_dead:
			continue
		var dn := global_position.distance_to(npc.global_position)
		if dn < max_range:
			var sc_n := dn + 1.5
			if sc_n < best_score:
				best_score = sc_n
				best_pos = npc.global_position
				found = true

	for tur in get_tree().get_nodes_in_group("turrets"):
		if not is_instance_valid(tur) or tur.is_dead or tur.team == team:
			continue
		var dt := global_position.distance_to(tur.global_position)
		if dt < max_range:
			var sc_t := dt + 2.0
			if sc_t < best_score:
				best_score = sc_t
				best_pos = tur.global_position
				found = true

	if not found:
		var ebase := _find_enemy_base()
		if ebase != null:
			var bd := global_position.distance_to(ebase.global_position)
			if bd < max_range + 1.5:
				best_pos = ebase.global_position
				found = true

	if found:
		var dir := best_pos - global_position
		dir.y = 0.0
		if dir.length_squared() > 0.01:
			_facing = dir.normalized()
			_body_root.rotation.y = atan2(-_facing.x, -_facing.z)

func _get_muzzle_world_pos(w_kind: String, tank_mode: bool) -> Vector3:
	if tank_mode or w_kind == "tank":
		return global_position + Vector3(0.0, 1.24, 0.0) + _facing.normalized() * 2.05
	if _weapon_holder != null and is_instance_valid(_weapon_holder):
		var local_tip := Vector3(0.0, -0.02, -0.82)
		if w_kind == "bazooka":
			local_tip = Vector3(-0.06, 0.34, -0.95)
		elif w_kind == "heavy":
			local_tip = Vector3(0.06, 0.02, -1.08)
		return _weapon_holder.to_global(local_tip)
	return global_position + Vector3(0.0, 1.15, 0.0) + _facing.normalized() * 1.0

func _spawn_muzzle_flash(pos: Vector3, col: Color, radius: float) -> void:
	var root := get_tree().current_scene
	if root == null:
		return
	var fx := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	fx.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 3.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fx.material_override = mat
	root.add_child(fx)
	fx.global_position = pos
	var tw := fx.create_tween()
	tw.tween_property(fx, "scale", Vector3(1.8, 1.8, 1.8), 0.1)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.1)
	tw.tween_callback(fx.queue_free)

func action_crate() -> void:
	if is_dead:
		return
	var main_node := get_tree().current_scene
	var pad: Node3D = null
	if main_node != null and main_node.has_method("get_team_pad"):
		pad = main_node.get_team_pad(team)

	# If currently carrying a crate: place on pad (unless armed bomb) or throw it
	if carried_crate != null and is_instance_valid(carried_crate):
		var is_bomb: bool = carried_crate.has_method("is_armed_bomb") and carried_crate.is_armed_bomb()
		if not is_bomb and pad != null and global_position.distance_to(pad.global_position) < 4.2 and pad.has_space():
			pad.add_crate(carried_crate)
			carried_crate = null
			if main_node != null and main_node.has_method("play_sfx"):
				main_node.play_sfx("drop")
			_update_visual_state()
			return
		var throw_spd := 12.0 if is_bomb else 6.5
		var toss_pos := global_position + _facing * 1.1 + Vector3(0, 1.2, 0)
		carried_crate.drop_or_throw(toss_pos, _facing * throw_spd + Vector3(0, 4.8, 0))
		carried_crate = null
		if main_node != null and main_node.has_method("play_sfx"):
			main_node.play_sfx("drop")
		_update_visual_state()
		return

	var nearest: Node3D = null
	var best_d := 4.8
	for c in get_tree().get_nodes_in_group("crates"):
		if not is_instance_valid(c) or c.is_carried:
			continue
		if c.is_on_pad and c.pad_owner != null and is_instance_valid(c.pad_owner) and c.pad_owner.is_building:
			continue
		if c.is_falling and (c.global_position.y - global_position.y) > 2.2:
			continue
		var d := Vector2(global_position.x - c.global_position.x, global_position.z - c.global_position.z).length()
		if d < best_d:
			best_d = d
			nearest = c

	if nearest != null:
		# Instant-use skill & health crates
		if nearest.crate_type == "health":
			heal(95.0)
			if team == 0 and main_node != null and main_node.has_method("show_banner"):
				main_node.show_banner("HEALTH CRATE! (+95 HP PULIH)")
			nearest.queue_free()
			return
		elif nearest.crate_type == "shield":
			var had_sh: bool = (shield_hp > 0.0 and shield_timer > 0.0)
			var q_before: int = armor_queue.size()
			activate_shield(100.0, 11.0)
			if team == 0 and main_node != null and main_node.has_method("show_banner"):
				if had_sh and armor_queue.size() > q_before:
					main_node.show_banner("ARMOR DISIMPAN KE ANTREAN! (%d/3 SLOT)" % armor_queue.size())
				else:
					main_node.show_banner("SHIELD CRATE! (+100 PERISAI ENERGI)")
			nearest.queue_free()
			return
		elif nearest.crate_type == "turbo":
			activate_turbo(9.0)
			if team == 0 and main_node != null and main_node.has_method("show_banner"):
				main_node.show_banner("TURBO CRATE! (SPEED & RAPID FIRE!)")
			nearest.queue_free()
			return
		elif nearest.crate_type == "weapon":
			var got: String = collect_airdrop(String(nearest.weapon_kind))
			if team == 0 and main_node != null and main_node.has_method("show_banner"):
				main_node.show_banner("SUPPLY DROP: %s!" % got)
			if main_node != null and main_node.has_method("play_sfx"):
				main_node.play_sfx("pickup", 2.0)
			nearest.queue_free()
			return

		# Standard / Golden / Prank Bomb crates
		nearest.pick_up(self)
		carried_crate = nearest
		if nearest.crate_type == "bomb":
			nearest.arm_bomb(self)
		elif nearest.is_golden:
			heal(45.0)
			if team == 0 and main_node != null and main_node.has_method("show_banner"):
				main_node.show_banner("GOLDEN CRATE! (+45 HP & 2x POWER DI PAD)")
			if main_node != null and main_node.has_method("play_sfx"):
				main_node.play_sfx("pickup", 1.5)
		else:
			if main_node != null and main_node.has_method("play_sfx"):
				main_node.play_sfx("pickup", 0.0)
		_update_visual_state()
	elif is_player_controlled and main_node != null and main_node.has_method("show_banner"):
		main_node.show_banner("Dekati peti untuk mengangkat / pakai skill")

func action_build() -> void:
	if is_dead:
		return
	var main_node := get_tree().current_scene
	if main_node == null or not main_node.has_method("get_team_pad"):
		return
	var pad: Node3D = main_node.get_team_pad(team)
	if pad != null and global_position.distance_to(pad.global_position) < 5.6:
		var msg: String = pad.try_build(self)
		if msg != "":
			if team == 0 and main_node.has_method("show_banner"):
				main_node.show_banner(msg)
		elif is_player_controlled and main_node.has_method("show_banner"):
			main_node.show_banner("Taruh peti dulu di Pad (0/4)")
	elif is_player_controlled and main_node.has_method("show_banner"):
		main_node.show_banner("Dekati Pad markas biru untuk build!")

func action_fire(from_net: bool = false) -> void:
	if is_dead or (not from_net and fire_cooldown > 0.0):
		return

	var main_node := get_tree().current_scene
	var is_net_guest: bool = MabarNet.is_online() and (not MabarNet.is_host or MabarNet.is_spectator)

	if carried_crate != null:
		action_crate()
		return

	if is_player_controlled and not from_net:
		_auto_aim_for_player()

	var cd_mult := 1.0
	if not is_player_controlled and team != 0 and main_node != null and main_node.has_method("get_ai_fire_mult"):
		cd_mult = main_node.get_ai_fire_mult()
	if turbo_timer > 0.0:
		cd_mult *= 0.60

	if weapon == "none" or ammo <= 0:
		fire_cooldown = 0.45 * cd_mult
		_recoil_timer = 0.18
		var punch_pos := global_position + Vector3(0, 1.05, 0) + _facing.normalized() * 1.15
		_spawn_muzzle_flash(punch_pos, Color(0.75, 0.95, 1.0, 0.85), 0.34)
		if MabarNet.is_online() and MabarNet.is_host and not is_remote_player and main_node != null and "_mabar_sync" in main_node and main_node._mabar_sync != null:
			main_node._mabar_sync.notify_unit_fire(self, _facing)
		if not is_net_guest:
			var enemy := _find_nearest_enemy_unit()
			if enemy != null and global_position.distance_to(enemy.global_position) < 3.2:
				enemy.take_damage(18.0, _facing * 5.5, team, self)
				if main_node != null and main_node.has_method("play_sfx"):
					main_node.play_sfx("hit")
				return
			var ebase := _find_enemy_base()
			if ebase != null and global_position.distance_to(ebase.global_position) < 3.8:
				if main_node != null and main_node.has_method("damage_base"):
					main_node.damage_base(ebase.get_meta("team", 1), 16.0, team)
				if main_node != null and main_node.has_method("play_sfx"):
					main_node.play_sfx("hit")
				return
		if main_node != null and main_node.has_method("play_sfx"):
			main_node.play_sfx("drop", -4.0)
		return

	_recoil_timer = 0.16
	var fired_weapon: String = weapon
	var was_tank: bool = is_tank
	var proj := Node3D.new()
	proj.set_script(ProjectileScript)
	proj.team = team
	proj.shooter_id = get_instance_id()
	proj.direction = _facing.normalized()

	var flash_col := Color(1.0, 0.85, 0.25)
	var flash_rad := 0.35

	if weapon == "pistol":
		fire_cooldown = 0.35 * cd_mult
		proj.speed = 26.0
		proj.damage = 22.0
		proj.splash_radius = 0.0
		proj.color = _glow_color
		flash_col = proj.color
		flash_rad = 0.28
		if main_node != null and main_node.has_method("play_sfx"):
			main_node.play_sfx("pistol", -2.0)
	elif weapon == "bazooka":
		fire_cooldown = 0.85 * cd_mult
		proj.speed = 18.0
		proj.damage = 55.0
		proj.splash_radius = 3.5
		proj.color = Color(1.0, 0.35, 0.1)
		flash_col = Color(1.0, 0.6, 0.15)
		flash_rad = 0.48
		if main_node != null and main_node.has_method("play_sfx"):
			main_node.play_sfx("bazooka")
	elif weapon == "tank":
		fire_cooldown = 0.72 * cd_mult
		proj.speed = 23.0
		proj.damage = 78.0
		proj.splash_radius = 4.6
		proj.is_tank_shell = true
		proj.color = Color(1.0, 0.9, 0.2)
		flash_col = Color(1.0, 0.85, 0.2)
		flash_rad = 0.65
		if main_node != null and main_node.has_method("play_sfx"):
			main_node.play_sfx("tank", 1.0)
		if main_node != null and main_node.has_method("add_camera_shake"):
			main_node.add_camera_shake(0.25)
	else:
		fire_cooldown = 0.48 * cd_mult
		proj.speed = 22.0
		proj.damage = 42.0
		proj.splash_radius = 2.6
		proj.color = Color(1.0, 0.85, 0.15)
		flash_col = Color(1.0, 0.85, 0.2)
		flash_rad = 0.45
		if main_node != null and main_node.has_method("play_sfx"):
			main_node.play_sfx("bazooka", -1.5)

	if not is_net_guest:
		ammo -= 1
		if ammo <= 0:
			if not weapon_queue.is_empty():
				var next_w: String = String(weapon_queue.pop_front())
				equip_weapon(next_w)
				if team == 0 and is_player_controlled and main_node != null and main_node.has_method("show_banner"):
					main_node.show_banner("SENJATA ANTREAN AKTIF: %s! (Sisa: %d/3)" % [next_w.to_upper(), weapon_queue.size()])
			else:
				weapon = "none"
				if is_tank:
					is_tank = false
					max_hp = BASE_MAX_HP
					hp = minf(hp, BASE_MAX_HP)
	elif not from_net:
		ammo = maxi(ammo - 1, 0)

	get_tree().current_scene.add_child(proj)
	var muzzle_pos: Vector3 = _get_muzzle_world_pos(fired_weapon, was_tank)
	proj.global_position = muzzle_pos
	_spawn_muzzle_flash(muzzle_pos, flash_col, flash_rad)
	if MabarNet.is_online() and MabarNet.is_host and not is_remote_player and main_node != null and "_mabar_sync" in main_node and main_node._mabar_sync != null:
		main_node._mabar_sync.notify_unit_fire(self, _facing)
	_update_visual_state()

# markas timnya hancur: unit langsung lenyap tanpa respawn
func eliminate() -> void:
	if is_dead:
		return
	is_dead = true
	if carried_crate != null and is_instance_valid(carried_crate):
		carried_crate.drop_or_throw(global_position + Vector3(0, 1.0, 0), Vector3(0, 3.0, 0))
		carried_crate = null
	queue_free()

func take_damage(amount: float, impulse: Vector3 = Vector3.ZERO, attacker_team: int = -1, attacker: Node3D = null) -> void:
	if is_dead:
		return
	# Mabar: Guest & Spectator tidak boleh memproses damage/mati lokal — hidup/mati & HP 100% dari Host
	if MabarNet.is_online() and (not MabarNet.is_host or MabarNet.is_spectator):
		return
	var main_node := get_tree().current_scene
	if attacker != null and is_instance_valid(attacker) and attacker != self and int(attacker.get("team")) != team:
		var now_s: float = float(Time.get_ticks_msec()) / 1000.0
		_last_attacker_id = attacker.get_instance_id()
		_last_attacker_t = now_s
		_hit_by[_last_attacker_id] = now_s
	if attacker_team >= 0 and attacker_team != team:
		_last_attacker_team = attacker_team
		if main_node != null and main_node.has_method("record_aggro"):
			main_node.record_aggro(team, attacker_team, amount * 0.45)
	var remaining := amount

	# Shield absorbs damage first!
	if shield_hp > 0.0 and shield_timer > 0.0:
		var absorbed := minf(shield_hp, remaining)
		shield_hp -= absorbed
		remaining -= absorbed
		if shield_hp <= 0.0:
			shield_hp = 0.0
			shield_timer = 0.0
			_try_pop_armor_queue()
		if main_node != null and main_node.has_method("spawn_text_popup"):
			main_node.spawn_text_popup(global_position + Vector3(0, 3.15, 0), "SHIELD -%d" % int(roundf(absorbed)), Color(0.22, 0.94, 1.0))
		if remaining <= 0.01:
			_knockback += impulse * 0.20
			_update_visual_state()
			return

	if is_tank:
		remaining *= TANK_ARMOR
	hp -= remaining
	_knockback += impulse * (0.25 if is_tank else 1.0)
	_stat_damage(main_node, attacker, remaining)

	if main_node != null and main_node.has_method("spawn_damage_popup"):
		main_node.spawn_damage_popup(
			global_position + Vector3(0, 2.95, 0),
			int(roundf(remaining)),
			Color(1.0, 0.92, 0.2) if remaining >= 50.0 else Color(1.0, 0.4, 0.35)
		)

	if is_player_controlled and hp > 0.0 and hp < max_hp * 0.35 and _low_hp_warn_cd <= 0.0:
		_low_hp_warn_cd = 7.0
		if main_node != null and main_node.has_method("show_banner"):
			main_node.show_banner("HP RENDAH! AMBIL HEALTH / SHIELD CRATE!")

	if hp <= 0.0:
		if is_tank:
			is_tank = false
			weapon = "none"
			ammo = 0
			max_hp = BASE_MAX_HP
			hp = 100.0
			if main_node != null and main_node.has_method("play_sfx"):
				main_node.play_sfx("explosion", 2.0)
			if main_node != null and main_node.has_method("add_camera_shake"):
				main_node.add_camera_shake(0.55)
			if team == 0 and main_node != null and main_node.has_method("show_banner"):
				main_node.show_banner("TANK HANCUR! BUDDY SELAMAT!")
			_update_visual_state()
			return

		hp = 0.0
		is_dead = true
		if carried_crate != null and is_instance_valid(carried_crate):
			carried_crate.drop_or_throw(global_position + Vector3(0, 1.0, 0), Vector3(0, 3.0, 0))
			carried_crate = null
		if _last_attacker_team >= 0 and _last_attacker_team < 4 and _last_attacker_team != team and main_node != null and main_node.has_method("record_team_kill"):
			main_node.record_team_kill(_last_attacker_team)
		if _last_attacker_team == 0 and team != 0 and main_node != null and main_node.has_method("add_player_xp"):
			main_node.add_player_xp(25, global_position + Vector3(0, 2.6, 0))
			if "stats" in main_node:
				main_node.stats.add("team_kills")
		_stat_credit_kill(main_node)
		if main_node != null and main_node.has_method("on_unit_died"):
			main_node.on_unit_died(self)
		queue_free()
	else:
		_update_visual_state()
