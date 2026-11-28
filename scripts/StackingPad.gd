extends Node3D

var team: int = 0
var crates: Array = []

const MAX_CRATES: int = 4
const SLOT_OFFSETS: Array[Vector3] = [
	Vector3(-0.7, 0.12, -0.7),
	Vector3(0.7, 0.12, -0.7),
	Vector3(-0.7, 0.12, 0.7),
	Vector3(0.7, 0.12, 0.7),
]

var _label: Label3D

func _ready() -> void:
	add_to_group("stacking_pads")
	_build_visual()

func _build_visual() -> void:
	var pad_mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(3.2, 0.16, 3.2)
	pad_mesh.mesh = box
	pad_mesh.position = Vector3(0, 0.08, 0)

	var team_col := Color(0.15, 0.65, 1.0) if team == 0 else Color(1.0, 0.28, 0.28)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = team_col * 0.45
	mat.emission_enabled = true
	mat.emission = team_col
	mat.emission_energy_multiplier = 0.55
	pad_mesh.material_override = mat
	add_child(pad_mesh)

	var tile_mat := StandardMaterial3D.new()
	tile_mat.albedo_color = team_col
	tile_mat.emission_enabled = true
	tile_mat.emission = team_col
	tile_mat.emission_energy_multiplier = 0.9

	for offset in SLOT_OFFSETS:
		var tile := MeshInstance3D.new()
		var tb := BoxMesh.new()
		tb.size = Vector3(1.15, 0.05, 1.15)
		tile.mesh = tb
		tile.position = Vector3(offset.x, 0.17, offset.z)
		tile.material_override = tile_mat
		add_child(tile)

	_label = Label3D.new()
	_label.text = "PAD 0/4"
	_label.position = Vector3(0, 2.35, 0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 42
	_label.modulate = Color(1, 1, 1)
	_label.outline_size = 8
	add_child(_label)

func has_space() -> bool:
	_prune_invalid()
	return crates.size() < MAX_CRATES

func add_crate(crate: Node3D) -> bool:
	_prune_invalid()
	if crates.size() >= MAX_CRATES:
		return false
	var idx := crates.size()
	crates.append(crate)
	crate.is_carried = false
	crate.carrier = null
	crate.is_falling = false
	crate.velocity = Vector3.ZERO
	crate.is_on_pad = true
	crate.pad_owner = self
	crate.global_position = global_position + SLOT_OFFSETS[idx]
	_update_label()
	var main_node := get_tree().current_scene
	if team == 0 and main_node != null and main_node.has_method("record_blue_crate"):
		main_node.record_blue_crate()
	return true

func remove_crate(crate: Node3D) -> void:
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
	var n := crates.size()
	var recipe := ""
	if n == 1:
		recipe = " [PISTOL]"
	elif n == 2:
		recipe = " [BUDDY / BAZOOKA]"
	elif n == 3:
		recipe = " [HEAVY + BUDDY]"
	elif n >= 4:
		recipe = " [MINI TANK!]"
	_label.text = "PAD %d/4%s" % [n, recipe]

func try_build(builder: Node3D) -> String:
	_prune_invalid()
	var count := crates.size()
	if count == 0:
		return ""

	for c in crates:
		if is_instance_valid(c):
			c.queue_free()
	crates.clear()
	_update_label()

	var main_node := get_tree().current_scene
	if count == 1:
		builder.equip_weapon("pistol")
		if main_node != null and main_node.has_method("play_sfx"):
			main_node.play_sfx("build")
		return "PISTOL SIAP!"
	elif count == 2:
		if main_node != null and main_node.has_method("play_sfx"):
			main_node.play_sfx("build")
		if main_node != null and main_node.has_method("get_team_unit_count") and main_node.get_team_unit_count(team) < 4:
			main_node.spawn_unit(team, global_position + Vector3(0, 0, 2.5 if team == 0 else -2.5), false)
			builder.equip_weapon("pistol")
			return "PASUKAN BARU + PISTOL!"
		else:
			builder.equip_weapon("bazooka")
			return "BAZOOKA SIAP!"
	elif count == 3:
		builder.equip_weapon("heavy")
		if main_node != null and main_node.has_method("play_sfx"):
			main_node.play_sfx("build")
		if main_node != null and main_node.has_method("get_team_unit_count") and main_node.get_team_unit_count(team) < 4:
			main_node.spawn_unit(team, global_position + Vector3(0, 0, 2.5 if team == 0 else -2.5), false)
		return "HEAVY CANNON + PASUKAN!"
	else:
		# 4 Crates (Full 2x2) -> MINI TANK!
		builder.equip_weapon("tank")
		if team == 0 and main_node != null and main_node.has_method("record_blue_tank"):
			main_node.record_blue_tank()
		if main_node != null and main_node.has_method("play_sfx"):
			main_node.play_sfx("tank_build", 1.5)
		if main_node != null and main_node.has_method("add_camera_shake"):
			main_node.add_camera_shake(0.35)
		return "MINI TANK SIAP TEMPUR!"
