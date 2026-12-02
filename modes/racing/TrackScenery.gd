extends Node3D
# TrackScenery.gd — membuat sirkuit balap terasa hidup (hanya visual, tidak mengubah fisika trek):
#  * tribun penonton yang melompat-lompat di garis start + bendera berkibar
#  * lampu jalan menyala, papan sponsor "THE CUP TIP", pagar pembatas merah-putih di sisi luar tikungan
#  * bukit/gunung jauh, awan melayang, blimp "THE CUP TIP" berputar di atas sirkuit
#  * dekor khas tiap tema: palem (island), kaktus & batu (canyon), kontainer & cerobong berasap (factory),
#    pinus bersalju & kristal es (arctic)
#  * partikel atmosfer yang mengikuti kamera: kelopak, debu, bara api, salju
# Dipasang oleh RaceTrack.build_track().

const HALF_W: float = 8.4

var pts: PackedVector3Array = PackedVector3Array()
var tans: PackedVector3Array = PackedVector3Array()
var rgts: PackedVector3Array = PackedVector3Array()
var theme: String = "island"
var ground_col: Color = Color(0.24, 0.58, 0.28)
var col_a: Color = Color(0.16, 0.52, 0.22)
var col_b: Color = Color(0.46, 0.34, 0.22)
var accent: Color = Color(0.92, 0.20, 0.20)

var _rng := RandomNumberGenerator.new()
var _t: float = 0.0
var _crowd_mmi: MultiMeshInstance3D = null
var _crowd_base: Array = []        # {pos(local), phase}
var _crowd_root: Array = []        # Node3D tribun per sisi (untuk transform lokal)
var _flags: Array = []
var _clouds_mm: MultiMeshInstance3D = null
var _clouds: Array = []            # {pos, speed, scale}
var _blimp: Node3D = null
var _blimp_ang: float = 0.0
var _ambient: CPUParticles3D = null
var _placed_props: Array = []        # posisi XZ prop/pohon yang sudah ditaruh agar tidak dempetan
var wds: PackedFloat32Array = PackedFloat32Array()   # setengah lebar jalan per sampel (S0: sadar 3D)
var kinds: PackedStringArray = PackedStringArray()   # jenis seksi per sampel: "", bridge, tunnel, ...
var ground_h: float = 0.0                            # tinggi tanah dasar (dekor jauh berpijak di sini)
var step_m: float = 3.5                              # jarak rata-rata antar-sampel (meter)

# ------------------------------------------------------------------ util
func _mat(col: Color, rough: float = 0.8, emit: float = 0.0, vcol: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit
	m.vertex_color_use_as_albedo = vcol
	return m

func _cyl(top: float, bottom: float, h: float, seg: int = 7) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c

func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

func _sph(r: float, h: float, seg: int = 8, rings: int = 5) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = h
	s.radial_segments = seg
	s.rings = rings
	return s

func _xf(pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> Transform3D:
	var b := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
	return Transform3D(b.scaled(scl), pos)

func _mm(mesh: Mesh, mat: Material, xforms: Array, colors: Array = []) -> MultiMeshInstance3D:
	if xforms.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		if not colors.is_empty():
			mm.set_instance_color(i, colors[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

# setengah lebar jalan di sampel i (trek lama tanpa data lebar -> HALF_W)
func _hw(i: int) -> float:
	if wds.size() > 0:
		return wds[posmod(i, wds.size())]
	return HALF_W

# true jika sampel i (atau tetangga dekat) berada di jembatan/terowongan -> dekor dilewati agar tak menembus dek/atap
func _blocked(i: int) -> bool:
	var n: int = kinds.size()
	if n == 0:
		return false
	for d in range(-3, 4):
		var k: String = kinds[posmod(i + d, n)]
		if k == "bridge" or k == "tunnel":
			return true
	return false

# jarak dalam meter -> jumlah sampel (trek panjang & pendek punya spasi sampel berbeda)
func _m2s(meters: float) -> int:
	return maxi(1, int(round(meters / maxf(step_m, 0.5))))

# titik acak di sisi trek, jauh dari jalan & menjaga jarak antar pohon/prop; hasil: Array of Transform3D
func _scatter(n: int, dmin: float, dmax: float, smin: float = 0.85, smax: float = 1.4, min_gap: float = 6.8) -> Array:
	var out: Array = []
	var tries: int = 0
	var gap_sq: float = min_gap * min_gap
	while out.size() < n and tries < n * 24:
		tries += 1
		var i: int = _rng.randi() % pts.size()
		if _blocked(i):
			continue
		var side: float = -1.0 if _rng.randf() < 0.5 else 1.0
		var d: float = _hw(i) + _rng.randf_range(dmin, dmax)
		var cand: Vector3 = pts[i] + rgts[i] * (side * d)
		var ok: bool = true
		for j in range(0, pts.size(), 4):
			var dx: float = cand.x - pts[j].x
			var dz: float = cand.z - pts[j].z
			var lim: float = _hw(j) + dmin - 1.5
			if dx * dx + dz * dz < lim * lim:   # jarak mendatar (tinggi jalan diabaikan)
				ok = false
				break
		if not ok:
			continue
		for prev_p in _placed_props:
			var pv: Vector2 = prev_p
			var pdx: float = cand.x - pv.x
			var pdz: float = cand.z - pv.y
			if pdx * pdx + pdz * pdz < gap_sq:
				ok = false
				break
		if not ok:
			continue
		_placed_props.append(Vector2(cand.x, cand.z))
		var sc: float = _rng.randf_range(smin, smax)
		var bs := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc, sc))
		out.append(Transform3D(bs, Vector3(cand.x, ground_h, cand.z)))
	return out

# tiap part = {mesh, mat, xf (lokal terhadap pangkal), colors (opsional)}
func _spawn_props(bases: Array, parts: Array) -> void:
	for part in parts:
		var pd: Dictionary = part
		var local_xf: Transform3D = pd["xf"]
		var palette: Array = pd.get("colors", [])
		var xfs: Array = []
		var cols: Array = []
		for b in bases:
			var bx: Transform3D = b
			xfs.append(bx * local_xf)
			if not palette.is_empty():
				cols.append(palette[_rng.randi() % palette.size()])
		_mm(pd["mesh"], pd["mat"], xfs, cols)

func _make_particles(amount: int, life: float, col: Color, size: float, grav: Vector3, vmin: float, vmax: float, extents: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.gravity = grav
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	var m := _sph(size, size * 2.0, 6, 3)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.albedo_color = col
	m.material = pm
	p.mesh = m
	return p

# ------------------------------------------------------------------ setup
func setup(p: PackedVector3Array, t: PackedVector3Array, r: PackedVector3Array, theme_id: String, ground: Color, a: Color, b: Color, acc: Color, w: PackedFloat32Array = PackedFloat32Array(), k: PackedStringArray = PackedStringArray(), gy: float = 0.0) -> void:
	pts = p
	wds = w
	kinds = k
	ground_h = gy
	var tot: float = 0.0
	for q in range(pts.size()):
		tot += pts[q].distance_to(pts[(q + 1) % pts.size()])
	step_m = tot / float(maxi(1, pts.size()))
	tans = t
	rgts = r
	theme = theme_id if ["island", "canyon", "factory", "arctic"].has(theme_id) else "island"
	ground_col = ground
	col_a = a
	col_b = b
	accent = acc
	_rng.seed = hash(theme_id) + 4242
	_build_hills()
	_build_clouds()
	_build_blimp()
	_build_grandstands()
	_build_flags()
	_build_lamps()
	_build_sponsor_boards()
	_build_barriers()
	match theme:
		"island":
			_props_island()
		"canyon":
			_props_canyon()
		"factory":
			_props_factory()
		"arctic":
			_props_arctic()
	_build_ambient()

# ------------------------------------------------------------------ latar jauh
func _build_hills() -> void:
	var mesh: Mesh = _sph(1.0, 2.0, 10, 6)
	var base_col: Color = ground_col.darkened(0.25)
	if theme == "canyon":
		mesh = _cyl(0.85, 1.1, 2.0, 8)
		base_col = Color(0.74, 0.42, 0.24)
	elif theme == "factory":
		mesh = _cyl(0.9, 1.0, 2.0, 10)
		base_col = Color(0.34, 0.40, 0.50)
	elif theme == "arctic":
		mesh = _cyl(0.04, 1.0, 2.0, 8)
		base_col = Color(0.88, 0.94, 1.0)
	# Hitung pusat & radius terluar lintasan agar bukit latar belakang TIDAK PERNAH menimpa jalan!
	var ctr := Vector2.ZERO
	var max_r: float = 160.0
	if pts.size() > 0:
		for p in pts:
			ctr += Vector2(p.x, p.z)
		ctr /= float(pts.size())
		for p in pts:
			max_r = maxf(max_r, Vector2(p.x - ctr.x, p.z - ctr.y).length())
	var xfs: Array = []
	var cols: Array = []
	var n: int = 28
	for i in range(n):
		var a: float = TAU * float(i) / float(n) + _rng.randf() * 0.14
		var sx: float = _rng.randf_range(34.0, 62.0)
		var sy: float = _rng.randf_range(14.0, 38.0)
		if theme == "factory":
			sy = _rng.randf_range(10.0, 26.0)
		var r: float = max_r + sx + _rng.randf_range(48.0, 108.0)
		var hx: float = ctr.x + cos(a) * r
		var hz: float = ctr.y + sin(a) * r
		# Verifikasi jarak aman ke setiap titik lintasan (>= sx + 36m)
		var min_clear: float = sx + 36.0
		var min_c2: float = min_clear * min_clear
		var clear_ok: bool = true
		for k in range(0, pts.size(), 2):
			var dx: float = hx - pts[k].x
			var dz: float = hz - pts[k].z
			if dx * dx + dz * dz < min_c2:
				clear_ok = false
				break
		if not clear_ok:
			continue
		xfs.append(Transform3D(Basis(Vector3.UP, a).scaled(Vector3(sx, sy, sx)), Vector3(hx, ground_h - 1.5, hz)))
		cols.append(base_col.lerp(Color(1, 1, 1), _rng.randf() * 0.18))
	if not xfs.is_empty():
		_mm(mesh, _mat(Color(1, 1, 1), 0.95, 0.0, true), xfs, cols)

func _build_clouds() -> void:
	var xfs: Array = []
	for i in range(14):
		var a: float = _rng.randf() * TAU
		var r: float = _rng.randf_range(60.0, 240.0)
		var c: Dictionary = {
			"pos": Vector3(cos(a) * r, _rng.randf_range(52.0, 82.0), sin(a) * r),
			"speed": _rng.randf_range(1.2, 3.2),
			"scale": _rng.randf_range(0.8, 1.6),
		}
		_clouds.append(c)
		for k in range(3):
			xfs.append(Transform3D.IDENTITY)
	var cm: Color = Color(1.0, 1.0, 1.0) if theme != "factory" else Color(0.72, 0.76, 0.82)
	_clouds_mm = _mm(_sph(6.0, 7.0, 8, 4), _mat(cm, 1.0, 0.25), xfs)
	_update_clouds(0.0)

func _update_clouds(delta: float) -> void:
	if _clouds_mm == null:
		return
	var mm: MultiMesh = _clouds_mm.multimesh
	var idx: int = 0
	for c in _clouds:
		var cd: Dictionary = c
		var cp: Vector3 = cd["pos"]
		cp.x += float(cd["speed"]) * delta
		if cp.x > 300.0:
			cp.x = -300.0
		cd["pos"] = cp
		var s: float = float(cd["scale"])
		var offs: Array = [Vector3(0, 0, 0), Vector3(5.5 * s, -0.8, 1.5), Vector3(-5.0 * s, -0.5, -1.0)]
		for k in range(3):
			var o: Vector3 = offs[k]
			var ks: float = s * (1.0 if k == 0 else 0.72)
			mm.set_instance_transform(idx, Transform3D(Basis().scaled(Vector3(ks * 1.5, ks * 0.7, ks)), cp + o))
			idx += 1

func _build_blimp() -> void:
	_blimp = Node3D.new()
	add_child(_blimp)
	var body := MeshInstance3D.new()
	body.mesh = _sph(1.0, 2.0, 14, 8)
	body.scale = Vector3(11.0, 3.8, 3.8)
	body.material_override = _mat(Color(0.98, 0.78, 0.14), 0.4, 0.25)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blimp.add_child(body)
	var fin_mat: StandardMaterial3D = _mat(Color(0.14, 0.18, 0.30), 0.6)
	for ang in [0.0, 90.0, 180.0, 270.0]:
		var fin := MeshInstance3D.new()
		fin.mesh = _box(Vector3(3.2, 0.2, 2.6))
		fin.position = Vector3(-9.6, 0.0, 0.0)
		fin.rotation_degrees = Vector3(float(ang), 0.0, 0.0)
		fin.material_override = fin_mat
		_blimp.add_child(fin)
	var gond := MeshInstance3D.new()
	gond.mesh = _box(Vector3(3.4, 1.3, 1.4))
	gond.position = Vector3(1.0, -4.1, 0.0)
	gond.material_override = fin_mat
	_blimp.add_child(gond)
	for side in [-1.0, 1.0]:
		var lbl := Label3D.new()
		lbl.text = "THE CUP TIP"
		lbl.font_size = 120
		lbl.outline_size = 16
		lbl.modulate = Color(0.10, 0.14, 0.30)
		lbl.outline_modulate = Color(1, 1, 1)
		lbl.pixel_size = 0.012
		lbl.position = Vector3(0.0, 0.2, 3.9 * float(side))
		lbl.rotation_degrees = Vector3(0.0, 0.0 if side > 0.0 else 180.0, 0.0)
		_blimp.add_child(lbl)
	_blimp.position = Vector3(150.0, 66.0, 0.0)

# ------------------------------------------------------------------ garis start: tribun, penonton, bendera
func _build_grandstands() -> void:
	var tier_mat: StandardMaterial3D = _mat(Color(0.20, 0.26, 0.38), 0.8)
	var roof_mat: StandardMaterial3D = _mat(accent.lightened(0.1), 0.5, 0.2)
	var crowd_mesh := CapsuleMesh.new()
	crowd_mesh.radius = 0.34
	crowd_mesh.height = 1.15
	crowd_mesh.radial_segments = 6
	crowd_mesh.rings = 2
	var palette: Array = [
		Color(0.22, 0.86, 1.0), Color(1.0, 0.78, 0.16), Color(0.96, 0.28, 0.36),
		Color(0.22, 0.90, 0.48), Color(0.76, 0.36, 1.0), Color(0.98, 0.98, 1.0),
	]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = crowd_mesh
	var total: int = 2 * 3 * 16
	mm.instance_count = total
	_crowd_base.clear()
	_crowd_root.clear()
	var p0: Vector3 = pts[0]
	var t0: Vector3 = tans[0]
	var hw0: float = _hw(0)
	var idx: int = 0
	for side in [-1.0, 1.0]:
		var root := Node3D.new()
		root.position = p0
		root.rotation.y = atan2(t0.x, t0.z)
		add_child(root)
		_crowd_root.append(root)
		for tier in range(3):
			var tx: float = float(side) * (hw0 + 9.0 + float(tier) * 2.4)
			var th: float = 1.6 + float(tier) * 1.5
			var blk := MeshInstance3D.new()
			blk.mesh = _box(Vector3(2.4, th, 38.0))
			blk.position = Vector3(tx, th * 0.5, 0.0)
			blk.material_override = tier_mat
			root.add_child(blk)
			for k in range(16):
				var lz: float = -17.0 + float(k) * 2.27
				var lp := Vector3(tx, th + 0.6, lz)
				_crowd_base.append({"pos": lp, "phase": _rng.randf() * TAU, "side": side})
				mm.set_instance_color(idx, palette[(k + tier * 2) % palette.size()])
				idx += 1
		# atap tribun
		var roof := MeshInstance3D.new()
		roof.mesh = _box(Vector3(9.5, 0.35, 38.0))
		roof.position = Vector3(float(side) * (hw0 + 12.6), 7.4, 0.0)
		roof.material_override = roof_mat
		root.add_child(roof)
		for pz in [-17.0, 17.0]:
			var post := MeshInstance3D.new()
			post.mesh = _box(Vector3(0.4, 7.4, 0.4))
			post.position = Vector3(float(side) * (hw0 + 16.8), 3.7, float(pz))
			post.material_override = tier_mat
			root.add_child(post)
	_crowd_mmi = MultiMeshInstance3D.new()
	_crowd_mmi.multimesh = mm
	_crowd_mmi.material_override = _mat(Color(1, 1, 1), 0.6, 0.0, true)
	_crowd_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# penonton dihitung dalam ruang dunia tiap frame (lihat _update_crowd) => pasang di root scene
	add_child(_crowd_mmi)
	_update_crowd()

func _update_crowd() -> void:
	if _crowd_mmi == null or _crowd_base.is_empty():
		return
	var mm: MultiMesh = _crowd_mmi.multimesh
	var p0: Vector3 = pts[0]
	var yaw: float = atan2(tans[0].x, tans[0].z)
	var bs := Basis(Vector3.UP, yaw)
	for i in range(_crowd_base.size()):
		var ce: Dictionary = _crowd_base[i]
		var lp: Vector3 = ce["pos"]
		var bounce: float = absf(sin(_t * 4.2 + float(ce["phase"]))) * 0.45
		var wp: Vector3 = p0 + bs * (lp + Vector3(0.0, bounce, 0.0))
		mm.set_instance_transform(i, Transform3D(bs, wp))

func _build_flags() -> void:
	var pole_mat: StandardMaterial3D = _mat(Color(0.86, 0.88, 0.92), 0.4)
	var palette: Array = [accent, Color(1.0, 0.82, 0.18), Color(0.20, 0.86, 1.0), Color(0.96, 0.96, 1.0)]
	var n: int = pts.size()
	var k: int = 0
	for off_m in [-28.0, -19.0, -9.5, 9.5, 19.0, 28.0]:
		var off: int = _m2s(absf(off_m)) * (1 if off_m > 0.0 else -1)
		var i: int = posmod(off, n)
		if _blocked(i):
			continue
		for side in [-1.0, 1.0]:
			var base: Vector3 = pts[i] + rgts[i] * (float(side) * (_hw(i) + 2.2))
			var pole := MeshInstance3D.new()
			pole.mesh = _cyl(0.07, 0.09, 6.4, 6)
			pole.position = Vector3(base.x, base.y + 3.2, base.z)
			pole.material_override = pole_mat
			add_child(pole)
			var piv := Node3D.new()
			piv.position = Vector3(base.x, base.y + 6.0, base.z)
			piv.rotation.y = atan2(tans[i].x, tans[i].z)
			add_child(piv)
			var flag := MeshInstance3D.new()
			flag.mesh = _box(Vector3(0.05, 0.95, 1.9))
			flag.position = Vector3(0.0, 0.0, 0.95)
			flag.material_override = _mat(palette[k % palette.size()], 0.6, 0.3)
			piv.add_child(flag)
			_flags.append({"node": piv, "phase": float(k) * 0.9, "yaw": piv.rotation.y})
			k += 1

# ------------------------------------------------------------------ lampu, papan sponsor, pagar
func _build_lamps() -> void:
	var post_xf: Array = []
	var head_xf: Array = []
	var n: int = pts.size()
	var side: float = 1.0
	for i in range(_m2s(25.0), n, _m2s(37.0)):
		if _blocked(i):
			continue
		var base: Vector3 = pts[i] + rgts[i] * (side * (_hw(i) + 4.2))
		var yaw: float = atan2(tans[i].x, tans[i].z)
		post_xf.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(base.x, base.y + 3.4, base.z)))
		# lengan lampu menjorok ke jalan
		var inward: Vector3 = -rgts[i] * side
		head_xf.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(base.x + inward.x * 1.4, base.y + 6.9, base.z + inward.z * 1.4)))
		side = -side
	_mm(_cyl(0.13, 0.2, 6.8, 6), _mat(Color(0.30, 0.34, 0.42), 0.5), post_xf)
	_mm(_box(Vector3(1.5, 0.16, 0.6)), _mat(Color(1.0, 0.96, 0.82), 0.4, 2.2), head_xf)

func _build_sponsor_boards() -> void:
	var board_mat: StandardMaterial3D = _mat(Color(0.08, 0.12, 0.26), 0.5, 0.15)
	var n: int = pts.size()
	var side: float = -1.0
	var texts: Array = ["THE CUP TIP", "SPOT WELDING GP", "COPPER POWER", "THE CUP TIP"]
	var k: int = 0
	for i in range(_m2s(56.0), n, _m2s(87.0)):
		if _blocked(i):
			continue
		var base: Vector3 = pts[i] + rgts[i] * (side * (_hw(i) + 7.5))
		var yaw: float = atan2(tans[i].x, tans[i].z)
		var root := Node3D.new()
		root.position = Vector3(base.x, base.y, base.z)
		root.rotation.y = yaw
		add_child(root)
		for px in [-2.8, 2.8]:
			var leg := MeshInstance3D.new()
			leg.mesh = _box(Vector3(0.22, 2.6, 0.22))
			leg.position = Vector3(float(px), 1.3, 0.0)
			leg.material_override = _mat(Color(0.3, 0.34, 0.42), 0.5)
			root.add_child(leg)
		var bd := MeshInstance3D.new()
		bd.mesh = _box(Vector3(7.0, 2.2, 0.22))
		bd.position = Vector3(0.0, 3.0, 0.0)
		bd.material_override = board_mat
		root.add_child(bd)
		var trim := MeshInstance3D.new()
		trim.mesh = _box(Vector3(7.2, 0.14, 0.26))
		trim.position = Vector3(0.0, 4.15, 0.0)
		trim.material_override = _mat(Color(1.0, 0.78, 0.14), 0.4, 1.4)
		root.add_child(trim)
		var fb_lbls: Array = []
		var ad_faces: Array = []
		for zf in [0.14, -0.14]:
			var lbl := Label3D.new()
			lbl.text = String(texts[k % texts.size()])
			lbl.font_size = 70
			lbl.outline_size = 10
			lbl.modulate = Color(1.0, 0.80, 0.16)
			lbl.position = Vector3(0.0, 3.0, float(zf))
			lbl.rotation_degrees = Vector3(0.0, 0.0 if zf > 0.0 else 180.0, 0.0)
			root.add_child(lbl)
			fb_lbls.append(lbl)
			var face := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(6.75, 1.98)
			face.mesh = qm
			face.position = Vector3(0.0, 3.0, 0.125 if zf > 0.0 else -0.125)
			face.rotation_degrees = Vector3(0.0, 0.0 if zf > 0.0 else 180.0, 0.0)
			face.visible = false
			root.add_child(face)
			ad_faces.append(face)
		var sa: Node = get_node_or_null("/root/SponsorAds")
		if sa != null and sa.has_method("apply_to_billboard") and ad_faces.size() >= 2:
			sa.apply_to_billboard(ad_faces[0], "billboard", fb_lbls, [ad_faces[1]])
		side = -side
		k += 1

func _build_barriers() -> void:
	# Pagar pembatas penuh kiri & kanan ala lintasan Tamiya di sepanjang sirkuit (kecuali di dalam terowongan)
	var n: int = pts.size()
	var xfs: Array = []
	var cols: Array = []
	for i in range(n):
		if i < kinds.size() and kinds[i] == "tunnel":
			continue
		var nxt: int = (i + 1) % n
		var seg_vec: Vector3 = pts[nxt] - pts[i]
		var seg_len: float = maxf(1.2, seg_vec.length() + 0.35)
		var mid_p: Vector3 = (pts[i] + pts[nxt]) * 0.5
		var yaw: float = atan2(seg_vec.x, seg_vec.z)
		var pitch: float = -atan2(seg_vec.y, maxf(0.01, Vector2(seg_vec.x, seg_vec.z).length()))
		var rot_b: Basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
		var wall_off: float = _hw(i) + 1.85
		for side in [-1.0, 1.0]:
			var base: Vector3 = mid_p + rgts[i] * (side * wall_off)
			xfs.append(Transform3D(rot_b * Basis.from_scale(Vector3(0.42, 1.15, seg_len)), Vector3(base.x, base.y + 0.58, base.z)))
			cols.append(Color(0.96, 0.96, 0.98) if (i / 2) % 2 == 0 else accent)
	if not xfs.is_empty():
		_mm(_box(Vector3(1.0, 1.0, 1.0)), _mat(Color(1, 1, 1), 0.45, 0.0, true), xfs, cols)

# ------------------------------------------------------------------ dekor per tema
func _props_island() -> void:
	var trunk_mat: StandardMaterial3D = _mat(Color(0.52, 0.36, 0.22), 0.9)
	var leaf_mat: StandardMaterial3D = _mat(Color(0.14, 0.60, 0.24), 0.8)
	var parts: Array = [{"mesh": _cyl(0.2, 0.34, 5.2, 6), "mat": trunk_mat, "xf": _xf(Vector3(0, 2.6, 0), Vector3(0, 0, 5))}]
	for k in range(6):
		var a: float = TAU * float(k) / 6.0
		var dir := Vector3(sin(a), 0.0, cos(a))
		var lb := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.42)
		parts.append({"mesh": _box(Vector3(0.5, 0.07, 3.1)), "mat": leaf_mat, "xf": Transform3D(lb, Vector3(0, 5.3, 0) + dir * 1.35)})
	_spawn_props(_scatter(34, 6.0, 24.0, 0.9, 1.5), parts)
	# semak berbunga
	var bush: Array = [
		{"mesh": _sph(0.9, 1.5, 7, 4), "mat": _mat(Color(0.18, 0.56, 0.24), 0.9), "xf": _xf(Vector3(0, 0.6, 0))},
		{"mesh": _sph(0.22, 0.44, 5, 3), "mat": _mat(Color(1, 1, 1), 0.7, 0.6, true), "xf": _xf(Vector3(0.5, 1.15, 0.3)),
			"colors": [Color(1.0, 0.4, 0.6), Color(1.0, 0.85, 0.2), Color(1.0, 1.0, 1.0)]},
		{"mesh": _sph(0.22, 0.44, 5, 3), "mat": _mat(Color(1, 1, 1), 0.7, 0.6, true), "xf": _xf(Vector3(-0.45, 1.0, -0.35)),
			"colors": [Color(1.0, 0.4, 0.6), Color(1.0, 0.85, 0.2), Color(1.0, 1.0, 1.0)]},
	]
	_spawn_props(_scatter(40, 5.0, 16.0, 0.8, 1.5), bush)
	# payung pantai warna-warni
	var umb: Array = [
		{"mesh": _cyl(0.05, 0.05, 2.4, 5), "mat": _mat(Color(0.9, 0.9, 0.92), 0.5), "xf": _xf(Vector3(0, 1.2, 0))},
		{"mesh": _cyl(0.05, 1.5, 0.7, 8), "mat": _mat(Color(1, 1, 1), 0.7, 0.0, true), "xf": _xf(Vector3(0, 2.5, 0)),
			"colors": [Color(0.96, 0.28, 0.36), Color(1.0, 0.78, 0.16), Color(0.22, 0.86, 1.0), Color(0.98, 0.98, 1.0)]},
	]
	_spawn_props(_scatter(14, 5.5, 12.0, 0.9, 1.2), umb)

func _props_canyon() -> void:
	var spire: Array = [{"mesh": _cyl(0.3, 1.5, 8.0, 7), "mat": _mat(Color(0.70, 0.42, 0.26), 0.95), "xf": _xf(Vector3(0, 4.0, 0), Vector3(0, 0, 3))}]
	_spawn_props(_scatter(22, 9.0, 30.0, 1.0, 2.4), spire)
	var mesa: Array = [{"mesh": _cyl(3.8, 4.6, 3.6, 9), "mat": _mat(Color(0.80, 0.50, 0.30), 0.95), "xf": _xf(Vector3(0, 1.8, 0))},
		{"mesh": _cyl(3.0, 3.2, 0.5, 9), "mat": _mat(Color(0.88, 0.64, 0.42), 0.95), "xf": _xf(Vector3(0, 3.8, 0))}]
	_spawn_props(_scatter(10, 18.0, 44.0, 1.0, 1.8), mesa)
	var cactus_mat: StandardMaterial3D = _mat(Color(0.20, 0.56, 0.30), 0.85)
	var cactus: Array = [
		{"mesh": _cyl(0.34, 0.38, 3.4, 7), "mat": cactus_mat, "xf": _xf(Vector3(0, 1.7, 0))},
		{"mesh": _cyl(0.2, 0.22, 1.3, 6), "mat": cactus_mat, "xf": _xf(Vector3(-0.75, 1.9, 0), Vector3(0, 0, 90))},
		{"mesh": _cyl(0.2, 0.22, 1.2, 6), "mat": cactus_mat, "xf": _xf(Vector3(-1.35, 2.5, 0))},
		{"mesh": _cyl(0.2, 0.22, 1.1, 6), "mat": cactus_mat, "xf": _xf(Vector3(0.75, 1.5, 0), Vector3(0, 0, 90))},
		{"mesh": _cyl(0.2, 0.22, 1.0, 6), "mat": cactus_mat, "xf": _xf(Vector3(1.3, 2.0, 0))},
	]
	_spawn_props(_scatter(30, 5.0, 20.0, 0.8, 1.4), cactus)

func _props_factory() -> void:
	var colors: Array = [Color(0.20, 0.82, 1.0), Color(1.0, 0.78, 0.16), Color(0.94, 0.30, 0.30), Color(0.30, 0.50, 0.96)]
	var cont: Array = [
		{"mesh": _box(Vector3(5.6, 2.5, 2.3)), "mat": _mat(Color(1, 1, 1), 0.6, 0.0, true), "xf": _xf(Vector3(0, 1.25, 0)), "colors": colors},
		{"mesh": _box(Vector3(5.6, 2.5, 2.3)), "mat": _mat(Color(1, 1, 1), 0.6, 0.0, true), "xf": _xf(Vector3(0.3, 3.75, 0.2), Vector3(0, 8, 0)), "colors": colors},
	]
	_spawn_props(_scatter(16, 9.0, 26.0, 0.9, 1.3), cont)
	var chim_bases: Array = _scatter(5, 22.0, 46.0, 1.0, 1.4)
	var chim: Array = [
		{"mesh": _cyl(0.9, 1.4, 16.0, 10), "mat": _mat(Color(0.34, 0.38, 0.46), 0.6), "xf": _xf(Vector3(0, 8.0, 0))},
		{"mesh": _cyl(1.0, 1.04, 1.4, 10), "mat": _mat(Color(0.92, 0.26, 0.24), 0.6), "xf": _xf(Vector3(0, 13.0, 0))},
	]
	_spawn_props(chim_bases, chim)
	for cb in chim_bases:
		var bx: Transform3D = cb
		var sm := _make_particles(26, 5.0, Color(0.62, 0.64, 0.70, 0.55), 0.9, Vector3(0.6, 0.8, 0.0), 1.4, 2.6, Vector3(0.4, 0.2, 0.4))
		sm.position = bx.origin + Vector3(0.0, bx.basis.get_scale().y * 16.3, 0.0)
		sm.direction = Vector3(0, 1, 0)
		sm.spread = 14.0
		add_child(sm)
	var pylon_mat: StandardMaterial3D = _mat(Color(0.26, 0.30, 0.40), 0.5)
	var pylon: Array = [
		{"mesh": _box(Vector3(0.36, 9.0, 0.36)), "mat": pylon_mat, "xf": _xf(Vector3(0, 4.5, 0))},
		{"mesh": _box(Vector3(1.0, 0.6, 1.0)), "mat": _mat(accent, 0.3, 2.4), "xf": _xf(Vector3(0, 9.2, 0))},
	]
	_spawn_props(_scatter(22, 5.0, 12.0, 0.9, 1.2), pylon)

func _props_arctic() -> void:
	var pine_mat: StandardMaterial3D = _mat(Color(0.14, 0.40, 0.30), 0.9)
	var snow_mat: StandardMaterial3D = _mat(Color(0.96, 0.98, 1.0), 0.9)
	var pine: Array = [
		{"mesh": _cyl(0.2, 0.3, 1.6, 6), "mat": _mat(Color(0.42, 0.30, 0.20), 0.9), "xf": _xf(Vector3(0, 0.8, 0))},
		{"mesh": _cyl(0.0, 2.2, 3.0, 8), "mat": pine_mat, "xf": _xf(Vector3(0, 2.8, 0))},
		{"mesh": _cyl(0.0, 1.7, 2.6, 8), "mat": pine_mat, "xf": _xf(Vector3(0, 4.7, 0))},
		{"mesh": _cyl(0.0, 1.2, 2.2, 8), "mat": pine_mat, "xf": _xf(Vector3(0, 6.4, 0))},
		{"mesh": _cyl(0.0, 0.75, 1.1, 8), "mat": snow_mat, "xf": _xf(Vector3(0, 7.4, 0))},
	]
	_spawn_props(_scatter(40, 6.0, 26.0, 0.9, 1.6), pine)
	var ice_mat := StandardMaterial3D.new()
	ice_mat.albedo_color = Color(0.5, 0.86, 1.0, 0.8)
	ice_mat.emission_enabled = true
	ice_mat.emission = Color(0.3, 0.8, 1.0)
	ice_mat.emission_energy_multiplier = 0.9
	ice_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var ice: Array = [
		{"mesh": _box(Vector3(0.8, 3.4, 0.8)), "mat": ice_mat, "xf": _xf(Vector3(0, 1.6, 0), Vector3(0, 45, 10))},
		{"mesh": _box(Vector3(0.6, 2.4, 0.6)), "mat": ice_mat, "xf": _xf(Vector3(0.9, 1.1, 0.4), Vector3(8, 20, -16))},
		{"mesh": _box(Vector3(0.5, 2.0, 0.5)), "mat": ice_mat, "xf": _xf(Vector3(-0.8, 0.9, -0.3), Vector3(-12, 70, 14))},
	]
	_spawn_props(_scatter(18, 6.0, 20.0, 1.0, 1.8), ice)
	var mound: Array = [{"mesh": _sph(1.0, 2.0, 8, 4), "mat": snow_mat, "xf": _xf(Vector3(0, 0, 0), Vector3.ZERO, Vector3(2.4, 0.9, 2.4))}]
	_spawn_props(_scatter(22, 5.0, 22.0, 0.8, 1.6), mound)

# ------------------------------------------------------------------ atmosfer
func _build_ambient() -> void:
	match theme:
		"island":
			_ambient = _make_particles(90, 7.0, Color(1.0, 0.82, 0.90), 0.10, Vector3(0.6, -0.5, 0.2), 0.3, 1.2, Vector3(60, 12, 60))
		"canyon":
			_ambient = _make_particles(110, 6.0, Color(0.88, 0.70, 0.48), 0.09, Vector3(1.4, 0.0, 0.4), 0.4, 1.6, Vector3(60, 10, 60))
		"factory":
			_ambient = _make_particles(90, 5.0, Color(1.0, 0.56, 0.16), 0.07, Vector3(0.0, 1.2, 0.0), 0.5, 1.8, Vector3(60, 8, 60))
		"arctic":
			_ambient = _make_particles(200, 6.0, Color(1.0, 1.0, 1.0), 0.09, Vector3(0.5, -2.6, 0.2), 0.2, 0.8, Vector3(60, 14, 60))
	if _ambient != null:
		add_child(_ambient)

# ------------------------------------------------------------------ tiap frame
func _process(delta: float) -> void:
	_t += delta
	_update_crowd()
	_update_clouds(delta)
	for f in _flags:
		var fd: Dictionary = f
		var nd: Node3D = fd["node"]
		nd.rotation.y = float(fd["yaw"]) + sin(_t * 3.2 + float(fd["phase"])) * 0.32
	if _blimp != null:
		_blimp_ang += delta * 0.045
		var bp := Vector3(cos(_blimp_ang) * 150.0, 66.0 + sin(_t * 0.4) * 1.5, sin(_blimp_ang) * 150.0)
		_blimp.position = bp
		_blimp.rotation.y = -_blimp_ang - PI * 0.5
	if _ambient != null:
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			_ambient.global_position = cam.global_position + Vector3(0.0, 8.0, 0.0)
