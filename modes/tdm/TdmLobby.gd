extends VBoxContainer
# Lobi futuristik TEAM DEATHMATCH (4v4v4v4 — 4 Markas).
# Memakai logo gambar esports (`assets/sub/logo_tdm.png`), panggung 4 skuad berwarna futuristik
# (`SubWidgets.SquadStage`), dan pemilih arena geser (`SubWidgets.MapCarousel`).

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const SubWidgets = preload("res://scripts/SubLobbyWidgets.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

var _state: Dictionary = {"map": MapLoader.DEFAULT_ID, "diff": "normal", "pc": 0, "ec": 1}
var _team_title: Label = null
var _squad_stage: SubWidgets.SquadStage = null
var _map_carousel: SubWidgets.MapCarousel = null
var _diff_btns: Dictionary = {}
var _mabar_btn: Button = null
var _mabar_modal: Control = null
var _mabar_status: Label = null
var _mabar_code_in: LineEdit = null
var _mabar_roster: Label = null

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	MabarNet.status_changed.connect(_on_mabar_status)
	MabarNet.roster_updated.connect(_on_mabar_roster)
	MabarNet.match_started.connect(func(opts: Dictionary):
		if _mabar_modal != null:
			_mabar_modal.visible = false
		if opts.has("map"):
			_state["map"] = String(opts["map"])
		if opts.has("diff"):
			_state["diff"] = String(opts["diff"])
		if opts.has("pc"):
			_state["pc"] = int(opts["pc"])
			_state["ec"] = TeamColors.enemy_for(int(_state["pc"]))
		sync_state(_state)
		state_changed.emit(_state.duplicate())
		start_mode_requested.emit("tdm", opts)
	)
	_build_ui()
	sync_state(_state)

func _build_ui() -> void:
	# 1. HEADER: BACK Kiri · Logo Gambar TEAM DEATHMATCH Tengah · Pill Status Kanan
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(head)

	var back := LobbyKit.btn("◀ BACK", Color(0.16, 0.46, 0.80), 17, Vector2(132, 48))
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func(): back_requested.emit())
	head.add_child(back)

	head.add_child(UiTheme.make_mode_logo("tdm", "TEAM DEATHMATCH · 4v4v4v4", 30))

	var pills := HBoxContainer.new()
	pills.add_theme_constant_override("separation", 8)
	pills.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(pills)
	_mabar_btn = LobbyKit.btn("🌐 MABAR", Color(0.10, 0.56, 0.88), 15, Vector2(124, 40))
	_mabar_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mabar_btn.pressed.connect(_toggle_mabar_modal)
	pills.add_child(_mabar_btn)
	pills.add_child(LobbyKit.pill("4v4v4v4", Color(0.08, 0.20, 0.44), UiTheme.COL_GOLD))

	# 2. BODY: Kiri Panggung Skuad 4 Pemain + Warna Tim | Kanan Carousel Arena Geser + Level AI + Start
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	add_child(body)

	# KIRI: SQUAD KAMU - 4 PEMAIN
	var left := LobbyKit.hud_panel("SQUAD KAMU · 4 PEMAIN", LobbyKit.NEON, [LobbyKit.pill("VS 3 TIM AI", UiTheme.COL_ORANGE, Color(1, 1, 1))])
	left.size_flags_stretch_ratio = 1.05
	body.add_child(left)
	_team_title = left.title_label
	var lcol: VBoxContainer = left.body

	_squad_stage = SubWidgets.SquadStage.new()
	_squad_stage.color_selected.connect(func(idx: int):
		_state["pc"] = idx
		_state["ec"] = TeamColors.enemy_for(idx)
		state_changed.emit(_state.duplicate())
	)
	lcol.add_child(_squad_stage)

	# KANAN: PILIH ARENA PERTEMPURAN (GESER / CAROUSEL) + LEVEL AI + START
	var right := LobbyKit.hud_panel("PILIH ARENA PERTEMPURAN", UiTheme.COL_GOLD)
	body.add_child(right)
	var rcol: VBoxContainer = right.body

	_map_carousel = SubWidgets.MapCarousel.new(MapLoader.list_ids())
	_map_carousel.map_selected.connect(func(k: String):
		_state["map"] = k
		state_changed.emit(_state.duplicate())
	)
	rcol.add_child(_map_carousel)

	# Baris Level AI
	var diff_bar := HBoxContainer.new()
	diff_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	diff_bar.add_theme_constant_override("separation", 10)
	rcol.add_child(diff_bar)
	diff_bar.add_child(UiTheme.label("AI LEVEL :", 15, UiTheme.COL_GOLD, 5))

	var seg := PanelContainer.new()
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seg.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.05, 0.10, 0.22), 16, Color(0.18, 0.88, 1.0, 0.55), 2, 0.2, 4))
	diff_bar.add_child(seg)
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 6)
	seg.add_child(diff_row)
	for key in UiTheme.DIFF_KEYS:
		var b := Button.new()
		b.text = String(UiTheme.DIFFS[key]["name"])
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(88, 42)
		b.add_theme_font_size_override("font_size", 17)
		var k_cap: String = key
		b.pressed.connect(func():
			_state["diff"] = k_cap
			state_changed.emit(_state.duplicate())
		)
		diff_row.add_child(b)
		_diff_btns[key] = b

	var start := LobbyKit.cta("⚔ START PERTANDINGAN »", UiTheme.COL_GOLD, 78, 28)
	start.pressed.connect(func():
		var opts: Dictionary = {"mabar_room": MabarNet.room_code, "mabar_host": MabarNet.is_host, "map": _state["map"], "diff": _state["diff"], "pc": _state["pc"], "ec": _state["ec"]} if MabarNet.is_online() else {}
		if MabarNet.is_online() and MabarNet.is_host:
			MabarNet.send_start(opts)
		start_mode_requested.emit("tdm", opts)
	)
	rcol.add_child(start)

func sync_state(state: Dictionary) -> void:
	_state = state.duplicate()
	var pc: int = int(_state["pc"])
	var pp: Dictionary = TeamColors.palette(pc)
	if _team_title != null:
		_team_title.add_theme_color_override("font_color", pp["glow"])
	if _squad_stage != null:
		_squad_stage.set_team_color(pc)
	if _map_carousel != null:
		_map_carousel.set_selected(String(_state["map"]))
	for key in _diff_btns.keys():
		var on: bool = key == String(_state["diff"])
		LobbyKit.style_segment(_diff_btns[key], on, UiTheme.COL_GOLD)

func _toggle_mabar_modal() -> void:
	if _mabar_modal != null:
		_mabar_modal.visible = not _mabar_modal.visible
		return
	_mabar_modal = Control.new()
	_mabar_modal.top_level = true
	_mabar_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mabar_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_mabar_modal)

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.03, 0.09, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mabar_modal.add_child(dim)

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mabar_modal.add_child(cc)

	var card := LobbyKit.hud_panel("🌐 MABAR ROOM · CLOUDFLARE", LobbyKit.NEON)
	card.custom_minimum_size = Vector2(540, 360)
	cc.add_child(card)
	var vb: VBoxContainer = card.body

	_mabar_status = UiTheme.label("Status: Offline · AI (siap buat/gabung room)", 15, UiTheme.COL_CYAN, 4)
	vb.add_child(_mabar_status)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 10)
	vb.add_child(row1)
	var create_b := LobbyKit.btn("+ BUAT ROOM", Color(0.14, 0.76, 0.42), 16, Vector2(0, 48))
	create_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	create_b.pressed.connect(func():
		var code: String = MabarNet.generate_room_code()
		_mabar_code_in.text = code
		DisplayServer.clipboard_set(code)
		MabarNet.connect_room(code, "Cup Buddy", int(_state.get("pc", 0)))
	)
	row1.add_child(create_b)

	var leave_b := LobbyKit.btn("PUTUSKAN", Color(0.76, 0.22, 0.26), 15, Vector2(130, 48))
	leave_b.pressed.connect(func(): MabarNet.disconnect_room())
	row1.add_child(leave_b)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	vb.add_child(row2)
	_mabar_code_in = LineEdit.new()
	_mabar_code_in.placeholder_text = "Masukkan Kode Room (mis. C482A)"
	_mabar_code_in.max_length = 10
	_mabar_code_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mabar_code_in.custom_minimum_size = Vector2(0, 46)
	_mabar_code_in.add_theme_font_size_override("font_size", 18)
	row2.add_child(_mabar_code_in)

	var join_b := LobbyKit.btn("GABUNG", Color(0.12, 0.56, 0.92), 16, Vector2(130, 46))
	join_b.pressed.connect(func():
		MabarNet.connect_room(_mabar_code_in.text, "Cup Buddy", int(_state.get("pc", 0)))
	)
	row2.add_child(join_b)

	_mabar_roster = UiTheme.label("Pemain di Room (0/4): belum terhubung", 14, UiTheme.COL_TEXT, 3)
	_mabar_roster.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_mabar_roster)

	var close_b := LobbyKit.btn("TUTUP", Color(0.22, 0.30, 0.46), 15, Vector2(0, 44))
	close_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_b.pressed.connect(func(): _mabar_modal.visible = false)
	vb.add_child(close_b)

func _on_mabar_status(txt: String, connected: bool) -> void:
	if _mabar_status != null:
		_mabar_status.text = "Status: " + txt
	if _mabar_btn != null:
		_mabar_btn.text = ("🌐 " + MabarNet.room_code) if (connected and MabarNet.room_code != "") else "🌐 MABAR"

func _on_mabar_roster(peers: Array) -> void:
	if _mabar_roster == null:
		return
	if peers.is_empty():
		_mabar_roster.text = "Pemain di Room (0/4): belum terhubung"
		return
	var lines: Array = ["Pemain di Room (%d/4):" % peers.size()]
	for p in peers:
		if p is Dictionary:
			var tag: String = " [HOST]" if bool(p.get("isHost", false)) else ""
			lines.append("• #%d %s%s" % [int(p.get("peerId", 0)), String(p.get("name", "Player")), tag])
	_mabar_roster.text = "\n".join(lines)

