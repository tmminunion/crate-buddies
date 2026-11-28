extends Node3D

const UnitScript = preload("res://scripts/Unit.gd")
const CrateScript = preload("res://scripts/Crate.gd")
const StackingPadScript = preload("res://scripts/StackingPad.gd")
const TouchControlsScript = preload("res://scripts/TouchControls.gd")

var match_time: float = 300.0
var match_over: bool = false
var blue_base_hp: float = 500.0
var red_base_hp: float = 500.0
var blue_order_attack: bool = false

var _crate_timer: float = 2.0
var _camera: Camera3D
var _hud: Control
var _active_player: Node3D = null
var _blue_pad: Node3D = null
var _red_pad: Node3D = null

func _ready() -> void:
	randomize()
	_setup_environment()
	_build_arena()
	_setup_camera()
	_setup_hud()
	_spawn_initial_teams()
	for i in range(4):
		_spawn_crate()
	show_banner("KUMPULKAN PETI KE PAD BIRU -> BUILD!")

func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.32, 0.68, 0.96)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.9, 1.0)
	env.ambient_light_energy = 0.72

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 32, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)

func _build_arena() -> void:
	# Main green island ground (PS1 Team Buddies vibrant palette)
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
	grass_mat.albedo_color = Color(0.18, 0.72, 0.22)
	grass_mat.roughness = 0.88
	gmesh.material_override = grass_mat
	ground_body.add_child(gmesh)
	add_child(ground_body)

	# Central cobblestone lane
	var road := MeshInstance3D.new()
	var rbox := BoxMesh.new()
	rbox.size = Vector3(38, 0.06, 6.5)
	road.mesh = rbox
	road.position = Vector3(0, 0.03, 0)
	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_color = Color(0.58, 0.52, 0.48)
	road.material_override = road_mat
	add_child(road)

	# Center drop zone platform
	var center_pad := MeshInstance3D.new()
	var cbox := CylinderMesh.new()
	cbox.top_radius = 3.2
	cbox.bottom_radius = 3.6
	cbox.height = 0.16
	center_pad.mesh = cbox
	center_pad.position = Vector3(0, 0.08, 0)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.75, 0.65, 0.3)
	center_pad.material_override = cmat
	add_child(center_pad)

	# Perimeter low-poly stone walls
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.35, 0.38, 0.44)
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
		add_child(wm)

	# Blue Base (Left) & Red Base (Right)
	_create_base_core(0, Vector3(-18.5, 0, 0))
	_create_base_core(1, Vector3(18.5, 0, 0))

	# Stacking Pads (2x2) near each base
	_blue_pad = Node3D.new()
	_blue_pad.set_script(StackingPadScript)
	_blue_pad.team = 0
	_blue_pad.position = Vector3(-13.5, 0, 0)
	add_child(_blue_pad)

	_red_pad = Node3D.new()
	_red_pad.set_script(StackingPadScript)
	_red_pad.team = 1
	_red_pad.position = Vector3(13.5, 0, 0)
	add_child(_red_pad)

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

	add_child(base)

func _setup_camera() -> void:
	_camera = Camera3D.new()
	_camera.fov = 52.0
	_camera.position = Vector3(-10, 17, 15)
	_camera.look_at(Vector3(-10, 0, 0), Vector3.UP)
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
	_hud.restart_pressed.connect(_on_restart_pressed)

func _spawn_initial_teams() -> void:
	_active_player = spawn_unit(0, Vector3(-11.0, 0, 2.5), true)
	spawn_unit(0, Vector3(-11.0, 0, -2.5), false)

	spawn_unit(1, Vector3(11.0, 0, 2.5), false)
	spawn_unit(1, Vector3(11.0, 0, -2.5), false)

func spawn_unit(team_id: int, pos: Vector3, player_ctrl: bool) -> Node3D:
	var unit := CharacterBody3D.new()
	unit.set_script(UnitScript)
	unit.team = team_id
	unit.is_player_controlled = player_ctrl
	add_child(unit)
	unit.global_position = pos
	return unit

func _spawn_crate() -> void:
	if get_tree().get_nodes_in_group("crates").size() >= 10:
		return
	var crate := Node3D.new()
	crate.set_script(CrateScript)
	add_child(crate)
	var rx := randf_range(-10.5, 10.5)
	var rz := randf_range(-10.0, 10.0)
	crate.global_position = Vector3(rx, 14.0, rz)

func _process(delta: float) -> void:
	if match_over:
		return

	match_time = maxf(0.0, match_time - delta)
	if match_time <= 0.0:
		_finish_match("MENANG!" if blue_base_hp >= red_base_hp else "KALAH!")
		return

	_crate_timer -= delta
	if _crate_timer <= 0.0:
		_crate_timer = 5.5
		_spawn_crate()

	# Smooth top-down follow camera on active player
	if _active_player != null and is_instance_valid(_active_player):
		var target_cam := Vector3(_active_player.global_position.x, 16.5, _active_player.global_position.z + 13.5)
		_camera.position = _camera.position.lerp(target_cam, 5.5 * delta)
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
	if match_over:
		return
	if team_id == 0:
		blue_base_hp -= amount
		if blue_base_hp <= 0.0:
			blue_base_hp = 0.0
			_finish_match("MARKAS HANCUR - KALAH!")
	else:
		red_base_hp -= amount
		if red_base_hp <= 0.0:
			red_base_hp = 0.0
			_finish_match("KEMENANGAN TIM BIRU!")

func on_unit_died(unit: Node3D) -> void:
	if match_over:
		return
	var team_id: int = unit.team
	if unit == _active_player:
		_active_player = null
		_assign_next_blue_player()

	# Respawn reinforcement at base after 4s if team has 0 units left
	if get_team_unit_count(team_id) <= 1:
		var tw := create_tween()
		tw.tween_interval(3.5)
		tw.tween_callback(func():
			if match_over:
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
	show_banner("GANTI KARAKTER")

func _on_order_toggled() -> void:
	blue_order_attack = not blue_order_attack
	show_banner("AI REKAN: SERANG!" if blue_order_attack else "AI REKAN: KUMPUL PETI!")

func _on_restart_pressed() -> void:
	get_tree().reload_current_scene()

func show_banner(msg: String) -> void:
	if _hud != null:
		_hud.show_banner(msg)

func _finish_match(title: String) -> void:
	match_over = true
	if _hud != null:
		_hud.show_match_result(title)
