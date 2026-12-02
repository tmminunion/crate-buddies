extends Control

const LauncherScript = preload("res://scripts/LauncherScreen.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const Loc = preload("res://scripts/Loc.gd")
const LobbyScript = preload("res://scripts/LobbyMenu.gd")
const MenuBackdropScript = preload("res://scripts/MenuBackdrop.gd")
const QuickCommandBarScript = preload("res://scripts/QuickCommandBar.gd")

signal fire_pressed
signal crate_pressed
signal build_pressed
signal switch_pressed
signal order_toggled
signal order_changed(order_id: String)
signal mute_toggled
signal bgm_toggled
signal menu_requested
signal start_match_requested(map_name: String, difficulty: String, color_idx: int, enemy_idx: int)
signal colors_changed(player_idx: int, enemy_idx: int)
signal match_options_changed(mode_id: String, options: Dictionary)
signal restart_pressed
signal spectate_pressed
signal spectate_prev_pressed
signal spectate_next_pressed
signal spectate_cam_mode_changed(mode: String)
signal spectate_free_pan(delta_screen: Vector2)
signal spectate_free_zoom(delta_zoom: float)
signal camera_yaw_changed(delta_rad: float)

var joystick_vector: Vector2 = Vector2.ZERO
var _menu_open: bool = true
var _selected_map: String = "island"
var _selected_diff: String = "normal"
var _lobby_menu  # LobbyMenu.gd (tanpa tipe statis: pakai fungsi & sinyal custom)
var _menu_shown_once: bool = false
var _team_cols: Array = [Color(0.14, 0.54, 1.0), Color(0.95, 0.20, 0.20), Color(0.95, 0.80, 0.18), Color(0.25, 0.80, 0.35)]
var _team_names: Array = ["BIRU", "MERAH", "KUNING", "HIJAU"]

var _joy_touch_id: int = -1
var _cam_touch_id: int = -1
var _joy_center: Vector2 = Vector2(150, 560)
var _joy_knob_pos: Vector2 = Vector2(150, 560)
var _joy_radius: float = 82.0

# Multi-touch circular icon action buttons (no text, true multi-touch alongside joystick)
var _round_btns: Array = [
	{"id": "fire", "pos": Vector2(1170, 610), "radius": 66.0, "color": Color(0.92, 0.22, 0.18), "touch_id": -1, "pressed": false},
	{"id": "crate", "pos": Vector2(1050, 620), "radius": 54.0, "color": Color(0.94, 0.70, 0.10), "touch_id": -1, "pressed": false},
	{"id": "build", "pos": Vector2(1182, 492), "radius": 54.0, "color": Color(0.06, 0.76, 0.90), "touch_id": -1, "pressed": false},
	{"id": "switch", "pos": Vector2(1076, 514), "radius": 48.0, "color": Color(0.24, 0.46, 0.96), "touch_id": -1, "pressed": false},
	{"id": "order", "pos": Vector2(918, 598), "radius": 44.0, "color": Color(0.10, 0.68, 0.56), "touch_id": -1, "pressed": false},
]
var _ai_order_attack: bool = false
var _ai_order_id: String = "crate"
var _ai_order_label: String = "AI: PETI"
var _cmd_bar: PanelContainer = null

var _radar_center: Vector2 = Vector2(1174, 214)
var _radar_radius: float = 76.0
var _radar_range: float = 30.0
var _radar_tex: Texture2D = null                      # peta kontur asli (dari Terrain.gd)
var _radar_half: Vector2 = Vector2(72.0, 51.0)        # setengah ukuran arena (HX, HZ)
var _storm_on: bool = false                           # Battle Royale: ring zona di radar
var _storm_c: Vector2 = Vector2.ZERO
var _storm_r: float = 0.0
var _storm_nc: Vector2 = Vector2.ZERO
var _storm_nr: float = -1.0
var _radar_bases: Array = [Vector2(0.0, -35.0), Vector2(54.0, 0.0), Vector2(0.0, 35.0), Vector2(-54.0, 0.0)]
var _radar_player_pos: Vector2 = Vector2.ZERO
var _radar_player_facing: Vector2 = Vector2(0.0, -1.0)
var _radar_sweep_angle: float = 0.0
var _radar_pulse: float = 0.0
var _radar_units: Array = []
var _radar_crates: Array = []
var _radar_npcs: Array = []
var _radar_turrets: Array = []

var _team_grid: GridContainer
var _team_pills: Array = []
var _squad_box: VBoxContainer = null
var _squad_rows: Array = []
var _spectating: bool = false
var _spectate_btn: Button
var _spec_bar: PanelContainer
var _spec_target_label: Label
var _spec_tag_label: Label
var _spec_mode: String = "unit"
var _spec_host_btn: Button
var _spec_free_btn: Button
var _spec_zoom_out_btn: Button
var _spec_zoom_in_btn: Button
var _spec_restart_btn: Button
var _spec_touches: Dictionary = {}
var _spec_pinch_dist: float = 0.0
var _weapon_label: Label
var _net_pill: Label = null
var _net_pill_acc: float = 0.0
var _banner_label: Label
var _settings_btn: Button
var _settings_icon: Control
var _settings_backdrop: Control
var _settings_panel: PanelContainer
var _settings_open: bool = false
var _mute_btn: Button
var _bgm_btn: Button
var _menu_btn: Button
var _end_center: Control
var _end_panel: PanelContainer
var _end_title: Label
var _setup_center: Control
var _setup_panel: PanelContainer
var _map_btns: Dictionary = {}
var _diff_btns: Dictionary = {}
var _setup_dim: ColorRect
var _end_dim: ColorRect
var _end_kicker: Label
var _end_reward: Label
var _end_stats: Label
var _end_standings_box: VBoxContainer = null
var _end_stats_panel: PanelContainer
var _restart_btn: Button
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

const MapLoader = preload("res://scripts/MapLoader.gd")   # info arena dibaca dari maps/*.json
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
	move_child(_launcher, get_child_count() - 1)
	_launcher_active = true
	_launcher.finished.connect(func():
		_launcher_active = false
		if _menu_open:
			_setup_center.visible = true
			_pop_in(_setup_panel)
	)
	_launcher.begin_boot()
	set_menu_visible(true)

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
	_radar_center = Vector2(vp.x - 102.0, 166.0)

	# Ergonomic bottom-right thumb arc for circular icon buttons
	_round_btns[0]["pos"] = Vector2(vp.x - 112.0, vp.y - 118.0) # FIRE (large, bottom-right)
	_round_btns[1]["pos"] = Vector2(vp.x - 250.0, vp.y - 104.0) # CRATE (left of fire)
	_round_btns[2]["pos"] = Vector2(vp.x - 104.0, vp.y - 258.0) # BUILD (above fire)
	_round_btns[3]["pos"] = Vector2(vp.x - 236.0, vp.y - 236.0) # SWITCH (diagonal top-left)
	_round_btns[4]["pos"] = Vector2(vp.x - 362.0, vp.y - 122.0) # AI COMMAND (tactical left of crate)
	queue_redraw()

func _process(delta: float) -> void:
	if _net_pill != null:
		if _menu_open:
			_net_pill.visible = false
		else:
			_net_pill_acc += delta
			if _net_pill_acc >= 0.35:
				_net_pill_acc = 0.0
				var h: Dictionary = MabarNet.get_connection_health()
				if not bool(h.get("visible", false)):
					_net_pill.visible = false
				else:
					_net_pill.visible = true
					var lvl: String = String(h.get("level", "good"))
					var prefix: String = "🟢 "
					var col: Color = Color(0.14, 0.78, 0.42)
					if lvl == "warn":
						prefix = "🟡 "
						col = Color(0.95, 0.68, 0.14)
					elif lvl == "bad" or lvl == "stale" or lvl == "disconnected":
						prefix = "🔴 "
						col = Color(0.92, 0.24, 0.22)
					_net_pill.text = prefix + String(h.get("label", ""))
					_restyle_pill(_net_pill, col)
	if _menu_open or _settings_open or _spectating or (_end_center != null and _end_center.visible):
		return
	# Animate futuristic radar sweep & pulse
	_radar_sweep_angle = fmod(_radar_sweep_angle + delta * 1.9, TAU)
	_radar_pulse = fmod(_radar_pulse + delta * 4.2, TAU)
	queue_redraw()
	# Hold-to-fire support for the FIRE button
	if _round_btns[0]["pressed"]:
		fire_pressed.emit()

func _build_hud() -> void:
	# All 4 team status pills clustered neatly at top-left (2x2 grid)
	_team_grid = GridContainer.new()
	_team_grid.columns = 2
	_team_grid.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_team_grid.offset_left = 18
	_team_grid.offset_top = 14
	_team_grid.add_theme_constant_override("h_separation", 8)
	_team_grid.add_theme_constant_override("v_separation", 6)
	add_child(_team_grid)

	for ti in range(4):
		var init_txt: String = ("%s: 500 HP · 👤4" % _team_names[ti]) if ti == 0 else ("%s  👤 4" % _team_names[ti])
		var pl: Label = _make_pill_label(init_txt, _team_cols[ti])
		pl.add_theme_font_size_override("font_size", 14)
		_restyle_pill(pl, _team_cols[ti])
		_team_grid.add_child(pl)
		_team_pills.append(pl)

	# Panel status 4 anggota skuad kita (HP, XP & antrean respawn saat gugur) di kiri atas di bawah pill tim
	_squad_box = VBoxContainer.new()
	_squad_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_squad_box.offset_left = 18
	_squad_box.offset_top = 86
	_squad_box.add_theme_constant_override("separation", 4)
	_squad_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_squad_box)
	_squad_rows.clear()
	for si in range(4):
		var rl: Label = _make_pill_label("👤 SKUAD %d" % (si + 1), Color(0.10, 0.16, 0.28, 0.86))
		rl.add_theme_font_size_override("font_size", 12)
		rl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_squad_box.add_child(rl)
		_squad_rows.append(rl)

	# Weapon status pill at top-right (left of gear icon)
	_weapon_label = _make_pill_label("SENJATA: TANGAN", Color(0.12, 0.15, 0.24, 0.88))
	_weapon_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_weapon_label.offset_left = -282
	_weapon_label.offset_right = -78
	_weapon_label.offset_top = 18
	_weapon_label.offset_bottom = 60
	_weapon_label.add_theme_font_size_override("font_size", 15)
	add_child(_weapon_label)

	# Live Mabar connection & ping pill (top-center, only shown in online Mabar matches)
	_net_pill = _make_pill_label("🟢 SYNC · ...", Color(0.14, 0.78, 0.42))
	_net_pill.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_net_pill.offset_left = -108
	_net_pill.offset_right = 108
	_net_pill.offset_top = 14
	_net_pill.offset_bottom = 44
	_net_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_net_pill.add_theme_font_size_override("font_size", 13)
	_net_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_net_pill.visible = false
	add_child(_net_pill)

	# Clean single Settings Gear icon button (top-right corner) + frosted dropdown popover
	_settings_backdrop = Control.new()
	_settings_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_backdrop.visible = false
	_settings_backdrop.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			_set_settings_open(false)
	)
	add_child(_settings_backdrop)

	_settings_btn = Button.new()
	_settings_btn.focus_mode = Control.FOCUS_NONE
	_settings_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_settings_btn.offset_left = -70
	_settings_btn.offset_right = -18
	_settings_btn.offset_top = 14
	_settings_btn.offset_bottom = 66
	_settings_btn.pressed.connect(func(): _set_settings_open(not _settings_open))
	add_child(_settings_btn)

	_settings_icon = _GearIcon.new()
	_settings_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_settings_btn.add_child(_settings_icon)

	_settings_panel = PanelContainer.new()
	_settings_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_settings_panel.offset_left = -242
	_settings_panel.offset_right = -18
	_settings_panel.offset_top = 74
	_settings_panel.offset_bottom = 74
	_settings_panel.custom_minimum_size = Vector2(224, 0)
	var sp_sb := _box(Color(0.05, 0.08, 0.16, 0.95), 20, Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.72), 2)
	sp_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sp_sb.shadow_size = 18
	sp_sb.shadow_offset = Vector2(0, 6)
	sp_sb.content_margin_left = 14
	sp_sb.content_margin_right = 14
	sp_sb.content_margin_top = 12
	sp_sb.content_margin_bottom = 14
	_settings_panel.add_theme_stylebox_override("panel", sp_sb)
	_settings_panel.visible = false
	add_child(_settings_panel)
	_cmd_bar = QuickCommandBarScript.new()
	_cmd_bar.anchor_left = 1.0
	_cmd_bar.anchor_right = 1.0
	_cmd_bar.anchor_top = 1.0
	_cmd_bar.anchor_bottom = 1.0
	_cmd_bar.offset_left = -640
	_cmd_bar.offset_right = -24
	_cmd_bar.offset_top = -318
	_cmd_bar.offset_bottom = -254
	add_child(_cmd_bar)
	_cmd_bar.setup([
		{"id": "crate",  "label": "PETI",     "col": Color(0.10, 0.68, 0.56)},
		{"id": "follow", "label": "IKUTI",    "col": Color(0.16, 0.78, 0.40)},
		{"id": "attack", "label": "SERANG",   "col": Color(0.96, 0.44, 0.14)},
		{"id": "raid",   "label": "MARKAS",   "col": Color(0.90, 0.18, 0.24)},
		{"id": "defend", "label": "BERTAHAN", "col": Color(0.20, 0.50, 0.94)},
		{"id": "hide",   "label": "SEMBUNYI", "col": Color(0.58, 0.26, 0.88)},
	], "crate")
	_cmd_bar.command_selected.connect(func(cid: String, lbl: String, col: Color):
		_ai_order_id = cid
		_ai_order_label = lbl
		_ai_order_attack = (cid == "attack" or cid == "raid")
		_round_btns[4]["color"] = col
		order_changed.emit(cid)
		queue_redraw()
	)

	var sp_vbox := VBoxContainer.new()
	sp_vbox.add_theme_constant_override("separation", 10)
	_settings_panel.add_child(sp_vbox)

	var sp_title := Label.new()
	sp_title.text = "PENGATURAN"
	sp_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sp_title.add_theme_font_size_override("font_size", 13)
	sp_title.add_theme_color_override("font_color", COL_CYAN)
	sp_vbox.add_child(sp_title)

	_mute_btn = _make_action_btn("SFX: ON", Color(0.12, 0.44, 0.34, 0.96), 15)
	_mute_btn.custom_minimum_size = Vector2(0, 42)
	_mute_btn.pressed.connect(func(): mute_toggled.emit())
	sp_vbox.add_child(_mute_btn)

	_bgm_btn = _make_action_btn("BGM: ON", Color(0.16, 0.38, 0.64, 0.96), 15)
	_bgm_btn.custom_minimum_size = Vector2(0, 42)
	_bgm_btn.pressed.connect(func(): bgm_toggled.emit())
	sp_vbox.add_child(_bgm_btn)

	_menu_btn = _make_action_btn("KEMBALI KE LOBI", Color(0.72, 0.22, 0.24, 0.96), 14)
	_menu_btn.custom_minimum_size = Vector2(0, 44)
	_menu_btn.pressed.connect(func():
		_set_settings_open(false)
		menu_requested.emit()
	)
	sp_vbox.add_child(_menu_btn)

	_style_settings_btn(false)

	_banner_label = _make_pill_label("", Color(0.05, 0.45, 0.4, 0.94))
	_banner_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_banner_label.offset_left = -260
	_banner_label.offset_right = 260
	_banner_label.offset_top = -64
	_banner_label.offset_bottom = -22
	_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_label.visible = false
	add_child(_banner_label)

	# End-of-match overlay
	_end_dim = ColorRect.new()
	_end_dim.color = Color(0.02, 0.04, 0.09, 0.6)
	_end_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_end_dim.visible = false
	add_child(_end_dim)

	_end_center = Control.new()
	_end_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_end_center.visible = false
	add_child(_end_center)

	# Header judul kemenangan melayang bersih di atas (tengah layar 100% bebas untuk pose & SS!)
	_end_panel = PanelContainer.new()
	_end_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_end_panel.offset_left = -330
	_end_panel.offset_right = 330
	_end_panel.offset_top = 18
	_end_panel.offset_bottom = 114
	_end_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var clear_sb := StyleBoxFlat.new()
	clear_sb.bg_color = Color(0.03, 0.06, 0.12, 0.42)
	clear_sb.set_corner_radius_all(20)
	clear_sb.border_color = Color(1.0, 0.82, 0.22, 0.72)
	clear_sb.set_border_width_all(2)
	clear_sb.content_margin_left = 20; clear_sb.content_margin_right = 20
	clear_sb.content_margin_top = 8; clear_sb.content_margin_bottom = 10
	_end_panel.add_theme_stylebox_override("panel", clear_sb)
	_end_center.add_child(_end_panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 2)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_end_panel.add_child(vbox)

	_end_kicker = Label.new()
	_end_kicker.text = "Pertandingan selesai"
	_end_kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_kicker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_end_kicker.add_theme_font_size_override("font_size", 14)
	_end_kicker.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0, 0.92))
	vbox.add_child(_end_kicker)

	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_end_title.add_theme_font_size_override("font_size", 36)
	_end_title.add_theme_color_override("font_color", COL_GOLD)
	_end_title.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.12))
	_end_title.add_theme_constant_override("outline_size", 10)
	vbox.add_child(_end_title)

	# Baris hadiah: +XP · +RP · +VP · streak · naik tier (diisi set_match_rewards)
	_end_reward = Label.new()
	_end_reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_reward.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_end_reward.visible = false
	_end_reward.add_theme_font_size_override("font_size", 20)
	_end_reward.add_theme_color_override("font_color", Color(0.62, 0.96, 1.0))
	_end_reward.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.12))
	_end_reward.add_theme_constant_override("outline_size", 7)
	vbox.add_child(_end_reward)

	# Kartu Statistik Pertandingan rapi di pojok kiri bawah (tengah layar tetap bebas untuk selebrasi 3D)
	_end_stats_panel = PanelContainer.new()
	_end_stats_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_end_stats_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_end_stats_panel.offset_left = 22
	_end_stats_panel.offset_right = 510
	_end_stats_panel.offset_top = -104
	_end_stats_panel.offset_bottom = -20
	_end_stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_end_stats_panel.visible = false
	var stat_sb := StyleBoxFlat.new()
	stat_sb.bg_color = Color(0.03, 0.07, 0.16, 0.84)
	stat_sb.set_corner_radius_all(14)
	stat_sb.border_color = Color(0.18, 0.88, 1.0, 0.82)
	stat_sb.set_border_width_all(2)
	stat_sb.shadow_color = Color(0.18, 0.88, 1.0, 0.25)
	stat_sb.shadow_size = 8
	stat_sb.content_margin_left = 16; stat_sb.content_margin_right = 16
	stat_sb.content_margin_top = 8; stat_sb.content_margin_bottom = 8
	_end_stats_panel.add_theme_stylebox_override("panel", stat_sb)
	_end_center.add_child(_end_stats_panel)

	var stat_vb := VBoxContainer.new()
	stat_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	stat_vb.add_theme_constant_override("separation", 3)
	stat_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_end_stats_panel.add_child(stat_vb)

	var stat_hdr := Label.new()
	stat_hdr.text = "STATISTIK PERTANDINGAN"
	stat_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stat_hdr.add_theme_font_size_override("font_size", 12)
	stat_hdr.add_theme_color_override("font_color", COL_GOLD)
	stat_hdr.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.10))
	stat_hdr.add_theme_constant_override("outline_size", 4)
	stat_vb.add_child(stat_hdr)

	_end_stats = Label.new()
	_end_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_end_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_end_stats.add_theme_font_size_override("font_size", 15)
	_end_stats.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	_end_stats.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.10))
	_end_stats.add_theme_constant_override("outline_size", 4)
	stat_vb.add_child(_end_stats)

	_end_standings_box = VBoxContainer.new()
	_end_standings_box.visible = false
	_end_standings_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_end_standings_box.add_theme_constant_override("separation", 2)
	stat_vb.add_child(_end_standings_box)

	# Tombol aksi rapi di pojok kanan bawah agar layar pose kemenangan bersih untuk screenshot
	var end_btns := HBoxContainer.new()
	end_btns.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	end_btns.offset_left = -560
	end_btns.offset_right = -22
	end_btns.offset_top = -76
	end_btns.offset_bottom = -20
	end_btns.alignment = BoxContainer.ALIGNMENT_END
	end_btns.add_theme_constant_override("separation", 10)
	_end_center.add_child(end_btns)

	_spectate_btn = _make_action_btn("Tonton", Color(0.08, 0.64, 0.84), 17)
	_spectate_btn.custom_minimum_size = Vector2(126, 52)
	_spectate_btn.visible = false
	_spectate_btn.pressed.connect(func(): spectate_pressed.emit())
	end_btns.add_child(_spectate_btn)

	var restart_btn := _make_action_btn("Main lagi", COL_GREEN, 18)
	_restart_btn = restart_btn
	restart_btn.custom_minimum_size = Vector2(148, 52)
	restart_btn.pressed.connect(func(): _run_with_loading("Menyiapkan ronde baru", func(): restart_pressed.emit()))
	end_btns.add_child(restart_btn)

	var back_menu_btn := _make_action_btn("Lobi", Color(0.24, 0.44, 0.92), 18)
	back_menu_btn.custom_minimum_size = Vector2(126, 52)
	back_menu_btn.pressed.connect(func(): menu_requested.emit())
	end_btns.add_child(back_menu_btn)

	# Modern floating Spectator Control Bar (bottom-center, 2 rows: target nav + camera mode/zoom)
	_spec_bar = PanelContainer.new()
	_spec_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_spec_bar.offset_left = -355
	_spec_bar.offset_right = 355
	_spec_bar.offset_top = -132
	_spec_bar.offset_bottom = -14
	var spec_sb := _box(Color(0.04, 0.08, 0.16, 0.92), 20, Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.72), 2)
	spec_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
	spec_sb.shadow_size = 18
	spec_sb.shadow_offset = Vector2(0, 6)
	spec_sb.content_margin_left = 14
	spec_sb.content_margin_right = 14
	spec_sb.content_margin_top = 7
	spec_sb.content_margin_bottom = 9
	_spec_bar.add_theme_stylebox_override("panel", spec_sb)
	_spec_bar.visible = false
	add_child(_spec_bar)

	var spec_v := VBoxContainer.new()
	spec_v.alignment = BoxContainer.ALIGNMENT_CENTER
	spec_v.add_theme_constant_override("separation", 5)
	_spec_bar.add_child(spec_v)

	_spec_tag_label = Label.new()
	_spec_tag_label.text = "MODE SPECTATOR  ·  👁️ IKUTI UNIT (GESER LAYAR PUTAR KAMERA)"
	_spec_tag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spec_tag_label.add_theme_font_size_override("font_size", 11)
	_spec_tag_label.add_theme_color_override("font_color", COL_CYAN)
	spec_v.add_child(_spec_tag_label)

	var spec_row := HBoxContainer.new()
	spec_row.alignment = BoxContainer.ALIGNMENT_CENTER
	spec_row.add_theme_constant_override("separation", 8)
	spec_v.add_child(spec_row)

	var prev_btn := _make_action_btn("◀", Color(0.16, 0.24, 0.40, 0.95), 17)
	prev_btn.custom_minimum_size = Vector2(44, 38)
	prev_btn.pressed.connect(func(): spectate_prev_pressed.emit())
	spec_row.add_child(prev_btn)

	_spec_target_label = _make_pill_label("MENONTON: TIM", Color(0.14, 0.54, 1.0))
	_spec_target_label.custom_minimum_size = Vector2(260, 38)
	_spec_target_label.add_theme_font_size_override("font_size", 14)
	spec_row.add_child(_spec_target_label)

	var next_btn := _make_action_btn("▶", Color(0.16, 0.24, 0.40, 0.95), 17)
	next_btn.custom_minimum_size = Vector2(44, 38)
	next_btn.pressed.connect(func(): spectate_next_pressed.emit())
	spec_row.add_child(next_btn)

	var spec_row2 := HBoxContainer.new()
	spec_row2.alignment = BoxContainer.ALIGNMENT_CENTER
	spec_row2.add_theme_constant_override("separation", 8)
	spec_v.add_child(spec_row2)

	_spec_host_btn = _make_action_btn("👑 POV Host", Color(0.16, 0.24, 0.40, 0.95), 13)
	_spec_host_btn.custom_minimum_size = Vector2(112, 36)
	_spec_host_btn.pressed.connect(func(): spectate_cam_mode_changed.emit("unit" if _spec_mode == "host" else "host"))
	spec_row2.add_child(_spec_host_btn)

	_spec_free_btn = _make_action_btn("🗺️ Free-Cam", Color(0.16, 0.24, 0.40, 0.95), 13)
	_spec_free_btn.custom_minimum_size = Vector2(112, 36)
	_spec_free_btn.pressed.connect(func(): spectate_cam_mode_changed.emit("unit" if _spec_mode == "free" else "free"))
	spec_row2.add_child(_spec_free_btn)

	_spec_zoom_out_btn = _make_action_btn("−", Color(0.14, 0.34, 0.54, 0.95), 16)
	_spec_zoom_out_btn.custom_minimum_size = Vector2(38, 36)
	_spec_zoom_out_btn.visible = false
	_spec_zoom_out_btn.pressed.connect(func(): spectate_free_zoom.emit(1.0))
	spec_row2.add_child(_spec_zoom_out_btn)

	_spec_zoom_in_btn = _make_action_btn("+", Color(0.14, 0.34, 0.54, 0.95), 16)
	_spec_zoom_in_btn.custom_minimum_size = Vector2(38, 36)
	_spec_zoom_in_btn.visible = false
	_spec_zoom_in_btn.pressed.connect(func(): spectate_free_zoom.emit(-1.0))
	spec_row2.add_child(_spec_zoom_in_btn)

	_spec_restart_btn = _make_action_btn("Main Lagi", COL_GREEN, 13)
	_spec_restart_btn.custom_minimum_size = Vector2(96, 36)
	_spec_restart_btn.pressed.connect(func(): _run_with_loading("Menyiapkan ronde baru", func(): restart_pressed.emit()))
	spec_row2.add_child(_spec_restart_btn)

	var spec_lobby := _make_action_btn("Lobi", Color(0.24, 0.44, 0.92), 13)
	spec_lobby.custom_minimum_size = Vector2(72, 36)
	spec_lobby.pressed.connect(func(): menu_requested.emit())
	spec_row2.add_child(spec_lobby)

func _build_setup_menu() -> void:
	_setup_dim = MenuBackdropScript.new()
	_setup_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_setup_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_setup_dim)

	_setup_center = MarginContainer.new()
	_setup_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_setup_center.add_theme_constant_override("margin_left", 14)
	_setup_center.add_theme_constant_override("margin_right", 14)
	_setup_center.add_theme_constant_override("margin_top", 8)
	_setup_center.add_theme_constant_override("margin_bottom", 8)
	_setup_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_setup_center)

	_setup_panel = PanelContainer.new()
	_setup_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_setup_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var full_sb := StyleBoxEmpty.new()
	_setup_panel.add_theme_stylebox_override("panel", full_sb)
	_setup_center.add_child(_setup_panel)

	# beranda (pilih mode) + lobi (slot, warna tim, arena, level AI) ada di LobbyMenu.gd
	_lobby_menu = LobbyScript.new()
	_lobby_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lobby_menu.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_setup_panel.add_child(_lobby_menu)
	_lobby_menu.colors_changed.connect(func(p: int, e: int): colors_changed.emit(p, e))
	_lobby_menu.mode_options.connect(func(mode_id: String, opts: Dictionary): match_options_changed.emit(mode_id, opts))
	_lobby_menu.start_requested.connect(func(map_key: String, diff: String, p: int, e: int):
		var dlc: Node = get_node_or_null("/root/DlcManager")
		if dlc != null and dlc.has_method("is_unlocked") and not bool(dlc.call("is_unlocked", map_key)):
			var info: Dictionary = dlc.call("get_lock_info", map_key) as Dictionary
			var hint: String = String(info.get("hint", "Map DLC masih terkunci"))
			show_banner("🔒 " + hint)
			return
		var map_name: String = String(MapLoader.load_map(map_key)["menu"]["name"])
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
func set_team_colors(first, enemy_idx: int = -1) -> void:
	var idxs: Array = []
	if first is Array:
		idxs = (first as Array).duplicate()
	else:
		idxs = [int(first), enemy_idx if enemy_idx >= 0 else TeamColors.enemy_for(int(first))]
	var cols: Array = []
	var names: Array = []
	for t in range(4):
		var ci: int = int(idxs[t]) if t < idxs.size() else t
		var pal: Dictionary = TeamColors.palette(ci)
		cols.append(pal["main"])
		names.append(TeamColors.short_name(ci).to_upper())
	_team_cols = cols
	_team_names = names
	for t in range(_team_pills.size()):
		_restyle_pill(_team_pills[t], _team_cols[t])
	queue_redraw()

# Override nama tampilan 4 tim di pill HUD atas (mis. Nama Human vs 3 Akun AI)
func set_team_display_names(names: Array) -> void:
	for t in range(mini(4, names.size())):
		var clean: String = String(names[t]).strip_edges()
		if clean != "":
			_team_names[t] = clean

# peta kontur untuk radar + posisi markas (dipanggil Main setelah medan dibangun)
func set_radar_terrain(tex: Texture2D, half: Vector2 = Vector2(72.0, 51.0), bases: Array = []) -> void:
	_radar_tex = tex
	_radar_half = half
	if bases.size() > 0:
		_radar_bases = bases.duplicate()
	queue_redraw()

func set_storm(c: Vector2, r: float, nc: Vector2, nr: float) -> void:
	_storm_on = true
	_storm_c = c
	_storm_r = r
	_storm_nc = nc
	_storm_nr = nr
	queue_redraw()

func clear_storm() -> void:
	_storm_on = false
	queue_redraw()

# cincin berskala dunia di radar (hanya bagian yang masuk lingkaran radar yang digambar)
func _draw_radar_world_ring(wc: Vector2, wr: float, col: Color, width: float) -> void:
	var sc: float = (_radar_radius - 6.0) / _radar_range
	var inner: float = _radar_radius - 3.0
	var steps: int = 96
	var prev := Vector2.ZERO
	var prev_ok: bool = false
	for i in range(steps + 1):
		var a: float = float(i) / float(steps) * TAU
		var wp: Vector2 = wc + Vector2(cos(a), sin(a)) * wr
		var rp: Vector2 = (wp - _radar_player_pos) * sc
		var ok: bool = rp.length() < inner
		if ok and prev_ok:
			draw_line(_radar_center + prev, _radar_center + rp, col, width)
		prev = rp
		prev_ok = ok

func set_radar_bases(bases: Array) -> void:
	if bases.size() > 0:
		_radar_bases = bases.duplicate()
	queue_redraw()

func _restyle_pill(lbl: Label, col: Color) -> void:
	if lbl == null:
		return
	var sb := _box(Color(0.05, 0.08, 0.15, 0.84), 12, Color(col.r, col.g, col.b, 0.95), 2)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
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
	_cam_touch_id = -1
	_spec_touches.clear()
	_spec_pinch_dist = 0.0
	joystick_vector = Vector2.ZERO
	_joy_knob_pos = _joy_center
	for b in _round_btns:
		b["touch_id"] = -1
		b["pressed"] = false

class _GearIcon extends Control:
	var active: bool = false
	func _draw() -> void:
		var c := size * 0.5
		var col := Color(0.20, 0.92, 1.0) if active else Color(0.95, 0.97, 1.0)
		var r_outer := 13.5
		var r_base := 9.8
		var r_hole := 4.8
		for i in range(8):
			var a := float(i) * (TAU / 8.0) + (0.22 if active else 0.0)
			var p1 := c + Vector2(cos(a), sin(a)) * (r_base - 1.0)
			var p2 := c + Vector2(cos(a), sin(a)) * r_outer
			draw_line(p1, p2, col, 4.6)
		draw_arc(c, r_base - 1.4, 0.0, TAU, 28, col, 4.2)
		draw_circle(c, r_hole, Color(0.05, 0.09, 0.16, 0.96))
		draw_arc(c, r_hole, 0.0, TAU, 18, col, 1.8)

func _style_settings_btn(opened: bool) -> void:
	if _settings_btn == null:
		return
	var bg := Color(0.08, 0.22, 0.36, 0.94) if opened else Color(0.05, 0.09, 0.16, 0.84)
	var border := COL_CYAN if opened else Color(1, 1, 1, 0.35)
	var sb := _box(bg, 26, border, 2)
	sb.shadow_color = Color(0, 0, 0, 0.38)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = bg.lightened(0.12)
	_settings_btn.add_theme_stylebox_override("normal", sb)
	_settings_btn.add_theme_stylebox_override("hover", hov)
	_settings_btn.add_theme_stylebox_override("pressed", hov)
	if _settings_icon != null:
		_settings_icon.active = opened
		_settings_icon.queue_redraw()

func _set_settings_open(opened: bool) -> void:
	_settings_open = opened
	if _settings_backdrop != null:
		_settings_backdrop.visible = opened
	if _settings_panel != null:
		_settings_panel.visible = opened
		if opened:
			Loc.translate_tree(_settings_panel)
			_pop_in(_settings_panel)
	_style_settings_btn(opened)
	if opened:
		_reset_touch_states()

func set_menu_visible(vis: bool) -> void:
	_menu_open = vis
	_set_settings_open(false)
	_setup_center.visible = vis and not _launcher_active
	_setup_dim.visible = vis
	_end_center.visible = false
	_end_dim.visible = false
	_spectating = false
	_team_grid.visible = not vis
	if _squad_box != null:
		_squad_box.visible = not vis
	_settings_btn.visible = not vis
	_weapon_label.visible = not vis
	if _cmd_bar != null:
		_cmd_bar.visible = false
	if _spec_bar != null:
		_spec_bar.visible = false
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

func set_spectator_mode(enabled: bool, target_text: String = "", accent: Color = COL_CYAN) -> void:
	_spectating = enabled
	if enabled:
		_end_center.visible = false
		_end_dim.visible = false
		_set_settings_open(false)
		_reset_touch_states()
	if _weapon_label != null:
		_weapon_label.visible = (not _menu_open) and (not enabled)
	if _squad_box != null:
		_squad_box.visible = (not _menu_open) and (not enabled)
	if _spec_host_btn != null:
		_spec_host_btn.visible = MabarNet.is_online()
	if _spec_restart_btn != null:
		_spec_restart_btn.visible = not (MabarNet.is_online() and MabarNet.is_spectator)
	if _spec_bar != null:
		_spec_bar.visible = enabled and (not _menu_open)
		if enabled:
			_pop_in(_spec_bar)
	if target_text != "":
		set_spectator_target_info(target_text, accent)
	queue_redraw()

func set_spectator_cam_mode(mode: String) -> void:
	_spec_mode = mode
	_spec_touches.clear()
	_spec_pinch_dist = 0.0
	var idle_col := Color(0.16, 0.24, 0.40, 0.95)
	if _spec_host_btn != null:
		_spec_host_btn.visible = MabarNet.is_online()
		_recolor_btn(_spec_host_btn, Color(0.86, 0.62, 0.08, 0.98) if mode == "host" else idle_col)
	if _spec_free_btn != null:
		_recolor_btn(_spec_free_btn, Color(0.06, 0.62, 0.80, 0.98) if mode == "free" else idle_col)
	if _spec_zoom_out_btn != null:
		_spec_zoom_out_btn.visible = (mode == "free")
	if _spec_zoom_in_btn != null:
		_spec_zoom_in_btn.visible = (mode == "free")
	if _spec_tag_label != null:
		if mode == "host":
			_spec_tag_label.text = "MODE SPECTATOR  ·  🔒 KUNCI POV HOST (GESER LAYAR PUTAR KAMERA)"
		elif mode == "free":
			_spec_tag_label.text = "MODE SPECTATOR  ·  🗺️ FREE-CAM ARENA (GESER 1 JARI · PINCH / ± ZOOM)"
		else:
			_spec_tag_label.text = "MODE SPECTATOR  ·  👁️ IKUTI UNIT (GESER LAYAR PUTAR KAMERA)"

func set_spectator_target_info(target_text: String, accent: Color) -> void:
	if _spec_target_label == null:
		return
	_spec_target_label.text = target_text
	_restyle_pill(_spec_target_label, accent)

func set_muted(is_muted: bool) -> void:
	_mute_btn.text = "SFX: OFF" if is_muted else "SFX: ON"
	_recolor_btn(_mute_btn, Color(0.45, 0.18, 0.2, 0.92) if is_muted else Color(0.12, 0.38, 0.3, 0.92))

func set_bgm_muted(is_muted: bool) -> void:
	_bgm_btn.text = "BGM: OFF" if is_muted else "BGM: ON"
	_recolor_btn(_bgm_btn, Color(0.45, 0.18, 0.2, 0.92) if is_muted else Color(0.18, 0.34, 0.58, 0.92))

func update_radar(units_data: Array, crates_data: Array, player_pos: Vector2 = Vector2.ZERO, player_facing: Vector2 = Vector2(0.0, -1.0), npcs_data: Array = [], turrets_data: Array = []) -> void:
	_radar_units = units_data
	_radar_crates = crates_data
	_radar_npcs = npcs_data
	_radar_turrets = turrets_data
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
		"order":
			if _cmd_bar != null:
				_cmd_bar.cycle_next()
			else:
				order_toggled.emit()

func _is_point_in_spec_ui(pos: Vector2, vp: Vector2) -> bool:
	if _spec_bar != null and _spec_bar.visible and _spec_bar.get_global_rect().has_point(pos):
		return true
	if pos.x > vp.x - 86.0 and pos.y < 86.0:
		return true
	return false

func _input(event: InputEvent) -> void:
	if _menu_open or (_end_center != null and _end_center.visible):
		return
	var vp := get_viewport_rect().size
	if _spectating:
		if _settings_open:
			return
		if _spec_mode == "free":
			if event is InputEventScreenTouch:
				var ev := event as InputEventScreenTouch
				if ev.pressed:
					if not _is_point_in_spec_ui(ev.position, vp):
						_spec_touches[ev.index] = ev.position
						if _spec_touches.size() == 2:
							var pts: Array = _spec_touches.values()
							_spec_pinch_dist = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
				else:
					_spec_touches.erase(ev.index)
					if _spec_touches.size() < 2:
						_spec_pinch_dist = 0.0
			elif event is InputEventScreenDrag:
				var evd := event as InputEventScreenDrag
				if _spec_touches.has(evd.index):
					_spec_touches[evd.index] = evd.position
					if _spec_touches.size() == 1:
						spectate_free_pan.emit(evd.relative)
					elif _spec_touches.size() >= 2:
						var pts: Array = _spec_touches.values()
						var new_dist: float = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
						if _spec_pinch_dist > 1.0:
							spectate_free_zoom.emit((_spec_pinch_dist - new_dist) * 0.012)
						_spec_pinch_dist = new_dist
		else:
			if event is InputEventScreenTouch:
				var ev := event as InputEventScreenTouch
				if ev.pressed:
					if _cam_touch_id == -1 and not _is_point_in_spec_ui(ev.position, vp):
						_cam_touch_id = ev.index
				elif ev.index == _cam_touch_id:
					_cam_touch_id = -1
			elif event is InputEventScreenDrag:
				var evd := event as InputEventScreenDrag
				if evd.index == _cam_touch_id:
					camera_yaw_changed.emit(-evd.relative.x * 0.0055)
		return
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
			if _joy_touch_id == -1 and ev.position.x < vp.x * 0.46 and ev.position.y > vp.y * 0.34:
				_joy_touch_id = ev.index
				_update_joystick(ev.position)
			# 3. Drag di area layar bebas (kanan / tengah) -> geser rotasi kamera kiri-kanan ala BR!
			elif _cam_touch_id == -1 and not _settings_open and ev.position.y > vp.y * 0.14:
				_cam_touch_id = ev.index
		else:
			if ev.index == _joy_touch_id:
				_joy_touch_id = -1
				joystick_vector = Vector2.ZERO
				_joy_knob_pos = _joy_center
				queue_redraw()
			if ev.index == _cam_touch_id:
				_cam_touch_id = -1
			for b in _round_btns:
				if ev.index == b["touch_id"]:
					b["touch_id"] = -1
					b["pressed"] = false
					queue_redraw()
	elif event is InputEventScreenDrag:
		var evd := event as InputEventScreenDrag
		if evd.index == _joy_touch_id:
			_update_joystick(evd.position)
		elif evd.index == _cam_touch_id:
			camera_yaw_changed.emit(-evd.relative.x * 0.0055)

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

	# 1b. Peta kontur asli (bukit, danau, jalan) mengikuti pemain, terpotong lingkaran
	if _radar_tex != null:
		var seg := 48
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var uvs := PackedVector2Array()
		var px_scale := (r - 6.0) / _radar_range
		for si in range(seg):
			var sa := float(si) / float(seg) * TAU
			var rel := Vector2(cos(sa), sin(sa)) * (r - 2.0)
			var wpos := _radar_player_pos + rel / px_scale
			pts.append(c + rel)
			cols.append(Color(1, 1, 1, 0.62))
			uvs.append(Vector2((wpos.x + _radar_half.x) / (_radar_half.x * 2.0), (wpos.y + _radar_half.y) / (_radar_half.y * 2.0)))
		draw_polygon(pts, cols, uvs, _radar_tex)

	# 1c. Battle Royale: ring badai (merah) & zona aman berikutnya (putih)
	if _storm_on:
		_draw_radar_world_ring(_storm_c, _storm_r, Color(1.0, 0.28, 0.22, 0.95), 2.6)
		if _storm_nr > 0.0:
			_draw_radar_world_ring(_storm_nc, _storm_nr, Color(1.0, 1.0, 1.0, 0.85), 1.6)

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
	for bi in range(_radar_bases.size()):
		var bxz: Vector2 = _radar_bases[bi]
		var info := _world_to_radar_rel(bxz.x, bxz.y)
		var bp: Vector2 = info["pos"]
		var bcol: Color = _team_cols[clampi(bi, 0, _team_cols.size() - 1)]
		var sz := 4.8 if info["clamped"] else 6.4
		var diamond := PackedVector2Array([
			bp + Vector2(0, -sz),
			bp + Vector2(sz, 0),
			bp + Vector2(0, sz),
			bp + Vector2(-sz, 0),
		])
		draw_colored_polygon(diamond, bcol)
		draw_polyline(PackedVector2Array([diamond[0], diamond[1], diamond[2], diamond[3], diamond[0]]), Color(1, 1, 1, 0.85), 1.4)

	# 6. Crates (Golden always tracked; Health/Shield/Turbo color-coded; Bomb disguised as normal)
	for cr in _radar_crates:
		var info := _world_to_radar_rel(cr["x"], cr["z"])
		var cp: Vector2 = info["pos"]
		var ctype: String = String(cr.get("type", "golden" if cr["golden"] else "normal"))
		if ctype == "golden":
			var pr := 5.2 + sin(_radar_pulse) * 1.4
			draw_circle(cp, 3.8, Color(1.0, 0.92, 0.28))
			draw_arc(cp, pr, 0.0, TAU, 16, Color(1.0, 0.80, 0.12, 0.92), 1.5)
		elif ctype == "weapon":
			var wr := 4.6 + sin(_radar_pulse) * 1.2
			draw_circle(cp, 3.4, Color(1.0, 0.55, 0.12))
			draw_arc(cp, wr, 0.0, TAU, 14, Color(1.0, 0.9, 0.4, 0.9), 1.4)
		elif not info["clamped"]:
			if ctype == "health":
				draw_circle(cp, 3.2, Color(0.20, 0.98, 0.45))
			elif ctype == "shield":
				draw_circle(cp, 3.2, Color(0.18, 0.90, 1.0))
			elif ctype == "turbo":
				draw_circle(cp, 3.2, Color(0.96, 0.38, 1.0))
			else:
				draw_rect(Rect2(cp - Vector2(2.4, 2.4), Vector2(4.8, 4.8)), Color(0.98, 0.76, 0.18, 0.92), true)

	# 7. Ally & Enemy Units (enemies clamped to rim as threat indicators when far)
	for u in _radar_units:
		if u["player"]:
			continue
		var info := _world_to_radar_rel(u["x"], u["z"])
		var up: Vector2 = info["pos"]
		var ucol: Color = _team_cols[clampi(int(u["team"]), 0, _team_cols.size() - 1)]
		var rad := (4.8 if u["tank"] else 3.4) if info["clamped"] else (6.0 if u["tank"] else 4.2)
		draw_circle(up, rad, ucol)
		draw_arc(up, rad + 0.6, 0.0, TAU, 14, Color(1, 1, 1, 0.55), 1.0)
		if u["tank"]:
			draw_arc(up, rad + 2.0, 0.0, TAU, 16, Color(1.0, 0.86, 0.2), 1.6)

	# 7b. Neutral Arena NPCs (Boss = pulsing orange diamond, Cargo = cyan square, Thief = magenta dot)
	for n in _radar_npcs:
		var info := _world_to_radar_rel(n["x"], n["z"])
		var np: Vector2 = info["pos"]
		var nt: String = String(n.get("type", "cargo"))
		if nt == "boss":
			var pr := 5.8 + sin(_radar_pulse) * 1.5
			draw_circle(np, 4.4, Color(1.0, 0.42, 0.08))
			draw_arc(np, pr, 0.0, TAU, 16, Color(1.0, 0.72, 0.15, 0.95), 1.6)
		elif nt == "cargo":
			draw_rect(Rect2(np - Vector2(3.4, 3.4), Vector2(6.8, 6.8)), Color(0.15, 0.94, 1.0), true)
			draw_rect(Rect2(np - Vector2(3.4, 3.4), Vector2(6.8, 6.8)), Color(1, 1, 1, 0.8), false, 1.0)
		elif not info["clamped"]:
			draw_circle(np, 3.5, Color(0.96, 0.28, 0.96))

	# 7c. Team Auto-Turrets (small triangle markers inside radar)
	for tur in _radar_turrets:
		var info := _world_to_radar_rel(tur["x"], tur["z"])
		if info["clamped"]:
			continue
		var tp: Vector2 = info["pos"]
		var tc: Color = _team_cols[clampi(int(tur["team"]), 0, _team_cols.size() - 1)]
		var tri := PackedVector2Array([tp + Vector2(0, -3.8), tp + Vector2(3.5, 3.0), tp + Vector2(-3.5, 3.0)])
		draw_colored_polygon(tri, tc)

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
		var base_c := Color(col.r, col.g, col.b, 1.0)
		var press_off: float = 5.0 if is_down else 0.0
		var face_c: Vector2 = c + Vector2(0, press_off)

		# Cahaya menyala saat ditekan
		if is_down:
			draw_circle(c, r * 1.18, Color(base_c.r, base_c.g, base_c.b, 0.24))
		# Bayangan lembut + sisi tebal (efek extrude kaca 3D seragam dengan BR)
		draw_circle(c + Vector2(0, 12), r * 0.98, Color(0, 0, 0, 0.18))
		draw_circle(c + Vector2(0, 2.0 if is_down else 6.0), r, Color(base_c.r * 0.35, base_c.g * 0.35, base_c.b * 0.35, 0.62))
		# Permukaan kaca transparan + kubah gradasi 3D
		draw_circle(face_c, r, Color(base_c.r, base_c.g, base_c.b, 0.55 if is_down else 0.34))
		for k in range(1, 5):
			var kr: float = r * (1.0 - float(k) * 0.16)
			draw_circle(face_c + Vector2(0, -float(k) * 1.4), kr, Color(1, 1, 1, 0.035 + float(k) * 0.008))
		# Bevel 3D: terang di atas, gelap di bawah, & rim luar lembut
		draw_arc(face_c, r - 1.5, deg_to_rad(190.0), deg_to_rad(350.0), 24, Color(1, 1, 1, 0.80), 3.5, true)
		draw_arc(face_c, r - 1.5, deg_to_rad(10.0), deg_to_rad(170.0), 24, Color(0, 0, 0, 0.34), 3.5, true)
		var rim_c := base_c.lightened(0.45)
		draw_arc(face_c, r, 0.0, TAU, 40, Color(rim_c.r, rim_c.g, rim_c.b, 0.70), 2.0, true)
		# Kilau kaca (specular highlight)
		draw_arc(face_c, r * 0.72, deg_to_rad(205.0), deg_to_rad(320.0), 18, Color(1, 1, 1, 0.50), r * 0.10, true)

		# Ikon vektor tajam + bayangan lembut
		var sh := Color(0, 0, 0, 0.30)
		var ic := Color(1, 1, 1, 0.97)
		match b["id"]:
			"fire":
				_draw_icon_crosshair(face_c + Vector2(0, 2.5), r * 0.48, sh)
				_draw_icon_crosshair(face_c, r * 0.48, ic)
			"crate":
				_draw_icon_crate(face_c + Vector2(0, 2.5), r * 0.44, sh)
				_draw_icon_crate(face_c, r * 0.44, ic)
			"build":
				_draw_icon_build(face_c + Vector2(0, 2.5), r * 0.44, sh)
				_draw_icon_build(face_c, r * 0.44, ic)
			"switch":
				_draw_icon_switch(face_c + Vector2(0, 2.5), r * 0.44, sh)
				_draw_icon_switch(face_c, r * 0.44, ic)
			"order":
				if _ai_order_attack:
					var pulse_r := r + 5.0 + sin(_radar_pulse) * 2.5
					draw_arc(c, pulse_r, 0.0, TAU, 32, Color(1.0, 0.55, 0.20, 0.55), 2.2)
				_draw_icon_ai_order(face_c + Vector2(0, -1.0), r * 0.42, sh, _ai_order_attack)
				_draw_icon_ai_order(face_c + Vector2(0, -3.0), r * 0.42, ic, _ai_order_attack)
				_draw_order_badge(face_c + Vector2(0, r - 2.0), _ai_order_label, col)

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

func _draw_icon_ai_order(c: Vector2, s: float, col: Color, attack_mode: bool) -> void:
	if attack_mode:
		# Crossed tactical swords (Attack AI order)
		for sx in [-1.0, 1.0]:
			var tip := c + Vector2(sx * s * 0.85, -s * 0.85)
			var hilt := c + Vector2(-sx * s * 0.72, s * 0.72)
			draw_line(hilt, tip, col, 3.6)
			var g_mid := c + Vector2(-sx * s * 0.36, s * 0.36)
			var perp := Vector2(sx * s * 0.28, s * 0.28)
			draw_line(g_mid - perp, g_mid + perp, col, 3.0)
	else:
		# Tactical rally flag + small crate (Gather Crates AI order)
		var pole_top := c + Vector2(-s * 0.55, -s * 0.85)
		var pole_bot := c + Vector2(-s * 0.55, s * 0.82)
		draw_line(pole_top, pole_bot, col, 3.4)
		var flag_pts := PackedVector2Array([
			pole_top,
			c + Vector2(s * 0.80, -s * 0.42),
			c + Vector2(-s * 0.55, -s * 0.02),
		])
		draw_colored_polygon(flag_pts, col)
		# Small crate silhouette at bottom-right of flag
		var bx := c + Vector2(s * 0.35, s * 0.42)
		var bs := s * 0.38
		draw_rect(Rect2(bx - Vector2(bs, bs), Vector2(bs * 2.0, bs * 2.0)), Color(col.r, col.g, col.b, 0.25), true)
		draw_rect(Rect2(bx - Vector2(bs, bs), Vector2(bs * 2.0, bs * 2.0)), col, false, 2.4)

func _draw_order_badge(pos: Vector2, label_txt: String, accent: Color) -> void:
	var font := ThemeDB.fallback_font
	if font == null:
		return
	var tsz := font.get_string_size(label_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 11)
	var w := tsz.x + 14.0
	var h := 18.0
	var rect := Rect2(pos.x - w * 0.5, pos.y - h * 0.5, w, h)
	draw_rect(rect, Color(0.04, 0.07, 0.14, 0.92), true)
	draw_rect(rect, accent.lightened(0.25), false, 1.5)
	draw_string(font, Vector2(pos.x - tsz.x * 0.5, pos.y + tsz.y * 0.26), label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1))

func _draw() -> void:
	if _menu_open or (_end_center != null and _end_center.visible):
		return

	if not _spectating:
		# 1. Virtual Joystick Kaca 3D Transparan (Bottom-Left, seragam dengan BR)
		var jc: Vector2 = _joy_center
		var jr: float = _joy_radius
		draw_circle(jc + Vector2(0, 7), jr, Color(0, 0, 0, 0.16))
		draw_circle(jc, jr, Color(0.06, 0.10, 0.18, 0.22))
		draw_arc(jc, jr, 0.0, TAU, 56, Color(0.45, 0.90, 1.0, 0.50), 3.0, true)
		draw_arc(jc, jr * 0.62, 0.0, TAU, 40, Color(0.45, 0.90, 1.0, 0.18), 2.0, true)
		draw_arc(jc, jr - 3.0, deg_to_rad(200.0), deg_to_rad(340.0), 20, Color(1, 1, 1, 0.35), 3.0, true)
		for sgn in [-1.0, 1.0]:
			var tip: Vector2 = jc + Vector2(float(sgn) * jr * 0.80, 0.0)
			draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-float(sgn) * 12.0, -9.0), tip + Vector2(-float(sgn) * 12.0, 9.0)]), Color(1, 1, 1, 0.30))
		var kc: Vector2 = _joy_knob_pos
		draw_circle(kc + Vector2(0, 8), 33.0, Color(0, 0, 0, 0.22))
		draw_circle(kc + Vector2(0, 5), 33.0, Color(0.05, 0.30, 0.38, 0.55))
		draw_circle(kc, 33.0, Color(0.22, 0.88, 1.0, 0.34))
		draw_circle(kc, 24.0, Color(0.50, 0.95, 1.0, 0.16))
		draw_arc(kc, 33.0, 0.0, TAU, 32, Color(0.75, 0.97, 1.0, 0.85), 3.0, true)
		draw_arc(kc, 25.0, deg_to_rad(205.0), deg_to_rad(335.0), 16, Color(1, 1, 1, 0.55), 4.0, true)

		# 2. Circular Multi-Touch Action Buttons (Bottom-Right)
		if _end_center == null or not _end_center.visible:
			_draw_round_action_buttons()

	# 3. Futuristic Circular Player-Following Radar with N/S/W/E (Top-Right)
	_draw_futuristic_radar()

func update_hud(base_hp: Array, unit_counts: Array, weapon_name: String, ammo: int, order_attack: bool, xp: int = 0, armor_q: int = 0, weapon_q: int = 0) -> void:
	for t in range(_team_pills.size()):
		var hp_v: float = float(base_hp[t]) if t < base_hp.size() else 0.0
		var un_v: int = int(unit_counts[t]) if t < unit_counts.size() else 0
		var pill: Label = _team_pills[t]
		if hp_v <= 0.0:
			pill.text = Loc.f("hud.destroyed", [_team_names[t]], "%s: HANCUR")
		elif t == 0:
			pill.text = "%s: %d HP · 👤%d" % [_team_names[t], int(hp_v), un_v]
		else:
			# Musuh cukup pakai icon orang + jumlah anggota hidup
			pill.text = "%s  👤 %d" % [_team_names[t], un_v]
	var q_txt: String = ""
	if weapon_q > 0:
		q_txt += "  ·  SLOT %d/3" % weapon_q
	if armor_q > 0:
		q_txt += "  ·  ARMOR %d/3" % armor_q
	if weapon_name == "none":
		_weapon_label.text = "%s%s  ·  XP %d" % [Loc.t("hud.unarmed", "TANGAN"), q_txt, xp]
		_weapon_label.add_theme_color_override("font_color", Color(1, 1, 1))
	elif weapon_name == "tank":
		_weapon_label.text = "TANK (%d)%s  ·  XP %d" % [ammo, q_txt, xp]
		_weapon_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.2))
	else:
		_weapon_label.text = "%s (%d)%s  ·  XP %d" % [weapon_name.to_upper(), ammo, q_txt, xp]
		_weapon_label.add_theme_color_override("font_color", Color(0.4, 0.95, 1.0))
	_ai_order_attack = order_attack


func update_squad_status(alive_list: Array, respawn_queue: Array, respawn_timer: float, respawn_delay: float) -> void:
	if _squad_box == null or _squad_rows.is_empty():
		return
	var slot: int = 0
	# 1. Anggota skuad yang masih hidup (tampilkan peran, HP, XP & ikon senjata)
	for info in alive_list:
		if slot >= _squad_rows.size():
			break
		var lbl: Label = _squad_rows[slot]
		var is_me: bool = bool(info.get("is_player", false))
		var rname: String = "★ KAMU" if is_me else String(info.get("role", "UNIT")).to_upper().substr(0, 6)
		var hp_c: int = int(roundf(float(info.get("hp", 0.0))))
		var hp_m: int = maxi(1, int(roundf(float(info.get("max_hp", 100.0)))))
		var uxp: int = int(info.get("xp", 0))
		var w: String = String(info.get("weapon", "none"))
		var w_ico: String = "🪖" if w == "tank" else ("🚀" if w == "bazooka" else ("🔫" if w != "none" else "✋"))
		lbl.text = "%s %s · HP %d/%d · XP %d" % [w_ico, rname, hp_c, hp_m, uxp]
		var low_hp: bool = (float(hp_c) / float(hp_m)) < 0.35
		var col: Color = Color(0.95, 0.25, 0.25) if low_hp else (Color(1.0, 0.82, 0.20) if is_me else Color(0.24, 0.78, 1.0))
		_restyle_pill(lbl, col)
		lbl.visible = true
		slot += 1
	# 2. Anggota skuad yang mati & antre di queue respawn (tampilkan hitung mundur detik)
	for qi in range(respawn_queue.size()):
		if slot >= _squad_rows.size():
			break
		var lbl: Label = _squad_rows[slot]
		var qrole: String = String(respawn_queue[qi]).to_upper().substr(0, 6)
		var wait_s: int = maxi(1, int(ceilf(maxf(0.0, respawn_timer) + float(qi) * respawn_delay)))
		var qtag: String = "RESPAWN" if qi == 0 else ("ANTRI #%d" % (qi + 1))
		lbl.text = "⏳ %s %s · %ds" % [qtag, qrole, wait_s]
		_restyle_pill(lbl, Color(0.95, 0.45, 0.14))
		lbl.visible = true
		slot += 1
	while slot < _squad_rows.size():
		(_squad_rows[slot] as Label).visible = false
		slot += 1

func set_ai_order(cid: String) -> void:
	_ai_order_id = cid
	if _cmd_bar != null:
		_cmd_bar.set_active(cid)
		_cmd_bar.close()
		var info: Dictionary = _cmd_bar.get_active_info()
		_ai_order_label = String(info.get("label", "PETI"))
		_round_btns[4]["color"] = info.get("col", Color(0.10, 0.68, 0.56))
		_ai_order_attack = (cid == "attack" or cid == "raid")
		queue_redraw()

func show_banner(msg: String) -> void:
	_banner_label.text = Loc.tr_text(msg)
	_banner_label.visible = true
	var tw := create_tween()
	tw.tween_interval(2.0)
	tw.tween_callback(func(): _banner_label.visible = false)

# Tampilkan ringkasan hadiah pertandingan (+XP / RP / VP, streak, naik tier) di layar hasil
func set_match_rewards(info: Dictionary) -> void:
	if _end_reward == null:
		return
	var parts: Array = []
	parts.append("+%d XP" % int(info.get("xp_delta", 0)))
	var rp: int = int(info.get("rp_delta", 0))
	parts.append(("+%d RP" if rp >= 0 else "%d RP") % rp)
	parts.append("+%d VP" % int(info.get("vp_delta", 0)))
	var txt: String = "   ·   ".join(parts)
	if int(info.get("streak", 0)) >= 2:
		txt += "   ·   🔥 x%d" % int(info.get("streak", 0))
	if bool(info.get("mvp", false)):
		txt += "   ·   ⭐ MVP"
	if bool(info.get("tier_up", false)):
		txt += "   ·   ⬆ %s" % String(info.get("tier", "")).to_upper()
	if not bool(info.get("confirmed", false)):
		txt += "  (perkiraan)"
	_end_reward.text = txt
	_end_reward.visible = true
	if _end_stats != null:
		var s_parts: Array = []
		s_parts.append("K %d / D %d / A %d" % [int(info.get("kills", 0)), int(info.get("deaths", 0)), int(info.get("assists", 0))])
		var b_n: int = int(info.get("bases_destroyed", 0))
		var boss_n: int = int(info.get("boss_kills", 0))
		var obj_n: int = int(info.get("objectives", 0))
		if b_n > 0:
			s_parts.append("Markas %d" % b_n)
		if boss_n > 0:
			s_parts.append("Boss %d" % boss_n)
		if obj_n > 0 and b_n == 0 and boss_n == 0:
			s_parts.append("Objektif %d" % obj_n)
		var dur_s: int = int(info.get("duration_s", 0))
		if dur_s > 0:
			s_parts.append("%ds" % dur_s)
		_end_stats.text = "  ·  ".join(s_parts)
		_end_stats.visible = true
		if _end_stats_panel != null:
			_end_stats_panel.visible = true
	if _end_standings_box != null:
		for ch in _end_standings_box.get_children():
			ch.queue_free()
		var st_rows: Variant = info.get("match_standings", [])
		if st_rows is Array and not (st_rows as Array).is_empty():
			var sep := HSeparator.new()
			sep.modulate = Color(0.18, 0.88, 1.0, 0.45)
			sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_end_standings_box.add_child(sep)

			var shdr := Label.new()
			shdr.text = "KLASEMEN & PUSH RANK (4 TIM · 1 HUMAN vs 3 AI)"
			shdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			shdr.add_theme_font_size_override("font_size", 11)
			shdr.add_theme_color_override("font_color", Color(0.62, 0.92, 1.0))
			shdr.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.10))
			shdr.add_theme_constant_override("outline_size", 3)
			_end_standings_box.add_child(shdr)

			for row_v in (st_rows as Array):
				if not (row_v is Dictionary):
					continue
				var rd: Dictionary = row_v as Dictionary
				var pos: int = int(rd.get("placement", 4))
				var is_h: bool = bool(rd.get("is_human", false))
				var rnick: String = String(rd.get("nickname", "BOT")).substr(0, 13)
				var rk: int = int(rd.get("kills", 0))
				var rb: int = int(rd.get("bases_destroyed", 0))
				var rpa: int = int(rd.get("rp_after", 100))
				var rpd: int = int(rd.get("rp_delta", 0))
				var tup: bool = bool(rd.get("tier_up", false))
				var tag: String = "★" if is_h else "🤖"
				var d_str: String = ("+%d" % rpd) if rpd >= 0 else ("%d" % rpd)
				var up_str: String = " ⬆" if tup else ""
				var rl := Label.new()
				rl.text = "#%d %s %-12s · K%d B%d · %d RP (%s)%s" % [pos, tag, rnick, rk, rb, rpa, d_str, up_str]
				rl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				rl.add_theme_font_size_override("font_size", 13)
				var row_col: Color = COL_GOLD if is_h else (Color(0.62, 0.98, 0.72) if rpd > 0 else (Color(1.0, 0.62, 0.62) if rpd < 0 else Color(0.84, 0.90, 0.98)))
				rl.add_theme_color_override("font_color", row_col)
				rl.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.10))
				rl.add_theme_constant_override("outline_size", 3)
				_end_standings_box.add_child(rl)
			_end_standings_box.visible = true
			if _end_stats_panel != null:
				_end_stats_panel.visible = true
		else:
			_end_standings_box.visible = false

func show_match_result(title: String, can_spectate: bool = false, subtitle: String = "", restart_text: String = "Main lagi") -> void:
	if _end_reward != null:
		_end_reward.visible = false
	if _end_stats != null:
		_end_stats.visible = false
	if _end_standings_box != null:
		_end_standings_box.visible = false
	if _end_stats_panel != null:
		_end_stats_panel.visible = false
	_set_settings_open(false)
	_reset_touch_states()
	_spectating = false
	if _spec_bar != null:
		_spec_bar.visible = false
	_end_kicker.text = Loc.t("hud.base_lost", "Markas kamu telah hancur") if can_spectate else Loc.t("hud.match_done", "Pertandingan selesai")
	if subtitle != "":
		_end_kicker.text = subtitle
	_end_kicker.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_end_kicker.custom_minimum_size = Vector2(500, 0)
	if _restart_btn != null:
		_restart_btn.text = Loc.t("hud.play_again", restart_text) if restart_text == "Main lagi" else restart_text
	_end_title.text = Loc.tr_text(title)
	Loc.translate_tree(_end_center)
	var lost := title.contains("KALAH") or can_spectate
	var accent := COL_RED if lost else COL_GOLD
	_end_title.add_theme_color_override("font_color", accent)
	var esb := StyleBoxFlat.new()
	esb.bg_color = Color(0.03, 0.06, 0.12, 0.42)
	esb.set_corner_radius_all(20)
	esb.border_color = Color(accent.r, accent.g, accent.b, 0.78)
	esb.set_border_width_all(2)
	esb.content_margin_left = 20; esb.content_margin_right = 20
	esb.content_margin_top = 8; esb.content_margin_bottom = 10
	_end_panel.add_theme_stylebox_override("panel", esb)
	if _spectate_btn != null:
		_spectate_btn.visible = can_spectate
	# Bersihkan seluruh HUD pertandingan agar pose kemenangan 3D terang & bersih untuk screenshot!
	_team_grid.visible = false
	if _squad_box != null:
		_squad_box.visible = false
	_weapon_label.visible = false
	_settings_btn.visible = false
	_banner_label.visible = false
	if _cmd_bar != null:
		_cmd_bar.visible = false
	_end_dim.visible = false
	_end_center.visible = true
	_pop_in(_end_panel)
	queue_redraw()
