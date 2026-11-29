extends Control

const LauncherScript = preload("res://scripts/LauncherScreen.gd")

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
var _menu_open: bool = true
var _selected_map: String = "island"
var _selected_diff: String = "normal"

var _joy_touch_id: int = -1
var _joy_center: Vector2 = Vector2(150, 560)
var _joy_knob_pos: Vector2 = Vector2(150, 560)
var _joy_radius: float = 82.0

# Multi-touch circular icon action buttons (no text, true multi-touch alongside joystick)
var _round_btns: Array = [
	{"id": "fire", "pos": Vector2(1170, 610), "radius": 54.0, "color": Color(0.92, 0.22, 0.18), "touch_id": -1, "pressed": false},
	{"id": "crate", "pos": Vector2(1050, 620), "radius": 44.0, "color": Color(0.94, 0.70, 0.10), "touch_id": -1, "pressed": false},
	{"id": "build", "pos": Vector2(1182, 492), "radius": 44.0, "color": Color(0.06, 0.76, 0.90), "touch_id": -1, "pressed": false},
	{"id": "switch", "pos": Vector2(1076, 514), "radius": 38.0, "color": Color(0.24, 0.46, 0.96), "touch_id": -1, "pressed": false},
]

var _radar_rect: Rect2 = Rect2(1070, 126, 190, 128)
var _radar_units: Array = []
var _radar_crates: Array = []

var _top_bar: HBoxContainer
var _timer_label: Label
var _blue_hp_label: Label
var _red_hp_label: Label
var _weapon_label: Label
var _banner_label: Label
var _order_btn: Button
var _mute_btn: Button
var _bgm_btn: Button
var _menu_btn: Button
var _end_center: CenterContainer
var _end_panel: PanelContainer
var _end_title: Label
var _setup_center: CenterContainer
var _setup_panel: PanelContainer
var _map_btns: Dictionary = {}
var _diff_btns: Dictionary = {}
var _setup_dim: ColorRect
var _end_dim: ColorRect
var _end_kicker: Label
var _launcher: Control
var _launcher_active: bool = false

# ---- design tokens (menu & HUD) ----
const COL_INK := Color(0.04, 0.07, 0.13, 0.93)
const COL_CARD := Color(0.09, 0.13, 0.22, 0.95)
const COL_CARD_ON := Color(0.07, 0.19, 0.30, 0.98)
const COL_LINE := Color(1, 1, 1, 0.12)
const COL_TEXT := Color(0.96, 0.98, 1.0)
const COL_MUTED := Color(0.62, 0.72, 0.86)
const COL_GOLD := Color(1.0, 0.78, 0.14)
const COL_CYAN := Color(0.18, 0.86, 1.0)
const COL_GREEN := Color(0.10, 0.80, 0.48)
const COL_RED := Color(1.0, 0.42, 0.38)

var _map_info: Dictionary = {
	"island": {"name": "Island", "desc": "Padang hijau terbuka", "sky": Color(0.32, 0.68, 0.96), "ground": Color(0.18, 0.72, 0.22)},
	"canyon": {"name": "Canyon", "desc": "Lembah gurun berbatu", "sky": Color(0.95, 0.66, 0.42), "ground": Color(0.76, 0.44, 0.24)},
	"factory": {"name": "Factory", "desc": "Pabrik di malam hari", "sky": Color(0.17, 0.24, 0.40), "ground": Color(0.36, 0.39, 0.46)},
}
var _diff_info: Dictionary = {
	"easy": {"name": "Easy", "col": Color(0.16, 0.72, 0.46)},
	"normal": {"name": "Normal", "col": Color(0.96, 0.62, 0.12)},
	"hard": {"name": "Hard", "col": Color(0.90, 0.26, 0.24)},
}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_hud()
	_build_setup_menu()
	get_viewport().size_changed.connect(_reposition_layout)
	_reposition_layout()
	_launcher = LauncherScript.new()
	add_child(_launcher)
	_launcher_active = true
	_launcher.finished.connect(func():
		_launcher_active = false
		if _menu_open:
			_pop_in(_setup_panel)
	)
	set_menu_visible(true)
	_launcher.begin_boot()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_reposition_layout()

func _reposition_layout() -> void:
	var vp := get_viewport_rect().size
	if vp.x <= 0 or vp.y <= 0:
		return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	position = Vector2.ZERO
	size = vp
	_joy_center = Vector2(155.0, vp.y - 155.0)
	if _joy_touch_id == -1:
		_joy_knob_pos = _joy_center
	_radar_rect = Rect2(vp.x - 208.0, 126.0, 190.0, 126.0)

	# Ergonomic bottom-right thumb arc for circular icon buttons
	_round_btns[0]["pos"] = Vector2(vp.x - 102.0, vp.y - 104.0) # FIRE (large, bottom-right)
	_round_btns[1]["pos"] = Vector2(vp.x - 224.0, vp.y - 96.0)  # CRATE (left of fire)
	_round_btns[2]["pos"] = Vector2(vp.x - 94.0, vp.y - 222.0)  # BUILD (above fire)
	_round_btns[3]["pos"] = Vector2(vp.x - 202.0, vp.y - 202.0) # SWITCH (diagonal top-left)
	queue_redraw()

func _process(_delta: float) -> void:
	if _menu_open or (_end_center != null and _end_center.visible):
		return
	# Hold-to-fire support for the FIRE button
	if _round_btns[0]["pressed"]:
		fire_pressed.emit()

func _build_hud() -> void:
	_top_bar = HBoxContainer.new()
	_top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_top_bar.offset_left = 18
	_top_bar.offset_right = -18
	_top_bar.offset_top = 14
	_top_bar.offset_bottom = 66
	_top_bar.add_theme_constant_override("separation", 12)
	add_child(_top_bar)

	_blue_hp_label = _make_pill_label("BIRU: 500 HP | 2", Color(0.1, 0.45, 0.95, 0.88))
	_top_bar.add_child(_blue_hp_label)

	var spacer1 := Control.new()
	spacer1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_bar.add_child(spacer1)

	_timer_label = _make_pill_label("05:00", Color(0.08, 0.1, 0.16, 0.9))
	_timer_label.add_theme_font_size_override("font_size", 24)
	_top_bar.add_child(_timer_label)

	var spacer2 := Control.new()
	spacer2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_bar.add_child(spacer2)

	_red_hp_label = _make_pill_label("MERAH: 500 HP | 2", Color(0.88, 0.18, 0.18, 0.88))
	_top_bar.add_child(_red_hp_label)

	# Sub-row top-left: AI order + SFX + BGM + Menu
	_order_btn = _make_action_btn("AI: KUMPUL PETI", Color(0.12, 0.25, 0.45, 0.92), 15)
	_order_btn.position = Vector2(18, 76)
	_order_btn.size = Vector2(168, 42)
	_order_btn.pressed.connect(func(): order_toggled.emit())
	add_child(_order_btn)

	_mute_btn = _make_action_btn("SFX ON", Color(0.12, 0.38, 0.3, 0.92), 14)
	_mute_btn.position = Vector2(194, 76)
	_mute_btn.size = Vector2(86, 42)
	_mute_btn.pressed.connect(func(): mute_toggled.emit())
	add_child(_mute_btn)

	_bgm_btn = _make_action_btn("BGM ON", Color(0.18, 0.34, 0.58, 0.92), 14)
	_bgm_btn.position = Vector2(288, 76)
	_bgm_btn.size = Vector2(92, 42)
	_bgm_btn.pressed.connect(func(): bgm_toggled.emit())
	add_child(_bgm_btn)

	_menu_btn = _make_action_btn("MENU", Color(0.24, 0.26, 0.34, 0.92), 14)
	_menu_btn.position = Vector2(388, 76)
	_menu_btn.size = Vector2(78, 42)
	_menu_btn.pressed.connect(func(): menu_requested.emit())
	add_child(_menu_btn)

	_weapon_label = _make_pill_label("SENJATA: TANGAN", Color(0.12, 0.15, 0.24, 0.88))
	_weapon_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_weapon_label.offset_left = -265
	_weapon_label.offset_right = -18
	_weapon_label.offset_top = 76
	_weapon_label.offset_bottom = 118
	add_child(_weapon_label)

	_banner_label = _make_pill_label("", Color(0.05, 0.45, 0.4, 0.94))
	_banner_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner_label.offset_left = -255
	_banner_label.offset_right = 255
	_banner_label.offset_top = 126
	_banner_label.offset_bottom = 170
	_banner_label.visible = false
	add_child(_banner_label)

	# End-of-match overlay
	_end_dim = ColorRect.new()
	_end_dim.color = Color(0.02, 0.04, 0.09, 0.6)
	_end_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_end_dim.visible = false
	add_child(_end_dim)

	_end_center = CenterContainer.new()
	_end_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_end_center.visible = false
	add_child(_end_center)

	_end_panel = PanelContainer.new()
	_end_panel.custom_minimum_size = Vector2(560, 0)
	_end_panel.add_theme_stylebox_override("panel", _glass_style(COL_GOLD))
	_end_center.add_child(_end_panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 10)
	_end_panel.add_child(vbox)

	_end_kicker = Label.new()
	_end_kicker.text = "Pertandingan selesai"
	_end_kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_kicker.add_theme_font_size_override("font_size", 16)
	_end_kicker.add_theme_color_override("font_color", COL_MUTED)
	vbox.add_child(_end_kicker)

	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 40)
	_end_title.add_theme_color_override("font_color", COL_GOLD)
	_end_title.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.13))
	_end_title.add_theme_constant_override("outline_size", 10)
	vbox.add_child(_end_title)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	vbox.add_child(gap)

	var end_btns := HBoxContainer.new()
	end_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	end_btns.add_theme_constant_override("separation", 16)
	vbox.add_child(end_btns)

	var restart_btn := _make_action_btn("Main lagi", COL_GREEN, 22)
	restart_btn.custom_minimum_size = Vector2(200, 58)
	restart_btn.pressed.connect(func(): _run_with_loading("Menyiapkan ronde baru", func(): restart_pressed.emit()))
	end_btns.add_child(restart_btn)

	var back_menu_btn := _make_action_btn("Pilih arena", Color(0.24, 0.44, 0.92), 20)
	back_menu_btn.custom_minimum_size = Vector2(190, 58)
	back_menu_btn.pressed.connect(func(): menu_requested.emit())
	end_btns.add_child(back_menu_btn)

func _build_setup_menu() -> void:
	_setup_dim = ColorRect.new()
	_setup_dim.color = Color(0.02, 0.04, 0.09, 0.5)
	_setup_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_setup_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_setup_dim)

	_setup_center = CenterContainer.new()
	_setup_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_setup_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_setup_center)

	_setup_panel = PanelContainer.new()
	_setup_panel.custom_minimum_size = Vector2(700, 0)
	_setup_panel.add_theme_stylebox_override("panel", _glass_style(COL_CYAN))
	_setup_center.add_child(_setup_panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 12)
	_setup_panel.add_child(vbox)

	var title := Label.new()
	title.text = "THE CUP TIP"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", COL_GOLD)
	title.add_theme_color_override("font_outline_color", Color(0.36, 0.2, 0.02))
	title.add_theme_constant_override("outline_size", 12)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	title.add_theme_constant_override("shadow_offset_y", 4)
	vbox.add_child(title)

	vbox.add_child(_section_label("Rakit dari peti"))
	var chips := HBoxContainer.new()
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("separation", 8)
	vbox.add_child(chips)
	chips.add_child(_chip("1", "Pistol", COL_GOLD))
	chips.add_child(_chip("2", "Buddy / Bazooka", COL_GOLD))
	chips.add_child(_chip("3", "Heavy", COL_GOLD))
	chips.add_child(_chip("4", "Mini Tank", COL_CYAN))

	vbox.add_child(_section_label("Pilih arena"))
	var map_row := HBoxContainer.new()
	map_row.alignment = BoxContainer.ALIGNMENT_CENTER
	map_row.add_theme_constant_override("separation", 14)
	vbox.add_child(map_row)
	for key in ["island", "canyon", "factory"]:
		var card := _make_map_card(key)
		map_row.add_child(card)
		_map_btns[key] = card

	vbox.add_child(_section_label("Level AI lawan"))
	var seg := PanelContainer.new()
	seg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var seg_sb := _box(Color(0, 0, 0, 0.35), 28, COL_LINE, 1)
	seg_sb.set_content_margin_all(5)
	seg.add_theme_stylebox_override("panel", seg_sb)
	vbox.add_child(seg)
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 4)
	seg.add_child(diff_row)
	for key in ["easy", "normal", "hard"]:
		var b := Button.new()
		b.text = _diff_info[key]["name"]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(150, 44)
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(func():
			_selected_diff = key
			_refresh_setup_highlights()
		)
		diff_row.add_child(b)
		_diff_btns[key] = b

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	vbox.add_child(gap)

	var start_btn := _make_action_btn("Mulai bertempur", COL_GREEN, 26)
	start_btn.custom_minimum_size = Vector2(380, 66)
	start_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start_btn.add_theme_color_override("font_outline_color", Color(0.02, 0.3, 0.16))
	start_btn.add_theme_constant_override("outline_size", 6)
	start_btn.pressed.connect(func(): _run_with_loading("Memuat arena " + String(_map_info[_selected_map]["name"]), func(): start_match_requested.emit(_selected_map, _selected_diff)))
	vbox.add_child(start_btn)

	_refresh_setup_highlights()

func _refresh_setup_highlights() -> void:
	for k in _map_btns.keys():
		var card: PanelContainer = _map_btns[k]
		card.add_theme_stylebox_override("panel", _card_style(k == _selected_map))
	for k in _diff_btns.keys():
		var b: Button = _diff_btns[k]
		_style_segment(b, k == _selected_diff, _diff_info[k]["col"])

func _box(bg: Color, radius: int, border: Color = Color(0, 0, 0, 0), bw: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	return sb

func _glass_style(accent: Color) -> StyleBoxFlat:
	var sb := _box(COL_INK, 30, Color(accent.r, accent.g, accent.b, 0.55), 2)
	sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.22)
	sb.shadow_size = 40
	sb.shadow_offset = Vector2(0, 10)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 26
	sb.content_margin_bottom = 30
	return sb

func _card_style(selected: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat
	if selected:
		sb = _box(COL_CARD_ON, 20, COL_CYAN, 3)
		sb.shadow_color = Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.35)
		sb.shadow_size = 16
	else:
		sb = _box(COL_CARD, 20, Color(1, 1, 1, 0.1), 3)
	sb.set_content_margin_all(10)
	return sb

func _section_label(txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", COL_MUTED)
	return l

func _chip(count: String, label: String, accent: Color) -> PanelContainer:
	var chip := PanelContainer.new()
	var sb := _box(Color(1, 1, 1, 0.06), 18, COL_LINE, 1)
	sb.content_margin_left = 6
	sb.content_margin_right = 14
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	chip.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	chip.add_child(row)
	var bubble := Label.new()
	bubble.text = count
	bubble.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bubble.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bubble.custom_minimum_size = Vector2(26, 26)
	bubble.add_theme_font_size_override("font_size", 15)
	bubble.add_theme_color_override("font_color", Color(0.1, 0.08, 0.02))
	bubble.add_theme_stylebox_override("normal", _box(accent, 13))
	row.add_child(bubble)
	var name_lbl := Label.new()
	name_lbl.text = label
	name_lbl.add_theme_font_size_override("font_size", 15)
	name_lbl.add_theme_color_override("font_color", COL_TEXT)
	row.add_child(name_lbl)
	return chip

func _make_map_card(key: String) -> PanelContainer:
	var info: Dictionary = _map_info[key]
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(196, 0)
	card.add_theme_stylebox_override("panel", _card_style(false))

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(v)

	var sky := Panel.new()
	sky.custom_minimum_size = Vector2(0, 40)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sky_sb := _box(info["sky"], 0)
	sky_sb.corner_radius_top_left = 12
	sky_sb.corner_radius_top_right = 12
	sky.add_theme_stylebox_override("panel", sky_sb)
	v.add_child(sky)
	var ground := Panel.new()
	ground.custom_minimum_size = Vector2(0, 24)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gr_sb := _box(info["ground"], 0)
	gr_sb.corner_radius_bottom_left = 12
	gr_sb.corner_radius_bottom_right = 12
	ground.add_theme_stylebox_override("panel", gr_sb)
	v.add_child(ground)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gap)

	var name_lbl := Label.new()
	name_lbl.text = info["name"]
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_size_override("font_size", 20)
	name_lbl.add_theme_color_override("font_color", COL_TEXT)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(name_lbl)

	var desc := Label.new()
	desc.text = info["desc"]
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.add_theme_font_size_override("font_size", 13)
	desc.add_theme_color_override("font_color", COL_MUTED)
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(desc)

	var hit := Button.new()
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		hit.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	hit.pressed.connect(func():
		_selected_map = key
		_refresh_setup_highlights()
	)
	card.add_child(hit)
	return card

func _style_segment(btn: Button, selected: bool, col: Color) -> void:
	var sb: StyleBoxFlat
	if selected:
		sb = _box(col, 22)
	else:
		sb = _box(Color(1, 1, 1, 0), 22)
	var hov := sb.duplicate() as StyleBoxFlat
	if not selected:
		hov.bg_color = Color(1, 1, 1, 0.08)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	var fc := Color(1, 1, 1) if selected else COL_MUTED
	btn.add_theme_color_override("font_color", fc)
	btn.add_theme_color_override("font_hover_color", fc)
	btn.add_theme_color_override("font_pressed_color", fc)

func _style_chunky(btn: Button, col: Color, radius: int = 20) -> void:
	var sb := _box(col, radius)
	sb.border_color = col.darkened(0.38)
	sb.border_width_bottom = 6
	sb.content_margin_bottom = 4
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = col.lightened(0.08)
	var prs := sb.duplicate() as StyleBoxFlat
	prs.bg_color = col.darkened(0.1)
	prs.border_width_bottom = 2
	prs.content_margin_top = 4
	prs.content_margin_bottom = 0
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", prs)

func _recolor_btn(btn: Button, col: Color) -> void:
	_style_chunky(btn, col)

# tutup layar dengan loading, jalankan aksi berat di baliknya, lalu buka lagi
func _run_with_loading(label: String, action: Callable) -> void:
	if _launcher.busy:
		return
	_launcher.begin_match(label)
	await _launcher.covered
	action.call()
	await get_tree().process_frame
	await get_tree().process_frame
	_launcher.release()

func _pop_in(ctrl: Control) -> void:
	ctrl.modulate.a = 0.0
	ctrl.scale = Vector2(0.93, 0.93)
	await get_tree().process_frame
	if not is_instance_valid(ctrl):
		return
	ctrl.pivot_offset = ctrl.size * 0.5
	var tw := create_tween().set_parallel(true)
	tw.tween_property(ctrl, "modulate:a", 1.0, 0.18)
	tw.tween_property(ctrl, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _reset_touch_states() -> void:
	_joy_touch_id = -1
	joystick_vector = Vector2.ZERO
	_joy_knob_pos = _joy_center
	for b in _round_btns:
		b["touch_id"] = -1
		b["pressed"] = false

func set_menu_visible(vis: bool) -> void:
	_menu_open = vis
	_setup_center.visible = vis
	_setup_dim.visible = vis
	_end_center.visible = false
	_end_dim.visible = false
	_top_bar.visible = not vis
	_order_btn.visible = not vis
	_mute_btn.visible = not vis
	_bgm_btn.visible = not vis
	_menu_btn.visible = not vis
	_weapon_label.visible = not vis
	if vis:
		if not _launcher_active:
			_pop_in(_setup_panel)
		_reset_touch_states()
	queue_redraw()

func set_muted(is_muted: bool) -> void:
	_mute_btn.text = "SFX OFF" if is_muted else "SFX ON"
	_recolor_btn(_mute_btn, Color(0.45, 0.18, 0.2, 0.92) if is_muted else Color(0.12, 0.38, 0.3, 0.92))

func set_bgm_muted(is_muted: bool) -> void:
	_bgm_btn.text = "BGM OFF" if is_muted else "BGM ON"
	_recolor_btn(_bgm_btn, Color(0.45, 0.18, 0.2, 0.92) if is_muted else Color(0.18, 0.34, 0.58, 0.92))

func update_radar(units_data: Array, crates_data: Array) -> void:
	_radar_units = units_data
	_radar_crates = crates_data
	queue_redraw()

func _make_pill_label(txt: String, bg: Color) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", COL_TEXT)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	lbl.add_theme_constant_override("outline_size", 4)
	var accent := Color(bg.r, bg.g, bg.b, 0.95)
	if bg.v < 0.35:
		accent = Color(1, 1, 1, 0.18)
	var sb := _box(Color(0.05, 0.08, 0.15, 0.8), 14, accent, 2)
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
	btn.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	btn.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	_style_chunky(btn, bg)
	return btn

func _emit_round_btn(btn_id: String) -> void:
	match btn_id:
		"fire":
			fire_pressed.emit()
		"crate":
			crate_pressed.emit()
		"build":
			build_pressed.emit()
		"switch":
			switch_pressed.emit()

func _input(event: InputEvent) -> void:
	if _menu_open or (_end_center != null and _end_center.visible):
		return
	var vp := get_viewport_rect().size
	if event is InputEventScreenTouch:
		var ev := event as InputEventScreenTouch
		if ev.pressed:
			# 1. Check circular multi-touch action buttons first (works with ANY finger index!)
			for b in _round_btns:
				var center: Vector2 = b["pos"]
				var rad: float = b["radius"]
				if ev.position.distance_to(center) <= rad + 12.0:
					b["touch_id"] = ev.index
					b["pressed"] = true
					_emit_round_btn(b["id"])
					queue_redraw()
					get_viewport().set_input_as_handled()
					return
			# 2. Otherwise check left-side virtual joystick
			if _joy_touch_id == -1 and ev.position.x < vp.x * 0.48 and ev.position.y > vp.y * 0.28:
				_joy_touch_id = ev.index
				_update_joystick(ev.position)
		else:
			if ev.index == _joy_touch_id:
				_joy_touch_id = -1
				joystick_vector = Vector2.ZERO
				_joy_knob_pos = _joy_center
				queue_redraw()
			for b in _round_btns:
				if ev.index == b["touch_id"]:
					b["touch_id"] = -1
					b["pressed"] = false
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

func _world_to_radar(wx: float, wz: float) -> Vector2:
	var nx := clampf((wx + 22.5) / 45.0, 0.04, 0.96)
	var nz := clampf((wz + 15.5) / 31.0, 0.06, 0.94)
	return Vector2(
		_radar_rect.position.x + nx * _radar_rect.size.x,
		_radar_rect.position.y + nz * _radar_rect.size.y
	)

func _draw_round_action_buttons() -> void:
	for b in _round_btns:
		var c: Vector2 = b["pos"]
		var r: float = b["radius"]
		var col: Color = b["color"]
		var is_down: bool = b["pressed"]
		var dr := r * (0.92 if is_down else 1.0)

		# Soft drop shadow
		draw_circle(c + Vector2(0, 5), dr + 2.0, Color(0, 0, 0, 0.36))
		# Outer glow ring when pressed
		if is_down:
			draw_arc(c, dr + 7.0, 0.0, TAU, 36, Color(col.r, col.g, col.b, 0.65), 4.0)

		# Base circular fill (dark translucent core + vivid colored fill)
		var fill_col := col.lightened(0.12) if is_down else col
		fill_col.a = 0.90 if is_down else 0.82
		draw_circle(c, dr, fill_col)

		# Subtle top glossy highlight arc
		draw_arc(c, dr - 4.0, -PI * 0.85, -PI * 0.15, 20, Color(1, 1, 1, 0.32), 3.0)
		# Crisp white rim border
		draw_arc(c, dr, 0.0, TAU, 40, Color(1, 1, 1, 0.72 if is_down else 0.48), 2.8)

		# Crisp vector icon (no text)
		var ic := Color(1, 1, 1, 0.98)
		match b["id"]:
			"fire":
				_draw_icon_crosshair(c, dr * 0.52, ic)
			"crate":
				_draw_icon_crate(c, dr * 0.48, ic)
			"build":
				_draw_icon_build(c, dr * 0.48, ic)
			"switch":
				_draw_icon_switch(c, dr * 0.48, ic)

func _draw_icon_crosshair(c: Vector2, s: float, col: Color) -> void:
	draw_arc(c, s * 0.72, 0.0, TAU, 32, col, 3.6)
	draw_circle(c, s * 0.16, col)
	var inner := s * 0.42
	var outer := s * 1.05
	draw_line(c + Vector2(0, -outer), c + Vector2(0, -inner), col, 3.6)
	draw_line(c + Vector2(0, inner), c + Vector2(0, outer), col, 3.6)
	draw_line(c + Vector2(-outer, 0), c + Vector2(-inner, 0), col, 3.6)
	draw_line(c + Vector2(inner, 0), c + Vector2(outer, 0), col, 3.6)

func _draw_icon_crate(c: Vector2, s: float, col: Color) -> void:
	var rect := Rect2(c - Vector2(s, s), Vector2(s * 2.0, s * 2.0))
	draw_rect(rect, Color(col.r, col.g, col.b, 0.16), true)
	draw_rect(rect, col, false, 3.6)
	var pad := s * 0.24
	var inner := Rect2(c - Vector2(s - pad, s - pad), Vector2((s - pad) * 2.0, (s - pad) * 2.0))
	draw_rect(inner, col, false, 2.2)
	draw_line(inner.position, inner.end, col, 3.0)
	draw_line(Vector2(inner.end.x, inner.position.y), Vector2(inner.position.x, inner.end.y), col, 3.0)

func _draw_icon_build(c: Vector2, s: float, col: Color) -> void:
	# Stylized hammer + handle
	var handle_start := c + Vector2(-s * 0.72, s * 0.72)
	var handle_end := c + Vector2(s * 0.28, -s * 0.28)
	draw_line(handle_start, handle_end, col, 5.2)
	# Hammer head perpendicular to handle
	var head_a := c + Vector2(-s * 0.12, -s * 0.85)
	var head_b := c + Vector2(s * 0.85, s * 0.12)
	draw_line(head_a, head_b, col, 9.5)
	# Small spark dot at top-left
	draw_circle(c + Vector2(-s * 0.62, -s * 0.55), 3.0, col)

func _draw_icon_switch(c: Vector2, s: float, col: Color) -> void:
	# Two opposing curved swap arrows
	var r := s * 0.78
	draw_arc(c, r, -PI * 0.82, -PI * 0.12, 18, col, 3.4)
	draw_arc(c, r, PI * 0.18, PI * 0.88, 18, col, 3.4)
	# Top-right arrowhead
	var p1 := c + Vector2(cos(-PI * 0.12) * r, sin(-PI * 0.12) * r)
	draw_line(p1, p1 + Vector2(-9, -4), col, 3.2)
	draw_line(p1, p1 + Vector2(-1, -10), col, 3.2)
	# Bottom-left arrowhead
	var p2 := c + Vector2(cos(PI * 0.88) * r, sin(PI * 0.88) * r)
	draw_line(p2, p2 + Vector2(9, 4), col, 3.2)
	draw_line(p2, p2 + Vector2(1, 10), col, 3.2)

func _draw() -> void:
	if _menu_open:
		return

	# 1. Virtual Joystick (Bottom-Left)
	draw_circle(_joy_center, _joy_radius, Color(0.06, 0.1, 0.18, 0.48))
	draw_arc(_joy_center, _joy_radius, 0.0, TAU, 36, Color(0.0, 0.9, 1.0, 0.72), 3.0)
	draw_circle(_joy_knob_pos, 34.0, Color(0.0, 0.9, 1.0, 0.82))
	draw_circle(_joy_knob_pos, 18.0, Color(1.0, 1.0, 1.0, 0.6))

	# 2. Circular Multi-Touch Action Buttons (Bottom-Right)
	if _end_center == null or not _end_center.visible:
		_draw_round_action_buttons()

	# 3. Tactical Minimap Radar (Top-Right)
	draw_rect(_radar_rect, Color(0.05, 0.09, 0.16, 0.78), true)
	draw_rect(_radar_rect, Color(0.0, 0.88, 1.0, 0.75), false, 2.0)

	var mid_x := _radar_rect.position.x + _radar_rect.size.x * 0.5
	draw_line(
		Vector2(mid_x, _radar_rect.position.y + 4),
		Vector2(mid_x, _radar_rect.end.y - 4),
		Color(1, 1, 1, 0.14),
		1.0
	)

	var bpos := _world_to_radar(-18.5, 0.0)
	var rpos := _world_to_radar(18.5, 0.0)
	draw_rect(Rect2(bpos - Vector2(6, 9), Vector2(12, 18)), Color(0.15, 0.58, 1.0), true)
	draw_rect(Rect2(rpos - Vector2(6, 9), Vector2(12, 18)), Color(0.95, 0.22, 0.22), true)

	for c in _radar_crates:
		var cp := _world_to_radar(c["x"], c["z"])
		if c["golden"]:
			draw_circle(cp, 4.5, Color(1.0, 0.92, 0.25))
			draw_arc(cp, 6.5, 0.0, TAU, 16, Color(1.0, 0.8, 0.1, 0.9), 1.5)
		else:
			draw_rect(Rect2(cp - Vector2(2.5, 2.5), Vector2(5, 5)), Color(0.96, 0.74, 0.14), true)

	for u in _radar_units:
		var up := _world_to_radar(u["x"], u["z"])
		var col := Color(0.2, 0.72, 1.0) if u["team"] == 0 else Color(1.0, 0.28, 0.25)
		var rad := 6.0 if u["tank"] else 4.2
		draw_circle(up, rad, col)
		if u["tank"]:
			draw_arc(up, rad + 1.5, 0.0, TAU, 16, Color(1.0, 0.86, 0.2), 1.8)
		if u["player"]:
			draw_arc(up, rad + 3.2, 0.0, TAU, 18, Color(0.0, 1.0, 0.95), 2.0)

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

func show_match_result(title: String) -> void:
	_reset_touch_states()
	_end_title.text = title
	var lost := title.contains("KALAH")
	var accent := COL_RED if lost else COL_GOLD
	_end_title.add_theme_color_override("font_color", accent)
	_end_panel.add_theme_stylebox_override("panel", _glass_style(accent))
	_end_dim.visible = true
	_end_center.visible = true
	_pop_in(_end_panel)
	queue_redraw()
