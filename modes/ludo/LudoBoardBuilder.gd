extends RefCounted
# LudoBoardBuilder.gd — Builder 3D modular untuk papan Ludo 15x15, lingkungan langit/props JSON,
# pion Cup Tip 3D, dan dadu 3D ber-pip.

const BuddyModel: PackedScene = preload("res://assets/models/buddy.glb")
const BuddyCosmetics = preload("res://scripts/BuddyCosmetics.gd")

const TILE_STEP: float = 1.05
const BOARD_ORIGIN_OFFSET: float = 7.0 # grid 0..14 berpusat di 7

# 52 koordinat petak keliling standar Ludo 15x15 (col, row), searah jarum jam
# Team 0 (Merah - Kiri Atas) mulai di index 0 -> (1, 6)
# Team 1 (Biru  - Kanan Atas) mulai di index 13 -> (8, 1)
# Team 2 (Hijau - Kanan Bawah) mulai di index 26 -> (13, 8)
# Team 3 (Kuning - Kiri Bawah) mulai di index 39 -> (6, 13)
const TRACK_GRID: Array = [
	Vector2i(1, 6), Vector2i(2, 6), Vector2i(3, 6), Vector2i(4, 6), Vector2i(5, 6),
	Vector2i(6, 5), Vector2i(6, 4), Vector2i(6, 3), Vector2i(6, 2), Vector2i(6, 1), Vector2i(6, 0),
	Vector2i(7, 0), Vector2i(8, 0),
	Vector2i(8, 1), Vector2i(8, 2), Vector2i(8, 3), Vector2i(8, 4), Vector2i(8, 5),
	Vector2i(9, 6), Vector2i(10, 6), Vector2i(11, 6), Vector2i(12, 6), Vector2i(13, 6), Vector2i(14, 6),
	Vector2i(14, 7), Vector2i(14, 8),
	Vector2i(13, 8), Vector2i(12, 8), Vector2i(11, 8), Vector2i(10, 8), Vector2i(9, 8),
	Vector2i(8, 9), Vector2i(8, 10), Vector2i(8, 11), Vector2i(8, 12), Vector2i(8, 13), Vector2i(8, 14),
	Vector2i(7, 14), Vector2i(6, 14),
	Vector2i(6, 13), Vector2i(6, 12), Vector2i(6, 11), Vector2i(6, 10), Vector2i(6, 9),
	Vector2i(5, 8), Vector2i(4, 8), Vector2i(3, 8), Vector2i(2, 8), Vector2i(1, 8), Vector2i(0, 8),
	Vector2i(0, 7), Vector2i(0, 6),
]

const START_TRACK_INDEX: Array = [0, 13, 26, 39]

# 5 petak jalur pulang per tim menuju Mahkota Tengah (7, 7)
const HOME_LANES: Array = [
	[Vector2i(1, 7), Vector2i(2, 7), Vector2i(3, 7), Vector2i(4, 7), Vector2i(5, 7)],     # 0: Merah
	[Vector2i(7, 1), Vector2i(7, 2), Vector2i(7, 3), Vector2i(7, 4), Vector2i(7, 5)],     # 1: Biru
	[Vector2i(13, 7), Vector2i(12, 7), Vector2i(11, 7), Vector2i(10, 7), Vector2i(9, 7)], # 2: Hijau
	[Vector2i(7, 13), Vector2i(7, 12), Vector2i(7, 11), Vector2i(7, 10), Vector2i(7, 9)], # 3: Kuning
]

# 4 slot markas yard per tim (2x2)
const YARD_SLOTS: Array = [
	[Vector2i(1, 1), Vector2i(4, 1), Vector2i(1, 4), Vector2i(4, 4)],     # 0: Merah (Kiri Atas)
	[Vector2i(10, 1), Vector2i(13, 1), Vector2i(10, 4), Vector2i(13, 4)], # 1: Biru (Kanan Atas)
	[Vector2i(10, 10), Vector2i(13, 10), Vector2i(10, 13), Vector2i(13, 13)], # 2: Hijau (Kanan Bawah)
	[Vector2i(1, 10), Vector2i(4, 10), Vector2i(1, 13), Vector2i(4, 13)], # 3: Kuning (Kiri Bawah)
]

const YARD_ORIGINS: Array = [
	Vector2i(0, 0),
	Vector2i(9, 0),
	Vector2i(9, 9),
	Vector2i(0, 9),
]

static func _col(raw: Variant, fallback: Color) -> Color:
	if raw is Color:
		return raw as Color
	if raw is String:
		var s: String = (raw as String).strip_edges()
		if s != "":
			return Color.from_string(s, fallback)
	return fallback

static func _mat(col: Color, rough: float = 0.42, metal: float = 0.15, emit_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit_e
	return m

static func grid_to_world(cell: Vector2i, y: float = 0.24) -> Vector3:
	return Vector3(
		(float(cell.x) - BOARD_ORIGIN_OFFSET) * TILE_STEP,
		y,
		(float(cell.y) - BOARD_ORIGIN_OFFSET) * TILE_STEP
	)

static func pawn_world_pos(team_idx: int, pawn_idx: int, steps: int, tile_h: float = 0.24) -> Vector3:
	var ti: int = clampi(team_idx, 0, 3)
	var pi: int = clampi(pawn_idx, 0, 3)
	if steps < 0:
		var cell: Vector2i = (YARD_SLOTS[ti] as Array)[pi]
		return grid_to_world(cell, tile_h + 0.06)
	if steps <= 50:
		var g_idx: int = (int(START_TRACK_INDEX[ti]) + steps) % 52
		return grid_to_world(TRACK_GRID[g_idx], tile_h + 0.02)
	if steps <= 55:
		var lane: Array = HOME_LANES[ti] as Array
		return grid_to_world(lane[steps - 51], tile_h + 0.02)
	# Selesai (steps >= 56): melingkar di panggung Mahkota Emas tengah
	var angle: float = (float(ti) * 90.0 + float(pi) * 20.0 - 30.0) * PI / 180.0
	var rad: float = 0.85
	return Vector3(cos(angle) * rad, tile_h + 0.16, sin(angle) * rad)

static func get_team_colors(board_def: Dictionary) -> Array:
	var b: Dictionary = board_def.get("board", {}) as Dictionary
	var raw_arr: Array = b.get("team_colors", []) as Array
	var defaults: Array = [Color(0.90, 0.18, 0.24), Color(0.14, 0.47, 1.0), Color(0.14, 0.76, 0.37), Color(0.97, 0.75, 0.11)]
	var out: Array = []
	for i in range(4):
		if i < raw_arr.size():
			out.append(_col(raw_arr[i], defaults[i]))
		else:
			out.append(defaults[i])
	return out

static func get_safe_stars(board_def: Dictionary) -> Array:
	var r: Dictionary = board_def.get("rules", {}) as Dictionary
	var arr: Array = r.get("safe_stars", [0, 8, 13, 21, 26, 34, 39, 47]) as Array
	var out: Array = []
	for v in arr:
		out.append(int(v))
	return out

static func build_scene(parent: Node3D, board_def: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.name = "LudoBoardRoot"
	parent.add_child(root)

	var env_d: Dictionary = board_def.get("environment", {}) as Dictionary
	var brd_d: Dictionary = board_def.get("board", {}) as Dictionary
	var team_cols: Array = get_team_colors(board_def)
	var safe_stars: Array = get_safe_stars(board_def)

	var frame_col: Color = _col(brd_d.get("frame_color", "#1a2848"), Color(0.10, 0.16, 0.28))
	var trim_col: Color = _col(brd_d.get("trim_color", "#28dcff"), Color(0.16, 0.86, 1.0))
	var tile_col: Color = _col(brd_d.get("tile_color", "#eef4ff"), Color(0.93, 0.96, 1.0))
	var tile_alt: Color = _col(brd_d.get("tile_alt_color", "#d5e4fa"), Color(0.84, 0.89, 0.98))
	var star_col: Color = _col(brd_d.get("star_color", "#ffd84d"), Color(1.0, 0.85, 0.30))
	var center_col: Color = _col(brd_d.get("center_color", "#1b3466"), Color(0.11, 0.20, 0.40))
	var crown_col: Color = _col(brd_d.get("crown_color", "#ffc824"), Color(1.0, 0.78, 0.14))
	var tile_h: float = float(brd_d.get("tile_height", 0.22))
	var glow_e: float = float(brd_d.get("glow_intensity", 1.6))

	# 1. Environment (ACES Filmic + Saturation/Contrast) & Single Balanced Lighting
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = _col(env_d.get("sky_top", "#1060d8"), Color(0.06, 0.38, 0.85))
	sky_mat.sky_horizon_color = _col(env_d.get("sky_horizon", "#5cb8ff"), Color(0.36, 0.72, 1.0))
	sky_mat.ground_bottom_color = _col(env_d.get("ground_bottom", "#16305e"), Color(0.09, 0.19, 0.37))
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color.darkened(0.28)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = _col(env_d.get("ambient_color", "#8ebdf0"), Color(0.56, 0.74, 0.94))
	env.ambient_light_energy = clampf(float(env_d.get("ambient_energy", 0.36)), 0.15, 0.55)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.98
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.45
	env.adjustment_enabled = true
	env.adjustment_brightness = 0.96
	env.adjustment_contrast = float(env_d.get("contrast", 1.12))
	env.adjustment_saturation = float(env_d.get("saturation", 1.22))
	env.fog_enabled = true
	env.fog_light_color = _col(env_d.get("fog_color", "#4ea8f5"), Color(0.31, 0.66, 0.96))
	env.fog_density = float(env_d.get("fog_density", 0.0028))

	var sun := DirectionalLight3D.new()
	sun.light_color = _col(env_d.get("sun_color", "#fff4e0"), Color(1.0, 0.96, 0.88))
	sun.light_energy = clampf(float(env_d.get("sun_energy", 0.95)), 0.5, 1.15)
	sun.rotation_degrees = Vector3(-48.0, 34.0, 0.0)
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.52
	sun.shadow_blur = 1.4
	root.add_child(sun)

	var fill_l := DirectionalLight3D.new()
	fill_l.light_color = trim_col.lightened(0.20)
	fill_l.light_energy = 0.20
	fill_l.rotation_degrees = Vector3(-26.0, -142.0, 0.0)
	fill_l.shadow_enabled = false
	root.add_child(fill_l)

	# 2. Rangka Panggung Papan Futuristik
	var board_span: float = 15.0 * TILE_STEP + 1.4
	var base_mi := MeshInstance3D.new()
	var base_bm := BoxMesh.new()
	base_bm.size = Vector3(board_span, 0.9, board_span)
	base_mi.mesh = base_bm
	base_mi.position = Vector3(0.0, -0.46, 0.0)
	base_mi.material_override = _mat(frame_col, 0.38, 0.45)
	root.add_child(base_mi)

	# 4 strip trim neon di sisi papan
	var trim_mat := _mat(trim_col, 0.2, 0.1, glow_e)
	for side_i in range(4):
		var tm := MeshInstance3D.new()
		var tbm := BoxMesh.new()
		if side_i < 2:
			tbm.size = Vector3(board_span + 0.16, 0.14, 0.16)
			tm.position = Vector3(0.0, -0.06, (board_span * 0.5 + 0.04) * (1.0 if side_i == 0 else -1.0))
		else:
			tbm.size = Vector3(0.16, 0.14, board_span + 0.16)
			tm.position = Vector3((board_span * 0.5 + 0.04) * (1.0 if side_i == 2 else -1.0), -0.06, 0.0)
		tm.mesh = tbm
		tm.material_override = trim_mat
		root.add_child(tm)

	# 3. 52 Petak Jalur Keliling (matte-satin tegas tanpa silau)
	var tile_m_a := _mat(tile_col, 0.60, 0.04, 0.0)
	var tile_m_b := _mat(tile_alt, 0.62, 0.04, 0.0)
	var star_m := _mat(star_col, 0.28, 0.55, 0.22)

	for idx in range(TRACK_GRID.size()):
		var cell: Vector2i = TRACK_GRID[idx]
		var tmi := MeshInstance3D.new()
		var tbm := BoxMesh.new()
		tbm.size = Vector3(TILE_STEP * 0.88, tile_h, TILE_STEP * 0.88)
		tmi.mesh = tbm
		tmi.position = grid_to_world(cell, tile_h * 0.5)
		var start_team: int = START_TRACK_INDEX.find(idx)
		if start_team >= 0:
			tmi.material_override = _mat(team_cols[start_team] as Color, 0.42, 0.08, 0.06)
		else:
			tmi.material_override = tile_m_a if (idx % 2 == 0) else tile_m_b
		root.add_child(tmi)

		# Penanda Bintang Aman 3D
		if safe_stars.has(idx):
			var st := MeshInstance3D.new()
			var stm := CylinderMesh.new()
			stm.top_radius = 0.28
			stm.bottom_radius = 0.32
			stm.height = 0.07
			stm.radial_segments = 5
			st.mesh = stm
			st.position = grid_to_world(cell, tile_h + 0.035)
			st.material_override = star_m
			root.add_child(st)

	# 4. 4x5 Petak Jalur Pulang Warna Tim (jenuh & kontras)
	for ti in range(4):
		var lane: Array = HOME_LANES[ti] as Array
		var lmat := _mat(team_cols[ti] as Color, 0.40, 0.10, 0.06)
		for cell in lane:
			var lmi := MeshInstance3D.new()
			var lbm := BoxMesh.new()
			lbm.size = Vector3(TILE_STEP * 0.88, tile_h + 0.03, TILE_STEP * 0.88)
			lmi.mesh = lbm
			lmi.position = grid_to_world(cell, (tile_h + 0.03) * 0.5)
			lmi.material_override = lmat
			root.add_child(lmi)

	# 5. 4 Markas Yard Tim (warna pekat + bingkai putih halus + soket pion cekung)
	for ti in range(4):
		var orig: Vector2i = YARD_ORIGINS[ti]
		var tc: Color = team_cols[ti] as Color
		var center_cell := Vector2(float(orig.x) + 2.5, float(orig.y) + 2.5)
		var y_pos := Vector3((center_cell.x - BOARD_ORIGIN_OFFSET) * TILE_STEP, tile_h * 0.55, (center_cell.y - BOARD_ORIGIN_OFFSET) * TILE_STEP)
		var ymi := MeshInstance3D.new()
		var ybm := BoxMesh.new()
		ybm.size = Vector3(TILE_STEP * 5.82, tile_h + 0.08, TILE_STEP * 5.82)
		ymi.mesh = ybm
		ymi.position = y_pos
		ymi.material_override = _mat(tc, 0.38, 0.10, 0.0)
		root.add_child(ymi)

		# Bingkai aksen tipis terang di dalam markas
		var rim_mi := MeshInstance3D.new()
		var rim_bm := BoxMesh.new()
		rim_bm.size = Vector3(TILE_STEP * 4.88, 0.04, TILE_STEP * 4.88)
		rim_mi.mesh = rim_bm
		rim_mi.position = y_pos + Vector3(0.0, tile_h * 0.5 + 0.04, 0.0)
		rim_mi.material_override = _mat(tc.lightened(0.24), 0.44, 0.06, 0.0)
		root.add_child(rim_mi)

		# Panel dalam pekat (tidak pucat!) agar pion mencolok
		var imi := MeshInstance3D.new()
		var ibm := BoxMesh.new()
		ibm.size = Vector3(TILE_STEP * 4.52, 0.055, TILE_STEP * 4.52)
		imi.mesh = ibm
		imi.position = y_pos + Vector3(0.0, tile_h * 0.5 + 0.045, 0.0)
		imi.material_override = _mat(tc.darkened(0.10), 0.46, 0.08, 0.0)
		root.add_child(imi)

		# 4 soket pion gelap cekung
		for scell in (YARD_SLOTS[ti] as Array):
			var smi := MeshInstance3D.new()
			var scm := CylinderMesh.new()
			scm.top_radius = 0.44
			scm.bottom_radius = 0.48
			scm.height = 0.07
			scm.radial_segments = 18
			smi.mesh = scm
			smi.position = grid_to_world(scell, tile_h + 0.075)
			smi.material_override = _mat(tc.darkened(0.42), 0.52, 0.12, 0.0)
			root.add_child(smi)

	# 6. Panggung Tengah + Mahkota Emas 3D berputar
	var cmi := MeshInstance3D.new()
	var cbm := BoxMesh.new()
	cbm.size = Vector3(TILE_STEP * 2.95, tile_h + 0.12, TILE_STEP * 2.95)
	cmi.mesh = cbm
	cmi.position = Vector3(0.0, (tile_h + 0.12) * 0.5, 0.0)
	cmi.material_override = _mat(center_col, 0.28, 0.42, 0.35)
	root.add_child(cmi)

	var crown_node := Node3D.new()
	crown_node.name = "CenterCrown"
	crown_node.position = Vector3(0.0, tile_h + 0.55, 0.0)
	root.add_child(crown_node)

	var crown_mat := _mat(crown_col, 0.18, 0.85, 0.55)
	var cr_base := MeshInstance3D.new()
	var cr_bm := CylinderMesh.new()
	cr_bm.top_radius = 0.65
	cr_bm.bottom_radius = 0.52
	cr_bm.height = 0.42
	cr_bm.radial_segments = 8
	cr_base.mesh = cr_bm
	cr_base.material_override = crown_mat
	crown_node.add_child(cr_base)

	for ci in range(5):
		var ang: float = TAU * float(ci) / 5.0
		var sp := MeshInstance3D.new()
		var spm := CylinderMesh.new()
		spm.top_radius = 0.03
		spm.bottom_radius = 0.14
		spm.height = 0.42
		spm.radial_segments = 6
		sp.mesh = spm
		sp.position = Vector3(cos(ang) * 0.48, 0.32, sin(ang) * 0.48)
		sp.material_override = crown_mat
		crown_node.add_child(sp)

	# 7. Props 3D Modular dari JSON
	var props_arr: Array = board_def.get("props", []) as Array
	for p_var in props_arr:
		if not (p_var is Dictionary):
			continue
		var pd: Dictionary = p_var as Dictionary
		_spawn_prop(root, pd)

	return {
		"root": root,
		"environment": env,
		"crown": crown_node,
		"tile_height": tile_h,
		"team_colors": team_cols,
		"safe_stars": safe_stars,
	}

static func _vec3(raw: Variant, fallback: Vector3) -> Vector3:
	if raw is Array:
		var a: Array = raw as Array
		if a.size() >= 3:
			return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback

static func _spawn_prop(root: Node3D, pd: Dictionary) -> void:
	var ptype: String = String(pd.get("type", "tower")).strip_edges().to_lower()
	var pos: Vector3 = _vec3(pd.get("pos", []), Vector3.ZERO)
	var scl: Vector3 = _vec3(pd.get("scale", []), Vector3.ONE)
	var rot_y: float = float(pd.get("rot_y", 0.0))
	var col: Color = _col(pd.get("color", "#2a437a"), Color(0.16, 0.26, 0.48))
	var acc: Color = _col(pd.get("accent", "#28dcff"), Color(0.16, 0.86, 1.0))

	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	root.add_child(holder)

	if ptype == "island":
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = scl.x * 0.62
		cm.bottom_radius = scl.x * 0.36
		cm.height = scl.y
		cm.radial_segments = 8
		mi.mesh = cm
		mi.material_override = _mat(col, 0.55, 0.25)
		holder.add_child(mi)
	elif ptype == "ring":
		var mi := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = scl.x * 0.96
		tm.outer_radius = scl.x
		mi.mesh = tm
		mi.material_override = _mat(acc, 0.2, 0.2, 1.4)
		holder.add_child(mi)
	elif ptype == "crystal":
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = scl.x * 0.55
		cm.height = scl.y
		cm.radial_segments = 6
		mi.mesh = cm
		mi.material_override = _mat(col, 0.15, 0.3, 1.35)
		holder.add_child(mi)
	elif ptype == "banner":
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = scl
		mi.mesh = bm
		mi.material_override = _mat(col, 0.35, 0.15, 0.35)
		holder.add_child(mi)
		var bar := MeshInstance3D.new()
		var bbm := BoxMesh.new()
		bbm.size = Vector3(scl.x * 0.65, scl.y * 0.38, scl.z + 0.08)
		bar.mesh = bbm
		bar.material_override = _mat(acc, 0.3, 0.2)
		holder.add_child(bar)
	else:
		# Default: tower futuristik
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = scl
		mi.mesh = bm
		mi.position = Vector3(0.0, scl.y * 0.5, 0.0)
		mi.material_override = _mat(col, 0.42, 0.35)
		holder.add_child(mi)
		var cap := MeshInstance3D.new()
		var cbm := BoxMesh.new()
		cbm.size = Vector3(scl.x * 1.08, 0.35, scl.z * 1.08)
		cap.mesh = cbm
		cap.position = Vector3(0.0, scl.y + 0.18, 0.0)
		cap.material_override = _mat(acc, 0.2, 0.4, 1.1)
		holder.add_child(cap)

# ---------------------------------------------------------------- BUILDER PION BUDDY 3D (res://assets/models/buddy.glb)
static func _apply_buddy_team_mats(node: Node, tcol: Color, pcol: Color, gcol: Color) -> void:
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
					d3.emission_energy_multiplier = 1.35
					mi.set_surface_override_material(s, d3)
	for ch in node.get_children():
		_apply_buddy_team_mats(ch, tcol, pcol, gcol)

static func create_pawn_mesh(team_col: Color, cosmetics_loadout: Dictionary = {}, pawn_number: int = 1) -> Dictionary:
	var root := Node3D.new()

	# Cincin sorotan (menyala saat Buddy bisa dipilih!)
	var ring := MeshInstance3D.new()
	var rtm := TorusMesh.new()
	rtm.inner_radius = 0.42
	rtm.outer_radius = 0.54
	ring.mesh = rtm
	ring.position = Vector3(0.0, 0.05, 0.0)
	ring.material_override = _mat(Color(1.0, 0.90, 0.22), 0.15, 0.2, 2.2)
	ring.visible = false
	root.add_child(ring)

	# Model 3D Buddy resmi (res://assets/models/buddy.glb)
	if BuddyModel != null:
		var buddy_inst: Node3D = BuddyModel.instantiate() as Node3D
		buddy_inst.scale = Vector3(0.66, 0.66, 0.66)
		buddy_inst.rotation.y = PI
		_apply_buddy_team_mats(buddy_inst, team_col, team_col.darkened(0.42), team_col.lightened(0.32))
		if not cosmetics_loadout.is_empty():
			var head_n: Node3D = buddy_inst.find_child("Head", true, false) as Node3D
			BuddyCosmetics.apply_to_buddy(buddy_inst, head_n, cosmetics_loadout)
		root.add_child(buddy_inst)

	# Collider klik/tap 3D
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shp := CylinderShape3D.new()
	shp.radius = 0.50
	shp.height = 1.35
	cs.shape = shp
	cs.position = Vector3(0.0, 0.68, 0.0)
	sb.add_child(cs)
	root.add_child(sb)

	# Callout nomor unit melayang di atas kepala Buddy (muncul saat fase pilih pion)
	var callout := Node3D.new()
	callout.name = "PawnCallout"
	callout.position = Vector3(0.0, 1.88, 0.0)
	callout.visible = false
	root.add_child(callout)

	# Panah kerucut penunjuk ke kepala Buddy
	var arrow := MeshInstance3D.new()
	var acm := CylinderMesh.new()
	acm.top_radius = 0.16
	acm.bottom_radius = 0.01
	acm.height = 0.24
	acm.radial_segments = 8
	arrow.mesh = acm
	arrow.position = Vector3(0.0, -0.26, 0.0)
	arrow.material_override = _mat(Color(1.0, 0.86, 0.18), 0.15, 0.2, 1.8)
	callout.add_child(arrow)

	# Angka callout billboard 1 / 2 / 3 / 4 selalu menghadap kamera & tembus pandang
	var lbl := Label3D.new()
	lbl.name = "CalloutLabel"
	lbl.text = str(pawn_number)
	lbl.font_size = 112
	lbl.outline_size = 24
	lbl.pixel_size = 0.0068
	lbl.modulate = Color(1.0, 0.96, 0.55)
	lbl.outline_modulate = Color(0.04, 0.08, 0.20, 1.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.render_priority = 24
	lbl.position = Vector3(0.0, 0.14, 0.0)
	callout.add_child(lbl)

	return {"root": root, "ring": ring, "callout": callout, "callout_lbl": lbl, "callout_arrow": arrow, "body": sb}

# ---------------------------------------------------------------- MESH DADU 3D SUDUT MEMBULAT HALUS + UV ATLAS 3x2
static func _build_rounded_dice_mesh(box_size: float = 1.5, radius: float = 0.24) -> ArrayMesh:
	var half: float = box_size * 0.5
	var r: float = clampf(radius, 0.04, half * 0.45)
	var c: float = half - r

	# Koordinat grid 1D rapat di area bevel agar pinggiran & sudut mulus
	var coords: Array = [
		-half,
		-c - r * 0.86,
		-c - r * 0.62,
		-c - r * 0.32,
		-c,
		0.0,
		c,
		c + r * 0.32,
		c + r * 0.62,
		c + r * 0.86,
		half,
	]
	var n: int = coords.size()

	# 6 sisi kubus dengan [nilai_dadu, normal, u_axis, v_axis] (u_axis x v_axis = normal)
	# +Y=1, -Y=6, +Z=2, -Z=5, +X=3, -X=4 (sinkron dengan dice_rotation_for_value)
	var face_defs: Array = [
		[1, Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)],
		[6, Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[2, Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[5, Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
		[3, Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)],
		[4, Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
	]

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var uv_pad: float = 0.006

	for fd in face_defs:
		var face_val: int = int(fd[0])
		var fn: Vector3 = fd[1]
		var u_ax: Vector3 = fd[2]
		var v_ax: Vector3 = fd[3]

		# Petakan sisi 1..6 ke sel atlas 3 kolom x 2 baris (baris 0: 1,2,3 | baris 1: 4,5,6)
		var cell_idx: int = clampi(face_val - 1, 0, 5)
		var col_i: int = cell_idx % 3
		var row_i: int = int(cell_idx / 3)

		var pts: Array = []
		var norms: Array = []
		var uvs: Array = []
		pts.resize(n * n)
		norms.resize(n * n)
		uvs.resize(n * n)

		for iy in range(n):
			var v_val: float = float(coords[iy])
			var lv: float = clampf(1.0 - (v_val + half) / box_size, uv_pad, 1.0 - uv_pad)
			var av: float = (float(row_i) + lv) / 2.0
			for ix in range(n):
				var u_val: float = float(coords[ix])
				var lu: float = clampf((u_val + half) / box_size, uv_pad, 1.0 - uv_pad)
				var au: float = (float(col_i) + lu) / 3.0

				var raw_p: Vector3 = fn * half + u_ax * u_val + v_ax * v_val
				var clamped: Vector3 = Vector3(
					clampf(raw_p.x, -c, c),
					clampf(raw_p.y, -c, c),
					clampf(raw_p.z, -c, c)
				)
				var delta: Vector3 = raw_p - clamped
				var vn: Vector3 = delta.normalized() if delta.length_squared() > 0.000001 else fn
				var vp: Vector3 = clamped + vn * r
				var idx: int = iy * n + ix
				pts[idx] = vp
				norms[idx] = vn
				uvs[idx] = Vector2(au, av)

		for iy in range(n - 1):
			for ix in range(n - 1):
				var i00: int = iy * n + ix
				var i10: int = iy * n + (ix + 1)
				var i11: int = (iy + 1) * n + (ix + 1)
				var i01: int = (iy + 1) * n + ix
				for tri_i in [i00, i01, i11, i00, i11, i10]:
					st.set_normal(norms[tri_i] as Vector3)
					st.set_uv(uvs[tri_i] as Vector2)
					st.add_vertex(pts[tri_i] as Vector3)

	return st.commit()

# ---------------------------------------------------------------- GENERATOR TEXTURE ATLAS DADU 3x2 (SERAGAM & SIAP DLC)
static func _blend_px(dst: Color, src: Color, a: float) -> Color:
	var k: float = clampf(a, 0.0, 1.0)
	return Color(
		lerpf(dst.r, src.r, k),
		lerpf(dst.g, src.g, k),
		lerpf(dst.b, src.b, k),
		1.0
	)

static func _paint_uniform_pip(img: Image, cx: float, cy: float, radius: float, pip_c: Color, rim_c: Color) -> void:
	var r_outer: float = radius + 2.2
	var x0: int = maxi(0, int(floor(cx - r_outer - 1.0)))
	var x1: int = mini(img.get_width() - 1, int(ceil(cx + r_outer + 1.0)))
	var y0: int = maxi(0, int(floor(cy - r_outer - 1.0)))
	var y1: int = mini(img.get_height() - 1, int(ceil(cy + r_outer + 1.0)))
	var pip_dark: Color = pip_c.darkened(0.26)
	var pip_hi: Color = pip_c.lightened(0.24)

	for py in range(y0, y1 + 1):
		var dy: float = float(py) - cy
		for px in range(x0, x1 + 1):
			var dx: float = float(px) - cx
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist > r_outer:
				continue
			var bg: Color = img.get_pixel(px, py)
			if dist <= radius + 0.8:
				# Efek lekukan pip halus (gelap di atas-kiri, kilau lembut di bawah-kanan)
				var grad_t: float = clampf(0.5 + (dx + dy) / (radius * 2.8), 0.0, 1.0)
				var fill_c: Color = pip_dark.lerp(pip_hi, grad_t)
				var edge_a: float = clampf((radius + 0.8 - dist) / 1.5, 0.0, 1.0)
				img.set_pixel(px, py, _blend_px(bg, fill_c, edge_a))
			else:
				# Cincin bevel cekung tipis di sekeliling pip
				var rim_a: float = clampf((r_outer - dist) / 1.6, 0.0, 1.0) * 0.32
				img.set_pixel(px, py, _blend_px(bg, rim_c, rim_a))

static func _generate_dice_atlas_texture(dice_def: Dictionary, base_c: Color, pip_c: Color, show_pips: bool, src_tex: Texture2D) -> Texture2D:
	# 1. Jika DLC sudah berupa atlas 3x2 (rasio ~1.5:1 atau flag atlas=true), pakai langsung tanpa ditimpa!
	if src_tex != null:
		var tsz: Vector2 = src_tex.get_size()
		var is_atlas: bool = bool(dice_def.get("atlas", false)) or (tsz.y > 1.0 and (tsz.x / tsz.y) >= 1.32)
		if is_atlas:
			return src_tex

	# 2. Buat atlas 3x2 seragam (384x256 -> 128x128 per sisi) dengan pip tergambar tajam
	var cell: int = 128
	var atlas_w: int = cell * 3
	var atlas_h: int = cell * 2
	var img := Image.create(atlas_w, atlas_h, false, Image.FORMAT_RGBA8)

	if src_tex != null:
		var src_img: Image = src_tex.get_image()
		if src_img != null:
			var tile_img: Image = src_img.duplicate() as Image
			if tile_img.is_compressed():
				tile_img.decompress()
			tile_img.convert(Image.FORMAT_RGBA8)
			tile_img.resize(cell, cell, Image.INTERPOLATE_BILINEAR)
			var src_rect := Rect2i(0, 0, cell, cell)
			for r_i in range(2):
				for c_i in range(3):
					img.blit_rect(tile_img, src_rect, Vector2i(c_i * cell, r_i * cell))
		else:
			img.fill(base_c)
	else:
		img.fill(base_c)
		# Bingkai bevel tipis di pinggir tiap sel agar permukaan dadu terasa halus & premium
		var shade_c: Color = base_c.darkened(0.08)
		for r_i in range(2):
			for c_i in range(3):
				var ox: int = c_i * cell
				var oy: int = r_i * cell
				for b in range(6):
					var k: float = (1.0 - float(b) / 6.0) * 0.45
					var bc: Color = _blend_px(base_c, shade_c, k)
					for x in range(ox + b, ox + cell - b):
						img.set_pixel(x, oy + b, bc)
						img.set_pixel(x, oy + cell - 1 - b, bc)
					for y in range(oy + b, oy + cell - b):
						img.set_pixel(ox + b, y, bc)
						img.set_pixel(ox + cell - 1 - b, y, bc)

	if show_pips:
		# Semua pip memakai ukuran & jarak identik 100% seragam di seluruh 6 sisi
		var pip_r: float = 11.2
		var d: float = 27.5
		var mid: float = float(cell) * 0.5
		var rim_c: Color = Color(1.0, 1.0, 1.0) if base_c.get_luminance() < 0.45 else base_c.darkened(0.32)
		var layouts: Dictionary = {
			1: [Vector2(0, 0)],
			2: [Vector2(-d, -d), Vector2(d, d)],
			3: [Vector2(-d, -d), Vector2(0, 0), Vector2(d, d)],
			4: [Vector2(-d, -d), Vector2(d, -d), Vector2(-d, d), Vector2(d, d)],
			5: [Vector2(-d, -d), Vector2(d, -d), Vector2(0, 0), Vector2(-d, d), Vector2(d, d)],
			6: [Vector2(-d, -d), Vector2(d, -d), Vector2(-d, 0), Vector2(d, 0), Vector2(-d, d), Vector2(d, d)],
		}
		for val in range(1, 7):
			var c_idx: int = val - 1
			var ox: float = float(c_idx % 3) * float(cell) + mid
			var oy: float = float(int(c_idx / 3)) * float(cell) + mid
			for p2 in (layouts[val] as Array):
				var v2: Vector2 = p2 as Vector2
				_paint_uniform_pip(img, ox + v2.x, oy + v2.y, pip_r, pip_c, rim_c)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _generate_dice_emission_texture(base_c: Color, pip_c: Color, show_pips: bool, emit_e: float, pip_emit: float, max_e: float) -> Texture2D:
	var cell: int = 128
	var img := Image.create(cell * 3, cell * 2, false, Image.FORMAT_RGBA8)
	var body_ratio: float = clampf(emit_e / max_e, 0.0, 1.0)
	var body_col := Color(base_c.r * body_ratio, base_c.g * body_ratio, base_c.b * body_ratio, 1.0)
	img.fill(body_col)

	if show_pips and pip_emit > 0.0:
		var pip_ratio: float = clampf(pip_emit / max_e, 0.0, 1.0)
		var glow_pip := Color(pip_c.r * pip_ratio, pip_c.g * pip_ratio, pip_c.b * pip_ratio, 1.0)
		var glow_rim := Color(glow_pip.r * 0.45, glow_pip.g * 0.45, glow_pip.b * 0.45, 1.0)
		var pip_r: float = 11.2
		var d: float = 27.5
		var mid: float = float(cell) * 0.5
		var layouts: Dictionary = {
			1: [Vector2(0, 0)],
			2: [Vector2(-d, -d), Vector2(d, d)],
			3: [Vector2(-d, -d), Vector2(0, 0), Vector2(d, d)],
			4: [Vector2(-d, -d), Vector2(d, -d), Vector2(-d, d), Vector2(d, d)],
			5: [Vector2(-d, -d), Vector2(d, -d), Vector2(0, 0), Vector2(-d, d), Vector2(d, d)],
			6: [Vector2(-d, -d), Vector2(d, -d), Vector2(-d, 0), Vector2(d, 0), Vector2(-d, d), Vector2(d, d)],
		}
		for val in range(1, 7):
			var c_idx: int = val - 1
			var ox: float = float(c_idx % 3) * float(cell) + mid
			var oy: float = float(int(c_idx / 3)) * float(cell) + mid
			for p2 in (layouts[val] as Array):
				var v2: Vector2 = p2 as Vector2
				_paint_uniform_pip(img, ox + v2.x, oy + v2.y, pip_r, glow_pip, glow_rim)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# ---------------------------------------------------------------- BUILDER DADU 3D BER-TEXTURE ATLAS (1..6) + DLC
static func create_dice_mesh(dice_def: Dictionary = {}) -> Node3D:
	var root := Node3D.new()
	var base_c: Color = _col(dice_def.get("base_color", "#f2f5fb"), Color(0.95, 0.96, 0.98))
	var pip_c: Color = _col(dice_def.get("pip_color", "#12329e"), Color(0.07, 0.20, 0.62))
	var rough: float = float(dice_def.get("roughness", 0.34))
	var metal: float = float(dice_def.get("metallic", 0.06))
	var emit_e: float = float(dice_def.get("emission_energy", 0.0))
	var pip_emit: float = float(dice_def.get("pip_emission", 0.0))
	var show_pips: bool = bool(dice_def.get("show_pips", true))
	var src_tex: Texture2D = dice_def.get("texture", null) as Texture2D

	var is_src_atlas: bool = false
	if src_tex != null:
		var tsz: Vector2 = src_tex.get_size()
		is_src_atlas = bool(dice_def.get("atlas", false)) or (tsz.y > 1.0 and (tsz.x / tsz.y) >= 1.32)

	var atlas_tex: Texture2D = _generate_dice_atlas_texture(dice_def, base_c, pip_c, show_pips, src_tex)

	var cube := MeshInstance3D.new()
	cube.mesh = _build_rounded_dice_mesh(1.5, 0.24)
	var cmat: StandardMaterial3D = _mat(Color(1.0, 1.0, 1.0), rough, metal, 0.0)
	cmat.albedo_texture = atlas_tex
	var max_e: float = maxf(emit_e, pip_emit if (show_pips and not is_src_atlas) else 0.0)
	if max_e > 0.0:
		cmat.emission_enabled = true
		cmat.emission = Color(1.0, 1.0, 1.0)
		if show_pips and not is_src_atlas and pip_emit > 0.0:
			cmat.emission_texture = _generate_dice_emission_texture(base_c, pip_c, show_pips, emit_e, pip_emit, max_e)
			cmat.emission_energy_multiplier = max_e
		elif emit_e > 0.0:
			cmat.emission_texture = atlas_tex
			cmat.emission_energy_multiplier = emit_e
	cube.material_override = cmat
	root.add_child(cube)

	# Collider interaktif agar dadu 3D bisa langsung diketuk/diklik di layar
	var sb := StaticBody3D.new()
	sb.name = "DiceCollider"
	sb.set_meta("dice", true)
	var cs := CollisionShape3D.new()
	cs.name = "DiceCollision"
	var shp := BoxShape3D.new()
	shp.size = Vector3(2.35, 2.35, 2.35)
	cs.shape = shp
	sb.add_child(cs)
	root.add_child(sb)

	return root

static func dice_rotation_for_value(val: int) -> Vector3:
	# Mengarahkan wajah nilai (1..6) menghadap ke atas (+Y)
	match val:
		1: return Vector3(0.0, 0.0, 0.0)
		6: return Vector3(180.0, 0.0, 0.0)
		2: return Vector3(-90.0, 0.0, 0.0)
		5: return Vector3(90.0, 0.0, 0.0)
		3: return Vector3(0.0, 0.0, 90.0)
		4: return Vector3(0.0, 0.0, -90.0)
	return Vector3.ZERO


# ---------------------------------------------------------------- BACKDROP PEMANDANGAN 2D/PANORAMA (TANPA HDRI)
static func apply_panorama_to_env(env: Environment, tex: Texture2D) -> void:
	if env == null or tex == null:
		return
	var pmat := PanoramaSkyMaterial.new()
	pmat.panorama = tex
	var sky := Sky.new()
	sky.sky_material = pmat
	env.background_mode = Environment.BG_SKY
	env.sky = sky

static func create_camera_backdrop(cam: Camera3D, tex: Texture2D, tint: Color = Color(1, 1, 1), brightness: float = 0.96) -> MeshInstance3D:
	if cam == null:
		return null
	var quad := MeshInstance3D.new()
	quad.name = "LudoScenicBackdrop"
	var qm := QuadMesh.new()
	qm.size = Vector2(160.0, 90.0)
	quad.mesh = qm
	quad.position = Vector3(0.0, 0.0, -95.0)
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.disable_fog = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.render_priority = -100
	mat.albedo_color = Color(tint.r * brightness, tint.g * brightness, tint.b * brightness, 1.0)
	if tex != null:
		mat.albedo_texture = tex
	quad.material_override = mat
	quad.visible = (tex != null)
	cam.add_child(quad)
	return quad

static func fit_camera_backdrop(quad: MeshInstance3D, cam: Camera3D, vp_size: Vector2) -> void:
	if quad == null or cam == null or vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return
	var dist: float = absf(quad.position.z)
	var vis_h: float = 2.0 * dist * tan(deg_to_rad(cam.fov * 0.5)) * 1.06
	var vp_aspect: float = vp_size.x / vp_size.y
	var vis_w: float = vis_h * vp_aspect

	var img_aspect: float = 16.0 / 9.0
	var mat: StandardMaterial3D = quad.material_override as StandardMaterial3D
	if mat != null and mat.albedo_texture != null:
		var ts: Vector2 = mat.albedo_texture.get_size()
		if ts.x > 1.0 and ts.y > 1.0:
			img_aspect = ts.x / ts.y

	var qw: float = vis_w
	var qh: float = qw / img_aspect
	if qh < vis_h:
		qh = vis_h
		qw = qh * img_aspect

	var qm: QuadMesh = quad.mesh as QuadMesh
	if qm != null:
		qm.size = Vector2(qw, qh)
