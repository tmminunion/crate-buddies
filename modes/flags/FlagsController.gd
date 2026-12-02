extends Node3D
# FlagsController.gd — Kontroler 3D modular untuk Flags Battle (4 Tim · Rebut Bendera).
# Perbaikan kelancaran:
#   - Tiang bendera diletakkan di halaman depan markas (+8.2m ke arah tengah) agar bebas hambatan & mudah direbut.
#   - Radius rebut 4.2m dan radius skor di markas sendiri 9.2m agar terasa responsif & mulus.
#   - Status HUD real-time + pengaman _ended agar pertandingan pasti tuntas dengan pemenang jelas.

const TeamColors = preload("res://scripts/TeamColors.gd")
const FlagsAiHelper = preload("res://modes/flags/FlagsAiHelper.gd")
const VictoryShowcase = preload("res://scripts/VictoryShowcase.gd")

const FLAG_HOME: int = 0
const FLAG_CARRIED: int = 1
const FLAG_DROPPED: int = 2

const STEAL_RADIUS: float = 4.2
const SCORE_RADIUS: float = 9.2
const FLAG_FRONT_OFFSET: float = 8.2

var _main: Node = null
var _target_score: int = 3
var _time_left: float = 180.0
var _scores: Array = [0, 0, 0, 0]
var _flags: Array = []   # {owner, state, pos, home_pos, carrier, drop_t, node, beam, lbl}
var _anim_t: float = 0.0
var _ended: bool = false
var _stall_t: float = 0.0          # detik tanpa bendera dicuri/jatuh -> AI diperintah menyerbu (anti-macet)
var _steals: Array = [0, 0, 0, 0]  # jumlah pencurian per tim (penentu bila skor seri)
var _overtime: bool = false
const CARRY_MAX_SEC: float = 60.0  # pembawa macet -> bendera kembali ke markas
const STALL_RUSH_SEC: float = 20.0
const OVERTIME_SEC: float = 60.0

var _canvas: CanvasLayer = null
var _score_lbls: Array = []
var _timer_lbl: Label = null
var _hint_lbl: Label = null

func setup(main_node: Node, opts: Dictionary) -> void:
	_main = main_node
	_target_score = int(opts.get("target", 3))
	_time_left = float(opts.get("duration", 180.0))
	_scores = [0, 0, 0, 0]
	_steals = [0, 0, 0, 0]
	_stall_t = 0.0
	_overtime = false
	_ended = false
	_build_flags()
	_build_hud()
	_main.show_banner("🚩 FLAGS BATTLE! CURI BENDERA DI DEPAN MARKAS LAWAN (%d POIN)!" % _target_score)

func _exit_tree() -> void:
	if _canvas != null and is_instance_valid(_canvas):
		_canvas.queue_free()
	_canvas = null

func get_ai_target(unit: Node3D) -> Dictionary:
	return FlagsAiHelper.compute_target(unit, _main, _flags, _stall_t >= STALL_RUSH_SEC)

func _flag_stand_pos(team_id: int) -> Vector3:
	var bxz: Vector2 = _main.base_xz(team_id)
	var to_center: Vector2 = -bxz
	if to_center.length_squared() > 0.01:
		to_center = to_center.normalized()
	else:
		to_center = Vector2(1.0, 0.0)
	var fxz: Vector2 = bxz + to_center * FLAG_FRONT_OFFSET
	var gy: float = _main.get_ground_height(fxz.x, fxz.y)
	return Vector3(fxz.x, gy, fxz.y)

func _build_flags() -> void:
	_flags.clear()
	for t in range(4):
		var hp: Vector3 = _flag_stand_pos(t)
		var pal: Dictionary = TeamColors.palette(int(_main.team_color_idx[t]))
		var col: Color = pal["main"]
		var glow: Color = pal["glow"]

		var root := Node3D.new()
		root.position = hp
		add_child(root)

		var pole := MeshInstance3D.new()
		var pm := CylinderMesh.new(); pm.top_radius = 0.10; pm.bottom_radius = 0.14; pm.height = 4.8
		pole.mesh = pm; pole.position = Vector3(0, 2.4, 0)
		var pmat := StandardMaterial3D.new(); pmat.albedo_color = Color(0.95, 0.96, 1.0); pmat.metallic = 0.72
		pole.material_override = pmat
		root.add_child(pole)

		var cloth := MeshInstance3D.new()
		var cm := BoxMesh.new(); cm.size = Vector3(2.4, 1.45, 0.12)
		cloth.mesh = cm; cloth.position = Vector3(1.25, 4.0, 0)
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = col; cmat.emission_enabled = true; cmat.emission = glow; cmat.emission_energy_multiplier = 1.6
		cloth.material_override = cmat
		root.add_child(cloth)

		# Cincin lantai menyala agar zona ambil bendera terlihat jelas
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new(); tm.inner_radius = 2.6; tm.outer_radius = 3.0; tm.rings = 32
		ring.mesh = tm; ring.rotation_degrees.x = 90.0; ring.position = Vector3(0, 0.18, 0)
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = glow; rmat.emission_enabled = true; rmat.emission = glow; rmat.emission_energy_multiplier = 2.2
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring.material_override = rmat
		root.add_child(ring)

		var beam := MeshInstance3D.new()
		var bm := CylinderMesh.new(); bm.top_radius = 0.14; bm.bottom_radius = 0.36; bm.height = 28.0
		beam.mesh = bm; beam.position = Vector3(0, 14.0, 0)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(glow.r, glow.g, glow.b, 0.24); bmat.emission_enabled = true
		bmat.emission = glow; bmat.emission_energy_multiplier = 1.6
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		beam.material_override = bmat
		root.add_child(beam)

		var lbl := Label3D.new()
		lbl.text = "🚩 %s" % TeamColors.short_name(int(_main.team_color_idx[t])).to_upper()
		lbl.position = Vector3(0, 5.4, 0)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 42; lbl.outline_size = 8; lbl.modulate = glow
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
			"ring": ring,
			"lbl": lbl,
		})

func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 16
	add_child(_canvas)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	vbox.offset_left = -260; vbox.offset_right = 260; vbox.offset_top = 12; vbox.offset_bottom = 86
	vbox.add_theme_constant_override("separation", 4)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(vbox)

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.16, 0.90); sb.set_corner_radius_all(14)
	sb.border_color = Color(1.0, 0.82, 0.18); sb.set_border_width_all(2)
	sb.content_margin_left = 12; sb.content_margin_right = 12; sb.content_margin_top = 4; sb.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", sb)
	vbox.add_child(panel)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)

	_timer_lbl = Label.new()
	_timer_lbl.text = "03:00"
	_timer_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_lbl.add_theme_font_size_override("font_size", 16)
	_timer_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.20))
	row.add_child(_timer_lbl)

	_score_lbls.clear()
	for t in range(4):
		var pal: Dictionary = TeamColors.palette(int(_main.team_color_idx[t]))
		var nm: String = TeamColors.short_name(int(_main.team_color_idx[t])).to_upper()
		var lb := Label.new()
		lb.text = "%s 0/%d" % [nm, _target_score]
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lb.add_theme_font_size_override("font_size", 14)
		lb.add_theme_color_override("font_color", pal["glow"])
		row.add_child(lb)
		_score_lbls.append(lb)

	_hint_lbl = Label.new()
	_hint_lbl.text = "🚩 Curi bendera di depan markas lawan lalu bawa ke markasmu!"
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_lbl.add_theme_font_size_override("font_size", 13)
	_hint_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	vbox.add_child(_hint_lbl)

func _process(delta: float) -> void:
	if _ended or _main == null or bool(_main.match_over) or not bool(_main.match_started):
		return
	_anim_t += delta
	_time_left = maxf(0.0, _time_left - delta)

	var mins: int = int(_time_left) / 60
	var secs: int = int(_time_left) % 60
	if _timer_lbl != null:
		_timer_lbl.text = "%02d:%02d" % [mins, secs]

	var units: Array = get_tree().get_nodes_in_group("units")
	var player_carrying: bool = false
	var own_flag_stolen: bool = false
	var any_active: bool = false

	for f in _flags:
		var st: int = int(f["state"])
		var own: int = int(f["owner"])
		var nd: Node3D = f["node"]

		if st != FLAG_HOME:
			any_active = true
		if st == FLAG_HOME or st == FLAG_DROPPED:
			nd.rotation.y += delta * (2.2 if st == FLAG_DROPPED else 0.75)
			if st == FLAG_DROPPED:
				f["drop_t"] = float(f["drop_t"]) - delta
				if float(f["drop_t"]) <= 0.0:
					_return_flag(f, false)
					continue
			var fp: Vector3 = f["pos"]
			for u in units:
				if not is_instance_valid(u) or u.is_dead:
					continue
				if Vector2(u.global_position.x - fp.x, u.global_position.z - fp.z).length() < STEAL_RADIUS:
					if int(u.team) == own:
						if st == FLAG_DROPPED:
							_return_flag(f, true)
							break
					elif not _unit_carries_any_flag(u):
						_steal_flag(f, u)
						break
		elif st == FLAG_CARRIED:
			var c = f["carrier"]   # tanpa tipe: pembawa bisa sudah di-free (assign ke Node3D = error & loop berhenti)
			if c == null or not is_instance_valid(c) or c.is_dead:
				_drop_flag(f)
				continue
			f["carry_t"] = float(f.get("carry_t", 0.0)) + delta
			if float(f["carry_t"]) > CARRY_MAX_SEC:
				# Pembawa macet terlalu lama (tersangkut / tak sampai) -> bendera kembali agar permainan tidak beku
				_return_flag(f, false)
				_main.show_banner("🔄 BENDERA KEMBALI KE MARKAS (PEMBAWA MACET)")
				continue
			if c == _main._active_player:
				player_carrying = true
			if own == 0:
				own_flag_stolen = true
			var cp: Vector3 = c.global_position
			f["pos"] = Vector3(cp.x, _main.get_ground_height(cp.x, cp.z), cp.z)
			nd.position = cp + Vector3(0, 1.55 + sin(_anim_t * 6.0) * 0.14, 0)
			nd.rotation.y = _anim_t * 2.4
			# Cek apakah pembawa bendera sampai di area depan markas sendiri (< SCORE_RADIUS) -> POIN!
			var c_team: int = int(c.team)
			var h_stand: Vector3 = _flag_stand_pos(c_team)
			var h_base: Vector2 = _main.base_xz(c_team)
			var near_stand: bool = Vector2(cp.x - h_stand.x, cp.z - h_stand.z).length() < SCORE_RADIUS
			var near_base: bool = Vector2(cp.x - h_base.x, cp.z - h_base.y).length() < SCORE_RADIUS
			if near_stand or near_base:
				_score_flag(f, c_team)
				if _ended:
					return

	if any_active:
		_stall_t = 0.0
	else:
		_stall_t += delta
		if absf(_stall_t - STALL_RUSH_SEC) < delta and _hint_lbl != null:
			_main.show_banner("⚡ SEMUA PASUKAN SERBU! CURI BENDERA SEKARANG!")

	if _hint_lbl != null:
		if player_carrying:
			_hint_lbl.text = "🏃 KAMU BAWA BENDERA LAWAN! LARI PULANG KE MARKASMU!"
		elif own_flag_stolen:
			_hint_lbl.text = "🚨 BENDERAMU DICURI! KEJAR & HENTIKAN PEMBAWA BENDERA!"
		else:
			_hint_lbl.text = "🚩 Curi bendera di depan markas lawan lalu bawa pulang!"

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
	f["carry_t"] = 0.0
	_steals[int(u.team)] = int(_steals[int(u.team)]) + 1
	(f["beam"] as Node3D).visible = false
	(f["ring"] as Node3D).visible = false
	var tn: String = TeamColors.short_name(int(_main.team_color_idx[int(u.team)])).to_upper()
	var on: String = TeamColors.short_name(int(_main.team_color_idx[int(f["owner"])])).to_upper()
	(f["lbl"] as Label3D).text = "🚩 DIBAWA %s" % tn
	_main.play_sfx("build", 0.5)
	_main.show_banner("🚩 TIM %s MENCURI BENDERA %s!" % [tn, on])

func _drop_flag(f: Dictionary) -> void:
	f["state"] = FLAG_DROPPED
	f["carrier"] = null
	f["drop_t"] = 12.0
	(f["node"] as Node3D).position = f["pos"]
	(f["beam"] as Node3D).visible = true
	(f["ring"] as Node3D).visible = true
	(f["lbl"] as Label3D).text = "🚩 JATUH!"
	_main.show_banner("⚠ BENDERA JATUH DI ARENA! REBUT ATAU KEMBALIKAN!")

func _return_flag(f: Dictionary, by_owner: bool) -> void:
	f["state"] = FLAG_HOME
	f["carrier"] = null
	f["pos"] = f["home_pos"]
	(f["node"] as Node3D).position = f["home_pos"]
	(f["beam"] as Node3D).visible = true
	(f["ring"] as Node3D).visible = true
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
	_main.play_sfx("victory", 0.7)
	_main.show_banner("🏆 POIN BENDERA UNTUK TIM %s! (%d/%d)" % [tn, int(_scores[scorer_team]), _target_score])
	if scorer_team == 0:
		_main.add_player_xp(120, f["home_pos"] + Vector3(0, 2.0, 0))
	if int(_scores[scorer_team]) >= _target_score:
		_declare_winner(scorer_team)

func _finish_by_score() -> void:
	var best_s: int = -1
	var leaders: Array = []
	for t in range(4):
		var sc: int = int(_scores[t])
		if sc > best_s:
			best_s = sc
			leaders = [t]
		elif sc == best_s:
			leaders.append(t)
	if leaders.size() == 1:
		_declare_winner(int(leaders[0]))
		return
	# Seri -> perpanjangan waktu sekali: poin berikutnya langsung menang (sudden death)
	if not _overtime:
		_overtime = true
		_time_left = OVERTIME_SEC
		_target_score = best_s + 1
		for t in range(4):
			if t < _score_lbls.size():
				var tn: String = TeamColors.short_name(int(_main.team_color_idx[t])).to_upper()
				(_score_lbls[t] as Label).text = "%s %d/%d" % [tn, int(_scores[t]), _target_score]
		_main.show_banner("⏱ SERI! PERPANJANGAN %d DETIK — POIN BERIKUTNYA MENANG!" % int(OVERTIME_SEC))
		return
	# Masih seri: pemenang = paling banyak mencuri bendera; kalau tetap sama -> seri (dianggap tidak menang)
	var best_st: int = -1
	var st_leaders: Array = []
	for t in leaders:
		var stl: int = int(_steals[int(t)])
		if stl > best_st:
			best_st = stl
			st_leaders = [int(t)]
		elif stl == best_st:
			st_leaders.append(int(t))
	if st_leaders.size() == 1:
		_declare_winner(int(st_leaders[0]))
	else:
		_declare_draw()

func _declare_draw() -> void:
	if _ended:
		return
	_ended = true
	if "stats" in _main:
		var best_enemy: int = 0
		for et in range(1, 4):
			best_enemy = maxi(best_enemy, int(_scores[et]))
		_main.stats.mode_result(int(_scores[0]), {"score_own": int(_scores[0]), "score_best_enemy": best_enemy, "target": _target_score})
	_main._finish_match("🚩 SERI! TIDAK ADA PEMENANG FLAGS", false)

func _declare_winner(win_t: int) -> void:
	if _ended:
		return
	_ended = true
	if "stats" in _main:
		var best_enemy: int = 0
		for et in range(1, 4):
			best_enemy = maxi(best_enemy, int(_scores[et]))
		_main.stats.mode_result(int(_scores[0]), {"score_own": int(_scores[0]), "score_best_enemy": best_enemy, "target": _target_score})
	var wname: String = TeamColors.color_name(int(_main.team_color_idx[win_t])).to_upper()
	if win_t == 0:
		VictoryShowcase.launch(_main, TeamColors.palette(int(_main.team_color_idx[0]))["main"], Color(1.0, 0.84, 0.18), 4)
		_main._finish_match("🚩 KEMENANGAN FLAGS TIM %s!" % wname, true)
	else:
		_main._finish_match("🚩 TIM %s JUARA FLAGS!" % wname, false)
