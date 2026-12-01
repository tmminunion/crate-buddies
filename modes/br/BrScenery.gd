extends RefCounted
# BrScenery.gd — dekorasi pulau Battle Royale (dibangun sekali saat match dimulai).
#   - POI: desa, pos jaga, reruntuhan, peternakan  (bangunan bervariasi, jadi cover)
#   - landmark: menara radio di puncak bukit tertinggi
#   - vegetasi: pohon bulat/pinus/birch/mati, semak, rumput, bunga (MultiMesh = hemat draw call di HP)
#   - batu: boulder, kerikil, menara batu
# build() mengembalikan daftar rintangan [{pos: Vector2, r: float}] untuk tabrakan & cover AI BrMode.

const MapLoader = preload("res://scripts/MapLoader.gd")

const OBS_CELL: float = 24.0

var host: Node3D = null
var terrain = null
var rng := RandomNumberGenerator.new()
var obstacles: Array = []
var ground_col: Color = Color(0.2, 0.68, 0.26)

var _pal: Dictionary = {}
var _grid: Dictionary = {}
var _mat_vc: StandardMaterial3D = null
var _mat_glow: StandardMaterial3D = null
var _mat_beacon: StandardMaterial3D = null
var _mat_wood: StandardMaterial3D = null
var _mat_stone: StandardMaterial3D = null
var _mat_door: StandardMaterial3D = null
var _mat_glass: StandardMaterial3D = null
var _mat_metal: StandardMaterial3D = null
var _mat_sand: StandardMaterial3D = null
var _mat_hay: StandardMaterial3D = null
var _mat_barn: StandardMaterial3D = null
var _wall_mats: Array = []
var _roof_mats: Array = []
var _cont_mats: Array = []

func build(host_node: Node3D, terr, d: Dictionary, pal: Dictionary, map_id: String) -> Array:
	host = host_node
	terrain = terr
	_pal = pal
	rng.seed = hash(map_id) + 4100
	ground_col = MapLoader.color(d["menu"]["ground"])
	obstacles.clear()
	_grid.clear()
	_make_materials()
	_build_pois()
	_build_landmarks()
	_build_trees()
	_build_rocks()
	_build_ground_cover()
	return obstacles

# ------------------------------------------------------------------ util
func _m(col: Color, rough: float = 0.85, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func _make_materials() -> void:
	_mat_vc = StandardMaterial3D.new()
	_mat_vc.vertex_color_use_as_albedo = true
	_mat_vc.vertex_color_is_srgb = true
	_mat_vc.roughness = 0.9
	_mat_glow = _m(Color(1.0, 0.92, 0.6), 0.4)
	_mat_glow.emission_enabled = true
	_mat_glow.emission = Color(1.0, 0.85, 0.45)
	_mat_glow.emission_energy_multiplier = 1.4
	_mat_beacon = _m(Color(1.0, 0.15, 0.1), 0.4)
	_mat_beacon.emission_enabled = true
	_mat_beacon.emission = Color(1.0, 0.12, 0.08)
	_mat_beacon.emission_energy_multiplier = 2.2
	_mat_wood = _m(Color(0.45, 0.30, 0.17), 0.9)
	var rock: Color = _pal.get("rock", Color(0.5, 0.48, 0.44))
	_mat_stone = _m(rock.lightened(0.18), 0.95)
	_mat_door = _m(Color(0.28, 0.18, 0.10), 0.9)
	_mat_glass = _m(Color(0.55, 0.78, 0.95), 0.2)
	_mat_metal = _m(Color(0.52, 0.56, 0.62), 0.5, 0.45)
	_mat_sand = _m(Color(0.78, 0.68, 0.46), 0.95)
	_mat_hay = _m(Color(0.86, 0.72, 0.30), 0.95)
	_mat_barn = _m(Color(0.68, 0.18, 0.14), 0.85)
	for c in [Color(0.92, 0.88, 0.78), Color(0.82, 0.86, 0.90), Color(0.90, 0.80, 0.62), Color(0.78, 0.82, 0.72), Color(0.88, 0.72, 0.66)]:
		_wall_mats.append(_m(c, 0.9))
	for c in [Color(0.68, 0.22, 0.16), Color(0.40, 0.28, 0.20), Color(0.24, 0.30, 0.42), Color(0.30, 0.38, 0.26)]:
		_roof_mats.append(_m(c, 0.85))
	for c in [Color(0.18, 0.44, 0.68), Color(0.86, 0.48, 0.12), Color(0.20, 0.55, 0.36), Color(0.72, 0.22, 0.20), Color(0.55, 0.58, 0.64)]:
		_cont_mats.append(_m(c, 0.55, 0.3))

func _gh(x: float, z: float) -> float:
	var h: float = terrain.height_at(x, z)
	return maxf(h, float(terrain.water_y) + 0.15)

func _site_height(c: Vector2, rad: float) -> float:
	var best: float = _gh(c.x, c.y)
	for k in range(4):
		var a: float = float(k) * PI * 0.5 + 0.4
		best = maxf(best, _gh(c.x + cos(a) * rad, c.y + sin(a) * rad))
	return best

func _hits(p: Vector2, pad: float) -> bool:
	var cx: int = int(floorf(p.x / OBS_CELL))
	var cz: int = int(floorf(p.y / OBS_CELL))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var key := Vector2i(cx + dx, cz + dz)
			if not _grid.has(key):
				continue
			for o in (_grid[key] as Array):
				if p.distance_to(o["pos"]) < float(o["r"]) + pad:
					return true
	return false

func _add_obs(p: Vector2, r: float) -> void:
	var o: Dictionary = {"pos": p, "r": r}
	obstacles.append(o)
	var key := Vector2i(int(floorf(p.x / OBS_CELL)), int(floorf(p.y / OBS_CELL)))
	if not _grid.has(key):
		_grid[key] = []
	(_grid[key] as Array).append(o)

func _spot_ok(p: Vector2, pad: float) -> bool:
	var half: Vector2 = terrain.arena_half()
	if absf(p.x) > half.x - 40.0 or absf(p.y) > half.y - 40.0:
		return false
	if _gh(p.x, p.y) < float(terrain.water_y) + 0.9:
		return false
	if float(terrain._slope_at(p.x, p.y)) > 0.45:
		return false
	return not _hits(p, pad)

func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, yaw: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation.y = yaw
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _cyl(parent: Node3D, top: float, bottom: float, h: float, pos: Vector3, mat: Material, seg: int = 8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top
	cm.bottom_radius = bottom
	cm.height = h
	cm.radial_segments = seg
	cm.rings = 1
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _sph(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, seg: int = 8, rings: int = 5) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = h
	sm.radial_segments = seg
	sm.rings = rings
	mi.mesh = sm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _prism(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _root_at(c: Vector2, yaw: float, rad: float) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(c.x, _site_height(c, rad), c.y)
	root.rotation.y = yaw
	host.add_child(root)
	return root

func _yaw_toward(from_p: Vector2, to_p: Vector2) -> float:
	var dv: Vector2 = to_p - from_p
	return atan2(dv.x, dv.y)

# ------------------------------------------------------------------ POI
func _pick_sites(n: int, min_gap: float) -> Array:
	var half: Vector2 = terrain.arena_half()
	var sites: Array = []
	var tries: int = 0
	while sites.size() < n and tries < 5000:
		tries += 1
		var x: float = rng.randf_range(-half.x + 90.0, half.x - 90.0)
		var z: float = rng.randf_range(-half.y + 90.0, half.y - 90.0)
		if Vector2(x, z).length() < 55.0:
			continue
		var h: float = terrain.height_at(x, z)
		if h < 1.2:
			continue
		if not terrain.is_free_point(x, z):
			continue
		if float(terrain._slope_at(x, z)) > 0.2:
			continue
		var flat: bool = true
		for k in range(4):
			var a: float = float(k) * PI * 0.5
			var hq: float = terrain.height_at(x + cos(a) * 16.0, z + sin(a) * 16.0)
			if absf(hq - h) > 3.2 or hq < 0.6:
				flat = false
		if not flat:
			continue
		var ok: bool = true
		for s in sites:
			if Vector2(x, z).distance_to(s) < min_gap:
				ok = false
				break
		if ok:
			sites.append(Vector2(x, z))
	return sites

func _build_pois() -> void:
	var sites: Array = _pick_sites(18, 105.0)
	for i in range(sites.size()):
		var c: Vector2 = sites[i]
		match i % 4:
			0:
				_build_village(c)
			1:
				_build_outpost(c)
			2:
				_build_ruins(c)
			_:
				_build_farm(c)

func _house(p: Vector2, yaw: float, size: Vector3, wall: Material, roof: Material) -> void:
	var root: Node3D = _root_at(p, yaw, maxf(size.x, size.z) * 0.5)
	_box(root, Vector3(size.x + 0.5, 2.6, size.z + 0.5), Vector3(0, -1.0, 0), _mat_stone)
	_box(root, size, Vector3(0, size.y * 0.5, 0), wall)
	_prism(root, Vector3(size.x + 0.9, size.y * 0.55, size.z + 0.9), Vector3(0, size.y + size.y * 0.275, 0), roof)
	_box(root, Vector3(1.1, 1.9, 0.14), Vector3(0, 0.95, size.z * 0.5 + 0.04), _mat_door)
	for sx in [-1.0, 1.0]:
		_box(root, Vector3(0.9, 0.9, 0.12), Vector3(sx * size.x * 0.28, size.y * 0.58, size.z * 0.5 + 0.04), _mat_glass)
	_add_obs(p, maxf(size.x, size.z) * 0.58)

func _lamp(p: Vector2) -> void:
	var root: Node3D = _root_at(p, 0.0, 0.3)
	_cyl(root, 0.1, 0.16, 4.2, Vector3(0, 2.1, 0), _mat_metal, 6)
	_sph(root, 0.34, 0.5, Vector3(0, 4.3, 0), _mat_glow, 6, 3)
	_add_obs(p, 0.3)

func _build_village(c: Vector2) -> void:
	var n: int = rng.randi_range(4, 6)
	for i in range(n):
		var a: float = float(i) / float(n) * TAU + rng.randf_range(-0.25, 0.25)
		var r: float = rng.randf_range(15.0, 24.0)
		var p: Vector2 = c + Vector2(cos(a), sin(a)) * r
		if not _spot_ok(p, 5.0):
			continue
		var size := Vector3(rng.randf_range(5.0, 8.0), rng.randf_range(3.0, 4.2), rng.randf_range(4.5, 6.5))
		_house(p, _yaw_toward(p, c) + rng.randf_range(-0.18, 0.18), size, _wall_mats[rng.randi() % _wall_mats.size()], _roof_mats[rng.randi() % _roof_mats.size()])
	# sumur di tengah + lampu jalan
	var well: Node3D = _root_at(c, 0.0, 1.6)
	_cyl(well, 1.5, 1.7, 1.1, Vector3(0, 0.55, 0), _mat_stone, 10)
	_cyl(well, 1.0, 1.0, 0.2, Vector3(0, 1.0, 0), _m(Color(0.1, 0.28, 0.4), 0.2), 10)
	_add_obs(c, 1.9)
	for k in range(3):
		var la: float = float(k) / 3.0 * TAU + 0.6
		var lp: Vector2 = c + Vector2(cos(la), sin(la)) * 9.0
		if _spot_ok(lp, 2.0):
			_lamp(lp)

func _build_outpost(c: Vector2) -> void:
	# menara jaga
	var tw: Node3D = _root_at(c, rng.randf() * TAU, 3.0)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_cyl(tw, 0.22, 0.3, 8.0, Vector3(sx * 1.7, 3.6, sz * 1.7), _mat_wood, 6)
	_box(tw, Vector3(4.4, 0.3, 4.4), Vector3(0, 7.7, 0), _mat_wood)
	_box(tw, Vector3(3.4, 2.1, 3.4), Vector3(0, 8.9, 0), _wall_mats[2])
	_prism(tw, Vector3(4.6, 1.5, 4.6), Vector3(0, 10.7, 0), _roof_mats[1])
	_box(tw, Vector3(1.2, 7.4, 0.14), Vector3(0, 3.7, 1.75), _mat_wood)
	_add_obs(c, 2.6)
	# kontainer, karung pasir, drum
	for i in range(rng.randi_range(3, 5)):
		var a: float = rng.randf() * TAU
		var p: Vector2 = c + Vector2(cos(a), sin(a)) * rng.randf_range(9.0, 15.0)
		if not _spot_ok(p, 4.0):
			continue
		var yaw: float = rng.randf() * TAU
		var cr: Node3D = _root_at(p, yaw, 3.0)
		var cm: Material = _cont_mats[rng.randi() % _cont_mats.size()]
		_box(cr, Vector3(6.0, 2.6, 2.4), Vector3(0, 1.3, 0), cm)
		if rng.randf() < 0.4:
			_box(cr, Vector3(6.0, 2.6, 2.4), Vector3(0, 3.9, 0), _cont_mats[rng.randi() % _cont_mats.size()])
		var ax: Vector2 = Vector2(sin(yaw), cos(yaw)) * 2.4
		_add_obs(p + ax, 2.3)
		_add_obs(p - ax, 2.3)
	for i in range(6):
		var a2: float = float(i) / 6.0 * PI + rng.randf_range(-0.1, 0.1) - PI * 0.5
		var sp: Vector2 = c + Vector2(cos(a2), sin(a2)) * 6.0
		var sb: Node3D = _root_at(sp, a2, 1.2)
		_box(sb, Vector3(2.4, 1.0, 0.9), Vector3(0, 0.5, 0), _mat_sand, -a2 + PI * 0.5)
		_add_obs(sp, 1.1)
	for i in range(4):
		var bp: Vector2 = c + Vector2(rng.randf_range(-7.0, 7.0), rng.randf_range(-7.0, 7.0))
		if _spot_ok(bp, 1.4):
			var br: Node3D = _root_at(bp, 0.0, 0.5)
			_cyl(br, 0.4, 0.4, 1.0, Vector3(0, 0.5, 0), _cont_mats[rng.randi() % _cont_mats.size()], 8)
			_add_obs(bp, 0.45)

func _build_ruins(c: Vector2) -> void:
	var n: int = 8
	for i in range(n):
		var a: float = float(i) / float(n) * TAU + rng.randf_range(-0.2, 0.2)
		var p: Vector2 = c + Vector2(cos(a), sin(a)) * rng.randf_range(8.0, 11.0)
		if not _spot_ok(p, 1.8):
			continue
		var h: float = rng.randf_range(2.0, 7.0)
		var pr: Node3D = _root_at(p, rng.randf() * TAU, 1.0)
		_cyl(pr, 0.7, 0.9, h, Vector3(0, h * 0.5, 0), _mat_stone, 7)
		if rng.randf() < 0.5:
			_box(pr, Vector3(2.4, 0.6, 1.4), Vector3(1.8, 0.3, 0.6), _mat_stone, rng.randf() * TAU)
		_add_obs(p, 1.0)
	# gerbang batu
	var ar: Node3D = _root_at(c, rng.randf() * TAU, 4.0)
	for sx in [-1.0, 1.0]:
		_cyl(ar, 0.8, 1.0, 6.6, Vector3(sx * 3.2, 3.3, 0), _mat_stone, 7)
	_box(ar, Vector3(8.0, 1.1, 1.5), Vector3(0, 7.1, 0), _mat_stone)
	_box(ar, Vector3(2.4, 1.0, 1.6), Vector3(0, 0.5, 0), _mat_stone)
	var axis: Vector2 = Vector2(cos(ar.rotation.y), -sin(ar.rotation.y)) * 3.2
	_add_obs(c + axis, 1.1)
	_add_obs(c - axis, 1.1)
	_add_obs(c, 1.2)

func _build_farm(c: Vector2) -> void:
	var yaw: float = rng.randf() * TAU
	var barn: Node3D = _root_at(c, yaw, 6.0)
	_box(barn, Vector3(11.0, 2.6, 16.0), Vector3(0, -0.9, 0), _mat_stone)
	_box(barn, Vector3(9.0, 5.2, 14.0), Vector3(0, 2.6, 0), _mat_barn)
	_prism(barn, Vector3(10.2, 3.4, 15.2), Vector3(0, 6.9, 0), _roof_mats[1])
	_box(barn, Vector3(3.6, 4.2, 0.2), Vector3(0, 2.1, 7.05), _mat_door)
	var fwd := Vector2(sin(yaw), cos(yaw))
	_add_obs(c + fwd * 4.2, 5.4)
	_add_obs(c - fwd * 4.2, 5.4)
	_add_obs(c, 5.4)
	# silo
	var sp: Vector2 = c + Vector2(fwd.y, -fwd.x) * 14.0
	if _spot_ok(sp, 3.0):
		var silo: Node3D = _root_at(sp, 0.0, 2.2)
		_cyl(silo, 2.1, 2.2, 9.0, Vector3(0, 4.5, 0), _mat_metal, 12)
		_sph(silo, 2.1, 3.0, Vector3(0, 9.0, 0), _mat_metal, 12, 4)
		_add_obs(sp, 2.4)
	# tumpukan jerami & pagar
	for i in range(5):
		var hp: Vector2 = c + Vector2(rng.randf_range(-20.0, 20.0), rng.randf_range(-20.0, 20.0))
		if hp.distance_to(c) < 10.0 or not _spot_ok(hp, 2.4):
			continue
		var hr: Node3D = _root_at(hp, 0.0, 1.4)
		_sph(hr, 1.5, 2.0, Vector3(0, 0.8, 0), _mat_hay, 8, 4)
		_add_obs(hp, 1.5)
	var fence_c: Vector2 = c - fwd * 22.0
	var fr: Node3D = _root_at(fence_c, yaw, 10.0)
	for i in range(8):
		var fx: float = -17.5 + float(i) * 5.0
		_box(fr, Vector3(4.8, 1.0, 0.2), Vector3(fx, 0.7, -8.0), _mat_wood)
		_box(fr, Vector3(4.8, 1.0, 0.2), Vector3(fx, 0.7, 8.0), _mat_wood)
	for sz in [-1.0, 1.0]:
		_box(fr, Vector3(0.2, 1.0, 16.0), Vector3(sz * 20.0, 0.7, 0.0), _mat_wood)

# ------------------------------------------------------------------ landmark
func _build_landmarks() -> void:
	var half: Vector2 = terrain.arena_half()
	var cands: Array = []
	for i in range(1100):
		var x: float = rng.randf_range(-half.x + 60.0, half.x - 60.0)
		var z: float = rng.randf_range(-half.y + 60.0, half.y - 60.0)
		var h: float = terrain.height_at(x, z)
		if h > 9.0 and float(terrain._slope_at(x, z)) < 0.5:
			cands.append(Vector3(x, h, z))
	cands.sort_custom(func(a, b): return a.y > b.y)
	var picked: Array = []
	for cv in cands:
		var cp: Vector3 = cv
		var ok: bool = true
		for q in picked:
			if Vector2(cp.x, cp.z).distance_to(Vector2((q as Vector3).x, (q as Vector3).z)) < 150.0:
				ok = false
				break
		if ok and not _hits(Vector2(cp.x, cp.z), 6.0):
			picked.append(cp)
		if picked.size() >= 7:
			break
	for pv in picked:
		var p: Vector3 = pv
		var root := Node3D.new()
		root.position = Vector3(p.x, p.y, p.z)
		host.add_child(root)
		_box(root, Vector3(5.0, 1.2, 5.0), Vector3(0, 0.1, 0), _mat_stone)
		_cyl(root, 0.25, 0.8, 32.0, Vector3(0, 16.0, 0), _mat_metal, 6)
		for k in range(3):
			var y: float = 7.0 + float(k) * 8.0
			_box(root, Vector3(3.2 - float(k) * 0.8, 0.22, 0.22), Vector3(0, y, 0), _mat_metal)
			_box(root, Vector3(0.22, 0.22, 3.2 - float(k) * 0.8), Vector3(0, y + 0.4, 0), _mat_metal)
		_sph(root, 0.55, 1.1, Vector3(0, 32.6, 0), _mat_beacon, 8, 4)
		_add_obs(Vector2(p.x, p.z), 2.6)

# ------------------------------------------------------------------ batch MultiMesh
func _mm(mesh: Mesh, xforms: Array, colors: Array, mat: Material = null) -> void:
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
	mmi.material_override = mat if mat != null else _mat_vc
	host.add_child(mmi)

func _cm(top: float, bottom: float, h: float, seg: int) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	return m

func _sm(r: float, h: float, seg: int, rings: int) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = seg
	m.rings = rings
	return m

func _part(mesh: Mesh, off: Vector3, cols: Array) -> Dictionary:
	return {"mesh": mesh, "off": off, "cols": cols, "xf": [], "cl": []}

func _put(parts: Array, pos: Vector3, yaw: float, sx: float, sy: float) -> void:
	var basis := Basis(Vector3.UP, yaw).scaled(Vector3(sx, sy, sx))
	for pt in parts:
		var off: Vector3 = pt["off"]
		(pt["xf"] as Array).append(Transform3D(basis, pos + basis * off))
		var cols: Array = pt["cols"]
		(pt["cl"] as Array).append(cols[rng.randi() % cols.size()])

func _flush(parts: Array) -> void:
	for pt in parts:
		_mm(pt["mesh"], pt["xf"], pt["cl"])

# ------------------------------------------------------------------ pohon
func _build_trees() -> void:
	var g: Color = ground_col
	var greens: Array = [g.darkened(0.22), g.darkened(0.08), g.lightened(0.10), g.darkened(0.34)]
	var leaf_round: Array = greens + greens + [Color(0.86, 0.52, 0.16), Color(0.82, 0.70, 0.20)]
	var pine_cols: Array = [g.darkened(0.36), g.darkened(0.46), g.darkened(0.26)]
	var browns: Array = [Color(0.45, 0.28, 0.14), Color(0.36, 0.23, 0.12), Color(0.52, 0.34, 0.18)]
	var round_t: Array = [
		_part(_cm(0.30, 0.48, 2.6, 6), Vector3(0, 1.3, 0), browns),
		_part(_sm(1.8, 3.2, 7, 5), Vector3(0, 3.3, 0), leaf_round),
	]
	var pine_t: Array = [
		_part(_cm(0.22, 0.4, 2.2, 6), Vector3(0, 1.1, 0), browns),
		_part(_cm(0.0, 1.8, 4.2, 7), Vector3(0, 3.6, 0), pine_cols),
		_part(_cm(0.0, 1.3, 3.0, 7), Vector3(0, 5.6, 0), pine_cols),
	]
	var birch_t: Array = [
		_part(_cm(0.20, 0.30, 3.6, 6), Vector3(0, 1.8, 0), [Color(0.88, 0.88, 0.82), Color(0.80, 0.80, 0.74)]),
		_part(_sm(1.4, 2.6, 7, 4), Vector3(0, 4.0, 0), [g.lightened(0.18), g.lightened(0.05), Color(0.80, 0.74, 0.26)]),
	]
	var dead_t: Array = [
		_part(_cm(0.12, 0.38, 4.4, 5), Vector3(0, 2.2, 0), [Color(0.40, 0.34, 0.28), Color(0.32, 0.28, 0.24)]),
		_part(_cm(0.06, 0.11, 1.8, 4), Vector3(0.45, 3.4, 0), [Color(0.36, 0.30, 0.25)]),
	]
	var spots: Array = terrain.scatter(340, 0.6, 18.0, 0.7, 10.0, 8.8)
	for sv in spots:
		var tp: Vector3 = sv
		var p2 := Vector2(tp.x, tp.z)
		if _hits(p2, 2.4):
			continue
		var s: float = rng.randf_range(0.75, 1.7)
		var yaw: float = rng.randf() * TAU
		var roll: float = rng.randf()
		var kind: String = "round"
		if tp.y > 7.5:
			kind = "pine" if roll < 0.85 else "dead"
		elif roll < 0.40:
			kind = "round"
		elif roll < 0.68:
			kind = "pine"
		elif roll < 0.88:
			kind = "birch"
		else:
			kind = "dead"
		var parts: Array = round_t
		var rad: float = 1.1
		if kind == "pine":
			parts = pine_t
		elif kind == "birch":
			parts = birch_t
			rad = 0.8
		elif kind == "dead":
			parts = dead_t
			rad = 0.6
		_put(parts, tp, yaw, s, s * rng.randf_range(0.9, 1.3))
		_add_obs(p2, rad * s)
	_flush(round_t)
	_flush(pine_t)
	_flush(birch_t)
	_flush(dead_t)

# ------------------------------------------------------------------ batu
func _build_rocks() -> void:
	var rock: Color = _pal.get("rock", Color(0.5, 0.48, 0.44))
	var rcols: Array = [rock, rock.darkened(0.14), rock.lightened(0.12), rock.darkened(0.28)]
	var boulder: Array = [_part(_sm(1.0, 1.4, 6, 3), Vector3(0, 0.3, 0), rcols)]
	for sv in terrain.scatter(170, 0.0, 20.0, 1.0, 8.0):
		var rp: Vector3 = sv
		var p2 := Vector2(rp.x, rp.z)
		if _hits(p2, 2.0):
			continue
		var rs: float = rng.randf_range(0.9, 3.4)
		var basis := Basis.from_euler(Vector3(rng.randf() * 0.4, rng.randf() * TAU, rng.randf() * 0.4)).scaled(Vector3(rs * rng.randf_range(0.9, 1.4), rs * rng.randf_range(0.6, 1.0), rs * rng.randf_range(0.9, 1.4)))
		(boulder[0]["xf"] as Array).append(Transform3D(basis, Vector3(rp.x, rp.y + 0.2 * rs, rp.z)))
		(boulder[0]["cl"] as Array).append(rcols[rng.randi() % rcols.size()])
		if rs > 1.3:
			_add_obs(p2, rs * 0.8)
	_flush(boulder)
	# menara batu (spire)
	var spire: Array = [_part(_cm(0.5, 1.7, 9.0, 6), Vector3(0, 4.2, 0), rcols)]
	for sv in terrain.scatter(40, 0.5, 22.0, 1.2, 12.0):
		var sp: Vector3 = sv
		var p2 := Vector2(sp.x, sp.z)
		if _hits(p2, 3.0):
			continue
		var s: float = rng.randf_range(0.9, 2.4)
		_put(spire, sp, rng.randf() * TAU, s, s * rng.randf_range(0.8, 1.6))
		_add_obs(p2, 1.5 * s)
	_flush(spire)
	# kerikil kecil (tanpa tabrakan)
	var pebble: Array = [_part(_sm(0.5, 0.6, 5, 3), Vector3(0, 0.1, 0), rcols)]
	for sv in terrain.scatter(420, -0.2, 14.0, 1.0, 8.0):
		var pp: Vector3 = sv
		_put(pebble, pp, rng.randf() * TAU, rng.randf_range(0.5, 1.2), rng.randf_range(0.4, 0.9))
	_flush(pebble)

# ------------------------------------------------------------------ semak, rumput, bunga
func _build_ground_cover() -> void:
	var g: Color = ground_col
	var bush: Array = [_part(_sm(0.8, 1.0, 6, 3), Vector3(0, 0.3, 0), [g.darkened(0.2), g.darkened(0.05), g.lightened(0.12)])]
	for sv in terrain.scatter(760, 0.0, 14.0, 0.9, 8.0):
		var bp: Vector3 = sv
		var bs: float = rng.randf_range(0.7, 1.7)
		_put(bush, bp, rng.randf() * TAU, bs, bs * rng.randf_range(0.8, 1.2))
	_flush(bush)
	var grass: Array = [_part(_cm(0.0, 0.38, 1.0, 4), Vector3(0, 0.45, 0), [g.lightened(0.16), g.lightened(0.04), g.darkened(0.1), Color(0.70, 0.74, 0.34)])]
	for sv in terrain.scatter(1500, 0.3, 12.0, 0.8, 8.0):
		var gp: Vector3 = sv
		var gs: float = rng.randf_range(0.8, 1.8)
		_put(grass, gp, rng.randf() * TAU, gs, gs * rng.randf_range(0.8, 1.5))
	_flush(grass)
	var flowers: Array = [_part(_sm(0.22, 0.3, 5, 3), Vector3(0, 0.22, 0), [Color(0.95, 0.45, 0.62), Color(0.98, 0.84, 0.22), Color(0.96, 0.96, 0.92), Color(0.62, 0.45, 0.92), Color(0.95, 0.35, 0.28)])]
	for sv in terrain.scatter(650, 0.4, 9.0, 0.5, 8.0):
		var fp: Vector3 = sv
		_put(flowers, fp, rng.randf() * TAU, rng.randf_range(0.9, 1.6), rng.randf_range(0.9, 1.4))
	_flush(flowers)
