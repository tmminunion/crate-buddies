extends Node3D
# VictoryShowcase.gd — Panggung Selebrasi Kemenangan 3D Sinematik (BOOYAH / VICTORY / JUARA)
# Menampilkan 4 anggota skuad berkumpul di podium juara, menari/melompat merayakan kemenangan,
# piala emas berputar, lampu sorot, kembang api & konfeti 3D, serta kamera orbit sinematik!

const BuddyModel: PackedScene = preload("res://assets/models/buddy.glb")
const BuddyCosmetics = preload("res://scripts/BuddyCosmetics.gd")

const STAGE_ORIGIN := Vector3(0.0, 620.0, 0.0)

var _cam: Camera3D = null
var _buddies: Array = []       # {node, base_pos, phase, base_yaw}
var _trophy: Node3D = null
var _confetti: Array = []      # {node, vel, rot_v, life, max_life}
var _burst_t: float = 0.0
var _pulse_t: float = 0.0
var _t: float = 0.0
var _team_col: Color = Color(0.14, 0.52, 1.0)
var _accent_col: Color = Color(1.0, 0.84, 0.18)
var _rim_col: Color = Color(0.24, 0.90, 1.0)
var _firework_cols: Array = []
var _spin_boost: bool = false
var _pulse_rings: bool = false

const SHOWCASE_GROUP: String = "victory_showcase"

static func clear_all(host: Node) -> void:
	if host == null:
		return
	var to_free: Array = []
	if host.is_inside_tree():
		for n in host.get_tree().get_nodes_in_group(SHOWCASE_GROUP):
			if is_instance_valid(n):
				to_free.append(n)
	for ch in host.get_children():
		if is_instance_valid(ch) and ch.is_in_group(SHOWCASE_GROUP) and not to_free.has(ch):
			to_free.append(ch)
	for n in to_free:
		if n is Node3D:
			(n as Node3D).visible = false
			for c in n.get_children():
				if c is Camera3D:
					(c as Camera3D).current = false
		var p: Node = n.get_parent()
		if p != null:
			p.remove_child(n)
		n.queue_free()

static func hide_hud_except(overlay: Control) -> void:
	if overlay == null or overlay.get_parent() == null:
		return
	for ch in overlay.get_parent().get_children():
		if ch is CanvasItem and ch != overlay:
			(ch as CanvasItem).visible = false

static func restore_hud_except(overlay: Control) -> void:
	if overlay == null or overlay.get_parent() == null:
		return
	for ch in overlay.get_parent().get_children():
		if ch is CanvasItem and ch != overlay:
			(ch as CanvasItem).visible = true

static func launch(host: Node, team_col: Color = Color(0.14, 0.52, 1.0), accent_col: Color = Color(1.0, 0.84, 0.18), count: int = 4) -> Node3D:
	clear_all(host)
	var vs: Node3D = load("res://scripts/VictoryShowcase.gd").new()
	vs.name = "VictoryShowcaseStage"
	vs.add_to_group(SHOWCASE_GROUP)
	vs._team_col = team_col
	vs._accent_col = accent_col
	host.add_child(vs)
	vs._build_stage(maxi(1, mini(4, count)))
	return vs

func _build_stage(squad_count: int) -> void:
	position = STAGE_ORIGIN

	var rc: Node = get_node_or_null("/root/RankingClient")
	var player_loadout: Dictionary = rc.get_equipped_cosmetics() if (rc != null and rc.has_method("get_equipped_cosmetics")) else BuddyCosmetics.DEFAULT_LOADOUT
	var celeb_id: String = String(player_loadout.get("celeb", "celeb_classic"))
	var ctheme: Dictionary = BuddyCosmetics.celeb_theme(celeb_id)
	if celeb_id != "celeb_classic":
		_accent_col = ctheme.get("accent", _accent_col)
	_rim_col = ctheme.get("rim", _rim_col)
	_firework_cols = ctheme.get("firework_cols", [])
	_spin_boost = bool(ctheme.get("spin_boost", false))
	_pulse_rings = bool(ctheme.get("pulse_rings", false))

	# Panggung podium gelap metalik + cincin neon emas & cyan
	var base := MeshInstance3D.new()
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = 7.4; bcyl.bottom_radius = 8.4; bcyl.height = 1.2; bcyl.radial_segments = 48
	base.mesh = bcyl; base.position = Vector3(0, -0.6, 0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.07, 0.10, 0.18); bmat.metallic = 0.65; bmat.roughness = 0.28
	base.material_override = bmat
	add_child(base)

	var mid := MeshInstance3D.new()
	var mcyl := CylinderMesh.new()
	mcyl.top_radius = 4.8; mcyl.bottom_radius = 5.3; mcyl.height = 0.55; mcyl.radial_segments = 36
	mid.mesh = mcyl; mid.position = Vector3(0, 0.25, -0.3)
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(0.12, 0.17, 0.28); mmat.metallic = 0.55; mmat.roughness = 0.32
	mid.material_override = mmat
	add_child(mid)

	# Cincin neon emas & cyan
	for rd in [
		{"r": 7.5, "y": 0.05, "col": Color(0.18, 0.90, 1.0), "e": 2.2},
		{"r": 4.9, "y": 0.54, "col": _accent_col, "e": 2.6},
	]:
		var ring := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = float(rd["r"]) - 0.12
		tor.outer_radius = float(rd["r"]) + 0.12
		tor.rings = 48
		ring.mesh = tor; ring.position = Vector3(0, float(rd["y"]), 0)
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = rd["col"]; rmat.emission_enabled = true
		rmat.emission = rd["col"]; rmat.emission_energy_multiplier = float(rd["e"])
		ring.material_override = rmat
		add_child(ring)

	# 4 Pilar cahaya sorot belakang panggung
	for sx in [-4.5, -1.8, 1.8, 4.5]:
		var beam := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.35; cyl.bottom_radius = 0.14; cyl.height = 14.0
		beam.mesh = cyl; beam.position = Vector3(sx, 6.2, -4.6)
		beam.rotation.x = 0.18
		var bm := StandardMaterial3D.new()
		bm.albedo_color = Color(_accent_col.r, _accent_col.g, _accent_col.b, 0.16)
		bm.emission_enabled = true; bm.emission = _accent_col; bm.emission_energy_multiplier = 1.6
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		beam.material_override = bm
		add_child(beam)

	# Pencahayaan sinematik khusus panggung
	var key_l := OmniLight3D.new()
	key_l.position = Vector3(0, 6.5, 5.5)
	key_l.light_color = Color(1.0, 0.95, 0.85); key_l.light_energy = 4.2; key_l.omni_range = 28.0
	add_child(key_l)

	var rim_l := OmniLight3D.new()
	rim_l.position = Vector3(0, 5.5, -5.5)
	rim_l.light_color = _rim_col; rim_l.light_energy = 3.6; rim_l.omni_range = 24.0
	add_child(rim_l)

	# Piala Emas 3D melayang di belakang atas skuad
	_trophy = _build_trophy()
	_trophy.position = Vector3(0, 3.6, -2.1)
	_trophy.scale = Vector3(0.85, 0.85, 0.85)
	add_child(_trophy)

	# Kumpulkan skuad 4 pemain dalam formasi V juara!
	var slots: Array = [
		{"p": Vector3(0.0, 0.54, 1.0), "yaw": PI, "sc": 1.24, "ph": 0.0},
		{"p": Vector3(-2.2, 0.54, 0.0), "yaw": PI + 0.22, "sc": 1.10, "ph": 1.1},
		{"p": Vector3(2.2, 0.54, 0.0), "yaw": PI - 0.22, "sc": 1.10, "ph": 2.2},
		{"p": Vector3(0.0, 0.54, -1.3), "yaw": PI, "sc": 1.06, "ph": 3.3},
	]
	for i in range(squad_count):
		var sd: Dictionary = slots[i]
		var holder := Node3D.new()
		holder.position = sd["p"]
		holder.rotation.y = float(sd["yaw"])
		var m: Node3D = BuddyModel.instantiate()
		var sc: float = float(sd["sc"])
		m.scale = Vector3(sc, sc, sc)
		_tint_buddy(m, _team_col if i == 0 else _team_col.lightened(0.08 * float(i)), _accent_col)
		if i == 0:
			BuddyCosmetics.apply_to_buddy(m, m.find_child("Head", true, false) as Node3D, player_loadout)
		holder.add_child(m)
		add_child(holder)
		_buddies.append({
			"node": holder,
			"base_pos": sd["p"],
			"phase": float(sd["ph"]),
			"base_yaw": float(sd["yaw"]),
		})

	# Kamera sinematik khusus panggung
	_cam = Camera3D.new()
	_cam.fov = 44.0
	_cam.far = 200.0
	_cam.position = Vector3(0.0, 4.2, 10.5)
	add_child(_cam)
	_cam.current = true
	_cam.look_at(global_position + Vector3(0, 1.9, 0), Vector3.UP)

	# Ledakan konfeti & kembang api awal!
	_spawn_firework_burst(Vector3(-3.0, 4.0, -1.0))
	_spawn_firework_burst(Vector3(3.0, 4.2, -1.0))
	_spawn_firework_burst(Vector3(0.0, 5.2, -1.5))

func _build_trophy() -> Node3D:
	var root := Node3D.new()
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(1.0, 0.82, 0.16); gmat.metallic = 0.88; gmat.roughness = 0.18
	gmat.emission_enabled = true; gmat.emission = Color(1.0, 0.72, 0.10); gmat.emission_energy_multiplier = 0.65

	var cup := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.95; cm.bottom_radius = 0.38; cm.height = 1.35; cm.radial_segments = 20
	cup.mesh = cm; cup.position = Vector3(0, 0.75, 0); cup.material_override = gmat
	root.add_child(cup)

	var stem := MeshInstance3D.new()
	var sm := CylinderMesh.new(); sm.top_radius = 0.20; sm.bottom_radius = 0.30; sm.height = 0.75
	stem.mesh = sm; stem.position = Vector3(0, -0.15, 0); stem.material_override = gmat
	root.add_child(stem)

	var foot := MeshInstance3D.new()
	var fm := BoxMesh.new(); fm.size = Vector3(1.1, 0.32, 1.1)
	foot.mesh = fm; foot.position = Vector3(0, -0.62, 0)
	var fmat := StandardMaterial3D.new(); fmat.albedo_color = Color(0.14, 0.16, 0.22); fmat.metallic = 0.5
	foot.material_override = fmat
	root.add_child(foot)

	for sx in [-0.95, 0.95]:
		var handle := MeshInstance3D.new()
		var hm := TorusMesh.new(); hm.inner_radius = 0.22; hm.outer_radius = 0.34; hm.rings = 16
		handle.mesh = hm; handle.position = Vector3(sx, 0.85, 0); handle.rotation.x = PI * 0.5
		handle.material_override = gmat
		root.add_child(handle)
	return root

func _tint_buddy(node: Node, tcol: Color, gcol: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			return
		for si in range(mi.mesh.get_surface_count()):
			var m: Material = mi.get_active_material(si)
			if m is StandardMaterial3D:
				var nm: StandardMaterial3D = (m as StandardMaterial3D).duplicate()
				if m.resource_name.contains("Body") or m.resource_name.contains("Team"):
					nm.albedo_color = tcol
				elif m.resource_name.contains("Glow"):
					nm.albedo_color = gcol; nm.emission_enabled = true; nm.emission = gcol; nm.emission_energy_multiplier = 1.6
				mi.set_surface_override_material(si, nm)
	for ch in node.get_children():
		_tint_buddy(ch, tcol, gcol)

func _spawn_firework_burst(origin: Vector3) -> void:
	var cols: Array = _firework_cols if not _firework_cols.is_empty() else [
		Color(1.0, 0.84, 0.16), Color(0.20, 0.94, 1.0),
		Color(1.0, 0.32, 0.58), Color(0.24, 0.96, 0.48), Color(1.0, 0.56, 0.14)
	]
	for _i in range(18):
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(0.18, 0.18, 0.05)
		mi.mesh = bm; mi.position = origin
		var col: Color = cols[randi() % cols.size()]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col; mat.emission_enabled = true; mat.emission = col; mat.emission_energy_multiplier = 1.8
		mi.material_override = mat
		add_child(mi)
		var ang: float = randf() * TAU
		var spd: float = randf_range(2.2, 5.8)
		_confetti.append({
			"node": mi,
			"vel": Vector3(cos(ang) * spd, randf_range(3.2, 7.0), sin(ang) * spd),
			"rot_v": Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8)),
			"life": randf_range(1.6, 2.8),
		})

func _spawn_pulse_ring() -> void:
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 1.6
	tor.outer_radius = 1.85
	tor.rings = 32
	ring.mesh = tor
	ring.position = Vector3(0.0, 0.62, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(_accent_col.r, _accent_col.g, _accent_col.b, 0.85)
	rmat.emission_enabled = true
	rmat.emission = _accent_col
	rmat.emission_energy_multiplier = 2.4
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = rmat
	add_child(ring)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector3(4.2, 1.0, 4.2), 0.95).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(rmat, "albedo_color:a", 0.0, 0.95)
	tw.tween_callback(ring.queue_free)

func _process(delta: float) -> void:
	_t += delta
	_burst_t -= delta
	if _burst_t <= 0.0:
		_burst_t = 0.85
		_spawn_firework_burst(Vector3(randf_range(-4.0, 4.0), randf_range(3.6, 5.6), randf_range(-2.2, 1.0)))

	if _pulse_rings:
		_pulse_t -= delta
		if _pulse_t <= 0.0:
			_pulse_t = 1.1
			_spawn_pulse_ring()

	# Animasi selebrasi lompat & goyang skuad
	for bi in range(_buddies.size()):
		var b: Dictionary = _buddies[bi]
		var nd: Node3D = b["node"]
		var bp: Vector3 = b["base_pos"]
		var ph: float = float(b["phase"])
		var jump_y: float = absf(sin(_t * 4.6 + ph)) * 0.95
		nd.position = Vector3(bp.x, bp.y + jump_y, bp.z)
		if _spin_boost and bi == 0:
			nd.rotation.y = float(b["base_yaw"]) + _t * 2.2
		else:
			nd.rotation.y = float(b["base_yaw"]) + sin(_t * 3.2 + ph) * 0.42
		nd.rotation.z = sin(_t * 4.6 + ph) * 0.14

	# Piala berputar & melayang
	if _trophy != null:
		_trophy.rotation.y = _t * 1.4
		_trophy.position.y = 3.6 + sin(_t * 2.6) * 0.22

	# Update partikel konfeti & kembang api
	var keep: Array = []
	for cf in _confetti:
		var nd: Node3D = cf["node"]
		var vel: Vector3 = cf["vel"]
		vel.y -= 6.8 * delta
		cf["vel"] = vel
		nd.position += vel * delta
		var rv: Vector3 = cf["rot_v"]
		nd.rotation += rv * delta
		cf["life"] = float(cf["life"]) - delta
		if float(cf["life"]) <= 0.0:
			nd.queue_free()
		else:
			keep.append(cf)
	_confetti = keep

	# Kamera orbit sinematik halus
	if _cam != null:
		var orbit_a: float = sin(_t * 0.45) * 0.55
		var dist: float = 11.0 - minf(1.2, _t * 0.4)
		_cam.position = Vector3(sin(orbit_a) * dist, 3.6 + sin(_t * 0.7) * 0.35, cos(orbit_a) * dist)
		_cam.look_at(global_position + Vector3(0, 1.65, -0.2), Vector3.UP)
