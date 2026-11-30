extends Node3D
# FlagsController.gd — Kontroler 3D modular untuk Flags Battle (4 Tim · Rebut Bendera).

const TeamColors = preload("res://scripts/TeamColors.gd")
const FlagsAiHelper = preload("res://modes/flags/FlagsAiHelper.gd")
const VictoryShowcase = preload("res://scripts/VictoryShowcase.gd")

const FLAG_HOME: int = 0
const FLAG_CARRIED: int = 1
const FLAG_DROPPED: int = 2

var _main: Node = null
var _target_score: int = 3
var _time_left: float = 180.0
var _scores: Array = [0, 0, 0, 0]
var _flags: Array = []   # {owner, state, pos, home_pos, carrier, drop_t, node, beam, lbl}
var _anim_t: float = 0.0

var _canvas: CanvasLayer = null
var _score_lbls: Array = []
var _timer_lbl: Label = null

func setup(main_node: Node, opts: Dictionary) -> void:
	_main = main_node
	_target_score = int(opts.get("target", 3))
	_time_left = float(opts.get("duration", 180.0))
	_scores = [0, 0, 0, 0]
	_build_flags()
	_build_hud()
	_main.show_banner("🚩 FLAGS BATTLE! CURI BENDERA LAWAN & BAWA PULANG (%d POIN)!" % _target_score)

func get_ai_target(unit: Node3D) -> Dictionary:
	return FlagsAiHelper.compute_target(unit, _main, _flags)

func _build_flags() -> void:
	_flags.clear()
	for t in range(4):
		var bxz: Vector2 = _main.base_xz(t)
		var gy: float = _main.get_ground_height(bxz.x, bxz.y)
		var hp := Vector3(bxz.x, gy, bxz.y)
		var pal: Dictionary = TeamColors.palette(int(_main.team_color_idx[t]))
		var col: Color = pal["main"]
		var glow: Color = pal["glow"]

		var root := Node3D.new()
		root.position = hp
		add_child(root)

		var pole := MeshInstance3D.new()
		var pm := CylinderMesh.new(); pm.top_radius = 0.10; pm.bottom_radius = 0.14; pm.height = 4.6
		pole.mesh = pm; pole.position = Vector3(0, 2.3, 0)
		var pmat := StandardMaterial3D.new(); pmat.albedo_color = Color(0.92, 0.94, 0.98); pmat.metallic = 0.7
		pole.material_override = pmat
		root.add_child(pole)

		var cloth := MeshInstance3D.new()
		var cm := BoxMesh.new(); cm.size = Vector3(2.2, 1.35, 0.12)
		cloth.mesh = cm; cloth.position = Vector3(1.15, 3.85, 0)
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = col; cmat.emission_enabled = true; cmat.emission = glow; cmat.emission_energy_multiplier = 1.4
		cloth.material_override = cmat
		root.add_child(cloth)

		var beam := MeshInstance3D.new()
		var bm := CylinderMesh.new(); bm.top_radius = 0.14; bm.bottom_radius = 0.36; bm.height = 28.0
		beam.mesh = bm; beam.position = Vector3(0, 14.0, 0)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(glow.r, glow.g, glow.b, 0.22); bmat.emission_enabled = true
		bmat.emission = glow; bmat.emission_energy_multiplier = 1.5
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		beam.material_override = bmat
		root.add_child(beam)

		var lbl := Label3D.new()
		lbl.text = "🚩 %s" % TeamColors.short_name(int(_main.team_color_idx[t])).to_upper()
		lbl.position = Vector3(0, 5.2, 0)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 40; lbl.outline_size = 7; lbl.modulate = glow
		root.add_child(lbl)

		_flags.append({
			"owner": t,
			"state": FLAG_HOME,
			"pos": hp,
			"home_pos": hp,
			"carrier": null,
			"drop_t": 0.0,
			"node": root,
			"beam": beam,
			"lbl": lbl,
		})

func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 16
	add_child(_canvas)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	panel.offset_left = -250; panel.offset_right = 250; panel.offset_top = 64; panel.offset_bottom = 104
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.16, 0.90); sb.set_corner_radius_all(14)
	sb.border_color = Color(1.0, 0.82, 0.18); sb.set_border_width_all(2)
	sb.content_margin_left = 12; sb.content_margin_right = 12; sb.content_margin_top = 4; sb.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", sb)
	_canvas.add_child(panel)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)

	_timer_lbl = Label.new()
	_timer_lbl.text = "03:00"
	_timer_lbl.add_theme_font_size_override("font_size", 16)
	_timer_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.20))
	row.add_child(_timer_lbl)

	_score_lbls.clear()
	for t in range(4):
		var pal: Dictionary = TeamColors.palette(int(_main.team_color_idx[t]))
		var nm: String = TeamColors.short_name(int(_main.team_color_idx[t])).to_upper()
		var lb := Label.new()
		lb.text = "%s 0/%d" % [nm, _target_score]
		lb.add_theme_font_size_override("font_size", 14)
		lb.add_theme_color_override("font_color", pal["glow"])
		row.add_child(lb)
		_score_lbls.append(lb)

func _process(delta: float) -> void:
	if _main == null or bool(_main.match_over) or not bool(_main.match_started):
		return
	_anim_t += delta
	_time_left = maxf(0.0, _time_left - delta)

	var mins: int = int(_time_left) / 60
	var secs: int = int(_time_left) % 60
	if _timer_lbl != null:
		_timer_lbl.text = "%02d:%02d" % [mins, secs]

	var units: Array = get_tree().get_nodes_in_group("units")

	for f in _flags:
		var st: int = int(f["state"])
		var own: int = int(f["owner"])
		var nd: Node3D = f["node"]

		if st == FLAG_HOME or st == FLAG_DROPPED:
			nd.rotation.y += delta * (2.0 if st == FLAG_DROPPED else 0.7)
			if st == FLAG_DROPPED:
				f["drop_t"] = float(f["drop_t"]) - delta
				if float(f["drop_t"]) <= 0.0:
					_return_flag(f, false)
					continue
			var fp: Vector3 = f["pos"]
			for u in units:
				if not is_instance_valid(u) or u.is_dead:
					continue
				if Vector2(u.global_position.x - fp.x, u.global_position.z - fp.z).length() < 2.8:
					if int(u.team) == own:
						if st == FLAG_DROPPED:
							_return_flag(f, true)
							break
					elif not _unit_carries_any_flag(u):
						_steal_flag(f, u)
						break
		elif st == FLAG_CARRIED:
			var c: Node3D = f["carrier"]
			if c == null or not is_instance_valid(c) or c.is_dead:
				_drop_flag(f)
				continue
			var cp: Vector3 = c.global_position
			f["pos"] = Vector3(cp.x, _main.get_ground_height(cp.x, cp.z), cp.z)
			nd.position = cp + Vector3(0, 1.35 + sin(_anim_t * 6.0) * 0.12, 0)
			nd.rotation.y = _anim_t * 2.2
			# Cek apakah pembawa bendera sampai di markas sendiri (< 6.8m) -> POIN!
			var c_team: int = int(c.team)
			var hxz: Vector2 = _main.base_xz(c_team)
			if Vector2(cp.x - hxz.x, cp.z - hxz.y).length() < 6.8:
				_score_flag(f, c_team)

	if _time_left <= 0.0:
		_finish_by_score()

func _unit_carries_any_flag(u: Node3D) -> bool:
	for f in _flags:
		if int(f["state"]) == FLAG_CARRIED and f["carrier"] == u:
			return true
	return false

func _steal_flag(f: Dictionary, u: Node3D) -> void:
	f["state"] = FLAG_CARRIED
	f["carrier"] = u
	(f["beam"] as Node3D).visible = false
	var tn: String = TeamColors.short_name(int(_main.team_color_idx[int(u.team)])).to_upper()
	var on: String = TeamColors.short_name(int(_main.team_color_idx[int(f["owner"])])).to_upper()
	(f["lbl"] as Label3D).text = "🚩 DIBAWA %s" % tn
	_main.play_sfx("build", 0.4)
	_main.show_banner("🚩 TIM %s MENCURI BENDERA %s!" % [tn, on])

func _drop_flag(f: Dictionary) -> void:
	f["state"] = FLAG_DROPPED
	f["carrier"] = null
	f["drop_t"] = 12.0
	(f["node"] as Node3D).position = f["pos"]
	(f["beam"] as Node3D).visible = true
	(f["lbl"] as Label3D).text = "🚩 JATUH!"
	_main.show_banner("⚠ BENDERA JATUH DI ARENA! REBUT ATAU KEMBALIKAN!")

func _return_flag(f: Dictionary, by_owner: bool) -> void:
	f["state"] = FLAG_HOME
	f["carrier"] = null
	f["pos"] = f["home_pos"]
	(f["node"] as Node3D).position = f["home_pos"]
	(f["beam"] as Node3D).visible = true
	var on: String = TeamColors.short_name(int(_main.team_color_idx[int(f["owner"])])).to_upper()
	(f["lbl"] as Label3D).text = "🚩 %s" % on
	if by_owner:
		_main.play_sfx("switch", 0.4)
		_main.show_banner("🛡 BENDERA %s DIKEMBALIKAN KE MARKAS!" % on)

func _score_flag(f: Dictionary, scorer_team: int) -> void:
	_scores[scorer_team] = int(_scores[scorer_team]) + 1
	_return_flag(f, false)
	var tn: String = TeamColors.short_name(int(_main.team_color_idx[scorer_team])).to_upper()
	if scorer_team < _score_lbls.size():
		(_score_lbls[scorer_team] as Label).text = "%s %d/%d" % [tn, int(_scores[scorer_team]), _target_score]
	_main.play_sfx("victory", 0.6)
	_main.show_banner("🏆 POIN BENDERA UNTUK TIM %s! (%d/%d)" % [tn, int(_scores[scorer_team]), _target_score])
	if scorer_team == 0:
		_main.add_player_xp(120, f["home_pos"] + Vector3(0, 2.0, 0))
	if int(_scores[scorer_team]) >= _target_score:
		_declare_winner(scorer_team)

func _finish_by_score() -> void:
	var best_t: int = 0
	var best_s: int = -1
	for t in range(4):
		if int(_scores[t]) > best_s:
			best_s = int(_scores[t])
			best_t = t
	_declare_winner(best_t)

func _declare_winner(win_t: int) -> void:
	var wname: String = TeamColors.color_name(int(_main.team_color_idx[win_t])).to_upper()
	if win_t == 0:
		VictoryShowcase.launch(_main, TeamColors.palette(int(_main.team_color_idx[0]))["main"], Color(1.0, 0.84, 0.18), 4)
		_main._finish_match("🚩 KEMENANGAN FLAGS TIM %s!" % wname, true)
	else:
		_main._finish_match("🚩 TIM %s JUARA FLAGS!" % wname, false)
