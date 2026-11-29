extends Node3D

const UnitScript = preload("res://scripts/Unit.gd")
const CrateScript = preload("res://scripts/Crate.gd")
const StackingPadScript = preload("res://scripts/StackingPad.gd")
const TouchControlsScript = preload("res://scripts/TouchControls.gd")
const SfxScript = preload("res://scripts/Sfx.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const CinematicLensShader = preload("res://shaders/cinematic_lens.gdshader")

var match_time: float = 300.0
var match_over: bool = false
var match_started: bool = false
var current_map: String = "island"
var current_difficulty: String = "normal"
var player_color_idx: int = 0   # indeks warna tim pemain (lihat TeamColors.gd)
var enemy_color_idx: int = 1    # warna lawan, otomatis berbeda dari pemain

var blue_base_hp: float = 500.0
var red_base_hp: float = 500.0
var blue_order_attack: bool = false

var _crate_timer: float = 2.0
var _crate_spawn_count: int = 0
var _radar_timer: float = 0.0
var _flag_phase: float = 0.0
var _camera: Camera3D
var _world_env: WorldEnvironment
var _sun: DirectionalLight3D
var _fill_light: DirectionalLight3D
var _lens_mat: ShaderMaterial
var _hud: Control
var _sfx: Node
var _arena_root: Node3D
var _entities_root: Node3D
var _flags: Array[Node3D] = []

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
	_setup_cinematic_lens()
	_setup_hud()
	_hud.set_team_colors(player_color_idx, enemy_color_idx)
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
	env.ambient_light_color = Color(0.58, 0.68, 0.80)
	env.ambient_light_energy = 0.46
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.88
	env.tonemap_white = 3.2
	env.glow_enabled = true
	env.glow_intensity = 0.20
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.45
	env.adjustment_enabled = true
	env.adjustment_brightness = 0.96
	env.adjustment_contrast = 1.04
	env.adjustment_saturation = 1.05
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.0075
	env.fog_sky_affect = 0.35
	env.fog_light_color = Color(0.72, 0.82, 0.92)
	env.fog_light_energy = 0.80

	_world_env = WorldEnvironment.new()
	_world_env.environment = env
	add_child(_world_env)

	# Warm golden-hour key light with soft, eye-friendly shadows
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-42, 36, 0)
	_sun.light_energy = 0.82
	_sun.light_color = Color(1.0, 0.94, 0.84)
	_sun.shadow_enabled = true
	_sun.shadow_opacity = 0.56
	_sun.shadow_blur = 2.2
	_sun.shadow_bias = 0.04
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

func _make_checker_texture(c1: Color, c2: Color, line_col: Color, tile_px: int = 32, add_rivets: bool = false) -> ImageTexture:
	var sz := tile_px * 2
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		for x in range(sz):
			var tx := x / tile_px
			var ty := y / tile_px
			var lx := x % tile_px
			var ly := y % tile_px
			var col := c1 if ((tx + ty) % 2 == 0) else c2
			if lx == 0 or ly == 0:
				col = col.lerp(line_col, 0.35)
			elif add_rivets and ((lx == 4 or lx == tile_px - 5) and (ly == 4 or ly == tile_px - 5)):
				col = line_col
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)

func _make_road_texture(base_col: Color, border_col: Color, stripe_col: Color, hazard: bool = false) -> ImageTexture:
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		for x in range(sz):
			var col := base_col
			if y < 6 or y >= sz - 6:
				if hazard:
					col = stripe_col if (((x + y) / 8) % 2 == 0) else border_col
				else:
					col = border_col if ((x / 8) % 2 == 0) else border_col.darkened(0.14)
			elif y >= 30 and y <= 33 and (x % 16) < 9:
				col = stripe_col
			elif ((x + y * 3) % 11) == 0:
				col = base_col.darkened(0.06)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)

func _clear_node_children(node: Node) -> void:
	for child in node.get_children():
		child.queue_free()

func _build_arena(map_key: String) -> void:
	_clear_node_children(_arena_root)
	_flags.clear()

	var sky_top := Color(0.18, 0.42, 0.72)
	var sky_hor := Color(0.66, 0.80, 0.90)
	var sun_col := Color(1.0, 0.94, 0.84)
	var sun_energy := 0.82
	var amb_col := Color(0.56, 0.68, 0.82)
	var amb_energy := 0.46
	var fill_col := Color(0.62, 0.78, 1.0)
	var fog_col := Color(0.68, 0.80, 0.90)
	var grade_tint := Color(1.0, 0.98, 0.94)
	var g1 := Color(0.22, 0.50, 0.25)
	var g2 := Color(0.18, 0.44, 0.21)
	var gline := Color(0.11, 0.30, 0.14)
	var road_base := Color(0.45, 0.40, 0.34)
	var road_edge := Color(0.34, 0.31, 0.28)
	var road_stripe := Color(0.66, 0.61, 0.52)
	var center_col := Color(0.68, 0.54, 0.22)
	var wall_col := Color(0.36, 0.40, 0.46)
	var pillar_col := Color(0.46, 0.44, 0.40)
	var hazard_road := false
	var rivets := false

	if map_key == "canyon":
		sky_top = Color(0.56, 0.30, 0.24)
		sky_hor = Color(0.92, 0.66, 0.44)
		sun_col = Color(1.0, 0.82, 0.58)
		sun_energy = 0.80
		amb_col = Color(0.74, 0.54, 0.46)
		amb_energy = 0.44
		fill_col = Color(0.72, 0.62, 0.86)
		fog_col = Color(0.86, 0.64, 0.46)
		grade_tint = Color(1.0, 0.94, 0.86)
		g1 = Color(0.62, 0.37, 0.22)
		g2 = Color(0.55, 0.32, 0.19)
		gline = Color(0.40, 0.21, 0.12)
		road_base = Color(0.42, 0.27, 0.18)
		road_edge = Color(0.30, 0.18, 0.12)
		road_stripe = Color(0.68, 0.48, 0.28)
		center_col = Color(0.70, 0.48, 0.20)
		wall_col = Color(0.44, 0.24, 0.16)
		pillar_col = Color(0.54, 0.31, 0.19)
	elif map_key == "factory":
		sky_top = Color(0.06, 0.10, 0.17)
		sky_hor = Color(0.16, 0.24, 0.34)
		sun_col = Color(0.80, 0.88, 1.0)
		sun_energy = 0.78
		amb_col = Color(0.36, 0.46, 0.60)
		amb_energy = 0.50
		fill_col = Color(0.96, 0.68, 0.36)
		fog_col = Color(0.14, 0.20, 0.29)
		grade_tint = Color(0.92, 0.97, 1.0)
		g1 = Color(0.20, 0.23, 0.28)
		g2 = Color(0.17, 0.20, 0.25)
		gline = Color(0.10, 0.12, 0.16)
		road_base = Color(0.14, 0.16, 0.20)
		road_edge = Color(0.10, 0.11, 0.13)
		road_stripe = Color(0.82, 0.64, 0.14)
		center_col = Color(0.74, 0.56, 0.14)
		wall_col = Color(0.16, 0.19, 0.24)
		pillar_col = Color(0.72, 0.52, 0.14)
		hazard_road = true
		rivets = true

	if _world_env != null and _world_env.environment != null:
		var env := _world_env.environment
		env.ambient_light_color = amb_col
		env.ambient_light_energy = amb_energy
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

	# Surrounding sea / canyon floor / industrial pit backdrop
	var outer := MeshInstance3D.new()
	var oplane := PlaneMesh.new()
	oplane.size = Vector2(180, 140)
	outer.mesh = oplane
	outer.position = Vector3(0, -1.6, 0)
	var omat := StandardMaterial3D.new()
	if map_key == "island":
		omat.albedo_color = Color(0.08, 0.44, 0.78)
		omat.roughness = 0.25
		omat.metallic = 0.15
	elif map_key == "canyon":
		omat.albedo_color = Color(0.46, 0.22, 0.12)
		omat.roughness = 0.95
	else:
		omat.albedo_color = Color(0.08, 0.10, 0.14)
		omat.roughness = 0.8
	outer.material_override = omat
	_arena_root.add_child(outer)

	# Main ground with crisp procedural tile texture
	var ground_body := StaticBody3D.new()
	var gcol := CollisionShape3D.new()
	var gshape := BoxShape3D.new()
	gshape.size = Vector3(46, 2.2, 32)
	gcol.shape = gshape
	gcol.position = Vector3(0, -1.1, 0)
	ground_body.add_child(gcol)

	var gmesh := MeshInstance3D.new()
	var gbox := BoxMesh.new()
	gbox.size = Vector3(46, 2.2, 32)
	gmesh.mesh = gbox
	gmesh.position = Vector3(0, -1.1, 0)
	var grass_mat := StandardMaterial3D.new()
	grass_mat.albedo_texture = _make_checker_texture(g1, g2, gline, 32, rivets)
	grass_mat.uv1_scale = Vector3(14, 10, 1)
	grass_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	grass_mat.roughness = 0.78 if not rivets else 0.5
	grass_mat.metallic = 0.25 if rivets else 0.0
	gmesh.material_override = grass_mat
	ground_body.add_child(gmesh)
	_arena_root.add_child(ground_body)

	# Central textured lane
	var road := MeshInstance3D.new()
	var rbox := BoxMesh.new()
	rbox.size = Vector3(38, 0.08, 6.6)
	road.mesh = rbox
	road.position = Vector3(0, 0.04, 0)
	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_texture = _make_road_texture(road_base, road_edge, road_stripe, hazard_road)
	road_mat.uv1_scale = Vector3(10, 1, 1)
	road_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	road_mat.roughness = 0.72
	road.material_override = road_mat
	_arena_root.add_child(road)

	# Center drop zone platform + glowing target ring
	var center_pad := MeshInstance3D.new()
	var cbox := CylinderMesh.new()
	cbox.top_radius = 3.2
	cbox.bottom_radius = 3.7
	cbox.height = 0.22
	center_pad.mesh = cbox
	center_pad.position = Vector3(0, 0.11, 0)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = center_col
	cmat.roughness = 0.55
	center_pad.material_override = cmat
	_arena_root.add_child(center_pad)

	var center_ring := MeshInstance3D.new()
	var crt := TorusMesh.new()
	crt.inner_radius = 2.4
	crt.outer_radius = 2.75
	center_ring.mesh = crt
	center_ring.position = Vector3(0, 0.24, 0)
	var crmat := StandardMaterial3D.new()
	crmat.albedo_color = Color(1.0, 0.9, 0.25)
	crmat.emission_enabled = true
	crmat.emission = Color(1.0, 0.78, 0.12)
	crmat.emission_energy_multiplier = 0.45
	center_ring.material_override = crmat
	_arena_root.add_child(center_ring)

	# 4 symmetrical tactical cover structures (stylized per map)
	var pillar_mat := StandardMaterial3D.new()
	pillar_mat.albedo_color = pillar_col
	pillar_mat.roughness = 0.6
	pillar_mat.metallic = 0.25 if map_key == "factory" else 0.0

	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = wall_col.lightened(0.15)
	cap_mat.roughness = 0.55

	var cover_positions := [
		Vector3(-6.0, 0.0, -8.5),
		Vector3(6.0, 0.0, -8.5),
		Vector3(-6.0, 0.0, 8.5),
		Vector3(6.0, 0.0, 8.5),
	]
	for cp in cover_positions:
		var obs := StaticBody3D.new()
		obs.position = cp
		var ocol := CollisionShape3D.new()
		var oshape := BoxShape3D.new()
		oshape.size = Vector3(2.4, 2.0, 2.4)
		ocol.shape = oshape
		ocol.position = Vector3(0, 1.0, 0)
		obs.add_child(ocol)

		var om := MeshInstance3D.new()
		var ob := BoxMesh.new()
		ob.size = Vector3(2.4, 1.7, 2.4)
		om.mesh = ob
		om.position = Vector3(0, 0.85, 0)
		om.material_override = pillar_mat
		obs.add_child(om)

		var cap := MeshInstance3D.new()
		var cb := BoxMesh.new()
		cb.size = Vector3(2.65, 0.28, 2.65)
		cap.mesh = cb
		cap.position = Vector3(0, 1.82, 0)
		cap.material_override = cap_mat
		obs.add_child(cap)
		_arena_root.add_child(obs)

	# Perimeter walls + corner watch posts
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = wall_col
	wall_mat.roughness = 0.72
	var borders := [
		[Vector3(0, 0.65, -15.5), Vector3(45, 1.3, 1.3)],
		[Vector3(0, 0.65, 15.5), Vector3(45, 1.3, 1.3)],
		[Vector3(-22.5, 0.65, 0), Vector3(1.3, 1.3, 32)],
		[Vector3(22.5, 0.65, 0), Vector3(1.3, 1.3, 32)],
	]
	for b in borders:
		var wm := MeshInstance3D.new()
		var wb := BoxMesh.new()
		wb.size = b[1]
		wm.mesh = wb
		wm.position = b[0]
		wm.material_override = wall_mat
		_arena_root.add_child(wm)

	for cx in [-22.5, 22.5]:
		for cz in [-15.5, 15.5]:
			var post := MeshInstance3D.new()
			var pb := BoxMesh.new()
			pb.size = Vector3(2.1, 2.2, 2.1)
			post.mesh = pb
			post.position = Vector3(cx, 1.1, cz)
			post.material_override = cap_mat
			_arena_root.add_child(post)

	# Decorative environmental props around arena perimeter
	_build_map_props(map_key)

	# Fortress Bases & Stacking Pads
	_create_base_core(0, Vector3(-18.5, 0, 0))
	_create_base_core(1, Vector3(18.5, 0, 0))

	_blue_pad = Node3D.new()
	_blue_pad.set_script(StackingPadScript)
	_blue_pad.team = 0
	_blue_pad.team_color = get_team_palette(0)["main"]
	_blue_pad.position = Vector3(-13.5, 0, 0)
	_arena_root.add_child(_blue_pad)

	_red_pad = Node3D.new()
	_red_pad.set_script(StackingPadScript)
	_red_pad.team = 1
	_red_pad.team_color = get_team_palette(1)["main"]
	_red_pad.position = Vector3(13.5, 0, 0)
	_arena_root.add_child(_red_pad)

func _build_map_props(map_key: String) -> void:
	var prop_spots := [
		Vector3(-16.0, 0, -13.2), Vector3(-10.5, 0, -13.4), Vector3(0.0, 0, -13.6),
		Vector3(10.5, 0, -13.4), Vector3(16.0, 0, -13.2),
		Vector3(-16.0, 0, 13.2), Vector3(-10.5, 0, 13.4), Vector3(0.0, 0, 13.6),
		Vector3(10.5, 0, 13.4), Vector3(16.0, 0, 13.2),
	]

	if map_key == "island":
		var trunk_mat := StandardMaterial3D.new()
		trunk_mat.albedo_color = Color(0.45, 0.27, 0.14)
		var leaf_mat := StandardMaterial3D.new()
		leaf_mat.albedo_color = Color(0.14, 0.62, 0.18)
		var leaf_hi := StandardMaterial3D.new()
		leaf_hi.albedo_color = Color(0.24, 0.78, 0.24)
		for i in range(prop_spots.size()):
			var p: Vector3 = prop_spots[i]
			var tree := Node3D.new()
			tree.position = p
			var trunk := MeshInstance3D.new()
			var tm := CylinderMesh.new()
			tm.top_radius = 0.22
			tm.bottom_radius = 0.32
			tm.height = 1.6
			trunk.mesh = tm
			trunk.position = Vector3(0, 0.8, 0)
			trunk.material_override = trunk_mat
			tree.add_child(trunk)

			var crown := MeshInstance3D.new()
			var cm := SphereMesh.new()
			cm.radius = 1.15
			cm.height = 2.1
			cm.radial_segments = 8
			cm.rings = 5
			crown.mesh = cm
			crown.position = Vector3(0, 2.2, 0)
			crown.material_override = leaf_mat if i % 2 == 0 else leaf_hi
			tree.add_child(crown)
			_arena_root.add_child(tree)
	elif map_key == "canyon":
		var rock_mat := StandardMaterial3D.new()
		rock_mat.albedo_color = Color(0.62, 0.30, 0.16)
		var cactus_mat := StandardMaterial3D.new()
		cactus_mat.albedo_color = Color(0.20, 0.58, 0.26)
		for i in range(prop_spots.size()):
			var p: Vector3 = prop_spots[i]
			if i % 2 == 0:
				var spire := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.45
				cm.bottom_radius = 1.15
				cm.height = 2.6
				cm.radial_segments = 7
				spire.mesh = cm
				spire.position = p + Vector3(0, 1.3, 0)
				spire.material_override = rock_mat
				_arena_root.add_child(spire)
			else:
				var cac := MeshInstance3D.new()
				var ccm := CylinderMesh.new()
				ccm.top_radius = 0.24
				ccm.bottom_radius = 0.26
				ccm.height = 1.9
				ccm.radial_segments = 8
				cac.mesh = ccm
				cac.position = p + Vector3(0, 0.95, 0)
				cac.material_override = cactus_mat
				_arena_root.add_child(cac)
	else:
		var cont_mat1 := StandardMaterial3D.new()
		cont_mat1.albedo_color = Color(0.18, 0.44, 0.68)
		cont_mat1.metallic = 0.45
		var cont_mat2 := StandardMaterial3D.new()
		cont_mat2.albedo_color = Color(0.86, 0.48, 0.12)
		cont_mat2.metallic = 0.45
		var beacon_mat := StandardMaterial3D.new()
		beacon_mat.albedo_color = Color(0.0, 0.92, 1.0)
		beacon_mat.emission_enabled = true
		beacon_mat.emission = Color(0.0, 0.92, 1.0)
		beacon_mat.emission_energy_multiplier = 1.1
		for i in range(prop_spots.size()):
			var p: Vector3 = prop_spots[i]
			var box := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(2.4, 1.5, 1.3)
			box.mesh = bm
			box.position = p + Vector3(0, 0.75, 0)
			box.material_override = cont_mat1 if i % 2 == 0 else cont_mat2
			_arena_root.add_child(box)

			var light_cap := MeshInstance3D.new()
			var lm := CylinderMesh.new()
			lm.top_radius = 0.2
			lm.bottom_radius = 0.2
			lm.height = 0.24
			light_cap.mesh = lm
			light_cap.position = p + Vector3(0, 1.62, 0)
			light_cap.material_override = beacon_mat
			_arena_root.add_child(light_cap)

func _create_base_core(team_id: int, pos: Vector3) -> void:
	var base := Node3D.new()
	base.position = pos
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
	crystal.position = Vector3(1.55 if team_id == 0 else -1.55, 2.4, 0)
	crystal.rotation.x = PI * 0.25
	crystal.material_override = core_mat
	base.add_child(crystal)

	# Tall flagpole + animated waving team flag
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.08
	pm.bottom_radius = 0.1
	pm.height = 3.2
	pole.mesh = pm
	pole.position = Vector3(0, 5.5, 0)
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.85, 0.88, 0.92)
	pole_mat.metallic = 0.7
	pole.material_override = pole_mat
	base.add_child(pole)

	var flag_pivot := Node3D.new()
	flag_pivot.position = Vector3(0, 6.65, 0)
	var flag := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(2.1, 1.15, 0.08)
	flag.mesh = fm
	flag.position = Vector3(1.05 if team_id == 0 else -1.05, 0, 0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = col
	fmat.emission_enabled = true
	fmat.emission = col
	fmat.emission_energy_multiplier = 0.35
	flag.material_override = fmat
	flag_pivot.add_child(flag)
	base.add_child(flag_pivot)
	_flags.append(flag_pivot)

	var lbl := Label3D.new()
	lbl.text = "MARKAS " + TeamColors.color_name(player_color_idx if team_id == 0 else enemy_color_idx).to_upper()
	lbl.position = Vector3(0, 7.8, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 48
	lbl.outline_size = 10
	base.add_child(lbl)

	_arena_root.add_child(base)

func _setup_camera() -> void:
	_camera = Camera3D.new()
	_camera.fov = 44.0
	_camera.position = Vector3(0, 20.5, 20.5)
	_camera.look_at(Vector3.ZERO, Vector3.UP)
	add_child(_camera)

func _setup_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 10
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
	_hud.colors_changed.connect(_on_colors_changed)
	_hud.restart_pressed.connect(func(): _start_new_match(current_map, current_difficulty))

func _start_new_match(map_key: String, difficulty: String, color_idx: int = -1, enemy_idx: int = -1) -> void:
	if color_idx >= 0:
		player_color_idx = color_idx
		enemy_color_idx = enemy_idx if (enemy_idx >= 0 and enemy_idx != color_idx) else TeamColors.enemy_for(color_idx)
	current_map = map_key
	current_difficulty = difficulty
	match_time = 300.0
	match_over = false
	match_started = true
	blue_base_hp = 500.0
	red_base_hp = 500.0
	blue_order_attack = false
	_crate_timer = 2.5
	_crate_spawn_count = 0
	_active_player = null

	_clear_node_children(_entities_root)
	_build_arena(current_map)
	_spawn_initial_teams()
	for i in range(5):
		_spawn_crate(i == 4)

	_hud.set_team_colors(player_color_idx, enemy_color_idx)
	_hud.set_menu_visible(false)
	if _sfx != null and _sfx.has_method("set_bgm_active"):
		_sfx.set_bgm_active(true)
	play_sfx("build")
	show_banner("ARENA %s (%s) — GOLDEN CRATE = 2x POWER!" % [map_key.to_upper(), difficulty.to_upper()])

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

func _spawn_crate(force_golden: bool = false) -> void:
	if get_tree().get_nodes_in_group("crates").size() >= 12:
		return
	_crate_spawn_count += 1
	var make_golden := force_golden or (_crate_spawn_count % 4 == 0)

	var crate := Node3D.new()
	crate.set_script(CrateScript)
	crate.is_golden = make_golden
	_entities_root.add_child(crate)

	if make_golden:
		crate.global_position = Vector3(randf_range(-2.2, 2.2), 16.0, randf_range(-2.2, 2.2))
		if match_started and not force_golden:
			show_banner("GOLDEN CRATE JATUH DI TENGAH ARENA!")
	else:
		var rx := randf_range(-10.5, 10.5)
		var rz := randf_range(-10.0, 10.0)
		crate.global_position = Vector3(rx, 14.0, rz)

func _process(delta: float) -> void:
	_flag_phase += delta * 3.2
	for i in range(_flags.size()):
		if is_instance_valid(_flags[i]):
			_flags[i].rotation.y = sin(_flag_phase + i * 1.4) * 0.24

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

	if _active_player != null and is_instance_valid(_active_player):
		var shake_off := Vector3(
			randf_range(-_shake_strength, _shake_strength),
			randf_range(-_shake_strength * 0.6, _shake_strength * 0.6),
			randf_range(-_shake_strength, _shake_strength)
		)
		var target_cam := Vector3(_active_player.global_position.x, 19.2, _active_player.global_position.z + 16.0) + shake_off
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

	_radar_timer -= delta
	if _radar_timer <= 0.0:
		_radar_timer = 0.033
		_push_radar_snapshot()

func _push_radar_snapshot() -> void:
	var p_pos := Vector2.ZERO
	var p_face := Vector2(0.0, -1.0)
	if _active_player != null and is_instance_valid(_active_player):
		p_pos = Vector2(_active_player.global_position.x, _active_player.global_position.z)
		var f3: Vector3 = _active_player._facing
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
				"player": u == _active_player,
			})
	var cdata: Array = []
	for c in get_tree().get_nodes_in_group("crates"):
		if is_instance_valid(c) and not c.is_carried and not c.is_on_pad:
			cdata.append({
				"x": c.global_position.x,
				"z": c.global_position.z,
				"golden": c.is_golden,
			})
	_hud.update_radar(udata, cdata, p_pos, p_face)

func get_team_palette(team_id: int) -> Dictionary:
	return TeamColors.palette(player_color_idx if team_id == 0 else enemy_color_idx)

func _on_colors_changed(player_idx: int, enemy_idx: int) -> void:
	player_color_idx = player_idx
	enemy_color_idx = enemy_idx if enemy_idx != player_idx else TeamColors.enemy_for(player_idx)
	_hud.set_team_colors(player_color_idx, enemy_color_idx)
	if not match_started:
		_build_arena(current_map)  # pratinjau warna markas & pad di latar menu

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
	var base_pos := Vector3(-18.5, 5.2, 0) if team_id == 0 else Vector3(18.5, 5.2, 0)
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
			_finish_match("KEMENANGAN TIM %s!" % TeamColors.color_name(player_color_idx).to_upper(), true)

func on_unit_died(unit: Node3D) -> void:
	if match_over or not match_started:
		return
	var team_id: int = unit.team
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
		var is_muted: bool = _sfx.toggle_bgm_mute(is_match_active())
		_hud.set_bgm_muted(is_muted)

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
	if _hud != null:
		_hud.show_match_result(title)
