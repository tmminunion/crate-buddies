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

static func lounge_seat_pos(team_idx: int, pawn_idx: int, tile_h: float = 0.24) -> Vector3:
	var ti: int = clampi(team_idx, 0, 3)
	var pi: int = clampi(pawn_idx, 0, 3)
	var z_top: Array = [-6.75, -5.40, -4.05, -2.70]
	var z_bot: Array = [2.70, 4.05, 5.40, 6.75]
	var seat_y: float = tile_h + 0.14
	match ti:
		0: return Vector3(-10.15, seat_y, float(z_top[pi]))
		1: return Vector3(10.15, seat_y, float(z_top[pi]))
		2: return Vector3(10.15, seat_y, float(z_bot[pi]))
		3: return Vector3(-10.15, seat_y, float(z_bot[pi]))
	return Vector3(-10.15, seat_y, float(z_top[pi]))

static func lounge_seat_yaw(team_idx: int) -> float:
	var ti: int = clampi(team_idx, 0, 3)
	# Tim 0 & 3 duduk di sisi -X menghadap papan (+X); Tim 1 & 2 di sisi +X menghadap papan (-X)
	return (PI * 0.5) if (ti == 0 or ti == 3) else (-PI * 0.5)

static func center_portal_pos(tile_h: float = 0.24, home_step_rise: float = 0.05) -> Vector3:
	return Vector3(0.0, tile_h + maxf(0.34, home_step_rise * 5.0 + 0.18), 0.0)

static func pawn_world_pos(team_idx: int, pawn_idx: int, steps: int, tile_h: float = 0.24, yard_elev: float = 0.42, lounge_enabled: bool = true, home_step_rise: float = 0.05) -> Vector3:
	var ti: int = clampi(team_idx, 0, 3)
	var pi: int = clampi(pawn_idx, 0, 3)
	if steps < 0:
		var cell: Vector2i = (YARD_SLOTS[ti] as Array)[pi]
		return grid_to_world(cell, tile_h + yard_elev + 0.08)
	if steps <= 50:
		var g_idx: int = (int(START_TRACK_INDEX[ti]) + steps) % 52
		return grid_to_world(TRACK_GRID[g_idx], tile_h + 0.02)
	if steps <= 55:
		var lane: Array = HOME_LANES[ti] as Array
		var step_i: int = steps - 51
		var rise: float = float(step_i + 1) * home_step_rise
		return grid_to_world(lane[step_i], tile_h + 0.03 + rise)
	# Selesai (steps >= 56): santai ngopi di kursi pinggir (lounge) atau melingkar di panggung tengah
	if lounge_enabled:
		return lounge_seat_pos(ti, pi, tile_h)
	var angle: float = (float(ti) * 90.0 + float(pi) * 20.0 - 30.0) * PI / 180.0
	var rad: float = 0.85
	return Vector3(cos(angle) * rad, tile_h + maxf(0.28, home_step_rise * 5.0 + 0.14), sin(angle) * rad)

static func get_team_colors(board_def: Dictionary) -> Array:
	var b: Dictionary = board_def.get("board", {}) as Dictionary
	var raw_arr: Array = b.get("team_colors", []) as Array
	var defaults: Array = [Color(0.91, 0.29, 0.37), Color(0.23, 0.56, 0.95), Color(0.20, 0.77, 0.44), Color(0.96, 0.77, 0.27)]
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

# ---------------------------------------------------------------- AESTHETIC FILMIC COLOR GRADING LUT (1D CURVE, AMAN GL COMPATIBILITY)
static func _build_cinematic_lut(env_d: Dictionary) -> Texture2D:
	var preset: String = String(env_d.get("lut_preset", "cinematic_day")).strip_edges().to_lower()
	if preset == "none" or preset == "off":
		return null
	# Kurva filmik estetik (Pixar/Nintendo daylight):
	# - Titik hitam & shadow (0.0 & 0.25) benar-benar DIANGKAT di atas linear dengan nuansa dingin-lembut agar tidak pernah hitam pekat
	# - Midtone bersih & seimbang, highlight (0.75 & 1.0) lembut creamy hangat tanpa klipping plastik
	var blk_c := Color(0.055, 0.065, 0.095)
	var sh_c := Color(0.275, 0.285, 0.315)
	var md_c := Color(0.520, 0.522, 0.520)
	var hi_c := Color(0.775, 0.772, 0.755)
	var wht_c := Color(0.990, 0.985, 0.965)
	if preset == "cyber_copper":
		blk_c = Color(0.055, 0.062, 0.088)
		sh_c = Color(0.270, 0.278, 0.308)
		md_c = Color(0.525, 0.512, 0.502)
		hi_c = Color(0.785, 0.768, 0.742)
		wht_c = Color(0.995, 0.980, 0.955)
	elif preset == "royal_velvet":
		blk_c = Color(0.065, 0.055, 0.105)
		sh_c = Color(0.280, 0.268, 0.325)
		md_c = Color(0.520, 0.514, 0.538)
		hi_c = Color(0.782, 0.770, 0.755)
		wht_c = Color(0.992, 0.982, 0.962)
	elif preset == "warm_sunset":
		blk_c = Color(0.070, 0.055, 0.085)
		sh_c = Color(0.285, 0.268, 0.295)
		md_c = Color(0.530, 0.512, 0.498)
		hi_c = Color(0.790, 0.765, 0.735)
		wht_c = Color(0.995, 0.978, 0.948)
	if env_d.has("lut_shadow"):
		sh_c = _col(env_d.get("lut_shadow"), sh_c)
	if env_d.has("lut_mid"):
		md_c = _col(env_d.get("lut_mid"), md_c)
	if env_d.has("lut_highlight"):
		hi_c = _col(env_d.get("lut_highlight"), hi_c)

	var grad := Gradient.new()
	grad.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.50, 0.75, 1.0])
	grad.colors = PackedColorArray([blk_c, sh_c, md_c, hi_c, wht_c])
	var tex := GradientTexture1D.new()
	tex.gradient = grad
	tex.width = 256
	return tex

# ---------------------------------------------------------------- TEKSTUR UBIN PROSEDURAL MODULAR (FUTURISTIC / METALLIC / MARBLE)
static func _generate_tile_texture(style: String, base_col: Color, accent_col: Color) -> Texture2D:
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(base_col)
	var border_c: Color = base_col.darkened(0.18)
	var hi_c: Color = base_col.lightened(0.18)
	var acc_soft: Color = base_col.lerp(accent_col, 0.48)

	# Bevel tepi halus
	for b in range(5):
		var k: float = (1.0 - float(b) / 5.0) * 0.55
		var c_top: Color = _blend_px(base_col, hi_c, k)
		var c_bot: Color = _blend_px(base_col, border_c, k)
		for i in range(b, sz - b):
			img.set_pixel(i, b, c_top)
			img.set_pixel(b, i, c_top)
			img.set_pixel(i, sz - 1 - b, c_bot)
			img.set_pixel(sz - 1 - b, i, c_bot)

	if style == "futuristic":
		# Garis panel teknologi di bagian dalam + aksen sudut neon tipis
		for i in range(14, sz - 14):
			img.set_pixel(i, 14, acc_soft)
			img.set_pixel(i, sz - 15, acc_soft)
			img.set_pixel(14, i, acc_soft)
			img.set_pixel(sz - 15, i, acc_soft)
		for cx in [14, sz - 15]:
			for cy in [14, sz - 15]:
				for dx in range(-2, 3):
					for dy in range(-2, 3):
						img.set_pixel(clampi(cx + dx, 0, sz - 1), clampi(cy + dy, 0, sz - 1), accent_col)
	elif style == "metallic":
		# Brushed metal + 4 paku/baut industri di sudut
		for y in range(6, sz - 6):
			var streak: float = sin(float(y) * 0.85) * 0.035
			var sc: Color = base_col.lightened(streak) if streak > 0.0 else base_col.darkened(-streak)
			for x in range(6, sz - 6):
				img.set_pixel(x, y, sc)
		var rivet_c: Color = base_col.darkened(0.36)
		var rivet_hi: Color = base_col.lightened(0.28)
		for rx in [16, sz - 17]:
			for ry in [16, sz - 17]:
				for dy in range(-4, 5):
					for dx in range(-4, 5):
						var d2: int = dx * dx + dy * dy
						if d2 <= 16:
							img.set_pixel(rx + dx, ry + dy, rivet_hi if (dx + dy < 0) else rivet_c)
	elif style == "marble":
		# Urat marmer lembut + bingkai emas tipis
		var vein_c: Color = base_col.darkened(0.11)
		for y in range(8, sz - 8):
			for x in range(8, sz - 8):
				var v: float = sin(float(x) * 0.09 + sin(float(y) * 0.06) * 2.4)
				if absf(v) < 0.14:
					var a: float = (0.14 - absf(v)) / 0.14 * 0.45
					img.set_pixel(x, y, _blend_px(img.get_pixel(x, y), vein_c, a))
		for i in range(11, sz - 11):
			img.set_pixel(i, 11, acc_soft)
			img.set_pixel(i, sz - 12, acc_soft)
			img.set_pixel(11, i, acc_soft)
			img.set_pixel(sz - 12, i, acc_soft)
	elif style == "stone":
		# Ubin batu pahat candi andesit dengan garis nat & relief sudut
		var mortar: Color = base_col.darkened(0.46)
		var chisel_hi: Color = base_col.lightened(0.18)
		var chisel_lo: Color = base_col.darkened(0.22)
		for y in range(sz):
			for x in range(sz):
				var h_val: int = (x * 73 + y * 151 + (x * y) * 17) % 100
				var grain: float = (float(h_val) - 50.0) * 0.0022
				var c_px: Color = Color(
					clampf(base_col.r + grain, 0.0, 1.0),
					clampf(base_col.g + grain, 0.0, 1.0),
					clampf(base_col.b + grain, 0.0, 1.0)
				)
				if x < 3 or y < 3 or x >= sz - 3 or y >= sz - 3:
					c_px = mortar
				elif x < 6 or y < 6:
					c_px = chisel_hi
				elif x >= sz - 6 or y >= sz - 6:
					c_px = chisel_lo
				elif (x == 12 or x == sz - 13) and y >= 12 and y <= sz - 13:
					c_px = accent_col.lerp(mortar, 0.45)
				elif (y == 12 or y == sz - 13) and x >= 12 and x <= sz - 13:
					c_px = accent_col.lerp(mortar, 0.45)
				elif y == sz / 2 and x > 6 and x < sz - 6:
					c_px = chisel_lo
				img.set_pixel(x, y, c_px)
	elif style == "wood":
		# Ubin papan kayu jati ukir Nusantara dengan serat halus & bingkai emas
		var groove: Color = base_col.darkened(0.42)
		var trim_w: Color = base_col.lerp(accent_col, 0.52)
		for y in range(sz):
			for x in range(sz):
				var wave: float = sin(float(y) * 0.32 + sin(float(x) * 0.08) * 1.4) * 0.05
				var c_px: Color = base_col.lightened(maxf(0.0, wave)).darkened(maxf(0.0, -wave))
				if x < 3 or y < 3 or x >= sz - 3 or y >= sz - 3:
					c_px = groove
				elif x == 6 or y == 6 or x == sz - 7 or y == sz - 7:
					c_px = trim_w
				elif (y == sz / 3 or y == (sz * 2) / 3) and x > 4 and x < sz - 4:
					c_px = groove
				else:
					var dx: int = absi(x - sz / 2)
					var dy: int = absi(y - sz / 2)
					if dx + dy == 14 or dx + dy == 15:
						c_px = trim_w
				img.set_pixel(x, y, c_px)
	elif style == "candy":
		# Ubin permen glossy bergaris diagonal + pinggiran frosting gula putih
		var frost: Color = Color(1.0, 0.97, 0.99)
		var stripe: Color = base_col.lerp(accent_col, 0.38)
		for y in range(sz):
			for x in range(sz):
				var band: int = ((x + y) / 14) % 2
				var c_px: Color = base_col if band == 0 else stripe
				if x < 5 or y < 5 or x >= sz - 5 or y >= sz - 5:
					c_px = frost.lerp(base_col, 0.22)
				elif x < 8 or y < 8:
					c_px = c_px.lightened(0.24)
				elif x >= sz - 8 or y >= sz - 8:
					c_px = c_px.darkened(0.14)
				img.set_pixel(x, y, c_px)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _create_tile_mat(style: String, base_col: Color, accent_col: Color, rough: float, metal: float, emit_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 1.0, 1.0)
	m.albedo_texture = _generate_tile_texture(style, base_col, accent_col)
	m.roughness = rough
	m.metallic = metal
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = base_col
		m.emission_energy_multiplier = emit_e
	return m

# ---------------------------------------------------------------- CANGKIR KOPI MINI (UNTUK PION FINISH & MEJA LOUNGE)
static func create_coffee_mug(accent_col: Color = Color(0.95, 0.93, 0.88)) -> Node3D:
	var mug := Node3D.new()
	mug.name = "CoffeeMug"

	var cup := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.095
	cm.bottom_radius = 0.082
	cm.height = 0.15
	cm.radial_segments = 12
	cup.mesh = cm
	cup.position = Vector3(0.0, 0.075, 0.0)
	cup.material_override = _mat(accent_col, 0.25, 0.08)
	mug.add_child(cup)

	var coffee := MeshInstance3D.new()
	var cfm := CylinderMesh.new()
	cfm.top_radius = 0.078
	cfm.bottom_radius = 0.078
	cfm.height = 0.02
	cfm.radial_segments = 10
	coffee.mesh = cfm
	coffee.position = Vector3(0.0, 0.142, 0.0)
	coffee.material_override = _mat(Color(0.20, 0.10, 0.04), 0.18, 0.05)
	mug.add_child(coffee)

	var handle := MeshInstance3D.new()
	var hm := TorusMesh.new()
	hm.inner_radius = 0.032
	hm.outer_radius = 0.052
	handle.mesh = hm
	handle.position = Vector3(0.095, 0.08, 0.0)
	handle.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	handle.material_override = _mat(accent_col, 0.25, 0.08)
	mug.add_child(handle)
	return mug

static func _build_lounge_chair(team_col: Color) -> Node3D:
	var ch := Node3D.new()
	var wood_m := _mat(Color(0.58, 0.40, 0.24), 0.54, 0.04)
	var cushion_m := _mat(team_col.lightened(0.10), 0.72, 0.02)

	# Dudukan kursi
	var seat := MeshInstance3D.new()
	var sbm := BoxMesh.new()
	sbm.size = Vector3(0.76, 0.14, 0.78)
	seat.mesh = sbm
	seat.position = Vector3(0.0, 0.22, 0.0)
	seat.material_override = wood_m
	ch.add_child(seat)

	var cush := MeshInstance3D.new()
	var cbm := BoxMesh.new()
	cbm.size = Vector3(0.68, 0.09, 0.70)
	cush.mesh = cbm
	cush.position = Vector3(0.0, 0.32, 0.0)
	cush.material_override = cushion_m
	ch.add_child(cush)

	# Sandaran belakang (di -Z lokal karena kursi menghadap +Z lokal)
	var back := MeshInstance3D.new()
	var bbm := BoxMesh.new()
	bbm.size = Vector3(0.74, 0.62, 0.12)
	back.mesh = bbm
	back.position = Vector3(0.0, 0.56, -0.34)
	back.rotation_degrees = Vector3(-12.0, 0.0, 0.0)
	back.material_override = wood_m
	ch.add_child(back)

	# 2 sandaran tangan kiri-kanan
	for sx in [-0.36, 0.36]:
		var arm := MeshInstance3D.new()
		var abm := BoxMesh.new()
		abm.size = Vector3(0.09, 0.26, 0.72)
		arm.mesh = abm
		arm.position = Vector3(sx, 0.36, -0.02)
		arm.material_override = wood_m
		ch.add_child(arm)

	# 4 kaki kursi
	for lx in [-0.30, 0.30]:
		for lz in [-0.30, 0.30]:
			var leg := MeshInstance3D.new()
			var lbm := BoxMesh.new()
			lbm.size = Vector3(0.08, 0.22, 0.08)
			leg.mesh = lbm
			leg.position = Vector3(lx, 0.11, lz)
			leg.material_override = wood_m
			ch.add_child(leg)
	return ch

static func _build_cafe_table(steam_puffs: Array, accent_col: Color) -> Node3D:
	var tb := Node3D.new()
	var wood_m := _mat(Color(0.42, 0.28, 0.16), 0.45, 0.08)
	var metal_m := _mat(Color(0.22, 0.25, 0.32), 0.32, 0.65)

	var top := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.34
	tm.bottom_radius = 0.32
	tm.height = 0.07
	tm.radial_segments = 14
	top.mesh = tm
	top.position = Vector3(0.0, 0.46, 0.0)
	top.material_override = wood_m
	tb.add_child(top)

	var leg := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 0.05
	lm.bottom_radius = 0.18
	lm.height = 0.44
	lm.radial_segments = 10
	leg.mesh = lm
	leg.position = Vector3(0.0, 0.22, 0.0)
	leg.material_override = metal_m
	tb.add_child(leg)

	var mug := create_coffee_mug(accent_col)
	mug.position = Vector3(0.04, 0.49, -0.04)
	tb.add_child(mug)

	# 2 gumpalan uap kopi transparan (dianimasikan naik pelan di _process)
	for si in range(2):
		var puff := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.055
		sm.height = 0.11
		puff.mesh = sm
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(0.96, 0.98, 1.0, 0.42)
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		puff.material_override = pmat
		puff.position = Vector3(0.04, 0.72 + float(si) * 0.16, -0.04)
		tb.add_child(puff)
		steam_puffs.append({
			"node": puff,
			"base_y": 0.68,
			"phase": float(steam_puffs.size()) * 1.15,
		})
	return tb

# ---------------------------------------------------------------- BENDERA MARKAS 3D MODULAR (BAWAAN + DLC + BATTLE PASS)
static func _generate_flag_texture(flag_def: Dictionary, team_col: Color) -> Texture2D:
	var src_tex: Texture2D = flag_def.get("texture", null) as Texture2D
	if src_tex != null:
		return src_tex
	var w: int = 192
	var h: int = 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var pattern: String = String(flag_def.get("pattern", "stripe")).strip_edges().to_lower()
	var base_c: Color = team_col if bool(flag_def.get("tint_with_team", true)) else _col(flag_def.get("base_color", "#1c2b4a"), team_col)
	var acc_c: Color = _col(flag_def.get("accent_color", "#ffffff"), Color(1.0, 1.0, 1.0))
	var dark_c: Color = base_c.darkened(0.32)
	img.fill(base_c)

	# Bingkai tepi bendera
	for b in range(6):
		var bc: Color = acc_c if b < 4 else dark_c
		for x in range(b, w - b):
			img.set_pixel(x, b, bc)
			img.set_pixel(x, h - 1 - b, bc)
		for y in range(b, h - b):
			img.set_pixel(b, y, bc)
			img.set_pixel(w - 1 - b, y, bc)

	if pattern == "cyber":
		# Latar gelap futuristik + garis diagonal neon & chevron warna tim
		var bg_dark: Color = Color(0.06, 0.11, 0.22)
		for y in range(6, h - 6):
			for x in range(6, w - 6):
				var d_val: int = (x + y) % 24
				img.set_pixel(x, y, base_c if d_val < 6 else bg_dark)
		for y in range(28, h - 28):
			var dy: int = absi(y - h / 2)
			var cx: int = w / 2 - dy + 18
			for dx in range(-8, 9):
				var px: int = clampi(cx + dx, 8, w - 9)
				img.set_pixel(px, y, acc_c)
	elif pattern == "crown":
		# Pita emas bawah + ikon mahkota di tengah
		for y in range(h - 24, h - 8):
			for x in range(8, w - 8):
				img.set_pixel(x, y, acc_c)
		for y in range(36, 92):
			for x in range(56, 136):
				var in_base: bool = (y >= 72)
				var in_l: bool = (x < 82 and (y - 36) >= (x - 56) * 2)
				var in_m: bool = (absi(x - 96) * 2 <= (y - 34))
				var in_r: bool = (x > 110 and (y - 36) >= (136 - x) * 2)
				if in_base or in_l or in_m or in_r:
					img.set_pixel(x, y, acc_c)
	elif pattern == "star":
		# Garis horizontal kembar + bintang besar di tengah
		for y in range(14, 22):
			for x in range(8, w - 8):
				img.set_pixel(x, y, acc_c)
		for y in range(h - 22, h - 14):
			for x in range(8, w - 8):
				img.set_pixel(x, y, acc_c)
		var cx_f: float = float(w) * 0.5
		var cy_f: float = float(h) * 0.5
		for y in range(26, h - 26):
			for x in range(56, w - 56):
				var dx: float = float(x) - cx_f
				var dy: float = float(y) - cy_f
				var ang: float = atan2(dy, dx) + PI * 0.5
				var rad: float = sqrt(dx * dx + dy * dy)
				var star_r: float = 20.0 + 14.0 * cos(ang * 5.0)
				if rad <= star_r:
					img.set_pixel(x, y, acc_c)
	else:
		# Klasik: pita putih diagonal bersih + emblem lingkaran tengah
		for y in range(6, h - 6):
			for x in range(6, w - 6):
				if absi(y - int(float(h) * 0.5)) < 11:
					img.set_pixel(x, y, acc_c)
		var cx2: float = float(w) * 0.5
		var cy2: float = float(h) * 0.5
		for y in range(34, h - 34):
			for x in range(66, w - 66):
				var d2: float = (float(x) - cx2) * (float(x) - cx2) + (float(y) - cy2) * (float(y) - cy2)
				if d2 <= 24.0 * 24.0:
					img.set_pixel(x, y, dark_c if d2 >= 18.0 * 18.0 else acc_c)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _build_yard_flag(team_col: Color, flag_def: Dictionary, yaw_rad: float) -> Dictionary:
	var holder := Node3D.new()
	holder.rotation.y = yaw_rad

	var pole_c: Color = _col(flag_def.get("pole_color", "#dce6f5"), Color(0.86, 0.90, 0.96))
	var emit_e: float = clampf(float(flag_def.get("emission_energy", 0.16)), 0.0, 0.65)

	# Dudukan pedestal tiang bendera
	var ped := MeshInstance3D.new()
	var ped_m := CylinderMesh.new()
	ped_m.top_radius = 0.16
	ped_m.bottom_radius = 0.24
	ped_m.height = 0.16
	ped_m.radial_segments = 12
	ped.mesh = ped_m
	ped.position = Vector3(0.0, 0.08, 0.0)
	ped.material_override = _mat(pole_c.darkened(0.25), 0.30, 0.55)
	holder.add_child(ped)

	# Tiang bendera
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.042
	pm.bottom_radius = 0.056
	pm.height = 2.05
	pm.radial_segments = 10
	pole.mesh = pm
	pole.position = Vector3(0.0, 1.08, 0.0)
	pole.material_override = _mat(pole_c, 0.22, 0.68, 0.12)
	holder.add_child(pole)

	# Bola puncak tiang
	var fin := MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.095
	fm.height = 0.19
	fin.mesh = fm
	fin.position = Vector3(0.0, 2.14, 0.0)
	fin.material_override = _mat(pole_c, 0.18, 0.78, 0.25)
	holder.add_child(fin)

	# Pivot kain bendera agar berkibar halus dari poros tiang
	var pivot := Node3D.new()
	pivot.position = Vector3(0.04, 1.72, 0.0)
	holder.add_child(pivot)

	var tex: Texture2D = _generate_flag_texture(flag_def, team_col)
	var cloth := MeshInstance3D.new()
	var cpm := BoxMesh.new()
	cpm.size = Vector3(0.96, 0.58, 0.045)
	cloth.mesh = cpm
	cloth.position = Vector3(0.48, 0.0, 0.0)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(1.0, 1.0, 1.0)
	cmat.albedo_texture = tex
	cmat.roughness = 0.34
	cmat.metallic = 0.06
	if emit_e > 0.0:
		cmat.emission_enabled = true
		cmat.emission_texture = tex
		cmat.emission = Color(1.0, 1.0, 1.0)
		cmat.emission_energy_multiplier = emit_e
	cloth.material_override = cmat
	pivot.add_child(cloth)

	return {"root": holder, "pivot": pivot}

# ---------------------------------------------------------------- PROPS TEMATIK 3D (STUPA, RUMAH ADAT, LOLLIPOP)
static func _build_stupa_3d(stone_col: Color, accent_col: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "Stupa3D"
	var stone_m := _mat(stone_col, 0.78, 0.08, 0.03)
	var dark_m := _mat(stone_col.darkened(0.24), 0.82, 0.08, 0.02)
	var gold_m := _mat(accent_col, 0.26, 0.72, 0.45)

	# Undakan bawah & teras teratai (2 tingkat kotak batu)
	var b1 := MeshInstance3D.new()
	var bm1 := BoxMesh.new()
	bm1.size = Vector3(1.65, 0.24, 1.65)
	b1.mesh = bm1
	b1.position = Vector3(0.0, 0.12, 0.0)
	b1.material_override = dark_m
	n.add_child(b1)

	var b2 := MeshInstance3D.new()
	var bm2 := BoxMesh.new()
	bm2.size = Vector3(1.32, 0.22, 1.32)
	b2.mesh = bm2
	b2.position = Vector3(0.0, 0.35, 0.0)
	b2.material_override = stone_m
	n.add_child(b2)

	# Alas bundar padma
	var padma := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.62
	pm.bottom_radius = 0.72
	pm.height = 0.18
	pm.radial_segments = 16
	padma.mesh = pm
	padma.position = Vector3(0.0, 0.55, 0.0)
	padma.material_override = dark_m
	n.add_child(padma)

	# Kubah lonceng (anda) stupa
	var bell := MeshInstance3D.new()
	var bell_m := CylinderMesh.new()
	bell_m.top_radius = 0.36
	bell_m.bottom_radius = 0.58
	bell_m.height = 0.58
	bell_m.radial_segments = 16
	bell.mesh = bell_m
	bell.position = Vector3(0.0, 0.92, 0.0)
	bell.material_override = stone_m
	n.add_child(bell)

	var dome := MeshInstance3D.new()
	var dm := SphereMesh.new()
	dm.radius = 0.38
	dm.height = 0.46
	dm.radial_segments = 16
	dome.mesh = dm
	dome.position = Vector3(0.0, 1.20, 0.0)
	dome.material_override = stone_m
	n.add_child(dome)

	# Cincin cahaya emas di leher stupa
	var ring := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.34
	rm.outer_radius = 0.44
	ring.mesh = rm
	ring.scale = Vector3(1.0, 0.45, 1.0)
	ring.position = Vector3(0.0, 1.24, 0.0)
	ring.material_override = gold_m
	n.add_child(ring)

	# Harmika (kotak kecil puncak) + Yasti (menara runcing)
	var harm := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.32, 0.20, 0.32)
	harm.mesh = hm
	harm.position = Vector3(0.0, 1.46, 0.0)
	harm.material_override = dark_m
	n.add_child(harm)

	var spire := MeshInstance3D.new()
	var spm := CylinderMesh.new()
	spm.top_radius = 0.04
	spm.bottom_radius = 0.14
	spm.height = 0.56
	spm.radial_segments = 12
	spire.mesh = spm
	spire.position = Vector3(0.0, 1.84, 0.0)
	spire.material_override = stone_m
	n.add_child(spire)

	var tip := MeshInstance3D.new()
	var tm := SphereMesh.new()
	tm.radius = 0.10
	tm.height = 0.20
	tip.mesh = tm
	tip.position = Vector3(0.0, 2.16, 0.0)
	tip.material_override = gold_m
	n.add_child(tip)

	n.scale = Vector3.ONE * scale_f
	return n

static func _build_rumah_adat_3d(wood_col: Color, roof_col: Color, accent_col: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "RumahAdat3D"
	var wood_m := _mat(wood_col, 0.62, 0.10, 0.04)
	var dark_w := _mat(wood_col.darkened(0.30), 0.68, 0.10, 0.02)
	var roof_m := _mat(roof_col, 0.56, 0.16, 0.05)
	var gold_m := _mat(accent_col, 0.25, 0.72, 0.55)
	var lantern_m := _mat(Color(1.0, 0.82, 0.38), 0.15, 0.10, 1.85)

	# Panggung pendopo panggung kayu
	var deck := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(1.56, 0.22, 1.36)
	deck.mesh = dm
	deck.position = Vector3(0.0, 0.11, 0.0)
	deck.material_override = dark_w
	n.add_child(deck)

	# 4 Tiang soko guru kayu jati
	var px_list: Array = [-0.54, 0.54, 0.54, -0.54]
	var pz_list: Array = [-0.46, -0.46, 0.46, 0.46]
	for i in range(4):
		var pil := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.08
		pm.bottom_radius = 0.10
		pm.height = 0.76
		pm.radial_segments = 10
		pil.mesh = pm
		pil.position = Vector3(float(px_list[i]), 0.60, float(pz_list[i]))
		pil.material_override = wood_m
		n.add_child(pil)

	# Dinding ukir dalam & lentera hangat
	var wall := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(0.86, 0.52, 0.72)
	wall.mesh = wm
	wall.position = Vector3(0.0, 0.48, 0.0)
	wall.material_override = wood_m
	n.add_child(wall)

	var lamp := MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.16
	lm.height = 0.24
	lamp.mesh = lm
	lamp.position = Vector3(0.0, 0.78, 0.0)
	lamp.material_override = lantern_m
	n.add_child(lamp)

	# Atap Joglo / Rumah Gadang bertingkat + gonjong melengkung ke atas
	var roof1 := MeshInstance3D.new()
	var r1m := CylinderMesh.new()
	r1m.top_radius = 0.58
	r1m.bottom_radius = 1.18
	r1m.height = 0.44
	r1m.radial_segments = 4
	roof1.mesh = r1m
	roof1.rotation_degrees.y = 45.0
	roof1.position = Vector3(0.0, 1.14, 0.0)
	roof1.material_override = roof_m
	n.add_child(roof1)

	var roof2 := MeshInstance3D.new()
	var r2m := CylinderMesh.new()
	r2m.top_radius = 0.06
	r2m.bottom_radius = 0.64
	r2m.height = 0.54
	r2m.radial_segments = 4
	roof2.mesh = r2m
	roof2.rotation_degrees.y = 45.0
	roof2.position = Vector3(0.0, 1.58, 0.0)
	roof2.material_override = roof_m
	n.add_child(roof2)

	# Dua ujung atap gonjong mencuat ke kiri & kanan
	for sgn in [-1.0, 1.0]:
		var horn := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = 0.02
		hm.bottom_radius = 0.22
		hm.height = 0.72
		hm.radial_segments = 6
		horn.mesh = hm
		horn.position = Vector3(float(sgn) * 0.78, 1.56, 0.0)
		horn.rotation_degrees.z = float(sgn) * -28.0
		horn.material_override = roof_m
		n.add_child(horn)

		var fin := MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = 0.07
		fm.height = 0.14
		fin.mesh = fm
		fin.position = Vector3(float(sgn) * 0.94, 1.88, 0.0)
		fin.material_override = gold_m
		n.add_child(fin)

	# Mahkota mustaka emas di puncak atap
	var top_fin := MeshInstance3D.new()
	var tfm := SphereMesh.new()
	tfm.radius = 0.11
	tfm.height = 0.22
	top_fin.mesh = tfm
	top_fin.position = Vector3(0.0, 1.92, 0.0)
	top_fin.material_override = gold_m
	n.add_child(top_fin)

	n.scale = Vector3.ONE * scale_f
	return n

static func _build_lollipop_3d(candy_col: Color, swirl_col: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "Lollipop3D"
	var stick_m := _mat(Color(0.96, 0.95, 0.98), 0.24, 0.05, 0.08)
	var candy_m := _mat(candy_col, 0.16, 0.12, 0.32)
	var swirl_m := _mat(swirl_col, 0.14, 0.14, 0.42)
	var frost_m := _mat(Color(1.0, 0.96, 0.99), 0.18, 0.08, 0.24)

	# Stik permen putih
	var stick := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.09
	sm.bottom_radius = 0.09
	sm.height = 1.05
	sm.radial_segments = 12
	stick.mesh = sm
	stick.position = Vector3(0.0, 0.52, 0.0)
	stick.material_override = stick_m
	n.add_child(stick)

	# Pita kerah manis di pangkal permen
	var collar := MeshInstance3D.new()
	var cm := TorusMesh.new()
	cm.inner_radius = 0.09
	cm.outer_radius = 0.20
	collar.mesh = cm
	collar.position = Vector3(0.0, 0.94, 0.0)
	collar.material_override = swirl_m
	n.add_child(collar)

	# Cakram permen lolipop bundar glossy
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.66
	dm.bottom_radius = 0.66
	dm.height = 0.24
	dm.radial_segments = 24
	disc.mesh = dm
	disc.rotation_degrees.x = 90.0
	disc.position = Vector3(0.0, 1.56, 0.0)
	disc.material_override = candy_m
	n.add_child(disc)

	# Cincin ulir permen luar & dalam di kedua sisi
	var outer_r := MeshInstance3D.new()
	var orm := TorusMesh.new()
	orm.inner_radius = 0.58
	orm.outer_radius = 0.72
	outer_r.mesh = orm
	outer_r.rotation_degrees.x = 90.0
	outer_r.position = Vector3(0.0, 1.56, 0.0)
	outer_r.material_override = frost_m
	n.add_child(outer_r)

	for side in [-1.0, 1.0]:
		var r1 := MeshInstance3D.new()
		var rm1 := TorusMesh.new()
		rm1.inner_radius = 0.34
		rm1.outer_radius = 0.46
		r1.mesh = rm1
		r1.rotation_degrees.x = 90.0
		r1.position = Vector3(0.0, 1.56, float(side) * 0.11)
		r1.material_override = swirl_m
		n.add_child(r1)

		var r2 := MeshInstance3D.new()
		var rm2 := TorusMesh.new()
		rm2.inner_radius = 0.12
		rm2.outer_radius = 0.22
		r2.mesh = rm2
		r2.rotation_degrees.x = 90.0
		r2.position = Vector3(0.0, 1.56, float(side) * 0.12)
		r2.material_override = frost_m
		n.add_child(r2)

	n.scale = Vector3.ONE * scale_f
	return n

static func build_scene(parent: Node3D, board_def: Dictionary, team_flag_defs: Dictionary = {}) -> Dictionary:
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
	var tile_h: float = float(brd_d.get("tile_height", 0.24))
	var glow_e: float = float(brd_d.get("glow_intensity", 1.2))
	var tile_style: String = String(brd_d.get("tile_style", "futuristic")).strip_edges().to_lower()
	var yard_elev: float = clampf(float(brd_d.get("yard_elevation", 0.42)), 0.0, 0.85)
	var center_style: String = String(brd_d.get("center_style", "blackhole")).strip_edges().to_lower()
	var yard_deco: String = String(brd_d.get("yard_deco", "")).strip_edges().to_lower()
	var home_step_rise: float = clampf(float(brd_d.get("home_step_rise", 0.05)), 0.02, 0.30)
	var lounge_enabled: bool = bool(brd_d.get("lounge_enabled", true))

	# 1. Environment (Soft Filmic + Sky IBL + Aesthetic Lifted-Shadow LUT + 360° Studio Lighting)
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = _col(env_d.get("sky_top", "#3a86e8"), Color(0.23, 0.53, 0.91))
	sky_mat.sky_horizon_color = _col(env_d.get("sky_horizon", "#9ad6ff"), Color(0.60, 0.84, 1.0))
	sky_mat.ground_bottom_color = _col(env_d.get("ground_bottom", "#4f6d9e"), Color(0.31, 0.43, 0.62))
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color.lerp(sky_mat.ground_bottom_color, 0.35)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# Gunakan Sky IBL untuk ambient & refleksi agar material metalik (kepala pion, trim) memantulkan langit lembut, bukan hitam
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = _col(env_d.get("ambient_color", "#c8dff8"), Color(0.78, 0.87, 0.97))
	env.ambient_light_sky_contribution = 0.62
	env.ambient_light_energy = clampf(float(env_d.get("ambient_energy", 0.58)), 0.44, 0.78)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.02
	env.tonemap_white = 6.5 # roll-off highlight creamy: petak putih, dadu & warna tim tetap lembut & harmonis
	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_strength = 0.85
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.35
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.01
	env.adjustment_contrast = clampf(float(env_d.get("contrast", 1.02)), 0.95, 1.08)
	env.adjustment_saturation = clampf(float(env_d.get("saturation", 0.98)), 0.88, 1.08)
	var lut_tex: Texture2D = _build_cinematic_lut(env_d)
	if lut_tex != null:
		env.adjustment_color_correction = lut_tex
	# Matikan fog di papan agar warna tajam & tidak berkabut pucat
	env.fog_enabled = false

	# Soft Daylight Studio 3-Point Lighting: matahari hangat + sky bounce sejuk + orbit fill lembut
	var sun := DirectionalLight3D.new()
	sun.light_color = _col(env_d.get("sun_color", "#fff4de"), Color(1.0, 0.96, 0.87))
	sun.light_energy = clampf(float(env_d.get("sun_energy", 0.82)), 0.60, 1.05)
	sun.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.28
	sun.shadow_blur = 2.2
	root.add_child(sun)

	var fill_l := DirectionalLight3D.new()
	fill_l.light_color = _col(env_d.get("fill_color", "#b8dcff"), trim_col.lightened(0.38))
	fill_l.light_energy = 0.34
	fill_l.rotation_degrees = Vector3(-32.0, -146.0, 0.0)
	fill_l.shadow_enabled = false
	root.add_child(fill_l)

	# Lampu isian mengikuti orbit kamera 360° — selalu menerangi sisi yang menghadap pemain (dinding markas & wajah pion)
	var cam_fill := DirectionalLight3D.new()
	cam_fill.name = "CameraOrbitFill"
	cam_fill.light_color = Color(1.0, 0.98, 0.95)
	cam_fill.light_energy = 0.32
	cam_fill.rotation_degrees = Vector3(-26.0, 0.0, 0.0)
	cam_fill.shadow_enabled = false
	root.add_child(cam_fill)

	# 2. Rangka Panggung Papan Futuristik
	var board_span: float = 15.0 * TILE_STEP + 1.4
	var base_mi := MeshInstance3D.new()
	var base_bm := BoxMesh.new()
	base_bm.size = Vector3(board_span, 0.9, board_span)
	base_mi.mesh = base_bm
	base_mi.position = Vector3(0.0, -0.46, 0.0)
	base_mi.material_override = _mat(frame_col, 0.38, 0.42)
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

	# 3. 52 Petak Jalur Keliling Bertekstur Modular
	var tile_rough: float = 0.38 if tile_style == "metallic" else (0.34 if tile_style == "marble" else 0.54)
	var tile_metal: float = 0.42 if tile_style == "metallic" else (0.14 if tile_style == "marble" else 0.06)
	var tile_m_a := _create_tile_mat(tile_style, tile_col, trim_col, tile_rough, tile_metal)
	var tile_m_b := _create_tile_mat(tile_style, tile_alt, trim_col, tile_rough + 0.04, tile_metal)
	var star_m := _mat(star_col, 0.24, 0.58, 0.32)
	var arrow_m := _mat(Color(1.0, 1.0, 1.0), 0.22, 0.15, 0.55)
	var track_tiles: Dictionary = {}

	for idx in range(TRACK_GRID.size()):
		var cell: Vector2i = TRACK_GRID[idx]
		var tmi := MeshInstance3D.new()
		var tbm := BoxMesh.new()
		tbm.size = Vector3(TILE_STEP * 0.88, tile_h, TILE_STEP * 0.88)
		tmi.mesh = tbm
		tmi.position = grid_to_world(cell, tile_h * 0.5)
		var start_team: int = START_TRACK_INDEX.find(idx)
		if start_team >= 0:
			tmi.material_override = _create_tile_mat(tile_style, team_cols[start_team] as Color, Color(1.0, 1.0, 1.0), 0.36, 0.12, 0.08)
		else:
			tmi.material_override = tile_m_a if (idx % 2 == 0) else tile_m_b
		root.add_child(tmi)
		track_tiles[idx] = tmi

		# Panah 3D penunjuk arah di petak START tiap tim
		if start_team >= 0:
			var next_cell: Vector2i = TRACK_GRID[(idx + 1) % TRACK_GRID.size()]
			var dir_v := Vector2(float(next_cell.x - cell.x), float(next_cell.y - cell.y))
			var arr := MeshInstance3D.new()
			var acm := PrismMesh.new()
			acm.size = Vector3(0.36, 0.44, 0.06)
			arr.mesh = acm
			arr.position = grid_to_world(cell, tile_h + 0.035)
			arr.rotation = Vector3(PI * 0.5, atan2(dir_v.x, dir_v.y), 0.0)
			arr.material_override = arrow_m
			root.add_child(arr)

		# Penanda Bintang Aman 3D + bingkai neon lembut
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

	# 4. 4x5 Petak Jalur Pulang Menanjak Bertahap Menuju Tengah
	var home_tiles: Dictionary = {}
	for ti in range(4):
		var lane: Array = HOME_LANES[ti] as Array
		var lmat := _create_tile_mat(tile_style, team_cols[ti] as Color, crown_col, 0.34, 0.14, 0.10)
		var l_nodes: Array = []
		for step_i in range(lane.size()):
			var cell: Vector2i = lane[step_i]
			var rise: float = float(step_i + 1) * home_step_rise
			var h_cur: float = tile_h + 0.03 + rise
			var lmi := MeshInstance3D.new()
			var lbm := BoxMesh.new()
			lbm.size = Vector3(TILE_STEP * 0.88, h_cur, TILE_STEP * 0.88)
			lmi.mesh = lbm
			lmi.position = grid_to_world(cell, h_cur * 0.5)
			lmi.material_override = lmat
			root.add_child(lmi)
			l_nodes.append(lmi)
		home_tiles[ti] = l_nodes

	# 5. 4 Markas Yard Tim Bertingkat (+yard_elev) + Tangga Kecil + Bendera Kustom Tiap Markas
	var yard_flags: Array = []
	var yard_neons: Dictionary = {}
	var flag_corners: Array = [
		[Vector2(-2.52, -2.52), deg_to_rad(-35.0)],
		[Vector2(2.52, -2.52), deg_to_rad(-145.0)],
		[Vector2(2.52, 2.52), deg_to_rad(145.0)],
		[Vector2(-2.52, 2.52), deg_to_rad(35.0)],
	]
	for ti in range(4):
		var orig: Vector2i = YARD_ORIGINS[ti]
		var tc: Color = team_cols[ti] as Color
		var center_cell := Vector2(float(orig.x) + 2.5, float(orig.y) + 2.5)
		var yard_h: float = tile_h + yard_elev + 0.08
		var y_pos := Vector3((center_cell.x - BOARD_ORIGIN_OFFSET) * TILE_STEP, yard_h * 0.5, (center_cell.y - BOARD_ORIGIN_OFFSET) * TILE_STEP)
		var ymi := MeshInstance3D.new()
		var ybm := BoxMesh.new()
		ybm.size = Vector3(TILE_STEP * 5.82, yard_h, TILE_STEP * 5.82)
		ymi.mesh = ybm
		ymi.position = y_pos
		ymi.material_override = _create_tile_mat(tile_style, tc, tc.lightened(0.32), 0.36, 0.12)
		root.add_child(ymi)

		# Bingkai putih bersih di puncak podium markas (menyala neon saat giliran tim)
		var rim_mat := _mat(Color(0.95, 0.97, 1.0), 0.24, 0.05, 0.08)
		var rim_mi := MeshInstance3D.new()
		var rim_bm := BoxMesh.new()
		rim_bm.size = Vector3(TILE_STEP * 4.92, 0.05, TILE_STEP * 4.92)
		rim_mi.mesh = rim_bm
		rim_mi.position = Vector3(y_pos.x, yard_h + 0.015, y_pos.z)
		rim_mi.material_override = rim_mat
		root.add_child(rim_mi)

		# Panel dalam podium glossy-satin (berpendar neon lembut saat giliran tim)
		var floor_mat := _mat(tc.darkened(0.06), 0.26, 0.06, 0.04)
		var imi := MeshInstance3D.new()
		var ibm := BoxMesh.new()
		ibm.size = Vector3(TILE_STEP * 4.56, 0.06, TILE_STEP * 4.56)
		imi.mesh = ibm
		imi.position = Vector3(y_pos.x, yard_h + 0.025, y_pos.z)
		imi.material_override = floor_mat
		root.add_child(imi)
		yard_neons[ti] = {"rim_mat": rim_mat, "floor_mat": floor_mat, "color": tc}

		# 4 soket pion cekung di puncak podium
		for scell in (YARD_SLOTS[ti] as Array):
			var smi := MeshInstance3D.new()
			var scm := CylinderMesh.new()
			scm.top_radius = 0.44
			scm.bottom_radius = 0.48
			scm.height = 0.07
			scm.radial_segments = 18
			smi.mesh = scm
			smi.position = grid_to_world(scell, yard_h + 0.04)
			smi.material_override = _mat(tc.darkened(0.42), 0.50, 0.14, 0.0)
			root.add_child(smi)

		# Tangga 3 anak tangga turun dari podium markas menuju petak START
		if yard_elev > 0.08:
			var st_cell: Vector2i = TRACK_GRID[int(START_TRACK_INDEX[ti])]
			var st_w: Vector3 = grid_to_world(st_cell, 0.0)
			var step_dir: Vector3 = Vector3.ZERO
			match ti:
				0: step_dir = Vector3(0.0, 0.0, -1.0)
				1: step_dir = Vector3(1.0, 0.0, 0.0)
				2: step_dir = Vector3(0.0, 0.0, 1.0)
				3: step_dir = Vector3(-1.0, 0.0, 0.0)
			var stair_mat := _mat(tc.lightened(0.18), 0.38, 0.14)
			for si in range(3):
				var frac: float = float(si + 1) / 3.0
				var sh: float = tile_h + yard_elev * frac
				var smi2 := MeshInstance3D.new()
				var sbm2 := BoxMesh.new()
				if absf(step_dir.z) > 0.5:
					sbm2.size = Vector3(TILE_STEP * 0.78, sh, 0.22)
				else:
					sbm2.size = Vector3(0.22, sh, TILE_STEP * 0.78)
				smi2.mesh = sbm2
				var off_d: float = 0.42 + float(si) * 0.18
				smi2.position = Vector3(st_w.x + step_dir.x * off_d, sh * 0.5, st_w.z + step_dir.z * off_d)
				smi2.material_override = stair_mat
				root.add_child(smi2)

		# Bendera kustom di sudut luar podium masing-masing markas (DLC / Battle Pass)
		var fc_info: Array = flag_corners[ti] as Array
		var fc_off: Vector2 = fc_info[0] as Vector2
		var fc_yaw: float = float(fc_info[1])
		var f_def: Dictionary = team_flag_defs.get(ti, {}) as Dictionary
		var f_built: Dictionary = _build_yard_flag(tc, f_def, fc_yaw)
		var f_root: Node3D = f_built["root"] as Node3D
		f_root.name = "YardFlag_%d" % ti
		f_root.position = Vector3(y_pos.x + fc_off.x, yard_h, y_pos.z + fc_off.y)
		root.add_child(f_root)
		yard_flags.append({"pivot": f_built["pivot"], "phase": float(ti) * 1.45})

		# Dekorasi sudut markas tematik (stupa kecil, rumah adat mini, atau lolipop mini)
		if yard_deco != "":
			for ci_d in range(4):
				if ci_d == ti:
					continue
				var dc_off: Vector2 = (flag_corners[ci_d] as Array)[0] as Vector2
				var deco_node: Node3D = null
				if yard_deco == "stupa":
					deco_node = _build_stupa_3d(tile_alt.lerp(tc, 0.16), crown_col, 0.34)
				elif yard_deco == "rumah_adat":
					deco_node = _build_rumah_adat_3d(frame_col.lightened(0.18), tc.darkened(0.28), crown_col, 0.32)
				elif yard_deco == "lollipop":
					deco_node = _build_lollipop_3d(tc, crown_col, 0.42)
					deco_node.rotation_degrees.y = float(ci_d) * 45.0
				if deco_node != null:
					deco_node.position = Vector3(y_pos.x + dc_off.x * 0.95, yard_h, y_pos.z + dc_off.y * 0.95)
					root.add_child(deco_node)

	# 6. Panggung Tengah Bertingkat + Ornamen Tengah (Blackhole / Stupa / Rumah Adat / Lollipop / Mahkota)
	var center_h: float = tile_h + maxf(0.30, home_step_rise * 5.0 + 0.14)
	var cmi := MeshInstance3D.new()
	var cbm := BoxMesh.new()
	cbm.size = Vector3(TILE_STEP * 2.95, center_h, TILE_STEP * 2.95)
	cmi.mesh = cbm
	cmi.position = Vector3(0.0, center_h * 0.5, 0.0)
	cmi.material_override = _create_tile_mat(tile_style, center_col, trim_col, 0.42 if tile_style == "stone" or tile_style == "wood" else 0.28, 0.14 if tile_style == "stone" or tile_style == "wood" else 0.44, 0.14)
	root.add_child(cmi)

	# Undakan batu/teras tambahan jika jalur pulang menanjak tinggi (seperti Candi)
	if home_step_rise >= 0.12:
		var step_base := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(TILE_STEP * 3.35, center_h * 0.56, TILE_STEP * 3.35)
		step_base.mesh = sbm
		step_base.position = Vector3(0.0, center_h * 0.28, 0.0)
		step_base.material_override = _create_tile_mat(tile_style, center_col.darkened(0.18), trim_col, 0.52, 0.12, 0.06)
		root.add_child(step_base)

	var crown_node: Node3D = null
	var blackhole_info: Dictionary = {}

	if center_style == "stupa":
		var stupa_big := _build_stupa_3d(center_col.lightened(0.24), crown_col, 1.08)
		stupa_big.name = "CenterStupa"
		stupa_big.position = Vector3(0.0, center_h, 0.0)
		root.add_child(stupa_big)
	elif center_style == "rumah_adat":
		var rumah_big := _build_rumah_adat_3d(center_col.lightened(0.16), frame_col.lightened(0.08), crown_col, 1.08)
		rumah_big.name = "CenterRumahAdat"
		rumah_big.position = Vector3(0.0, center_h, 0.0)
		root.add_child(rumah_big)
	elif center_style == "lollipop":
		crown_node = _build_lollipop_3d(trim_col, crown_col, 1.12)
		crown_node.name = "CenterLollipop"
		crown_node.position = Vector3(0.0, center_h + 0.06, 0.0)
		root.add_child(crown_node)
	elif center_style == "blackhole":
		var bh_root := Node3D.new()
		bh_root.name = "CenterBlackhole"
		bh_root.position = Vector3(0.0, center_h + 0.08, 0.0)
		root.add_child(bh_root)

		# Inti lubang hitam pekat
		var core := MeshInstance3D.new()
		var core_m := SphereMesh.new()
		core_m.radius = 0.54
		core_m.height = 0.34
		core.mesh = core_m
		var core_mat := StandardMaterial3D.new()
		core_mat.albedo_color = Color(0.01, 0.01, 0.04)
		core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		core.material_override = core_mat
		bh_root.add_child(core)

		# Cincin akresi dalam (berputar searah jarum jam)
		var ring_in := MeshInstance3D.new()
		var rim_in := TorusMesh.new()
		rim_in.inner_radius = 0.58
		rim_in.outer_radius = 0.84
		ring_in.mesh = rim_in
		ring_in.scale = Vector3(1.0, 0.28, 1.0)
		ring_in.material_override = _mat(trim_col, 0.15, 0.2, 2.2)
		bh_root.add_child(ring_in)

		# Cincin energi luar miring (berputar berlawanan arah)
		var ring_out := MeshInstance3D.new()
		var rim_out := TorusMesh.new()
		rim_out.inner_radius = 0.92
		rim_out.outer_radius = 1.08
		ring_out.mesh = rim_out
		ring_out.scale = Vector3(1.0, 0.32, 1.0)
		ring_out.rotation_degrees = Vector3(14.0, 0.0, -10.0)
		ring_out.material_override = _mat(crown_col, 0.15, 0.3, 1.9)
		bh_root.add_child(ring_out)

		# 6 partikel energi mengorbit portal
		var motes_holder := Node3D.new()
		bh_root.add_child(motes_holder)
		var mote_mat := _mat(trim_col.lightened(0.35), 0.1, 0.1, 2.4)
		for mi in range(6):
			var ang: float = TAU * float(mi) / 6.0
			var mote := MeshInstance3D.new()
			var mm := SphereMesh.new()
			mm.radius = 0.08
			mm.height = 0.16
			mote.mesh = mm
			mote.position = Vector3(cos(ang) * 0.98, 0.14 + float(mi % 2) * 0.16, sin(ang) * 0.98)
			mote.material_override = mote_mat
			motes_holder.add_child(mote)

		blackhole_info = {
			"root": bh_root,
			"ring_in": ring_in,
			"ring_out": ring_out,
			"motes": motes_holder,
		}
	else:
		crown_node = Node3D.new()
		crown_node.name = "CenterCrown"
		crown_node.position = Vector3(0.0, center_h + 0.38, 0.0)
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

	# 7. Area "Ngopi Santai" (Chill Cafe Lounge) di Sisi Luar 4 Markas untuk Pion Finish
	var steam_puffs: Array = []
	if lounge_enabled:
		var deck_col: Color = frame_col.darkened(0.14)
		var deck_mat := _mat(deck_col, 0.32, 0.50)
		var lounge_defs: Array = [
			{"ti": 0, "cx": -9.95, "cz": -4.725, "tx": -9.25, "t_zs": [-6.08, -3.38]},
			{"ti": 1, "cx": 9.95, "cz": -4.725, "tx": 9.25, "t_zs": [-6.08, -3.38]},
			{"ti": 2, "cx": 9.95, "cz": 4.725, "tx": 9.25, "t_zs": [3.38, 6.08]},
			{"ti": 3, "cx": -9.95, "cz": 4.725, "tx": -9.25, "t_zs": [3.38, 6.08]},
		]
		for ld in lounge_defs:
			var lti: int = int(ld["ti"])
			var ltc: Color = team_cols[lti] as Color
			var lcx: float = float(ld["cx"])
			var lcz: float = float(ld["cz"])

			# Balkon teras kafe menempel rapi di rangka papan
			var deck := MeshInstance3D.new()
			var dbm := BoxMesh.new()
			dbm.size = Vector3(2.85, 0.42, 6.20)
			deck.mesh = dbm
			deck.position = Vector3(lcx, -0.21, lcz)
			deck.material_override = deck_mat
			root.add_child(deck)

			var ltrim := MeshInstance3D.new()
			var ltbm := BoxMesh.new()
			ltbm.size = Vector3(2.92, 0.08, 6.26)
			ltrim.mesh = ltbm
			ltrim.position = Vector3(lcx, -0.02, lcz)
			ltrim.material_override = _mat(ltc, 0.25, 0.15, 0.85)
			root.add_child(ltrim)

			# 4 kursi santai menghadap papan
			var seat_yaw: float = lounge_seat_yaw(lti)
			for pi in range(4):
				var spos: Vector3 = lounge_seat_pos(lti, pi, tile_h)
				var chair := _build_lounge_chair(ltc)
				chair.position = Vector3(spos.x, 0.0, spos.z)
				chair.rotation.y = seat_yaw
				root.add_child(chair)

			# 2 meja kafe bundar + cangkir kopi + uap hangat
			for tz in (ld["t_zs"] as Array):
				var tbl := _build_cafe_table(steam_puffs, ltc.lightened(0.55))
				tbl.position = Vector3(float(ld["tx"]), 0.0, float(tz))
				root.add_child(tbl)

	# 8. Props 3D Modular dari JSON (hanya dasar island & ring agar bersih saat orbit 360°)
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
		"blackhole": blackhole_info,
		"yard_flags": yard_flags,
		"yard_neons": yard_neons,
		"cam_fill_light": cam_fill,
		"track_tiles": track_tiles,
		"home_tiles": home_tiles,
		"steam_puffs": steam_puffs,
		"tile_height": tile_h,
		"yard_elevation": yard_elev,
		"home_step_rise": home_step_rise,
		"center_style": center_style,
		"lounge_enabled": lounge_enabled,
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
	# Hapus tiang/banner/kristal di luar arena agar tetap bersih saat kamera diputar 360°
	if not ["island", "ring", "block", "cylinder", "cone", "sphere"].has(ptype):
		return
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
	elif ptype == "block":
		var mi := MeshInstance3D.new()
		var bkm := BoxMesh.new()
		bkm.size = scl
		mi.mesh = bkm
		mi.material_override = _mat(col, 0.45, 0.25)
		holder.add_child(mi)
	elif ptype == "cylinder" or ptype == "cone":
		var mi := MeshInstance3D.new()
		var cym := CylinderMesh.new()
		cym.top_radius = 0.02 if ptype == "cone" else scl.x * 0.5
		cym.bottom_radius = scl.x * 0.5
		cym.height = scl.y
		cym.radial_segments = 28
		mi.mesh = cym
		mi.material_override = _mat(col, 0.45, 0.25)
		holder.add_child(mi)
	elif ptype == "sphere":
		var mi := MeshInstance3D.new()
		var spm := SphereMesh.new()
		spm.radius = 0.5
		spm.height = 1.0
		mi.mesh = spm
		mi.scale = scl
		mi.material_override = _mat(col, 0.35, 0.3)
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
				var mname: String = m.resource_name
				if mname.contains("TeamColor"):
					var d1 := StandardMaterial3D.new()
					d1.albedo_color = tcol
					d1.roughness = 0.22
					d1.metallic = 0.04
					d1.emission_enabled = true
					d1.emission = tcol
					d1.emission_energy_multiplier = 0.26
					d1.rim_enabled = true
					d1.rim = 0.45
					d1.rim_tint = 0.25
					mi.set_surface_override_material(s, d1)
				elif mname.contains("Plate"):
					var d2 := StandardMaterial3D.new()
					d2.albedo_color = pcol
					d2.roughness = 0.26
					d2.metallic = 0.06
					d2.emission_enabled = true
					d2.emission = pcol
					d2.emission_energy_multiplier = 0.16
					mi.set_surface_override_material(s, d2)
				elif mname.contains("Copper"):
					# Turunkan metallic tembaga di GL Compatibility agar wajah/kepala Buddy cerah & tidak gelap/coklat kusam
					var is_dark_c: bool = mname.contains("Dark")
					var c_col: Color = Color(0.76, 0.46, 0.24) if is_dark_c else Color(0.98, 0.66, 0.36)
					var dc := StandardMaterial3D.new()
					dc.albedo_color = c_col
					dc.roughness = 0.26
					dc.metallic = 0.12
					dc.emission_enabled = true
					dc.emission = c_col
					dc.emission_energy_multiplier = 0.12
					dc.rim_enabled = true
					dc.rim = 0.38
					dc.rim_tint = 0.20
					mi.set_surface_override_material(s, dc)
				elif mname.contains("Glow"):
					var d3 := StandardMaterial3D.new()
					d3.albedo_color = gcol
					d3.emission_enabled = true
					d3.emission = gcol
					d3.emission_energy_multiplier = 1.45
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
		# Angkat warna pion ber-luminance rendah (terutama biru) jadi Royal/Sky Blue cerah, bukan biru dongker gelap
		var pawn_tcol: Color = team_col.lightened(0.28) if team_col.get_luminance() < 0.30 else team_col.lightened(0.10)
		var pawn_pcol: Color = pawn_tcol.darkened(0.06)
		var pawn_gcol: Color = pawn_tcol.lightened(0.45)
		_apply_buddy_team_mats(buddy_inst, pawn_tcol, pawn_pcol, pawn_gcol)
		if not cosmetics_loadout.is_empty():
			# Warna kulit (finish) SAMA untuk semua pion & semua tim; hanya topi kosmetik yang tetap dipakai
			var head_n: Node3D = buddy_inst.find_child("Head", true, false) as Node3D
			var ld_pawn: Dictionary = BuddyCosmetics.sanitize_loadout(cosmetics_loadout)
			if head_n != null:
				BuddyCosmetics.apply_hat(head_n, String(ld_pawn["hat"]))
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
		# Pakai Color(0,0,0) + EMISSION_OP_ADD agar hanya emission_texture yang memancar (tidak memutihkan seluruh kubus di GLES3/Mobile)
		cmat.emission = Color(0.0, 0.0, 0.0)
		cmat.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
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
