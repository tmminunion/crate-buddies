extends VBoxContainer
# ZombieLobby.gd — Sub-lobi premium untuk mode ZOMBIE INFECTION (15 Survivor vs 1 Alpha Zombie).

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const ACCENT: Color = Color(0.32, 1.0, 0.38)   # sama dengan accent di ModeRegistry
const SubWidgets = preload("res://scripts/SubLobbyWidgets.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

var _slots: Array = [
	{"name": "KAMU", "status": "Survivor Utama", "is_ai": false, "zombie": false},
	{"name": "14 REKAN", "status": "Skuad Survivor AI", "is_ai": true, "zombie": false},
	{"name": "ALPHA ZOMBIE", "status": "Cepat · HP Tebal", "is_ai": true, "zombie": true},
	{"name": "INFEKSI", "status": "Korban Jadi Zombie", "is_ai": true, "zombie": true},
]

var _state: Dictionary = {"map": MapLoader.DEFAULT_ID, "diff": "normal", "pc": 0, "ec": 1}
var _duration_sec: int = 120
var _slot_avatars: Array = []
var _map_carousel: SubWidgets.MapCarousel = null
var _diff_btns: Dictionary = {}
var _dur_btns: Dictionary = {}

func _ready() -> void:
	LobbyKit.mode_accent = ACCENT
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_build_ui()
	sync_state(_state)

func _build_ui() -> void:
	var _hdr_right: Array = [LobbyKit.pill("15 vs 1 ALPHA", Color(0.14, 0.64, 0.24), Color(1, 1, 1)), LobbyKit.pill("BERTAHAN HIDUP", Color(0.78, 0.20, 0.26), Color(1, 1, 1))]
	var head := LobbyKit.sub_header("zombie", "ZOMBIE INFECTION · 15v1", 28, _hdr_right, func(): back_requested.emit())
	add_child(head)
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	add_child(body)

	var left := LobbyKit.hud_panel("TIM SURVIVOR · 15v1", ACCENT)
	left.size_flags_stretch_ratio = 1.06
	body.add_child(left)
	left.body.add_child(_build_squad_col())

	var right := LobbyKit.hud_panel("PILIH ARENA ZOMBIE", ACCENT)
	right.size_flags_stretch_ratio = 1.18
	body.add_child(right)
	right.body.add_child(_build_config_col())

func _build_config_col() -> Control:
	var rcol := VBoxContainer.new()
	rcol.add_theme_constant_override("separation", 10)
	rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rcol.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rcol.add_child(UiTheme.label("PILIH ARENA KARANTINA", 18, Color(0.45, 1.0, 0.50), 6))

	_map_carousel = SubWidgets.MapCarousel.new(MapLoader.list_ids(), 250.0)
	_map_carousel.map_selected.connect(func(k: String):
		_state["map"] = k
		state_changed.emit(_state.duplicate())
	)
	rcol.add_child(_map_carousel)

	var tbar := HBoxContainer.new()
	tbar.alignment = BoxContainer.ALIGNMENT_CENTER
	tbar.add_theme_constant_override("separation", 10)
	rcol.add_child(tbar)
	tbar.add_child(UiTheme.label("DURASI:", 15, UiTheme.COL_GOLD, 5))
	var tseg := PanelContainer.new()
	tseg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tseg.add_theme_stylebox_override("panel", LobbyKit.box(Color(0.03, 0.08, 0.19, 0.72), 18, UiTheme.COL_OUTLINE, 2, 4, 4))
	tbar.add_child(tseg)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 6)
	tseg.add_child(trow)
	for pair in [[120, "2 Menit"], [150, "2.5 Menit"]]:
		var b := Button.new()
		b.text = String(pair[1])
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(96, 40)
		b.add_theme_font_size_override("font_size", 15)
		var s_cap: int = int(pair[0])
		b.pressed.connect(func():
			_duration_sec = s_cap
			_refresh_dur_btns()
		)
		trow.add_child(b)
		_dur_btns[s_cap] = b

	var diff_bar := HBoxContainer.new()
	diff_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	diff_bar.add_theme_constant_override("separation", 10)
	rcol.add_child(diff_bar)
	diff_bar.add_child(UiTheme.label("LEVEL AI:", 15, UiTheme.COL_GOLD, 5))
	var seg := PanelContainer.new()
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seg.add_theme_stylebox_override("panel", LobbyKit.box(Color(0.03, 0.08, 0.19, 0.72), 18, UiTheme.COL_OUTLINE, 2, 4, 4))
	diff_bar.add_child(seg)
	var drow := HBoxContainer.new()
	drow.add_theme_constant_override("separation", 6)
	seg.add_child(drow)
	for key in UiTheme.DIFF_KEYS:
		var b := Button.new()
		b.text = String(UiTheme.DIFFS[key]["name"])
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(84, 40)
		b.add_theme_font_size_override("font_size", 15)
		var k_cap: String = key
		b.pressed.connect(func():
			_state["diff"] = k_cap
			sync_state(_state)
			state_changed.emit(_state.duplicate())
		)
		drow.add_child(b)
		_diff_btns[key] = b

	var start := LobbyKit.cta("☣ START ZOMBIE INFECTION »", Color(0.14, 0.80, 0.36), 68.0, 25)
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.pressed.connect(func():
		start_mode_requested.emit("zombie", {"duration_sec": _duration_sec})
	)
	rcol.add_child(start)
	return rcol

func _refresh_dur_btns() -> void:
	for sec in _dur_btns.keys():
		UiTheme.style_segment(_dur_btns[sec], int(sec) == _duration_sec, Color(0.28, 0.94, 0.40))

func _build_squad_col() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	col.add_child(top_bar)
	var ttl := UiTheme.label("SURVIVOR vs WABAH ZOMBIE", 19, UiTheme.COL_TEXT, 6)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(ttl)
	top_bar.add_child(UiTheme.pill("AMUNISI AUTO-ISI", Color(0.14, 0.56, 0.86), Color(1, 1, 1)))

	var z_frame := PanelContainer.new()
	z_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	z_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	z_frame.custom_minimum_size = Vector2(0, 220)
	z_frame.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.03, 0.10, 0.08, 0.96), 16, ACCENT, 2, 0.55, 2))
	col.add_child(z_frame)
	var z_clip := PanelContainer.new()
	z_clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	z_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	z_clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var z_csb := StyleBoxFlat.new()
	z_csb.bg_color = Color(0.04, 0.10, 0.08, 1.0)
	z_csb.set_corner_radius_all(12)
	z_clip.add_theme_stylebox_override("panel", z_csb)
	z_frame.add_child(z_clip)
	var z_tex := TextureRect.new()
	var z_path: String = "res://assets/sub/stage_zombie.jpg" if ResourceLoader.exists("res://assets/sub/stage_zombie.jpg") else "res://assets/squad/squad_3.jpg"
	if ResourceLoader.exists(z_path):
		z_tex.texture = load(z_path) as Texture2D
	z_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	z_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	z_tex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	z_tex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	z_clip.add_child(z_tex)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(grid)
	_slot_avatars.clear()
	for s in _slots:
		var is_me: bool = not bool(s["is_ai"])
		var is_z: bool = bool(s["zombie"])
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bcol: Color = Color(0.32, 0.98, 0.40) if is_z else (UiTheme.COL_GOLD if is_me else Color(0.20, 0.72, 1.0))
		card.add_theme_stylebox_override("panel", LobbyKit.box(Color(0.06, 0.15, 0.09, 0.88) if is_z else Color(0.04, 0.09, 0.20, 0.88), 12, bcol, 2, 4, 6))
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 2)
		card.add_child(v)
		v.add_child(UiTheme.label(String(s["name"]), 13, Color(0.45, 1.0, 0.50) if is_z else (UiTheme.COL_GOLD if is_me else UiTheme.COL_TEXT), 4))
		var st := UiTheme.label(String(s["status"]), 11, UiTheme.COL_MUTED)
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(st)
		grid.add_child(card)

	col.add_child(UiTheme.label("15 Survivor bersenjata melawan 1 Alpha Zombie cepat! Setiap Survivor yang tumbang langsung berubah jadi Zombie.", 13, UiTheme.COL_MUTED))
	return col

func _make_slot_card(s: Dictionary) -> PanelContainer:
	var is_me: bool = not bool(s["is_ai"])
	var is_z: bool = bool(s["zombie"])
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bcol: Color = Color(0.32, 0.98, 0.40) if is_z else (UiTheme.COL_GOLD if is_me else UiTheme.COL_OUTLINE)
	card.add_theme_stylebox_override("panel", LobbyKit.box(Color(0.08, 0.18, 0.10) if is_z else UiTheme.COL_CARD, 18, bcol, 4 if (is_me or is_z) else 3, 7, 8))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	var av := UiTheme.BuddyPortrait.new(92, 172, is_me, is_z)
	av.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(av)
	_slot_avatars.append({"av": av, "zombie": is_z})
	v.add_child(UiTheme.label(String(s["name"]), 16, Color(0.45, 1.0, 0.50) if is_z else (UiTheme.COL_GOLD if is_me else UiTheme.COL_TEXT), 5))
	var st := UiTheme.label(String(s["status"]), 12, UiTheme.COL_MUTED)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(st)
	return card

func sync_state(st: Dictionary) -> void:
	_state = st.duplicate()
	var pc: int = int(_state.get("pc", 0))
	var pp: Dictionary = TeamColors.palette(pc)
	for entry in _slot_avatars:
		var av = entry["av"]
		av.set_team_color_idx(3 if bool(entry["zombie"]) else pc)
	var cur_map: String = String(_state.get("map", MapLoader.DEFAULT_ID))
	if _map_carousel != null:
		_map_carousel.set_selected(String(_state["map"]))
	for k in _diff_btns.keys():
		UiTheme.style_segment(_diff_btns[k], String(k) == String(_state.get("diff", "normal")), UiTheme.DIFFS[k]["col"])
	_refresh_dur_btns()
