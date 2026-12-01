extends Node3D
# BombController.gd — Kontroler 3D modular untuk Bomb Mode (C4 Drop Acak + Timer 15 Detik + Defuse 3 Detik).
# Ditempelkan sebagai child Main.gd ketika match_mode == "bomb".

const TeamColors = preload("res://scripts/TeamColors.gd")
const BombAiHelper = preload("res://modes/bomb/BombAiHelper.gd")

const STATE_RESPAWN: int = 0
const STATE_GROUND: int = 1
const STATE_CARRIED: int = 2
const STATE_PLANTED: int = 3

var _main: Node = null
var _fuse_duration: float = 10.0
var _defuse_duration: float = 3.5
var _respawn_delay: float = 6.0

var _state: int = STATE_RESPAWN
var _bomb_pos: Vector3 = Vector3.ZERO
var _carrier: Node3D = null
var _planted_team: int = -1
var _planter_team: int = -1
var _fuse_left: float = 10.0
var _defuse_prog: float = 0.0
var _respawn_t: float = 6.0
var _beep_t: float = 0.0
var _anim_t: float = 0.0

# 3D Nodes
var _bomb_root: Node3D = null
var _beam_mesh: MeshInstance3D = null
var _ring_mesh: MeshInstance3D = null
var _led_mat: StandardMaterial3D = null
var _lbl_3d: Label3D = null

# HUD Overlay khusus status bom
var _canvas: CanvasLayer = null
var _status_panel: PanelContainer = null
var _status_lbl: Label = null
var _prog_bar: ProgressBar = null
var _sb_panel: StyleBoxFlat = null

func setup(main_node: Node, opts: Dictionary) -> void:
	_main = main_node
	_fuse_duration = float(opts.get("fuse", 10.0))
	_defuse_duration = float(opts.get("defuse", 3.5))
	_build_bomb_visuals()
	_build_bomb_hud()
	# Beri jeda persiapan 6 detik di awal agar semua tim sempat merakit senjata sebelum bom jatuh acak!
	_state = STATE_RESPAWN
	_respawn_t = 6.0
	_bomb_root.visible = false
	if _main != null:
		_main.show_banner("⏳ RAKIT SENJATA DULU! BOM C4 JATUH DI LOKASI ACAK DALAM 6 DETIK!")

func get_ai_target(unit: Node3D) -> Dictionary:
	return BombAiHelper.compute_target(unit, _main, _state, _bomb_pos, _carrier, _planted_team, _planter_team)

func _build_bomb_visuals() -> void:
	_bomb_root = Node3D.new()
	add_child(_bomb_root)

	# Badan C4 Taktis (kotak baja gelap + plat kuning + LED merah berkedip)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(1.15, 0.52, 0.82)
	body.mesh = bm; body.position = Vector3(0, 0.30, 0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.14, 0.16, 0.22); bmat.metallic = 0.65; bmat.roughness = 0.32
	body.material_override = bmat
	_bomb_root.add_child(body)

	var strap := MeshInstance3D.new()
	var sm := BoxMesh.new(); sm.size = Vector3(1.20, 0.16, 0.88)
	strap.mesh = sm; strap.position = Vector3(0, 0.44, 0)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(1.0, 0.72, 0.12); smat.emission_enabled = true; smat.emission = Color(1.0, 0.56, 0.10); smat.emission_energy_multiplier = 1.4
	strap.material_override = smat
	_bomb_root.add_child(strap)

	var led := MeshInstance3D.new()
	var lm := SphereMesh.new(); lm.radius = 0.24; lm.height = 0.24
	led.mesh = lm; led.position = Vector3(0, 0.66, 0)
	_led_mat = StandardMaterial3D.new()
	_led_mat.albedo_color = Color(1.0, 0.18, 0.14); _led_mat.emission_enabled = true
	_led_mat.emission = Color(1.0, 0.16, 0.12); _led_mat.emission_energy_multiplier = 2.6
	led.material_override = _led_mat
	_bomb_root.add_child(led)

	# Pilar cahaya oranye-merah ke langit saat bom di tanah / terpasang
	_beam_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new(); cyl.top_radius = 0.18; cyl.bottom_radius = 0.45; cyl.height = 38.0
	_beam_mesh.mesh = cyl; _beam_mesh.position = Vector3(0, 19.0, 0)
	var beam_m := StandardMaterial3D.new()
	beam_m.albedo_color = Color(1.0, 0.36, 0.12, 0.28); beam_m.emission_enabled = true
	beam_m.emission = Color(1.0, 0.32, 0.10); beam_m.emission_energy_multiplier = 1.9
	beam_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mesh.material_override = beam_m
	_bomb_root.add_child(_beam_mesh)

	# Cincin bahaya menyala di sekitar bom saat terpasang
	_ring_mesh = MeshInstance3D.new()
	var tor := TorusMesh.new(); tor.inner_radius = 6.2; tor.outer_radius = 6.7; tor.rings = 48
	_ring_mesh.mesh = tor; _ring_mesh.position = Vector3(0, 0.25, 0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 0.20, 0.16, 0.85); rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.22, 0.16); rmat.emission_energy_multiplier = 2.2
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mesh.material_override = rmat
	_ring_mesh.visible = false
	_bomb_root.add_child(_ring_mesh)

	_lbl_3d = Label3D.new()
	_lbl_3d.text = "💣 BOM C4"
	_lbl_3d.position = Vector3(0, 1.85, 0)
	_lbl_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_lbl_3d.font_size = 44; _lbl_3d.outline_size = 8; _lbl_3d.modulate = Color(1.0, 0.82, 0.20)
	_bomb_root.add_child(_lbl_3d)

func _build_bomb_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 16
	add_child(_canvas)

	_status_panel = PanelContainer.new()
	_status_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_status_panel.offset_left = -220
	_status_panel.offset_right = 220
	_status_panel.offset_top = 12
	_status_panel.offset_bottom = 66
	_sb_panel = StyleBoxFlat.new()
	_sb_panel.bg_color = Color(0.06, 0.09, 0.18, 0.90)
	_sb_panel.set_corner_radius_all(14)
	_sb_panel.border_color = Color(1.0, 0.46, 0.16)
	_sb_panel.set_border_width_all(2)
	_sb_panel.content_margin_left = 14; _sb_panel.content_margin_right = 14
	_sb_panel.content_margin_top = 5; _sb_panel.content_margin_bottom = 5
	_status_panel.add_theme_stylebox_override("panel", _sb_panel)
	_canvas.add_child(_status_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	_status_panel.add_child(v)

	_status_lbl = Label.new()
	_status_lbl.text = "⏳ RAKIT SENJATA! BOM C4 SEGERA JATUH ACAK..."
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override("font_size", 14)
	_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.24))
	v.add_child(_status_lbl)

	_prog_bar = ProgressBar.new()
	_prog_bar.show_percentage = false
	_prog_bar.custom_minimum_size = Vector2(0, 8)
	_prog_bar.min_value = 0.0; _prog_bar.max_value = 100.0; _prog_bar.value = 0.0
	_prog_bar.visible = false
	var bg := StyleBoxFlat.new(); bg.bg_color = Color(0.03, 0.05, 0.10, 0.9); bg.set_corner_radius_all(4)
	var fl := StyleBoxFlat.new(); fl.bg_color = Color(1.0, 0.24, 0.18); fl.set_corner_radius_all(4)
	_prog_bar.add_theme_stylebox_override("background", bg)
	_prog_bar.add_theme_stylebox_override("fill", fl)
	v.add_child(_prog_bar)

func _pick_random_drop_xz() -> Vector2:
	for _i in range(36):
		var ang: float = randf() * TAU
		var rad: float = randf_range(9.0, 28.0)
		var x: float = cos(ang) * rad
		var z: float = sin(ang) * rad
		if _main != null and _main.has_method("is_free_point") and not _main.is_free_point(x, z):
			continue
		var too_close: bool = false
		if _main != null:
			for t in range(4):
				if bool(_main.team_alive[t]):
					var bxz: Vector2 = _main.base_xz(t)
					if Vector2(x - bxz.x, z - bxz.y).length() < 16.0:
						too_close = true
						break
		if not too_close:
			return Vector2(x, z)
	var fa: float = randf() * TAU
	return Vector2(cos(fa) * 14.0, sin(fa) * 14.0)

func _sector_name(xz: Vector2) -> String:
	if xz.length() < 6.0:
		return "TENGAH"
	var ns: String = "UTARA" if xz.y < -5.0 else ("SELATAN" if xz.y > 5.0 else "")
	var ew: String = "TIMUR" if xz.x > 5.0 else ("BARAT" if xz.x < -5.0 else "")
	if ns != "" and ew != "":
		return "%s %s" % [ns, ew]
	return ns if ns != "" else ew

func _spawn_bomb_random() -> void:
	_state = STATE_GROUND
	_carrier = null
	_planted_team = -1
	_planter_team = -1
	_defuse_prog = 0.0
	var xz: Vector2 = _pick_random_drop_xz()
	var gy: float = _main.get_ground_height(xz.x, xz.y) if _main != null else 0.0
	_bomb_pos = Vector3(xz.x, gy, xz.y)
	_bomb_root.visible = true
	_bomb_root.position = _bomb_pos
	_beam_mesh.visible = true
	_ring_mesh.visible = false
	_lbl_3d.text = "💣 BOM C4"
	_lbl_3d.modulate = Color(1.0, 0.82, 0.20)
	if _main != null:
		_main.play_sfx("powerup", 0.75)
		_main.show_banner("💣 BOM C4 JATUH DI SEKTOR %s! INTEL BURU & REBUT!" % _sector_name(xz))

func _process(delta: float) -> void:
	if _main == null or bool(_main.match_over) or not bool(_main.match_started):
		return
	_anim_t += delta

	if _state == STATE_RESPAWN:
		_respawn_t -= delta
		_status_lbl.text = "⏳ BOM C4 JATUH ACAK DALAM %.0f DETIK — RAKIT SENJATA!" % ceilf(maxf(0.0, _respawn_t))
		_prog_bar.visible = false
		if _respawn_t <= 0.0:
			_spawn_bomb_random()
		return

	if _state == STATE_GROUND:
		_bomb_root.position = _bomb_pos + Vector3(0, sin(_anim_t * 3.5) * 0.18, 0)
		_bomb_root.rotation.y += delta * 1.4
		_status_lbl.text = "💣 BOM C4 DI SEKTOR %s — REBUT & BAWA KE MARKAS LAWAN!" % _sector_name(Vector2(_bomb_pos.x, _bomb_pos.z))
		_sb_panel.border_color = Color(1.0, 0.68, 0.18)
		_prog_bar.visible = false
		# Cek unit terdekat yang mengambil bom (< 2.5m)
		for u in get_tree().get_nodes_in_group("units"):
			if not is_instance_valid(u) or u.is_dead:
				continue
			if Vector2(u.global_position.x - _bomb_pos.x, u.global_position.z - _bomb_pos.z).length() < 2.5:
				_pick_up_bomb(u)
				break
		return

	if _state == STATE_CARRIED:
		if _carrier == null or not is_instance_valid(_carrier) or _carrier.is_dead:
			_drop_bomb(_bomb_pos)
			return
		var cp: Vector3 = _carrier.global_position
		_bomb_pos = Vector3(cp.x, _main.get_ground_height(cp.x, cp.z), cp.z)
		_bomb_root.position = cp + Vector3(0, 2.75 + sin(_anim_t * 6.0) * 0.14, 0)
		_bomb_root.rotation.y += delta * 3.0
		var t_name: String = TeamColors.short_name(int(_main.team_color_idx[int(_carrier.team)])).to_upper()
		var me_tag: String = " (KAMU!)" if _carrier == _main._active_player else ""
		_status_lbl.text = "💣 BOM DIBAWA TIM %s%s — MENUJU MARKAS LAWAN!" % [t_name, me_tag]
		_sb_panel.border_color = TeamColors.palette(int(_main.team_color_idx[int(_carrier.team)]))["glow"]
		_prog_bar.visible = false
		# Cek apakah pembawa bom masuk area markas musuh (< 7.4m) -> AUTO-PLANT!
		for t in range(4):
			if t == int(_carrier.team) or not bool(_main.team_alive[t]):
				continue
			var bxz: Vector2 = _main.base_xz(t)
			if Vector2(cp.x - bxz.x, cp.z - bxz.y).length() < 7.4:
				_plant_bomb(t, int(_carrier.team), bxz)
				break
		return

	if _state == STATE_PLANTED:
		_fuse_left = maxf(0.0, _fuse_left - delta)
		# Kedip LED & bunyi bip makin cepat menjelang ledakan
		var pulse_spd: float = 5.0 + (1.0 - _fuse_left / maxf(1.0, _fuse_duration)) * 18.0
		var flash: float = 0.5 + 0.5 * sin(_anim_t * pulse_spd)
		_led_mat.emission_energy_multiplier = 1.2 + flash * 3.6
		_ring_mesh.scale = Vector3.ONE * (0.94 + flash * 0.12)
		_beep_t -= delta
		if _beep_t <= 0.0:
			_beep_t = maxf(0.18, (_fuse_left / maxf(1.0, _fuse_duration)) * 0.95)
			_main.play_sfx("switch", -4.0)

		# Cek DEFUSE: pemilik markas berdiri < 5.6m dari bom DAN tidak sedang diblokir penyerang < 5.2m
		var defender_near: bool = false
		var attacker_blocking: bool = false
		for u in get_tree().get_nodes_in_group("units"):
			if not is_instance_valid(u) or u.is_dead:
				continue
			var d2: float = Vector2(u.global_position.x - _bomb_pos.x, u.global_position.z - _bomb_pos.z).length()
			if int(u.team) == _planted_team and d2 < 5.6:
				defender_near = true
			elif int(u.team) == _planter_team and d2 < 5.2:
				attacker_blocking = true
		var defusing: bool = defender_near and not attacker_blocking
		if defusing:
			_defuse_prog = minf(_defuse_duration, _defuse_prog + delta)
			var pct: int = int(roundf((_defuse_prog / _defuse_duration) * 100.0))
			_lbl_3d.text = "🔧 DEFUSE %d%% · %.1fd" % [pct, _fuse_left]
			_lbl_3d.modulate = Color(0.24, 0.94, 1.0)
			if _defuse_prog >= _defuse_duration:
				_defuse_bomb()
				return
		else:
			_defuse_prog = maxf(0.0, _defuse_prog - delta * 0.6)
			_lbl_3d.text = "🔥 MELEDAK %.1fd" % _fuse_left
			_lbl_3d.modulate = Color(1.0, 0.24, 0.18)

		var tgt_name: String = TeamColors.short_name(int(_main.team_color_idx[_planted_team])).to_upper()
		if defusing:
			_status_lbl.text = "🔧 MENJINAKKAN BOM DI MARKAS %s (%d%%) · %.1fd" % [tgt_name, int(roundf(_defuse_prog / _defuse_duration * 100.0)), _fuse_left]
			_sb_panel.border_color = Color(0.24, 0.94, 1.0)
			_prog_bar.value = (_defuse_prog / _defuse_duration) * 100.0
		else:
			_status_lbl.text = "🔥 BOM TERPASANG DI MARKAS %s — %.1f DETIK!" % [tgt_name, _fuse_left]
			_sb_panel.border_color = Color(1.0, 0.22, 0.18)
			_prog_bar.value = (_fuse_left / maxf(1.0, _fuse_duration)) * 100.0
		_prog_bar.visible = true

		if _fuse_left <= 0.0:
			_detonate_bomb()

func _pick_up_bomb(u: Node3D) -> void:
	_state = STATE_CARRIED
	_carrier = u
	_beam_mesh.visible = false
	_ring_mesh.visible = false
	_lbl_3d.text = "💣 PEMBAWA BOM"
	_lbl_3d.modulate = Color(1.0, 0.86, 0.20)
	_main.play_sfx("build", 0.4)
	var tn: String = TeamColors.short_name(int(_main.team_color_idx[int(u.team)])).to_upper()
	_main.show_banner("💣 TIM %s MEREBUT BOM! KAWAL KE MARKAS LAWAN!" % tn)

func _drop_bomb(at_pos: Vector3) -> void:
	_state = STATE_GROUND
	_carrier = null
	_bomb_pos = Vector3(at_pos.x, _main.get_ground_height(at_pos.x, at_pos.z), at_pos.z)
	_bomb_root.position = _bomb_pos
	_beam_mesh.visible = true
	_ring_mesh.visible = false
	_lbl_3d.text = "💣 BOM JATUH!"
	_lbl_3d.modulate = Color(1.0, 0.56, 0.16)
	_main.show_banner("⚠ PEMBAWA BOM GUGUR! BOM JATUH DI ARENA!")

func _plant_bomb(target_team: int, planter_team: int, bxz: Vector2) -> void:
	_state = STATE_PLANTED
	_carrier = null
	_planted_team = target_team
	_planter_team = planter_team
	_fuse_left = _fuse_duration
	_defuse_prog = 0.0
	_beep_t = 0.2
	_bomb_pos = Vector3(bxz.x, _main.get_ground_height(bxz.x, bxz.y), bxz.y)
	_bomb_root.position = _bomb_pos
	_bomb_root.rotation = Vector3.ZERO
	_beam_mesh.visible = true
	_ring_mesh.visible = true
	_main.play_sfx("explosion", -2.0)
	var tn: String = TeamColors.short_name(int(_main.team_color_idx[target_team])).to_upper()
	_main.show_banner("🚨 BOM TERPASANG DI MARKAS %s! (%d DETIK UNTUK DEFUSE!)" % [tn, int(_fuse_duration)])

func _defuse_bomb() -> void:
	var tn: String = TeamColors.short_name(int(_main.team_color_idx[_planted_team])).to_upper()
	_main.play_sfx("victory", 0.3)
	_main.show_banner("🛡 BOM BERHASIL DIJINAKKAN OLEH TIM %s!" % tn)
	if _planted_team == 0 and "stats" in _main:
		_main.stats.add("objectives")
	_state = STATE_RESPAWN
	_respawn_t = _respawn_delay
	_bomb_root.visible = false
	_planted_team = -1
	_planter_team = -1

func _detonate_bomb() -> void:
	var tgt: int = _planted_team
	var plt: int = _planter_team
	_bomb_root.visible = false
	_state = STATE_RESPAWN
	_respawn_t = _respawn_delay
	_planted_team = -1
	_planter_team = -1
	if _main != null and tgt >= 0 and bool(_main.team_alive[tgt]):
		var tn: String = TeamColors.short_name(int(_main.team_color_idx[tgt])).to_upper()
		_main.add_camera_shake(1.2)
		_main.play_sfx("explosion", 1.2)
		_main.show_banner("💥 BOOM!! MARKAS %s HANCUR OLEH BOM C4!" % tn)
		# attacker_team == -99 menandakan ledakan bom sah yang menembus kekebalan peluru markas
		_main.damage_base(tgt, 9999.0, -99)
		if plt == 0 and tgt != 0:
			if "stats" in _main:
				_main.stats.add("bases_destroyed")
			_main.add_player_xp(150, _bomb_pos + Vector3(0, 2.0, 0))
