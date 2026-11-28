extends Control

signal fire_pressed
signal crate_pressed
signal build_pressed
signal switch_pressed
signal order_toggled
signal restart_pressed

var joystick_vector: Vector2 = Vector2.ZERO

var _joy_touch_id: int = -1
var _joy_center: Vector2 = Vector2(150, 560)
var _joy_knob_pos: Vector2 = Vector2(150, 560)
var _joy_radius: float = 82.0

var _timer_label: Label
var _blue_hp_label: Label
var _red_hp_label: Label
var _weapon_label: Label
var _banner_label: Label
var _order_btn: Button
var _end_panel: PanelContainer
var _end_title: Label

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_hud()
	_reposition_joystick()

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
	queue_redraw()

func _build_hud() -> void:
	# Top HUD bar
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 18
	top_bar.offset_right = -18
	top_bar.offset_top = 14
	top_bar.offset_bottom = 66
	top_bar.add_theme_constant_override("separation", 14)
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

	# AI Command toggle button top-left under Blue HP
	_order_btn = _make_action_btn("AI: KUMPUL PETI", Color(0.12, 0.25, 0.45, 0.92), 18)
	_order_btn.position = Vector2(18, 76)
	_order_btn.size = Vector2(195, 44)
	_order_btn.pressed.connect(func(): order_toggled.emit())
	add_child(_order_btn)

	# Weapon / Ammo indicator top-right under Red HP
	_weapon_label = _make_pill_label("SENJATA: TANGAN", Color(0.12, 0.15, 0.24, 0.88))
	_weapon_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_weapon_label.offset_left = -265
	_weapon_label.offset_right = -18
	_weapon_label.offset_top = 76
	_weapon_label.offset_bottom = 118
	add_child(_weapon_label)

	# Center notification banner
	_banner_label = _make_pill_label("", Color(0.05, 0.45, 0.4, 0.92))
	_banner_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_label.offset_left = -220
	_banner_label.offset_right = 220
	_banner_label.offset_top = 80
	_banner_label.offset_bottom = 124
	_banner_label.visible = false
	add_child(_banner_label)

	# Right-side Android Action Cluster (Bottom-Right)
	var btn_anchor := Control.new()
	btn_anchor.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_anchor.offset_left = -330
	btn_anchor.offset_top = -280
	btn_anchor.offset_right = -16
	btn_anchor.offset_bottom = -16
	add_child(btn_anchor)

	var btn_fire := _make_action_btn("TEMBAK", Color(0.92, 0.22, 0.18, 0.92), 20)
	btn_fire.position = Vector2(175, 130)
	btn_fire.size = Vector2(126, 118)
	btn_fire.pressed.connect(func(): fire_pressed.emit())
	btn_anchor.add_child(btn_fire)

	var btn_crate := _make_action_btn("PETI", Color(0.92, 0.68, 0.08, 0.92), 18)
	btn_crate.position = Vector2(36, 148)
	btn_crate.size = Vector2(118, 96)
	btn_crate.pressed.connect(func(): crate_pressed.emit())
	btn_anchor.add_child(btn_crate)

	var btn_build := _make_action_btn("BUILD", Color(0.04, 0.72, 0.85, 0.92), 18)
	btn_build.position = Vector2(175, 22)
	btn_build.size = Vector2(126, 88)
	btn_build.pressed.connect(func(): build_pressed.emit())
	btn_anchor.add_child(btn_build)

	var btn_switch := _make_action_btn("GANTI", Color(0.24, 0.44, 0.92, 0.92), 16)
	btn_switch.position = Vector2(46, 40)
	btn_switch.size = Vector2(108, 74)
	btn_switch.pressed.connect(func(): switch_pressed.emit())
	btn_anchor.add_child(btn_switch)

	# End-of-match overlay panel
	_end_panel = PanelContainer.new()
	_end_panel.set_anchors_preset(Control.PRESET_CENTER)
	_end_panel.offset_left = -220
	_end_panel.offset_right = 220
	_end_panel.offset_top = -110
	_end_panel.offset_bottom = 110
	_end_panel.visible = false
	var pstyle := StyleBoxFlat.new()
	pstyle.bg_color = Color(0.06, 0.09, 0.16, 0.95)
	pstyle.border_color = Color(0.0, 0.88, 1.0)
	pstyle.set_border_width_all(3)
	pstyle.set_corner_radius_all(20)
	_end_panel.add_theme_stylebox_override("panel", pstyle)
	add_child(_end_panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 18)
	_end_panel.add_child(vbox)

	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 32)
	_end_title.add_theme_color_override("font_color", Color(1, 1, 1))
	vbox.add_child(_end_title)

	var restart_btn := _make_action_btn("MAIN LAGI", Color(0.0, 0.82, 0.45, 0.98), 22)
	restart_btn.custom_minimum_size = Vector2(220, 56)
	restart_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	restart_btn.pressed.connect(func(): restart_pressed.emit())
	vbox.add_child(restart_btn)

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
	sb.set_corner_radius_all(22)
	sb.border_color = Color(1, 1, 1, 0.35)
	sb.set_border_width_all(2)
	btn.add_theme_stylebox_override("normal", sb)
	var sb_p := sb.duplicate() as StyleBoxFlat
	sb_p.bg_color = bg.darkened(0.25)
	btn.add_theme_stylebox_override("pressed", sb_p)
	btn.add_theme_stylebox_override("hover", sb)
	return btn

func _input(event: InputEvent) -> void:
	var vp := get_viewport_rect().size
	if event is InputEventScreenTouch:
		var ev := event as InputEventScreenTouch
		if ev.pressed:
			if _joy_touch_id == -1 and ev.position.x < vp.x * 0.45 and ev.position.y > vp.y * 0.3:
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
	# Virtual joystick outer ring & thumb knob
	draw_circle(_joy_center, _joy_radius, Color(0.06, 0.1, 0.18, 0.48))
	draw_arc(_joy_center, _joy_radius, 0.0, TAU, 36, Color(0.0, 0.9, 1.0, 0.72), 3.0)
	draw_circle(_joy_knob_pos, 34.0, Color(0.0, 0.9, 1.0, 0.82))
	draw_circle(_joy_knob_pos, 18.0, Color(1.0, 1.0, 1.0, 0.6))

func update_hud(time_left: float, blue_hp: float, red_hp: float, blue_units: int, red_units: int, weapon_name: String, ammo: int, order_attack: bool) -> void:
	var mins := int(time_left) / 60
	var secs := int(time_left) % 60
	_timer_label.text = "%02d:%02d" % [mins, secs]
	_blue_hp_label.text = "BIRU: %d HP | %d" % [int(maxf(blue_hp, 0)), blue_units]
	_red_hp_label.text = "MERAH: %d HP | %d" % [int(maxf(red_hp, 0)), red_units]
	if weapon_name == "none":
		_weapon_label.text = "SENJATA: TANGAN"
	else:
		_weapon_label.text = "%s (%d)" % [weapon_name.to_upper(), ammo]
	_order_btn.text = "AI: SERANG!" if order_attack else "AI: KUMPUL PETI"

func show_banner(msg: String) -> void:
	_banner_label.text = msg
	_banner_label.visible = true
	var tw := create_tween()
	tw.tween_interval(2.0)
	tw.tween_callback(func(): _banner_label.visible = false)

func show_match_result(title: String) -> void:
	_end_title.text = title
	_end_panel.visible = true
