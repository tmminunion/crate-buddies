extends Control

const LauncherScript = preload("res://scripts/LauncherScreen.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const LobbyScript = preload("res://scripts/LobbyMenu.gd")

signal fire_pressed
signal crate_pressed
signal build_pressed
signal switch_pressed
signal order_toggled
signal mute_toggled
signal bgm_toggled
signal menu_requested
signal start_match_requested(map_name: String, difficulty: String, color_idx: int, enemy_idx: int)
signal colors_changed(player_idx: int, enemy_idx: int)
signal restart_pressed

var joystick_vector: Vector2 = Vector2.ZERO
var _menu_open: bool = true
var _selected_map: String = "island"
var _selected_diff: String = "normal"
var _lobby_menu  # LobbyMenu.gd (tanpa tipe statis: pakai fungsi & sinyal custom)
var _menu_shown_once: bool = false
var _team_cols: Array = [Color(0.14, 0.54, 1.0), Color(0.95, 0.20, 0.20)]
var _player_name: String = "BIRU"
var _enemy_name: String = "MERAH"

var _joy_touch_id: int = -1
var _joy_center: Vector2 = Vector2(150, 560)
var _joy_knob_pos: Vector2 = Vector2(150, 560)
var _joy_radius: float = 82.0

# Multi-touch circular icon action buttons (no text, true multi-touch alongside joystick)
var _round_btns: Array = [
	{"id": "fire", "pos": Vector2(1170, 610), "radius": 66.0, "color": Color(0.92, 0.22, 0.18), "touch_id": -1, "pressed": false},
	{"id": "crate", "pos": Vector2(1050, 620), "radius": 54.0, "color": Color(0.94, 0.70, 0.10), "touch_id": -1, "pressed": false},
	{"id": "build", "pos": Vector2(1182, 492), "radius": 54.0, "color": Color(0.06, 0.76, 0.90), "touch_id": -1, "pressed": false},
	{"id": "switch", "pos": Vector2(1076, 514), "radius": 48.0, "color": Color(0.24, 0.46, 0.96), "touch_id": -1, "pressed": false},
]

var _radar_center: Vector2 = Vector2(1174, 214)
var _radar_radius: float = 78.0
var _radar_range: float = 21.0
var _radar_player_pos: Vector2 = Vector2.ZERO
var _radar_player_facing: Vector2 = Vector2(0.0, -1.0)
var _radar_sweep_angle: float = 0.0
var _radar_pulse: float = 0.0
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
	_radar_center = Vector2(vp.x - 108.0, 214.0)

	# Ergonomic bottom-right thumb arc for circular icon buttons
	_round_btns[0]["pos"] = Vector2(vp.x - 112.0, vp.y - 118.0) # FIRE (large, bottom-right)
	_round_btns[1]["pos"] = Vector2(vp.x - 250.0, vp.y - 104.0) # CRATE (left of fire)
	_round_btns[2]["pos"] = Vector2(vp.x - 104.0, vp.y - 258.0) # BUILD (above fire)
	_round_btns[3]["pos"] = Vector2(vp.x - 236.0, vp.y - 236.0) # SWITCH (diagonal top-left)
	queue_redraw()

func _process(delta: float) -> void:
	if _menu_open or (_end_center != null and _end_center.visible):
		return
	# Animate futuristic radar sweep & pulse
	_radar_sweep_angle = fmod(_radar_sweep_angle + delta * 1.9, TAU)
	_radar_pulse = fmod(_radar_pulse + delta * 4.2, TAU)
	queue_redraw()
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

	var back_menu_btn := _make_action_btn("Kembali ke lobi", Color(0.24, 0.44, 0.92), 20)
	back_menu_btn.custom_minimum_size = Vector2(230, 58)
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
	_setup_panel.custom_minimum_size = Vector2(1120, 0)
	var cartoon_sb := _box(Color(0.08, 0.13, 0.25, 0.96), 30, Color(0.04, 0.06, 0.12, 1.0), 5)
	cartoon_sb.border_width_bottom = 10
	cartoon_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	cartoon_sb.shadow_size = 24
	cartoon_sb.shadow_offset = Vector2(0, 10)
	cartoon_sb.content_margin_left = 28
	cartoon_sb.content_margin_right = 28
	cartoon_sb.content_margin_top = 20
	cartoon_sb.content_margin_bottom = 24
	_setup_panel.add_theme_stylebox_override("panel", cartoon_sb)
	_setup_center.add_child(_setup_panel)

	# beranda (pilih mode) + lobi (slot, warna tim, arena, level AI) ada di LobbyMenu.gd
	_lobby_menu = LobbyScript.new()
	_setup_panel.add_child(_lobby_menu)
	_lobby_menu.colors_changed.connect(func(p: int, e: int): colors_changed.emit(p, e))
	_lobby_menu.start_requested.connect(func(map_key: String, diff: String, p: int, e: int):
		var map_name: String = String(_map_info[map_key]["name"])
		_run_with_loading("Memuat arena " + map_name, func(): start_match_requested.emit(map_key, diff, p, e))
	)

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

func _style_swatch(btn: Button, col: Color, selected: bool) -> void:
	var sb := _box(col, 27, Color(1, 1, 1, 1.0) if selected else Color(0, 0, 0, 0.45), 5 if selected else 3)
	if selected:
		sb.shadow_color = Color(col.r, col.g, col.b, 0.6)
		sb.shadow_size = 12
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = col.lightened(0.12)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)

# dipanggil Main: warna pill HUD, nama tim, dan titik radar mengikuti warna pilihan
func set_team_colors(player_idx: int, enemy_idx: int) -> void:
	var pp: Dictionary = TeamColors.palette(player_idx)
	var ep: Dictionary = TeamColors.palette(enemy_idx)
	_team_cols = [pp["main"], ep["main"]]
	_player_name = TeamColors.short_name(player_idx).to_upper()
	_enemy_name = TeamColors.short_name(enemy_idx).to_upper()
	_restyle_pill(_blue_hp_label, pp["main"])
	_restyle_pill(_red_hp_label, ep["main"])
	queue_redraw()

func _restyle_pill(lbl: Label, col: Color) -> void:
	if lbl == null:
		return
	var sb := _box(Color(0.05, 0.08, 0.15, 0.8), 14, Color(col.r, col.g, col.b, 0.95), 2)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	lbl.add_theme_stylebox_override("normal", sb)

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
		if _lobby_menu != null:
			if _menu_shown_once:
				_lobby_menu.show_lobby()
			else:
				_lobby_menu.show_home()
			_menu_shown_once = true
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

func update_radar(units_data: Array, crates_data: Array, player_pos: Vector2 = Vector2.ZERO, player_facing: Vector2 = Vector2(0.0, -1.0)) -> void:
	_radar_units = units_data
	_radar_crates = crates_data
	_radar_player_pos = player_pos
	if player_facing.length_squared() > 0.001:
		_radar_player_facing = player_facing.normalized()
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
			var hit_btn: Dictionary = {}
			var best_gap: float = 1e9
			for b in _round_btns:
				var center: Vector2 = b["pos"]
				var rad: float = b["radius"]
				var gap: float = ev.position.distance_to(center) - rad
				if gap <= 14.0 and gap < best_gap:
					best_gap = gap
					hit_btn = b
			if not hit_btn.is_empty():
				hit_btn["touch_id"] = ev.index
				hit_btn["pressed"] = true
				_emit_round_btn(hit_btn["id"])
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

func _world_to_radar_rel(wx: float, wz: float) -> Dictionary:
	var rel := Vector2(wx - _radar_player_pos.x, wz - _radar_player_pos.y)
	var scale := (_radar_radius - 6.0) / _radar_range
	var p := rel * scale
	var max_r := _radar_radius - 7.0
	var dist := p.length()
	var clamped := dist > max_r
	if clamped:
		p = p.normalized() * max_r
	return {"pos": _radar_center + p, "clamped": clamped}

func _draw_futuristic_radar() -> void:
	var c := _radar_center
	var r := _radar_radius
	var cyan := Color(0.08, 0.88, 1.0)

	# 1. Outer drop shadow + dark translucent tactical glass disc
	draw_circle(c + Vector2(0, 4), r + 7.0, Color(0.0, 0.0, 0.0, 0.42))
	draw_circle(c, r + 4.0, Color(0.02, 0.06, 0.13, 0.86))
	draw_circle(c, r, Color(0.04, 0.10, 0.19, 0.84))

	# 2. Scrolling world tactical grid (clipped to circle) so player movement feels live
	var grid_step := 6.0
	var scale := (r - 6.0) / _radar_range
	var inner_r := r - 3.0
	var grid_col := Color(0.10, 0.78, 1.0, 0.13)
	var start_x := floorf((_radar_player_pos.x - _radar_range) / grid_step) * grid_step
	var gx := start_x
	while gx <= _radar_player_pos.x + _radar_range:
		var dx := (gx - _radar_player_pos.x) * scale
		if absf(dx) < inner_r:
			var half_y := sqrt(maxf(0.0, inner_r * inner_r - dx * dx))
			draw_line(Vector2(c.x + dx, c.y - half_y), Vector2(c.x + dx, c.y + half_y), grid_col, 1.0)
		gx += grid_step
	var start_z := floorf((_radar_player_pos.y - _radar_range) / grid_step) * grid_step
	var gz := start_z
	while gz <= _radar_player_pos.y + _radar_range:
		var dy := (gz - _radar_player_pos.y) * scale
		if absf(dy) < inner_r:
			var half_x := sqrt(maxf(0.0, inner_r * inner_r - dy * dy))
			draw_line(Vector2(c.x - half_x, c.y + dy), Vector2(c.x + half_x, c.y + dy), grid_col, 1.0)
		gz += grid_step

	# 3. Concentric range rings & fine tactical crosshairs
	draw_arc(c, r * 0.36, 0.0, TAU, 36, Color(cyan.r, cyan.g, cyan.b, 0.22), 1.2)
	draw_arc(c, r * 0.70, 0.0, TAU, 44, Color(cyan.r, cyan.g, cyan.b, 0.22), 1.2)
	draw_line(c + Vector2(-r + 14.0, 0), c + Vector2(r - 14.0, 0), Color(cyan.r, cyan.g, cyan.b, 0.18), 1.0)
	draw_line(c + Vector2(0, -r + 14.0), c + Vector2(0, r - 14.0), Color(cyan.r, cyan.g, cyan.b, 0.18), 1.0)

	# 4. Animated futuristic sonar sweep beam
	var sweep_steps := 10
	var sweep_span := 0.75
	for s in range(sweep_steps):
		var t0 := float(s) / float(sweep_steps)
		var t1 := float(s + 1) / float(sweep_steps)
		var a0 := _radar_sweep_angle - t0 * sweep_span
		var a1 := _radar_sweep_angle - t1 * sweep_span
		var alpha := (1.0 - t0) * 0.22
		var pts := PackedVector2Array([
			c,
			c + Vector2(cos(a0), sin(a0)) * (r - 2.0),
			c + Vector2(cos(a1), sin(a1)) * (r - 2.0),
		])
		draw_colored_polygon(pts, Color(0.08, 0.92, 1.0, alpha))
	var sweep_end := c + Vector2(cos(_radar_sweep_angle), sin(_radar_sweep_angle)) * (r - 2.0)
	draw_line(c, sweep_end, Color(0.45, 0.98, 1.0, 0.72), 1.8)

	# 5. Bases (relative to player, clamped to perimeter if far)
	var base_coords := [Vector2(-18.5, 0.0), Vector2(18.5, 0.0)]
	for bi in range(2):
		var info := _world_to_radar_rel(base_coords[bi].x, base_coords[bi].y)
		var bp: Vector2 = info["pos"]
		var bcol: Color = _team_cols[bi]
		var sz := 4.8 if info["clamped"] else 6.4
		var diamond := PackedVector2Array([
			bp + Vector2(0, -sz),
			bp + Vector2(sz, 0),
			bp + Vector2(0, sz),
			bp + Vector2(-sz, 0),
		])
		draw_colored_polygon(diamond, bcol)
		draw_polyline(PackedVector2Array([diamond[0], diamond[1], diamond[2], diamond[3], diamond[0]]), Color(1, 1, 1, 0.85), 1.4)

	# 6. Crates (normal inside circle; Golden Crate always tracked even at rim)
	for cr in _radar_crates:
		var info := _world_to_radar_rel(cr["x"], cr["z"])
		var cp: Vector2 = info["pos"]
		if cr["golden"]:
			var pr := 5.2 + sin(_radar_pulse) * 1.4
			draw_circle(cp, 3.8, Color(1.0, 0.92, 0.28))
			draw_arc(cp, pr, 0.0, TAU, 16, Color(1.0, 0.80, 0.12, 0.92), 1.5)
		elif not info["clamped"]:
			draw_rect(Rect2(cp - Vector2(2.4, 2.4), Vector2(4.8, 4.8)), Color(0.98, 0.76, 0.18, 0.92), true)

	# 7. Ally & Enemy Units (enemies clamped to rim as threat indicators when far)
	for u in _radar_units:
		if u["player"]:
			continue
		var info := _world_to_radar_rel(u["x"], u["z"])
		var up: Vector2 = info["pos"]
		var ucol: Color = _team_cols[0] if u["team"] == 0 else _team_cols[1]
		var rad := (4.8 if u["tank"] else 3.4) if info["clamped"] else (6.0 if u["tank"] else 4.2)
		draw_circle(up, rad, ucol)
		draw_arc(up, rad + 0.6, 0.0, TAU, 14, Color(1, 1, 1, 0.55), 1.0)
		if u["tank"]:
			draw_arc(up, rad + 2.0, 0.0, TAU, 16, Color(1.0, 0.86, 0.2), 1.6)

	# 8. Player at exact center: directional FOV cone + glowing chevron arrow
	var f_ang := atan2(_radar_player_facing.y, _radar_player_facing.x)
	var cone_half := 0.44
	var cone_len := 24.0
	var cone_pts := PackedVector2Array([
		c,
		c + Vector2(cos(f_ang - cone_half), sin(f_ang - cone_half)) * cone_len,
		c + Vector2(cos(f_ang), sin(f_ang)) * (cone_len + 3.0),
		c + Vector2(cos(f_ang + cone_half), sin(f_ang + cone_half)) * cone_len,
	])
	draw_colored_polygon(cone_pts, Color(0.15, 0.95, 1.0, 0.22))

	var fwd := Vector2(cos(f_ang), sin(f_ang))
	var right := Vector2(-fwd.y, fwd.x)
	var arrow := PackedVector2Array([
		c + fwd * 8.5,
		c - fwd * 5.2 + right * 5.6,
		c - fwd * 2.2,
		c - fwd * 5.2 - right * 5.6,
	])
	draw_colored_polygon(arrow, Color(0.25, 0.98, 1.0))
	draw_polyline(PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[3], arrow[0]]), Color(1, 1, 1, 0.95), 1.4)

	# 9. Futuristic double neon bezel + 12 perimeter degree ticks + 4 outer corner tech arcs
	draw_arc(c, r, 0.0, TAU, 64, Color(cyan.r, cyan.g, cyan.b, 0.88), 2.4)
	draw_arc(c, r + 4.5, 0.0, TAU, 64, Color(cyan.r, cyan.g, cyan.b, 0.28), 1.4)
	for ti in range(12):
		var ta := float(ti) * (TAU / 12.0)
		var is_cardinal := (ti % 3 == 0)
		var t_in := r - (5.0 if is_cardinal else 3.5)
		draw_line(
			c + Vector2(cos(ta), sin(ta)) * t_in,
			c + Vector2(cos(ta), sin(ta)) * (r + 1.0),
			Color(1.0, 0.85, 0.25, 0.85) if ti == 9 else Color(cyan.r, cyan.g, cyan.b, 0.65),
			2.0 if is_cardinal else 1.2
		)
	for qi in range(4):
		var qa := float(qi) * (PI * 0.5) + PI * 0.25
		draw_arc(c, r + 6.5, qa - 0.26, qa + 0.26, 12, Color(cyan.r, cyan.g, cyan.b, 0.72), 2.4)

	# 10. Compass Labels: N, S, W, E with dark pill badges on the rim
	var font := ThemeDB.fallback_font
	if font != null:
		var cardinals := [
			{"txt": "N", "off": Vector2(0, -r - 1.0), "col": Color(1.0, 0.84, 0.18)},
			{"txt": "S", "off": Vector2(0, r + 1.0), "col": Color(0.75, 0.92, 1.0)},
			{"txt": "W", "off": Vector2(-r - 1.0, 0), "col": Color(0.75, 0.92, 1.0)},
			{"txt": "E", "off": Vector2(r + 1.0, 0), "col": Color(0.75, 0.92, 1.0)},
		]
		for item in cardinals:
			var lp: Vector2 = c + item["off"]
			draw_circle(lp, 10.0, Color(0.03, 0.07, 0.14, 0.94))
			draw_arc(lp, 10.0, 0.0, TAU, 16, item["col"] * Color(1, 1, 1, 0.65), 1.4)
			var txt: String = item["txt"]
			var tsz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 13)
			draw_string(font, lp + Vector2(-tsz.x * 0.5, tsz.y * 0.30), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, item["col"])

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

	# 3. Futuristic Circular Player-Following Radar with N/S/W/E (Top-Right)
	_draw_futuristic_radar()

func update_hud(time_left: float, blue_hp: float, red_hp: float, blue_units: int, red_units: int, weapon_name: String, ammo: int, order_attack: bool) -> void:
	var mins := int(time_left) / 60
	var secs := int(time_left) % 60
	_timer_label.text = "%02d:%02d" % [mins, secs]
	_blue_hp_label.text = "%s: %d HP | %d" % [_player_name, int(maxf(blue_hp, 0)), blue_units]
	_red_hp_label.text = "%s: %d HP | %d" % [_enemy_name, int(maxf(red_hp, 0)), red_units]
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
