extends VBoxContainer
# SumoLobby.gd — Sub-lobi terisolasi untuk mode SUMO KNOCKBACK (Ring Menyusut · Dorong Jatuh).

const UiTheme = preload("res://scripts/UiTheme.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

var _slots: Array = [
	{"name": "KAMU", "status": "Pemain · Pesumo Utama", "is_ai": false},
	{"name": "REKAN 1", "status": "AI · Penyeruduk", "is_ai": true},
	{"name": "REKAN 2", "status": "AI · Penjaga Tengah", "is_ai": true},
	{"name": "REKAN 3", "status": "AI · Pemburu Pinggir", "is_ai": true},
]

var _state: Dictionary = {"map": MapLoader.DEFAULT_ID, "diff": "normal", "pc": 0, "ec": 1}
var _slot_avatars: Array = []
var _team_title: Label = null
var _swatches: Dictionary = {}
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
	var title := UiTheme.label("SUMO KNOCKBACK · DORONG JATUH", 26, Color(0.20, 0.94, 1.0), 9)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiTheme.pill("TANPA HP · RING OUT", Color(0.76, 0.16, 0.64), Color(1, 1, 1)))
	head.add_child(UiTheme.pill("60 DETIK", Color(0.10, 0.56, 0.86), Color(1, 1, 1)))

	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	add_child(body)

	var left := PanelContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.06
	left.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_PANEL, 24, Color(0.20, 0.94, 1.0), 4, 8, 16))
	body.add_child(left)
	left.add_child(_build_squad_col())

	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.18
	right.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_PANEL, 24, Color(0.96, 0.30, 0.76), 4, 8, 16))
	body.add_child(right)
	right.add_child(_build_config_col())

func _build_squad_col() -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_team_title = UiTheme.label("SKUAD KAMU · TIM BIRU", 20, Color(0.45, 0.85, 1.0), 6)
	vb.add_child(_team_title)

	var sw_row := HBoxContainer.new()
	sw_row.add_theme_constant_override("separation", 8)
	vb.add_child(sw_row)
	sw_row.add_child(UiTheme.label("Warna Tim:", 15, Color(0.86, 0.90, 0.98), 4))
	for ci in range(4):
		var b := Button.new()
		b.custom_minimum_size = Vector2(40, 34)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func():
			_state["pc"] = ci
			_state["ec"] = TeamColors.enemy_for(ci)
			sync_state(_state)
			state_changed.emit(_state.duplicate())
		)
		_swatches[ci] = b
		sw_row.add_child(b)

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
	rules.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.08, 0.12, 0.22, 0.92), 14, Color(0.20, 0.94, 1.0), 2, 4, 12))
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 4)
	rules.add_child(rv)
	rv.add_child(UiTheme.label("ATURAN SUMO KNOCKBACK", 15, Color(0.28, 0.96, 1.0), 5))
	rv.add_child(UiTheme.label("• Semua 16 petarung bertempur di Ring Sumo yang terus menyusut!", 13, Color(0.94, 0.94, 0.96), 3))
	rv.add_child(UiTheme.label("• Tidak ada mati HP — gunakan Bazooka & tabrakan untuk mementalkan lawan!", 13, Color(0.94, 0.94, 0.96), 3))
	rv.add_child(UiTheme.label("• Keluar garis ring = langsung RING OUT tanpa respawn!", 13, Color(1.0, 0.44, 0.72), 3))
	rv.add_child(UiTheme.label("• Tim terakhir yang bertahan di dalam ring = JUARA SUMO!", 13, UiTheme.COL_GOLD, 3))
	vb.add_child(rules)
	return vb

func _build_config_col() -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.add_child(UiTheme.label("PILIH ARENA RING", 18, UiTheme.COL_GOLD, 6))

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

	vb.add_child(UiTheme.label("TINGKAT KESULITAN AI", 16, Color(0.75, 0.88, 1.0), 5))
	var drow := HBoxContainer.new()
	drow.add_theme_constant_override("separation", 8)
	vb.add_child(drow)
	for pair in [["easy", "SANTAI"], ["normal", "STANDAR"], ["hard", "GANAS"]]:
		var dk: String = pair[0]
		var b := UiTheme.btn(String(pair[1]), Color(0.22, 0.28, 0.40), 15, Vector2(0, 42))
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

	var play := UiTheme.btn("🥋 MULAI SUMO KNOCKBACK", Color(0.10, 0.62, 0.86), 21, Vector2(0, 62))
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play.pressed.connect(func():
		start_mode_requested.emit("sumo", {})
	)
	vb.add_child(play)
	return vb

func sync_state(st: Dictionary) -> void:
	_state = st.duplicate()
	var pc: int = int(_state.get("pc", 0))
	var col: Color = TeamColors.palette(pc)["main"]
	if _team_title != null:
		_team_title.text = "SKUAD KAMU · TIM %s" % TeamColors.color_name(pc).to_upper()
		_team_title.add_theme_color_override("font_color", col.lightened(0.25))
	for av in _slot_avatars:
		av.add_theme_stylebox_override("panel", UiTheme.comic_box(col, 10, Color(1, 1, 1, 0.85), 2, 2, 0))
	for ci in _swatches.keys():
		var b: Button = _swatches[ci]
		var sc: Color = TeamColors.palette(int(ci))["main"]
		var sel: bool = (int(ci) == pc)
		b.add_theme_stylebox_override("normal", UiTheme.comic_box(sc, 10, Color(1, 1, 1) if sel else Color(0.15, 0.18, 0.26), 4 if sel else 2, 2, 0))
	var cur_map: String = String(_state.get("map", MapLoader.DEFAULT_ID))
	for mid in _map_cards.keys():
		var mb: Button = _map_cards[mid]
		var sel_m: bool = (String(mid) == cur_map)
		mb.add_theme_stylebox_override("normal", UiTheme.comic_box(
			Color(0.08, 0.24, 0.34) if sel_m else Color(0.13, 0.16, 0.25),
			14, Color(0.24, 0.94, 1.0) if sel_m else Color(0.30, 0.38, 0.52), 3 if sel_m else 2, 4, 8))
	var cur_diff: String = String(_state.get("diff", "normal"))
	for dk in _diff_btns.keys():
		var db: Button = _diff_btns[dk]
		var sel_d: bool = (String(dk) == cur_diff)
		db.add_theme_stylebox_override("normal", UiTheme.comic_box(
			Color(0.18, 0.52, 0.86) if sel_d else Color(0.16, 0.20, 0.30),
			12, UiTheme.COL_GOLD if sel_d else Color(0.30, 0.38, 0.52), 3 if sel_d else 2, 4, 6))
