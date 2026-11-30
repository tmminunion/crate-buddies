extends VBoxContainer
# ZombieLobby.gd — Sub-lobi terisolasi untuk mode ZOMBIE INFECTION (15 Survivor vs 1 Alpha Zombie).

const UiTheme = preload("res://scripts/UiTheme.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

var _state: Dictionary = {"map": MapLoader.DEFAULT_ID, "diff": "normal", "pc": 0, "ec": 1}
var _duration_sec: int = 120
var _map_cards: Dictionary = {}
var _diff_btns: Dictionary = {}
var _dur_btns: Dictionary = {}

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
	var title := UiTheme.label("ZOMBIE INFECTION · WABAH CUP", 26, Color(0.36, 1.0, 0.42), 9)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiTheme.pill("15 vs 1 ALPHA", Color(0.14, 0.62, 0.24), Color(1, 1, 1)))
	head.add_child(UiTheme.pill("BERTAHAN HIDUP", Color(0.76, 0.20, 0.26), Color(1, 1, 1)))

	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	add_child(body)

	var left := PanelContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.04
	left.add_theme_stylebox_override("panel", UiTheme.comic_box(Color(0.06, 0.14, 0.08, 0.96), 24, Color(0.30, 0.96, 0.38), 4, 8, 16))
	body.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	left.add_child(lv)
	lv.add_child(UiTheme.label("ATURAN WABAH ZOMBIE", 20, Color(0.45, 1.0, 0.50), 6))
	lv.add_child(UiTheme.label("• 15 Survivor bersenjata melawan 1 Alpha Zombie cepat.", 15, Color(0.92, 0.98, 0.92), 4))
	lv.add_child(UiTheme.label("• Setiap Survivor yang tumbang langsung berubah jadi ZOMBIE!", 15, Color(0.92, 0.98, 0.92), 4))
	lv.add_child(UiTheme.label("• Zombie yang ditembak mati akan bangkit lagi di pinggir arena.", 15, Color(0.92, 0.98, 0.92), 4))
	lv.add_child(UiTheme.label("• Bertahan hidup sampai timer habis = SURVIVOR MENANG!", 15, UiTheme.COL_GOLD, 4))
	lv.add_child(UiTheme.label("• Jika semua Survivor terinfeksi = WABAH ZOMBIE MENANG!", 15, Color(1.0, 0.42, 0.42), 4))

	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.18
	right.add_theme_stylebox_override("panel", UiTheme.comic_box(UiTheme.COL_PANEL, 24, Color(0.30, 0.96, 0.38), 4, 8, 16))
	body.add_child(right)
	right.add_child(_build_config_col())

func _build_config_col() -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.add_child(UiTheme.label("PILIH ARENA KARANTINA", 18, Color(0.45, 1.0, 0.50), 6))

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

	vb.add_child(UiTheme.label("DURASI BERTAHAN", 16, UiTheme.COL_GOLD, 5))
	var drow_t := HBoxContainer.new()
	drow_t.add_theme_constant_override("separation", 8)
	vb.add_child(drow_t)
	for pair in [[120, "2 MENIT"], [150, "2.5 MENIT"]]:
		var sec: int = int(pair[0])
		var b := UiTheme.btn(String(pair[1]), Color(0.20, 0.28, 0.24), 15, Vector2(0, 42))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			_duration_sec = sec
			_refresh_dur_btns()
		)
		_dur_btns[sec] = b
		drow_t.add_child(b)

	vb.add_child(UiTheme.label("KEGANASAN ZOMBIE", 16, Color(0.75, 0.88, 1.0), 5))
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

	var play := UiTheme.btn("🧟 MULAI ZOMBIE INFECTION", Color(0.14, 0.68, 0.26), 21, Vector2(0, 62))
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play.pressed.connect(func():
		start_mode_requested.emit("zombie", {"duration_sec": _duration_sec})
	)
	vb.add_child(play)
	return vb

func sync_state(st: Dictionary) -> void:
	_state = st.duplicate()
	var cur_map: String = String(_state.get("map", MapLoader.DEFAULT_ID))
	for mid in _map_cards.keys():
		var mb: Button = _map_cards[mid]
		var sel_m: bool = (String(mid) == cur_map)
		mb.add_theme_stylebox_override("normal", UiTheme.comic_box(
			Color(0.10, 0.30, 0.14) if sel_m else Color(0.13, 0.16, 0.25),
			14, Color(0.36, 1.0, 0.44) if sel_m else Color(0.30, 0.38, 0.52), 3 if sel_m else 2, 4, 8))
	var cur_diff: String = String(_state.get("diff", "normal"))
	for dk in _diff_btns.keys():
		var db: Button = _diff_btns[dk]
		var sel_d: bool = (String(dk) == cur_diff)
		db.add_theme_stylebox_override("normal", UiTheme.comic_box(
			Color(0.18, 0.52, 0.86) if sel_d else Color(0.16, 0.20, 0.30),
			12, UiTheme.COL_GOLD if sel_d else Color(0.30, 0.38, 0.52), 3 if sel_d else 2, 4, 6))
	_refresh_dur_btns()

func _refresh_dur_btns() -> void:
	for sec in _dur_btns.keys():
		var tb: Button = _dur_btns[sec]
		var sel: bool = (int(sec) == _duration_sec)
		tb.add_theme_stylebox_override("normal", UiTheme.comic_box(
			Color(0.14, 0.62, 0.26) if sel else Color(0.16, 0.20, 0.30),
			12, UiTheme.COL_GOLD if sel else Color(0.30, 0.38, 0.52), 3 if sel else 2, 4, 6))
