extends RefCounted
# Terrain.gd — medan arena berbukit ala Team Buddies PS1.
#   - heightmap (bukit, dataran tinggi, danau, tebing pinggir arena)
#   - mesh low-poly flat-shaded dengan warna vertex (rumput, pasir, batu, jalan berliku)
#   - kueri tinggi tanah, air, jalur A* (AStarGrid2D) untuk AI
# Semua ukuran/posisi berasal dari definisi peta (maps/<id>.json lewat MapLoader.gd).
# Pakai:
#   const TerrainScript = preload("res://scripts/Terrain.gd")
#   var t = TerrainScript.new(); t.build(MapLoader.load_map("island"))

const MapLoader = preload("res://scripts/MapLoader.gd")

var cell: float = 2.0            # ukuran sel grid
var n_x: int = 72                # jumlah sel sumbu X
var n_z: int = 51                # jumlah sel sumbu Z
var hx: float = 72.0             # setengah lebar arena
var hz: float = 51.0             # setengah dalam arena
var water_y: float = -0.55
var land_h: float = 0.75
var flat_h: float = 0.6
var base_flat_r: float = 13.0
var base_blend_r: float = 23.0
var center_flat_r: float = 7.0
var center_blend_r: float = 20.0
var terrace_step: float = 0.0   # tinggi satu undakan (0 = tanpa undakan)
var terrace_amt: float = 0.0    # kekuatan undakan 0..1
var clump: float = 0.6          # kekuatan pengelompokan prop (rimbun/lapang) 0..1
var floor_h: float = -1000.0    # lantai lembah (smooth-max); -1000 = nonaktif

var map_key: String = ""
var cfg: Dictionary = {}
var heights: PackedFloat32Array = PackedFloat32Array()
var solid: PackedByteArray = PackedByteArray()
var road: PackedByteArray = PackedByteArray()
var astar: AStarGrid2D = null
var center_h: float = 2.4

var _noise: FastNoiseLite
var _noise2: FastNoiseLite
var _rng := RandomNumberGenerator.new()
var _occ: Dictionary = {}
var _occ_pts: Dictionary = {}        # spatial hash 8m -> Array[Vector3(x, z, min_spacing)] untuk jarak Euclidean nyata
var _hills: Array = []
var _hill_cells: Dictionary = {}   # indeks spasial: sel -> bukit yang menjangkau sel itu
var _lake_cells: Dictionary = {}
const SHAPE_CELL: float = 64.0
var _lakes: Array = []
var _vcol: PackedColorArray = PackedColorArray()
var _vnorm: PackedVector3Array = PackedVector3Array()
var _road_w: PackedFloat32Array = PackedFloat32Array()
# true = bayangan halus (normal per titik, warna per titik); false = low-poly datar lama
var smooth_shading: bool = true
var _bases: Array = []
var _roads: Array = []

# ---------------------------------------------------------------- posisi markas (dari definisi peta)
func base_xz(team: int) -> Vector2:
	if team >= 0 and team < _bases.size():
		return _bases[team]
	return Vector2.ZERO

# arah dari markas menuju tengah arena
func team_dir(team: int) -> Vector2:
	return (Vector2.ZERO - base_xz(team)).normalized()

func arena_half() -> Vector2:
	return Vector2(hx, hz)

func get_palette() -> Dictionary:
	return cfg["pal"]

# ---------------------------------------------------------------- build
func build(def: Dictionary) -> void:
	map_key = String(def.get("id", ""))
	var ar: Dictionary = def["arena"]
	cell = float(ar["cell"])
	hx = float(ar["half_x"])
	hz = float(ar["half_z"])
	n_x = maxi(8, int(round(hx * 2.0 / cell)))
	n_z = maxi(8, int(round(hz * 2.0 / cell)))
	water_y = float(def["water_y"])
	var tcfg: Dictionary = def["terrain"]
	land_h = float(tcfg["land_h"])
	terrace_step = float(tcfg.get("terrace_step", 0.0))
	terrace_amt = float(tcfg.get("terrace_amt", 0.0))
	clump = clampf(float(tcfg.get("clump", 0.6)), 0.0, 1.0)
	floor_h = float(tcfg.get("floor", -1000.0))
	flat_h = float(tcfg["flat_h"])
	base_flat_r = float(def["base_flat_r"])
	base_blend_r = float(def["base_blend_r"])
	var ct: Dictionary = def["center"]
	center_h = float(ct["height"])
	center_flat_r = float(ct["flat_r"])
	center_blend_r = float(ct["blend_r"])
	_bases.clear()
	for b in def["bases"]:
		_bases.append(Vector2(float(b[0]), float(b[1])))
	_roads = def["roads"]
	var pal: Dictionary = {}
	var src_pal: Dictionary = def["palette"]
	for k in src_pal.keys():
		pal[k] = MapLoader.color(src_pal[k])
	cfg = {
		"seed": int(tcfg["seed"]), "amp": float(tcfg["amp"]), "freq": float(tcfg["freq"]), "rim": float(tcfg["rim"]),
		"lakes": def["lakes"], "hills": def["hills"], "pal": pal,
	}
	_hills = cfg["hills"]
	_lakes = cfg["lakes"]
	_index_shapes()
	var sd: int = int(cfg["seed"])
	_noise = FastNoiseLite.new()
	_noise.seed = sd
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = float(cfg["freq"])
	_noise2 = FastNoiseLite.new()
	_noise2.seed = sd + 101
	_noise2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise2.frequency = 0.12
	_rng.seed = sd * 7919
	_occ.clear()
	_occ_pts.clear()
	_build_heights()
	_build_solid_and_astar()
	_build_roads()
	_build_vertex_colors()
	_build_vertex_normals()

func _shape_key(x: float, z: float) -> Vector2i:
	return Vector2i(int(floorf(x / SHAPE_CELL)), int(floorf(z / SHAPE_CELL)))

func _register_shape(store: Dictionary, item: Array, cx: float, cz: float, rad: float) -> void:
	var x0: int = int(floorf((cx - rad) / SHAPE_CELL))
	var x1: int = int(floorf((cx + rad) / SHAPE_CELL))
	var z0: int = int(floorf((cz - rad) / SHAPE_CELL))
	var z1: int = int(floorf((cz + rad) / SHAPE_CELL))
	for gz in range(z0, z1 + 1):
		for gx in range(x0, x1 + 1):
			var key := Vector2i(gx, gz)
			if not store.has(key):
				store[key] = []
			(store[key] as Array).append(item)

func _index_shapes() -> void:
	_hill_cells.clear()
	_lake_cells.clear()
	for hl in _hills:
		_register_shape(_hill_cells, hl, float(hl[0]), float(hl[1]), maxf(float(hl[2]), float(hl[3])))
	for lk in _lakes:
		_register_shape(_lake_cells, lk, float(lk[0]), float(lk[1]), maxf(float(lk[2]), float(lk[3])) * 2.1)

func _raw_height(x: float, z: float) -> float:
	var amp: float = float(cfg["amp"])
	var h: float = land_h + _noise.get_noise_2d(x, z) * amp + _noise2.get_noise_2d(x, z) * amp * 0.25

	# bukit & dataran tinggi (elips, boleh diputar)
	var skey: Vector2i = _shape_key(x, z)
	var hill_list: Array = _hill_cells.get(skey, [])
	for hl in hill_list:
		var dx: float = x - float(hl[0])
		var dz: float = z - float(hl[1])
		var rmax: float = maxf(float(hl[2]), float(hl[3]))
		if absf(dx) >= rmax or absf(dz) >= rmax:
			continue   # di luar jangkauan bukit (hasil sama, jauh lebih cepat)
		var rot: float = float(hl[6])
		if rot != 0.0:
			var c: float = cos(rot)
			var s: float = sin(rot)
			var lx: float = dx * c + dz * s
			var lz: float = -dx * s + dz * c
			dx = lx
			dz = lz
		var nx: float = dx / float(hl[2])
		var nz: float = dz / float(hl[3])
		var t: float = sqrt(nx * nx + nz * nz)
		if t < 1.0:
			h += float(hl[4]) * (1.0 - smoothstep(float(hl[5]), 1.0, t))

	# lantai lembah: dasar daratan dilandaikan agar tidak muncul genangan liar
	if floor_h > -500.0:
		var fd: float = h - floor_h
		h = floor_h + 0.5 * (fd + sqrt(fd * fd + 4.0))

	# danau (garis pantai dibuat tidak beraturan oleh noise)
	var lake_list: Array = _lake_cells.get(skey, [])
	for lk in lake_list:
		var ldx: float = (x - float(lk[0])) / float(lk[2])
		var ldz: float = (z - float(lk[1])) / float(lk[3])
		if absf(ldx) > 2.1 or absf(ldz) > 2.1:
			continue
		var lt: float = sqrt(ldx * ldx + ldz * ldz)
		lt *= 1.0 + 0.28 * _noise2.get_noise_2d(x * 1.7 + 50.0, z * 1.7)
		if lt < 1.5:
			h -= float(lk[4]) * (1.0 - smoothstep(0.35, 1.5, lt))

	# undakan bertingkat (mesa/teras) di atas permukaan dasar
	if terrace_step > 0.1 and terrace_amt > 0.0:
		var tq: float = (h - land_h) / terrace_step
		if tq > 0.0:
			var tf: float = floorf(tq)
			var stepped: float = land_h + (tf + smoothstep(0.55, 0.95, tq - tf)) * terrace_step
			h = lerpf(h, stepped, terrace_amt)

	# area markas dirata
	var fw: float = 0.0
	for t_i in range(4):
		var d: float = Vector2(x, z).distance_to(base_xz(t_i))
		fw = maxf(fw, 1.0 - smoothstep(base_flat_r, base_blend_r, d))
	h = lerpf(h, flat_h, fw)

	# dataran tinggi di tengah arena (lokasi Golden Crate)
	var cd: float = sqrt(x * x + z * z)
	var cw: float = 1.0 - smoothstep(center_flat_r, center_blend_r, cd)
	h = lerpf(h, center_h, cw)

	# dinding gunung di tepi arena
	var edge: float = minf(hx - absf(x), hz - absf(z))
	var rim_t: float = 1.0 - smoothstep(0.0, 13.0, edge)
	if rim_t > 0.0:
		h += float(cfg["rim"]) * rim_t * (0.75 + 0.5 * _noise.get_noise_2d(x * 2.0 + 300.0, z * 2.0))
	return h

func _build_heights() -> void:
	var w: int = n_x + 1
	heights.resize(w * (n_z + 1))
	for iz in range(n_z + 1):
		for ix in range(w):
			var x: float = float(ix) * cell - hx
			var z: float = float(iz) * cell - hz
			heights[iz * w + ix] = _raw_height(x, z)

func _build_solid_and_astar() -> void:
	var w: int = n_x + 1
	var n: int = w * (n_z + 1)
	solid.resize(n)
	solid.fill(0)
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, w, n_z + 1)
	astar.cell_size = Vector2(cell, cell)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	astar.update()
	for iz in range(n_z + 1):
		for ix in range(w):
			var idx: int = iz * w + ix
			var h: float = heights[idx]
			var x: float = float(ix) * cell - hx
			var z: float = float(iz) * cell - hz
			var maxd: float = 0.0
			if ix < n_x:
				maxd = maxf(maxd, absf(heights[idx + 1] - h))
			if ix > 0:
				maxd = maxf(maxd, absf(heights[idx - 1] - h))
			if iz < n_z:
				maxd = maxf(maxd, absf(heights[idx + w] - h))
			if iz > 0:
				maxd = maxf(maxd, absf(heights[idx - w] - h))
			var is_solid: bool = false
			if h < water_y + 0.3:
				is_solid = true
			elif absf(x) > hx - 6.0 or absf(z) > hz - 6.0:
				is_solid = true
			elif maxd > 2.4:
				is_solid = true
			if is_solid:
				solid[idx] = 1
				astar.set_point_solid(Vector2i(ix, iz), true)
			else:
				# AI lebih suka jalan di tanah landai (jalur jadi berkelok mengikuti lembah)
				var wt: float = 1.0 + (maxd / cell) * 5.0 + maxf(h - 1.2, 0.0) * 0.5
				astar.set_point_weight_scale(Vector2i(ix, iz), wt)

# jalan tanah berliku antar markas (mengikuti jalur A* lalu dihaluskan)
func _build_roads() -> void:
	var w: int = n_x + 1
	road.resize(w * (n_z + 1))
	road.fill(0)
	_road_w.resize(w * (n_z + 1))
	_road_w.fill(0.0)
	var pairs: Array = _roads
	for pr in pairs:
		var pa: Vector2 = base_xz(int(pr[0]))
		var pb: Vector2 = base_xz(int(pr[1]))
		var ca: Vector2i = _cell_of(pa.x, pa.y)
		var cb: Vector2i = _cell_of(pb.x, pb.y)
		var ids: Array = astar.get_id_path(ca, cb)
		if ids.size() < 4:
			continue
		var pts: Array = []
		for c in ids:
			var cc: Vector2i = c
			pts.append(Vector2(float(cc.x) * cell - hx, float(cc.y) * cell - hz))
		var sm: Array = []
		for i in range(pts.size()):
			var acc: Vector2 = Vector2.ZERO
			var cnt: int = 0
			for k in range(-3, 4):
				var j: int = clampi(i + k, 0, pts.size() - 1)
				var pj: Vector2 = pts[j]
				acc += pj
				cnt += 1
			sm.append(acc / float(cnt))
		for i in range(sm.size() - 1):
			var p0: Vector2 = sm[i]
			var p1: Vector2 = sm[i + 1]
			var seglen: float = p0.distance_to(p1)
			var steps: int = maxi(1, int(seglen / 0.8))
			for s in range(steps + 1):
				_stamp_road(p0.lerp(p1, float(s) / float(steps)))

func _stamp_road(p: Vector2) -> void:
	var cx: int = roundi((p.x + hx) / cell)
	var cz: int = roundi((p.y + hz) / cell)
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var ix: int = cx + dx
			var iz: int = cz + dz
			if ix < 0 or ix > n_x or iz < 0 or iz > n_z:
				continue
			var vx: float = float(ix) * cell - hx
			var vz: float = float(iz) * cell - hz
			var d: float = Vector2(vx, vz).distance_to(p)
			var idx: int = iz * (n_x + 1) + ix
			var wv: float = 1.0 - smoothstep(1.0, 3.3, d)
			if wv > _road_w[idx]:
				_road_w[idx] = wv
			if d < 1.5:
				road[idx] = 1
			elif d < 2.6 and road[idx] == 0:
				road[idx] = 2

func _dist_to_bases(x: float, z: float) -> float:
	var best: float = 99999.0
	for t in range(4):
		best = minf(best, Vector2(x, z).distance_to(base_xz(t)))
	return best

func _build_vertex_colors() -> void:
	var pal: Dictionary = cfg["pal"]
	var g1: Color = pal["g1"]
	var g2: Color = pal["g2"]
	var sand: Color = pal["sand"]
	var high: Color = pal["high"]
	var rockc: Color = pal["rock"]
	var bed: Color = pal["bed"]
	var plaza: Color = pal["plaza"]
	var centerc: Color = pal["center"]
	var roadc: Color = pal["road"]
	var roade: Color = pal["roadedge"]
	var w: int = n_x + 1
	_vcol.resize(w * (n_z + 1))
	for iz in range(n_z + 1):
		for ix in range(w):
			var idx: int = iz * w + ix
			var x: float = float(ix) * cell - hx
			var z: float = float(iz) * cell - hz
			var h: float = heights[idx]
			var n: float = _noise2.get_noise_2d(x * 0.55 + 400.0, z * 0.55) * 0.5 + 0.5
			var col: Color = g1.lerp(g2, n)
			if h > 2.2:
				col = col.lerp(high, clampf((h - 2.2) / 2.2, 0.0, 0.85))
			var sl: float = _vc_slope(ix, iz)
			col = col.lerp(rockc, smoothstep(0.5, 1.05, sl) * 0.8)   # sisi curam = batu/tebing
			var shore_top: float = water_y + 0.6
			if h < shore_top:
				col = col.lerp(sand, clampf((shore_top - h) / 0.45, 0.0, 1.0))
			if h < water_y - 0.15:
				col = col.lerp(bed, clampf((water_y - 0.15 - h) / 0.9, 0.0, 1.0))
			var bd: float = _dist_to_bases(x, z)
			if bd < base_flat_r + 3.0:
				col = col.lerp(plaza, clampf((base_flat_r + 3.0 - bd) / 5.0, 0.0, 0.88))
			var cd: float = sqrt(x * x + z * z)
			if cd < 9.0:
				col = col.lerp(centerc, clampf((9.0 - cd) / 3.0, 0.0, 0.8))
			var rw: float = _road_w[idx]
			if rw > 0.01:
				col = col.lerp(roade, smoothstep(0.02, 0.45, rw) * 0.55)
				col = col.lerp(roadc, smoothstep(0.32, 0.88, rw) * 0.84)
			_vcol[idx] = col

# kemiringan terbesar ke tetangga (per satuan jarak) — untuk mewarnai tebing
func _vc_slope(ix: int, iz: int) -> float:
	var w: int = n_x + 1
	var h0: float = heights[iz * w + ix]
	var m: float = 0.0
	if ix > 0:
		m = maxf(m, absf(heights[iz * w + ix - 1] - h0))
	if ix < n_x:
		m = maxf(m, absf(heights[iz * w + ix + 1] - h0))
	if iz > 0:
		m = maxf(m, absf(heights[(iz - 1) * w + ix] - h0))
	if iz < n_z:
		m = maxf(m, absf(heights[(iz + 1) * w + ix] - h0))
	return m / cell

func _build_vertex_normals() -> void:
	var w: int = n_x + 1
	_vnorm.resize(w * (n_z + 1))
	for iz in range(n_z + 1):
		for ix in range(w):
			var xl: int = maxi(ix - 1, 0)
			var xr: int = mini(ix + 1, n_x)
			var zl: int = maxi(iz - 1, 0)
			var zr: int = mini(iz + 1, n_z)
			var dx: float = heights[iz * w + xl] - heights[iz * w + xr]
			var dz: float = heights[zl * w + ix] - heights[zr * w + ix]
			var sx: float = float(xr - xl) * cell
			var sz: float = float(zr - zl) * cell
			# n = normalisasi(-dh/dx, 1, -dh/dz) dengan jarak sampel sebenarnya
			var nv := Vector3(dx / sx, 1.0, dz / sz)
			_vnorm[iz * w + ix] = nv.normalized()

# ---------------------------------------------------------------- mesh
func make_mesh() -> ArrayMesh:
	var pal: Dictionary = cfg["pal"]
	var rock: Color = pal["rock"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w: int = n_x + 1
	for iz in range(n_z):
		for ix in range(n_x):
			var i00: int = iz * w + ix
			var i10: int = i00 + 1
			var i01: int = i00 + w
			var i11: int = i01 + 1
			var x0: float = float(ix) * cell - hx
			var x1: float = x0 + cell
			var z0: float = float(iz) * cell - hz
			var z1: float = z0 + cell
			var p00 := Vector3(x0, heights[i00], z0)
			var p10 := Vector3(x1, heights[i10], z0)
			var p01 := Vector3(x0, heights[i01], z1)
			var p11 := Vector3(x1, heights[i11], z1)
			# diagonal p10-p01 (harus sama dengan height_at)
			if smooth_shading:
				_add_tri_smooth(st, p00, p10, p01, i00, i10, i01, rock)
				_add_tri_smooth(st, p10, p11, p01, i10, i11, i01, rock)
			else:
				var ca: Color = (_vcol[i00] + _vcol[i10] + _vcol[i01]) / 3.0
				var cb: Color = (_vcol[i10] + _vcol[i11] + _vcol[i01]) / 3.0
				_add_tri(st, p00, p10, p01, ca, rock, ix * 31 + iz * 17)
				_add_tri(st, p10, p11, p01, cb, rock, ix * 31 + iz * 17 + 7)
	if smooth_shading:
		st.index()
	return st.commit()

# segitiga berbayang halus: warna dan normal per titik (tanpa jitter acak per sisi)
func _vertex_out_color(idx: int, rock: Color) -> Color:
	var col: Color = _vcol[idx]
	var ny: float = _vnorm[idx].y
	if ny < 0.9:
		col = col.lerp(rock, clampf((0.9 - ny) / 0.3, 0.0, 0.8))
	col.a = 1.0
	return col

func _add_tri_smooth(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ia: int, ib: int, ic: int, rock: Color) -> void:
	var inv_w: float = 1.0 / maxf(hx * 2.0, 1.0)
	var inv_h: float = 1.0 / maxf(hz * 2.0, 1.0)
	st.set_uv(Vector2((a.x + hx) * inv_w, (a.z + hz) * inv_h))
	st.set_color(_vertex_out_color(ia, rock))
	st.set_normal(_vnorm[ia])
	st.add_vertex(a)
	st.set_uv(Vector2((b.x + hx) * inv_w, (b.z + hz) * inv_h))
	st.set_color(_vertex_out_color(ib, rock))
	st.set_normal(_vnorm[ib])
	st.add_vertex(b)
	st.set_uv(Vector2((c.x + hx) * inv_w, (c.z + hz) * inv_h))
	st.set_color(_vertex_out_color(ic, rock))
	st.set_normal(_vnorm[ic])
	st.add_vertex(c)

func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, rock: Color, seed_i: int) -> void:
	var n: Vector3 = (c - a).cross(b - a)
	if n.length_squared() < 0.000001:
		n = Vector3.UP
	n = n.normalized()
	var out: Color = col
	if n.y < 0.86:
		out = out.lerp(rock, clampf((0.86 - n.y) / 0.22, 0.0, 0.85))
	var jit: float = fposmod(sin(float(seed_i) * 12.9898) * 43758.5453, 1.0) - 0.5
	out = out * (1.0 + jit * 0.07)
	out.a = 1.0
	st.set_color(out)
	st.set_normal(n)
	st.add_vertex(a)
	st.set_color(out)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_color(out)
	st.set_normal(n)
	st.add_vertex(c)

# ---------------------------------------------------------------- kueri
func height_at(x: float, z: float) -> float:
	if heights.is_empty():
		return 0.0
	var fx: float = clampf((x + hx) / cell, 0.0, float(n_x) - 0.0001)
	var fz: float = clampf((z + hz) / cell, 0.0, float(n_z) - 0.0001)
	var ix: int = int(fx)
	var iz: int = int(fz)
	var u: float = fx - float(ix)
	var v: float = fz - float(iz)
	var w: int = n_x + 1
	var i00: int = iz * w + ix
	var h00: float = heights[i00]
	var h10: float = heights[i00 + 1]
	var h01: float = heights[i00 + w]
	var h11: float = heights[i00 + w + 1]
	if u + v <= 1.0:
		return h00 + u * (h10 - h00) + v * (h01 - h00)
	return h11 + (1.0 - u) * (h01 - h11) + (1.0 - v) * (h10 - h11)

func surface_at(x: float, z: float) -> float:
	return maxf(height_at(x, z), water_y)

func is_water(x: float, z: float) -> bool:
	return height_at(x, z) < water_y + 0.05

func is_land(x: float, z: float) -> bool:
	return height_at(x, z) > water_y + 0.12

func _slope_at(x: float, z: float) -> float:
	var dx: float = (height_at(x + 1.0, z) - height_at(x - 1.0, z)) * 0.5
	var dz: float = (height_at(x, z + 1.0) - height_at(x, z - 1.0)) * 0.5
	return sqrt(dx * dx + dz * dz)

func _cell_of(x: float, z: float) -> Vector2i:
	return Vector2i(clampi(roundi((x + hx) / cell), 0, n_x), clampi(roundi((z + hz) / cell), 0, n_z))

func _road_at(x: float, z: float) -> int:
	var c: Vector2i = _cell_of(x, z)
	return road[c.y * (n_x + 1) + c.x]

func _cell_free(x: float, z: float) -> bool:
	var c: Vector2i = _cell_of(x, z)
	if solid[c.y * (n_x + 1) + c.x] != 0:
		return false
	return is_land(x, z)

# titik aman untuk spawn peti dll (daratan, bukan prop, tidak terlalu curam)
func is_free_point(x: float, z: float) -> bool:
	if absf(x) > hx - 7.0 or absf(z) > hz - 7.0:
		return false
	if not _cell_free(x, z):
		return false
	return _slope_at(x, z) < 0.8

func line_walkable(a: Vector3, b: Vector3) -> bool:
	var dist: float = Vector2(b.x - a.x, b.z - a.z).length()
	var steps: int = maxi(1, int(dist / 1.2))
	for i in range(1, steps + 1):
		var t: float = float(i) / float(steps)
		if not _cell_free(lerpf(a.x, b.x, t), lerpf(a.z, b.z, t)):
			return false
	return true

func _nearest_free_cell(c: Vector2i) -> Vector2i:
	var w: int = n_x + 1
	if solid[c.y * w + c.x] == 0:
		return c
	for r in range(1, 6):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dz) != r:
					continue
				var ix: int = c.x + dx
				var iz: int = c.y + dz
				if ix < 0 or ix > n_x or iz < 0 or iz > n_z:
					continue
				if solid[iz * w + ix] == 0:
					return Vector2i(ix, iz)
	return Vector2i(-1, -1)

# jalur A* dunia (x,z) dari titik a ke b; kosong jika tidak ada jalur
func find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var a: Vector2i = _nearest_free_cell(_cell_of(from.x, from.z))
	var b: Vector2i = _nearest_free_cell(_cell_of(to.x, to.z))
	if a.x < 0 or b.x < 0:
		return out
	var ids: Array = astar.get_id_path(a, b)
	for c in ids:
		var cc: Vector2i = c
		out.append(Vector3(float(cc.x) * cell - hx, 0.0, float(cc.y) * cell - hz))
	return out

# prop padat (pohon, batu, kontainer) menutup sel navigasi
func block_circle(x: float, z: float, r: float) -> void:
	var c: Vector2i = _cell_of(x, z)
	var rr: int = 0 if r < 1.1 else 1
	var w: int = n_x + 1
	for dz in range(-rr, rr + 1):
		for dx in range(-rr, rr + 1):
			var ix: int = c.x + dx
			var iz: int = c.y + dz
			if ix < 0 or ix > n_x or iz < 0 or iz > n_z:
				continue
			solid[iz * w + ix] = 1
			astar.set_point_solid(Vector2i(ix, iz), true)

# sebar posisi prop acak dengan jarak Euclidean nyata (Poisson-disk spatial hash agar pohon tidak berdempetan)
func scatter(count: int, min_h: float, max_h: float, max_slope: float, margin: float = 9.0, min_spacing: float = 4.0) -> Array:
	var out: Array = []
	var tries: int = 0
	var max_tries: int = count * 120
	var dens_off: float = _rng.randf_range(0.0, 600.0)   # tiap jenis prop punya pola rimbun/lapang sendiri
	var eff_sp: float = maxf(min_spacing, 3.6)
	var bucket_sz: float = 8.0
	var r_cells: int = maxi(1, int(ceilf(eff_sp / bucket_sz)))
	while out.size() < count and tries < max_tries:
		tries += 1
		var x: float = _rng.randf_range(-hx + margin, hx - margin)
		var z: float = _rng.randf_range(-hz + margin, hz - margin)
		var h: float = height_at(x, z)
		if h < min_h or h > max_h:
			continue
		if clump > 0.01:
			var dn: float = _noise2.get_noise_2d(x * 0.3 + dens_off, z * 0.3 + dens_off) * 0.5 + 0.5
			var keep: float = lerpf(1.0, smoothstep(0.35, 0.7, dn), clump)
			if _rng.randf() > keep:
				continue
		if _dist_to_bases(x, z) < base_flat_r + 1.0:
			continue
		if x * x + z * z < 64.0:
			continue
		if _road_at(x, z) == 1:
			continue
		if _slope_at(x, z) > max_slope:
			continue
		# Cek jarak Euclidean ke seluruh prop/pohon tetangga di bucket sekitar (anti-tumpuk lintas batas sel!)
		var bx: int = int(floorf(x / bucket_sz))
		var bz: int = int(floorf(z / bucket_sz))
		var too_close: bool = false
		for dxi in range(-r_cells, r_cells + 1):
			for dzi in range(-r_cells, r_cells + 1):
				var nb_key := Vector2i(bx + dxi, bz + dzi)
				if not _occ_pts.has(nb_key):
					continue
				var pts_arr: Array = _occ_pts[nb_key]
				for pt_v in pts_arr:
					var pv: Vector3 = pt_v
					var req: float = maxf(eff_sp, pv.z) if (eff_sp >= 5.5 and pv.z >= 5.5) else minf(eff_sp, pv.z)
					var dx_p: float = x - pv.x
					var dz_p: float = z - pv.y
					if dx_p * dx_p + dz_p * dz_p < req * req:
						too_close = true
						break
				if too_close:
					break
			if too_close:
				break
		if too_close:
			continue
		var key := Vector2i(bx, bz)
		if not _occ_pts.has(key):
			_occ_pts[key] = []
		(_occ_pts[key] as Array).append(Vector3(x, z, eff_sp))
		out.append(Vector3(x, h, z))
	return out

# peta mini untuk radar HUD
func make_radar_image() -> Image:
	var pal: Dictionary = cfg["pal"]
	var low: Color = (pal["g1"] as Color).darkened(0.12)
	var hi: Color = pal["high"]
	var wc: Color = pal["water"]
	var roadc: Color = pal["road"]
	var w: int = n_x + 1
	var img := Image.create(w, n_z + 1, false, Image.FORMAT_RGBA8)
	for iz in range(n_z + 1):
		for ix in range(w):
			var idx: int = iz * w + ix
			var h: float = heights[idx]
			var col: Color
			if h < water_y + 0.05:
				col = Color(wc.r, wc.g, wc.b, 1.0).darkened(0.1)
			else:
				col = low.lerp(hi, clampf((h - 0.2) / 4.5, 0.0, 1.0))
				if road[idx] == 1:
					col = col.lerp(roadc, 0.55)
			img.set_pixel(ix, iz, col)
	return img
