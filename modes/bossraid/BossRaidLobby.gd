extends VBoxContainer
# BossRaidLobby.gd — Sub-lobi terisolasi untuk mode BOSS RAID (Co-op 4v1 Mega Titan).

const UiTheme = preload("res://scripts/UiTheme.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

var _slots: Array = [
	{"name": "KAMU", "status": "Pemain · Komandan Raid", "is_ai": false},
	{"name": "REKAN 1", "status": "AI · Heavy Gunner", "is_ai": true},
	{"name": "REKAN 2", "status": "AI · Bazooka Support", "is_ai": true},
	{"name": "REKAN 3", "status": "AI · Medic & Flanker", "is_ai": true},
]

var _state: Dictionary = {"map": MapLoader.DEFAULT_ID, "diff": "normal", "pc": 0, "ec": 1}
var _slot_avatars: Array = []
var _team_title: Label = null
var _map_cards: Dictionary = {}
var _diff_btns: Dictionary = {}

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_build_ui()
	sync_state(_state)

func _build_ui() -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	add_child(head)
	var back := UiTheme.btn("◀ Kembali", Color(0.28, 0.34, 0.48), 17, Vector2(142, 48))
	back.pressed.connect(func(): back_requested.emit())
	head.add_child(back)
	var title := UiTheme.label("BOSS RAID · TITAN HUNT 4v1", 26, Color(1.0, 0.36, 0.18), 9)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiTheme.pill("CO-OP 4v1", Color(0.76, 0.18, 0.14), Color(1, 1, 1)))
	head.add_child(UiTheme.pill("3 FASE BOSS", Color(0.56, 0.16, 0.78), Color(1, 1, 1)))

	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	add_child(body)

	var left := PanelContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.06
	left.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_PANEL, 24, Color(1.0, 0.36, 0.18), 4, 8, 16))
	body.add_child(left)
	left.add_child(_build_squad_col())

	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.18
	right.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_PANEL, 24, Color(0.86, 0.24, 0.92), 4, 8, 16))
	body.add_child(right)
	right.add_child(_build_config_col())

func _build_squad_col() -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_team_title = UiTheme.label("SKUAD RAID KAMU", 20, Color(0.45, 0.85, 1.0), 6)
	vb.add_child(_team_title)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(grid)
	for slot in _slots:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.11, 0.14, 0.24, 0.95), 14, Color(0.32, 0.42, 0.62), 2, 4, 10))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		card.add_child(hb)
		var av := Panel.new()
		av.custom_minimum_size = Vector2(40, 40)
		hb.add_child(av)
		_slot_avatars.append(av)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(tv)
		tv.add_child(UiTheme.label(String(slot["name"]), 15, Color(1, 1, 1), 5))
		tv.add_child(UiTheme.label(String(slot["status"]), 12, Color(0.76, 0.84, 0.96), 3))
		grid.add_child(card)

	var rules := PanelContainer.new()
	rules.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rules.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.18, 0.07, 0.08, 0.94), 14, Color(1.0, 0.36, 0.18), 2, 4, 12))
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 4)
	rules.add_child(rv)
	rv.add_child(UiTheme.label("3 FASE SERANGAN MEGA TITAN", 15, Color(1.0, 0.56, 0.30), 5))
	rv.add_child(UiTheme.label("• Fase 1 (100%–66%): Gelombang Gempa Kejut di sekitar Boss.", 13, Color(0.94, 0.94, 0.96), 3))
	rv.add_child(UiTheme.label("• Fase 2 (66%–33%): Sinar Laser Sapu berputar 360°!", 13, Color(0.94, 0.94, 0.96), 3))
	rv.add_child(UiTheme.label("• Fase 3 (<33%): Hujan Roket Meteor — hindari lingkaran merah!", 13, Color(0.94, 0.94, 0.96), 3))
	rv.add_child(UiTheme.label("• Kalahkan <75 dtk untuk meraih rating ★★★ SEMPURNA!", 13, UiTheme.COL_GOLD, 3))
	vb.add_child(rules)
	return vb

func _build_config_col() -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.add_child(UiTheme.label("PILIH ARENA BOSS", 18, UiTheme.COL_GOLD, 6))

	var mgrid := GridContainer.new()
	mgrid.columns = 2
	mgrid.add_theme_constant_override("h_separation", 10)
	mgrid.add_theme_constant_override("v_separation", 8)
	mgrid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(mgrid)
	for m in MapLoader.all_maps():
		var mid: String = String(m["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 56)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.text = "%s\n%s" % [String(m["name"]).to_upper(), String(m.get("theme", "Arena"))]
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 14)
		btn.pressed.connect(func():
			_state["map"] = mid
			sync_state(_state)
			state_changed.emit(_state.duplicate())
		)
		_map_cards[mid] = btn
		mgrid.add_child(btn)

	vb.add_child(UiTheme.label("TIER KEKUATAN BOSS", 16, Color(1.0, 0.56, 0.34), 5))
	var drow := HBoxContainer.new()
	drow.add_theme_constant_override("separation", 8)
	vb.add_child(drow)
	for pair in [["easy", "TIER I\n2400 HP"], ["normal", "TIER II\n3600 HP"], ["hard", "TIER III\n5000 HP"]]:
		var dk: String = pair[0]
		var b := UiTheme.btn(String(pair[1]), Color(0.24, 0.16, 0.24), 14, Vector2(0, 52))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			_state["diff"] = dk
			sync_state(_state)
			state_changed.emit(_state.duplicate())
		)
		_diff_btns[dk] = b
		drow.add_child(b)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sp)

	var play := UiTheme.btn("👹 MULAI BOSS RAID 4v1", Color(0.84, 0.20, 0.14), 21, Vector2(0, 62))
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play.pressed.connect(func():
		start_mode_requested.emit("bossraid", {"diff": String(_state.get("diff", "normal"))})
	)
	vb.add_child(play)
	return vb

func sync_state(st: Dictionary) -> void:
	_state = st.duplicate()
	var pc: int = int(_state.get("pc", 0))
	var col: Color = TeamColors.palette(pc)["main"]
	for av in _slot_avatars:
		av.add_theme_stylebox_override("panel", UiTheme.comic_box(col, 10, Color(1, 1, 1, 0.85), 2, 2, 0))
	var cur_map: String = String(_state.get("map", MapLoader.DEFAULT_ID))
	for mid in _map_cards.keys():
		var mb: Button = _map_cards[mid]
		var sel_m: bool = (String(mid) == cur_map)
		mb.add_theme_stylebox_override("normal", UiTheme.comic_box(
			Color(0.32, 0.12, 0.10) if sel_m else Color(0.13, 0.16, 0.25),
			14, Color(1.0, 0.42, 0.20) if sel_m else Color(0.30, 0.38, 0.52), 3 if sel_m else 2, 4, 8))
	var cur_diff: String = String(_state.get("diff", "normal"))
	for dk in _diff_btns.keys():
		var db: Button = _diff_btns[dk]
		var sel_d: bool = (String(dk) == cur_diff)
		db.add_theme_stylebox_override("normal", UiTheme.comic_box(
			Color(0.78, 0.18, 0.16) if sel_d else Color(0.16, 0.20, 0.30),
			12, UiTheme.COL_GOLD if sel_d else Color(0.30, 0.38, 0.52), 3 if sel_d else 2, 4, 6))
