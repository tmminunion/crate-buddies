extends Node3D

const FLOOR_TEX: Texture2D = preload("res://assets/arenas/survival_floor.png")
# ArenaEvents.gd — bikin arena Survival Wave terasa hidup:
#  * lingkaran arena dinamis (radius berubah per wave: luas / menyempit / inti / berdenyut)
#  * lingkaran bahaya (meledak), lingkaran heal, lingkaran rapid-fire
#  * 4 portal musuh yang berputar & berdenyut, serta kilat saat musuh muncul
#  * efek ledakan, serpihan, bekas hangus, angka damage melayang, partikel debu cahaya
#  * inti piala berdenyut dengan cincin orbit dan lampu
# Dipasang oleh SurvivalMode.gd; semua data pertempuran dibaca dari `host`.

var host: Node3D = null

const PATTERNS: Array = [
	{"name": "ARENA LUAS", "r": 34.0, "pulse": 0.0},
	{"name": "ARENA MENYEMPIT", "r": 27.0, "pulse": 0.0},
	{"name": "ARENA INTI", "r": 21.0, "pulse": 0.0},
	{"name": "ARENA BERDENYUT", "r": 29.0, "pulse": 4.5},
]

var arena_r: float = 34.0
var _target_r: float = 34.0
var _pulse_amp: float = 0.0
var _t: float = 0.0
var _max_r: float = 34.0
var _core_max: float = 400.0

var _rim: MeshInstance3D = null
var _danger_disc: MeshInstance3D = null
var _danger_mat: StandardMaterial3D = null
var _safe_disc: MeshInstance3D = null
var _portals: Array = []      # {root, ring, disc, flash}
var _zones: Array = []        # lingkaran bahaya / heal / rapid
var _fx: Array = []           # efek sementara
var _zone_cd: float = 6.0
var _core_light: OmniLight3D = null
var _core_orbit: Node3D = null
var _core_crystal: MeshInstance3D = null
var _shake: float = 0.0

# ------------------------------------------------------------------ pembangunan
func setup(h: Node3D, max_r: float, rim: MeshInstance3D, floor_col: Color, core_max: float) -> void:
	host = h
	_core_max = core_max
	_max_r = max_r
	arena_r = max_r
	_target_r = max_r
	_rim = rim

	# lantai bahaya merah di bawah, lantai aman (warna lantai) di atasnya yang mengecil/membesar
	var dm := CylinderMesh.new()
	dm.top_radius = max_r + 1.6
	dm.bottom_radius = max_r + 1.6
	dm.height = 0.04
	dm.radial_segments = 48
	_danger_disc = MeshInstance3D.new()
	_danger_disc.mesh = dm
	_danger_disc.position = Vector3(0, 0.03, 0)
	_danger_mat = StandardMaterial3D.new()
	_danger_mat.albedo_color = Color(0.55, 0.06, 0.08)
	_danger_mat.emission_enabled = true
	_danger_mat.emission = Color(1.0, 0.16, 0.10)
	_danger_mat.emission_energy_multiplier = 0.0
	_danger_disc.material_override = _danger_mat
	_danger_disc.visible = false
	add_child(_danger_disc)

	var sm := CylinderMesh.new()
	sm.top_radius = max_r
	sm.bottom_radius = max_r
	sm.height = 0.04
	sm.radial_segments = 48
	_safe_disc = MeshInstance3D.new()
	_safe_disc.mesh = sm
	_safe_disc.position = Vector3(0, 0.05, 0)
	var smat := StandardMaterial3D.new()
	smat.albedo_texture = FLOOR_TEX
	smat.albedo_color = Color(0.82, 0.88, 0.96).lerp(floor_col, 0.52)
	smat.roughness = 0.48
	smat.metallic = 0.28
	smat.uv1_triplanar = true
	smat.uv1_world_triplanar = true
	smat.uv1_scale = Vector3(1.0 / 22.0, 1.0 / 22.0, 1.0 / 22.0)
	_safe_disc.material_override = smat
	_safe_disc.visible = false
	add_child(_safe_disc)

	_build_portals()
	_build_core_life()
	_build_ambient()

func _emit_mat(col: Color, energy: float, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	if alpha < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _build_portals() -> void:
	for i in range(4):
		var root := Node3D.new()
		add_child(root)
		var ring_mesh := TorusMesh.new()
		ring_mesh.inner_radius = 1.4
		ring_mesh.outer_radius = 1.75
		var ring := MeshInstance3D.new()
		ring.mesh = ring_mesh
		ring.position = Vector3(0, 0.3, 0)
		ring.material_override = _emit_mat(Color(1.0, 0.22, 0.28), 1.6)
		root.add_child(ring)
		var disc_mesh := CylinderMesh.new()
		disc_mesh.top_radius = 1.4
		disc_mesh.bottom_radius = 1.4
		disc_mesh.height = 0.05
		disc_mesh.radial_segments = 20
		var disc := MeshInstance3D.new()
		disc.mesh = disc_mesh
		disc.position = Vector3(0, 0.34, 0)
		disc.material_override = _emit_mat(Color(1.0, 0.30, 0.18), 1.2, 0.45)
		root.add_child(disc)
		# tiang cahaya tipis supaya portal terlihat dari jauh
		var beam_mesh := CylinderMesh.new()
		beam_mesh.top_radius = 0.12
		beam_mesh.bottom_radius = 0.5
		beam_mesh.height = 6.0
		beam_mesh.radial_segments = 8
		var beam := MeshInstance3D.new()
		beam.mesh = beam_mesh
		beam.position = Vector3(0, 3.2, 0)
		beam.material_override = _emit_mat(Color(1.0, 0.25, 0.25), 1.0, 0.16)
		root.add_child(beam)
		_portals.append({"root": root, "ring": ring, "disc": disc, "flash": 0.0})
	_place_portals()

func _place_portals() -> void:
	for i in range(_portals.size()):
		var a: float = float(i) * PI * 0.5 + _t * 0.05
		var r: float = arena_r - 2.2
		(_portals[i]["root"] as Node3D).position = Vector3(cos(a) * r, 0.0, sin(a) * r)

func _build_core_life() -> void:
	var core: Node3D = host.get("_core_node")
	if core == null:
		return
	if core.get_child_count() > 1:
		_core_crystal = core.get_child(1) as MeshInstance3D
	_core_light = OmniLight3D.new()
	_core_light.position = Vector3(0, 3.0, 0)
	_core_light.light_color = Color(1.0, 0.82, 0.30)
	_core_light.omni_range = 14.0
	_core_light.light_energy = 1.4
	core.add_child(_core_light)
	_core_orbit = Node3D.new()
	_core_orbit.position = Vector3(0, 2.2, 0)
	core.add_child(_core_orbit)
	for k in range(2):
		var tm := TorusMesh.new()
		tm.inner_radius = 1.65 + float(k) * 0.3
		tm.outer_radius = tm.inner_radius + 0.07
		tm.rings = 32
		var tr := MeshInstance3D.new()
		tr.mesh = tm
		tr.rotation_degrees = Vector3(70.0 * float(k + 1), 0.0, 35.0 * float(k))
		tr.material_override = _emit_mat(Color(1.0, 0.80, 0.22), 1.6)
		_core_orbit.add_child(tr)

func _build_ambient() -> void:
	var p := CPUParticles3D.new()
	p.amount = 48
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = _max_r * 0.9
	p.position = Vector3(0, 3.5, 0)
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.9
	var sm := SphereMesh.new()
	sm.radius = 0.09
	sm.height = 0.18
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = _emit_mat(Color(1.0, 0.92, 0.55), 2.2)
	p.mesh = sm
	add_child(p)

# ------------------------------------------------------------------ API untuk SurvivalMode
func on_wave(w: int, is_boss: bool) -> String:
	var idx: int = (w - 1) % PATTERNS.size()
	var pat: Dictionary = PATTERNS[idx]
	var r: float = float(pat["r"])
	if is_boss:
		r = maxf(r, 28.0)   # arena tidak terlalu sempit saat boss
	_target_r = minf(r, _max_r)
	_pulse_amp = float(pat["pulse"]) if not is_boss else 0.0
	_zone_cd = minf(_zone_cd, 3.0)
	return String(pat["name"])

func pick_spawn() -> Vector3:
	if _portals.is_empty():
		return Vector3(arena_r - 2.4, 0.0, 0.0)
	var i: int = randi() % _portals.size()
	_portals[i]["flash"] = 1.0
	var p: Vector3 = (_portals[i]["root"] as Node3D).position
	return p + Vector3(randf_range(-1.6, 1.6), 0.0, randf_range(-1.6, 1.6))

func get_shake() -> float:
	return _shake

func add_shake(a: float) -> void:
	_shake = minf(1.2, maxf(_shake, a))

# ------------------------------------------------------------------ efek
func _trim_fx() -> void:
	if _fx.size() > 90:
		var old: Dictionary = _fx.pop_front()
		if is_instance_valid(old["node"]):
			(old["node"] as Node3D).queue_free()

func _push_fx(node: Node3D, vel: Vector3, life: float, grow: float, gravity: float, mat: StandardMaterial3D, base_alpha: float) -> void:
	_trim_fx()
	add_child(node)
	_fx.append({"node": node, "vel": vel, "life": life, "max": life, "grow": grow, "grav": gravity, "mat": mat, "alpha": base_alpha})

func burst(pos: Vector3, big: bool, col: Color) -> void:
	var sph := SphereMesh.new()
	sph.radius = 0.5
	sph.height = 1.0
	sph.radial_segments = 10
	sph.rings = 5
	var m1: StandardMaterial3D = _emit_mat(col, 2.6, 0.8)
	var core := MeshInstance3D.new()
	core.mesh = sph
	core.material_override = m1
	core.position = Vector3(pos.x, 0.9, pos.z)
	var life: float = 0.7 if big else 0.4
	_push_fx(core, Vector3.ZERO, life, 7.0 if big else 3.6, 0.0, m1, 0.8)
	var n: int = 10 if big else 5
	var cube := BoxMesh.new()
	cube.size = Vector3(0.28, 0.28, 0.28)
	for i in range(n):
		var m2: StandardMaterial3D = _emit_mat(col, 1.8, 1.0)
		var d := MeshInstance3D.new()
		d.mesh = cube
		d.material_override = m2
		d.position = Vector3(pos.x, 0.8, pos.z)
		d.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		var ang: float = randf() * TAU
		var spd: float = randf_range(3.0, 8.0) * (1.4 if big else 1.0)
		_push_fx(d, Vector3(cos(ang) * spd, randf_range(4.0, 8.0), sin(ang) * spd), 0.8, -0.6, 22.0, m2, 1.0)
	add_shake(0.5 if big else 0.12)

func scorch(pos: Vector3, radius: float) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.03
	cm.radial_segments = 24
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.04, 0.03, 0.03, 0.7)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var d := MeshInstance3D.new()
	d.mesh = cm
	d.material_override = m
	d.position = Vector3(pos.x, 0.09, pos.z)
	_push_fx(d, Vector3.ZERO, 6.0, 0.0, 0.0, m, 0.7)

func popup(pos: Vector3, text: String, col: Color) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 40
	lbl.outline_size = 8
	lbl.modulate = col
	lbl.no_depth_test = true
	lbl.position = pos + Vector3(randf_range(-0.4, 0.4), 2.3, randf_range(-0.4, 0.4))
	_trim_fx()
	add_child(lbl)
	_fx.append({"node": lbl, "vel": Vector3(0, 2.6, 0), "life": 0.8, "max": 0.8, "grow": 0.0, "grav": 0.0, "mat": null, "alpha": 1.0})

# ------------------------------------------------------------------ lingkaran bahaya / heal / rapid
func _spawn_zone() -> void:
	var w: int = int(host.get("_wave"))
	var roll: float = randf()
	var kind: String = "blast"
	if roll > 0.72:
		kind = "haste"
	elif roll > 0.45:
		kind = "heal"
	var radius: float = 4.6 if kind == "blast" else 3.8
	var lim: float = maxf(6.0, arena_r - radius - 2.0)
	var pos := Vector3.ZERO
	var allies: Array = host.get("_allies")
	for i in range(12):
		var ang: float = randf() * TAU
		var rr: float = randf_range(6.0, lim)
		pos = Vector3(cos(ang) * rr, 0.0, sin(ang) * rr)
		# blast sering diarahkan ke dekat pemain agar jadi jebakan taktis
		if kind == "blast" and randf() < 0.6 and not allies.is_empty():
			var p0: Dictionary = allies[0]
			if float(p0["hp"]) > 0.0:
				var pp: Vector3 = p0["pos"]
				pos = Vector3(pp.x + randf_range(-5.0, 5.0), 0.0, pp.z + randf_range(-5.0, 5.0))
				var pr: float = Vector2(pos.x, pos.z).length()
				if pr > lim:
					pos = Vector3(pos.x / pr * lim, 0.0, pos.z / pr * lim)
		if Vector2(pos.x, pos.z).length() > 5.0:
			break

	var col: Color = Color(1.0, 0.18, 0.14)
	var label: String = "BAHAYA!"
	var dur: float = 2.8
	if kind == "heal":
		col = Color(0.20, 0.96, 0.46)
		label = "HEAL"
		dur = 10.0
	elif kind == "haste":
		col = Color(1.0, 0.80, 0.16)
		label = "RAPID FIRE"
		dur = 10.0
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var dm := CylinderMesh.new()
	dm.top_radius = radius
	dm.bottom_radius = radius
	dm.height = 0.05
	dm.radial_segments = 32
	var disc := MeshInstance3D.new()
	disc.mesh = dm
	disc.position = Vector3(0, 0.12, 0)
	var disc_mat: StandardMaterial3D = _emit_mat(col, 1.0, 0.28)
	disc.material_override = disc_mat
	root.add_child(disc)
	var tm := TorusMesh.new()
	tm.inner_radius = radius - 0.12
	tm.outer_radius = radius + 0.12
	tm.rings = 36
	tm.ring_segments = 6
	var rim := MeshInstance3D.new()
	rim.mesh = tm
	rim.position = Vector3(0, 0.16, 0)
	var rim_mat: StandardMaterial3D = _emit_mat(col, 2.2)
	rim.material_override = rim_mat
	root.add_child(rim)
	var lbl := Label3D.new()
	lbl.text = label
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 44
	lbl.outline_size = 8
	lbl.modulate = col
	lbl.no_depth_test = true
	lbl.position = Vector3(0, 2.4, 0)
	root.add_child(lbl)
	_zones.append({"root": root, "disc": disc, "disc_mat": disc_mat, "rim": rim, "rim_mat": rim_mat, "lbl": lbl,
		"kind": kind, "pos": pos, "radius": radius, "life": dur, "max": dur, "col": col})
	if kind == "blast" and w >= 2:
		host.call("_show_banner", "LINGKARAN MERAH! JAUHI / PANCING MUSUH MASUK!")
	elif kind == "heal":
		host.call("_show_banner", "LINGKARAN HIJAU: berdiri di dalamnya untuk heal")
	elif kind == "haste":
		host.call("_show_banner", "LINGKARAN EMAS: tembakan jadi lebih cepat")

func _update_zones(delta: float) -> void:
	var keep: Array = []
	var allies: Array = host.get("_allies")
	var enemies: Array = host.get("_enemies")
	for z in _zones:
		var zd: Dictionary = z
		zd["life"] = float(zd["life"]) - delta
		var life: float = float(zd["life"])
		var maxl: float = float(zd["max"])
		var zpos: Vector3 = zd["pos"]
		var rad: float = float(zd["radius"])
		var kind: String = String(zd["kind"])
		var root: Node3D = zd["root"]
		var rim_mat: StandardMaterial3D = zd["rim_mat"]
		var disc_mat: StandardMaterial3D = zd["disc_mat"]
		var lbl: Label3D = zd["lbl"]
		if kind == "blast":
			var prog: float = 1.0 - clampf(life / maxl, 0.0, 1.0)
			var pulse: float = 0.5 + 0.5 * sin(_t * (8.0 + prog * 20.0))
			rim_mat.emission_energy_multiplier = 1.4 + pulse * 3.0
			disc_mat.albedo_color.a = 0.18 + prog * 0.45
			(zd["rim"] as Node3D).scale = Vector3.ONE * (1.0 + (1.0 - prog) * 0.12)
			lbl.text = "BAHAYA! %.1f" % maxf(life, 0.0)
			if life <= 0.0:
				_detonate(zpos, rad, allies, enemies)
				root.queue_free()
				continue
		else:
			var fade: float = clampf(life / 1.5, 0.0, 1.0)
			rim_mat.emission_energy_multiplier = (1.4 + 0.8 * sin(_t * 4.0)) * fade
			disc_mat.albedo_color.a = 0.22 * fade + 0.06
			lbl.modulate.a = fade
			for a in allies:
				var ad: Dictionary = a
				if float(ad["hp"]) <= 0.0:
					continue
				var ap: Vector3 = ad["pos"]
				if Vector2(ap.x - zpos.x, ap.z - zpos.z).length() <= rad:
					if kind == "heal":
						ad["hp"] = minf(float(ad["max_hp"]), float(ad["hp"]) + 16.0 * delta)
					else:
						ad["rapid_t"] = maxf(float(ad["rapid_t"]), 0.6)
			if life <= 0.0:
				root.queue_free()
				continue
		keep.append(zd)
	_zones = keep

func _detonate(zpos: Vector3, rad: float, allies: Array, enemies: Array) -> void:
	burst(zpos, true, Color(1.0, 0.36, 0.12))
	scorch(zpos, rad * 0.9)
	host.call("_play_sfx", "explosion", 0.0)
	var hit_player: bool = false
	for a in allies:
		var ad: Dictionary = a
		if float(ad["hp"]) <= 0.0:
			continue
		var ap: Vector3 = ad["pos"]
		var dv := Vector3(ap.x - zpos.x, 0.0, ap.z - zpos.z)
		if dv.length() <= rad:
			ad["hp"] = maxf(0.0, float(ad["hp"]) - 42.0)
			if dv.length_squared() > 0.01:
				ad["pos"] = ap + dv.normalized() * 3.5
			popup(ap, "-42", Color(1.0, 0.4, 0.3))
			if float(ad["hp"]) <= 0.0:
				(ad["node"] as Node3D).visible = false
			if bool(ad["is_player"]):
				hit_player = true
	for e in enemies:
		var ed: Dictionary = e
		var ep: Vector3 = ed["pos"]
		if Vector2(ep.x - zpos.x, ep.z - zpos.z).length() <= rad + 0.6:
			var dmg: float = 95.0 + float(host.get("_wave")) * 4.0
			ed["hp"] = float(ed["hp"]) - dmg
			popup(ep, "%d" % int(dmg), Color(1.0, 0.86, 0.2))
	if hit_player:
		add_shake(0.9)

# ------------------------------------------------------------------ tiap frame
func tick(delta: float) -> void:
	_t += delta
	# radius arena mendekati target (dan berdenyut bila pola berdenyut)
	var goal: float = _target_r
	if _pulse_amp > 0.0:
		goal = _target_r + sin(_t * 0.9) * _pulse_amp
	goal = clampf(goal, 18.0, _max_r)
	arena_r = move_toward(arena_r, goal, 5.0 * delta)
	var ratio: float = arena_r / _max_r
	var shrunk: bool = ratio < 0.985
	_danger_disc.visible = shrunk
	_safe_disc.visible = shrunk
	_safe_disc.scale = Vector3(ratio, 1.0, ratio)
	_danger_mat.emission_energy_multiplier = (0.6 + 0.4 * sin(_t * 3.0)) if shrunk else 0.0
	if _rim != null:
		_rim.scale = Vector3(ratio, 1.0, ratio)
	_place_portals()

	# portal hidup
	for i in range(_portals.size()):
		var pd: Dictionary = _portals[i]
		pd["flash"] = maxf(0.0, float(pd["flash"]) - delta * 2.2)
		var fl: float = float(pd["flash"])
		var ring: Node3D = pd["ring"]
		ring.rotation.y += delta * 2.4
		ring.scale = Vector3.ONE * (1.0 + 0.06 * sin(_t * 3.0 + float(i)) + fl * 0.45)
		var disc: MeshInstance3D = pd["disc"]
		var dmat: StandardMaterial3D = disc.material_override as StandardMaterial3D
		dmat.emission_energy_multiplier = 1.0 + fl * 3.0
		disc.scale = Vector3.ONE * (1.0 + fl * 0.35)

	# inti piala hidup
	var hp_ratio: float = clampf(float(host.get("_core_hp")) / maxf(_core_max, 1.0), 0.0, 1.0)
	if _core_crystal != null and is_instance_valid(_core_crystal):
		var beat: float = 1.0 + 0.07 * sin(_t * (3.0 + (1.0 - hp_ratio) * 8.0))
		_core_crystal.scale = Vector3.ONE * beat
		_core_crystal.position.y = 2.2 + 0.18 * sin(_t * 1.8)
		var cm: StandardMaterial3D = _core_crystal.material_override as StandardMaterial3D
		if cm != null:
			cm.emission = Color(1.0, 0.12, 0.08).lerp(Color(1.0, 0.72, 0.12), hp_ratio)
			cm.albedo_color = Color(1.0, 0.30, 0.20).lerp(Color(1.0, 0.82, 0.16), hp_ratio)
	if _core_light != null:
		_core_light.light_energy = 1.2 + 0.5 * sin(_t * 3.0)
		_core_light.light_color = Color(1.0, 0.25, 0.15).lerp(Color(1.0, 0.82, 0.30), hp_ratio)
	if _core_orbit != null:
		_core_orbit.rotation.y += delta * 1.6
		_core_orbit.rotation.x = sin(_t * 0.7) * 0.25

	# jadwal lingkaran (mulai wave 2, makin sering saat wave naik)
	var w: int = int(host.get("_wave"))
	if w >= 2 and not bool(host.get("_game_over")):
		_zone_cd -= delta
		if _zone_cd <= 0.0 and _zones.size() < 3:
			_zone_cd = maxf(5.0, 12.0 - float(w) * 0.6) + randf() * 3.0
			_spawn_zone()
	_update_zones(delta)

	# efek sementara
	var keep: Array = []
	for f in _fx:
		var fd: Dictionary = f
		var node: Node3D = fd["node"] as Node3D
		if node == null or not is_instance_valid(node):
			continue
		fd["life"] = float(fd["life"]) - delta
		var life: float = float(fd["life"])
		if life <= 0.0:
			node.queue_free()
			continue
		var frac: float = clampf(life / float(fd["max"]), 0.0, 1.0)
		var vel: Vector3 = fd["vel"]
		vel.y -= float(fd["grav"]) * delta
		fd["vel"] = vel
		node.position += vel * delta
		var grow: float = float(fd["grow"])
		if grow != 0.0:
			var s: float = maxf(0.05, node.scale.x + grow * delta)
			node.scale = Vector3.ONE * s
		var fm: StandardMaterial3D = fd["mat"] as StandardMaterial3D
		if fm != null:
			var c: Color = fm.albedo_color
			c.a = float(fd["alpha"]) * frac
			fm.albedo_color = c
			fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		elif node is Label3D:
			(node as Label3D).modulate.a = frac
		keep.append(fd)
	_fx = keep

	_shake = maxf(0.0, _shake - delta * 2.4)
