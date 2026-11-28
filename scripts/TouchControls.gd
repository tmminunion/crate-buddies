extends Control

signal fire_pressed
signal crate_pressed
signal build_pressed
signal switch_pressed
signal order_toggled
signal mute_toggled
signal bgm_toggled
signal menu_requested
signal start_match_requested(map_name: String, difficulty: String)
signal restart_pressed

var joystick_vector: Vector2 = Vector2.ZERO
var _fire_held: bool = false
var _menu_open: bool = true
var _selected_map: String = "island"
var _selected_diff: String = "normal"

var _joy_touch_id: int = -1
var _joy_center: Vector2 = Vector2(150, 560)
var _joy_knob_pos: Vector2 = Vector2(150, 560)
var _joy_radius: float = 82.0

# Minimap state (world X in [-23, 23], Z in [-16, 16])
var _mm_rect: Rect2 = Rect2(540, 575, 200, 128)
var _mm_blue_units: Array = []
var _mm_red_units: Array = []
var _mm_crates: Array = []
var _mm_player_pos: Vector2 = Vector2.ZERO
var _mm_has_player: bool = false

var _timer_label: Label
var _blue_hp_label: Label
var _red_hp_label: Label
var _weapon_label: Label
var _banner_label: Label
var _order_btn: Button
var _mute_btn: Button
var _bgm_btn: Button
var _menu_btn: Button
var _action_anchor: Control
var _end_panel: PanelContainer
var _end_title: Label
var _end_stats: Label
var _setup_panel: PanelContainer
var _map_btns: Dictionary = {}
var _diff_btns: Dictionary = {}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_hud()
	_build_setup_menu()
	_reposition_joystick()
	set_menu_visible(true)

func is_fire_held() -> bool:
	return _fire_held and not _menu_open

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_reposition_joystick()

func _reposition_joystick() -> void:
	var vp := get_viewport_rect().size
	if vp.x <= 0 or vp.y <= 0:
		return
	_joy_center = Vector2(155.0, vp.y - 155.0)
	if _joy_touch_id == -1:
		_joy_knob_pos = _joy_center

	var mm_w := clampf(vp.x * 0.165, 165.0, 220.0)
	var mm_h := mm_w * 0.68
	_mm_rect = Rect2((vp.x - mm_w) * 0.5, vp.y - mm_h - 14.0, mm_w, mm_h)
	queue_redraw()

func _build_hud() -> void:
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 18
	top_bar.offset_right = -18
	top_bar.offset_top = 14
	top_bar.offset_bottom = 66
	top_bar.add_theme_constant_override("separation", 12)
	add_child(top_bar)

	_blue_hp_label = _make_pill_label("BIRU: 500 HP | 2", Color(0.1, 0.45, 0.95, 0.88))
	top_bar.add_child(_blue_hp_label)

	var spacer1 := Control.new()
	spacer1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(spacer1)

	_timer_label = _make_pill_label("05:00", Color(0.08, 0.1, 0.16, 0.9))
	_timer_label.add_theme_font_size_override("font_size", 24)
	top_bar.add_child(_timer_label)

	var spacer2 := Control.new()
	spacer2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(spacer2)

	_red_hp_label = _make_pill_label("MERAH: 500 HP | 2", Color(0.88, 0.18, 0.18, 0.88))
	top_bar.add_child(_red_hp_label)

	# Sub-row top-left: AI order + SFX + BGM + Menu
	_order_btn = _make_action_btn("AI: KUMPUL PETI", Color(0.12, 0.25, 0.45, 0.92), 15)
	_order_btn.position = Vector2(18, 76)
	_order_btn.size = Vector2(168, 42)
	_order_btn.pressed.connect(func(): order_toggled.emit())
	add_child(_order_btn)

	_mute_btn = _make_action_btn("SFX ON", Color(0.12, 0.38, 0.3, 0.92), 14)
	_mute_btn.position = Vector2(194, 76)
	_mute_btn.size = Vector2(82, 42)
	_mute_btn.pressed.connect(func(): mute_toggled.emit())
	add_child(_mute_btn)

	_bgm_btn = _make_action_btn("BGM ON", Color(0.16, 0.32, 0.56, 0.92), 14)
	_bgm_btn.position = Vector2(284, 76)
	_bgm_btn.size = Vector2(86, 42)
	_bgm_btn.pressed.connect(func(): bgm_toggled.emit())
	add_child(_bgm_btn)

	_menu_btn = _make_action_btn("MENU", Color(0.24, 0.26, 0.34, 0.92), 14)
	_menu_btn.position = Vector2(378, 76)
	_menu_btn.size = Vector2(78, 42)
	_menu_btn.pressed.connect(func(): menu_requested.emit())
	add_child(_menu_btn)

	_weapon_label = _make_pill_label("SENJATA: TANGAN", Color(0.12, 0.15, 0.24, 0.88))
	_weapon_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_weapon_label.offset_left = -265
	_weapon_label.offset_right = -18
	_weapon_label.offset_top = 76
	_weapon_label.offset_bottom = 118
	add_child(_weapon_label)

	_banner_label = _make_pill_label("", Color(0.05, 0.45, 0.4, 0.94))
	_banner_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_label.offset_left = -260
	_banner_label.offset_right = 260
	_banner_label.offset_top = 80
	_banner_label.offset_bottom = 124
	_banner_label.visible = false
	add_child(_banner_label)

	# Right-side Android Action Cluster
	_action_anchor = Control.new()
	_action_anchor.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_action_anchor.offset_left = -330
	_action_anchor.offset_top = -280
	_action_anchor.offset_right = -16
	_action_anchor.offset_bottom = -16
	add_child(_action_anchor)

	var btn_fire := _make_action_btn("TEMBAK", Color(0.92, 0.22, 0.18, 0.92), 20)
	btn_fire.position = Vector2(175, 130)
	btn_fire.size = Vector2(126, 118)
	btn_fire.button_down.connect(func():
		_fire_held = true
		fire_pressed.emit()
	)
	btn_fire.button_up.connect(func(): _fire_held = false)
	btn_fire.mouse_exited.connect(func(): _fire_held = false)
	_action_anchor.add_child(btn_fire)

	var btn_crate := _make_action_btn("PETI", Color(0.92, 0.68, 0.08, 0.92), 18)
	btn_crate.position = Vector2(36, 148)
	btn_crate.size = Vector2(118, 96)
	btn_crate.pressed.connect(func(): crate_pressed.emit())
	_action_anchor.add_child(btn_crate)

	var btn_build := _make_action_btn("BUILD", Color(0.04, 0.72, 0.85, 0.92), 18)
	btn_build.position = Vector2(175, 22)
	btn_build.size = Vector2(126, 88)
	btn_build.pressed.connect(func(): build_pressed.emit())
	_action_anchor.add_child(btn_build)

	var btn_switch := _make_action_btn("GANTI", Color(0.24, 0.44, 0.92, 0.92), 16)
	btn_switch.position = Vector2(46, 40)
	btn_switch.size = Vector2(108, 74)
	btn_switch.pressed.connect(func(): switch_pressed.emit())
	_action_anchor.add_child(btn_switch)

	# End-of-match panel with scoreboard
	_end_panel = PanelContainer.new()
	_end_panel.set_anchors_preset(Control.PRESET_CENTER)
	_end_panel.offset_left = -260
	_end_panel.offset_right = 260
	_end_panel.offset_top = -155
	_end_panel.offset_bottom = 155
	_end_panel.visible = false
	var pstyle := StyleBoxFlat.new()
	pstyle.bg_color = Color(0.06, 0.09, 0.16, 0.96)
	pstyle.border_color = Color(0.0, 0.88, 1.0)
	pstyle.set_border_width_all(3)
	pstyle.set_corner_radius_all(20)
	pstyle.content_margin_left = 22
	pstyle.content_margin_right = 22
	pstyle.content_margin_top = 18
	pstyle.content_margin_bottom = 18
	_end_panel.add_theme_stylebox_override("panel", pstyle)
	add_child(_end_panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 12)
	_end_panel.add_child(vbox)

	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 28)
	_end_title.add_theme_color_override("font_color", Color(0.0, 0.95, 1.0))
	vbox.add_child(_end_title)

	_end_stats = Label.new()
	_end_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_stats.add_theme_font_size_override("font_size", 16)
	_end_stats.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	vbox.add_child(_end_stats)

	var end_btns := HBoxContainer.new()
	end_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	end_btns.add_theme_constant_override("separation", 14)
	vbox.add_child(end_btns)

	var restart_btn := _make_action_btn("MAIN LAGI", Color(0.0, 0.82, 0.45, 0.98), 20)
	restart_btn.custom_minimum_size = Vector2(180, 52)
	restart_btn.pressed.connect(func(): restart_pressed.emit())
	end_btns.add_child(restart_btn)

	var back_menu_btn := _make_action_btn("PILIH ARENA", Color(0.2, 0.42, 0.88, 0.98), 18)
	back_menu_btn.custom_minimum_size = Vector2(165, 52)
	back_menu_btn.pressed.connect(func(): menu_requested.emit())
	end_btns.add_child(back_menu_btn)

func _build_setup_menu() -> void:
	_setup_panel = PanelContainer.new()
	_setup_panel.set_anchors_preset(Control.PRESET_CENTER)
	_setup_panel.offset_left = -310
	_setup_panel.offset_right = 310
	_setup_panel.offset_top = -225
	_setup_panel.offset_bottom = 225
	var pstyle := StyleBoxFlat.new()
	pstyle.bg_color = Color(0.05, 0.08, 0.15, 0.94)
	pstyle.border_color = Color(0.0, 0.88, 1.0, 0.9)
	pstyle.set_border_width_all(3)
	pstyle.set_corner_radius_all(24)
	pstyle.content_margin_left = 26
	pstyle.content_margin_right = 26
	pstyle.content_margin_top = 20
	pstyle.content_margin_bottom = 20
	_setup_panel.add_theme_stylebox_override("panel", pstyle)
	add_child(_setup_panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	_setup_panel.add_child(vbox)

	var title := Label.new()
	title.text = "CRATE BUDDIES 3D"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(0.0, 0.92, 1.0))
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "1 Peti: Pistol  |  2 Peti: Buddy/Bazooka  |  3 Peti: Heavy  |  4 Peti: MINI TANK!"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
	vbox.add_child(sub)

	var map_lbl := Label.new()
	map_lbl.text = "PILIH ARENA"
	map_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_lbl.add_theme_font_size_override("font_size", 16)
	map_lbl.add_theme_color_override("font_color", Color(0.65, 0.78, 0.92))
	vbox.add_child(map_lbl)

	var map_row := HBoxContainer.new()
	map_row.alignment = BoxContainer.ALIGNMENT_CENTER
	map_row.add_theme_constant_override("separation", 12)
	vbox.add_child(map_row)

	for m in [["island", "ISLAND"], ["canyon", "CANYON"], ["factory", "FACTORY"]]:
		var key: String = m[0]
		var b := _make_action_btn(m[1], Color(0.14, 0.2, 0.34, 0.95), 17)
		b.custom_minimum_size = Vector2(160, 48)
		b.pressed.connect(func():
			_selected_map = key
			_refresh_setup_highlights()
		)
		map_row.add_child(b)
		_map_btns[key] = b

	var diff_lbl := Label.new()
	diff_lbl.text = "LEVEL AI LAWAN"
	diff_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	diff_lbl.add_theme_font_size_override("font_size", 16)
	diff_lbl.add_theme_color_override("font_color", Color(0.65, 0.78, 0.92))
	vbox.add_child(diff_lbl)

	var diff_row := HBoxContainer.new()
	diff_row.alignment = BoxContainer.ALIGNMENT_CENTER
	diff_row.add_theme_constant_override("separation", 12)
	vbox.add_child(diff_row)

	for d in [["easy", "EASY"], ["normal", "NORMAL"], ["hard", "HARD"]]:
		var key: String = d[0]
		var b := _make_action_btn(d[1], Color(0.14, 0.2, 0.34, 0.95), 17)
		b.custom_minimum_size = Vector2(160, 48)
		b.pressed.connect(func():
			_selected_diff = key
			_refresh_setup_highlights()
		)
		diff_row.add_child(b)
		_diff_btns[key] = b

	var start_btn := _make_action_btn("MULAI PERTEMPURAN!", Color(0.0, 0.82, 0.45, 0.98), 22)
	start_btn.custom_minimum_size = Vector2(300, 58)
	start_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start_btn.pressed.connect(func(): start_match_requested.emit(_selected_map, _selected_diff))
	vbox.add_child(start_btn)

	_refresh_setup_highlights()

func _refresh_setup_highlights() -> void:
	for k in _map_btns.keys():
		var b: Button = _map_btns[k]
		var col := Color(0.04, 0.68, 0.88, 0.98) if k == _selected_map else Color(0.14, 0.2, 0.32, 0.9)
		_recolor_btn(b, col)
	for k in _diff_btns.keys():
		var b: Button = _diff_btns[k]
		var col := Color(0.92, 0.56, 0.08, 0.98) if k == _selected_diff else Color(0.14, 0.2, 0.32, 0.9)
		_recolor_btn(b, col)

func _recolor_btn(btn: Button, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(16)
	sb.border_color = Color(1, 1, 1, 0.5)
	sb.set_border_width_all(2)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	var sbp := sb.duplicate() as StyleBoxFlat
	sbp.bg_color = col.darkened(0.2)
	btn.add_theme_stylebox_override("pressed", sbp)

func set_menu_visible(vis: bool) -> void:
	_menu_open = vis
	_setup_panel.visible = vis
	_action_anchor.visible = not vis
	_order_btn.visible = not vis
	_bgm_btn.visible = not vis
	_menu_btn.visible = not vis
	_weapon_label.visible = not vis
	if vis:
		_end_panel.visible = false
		_fire_held = false
		_joy_touch_id = -1
		joystick_vector = Vector2.ZERO
		_joy_knob_pos = _joy_center
	queue_redraw()

func set_muted(is_muted: bool) -> void:
	_mute_btn.text = "SFX OFF" if is_muted else "SFX ON"
	_recolor_btn(_mute_btn, Color(0.45, 0.18, 0.2, 0.92) if is_muted else Color(0.12, 0.38, 0.3, 0.92))

func set_bgm_muted(is_muted: bool) -> void:
	_bgm_btn.text = "BGM OFF" if is_muted else "BGM ON"
	_recolor_btn(_bgm_btn, Color(0.45, 0.18, 0.2, 0.92) if is_muted else Color(0.16, 0.32, 0.56, 0.92))

func update_minimap(blue_units: Array, red_units: Array, crates: Array, player_pos: Vector2, has_player: bool) -> void:
	_mm_blue_units = blue_units
	_mm_red_units = red_units
	_mm_crates = crates
	_mm_player_pos = player_pos
	_mm_has_player = has_player
	queue_redraw()

func _world_to_mm(wx: float, wz: float) -> Vector2:
	var nx := clampf((wx + 23.0) / 46.0, 0.03, 0.97)
	var nz := clampf((wz + 16.0) / 32.0, 0.04, 0.96)
	return Vector2(_mm_rect.position.x + nx * _mm_rect.size.x, _mm_rect.position.y + nz * _mm_rect.size.y)

func _make_pill_label(txt: String, bg: Color) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", Color(1, 1, 1))
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	lbl.add_theme_stylebox_override("normal", sb)
	return lbl

func _make_action_btn(txt: String, bg: Color, font_sz: int) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_color_override("font_color", Color(1, 1, 1))
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(20)
	sb.border_color = Color(1, 1, 1, 0.35)
	sb.set_border_width_all(2)
	btn.add_theme_stylebox_override("normal", sb)
	var sb_p := sb.duplicate() as StyleBoxFlat
	sb_p.bg_color = bg.darkened(0.25)
	btn.add_theme_stylebox_override("pressed", sb_p)
	btn.add_theme_stylebox_override("hover", sb)
	return btn

func _input(event: InputEvent) -> void:
	if _menu_open:
		return
	var vp := get_viewport_rect().size
	if event is InputEventScreenTouch:
		var ev := event as InputEventScreenTouch
		if ev.pressed:
			if _joy_touch_id == -1 and ev.position.x < vp.x * 0.42 and ev.position.y > vp.y * 0.3:
				_joy_touch_id = ev.index
				_update_joystick(ev.position)
		else:
			if ev.index == _joy_touch_id:
				_joy_touch_id = -1
				joystick_vector = Vector2.ZERO
				_joy_knob_pos = _joy_center
				queue_redraw()
	elif event is InputEventScreenDrag:
		var evd := event as InputEventScreenDrag
		if evd.index == _joy_touch_id:
			_update_joystick(evd.position)

func _update_joystick(pos: Vector2) -> void:
	var diff := pos - _joy_center
	if diff.length() > _joy_radius:
		diff = diff.normalized() * _joy_radius
	_joy_knob_pos = _joy_center + diff
	joystick_vector = diff / _joy_radius
	queue_redraw()

func _draw() -> void:
	if _menu_open:
		return

	# Virtual Joystick
	draw_circle(_joy_center, _joy_radius, Color(0.06, 0.1, 0.18, 0.48))
	draw_arc(_joy_center, _joy_radius, 0.0, TAU, 36, Color(0.0, 0.9, 1.0, 0.72), 3.0)
	draw_circle(_joy_knob_pos, 34.0, Color(0.0, 0.9, 1.0, 0.82))
	draw_circle(_joy_knob_pos, 18.0, Color(1.0, 1.0, 1.0, 0.6))

	# Tactical Minimap (Bottom-Center)
	draw_rect(_mm_rect, Color(0.04, 0.07, 0.13, 0.76), true)
	draw_rect(_mm_rect, Color(0.0, 0.85, 1.0, 0.65), false, 2.0)

	# Center line
	var mid_x := _mm_rect.position.x + _mm_rect.size.x * 0.5
	draw_line(
		Vector2(mid_x, _mm_rect.position.y + 4),
		Vector2(mid_x, _mm_rect.position.y + _mm_rect.size.y - 4),
		Color(1.0, 1.0, 1.0, 0.18),
		1.0
	)

	# Bases & Stacking Pads
	var b_base := _world_to_mm(-18.5, 0.0)
	var r_base := _world_to_mm(18.5, 0.0)
	draw_rect(Rect2(b_base - Vector2(6, 9), Vector2(12, 18)), Color(0.15, 0.55, 1.0, 0.95), true)
	draw_rect(Rect2(r_base - Vector2(6, 9), Vector2(12, 18)), Color(0.95, 0.22, 0.22, 0.95), true)

	var b_pad := _world_to_mm(-13.5, 0.0)
	var r_pad := _world_to_mm(13.5, 0.0)
	draw_rect(Rect2(b_pad - Vector2(4, 4), Vector2(8, 8)), Color(0.0, 0.9, 1.0, 0.8), false, 1.5)
	draw_rect(Rect2(r_pad - Vector2(4, 4), Vector2(8, 8)), Color(1.0, 0.5, 0.2, 0.8), false, 1.5)

	# Free Crates (yellow squares)
	for cp in _mm_crates:
		var pt := _world_to_mm(cp.x, cp.y)
		draw_rect(Rect2(pt - Vector2(2.5, 2.5), Vector2(5, 5)), Color(1.0, 0.85, 0.15, 0.95), true)

	# Red Units
	for rp in _mm_red_units:
		var pt := _world_to_mm(rp.x, rp.y)
		draw_circle(pt, 4.0, Color(1.0, 0.28, 0.25, 0.95))

	# Blue Units
	for bp in _mm_blue_units:
		var pt := _world_to_mm(bp.x, bp.y)
		draw_circle(pt, 4.0, Color(0.25, 0.72, 1.0, 0.95))

	# Active Player Indicator
	if _mm_has_player:
		var pp := _world_to_mm(_mm_player_pos.x, _mm_player_pos.y)
		draw_circle(pp, 5.2, Color(1.0, 1.0, 1.0, 1.0))
		draw_arc(pp, 7.5, 0.0, TAU, 16, Color(0.0, 1.0, 0.85, 0.95), 1.8)

func update_hud(time_left: float, blue_hp: float, red_hp: float, blue_units: int, red_units: int, weapon_name: String, ammo: int, order_attack: bool) -> void:
	var mins := int(time_left) / 60
	var secs := int(time_left) % 60
	_timer_label.text = "%02d:%02d" % [mins, secs]
	_blue_hp_label.text = "BIRU: %d HP | %d" % [int(maxf(blue_hp, 0)), blue_units]
	_red_hp_label.text = "MERAH: %d HP | %d" % [int(maxf(red_hp, 0)), red_units]
	if weapon_name == "none":
		_weapon_label.text = "SENJATA: TANGAN"
		_weapon_label.add_theme_color_override("font_color", Color(1, 1, 1))
	elif weapon_name == "tank":
		_weapon_label.text = "MINI TANK (%d)" % ammo
		_weapon_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.2))
	else:
		_weapon_label.text = "%s (%d)" % [weapon_name.to_upper(), ammo]
		_weapon_label.add_theme_color_override("font_color", Color(0.4, 0.95, 1.0))
	_order_btn.text = "AI: SERANG!" if order_attack else "AI: KUMPUL PETI"

func show_banner(msg: String) -> void:
	_banner_label.text = msg
	_banner_label.visible = true
	var tw := create_tween()
	tw.tween_interval(2.0)
	tw.tween_callback(func(): _banner_label.visible = false)

func show_match_result(title: String, stats_text: String = "") -> void:
	_fire_held = false
	_end_title.text = title
	_end_stats.text = stats_text
	_end_panel.visible = true
