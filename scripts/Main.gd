extends Node3D

const UnitScript = preload("res://scripts/Unit.gd")
const CrateScript = preload("res://scripts/Crate.gd")
const StackingPadScript = preload("res://scripts/StackingPad.gd")
const TouchControlsScript = preload("res://scripts/TouchControls.gd")
const SfxScript = preload("res://scripts/Sfx.gd")

var match_time: float = 300.0
var match_over: bool = false
var match_started: bool = false
var current_map: String = "island"
var current_difficulty: String = "normal"

var blue_base_hp: float = 500.0
var red_base_hp: float = 500.0
var blue_order_attack: bool = false

# Match scoreboard stats
var red_kills_by_blue: int = 0
var blue_crates_stacked: int = 0
var blue_tanks_built: int = 0

var _crate_timer: float = 2.0
var _camera: Camera3D
var _world_env: WorldEnvironment
var _hud: Control
var _sfx: Node
var _arena_root: Node3D
var _entities_root: Node3D

var _active_player: Node3D = null
var _blue_pad: Node3D = null
var _red_pad: Node3D = null
var _shake_strength: float = 0.0
var _menu_orbit_angle: float = 0.0

func _ready() -> void:
	randomize()
	_sfx = Node.new()
	_sfx.set_script(SfxScript)
	add_child(_sfx)

	_setup_environment()
	_arena_root = Node3D.new()
	add_child(_arena_root)
	_entities_root = Node3D.new()
	add_child(_entities_root)

	_setup_camera()
	_setup_hud()
	_build_arena(current_map)

func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.32, 0.68, 0.96)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.9, 1.0)
	env.ambient_light_energy = 0.72

	_world_env = WorldEnvironment.new()
	_world_env.environment = env
	add_child(_world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 32, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)

func _clear_node_children(node: Node) -> void:
	for child in node.get_children():
		child.queue_free()

func _build_arena(map_key: String) -> void:
	_clear_node_children(_arena_root)

	var sky_col := Color(0.32, 0.68, 0.96)
	var ground_col := Color(0.18, 0.72, 0.22)
	var road_col := Color(0.58, 0.52, 0.48)
	var center_col := Color(0.75, 0.65, 0.3)
	var wall_col := Color(0.35, 0.38, 0.44)
	var pillar_col := Color(0.48, 0.46, 0.42)

	if map_key == "canyon":
		sky_col = Color(0.95, 0.66, 0.42)
		ground_col = Color(0.76, 0.44, 0.24)
		road_col = Color(0.56, 0.34, 0.22)
		center_col = Color(0.88, 0.62, 0.24)
		wall_col = Color(0.46, 0.24, 0.16)
		pillar_col = Color(0.62, 0.32, 0.18)
	elif map_key == "factory":
		sky_col = Color(0.1, 0.14, 0.22)
		ground_col = Color(0.24, 0.27, 0.32)
		road_col = Color(0.16, 0.18, 0.22)
		center_col = Color(0.92, 0.72, 0.12)
		wall_col = Color(0.14, 0.16, 0.2)
		pillar_col = Color(0.85, 0.62, 0.12)

	if _world_env != null and _world_env.environment != null:
		_world_env.environment.background_color = sky_col

	# Main ground
	var ground_body := StaticBody3D.new()
	var gcol := CollisionShape3D.new()
	var gshape := BoxShape3D.new()
	gshape.size = Vector3(46, 1, 32)
	gcol.shape = gshape
	gcol.position = Vector3(0, -0.5, 0)
	ground_body.add_child(gcol)

	var gmesh := MeshInstance3D.new()
	var gbox := BoxMesh.new()
	gbox.size = Vector3(46, 1, 32)
	gmesh.mesh = gbox
	gmesh.position = Vector3(0, -0.5, 0)
	var grass_mat := StandardMaterial3D.new()
	grass_mat.albedo_color = ground_col
	grass_mat.roughness = 0.85
	gmesh.material_override = grass_mat
	ground_body.add_child(gmesh)
	_arena_root.add_child(ground_body)

	# Central lane
	var road := MeshInstance3D.new()
	var rbox := BoxMesh.new()
	rbox.size = Vector3(38, 0.06, 6.5)
	road.mesh = rbox
	road.position = Vector3(0, 0.03, 0)
	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_color = road_col
	road.material_override = road_mat
	_arena_root.add_child(road)

	# Center drop zone platform
	var center_pad := MeshInstance3D.new()
	var cbox := CylinderMesh.new()
	cbox.top_radius = 3.2
	cbox.bottom_radius = 3.6
	cbox.height = 0.16
	center_pad.mesh = cbox
	center_pad.position = Vector3(0, 0.08, 0)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = center_col
	center_pad.material_override = cmat
	_arena_root.add_child(center_pad)

	# Map-specific low-poly cover landmarks (4 symmetrical blocks)
	var pillar_mat := StandardMaterial3D.new()
	pillar_mat.albedo_color = pillar_col
	pillar_mat.roughness = 0.7
	var cover_positions := [
		Vector3(-6.0, 0.9, -8.5),
		Vector3(6.0, 0.9, -8.5),
		Vector3(-6.0, 0.9, 8.5),
		Vector3(6.0, 0.9, 8.5),
	]
	for cp in cover_positions:
		var obs := StaticBody3D.new()
		obs.position = cp
		var ocol := CollisionShape3D.new()
		var oshape := BoxShape3D.new()
		oshape.size = Vector3(2.4, 1.8, 2.4)
		ocol.shape = oshape
		obs.add_child(ocol)
		var om := MeshInstance3D.new()
		var ob := BoxMesh.new()
		ob.size = Vector3(2.4, 1.8, 2.4)
		om.mesh = ob
		om.material_override = pillar_mat
		obs.add_child(om)
		_arena_root.add_child(obs)

	# Map-specific decorative environment props along outer perimeter
	_build_map_props(map_key)

	# Perimeter walls
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = wall_col
	var borders := [
		[Vector3(0, 0.6, -15.5), Vector3(45, 1.2, 1.2)],
		[Vector3(0, 0.6, 15.5), Vector3(45, 1.2, 1.2)],
		[Vector3(-22.5, 0.6, 0), Vector3(1.2, 1.2, 32)],
		[Vector3(22.5, 0.6, 0), Vector3(1.2, 1.2, 32)],
	]
	for b in borders:
		var wm := MeshInstance3D.new()
		var wb := BoxMesh.new()
		wb.size = b[1]
		wm.mesh = wb
		wm.position = b[0]
		wm.material_override = wall_mat
		_arena_root.add_child(wm)

	# Bases & Stacking Pads
	_create_base_core(0, Vector3(-18.5, 0, 0))
	_create_base_core(1, Vector3(18.5, 0, 0))

	_blue_pad = Node3D.new()
	_blue_pad.set_script(StackingPadScript)
	_blue_pad.team = 0
	_blue_pad.position = Vector3(-13.5, 0, 0)
	_arena_root.add_child(_blue_pad)

	_red_pad = Node3D.new()
	_red_pad.set_script(StackingPadScript)
	_red_pad.team = 1
	_red_pad.position = Vector3(13.5, 0, 0)
	_arena_root.add_child(_red_pad)

func _build_map_props(map_key: String) -> void:
	var prop_spots := [
		Vector3(-19.5, 0, -12.5), Vector3(-10.0, 0, -13.2), Vector3(0.0, 0, -13.4),
		Vector3(10.0, 0, -13.2), Vector3(19.5, 0, -12.5),
		Vector3(-19.5, 0, 12.5), Vector3(-10.0, 0, 13.2), Vector3(0.0, 0, 13.4),
		Vector3(10.0, 0, 13.2), Vector3(19.5, 0, 12.5),
	]

	if map_key == "island":
		# Surrounding ocean rim
		var sea := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(95, 0.4, 75)
		sea.mesh = sbox
		sea.position = Vector3(0, -0.85, 0)
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color(0.06, 0.42, 0.78)
		smat.roughness = 0.25
		sea.material_override = smat
		_arena_root.add_child(sea)

		var trunk_mat := StandardMaterial3D.new()
		trunk_mat.albedo_color = Color(0.46, 0.28, 0.12)
		var leaf_mat := StandardMaterial3D.new()
		leaf_mat.albedo_color = Color(0.1, 0.58, 0.18)

		for p in prop_spots:
			var trunk := MeshInstance3D.new()
			var tm := CylinderMesh.new()
			tm.top_radius = 0.24
			tm.bottom_radius = 0.34
			tm.height = 2.0
			trunk.mesh = tm
			trunk.position = p + Vector3(0, 1.0, 0)
			trunk.material_override = trunk_mat
			_arena_root.add_child(trunk)

			var crown := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.1
			cm.bottom_radius = 1.35
			cm.height = 2.1
			crown.mesh = cm
			crown.position = p + Vector3(0, 2.7, 0)
			crown.material_override = leaf_mat
			_arena_root.add_child(crown)

	elif map_key == "canyon":
		var rock_mat := StandardMaterial3D.new()
		rock_mat.albedo_color = Color(0.58, 0.28, 0.15)
		var cactus_mat := StandardMaterial3D.new()
		cactus_mat.albedo_color = Color(0.18, 0.56, 0.22)

		for i in range(prop_spots.size()):
			var p: Vector3 = prop_spots[i]
			if i % 2 == 0:
				var rock := MeshInstance3D.new()
				var rm := BoxMesh.new()
				rm.size = Vector3(2.2, 2.2, 2.0)
				rock.mesh = rm
				rock.position = p + Vector3(0, 1.1, 0)
				rock.rotation.y = float(i) * 0.6
				rock.material_override = rock_mat
				_arena_root.add_child(rock)
			else:
				var cac := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.3
				cm.bottom_radius = 0.34
				cm.height = 2.2
				cac.mesh = cm
				cac.position = p + Vector3(0, 1.1, 0)
				cac.material_override = cactus_mat
				_arena_root.add_child(cac)

	elif map_key == "factory":
		var barrel_mat := StandardMaterial3D.new()
		barrel_mat.albedo_color = Color(0.88, 0.32, 0.1)
		barrel_mat.metallic = 0.4
		var neon_mat := StandardMaterial3D.new()
		neon_mat.albedo_color = Color(0.0, 0.9, 1.0)
		neon_mat.emission_enabled = true
		neon_mat.emission = Color(0.0, 0.9, 1.0)
		neon_mat.emission_energy_multiplier = 1.6

		for p in prop_spots:
			var barrel := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.55
			bm.bottom_radius = 0.55
			bm.height = 1.5
			barrel.mesh = bm
			barrel.position = p + Vector3(0, 0.75, 0)
			barrel.material_override = barrel_mat
			_arena_root.add_child(barrel)

			var cap := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.58
			cm.bottom_radius = 0.58
			cm.height = 0.14
			cap.mesh = cm
			cap.position = p + Vector3(0, 1.48, 0)
			cap.material_override = neon_mat
			_arena_root.add_child(cap)

func _create_base_core(team_id: int, pos: Vector3) -> void:
	var base := Node3D.new()
	base.position = pos
	base.set_meta("team", team_id)
	base.add_to_group("bases")

	var col := Color(0.12, 0.52, 1.0) if team_id == 0 else Color(0.95, 0.2, 0.2)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.4

	var tower := MeshInstance3D.new()
	var tbox := BoxMesh.new()
	tbox.size = Vector3(3.2, 3.6, 4.4)
	tower.mesh = tbox
	tower.position = Vector3(0, 1.8, 0)
	tower.material_override = mat
	base.add_child(tower)

	var roof := MeshInstance3D.new()
	var rmesh := CylinderMesh.new()
	rmesh.top_radius = 0.2
	rmesh.bottom_radius = 2.0
	rmesh.height = 1.6
	roof.mesh = rmesh
	roof.position = Vector3(0, 4.4, 0)
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.95, 0.82, 0.18) if team_id == 0 else Color(0.22, 0.22, 0.28)
	roof.material_override = roof_mat
	base.add_child(roof)

	var lbl := Label3D.new()
	lbl.text = "MARKAS BIRU" if team_id == 0 else "MARKAS MERAH"
	lbl.position = Vector3(0, 5.8, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 48
	lbl.outline_size = 10
	base.add_child(lbl)

	_arena_root.add_child(base)

func _setup_camera() -> void:
	_camera = Camera3D.new()
	_camera.fov = 52.0
	_camera.position = Vector3(0, 18, 18)
	_camera.look_at(Vector3.ZERO, Vector3.UP)
	add_child(_camera)

func _setup_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	_hud = Control.new()
	_hud.set_script(TouchControlsScript)
	canvas.add_child(_hud)

	_hud.fire_pressed.connect(_on_fire_pressed)
	_hud.crate_pressed.connect(_on_crate_pressed)
	_hud.build_pressed.connect(_on_build_pressed)
	_hud.switch_pressed.connect(_on_switch_pressed)
	_hud.order_toggled.connect(_on_order_toggled)
	_hud.mute_toggled.connect(_on_mute_toggled)
	_hud.bgm_toggled.connect(_on_bgm_toggled)
	_hud.menu_requested.connect(_on_menu_requested)
	_hud.start_match_requested.connect(_start_new_match)
	_hud.restart_pressed.connect(func(): _start_new_match(current_map, current_difficulty))

func _start_new_match(map_key: String, difficulty: String) -> void:
	current_map = map_key
	current_difficulty = difficulty
	match_time = 300.0
	match_over = false
	match_started = true
	blue_base_hp = 500.0
	red_base_hp = 500.0
	blue_order_attack = false
	red_kills_by_blue = 0
	blue_crates_stacked = 0
	blue_tanks_built = 0
	_crate_timer = 2.5
	_active_player = null

	_clear_node_children(_entities_root)
	_build_arena(current_map)
	_spawn_initial_teams()
	for i in range(5):
		_spawn_crate()

	_hud.set_menu_visible(false)
	if _sfx != null and _sfx.has_method("set_bgm_active"):
		_sfx.set_bgm_active(true)
	play_sfx("build")
	show_banner("ARENA %s (%s) — KUMPUL 4 PETI = MINI TANK!" % [map_key.to_upper(), difficulty.to_upper()])

func _spawn_initial_teams() -> void:
	_active_player = spawn_unit(0, Vector3(-11.0, 0, 2.5), true)
	spawn_unit(0, Vector3(-11.0, 0, -2.5), false)

	spawn_unit(1, Vector3(11.0, 0, 2.5), false)
	spawn_unit(1, Vector3(11.0, 0, -2.5), false)
	if current_difficulty == "hard":
		spawn_unit(1, Vector3(13.0, 0, 5.0), false)

func spawn_unit(team_id: int, pos: Vector3, player_ctrl: bool) -> Node3D:
	var unit := CharacterBody3D.new()
	unit.set_script(UnitScript)
	unit.team = team_id
	unit.is_player_controlled = player_ctrl
	_entities_root.add_child(unit)
	unit.global_position = pos
	return unit

func _spawn_crate() -> void:
	if get_tree().get_nodes_in_group("crates").size() >= 12:
		return
	var crate := Node3D.new()
	crate.set_script(CrateScript)
	_entities_root.add_child(crate)
	var rx := randf_range(-10.5, 10.5)
	var rz := randf_range(-10.0, 10.0)
	crate.global_position = Vector3(rx, 15.0, rz)

func _process(delta: float) -> void:
	if _shake_strength > 0.01:
		_shake_strength = lerpf(_shake_strength, 0.0, 9.0 * delta)
	else:
		_shake_strength = 0.0

	if not match_started:
		_menu_orbit_angle += delta * 0.25
		_camera.position = Vector3(sin(_menu_orbit_angle) * 20.0, 17.5, cos(_menu_orbit_angle) * 20.0)
		_camera.look_at(Vector3.ZERO, Vector3.UP)
		return

	if match_over:
		return

	match_time = maxf(0.0, match_time - delta)
	if match_time <= 0.0:
		_finish_match("MENANG!" if blue_base_hp >= red_base_hp else "KALAH!", blue_base_hp >= red_base_hp)
		return

	_crate_timer -= delta
	if _crate_timer <= 0.0:
		_crate_timer = 5.0
		_spawn_crate()

	# Continuous hold-to-fire support
	if _hud != null and _hud.is_fire_held() and _active_player != null and is_instance_valid(_active_player):
		_active_player.action_fire()

	if _active_player != null and is_instance_valid(_active_player):
		var shake_off := Vector3(
			randf_range(-_shake_strength, _shake_strength),
			randf_range(-_shake_strength * 0.6, _shake_strength * 0.6),
			randf_range(-_shake_strength, _shake_strength)
		)
		var target_cam := Vector3(_active_player.global_position.x, 16.5, _active_player.global_position.z + 13.5) + shake_off
		_camera.position = _camera.position.lerp(target_cam, 6.0 * delta)
		_camera.look_at(_active_player.global_position + Vector3(0, 0.5, 0), Vector3.UP)

	var weapon_name := "none"
	var ammo := 0
	if _active_player != null and is_instance_valid(_active_player):
		weapon_name = _active_player.weapon
		ammo = _active_player.ammo

	_hud.update_hud(
		match_time,
		blue_base_hp,
		red_base_hp,
		get_team_unit_count(0),
		get_team_unit_count(1),
		weapon_name,
		ammo,
		blue_order_attack
	)
	_push_minimap_state()

func _push_minimap_state() -> void:
	if _hud == null:
		return
	var blues: Array = []
	var reds: Array = []
	var crates: Array = []
	var ppos := Vector2.ZERO
	var has_p := false

	for u in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(u) or u.is_dead:
			continue
		var pt := Vector2(u.global_position.x, u.global_position.z)
		if u == _active_player:
			ppos = pt
			has_p = true
		elif u.team == 0:
			blues.append(pt)
		else:
			reds.append(pt)

	for c in get_tree().get_nodes_in_group("crates"):
		if not is_instance_valid(c) or c.is_carried or c.is_on_pad:
			continue
		crates.append(Vector2(c.global_position.x, c.global_position.z))

	_hud.update_minimap(blues, reds, crates, ppos, has_p)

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

func record_blue_crate() -> void:
	blue_crates_stacked += 1

func record_blue_tank() -> void:
	blue_tanks_built += 1

func play_sfx(sfx_name: String, vol_offset_db: float = 0.0) -> void:
	if _sfx != null and _sfx.has_method("play"):
		_sfx.play(sfx_name, vol_offset_db)

func add_camera_shake(amount: float) -> void:
	_shake_strength = minf(_shake_strength + amount, 1.2)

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
		return _hud.joystick_vector
	return Vector2.ZERO

func get_team_pad(team_id: int) -> Node3D:
	return _blue_pad if team_id == 0 else _red_pad

func is_blue_order_attack() -> bool:
	return blue_order_attack

func get_team_unit_count(team_id: int) -> int:
	var count := 0
	for u in get_tree().get_nodes_in_group("units"):
		if is_instance_valid(u) and not u.is_dead and u.team == team_id:
			count += 1
	return count

func damage_base(team_id: int, amount: float) -> void:
	if match_over or not match_started:
		return
	add_camera_shake(0.32)
	play_sfx("explosion", -2.0)
	var base_pos := Vector3(-18.5, 4.5, 0) if team_id == 0 else Vector3(18.5, 4.5, 0)
	spawn_damage_popup(base_pos, int(roundf(amount)), Color(1.0, 0.55, 0.15))

	if team_id == 0:
		blue_base_hp -= amount
		if blue_base_hp <= 0.0:
			blue_base_hp = 0.0
			_finish_match("MARKAS HANCUR - KALAH!", false)
	else:
		red_base_hp -= amount
		if red_base_hp <= 0.0:
			red_base_hp = 0.0
			_finish_match("KEMENANGAN TIM BIRU!", true)

func on_unit_died(unit: Node3D) -> void:
	if match_over or not match_started:
		return
	var team_id: int = unit.team
	if team_id == 1:
		red_kills_by_blue += 1

	if unit == _active_player:
		_active_player = null
		_assign_next_blue_player()

	if get_team_unit_count(team_id) <= 1:
		var tw := create_tween()
		tw.tween_interval(3.5)
		tw.tween_callback(func():
			if match_over or not match_started:
				return
			var spawn_pos := Vector3(-15.5, 0, 3.0) if team_id == 0 else Vector3(15.5, 0, -3.0)
			var make_player := (team_id == 0 and (_active_player == null or not is_instance_valid(_active_player)))
			var nu := spawn_unit(team_id, spawn_pos, make_player)
			if make_player:
				_active_player = nu
		)

func _assign_next_blue_player() -> void:
	for u in get_tree().get_nodes_in_group("units"):
		if is_instance_valid(u) and not u.is_dead and u.team == 0:
			u.is_player_controlled = true
			_active_player = u
			return

func _on_fire_pressed() -> void:
	if _active_player != null and is_instance_valid(_active_player):
		_active_player.action_fire()

func _on_crate_pressed() -> void:
	if _active_player != null and is_instance_valid(_active_player):
		_active_player.action_crate()

func _on_build_pressed() -> void:
	if _active_player != null and is_instance_valid(_active_player):
		_active_player.action_build()

func _on_switch_pressed() -> void:
	var blues: Array = []
	for u in get_tree().get_nodes_in_group("units"):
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
	play_sfx("switch")
	show_banner("GANTI KARAKTER")

func _on_order_toggled() -> void:
	blue_order_attack = not blue_order_attack
	play_sfx("switch")
	show_banner("AI REKAN: SERANG!" if blue_order_attack else "AI REKAN: KUMPUL PETI!")

func _on_mute_toggled() -> void:
	if _sfx != null:
		_sfx.muted = not _sfx.muted
		_hud.set_muted(_sfx.muted)

func _on_bgm_toggled() -> void:
	if _sfx != null and _sfx.has_method("toggle_bgm_mute"):
		var now_muted: bool = _sfx.toggle_bgm_mute(is_match_active())
		_hud.set_bgm_muted(now_muted)

func _on_menu_requested() -> void:
	match_started = false
	match_over = false
	if _sfx != null and _sfx.has_method("set_bgm_active"):
		_sfx.set_bgm_active(false)
	_clear_node_children(_entities_root)
	_hud.set_menu_visible(true)

func show_banner(msg: String) -> void:
	if _hud != null:
		_hud.show_banner(msg)

func _finish_match(title: String, player_won: bool) -> void:
	match_over = true
	if _sfx != null and _sfx.has_method("set_bgm_active"):
		_sfx.set_bgm_active(false)
	play_sfx("victory" if player_won else "defeat", 1.0)
	var stats := "Eliminasi Musuh: %d   |   Peti Ditumpuk: %d\nMini Tank Dibangun: %d   |   HP Markas Biru: %d" % [
		red_kills_by_blue,
		blue_crates_stacked,
		blue_tanks_built,
		int(maxf(blue_base_hp, 0)),
	]
	if _hud != null:
		_hud.show_match_result(title, stats)
