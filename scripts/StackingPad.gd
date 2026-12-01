extends Node3D

const CrateScript: Script = preload("res://scripts/Crate.gd")

const BazookaModel: PackedScene = preload("res://assets/models/bazooka.glb")
const MiniTankModel: PackedScene = preload("res://assets/models/mini_tank.glb")
const TeamColors = preload("res://scripts/TeamColors.gd")

var team: int = 0
var team_color: Color = Color(-1, -1, -1)  # diisi Main; (-1) = pakai warna bawaan
var crates: Array = []

const MAX_CRATES: int = 4
const SLOT_OFFSETS: Array[Vector3] = [
	Vector3(-0.7, 0.12, -0.7),
	Vector3(0.7, 0.12, -0.7),
	Vector3(-0.7, 0.12, 0.7),
	Vector3(0.7, 0.12, 0.7),
]

# Role rakitan per level power: waktu loading & hasil
const RECIPES: Dictionary = {
	1: {"kind": "pistol", "name": "PISTOL", "time": 5.0, "col": Color(0.25, 0.90, 1.0)},
	2: {"kind": "bazooka", "name": "BAZOOKA", "time": 10.0, "col": Color(1.0, 0.52, 0.15)},
	3: {"kind": "heavy", "name": "HEAVY + BUDDY", "time": 15.0, "col": Color(1.0, 0.80, 0.15)},
	4: {"kind": "tank", "name": "MINI TANK", "time": 20.0, "col": Color(0.95, 0.35, 1.0)},
}

# Status rakitan berjalan (loading) & hasil siap ambil
var is_building: bool = false
var build_power: int = 0
var build_total: float = 0.0
var build_left: float = 0.0
var ready_item: String = "" # "", "pistol", "bazooka", "heavy", "tank"
var net_slave: bool = false  # Mabar Tamu: pad hanya cermin dari Host (tidak merakit/menyelesaikan sendiri)

var _label: Label3D
var _prog_bg: MeshInstance3D
var _prog_fill: MeshInstance3D
var _prog_fill_mat: StandardMaterial3D
var _scan_ring: MeshInstance3D
var _ready_root: Node3D
var _ready_aura: MeshInstance3D
var _anim_t: float = 0.0

func _ready() -> void:
	add_to_group("stacking_pads")
	_build_visual()

func _build_visual() -> void:
	var pad_mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(3.4, 0.18, 3.4)
	pad_mesh.mesh = box
	pad_mesh.position = Vector3(0, 0.09, 0)

	var team_col: Color = team_color if team_color.r >= 0.0 else (Color(0.09, 0.20, 0.50) if team == 0 else Color(1.0, 0.28, 0.28))
	var mat := StandardMaterial3D.new()
	mat.albedo_color = team_col * 0.45
	mat.emission_enabled = true
	mat.emission = team_col
	mat.emission_energy_multiplier = 0.28
	pad_mesh.material_override = mat
	add_child(pad_mesh)

	var tile_mat := StandardMaterial3D.new()
	tile_mat.albedo_color = team_col
	tile_mat.emission_enabled = true
	tile_mat.emission = team_col
	tile_mat.emission_energy_multiplier = 0.42

	for offset in SLOT_OFFSETS:
		var tile := MeshInstance3D.new()
		var tb := BoxMesh.new()
		tb.size = Vector3(1.18, 0.05, 1.18)
		tile.mesh = tb
		tile.position = Vector3(offset.x, 0.19, offset.z)
		tile.material_override = tile_mat
		add_child(tile)

	# Holographic scan ring while crafting
	_scan_ring = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 1.55
	tor.outer_radius = 1.72
	_scan_ring.mesh = tor
	_scan_ring.position = Vector3(0, 0.35, 0)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.20, 0.94, 1.0, 0.85)
	smat.emission_enabled = true
	smat.emission = Color(0.18, 0.90, 1.0)
	smat.emission_energy_multiplier = 1.6
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_scan_ring.material_override = smat
	_scan_ring.visible = false
	add_child(_scan_ring)

	# 3D Progress Bar above pad (visible during loading countdown)
	_prog_bg = MeshInstance3D.new()
	var pbg := BoxMesh.new()
	pbg.size = Vector3(2.8, 0.24, 0.12)
	_prog_bg.mesh = pbg
	_prog_bg.position = Vector3(0, 3.05, 0)
	var bg_mat := StandardMaterial3D.new()
	bg_mat.albedo_color = Color(0.06, 0.08, 0.14)
	_prog_bg.material_override = bg_mat
	_prog_bg.visible = false
	add_child(_prog_bg)

	_prog_fill = MeshInstance3D.new()
	var pfm := BoxMesh.new()
	pfm.size = Vector3(2.68, 0.28, 0.16)
	_prog_fill.mesh = pfm
	_prog_fill.position = Vector3(0, 3.05, 0)
	_prog_fill_mat = StandardMaterial3D.new()
	_prog_fill_mat.albedo_color = Color(0.18, 0.94, 1.0)
	_prog_fill_mat.emission_enabled = true
	_prog_fill_mat.emission = Color(0.18, 0.94, 1.0)
	_prog_fill_mat.emission_energy_multiplier = 1.2
	_prog_fill.material_override = _prog_fill_mat
	_prog_fill.visible = false
	add_child(_prog_fill)

	# Ready item showcase root (physical 3D weapon or Mini Tank spawned on the pad)
	_ready_root = Node3D.new()
	_ready_root.position = Vector3(0, 0.24, 0)
	add_child(_ready_root)

	_ready_aura = MeshInstance3D.new()
	var ator := TorusMesh.new()
	ator.inner_radius = 1.35
	ator.outer_radius = 1.56
	_ready_aura.mesh = ator
	_ready_aura.position = Vector3(0, 0.24, 0)
	var amat := StandardMaterial3D.new()
	amat.albedo_color = Color(1.0, 0.88, 0.20, 0.88)
	amat.emission_enabled = true
	amat.emission = Color(1.0, 0.82, 0.15)
	amat.emission_energy_multiplier = 1.5
	amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ready_aura.material_override = amat
	_ready_aura.visible = false
	add_child(_ready_aura)

	_label = Label3D.new()
	_label.text = "PAD 0/4"
	_label.position = Vector3(0, 2.55, 0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 42
	_label.modulate = Color(1, 1, 1)
	_label.outline_size = 8
	add_child(_label)

func _physics_process(delta: float) -> void:
	_anim_t += delta

	# 1. Active crafting countdown
	if is_building:
		build_left = maxf(0.0, build_left - delta)
		var progress: float = 1.0 - (build_left / maxf(build_total, 0.01))
		if _prog_fill != null:
			_prog_fill.scale.x = clampf(progress, 0.02, 1.0)
		if _scan_ring != null:
			_scan_ring.visible = true
			_scan_ring.position.y = 0.28 + (sin(_anim_t * 4.5) * 0.5 + 0.5) * 1.45
			_scan_ring.rotation.y += delta * 2.2
		# Gently pulse crates on pad while crafting
		for c in crates:
			if is_instance_valid(c):
				c.rotation.y += delta * 1.8
		var rec: Dictionary = RECIPES[clampi(build_power, 1, 4)]
		_label.text = "MERAKIT %s... %.1fs" % [String(rec["name"]), build_left]
		_label.modulate = rec["col"]
		if build_left <= 0.0 and not net_slave:
			_finish_build()
		return

	# 2. Ready item showcase + auto-pickup when ally walks over pad
	if ready_item != "":
		if _ready_aura != null:
			_ready_aura.visible = true
			var pulse: float = 1.0 + sin(_anim_t * 4.0) * 0.08
			_ready_aura.scale = Vector3(pulse, 1.0, pulse)
		if _ready_root != null:
			_ready_root.rotation.y += delta * (0.9 if ready_item == "tank" else 2.2)
			if ready_item != "tank":
				_ready_root.position.y = 1.05 + sin(_anim_t * 3.2) * 0.16
			else:
				_ready_root.position.y = 0.22

		# Auto-pickup for ally walking onto pad
		for u in get_tree().get_nodes_in_group("units"):
			if not is_instance_valid(u) or u.is_dead or u.team != team:
				continue
			if net_slave and (not u.is_player_controlled or u.is_remote_player):
				continue   # Tamu: hanya unit milik sendiri yang boleh mengambil secara lokal
			if u.is_tank or u.carried_crate != null:
				continue
			var upos: Vector3 = u.global_position
			var dist: float = Vector2(upos.x - global_position.x, upos.z - global_position.z).length()
			if dist < 2.65:
				claim_ready_item(u)
				return

func apply_net_state(crate_cnt: int, building: bool, b_power: int, b_left: float, b_total: float, r_item: String, gold_cnt: int = 0) -> void:
	var prev_ready: String = ready_item
	is_building = building
	build_power = clampi(b_power, 0, 4)
	build_left = maxf(0.0, b_left)
	build_total = maxf(0.1, b_total) if b_total > 0.0 else 5.0
	ready_item = r_item

	if is_building:
		_prog_bg.visible = true
		_prog_fill.visible = true
		_scan_ring.visible = true
		var prog: float = 1.0 - (build_left / maxf(build_total, 0.01))
		_prog_fill.scale.x = clampf(prog, 0.02, 1.0)
		if build_power >= 1:
			var rc: Color = RECIPES[clampi(build_power, 1, 4)]["col"]
			_prog_fill_mat.albedo_color = rc
			_prog_fill_mat.emission = rc
			_label.text = "MERAKIT %s... %.1fs" % [String(RECIPES[clampi(build_power, 1, 4)]["name"]), build_left]
			_label.modulate = rc
	else:
		_prog_bg.visible = false
		_prog_fill.visible = false
		_scan_ring.visible = false

	# Samakan jumlah blok peti di pad dengan Host (juga saat merakit / setelah selesai -> 0)
	_prune_invalid()
	var want_cnt: int = clampi(crate_cnt, 0, MAX_CRATES)
	while crates.size() > want_cnt:
		var extra: Variant = crates.pop_back()
		if extra is Node3D and is_instance_valid(extra):
			extra.queue_free()
	# Peti cermin memakai Crate asli (model + tekstur sama dengan Host), emas untuk slot < gold_cnt
	for ci in range(crates.size()):
		var cur: Variant = crates[ci]
		var want_gold: bool = ci < gold_cnt
		if cur is Node3D and is_instance_valid(cur) and (cur.get("is_golden") == true) != want_gold:
			(cur as Node3D).queue_free()
			crates[ci] = _make_mirror_crate(ci, want_gold)
	while crates.size() < want_cnt:
		crates.append(_make_mirror_crate(crates.size(), crates.size() < gold_cnt))

	if ready_item != "":
		if ready_item != prev_ready:
			_spawn_ready_visual(ready_item)
		_update_label()
	else:
		if prev_ready != "":
			_clear_ready_visual()
		if not is_building:
			_update_label()

# Tamu: peti tiruan di pad (visual saja) — Crate asli tanpa fisika/pickup, tidak ikut grup "crates"
func _make_mirror_crate(idx: int, golden: bool) -> Node3D:
	var c := Node3D.new()
	c.set_script(CrateScript)
	c.crate_type = "golden" if golden else "normal"
	c.is_golden = golden
	c.is_falling = false
	c.is_on_pad = true
	c.pad_owner = self
	c.net_cid = -1
	add_child(c)
	c.remove_from_group("crates")
	c.position = SLOT_OFFSETS[mini(idx, SLOT_OFFSETS.size() - 1)]
	return c

func get_effective_power() -> int:
	_prune_invalid()
	var power := 0
	for c in crates:
		power += 2 if c.get("is_golden") == true else 1
	return mini(power, MAX_CRATES)

func has_ready_item() -> bool:
	return ready_item != ""

func is_busy() -> bool:
	return is_building or ready_item != ""

func has_space() -> bool:
	if ready_item != "":
		return false
	if net_slave:
		return crates.size() < MAX_CRATES
	_prune_invalid()
	return crates.size() < MAX_CRATES and get_effective_power() < MAX_CRATES

func add_crate(crate: Node3D) -> bool:
	if ready_item != "":
		return false
	if net_slave:
		# Tamu: peti yang dibawa langsung "dimakan" pad; Host yang menentukan jumlah sebenarnya lewat snapshot
		if crates.size() >= MAX_CRATES:
			return false
		if is_instance_valid(crate):
			crate.queue_free()
		return true
	_prune_invalid()
	if crates.size() >= MAX_CRATES or get_effective_power() >= MAX_CRATES:
		return false
	var idx := crates.size()
	crates.append(crate)
	crate.is_carried = false
	crate.carrier = null
	crate.is_falling = false
	crate.velocity = Vector3.ZERO
	crate.is_on_pad = true
	crate.pad_owner = self
	crate.rotation.y = 0.0
	crate.global_position = global_position + SLOT_OFFSETS[idx]
	if is_building:
		var new_power: int = get_effective_power()
		if new_power > build_power:
			var old_total: float = build_total
			var rec: Dictionary = RECIPES[clampi(new_power, 1, 4)]
			var new_total: float = float(rec["time"])
			var extra_time: float = maxf(0.0, new_total - old_total)
			build_power = new_power
			build_total = new_total
			build_left += extra_time
			var rc: Color = rec["col"]
			if _prog_fill_mat != null:
				_prog_fill_mat.albedo_color = rc
				_prog_fill_mat.emission = rc
			var main_node := get_tree().current_scene
			if main_node != null:
				if main_node.has_method("play_sfx"):
					main_node.play_sfx("switch")
				if team == 0 and main_node.has_method("show_banner"):
					main_node.show_banner("UPGRADE RAKITAN → %s (+%ds)!" % [String(rec["name"]), int(roundf(extra_time))])
	else:
		_update_label()
	return true

func remove_crate(crate: Node3D) -> void:
	if is_building:
		return
	crates.erase(crate)
	_relayout()
	_update_label()

func _relayout() -> void:
	_prune_invalid()
	for i in range(crates.size()):
		crates[i].global_position = global_position + SLOT_OFFSETS[i]

func _prune_invalid() -> void:
	var clean: Array = []
	for c in crates:
		if is_instance_valid(c):
			clean.append(c)
	crates = clean

func _update_label() -> void:
	if _label == null:
		return
	if is_building:
		return
	if ready_item != "":
		var item_lbl := ready_item.to_upper()
		if ready_item == "tank":
			item_lbl = "MINI TANK"
		elif ready_item == "heavy":
			item_lbl = "HEAVY CANNON"
		_label.text = "SIAP DIAMBIL: %s!" % item_lbl
		_label.modulate = Color(1.0, 0.92, 0.25)
		return
	_label.modulate = Color(1, 1, 1)
	var n := get_effective_power()
	if n == 0:
		_label.text = "PAD 0/4"
	else:
		var rec: Dictionary = RECIPES[clampi(n, 1, 4)]
		_label.text = "PAD %d/4 [%s · %ds]" % [n, String(rec["name"]), int(rec["time"])]

func try_build(builder: Node3D) -> String:
	# If finished item is already waiting on pad, claim it immediately
	if ready_item != "":
		return claim_ready_item(builder)
	if net_slave:
		# Tamu: perintah build diteruskan ke Host (paket act); di sini hanya umpan balik
		if is_building:
			return "MERAKIT..."
		return "MULAI RAKIT..." if crates.size() > 0 else ""

	if is_building:
		var rec_b: Dictionary = RECIPES[clampi(build_power, 1, 4)]
		return "MERAKIT %s... %.0fd" % [String(rec_b["name"]), ceilf(build_left)]

	_prune_invalid()
	var power := get_effective_power()
	if power == 0:
		return ""

	var rec: Dictionary = RECIPES[clampi(power, 1, 4)]
	is_building = true
	build_power = power
	build_total = float(rec["time"])
	build_left = build_total

	_prog_bg.visible = true
	_prog_fill.visible = true
	_prog_fill.scale.x = 0.02
	var rc: Color = rec["col"]
	_prog_fill_mat.albedo_color = rc
	_prog_fill_mat.emission = rc
	_scan_ring.visible = true

	var main_node := get_tree().current_scene
	if main_node != null and main_node.has_method("play_sfx"):
		main_node.play_sfx("switch")
	return "MULAI RAKIT %s (%ds)..." % [String(rec["name"]), int(build_total)]

func _finish_build() -> void:
	is_building = false
	_prog_bg.visible = false
	_prog_fill.visible = false
	_scan_ring.visible = false

	for c in crates:
		if is_instance_valid(c):
			c.queue_free()
	crates.clear()

	var rec: Dictionary = RECIPES[clampi(build_power, 1, 4)]
	var kind: String = String(rec["kind"])
	ready_item = kind
	_spawn_ready_visual(kind)
	_update_label()

	var main_node := get_tree().current_scene
	if main_node != null:
		# Level 3 deploys Engineer/Medic specialist buddy + rebuilds Auto-Turret if destroyed!
		if build_power == 3:
			if main_node.has_method("get_team_unit_count") and main_node.get_team_unit_count(team) < 4:
				var has_eng := false
				for u in get_tree().get_nodes_in_group("units"):
					if is_instance_valid(u) and not u.is_dead and u.team == team and u.role == "engineer":
						has_eng = true
				var role_pick := "medic" if has_eng else "engineer"
				var buddy: Node3D = main_node.spawn_unit(team, global_position + Vector3(2.4, 0, 2.4), false, role_pick)
				var msync: Variant = main_node.get("_mabar_sync")
				if msync != null and buddy != null and msync.has_method("register_extra_unit"):
					msync.register_extra_unit(team, buddy)
			if main_node.has_method("ensure_team_turret"):
				main_node.ensure_team_turret(team)
		if main_node.has_method("play_sfx"):
			main_node.play_sfx("tank_build" if kind == "tank" else "build", 1.2 if kind == "tank" else 0.0)
		if team == 0 and main_node.has_method("show_banner"):
			main_node.show_banner("%s SELESAI DIRAKIT! AMBIL DI PAD MARKAS!" % String(rec["name"]))

func claim_ready_item(unit: Node3D) -> String:
	if ready_item == "" or unit == null or not is_instance_valid(unit) or unit.is_dead:
		return ""
	if unit.is_tank:
		return ""
	var kind := ready_item
	if not net_slave:
		ready_item = ""   # Tamu: biarkan Host yang mengosongkan (snapshot berikutnya)
		_clear_ready_visual()
		_update_label()

	unit.equip_weapon(kind)
	var main_node := get_tree().current_scene
	if main_node != null:
		if main_node.has_method("play_sfx"):
			main_node.play_sfx("tank_build" if kind == "tank" else "build", 1.0)
		if kind == "tank" and main_node.has_method("add_camera_shake"):
			main_node.add_camera_shake(0.30)

	if kind == "pistol":
		return "PISTOL BLASTER DIPAKAI!"
	elif kind == "bazooka":
		return "BAZOOKA SIAP TEMBAK!"
	elif kind == "heavy":
		return "HEAVY CANNON SIAP TEMPUR!"
	return "MINI TANK SIAP TEMPUR!"

func _clear_ready_visual() -> void:
	if _ready_aura != null:
		_ready_aura.visible = false
	if _ready_root != null:
		for ch in _ready_root.get_children():
			ch.queue_free()

func _spawn_ready_visual(kind: String) -> void:
	_clear_ready_visual()
	var main_node := get_tree().current_scene
	var pal: Dictionary = TeamColors.palette(team)
	if main_node != null and main_node.has_method("get_team_palette"):
		pal = main_node.get_team_palette(team)
	var glow_col: Color = pal["glow"]
	var main_col: Color = pal["main"]
	var plate_col: Color = pal["plate"]

	if kind == "pistol":
		var p := _make_pistol_showcase(glow_col)
		p.scale = Vector3(1.45, 1.45, 1.45)
		_ready_root.add_child(p)
	elif kind == "bazooka":
		if BazookaModel != null:
			var bz := BazookaModel.instantiate()
			bz.scale = Vector3(1.5, 1.5, 1.5)
			_ready_root.add_child(bz)
	elif kind == "heavy":
		var hv := _make_heavy_showcase(glow_col)
		hv.scale = Vector3(1.35, 1.35, 1.35)
		_ready_root.add_child(hv)
	elif kind == "tank":
		if MiniTankModel != null:
			var tk := MiniTankModel.instantiate()
			_apply_team_mats(tk, main_col, plate_col, glow_col)
			_ready_root.add_child(tk)

func _apply_team_mats(node: Node, tcol: Color, pcol: Color, gcol: Color) -> void:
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
					d3.emission_energy_multiplier = 1.5
					mi.set_surface_override_material(s, d3)
	for ch in node.get_children():
		_apply_team_mats(ch, tcol, pcol, gcol)

static func _make_pistol_showcase(glow_col: Color) -> Node3D:
	var root := Node3D.new()
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.84, 0.88, 0.94)
	body_mat.metallic = 0.55
	body_mat.roughness = 0.25

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.14, 0.16, 0.22)
	dark_mat.roughness = 0.55

	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = glow_col
	glow_mat.emission_enabled = true
	glow_mat.emission = glow_col
	glow_mat.emission_energy_multiplier = 1.7

	var barrel := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.28, 0.30, 1.05)
	barrel.mesh = bm
	barrel.material_override = body_mat
	root.add_child(barrel)

	var grip := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.22, 0.42, 0.26)
	grip.mesh = gm
	grip.position = Vector3(0, -0.28, 0.24)
	grip.rotation_degrees = Vector3(16, 0, 0)
	grip.material_override = dark_mat
	root.add_child(grip)

	var strip := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.32, 0.10, 0.72)
	strip.mesh = sm
	strip.position = Vector3(0, 0.04, -0.08)
	strip.material_override = glow_mat
	root.add_child(strip)

	var tip := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.14
	tm.bottom_radius = 0.14
	tm.height = 0.22
	tip.mesh = tm
	tip.rotation.x = PI * 0.5
	tip.position = Vector3(0, 0.02, -0.58)
	tip.material_override = glow_mat
	root.add_child(tip)
	return root

static func _make_heavy_showcase(glow_col: Color) -> Node3D:
	var root := Node3D.new()
	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = Color(0.26, 0.30, 0.38)
	metal_mat.metallic = 0.65
	metal_mat.roughness = 0.30

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(1.0, 0.76, 0.14)
	gold_mat.metallic = 0.55
	gold_mat.roughness = 0.30

	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = Color(1.0, 0.68, 0.12)
	core_mat.emission_enabled = true
	core_mat.emission = Color(1.0, 0.55, 0.08)
	core_mat.emission_energy_multiplier = 1.8

	# Main chassis
	var ch := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.48, 0.44, 0.92)
	ch.mesh = cm
	ch.material_override = metal_mat
	root.add_child(ch)

	# Glowing plasma core on top
	var core := MeshInstance3D.new()
	var cr := BoxMesh.new()
	cr.size = Vector3(0.34, 0.18, 0.52)
	core.mesh = cr
	core.position = Vector3(0, 0.24, 0.05)
	core.material_override = core_mat
	root.add_child(core)

	# Dual heavy barrels
	for sx in [-0.14, 0.14]:
		var b := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.10
		bm.bottom_radius = 0.11
		bm.height = 1.25
		b.mesh = bm
		b.rotation.x = PI * 0.5
		b.position = Vector3(sx, 0.0, -0.78)
		b.material_override = metal_mat
		root.add_child(b)

		var tip := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.13
		tm.bottom_radius = 0.13
		tm.height = 0.18
		tip.mesh = tm
		tip.rotation.x = PI * 0.5
		tip.position = Vector3(sx, 0.0, -1.38)
		tip.material_override = gold_mat
		root.add_child(tip)

	# Side ammo drum
	var drum := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.24
	dm.bottom_radius = 0.24
	dm.height = 0.28
	drum.mesh = dm
	drum.rotation.z = PI * 0.5
	drum.position = Vector3(0.34, -0.10, 0.08)
	drum.material_override = gold_mat
	root.add_child(drum)
	return root
