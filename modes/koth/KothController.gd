extends Node3D
# KothController.gd — Kontroler modular untuk KING OF THE HILL (Rebut Tahta).

const TeamColors = preload("res://scripts/TeamColors.gd")
const UiTheme = preload("res://scripts/UiTheme.gd")
const VictoryShowcase = preload("res://scripts/VictoryShowcase.gd")
const KothAiHelper = preload("res://modes/koth/KothAiHelper.gd")

const HILL_RADIUS: float = 13.5
const CAPTURE_RATE: float = 1.7   # % per detik saat 1 tim menguasai zona (~60 dtk tanpa gangguan; makin banyak anggota di zona makin cepat, maks +50%)
const MATCH_DURATION_SEC: float = 270.0

var main_node: Node = null
var rotate_sec: float = 35.0
var rotate_timer: float = 35.0
var match_timer: float = MATCH_DURATION_SEC
var team_scores: Array = [0.0, 0.0, 0.0, 0.0]
var hill_pos: Vector3 = Vector3.ZERO
var _hill_idx: int = 0
var _hill_spots: Array = []
var _owner_team: int = -1
var _contested: bool = false
var _ended: bool = false
var _pulse_t: float = 0.0

var _hill_node: Node3D = null
var _ring_mesh: MeshInstance3D = null
var _crown_mesh: MeshInstance3D = null
var _beam_mesh: MeshInstance3D = null

var _hud_layer: CanvasLayer = null
var _score_labels: Array = []
var _timer_lbl: Label = null
var _status_lbl: Label = null

func setup(main_ref: Node, options: Dictionary) -> void:
	main_node = main_ref
	rotate_sec = float(clampi(int(options.get("rotate_sec", 35)), 15, 90))
	rotate_timer = rotate_sec
	match_timer = MATCH_DURATION_SEC
	team_scores = [0.0, 0.0, 0.0, 0.0]
	_owner_team = -1
	_contested = false
	_ended = false

	_hill_spots = [
		# Pusat selang-seling dengan sisi dekat pusat -> tidak ada tim yang selalu dekat ke zona
		Vector2(0.0, 0.0),
		Vector2(14.0, 0.0),
		Vector2(0.0, 0.0),
		Vector2(0.0, 14.0),
		Vector2(0.0, 0.0),
		Vector2(-14.0, 0.0),
		Vector2(0.0, 0.0),
		Vector2(0.0, -14.0),
	]
	_hill_idx = 0
	_build_hill_visual()
	_move_hill(0)
	_build_hud()
	_update_hud()

	if main_node != null and main_node.has_method("show_banner"):
		main_node.show_banner("👑 KING OF THE HILL! REBUT ZONA MAHKOTA HINGGA 100%!")

func _exit_tree() -> void:
	if _hud_layer != null and is_instance_valid(_hud_layer):
		_hud_layer.queue_free()
	_hud_layer = null

func get_ai_target(unit: Node3D) -> Dictionary:
	return KothAiHelper.decide_target(self, unit)

func _move_hill(idx: int) -> void:
	_hill_idx = idx % _hill_spots.size()
	var sp: Vector2 = _hill_spots[_hill_idx]
	var gy: float = main_node.get_ground_height(sp.x, sp.y) if (main_node != null and main_node.has_method("get_ground_height")) else 0.0
	hill_pos = Vector3(sp.x, gy, sp.y)
	if _hill_node != null and is_instance_valid(_hill_node):
		_hill_node.global_position = hill_pos

func _build_hill_visual() -> void:
	_hill_node = Node3D.new()
	add_child(_hill_node)

	_ring_mesh = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = HILL_RADIUS - 0.65
	torus.outer_radius = HILL_RADIUS
	torus.rings = 16
	torus.ring_segments = 48
	_ring_mesh.mesh = torus
	_ring_mesh.rotation_degrees.x = 90.0
	_ring_mesh.position = Vector3(0.0, 0.35, 0.0)
	_hill_node.add_child(_ring_mesh)

	_beam_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = HILL_RADIUS
	cyl.bottom_radius = HILL_RADIUS
	cyl.height = 9.0
	cyl.cap_top = false
	cyl.cap_bottom = false
	_beam_mesh.mesh = cyl
	_beam_mesh.position = Vector3(0.0, 4.5, 0.0)
	_hill_node.add_child(_beam_mesh)

	# Mahkota emas mengambang di tengah zona
	_crown_mesh = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.6
	cm.bottom_radius = 1.15
	cm.height = 1.5
	cm.radial_segments = 6
	_crown_mesh.mesh = cm
	_crown_mesh.position = Vector3(0.0, 4.6, 0.0)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(1.0, 0.86, 0.16)
	cmat.emission_enabled = true
	cmat.emission = Color(1.0, 0.78, 0.12)
	cmat.emission_energy_multiplier = 2.4
	cmat.metallic = 0.7
	cmat.roughness = 0.2
	_crown_mesh.material_override = cmat
	_hill_node.add_child(_crown_mesh)
	_tint_hill(Color(1.0, 0.84, 0.18))

func _tint_hill(col: Color) -> void:
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = col
	rmat.emission_enabled = true
	rmat.emission = col
	rmat.emission_energy_multiplier = 2.6
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mesh.material_override = rmat

	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(col.r, col.g, col.b, 0.16)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mesh.material_override = bmat

func _process(delta: float) -> void:
	if _ended or main_node == null or main_node.match_over or not main_node.match_started:
		return

	_pulse_t += delta
	match_timer = maxf(0.0, match_timer - delta)
	rotate_timer -= delta
	if rotate_timer <= 0.0:
		rotate_timer = rotate_sec
		_move_hill(_hill_idx + 1)
		if main_node.has_method("show_banner"):
			main_node.show_banner("👑 ZONA MAHKOTA BERPINDAH! SERBU TITIK BARU!")
		if main_node.has_method("play_sfx"):
			main_node.play_sfx("powerup", 0.8)

	if _crown_mesh != null:
		_crown_mesh.rotation.y += delta * 1.8
		_crown_mesh.position.y = 4.6 + sin(_pulse_t * 3.2) * 0.45

	# Hitung tim di dalam zona
	var counts: Array = [0, 0, 0, 0]
	for u in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(u) or u.is_dead:
			continue
		var d2: float = Vector2(u.global_position.x - hill_pos.x, u.global_position.z - hill_pos.z).length()
		if d2 <= HILL_RADIUS:
			var t: int = int(u.team)
			if t >= 0 and t < 4:
				counts[t] = int(counts[t]) + 1

	var present: Array = []
	for t in range(4):
		if int(counts[t]) > 0:
			present.append(t)

	if present.size() > 1:
		_contested = true
		_owner_team = -1
		var flash: Color = Color(1.0, 0.22, 0.22) if sin(_pulse_t * 14.0) > 0.0 else Color(1.0, 0.86, 0.20)
		_tint_hill(flash)
	elif present.size() == 1:
		_contested = false
		var holder: int = int(present[0])
		if _owner_team != holder:
			_owner_team = holder
			var cidx: int = int(main_node.team_color_idx[holder])
			_tint_hill(TeamColors.palette(cidx)["main"])
		var crew: int = clampi(int(counts[holder]), 1, 3)
		team_scores[holder] = minf(100.0, float(team_scores[holder]) + CAPTURE_RATE * (1.0 + 0.25 * float(crew - 1)) * delta)
		if float(team_scores[holder]) >= 100.0:
			_trigger_victory(holder)
			return
	else:
		_contested = false
		if _owner_team != -1:
			_owner_team = -1
			_tint_hill(Color(1.0, 0.84, 0.18))

	_update_hud()
	if match_timer <= 0.0:
		_finish_by_timer()

func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 6
	add_child(_hud_layer)

	var root := VBoxContainer.new()
	root.anchor_left = 0.5
	root.anchor_right = 0.5
	root.anchor_top = 0.0
	root.offset_left = -270
	root.offset_right = 270
	root.offset_top = 12
	root.offset_bottom = 112
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_theme_constant_override("separation", 6)
	_hud_layer.add_child(root)

	var bar := PanelContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.08, 0.06, 0.14, 0.88), 16, UiTheme.COL_GOLD, 3, 4, 8))
	root.add_child(bar)

	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 10)
	bar.add_child(hb)

	_score_labels.clear()
	for t in range(4):
		var cidx: int = int(main_node.team_color_idx[t]) if main_node != null else t
		var col: Color = TeamColors.palette(cidx)["main"]
		var pill := PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_theme_stylebox_override("panel", UiTheme.comic_box(col.darkened(0.45), 10, col, 2, 2, 6))
		var lbl := UiTheme.label("0%", 15, Color(1, 1, 1), 4)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_child(lbl)
		hb.add_child(pill)
		_score_labels.append(lbl)

	_timer_lbl = UiTheme.label("03:30", 16, UiTheme.COL_GOLD, 5)
	_timer_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_timer_lbl)

	_status_lbl = UiTheme.label("", 13, UiTheme.COL_GOLD, 4)
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_status_lbl)

func _update_hud() -> void:
	for t in range(mini(4, _score_labels.size())):
		var cidx: int = int(main_node.team_color_idx[t]) if main_node != null else t
		var sn: String = TeamColors.short_name(cidx).to_upper()
		(_score_labels[t] as Label).text = "👑%s %d%%" % [sn, int(floorf(float(team_scores[t])))]
	if _timer_lbl != null:
		var s: int = int(ceilf(match_timer))
		_timer_lbl.text = "%02d:%02d" % [s / 60, s % 60]
	if _status_lbl != null:
		var rs: int = int(ceilf(rotate_timer))
		if _contested:
			_status_lbl.text = "⚔️ CONTESTED! USIR LAWAN DARI ZONA! (Pindah %ds)" % rs
		elif _owner_team >= 0:
			var nm: String = TeamColors.short_name(int(main_node.team_color_idx[_owner_team])).to_upper()
			_status_lbl.text = "👑 ZONA DIKUASAI TIM %s (Pindah %ds)" % [nm, rs]
		else:
			_status_lbl.text = "👑 ZONA NETRAL — MASUK KE RING EMAS! (Pindah %ds)" % rs

func _finish_by_timer() -> void:
	var best_t: int = 0
	var best_s: float = float(team_scores[0])
	for t in range(1, 4):
		if float(team_scores[t]) > best_s:
			best_s = float(team_scores[t])
			best_t = t
	_trigger_victory(best_t)

func _trigger_victory(winner_team: int) -> void:
	if _ended:
		return
	_ended = true
	var player_won: bool = (winner_team == 0)
	var widx: int = int(main_node.team_color_idx[winner_team]) if main_node != null else winner_team
	var wname: String = TeamColors.color_name(widx).to_upper()
	var title: String = "RAJA TAHTA! (%d%%)" % int(floorf(float(team_scores[0]))) if player_won else "TIM %s KUASAI TAHTA!" % wname
	if player_won and main_node != null:
		VictoryShowcase.launch(main_node, TeamColors.palette(int(main_node.team_color_idx[0]))["main"], UiTheme.COL_GOLD, 4)
	if main_node != null and "stats" in main_node:
		main_node.stats.mode_result(int(float(team_scores[0]) / 10.0), {"zone_pct": int(float(team_scores[0]))})
	if main_node != null and main_node.has_method("_finish_match"):
		main_node._finish_match(title, player_won)
