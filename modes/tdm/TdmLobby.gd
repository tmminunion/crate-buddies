extends VBoxContainer
# Lobi futuristik TEAM DEATHMATCH (4v4v4v4 — 4 Markas).
# Memakai logo gambar esports (`assets/sub/logo_tdm.png`), panggung 4 skuad berwarna futuristik
# (`SubWidgets.SquadStage` + label nama Player/BOT), pemilih arena geser (`SubWidgets.MapCarousel`),
# dan Menu Browser Mabar Room Terbuka + Spectator via Cloudflare Workers (`MabarNet`).

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const ACCENT: Color = Color(0.18, 0.86, 1.0)   # sama dengan accent di ModeRegistry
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
var _start_btn: Button = null
var _mabar_modal: Control = null
var _mabar_status: Label = null
var _mabar_name_in: LineEdit = null
var _mabar_code_in: LineEdit = null
var _mabar_rooms_box: VBoxContainer = null
var _mabar_roster: Label = null
var _mabar_role: String = "coop" # "coop" (satu tim) | "enemy" (lawan tim)
var _role_coop_btn: Button = null
var _role_enemy_btn: Button = null

func _ready() -> void:
	LobbyKit.mode_accent = ACCENT
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	MabarNet.status_changed.connect(_on_mabar_status)
	MabarNet.roster_updated.connect(_on_mabar_roster)
	MabarNet.room_config_updated.connect(_on_mabar_room_config)
	MabarNet.open_rooms_loaded.connect(_on_open_rooms_loaded)
	MabarNet.match_started.connect(_on_mabar_match_started)
	_build_ui()
	sync_state(_state)

func _build_ui() -> void:
	_mabar_btn = LobbyKit.hex_btn("◈ MABAR", Color(0.10, 0.70, 0.95), 16, Vector2(148, 48))
	_mabar_btn.pressed.connect(_toggle_mabar_modal)
	var _hdr_right: Array = [_mabar_btn]
	var head := LobbyKit.sub_header("tdm", "TEAM DEATHMATCH · 4v4v4v4", 30, _hdr_right, func(): back_requested.emit())
	add_child(head)
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	add_child(body)

	# KIRI: SQUAD KAMU - 4 PEMAIN (dengan label nama Player / BOT AI)
	var left := LobbyKit.hud_panel("SQUAD KAMU · 4 PEMAIN", ACCENT, [LobbyKit.pill("VS 3 TIM AI", UiTheme.COL_ORANGE, Color(1, 1, 1))])
	left.size_flags_stretch_ratio = 1.05
	body.add_child(left)
	_team_title = left.title_label
	var lcol: VBoxContainer = left.body

	_squad_stage = SubWidgets.SquadStage.new()
	_squad_stage.color_selected.connect(func(idx: int):
		_state["pc"] = idx
		_state["ec"] = TeamColors.enemy_for(idx)
		state_changed.emit(_state.duplicate())
		MabarNet.send_room_config(String(_state["map"]), String(_state["diff"]), idx)
	)
	lcol.add_child(_squad_stage)

	# KANAN: PILIH ARENA PERTEMPURAN + AI LEVEL + START
	var right := LobbyKit.hud_panel("PILIH ARENA PERTEMPURAN", ACCENT)
	right.size_flags_stretch_ratio = 1.0
	body.add_child(right)
	var rcol: VBoxContainer = right.body

	_map_carousel = SubWidgets.MapCarousel.new(MapLoader.list_ids())
	_map_carousel.map_selected.connect(func(k: String):
		_state["map"] = k
		state_changed.emit(_state.duplicate())
		MabarNet.send_room_config(k, String(_state["diff"]), int(_state["pc"]))
	)
	rcol.add_child(_map_carousel)

	var diff_bar := HBoxContainer.new()
	diff_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	diff_bar.add_theme_constant_override("separation", 10)
	rcol.add_child(diff_bar)
	diff_bar.add_child(UiTheme.label("AI LEVEL :", 15, UiTheme.COL_GOLD, 5))

	var seg := PanelContainer.new()
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seg.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.03, 0.08, 0.19, 0.72), 14, Color(LobbyKit.NEON.r, LobbyKit.NEON.g, LobbyKit.NEON.b, 0.45), 2, 0.0, 4))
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
			MabarNet.send_room_config(String(_state["map"]), k_cap, int(_state["pc"]))
		)
		diff_row.add_child(b)
		_diff_btns[key] = b

	_start_btn = LobbyKit.cta("⚔ START PERTANDINGAN »", LobbyKit.GOLD, 78.0, 26)
	var start: Button = _start_btn
	start.pressed.connect(func():
		var opts: Dictionary = {
			"mabar_room": MabarNet.room_code,
			"mabar_host": MabarNet.is_host,
			"mabar_spectator": MabarNet.is_spectator,
			"map": _state["map"],
			"diff": _state["diff"],
			"pc": _state["pc"],
			"ec": _state["ec"],
		} if MabarNet.is_online() else {}
		if MabarNet.is_online() and MabarNet.is_host:
			MabarNet.send_start(opts)
		if _mabar_modal != null:
			_mabar_modal.visible = false
		start_mode_requested.emit("tdm", opts)
	)
	rcol.add_child(start)

func sync_state(state: Dictionary) -> void:
	_state = state.duplicate()
	var pc: int = int(_state["pc"])
	var pp: Dictionary = TeamColors.palette(pc)
	if _team_title != null:
		_team_title.add_theme_color_override("font_color", Color(pp["glow"]).lightened(0.6))
	if _squad_stage != null:
		_squad_stage.set_team_color(pc)
	if _map_carousel != null:
		_map_carousel.set_selected(String(_state["map"]))
	for key in _diff_btns.keys():
		var on: bool = key == String(_state["diff"])
		LobbyKit.style_segment(_diff_btns[key], on, LobbyKit.GOLD)

func _toggle_mabar_modal() -> void:
	if _mabar_modal != null:
		_mabar_modal.visible = not _mabar_modal.visible
		if _mabar_modal.visible:
			_set_mabar_role(_mabar_role)
			MabarNet.fetch_open_rooms()
		return

	_mabar_modal = Control.new()
	_mabar_modal.top_level = true
	_mabar_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mabar_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_mabar_modal)

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.03, 0.09, 0.80)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mabar_modal.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 44)
	margin.add_theme_constant_override("margin_right", 44)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 26)
	_mabar_modal.add_child(margin)

	var card := LobbyKit.hud_panel("🌐 MENU MABAR · ROOM TERBUKA & SPECTATOR", LobbyKit.NEON)
	margin.add_child(card)
	var vb: VBoxContainer = card.body

	# Baris 1: Nama Player + Buat Room Terbuka + Refresh + Tutup
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	vb.add_child(top)
	top.add_child(UiTheme.label("NAMA:", 14, UiTheme.COL_GOLD, 3))
	_mabar_name_in = LineEdit.new()
	_mabar_name_in.text = MabarNet.player_name
	_mabar_name_in.max_length = 16
	_mabar_name_in.custom_minimum_size = Vector2(150, 42)
	_mabar_name_in.add_theme_font_size_override("font_size", 16)
	LobbyKit.style_input(_mabar_name_in, LobbyKit.NEON)
	top.add_child(_mabar_name_in)

	_role_coop_btn = LobbyKit.btn("🤝 CO-OP", Color(0.12, 0.72, 0.48), 14, Vector2(114, 42))
	_role_coop_btn.pressed.connect(func(): _set_mabar_role("coop"))
	top.add_child(_role_coop_btn)

	_role_enemy_btn = LobbyKit.btn("⚔ MUSUH", Color(0.88, 0.28, 0.28), 14, Vector2(114, 42))
	_role_enemy_btn.pressed.connect(func(): _set_mabar_role("enemy"))
	top.add_child(_role_enemy_btn)

	var create_b := LobbyKit.btn("+ BUAT ROOM TERBUKA", Color(0.14, 0.76, 0.42), 15, Vector2(0, 44))
	create_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	create_b.pressed.connect(func():
		var code: String = MabarNet.generate_room_code()
		_mabar_code_in.text = code
		DisplayServer.clipboard_set(code)
		MabarNet.connect_room(code, _mabar_name_in.text, int(_state["pc"]), false, String(_state["map"]), String(_state["diff"]), _mabar_role)
		get_tree().create_timer(0.8).timeout.connect(func(): MabarNet.fetch_open_rooms())
	)
	top.add_child(create_b)

	var ref_b := LobbyKit.btn("🔄 REFRESH", Color(0.12, 0.48, 0.82), 15, Vector2(126, 44))
	ref_b.pressed.connect(func(): MabarNet.fetch_open_rooms())
	top.add_child(ref_b)

	var close_b := LobbyKit.btn("✕ TUTUP", Color(0.32, 0.36, 0.48), 15, Vector2(106, 44))
	close_b.pressed.connect(func(): _mabar_modal.visible = false)
	top.add_child(close_b)

	_mabar_status = UiTheme.label("Status: Offline · AI — Pilih room terbuka di bawah atau buat room baru", 14, UiTheme.COL_CYAN, 3)
	vb.add_child(_mabar_status)

	# Daftar Room Terbuka (Scrollable)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)
	_mabar_rooms_box = VBoxContainer.new()
	_mabar_rooms_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mabar_rooms_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_mabar_rooms_box)

	# Baris bawah: Gabung Kode Manual + Spectator + Putuskan + Info Roster Aktif
	var bot := HBoxContainer.new()
	bot.add_theme_constant_override("separation", 8)
	vb.add_child(bot)
	_mabar_code_in = LineEdit.new()
	_mabar_code_in.placeholder_text = "Kode Room (6 angka, mis. 482915)"
	_mabar_code_in.max_length = 6
	_mabar_code_in.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_mabar_code_in.text_changed.connect(_on_mabar_code_changed)
	_mabar_code_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mabar_code_in.custom_minimum_size = Vector2(0, 44)
	_mabar_code_in.add_theme_font_size_override("font_size", 16)
	LobbyKit.style_input(_mabar_code_in, LobbyKit.GOLD)
	bot.add_child(_mabar_code_in)

	var join_b := LobbyKit.btn("GABUNG MAIN", Color(0.12, 0.56, 0.92), 15, Vector2(142, 44))
	join_b.pressed.connect(func():
		MabarNet.connect_room(_mabar_code_in.text, _mabar_name_in.text, int(_state["pc"]), false, String(_state["map"]), String(_state["diff"]), _mabar_role)
	)
	bot.add_child(join_b)

	var spec_b := LobbyKit.btn("👁 SPECTATOR", Color(0.54, 0.30, 0.88), 15, Vector2(138, 44))
	spec_b.pressed.connect(func():
		MabarNet.connect_room(_mabar_code_in.text, _mabar_name_in.text, int(_state["pc"]), true)
	)
	bot.add_child(spec_b)

	var leave_b := LobbyKit.btn("KELUAR ROOM", Color(0.76, 0.22, 0.26), 14, Vector2(126, 44))
	leave_b.pressed.connect(func():
		MabarNet.disconnect_room()
		MabarNet.fetch_open_rooms()
	)
	bot.add_child(leave_b)

	_mabar_roster = UiTheme.label("Skuad Aktif: belum terhubung ke room", 13, UiTheme.COL_TEXT, 3)
	vb.add_child(_mabar_roster)

	var poll_t := Timer.new()
	poll_t.wait_time = 4.0
	poll_t.autostart = true
	poll_t.one_shot = false
	poll_t.timeout.connect(func():
		if _mabar_modal != null and _mabar_modal.visible:
			MabarNet.fetch_open_rooms()
	)
	_mabar_modal.add_child(poll_t)

	MabarNet.fetch_open_rooms()

func _set_mabar_role(r: String) -> void:
	_mabar_role = "enemy" if r == "enemy" else "coop"
	MabarNet.mabar_role = _mabar_role
	if _role_coop_btn != null:
		LobbyKit.restyle_btn(_role_coop_btn, Color(0.14, 0.86, 0.56) if _mabar_role == "coop" else Color(0.10, 0.24, 0.24))
	if _role_enemy_btn != null:
		LobbyKit.restyle_btn(_role_enemy_btn, Color(0.95, 0.30, 0.30) if _mabar_role == "enemy" else Color(0.28, 0.12, 0.14))
	if _mabar_status != null:
		var mode_lbl: String = "MUSUH (Lawan Tim)" if _mabar_role == "enemy" else "CO-OP (Satu Tim)"
		_mabar_status.text = "Mode Mabar: %s — %s" % [mode_lbl, "Offline · AI" if not MabarNet.is_online() else "Room " + MabarNet.room_code]

func _on_open_rooms_loaded(rooms: Array) -> void:
	if _mabar_rooms_box == null:
		return
	for c in _mabar_rooms_box.get_children():
		c.queue_free()
	if rooms.is_empty():
		_mabar_rooms_box.add_child(UiTheme.label("Belum ada room terbuka saat ini. Klik '+ BUAT ROOM TERBUKA' untuk memulai!", 15, UiTheme.COL_MUTED, 3))
		return
	for r in rooms:
		if not (r is Dictionary):
			continue
		var code: String = String(r.get("code", "ROOM"))
		if String(r.get("mode", "tdm")) != "tdm":
			continue   # room Ludo (LudoMabar) tidak ditampilkan di lobi TDM
		var host_nm: String = String(r.get("hostName", "Host"))
		var map_nm: String = String(r.get("map", "island")).to_upper()
		var cnt: int = int(r.get("players", 1))
		var max_p: int = int(r.get("maxPlayers", 4))
		var specs: int = int(r.get("spectators", 0))
		if MabarNet.is_online() and code == MabarNet.room_code:
			cnt = maxi(cnt, MabarNet.peers.size())
			specs = maxi(specs, MabarNet.spectator_count)
		var in_m: bool = bool(r.get("inMatch", false))

		var row_p := PanelContainer.new()
		row_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_p.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.03, 0.09, 0.22, 0.90), 12, Color(0.18, 0.88, 1.0, 0.55), 2, 0.20, 10))
		_mabar_rooms_box.add_child(row_p)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		row_p.add_child(hb)

		var st_pill := LobbyKit.pill("SEDANG MAIN" if in_m else "LOBI", Color(0.92, 0.44, 0.14) if in_m else UiTheme.COL_GREEN, Color(1, 1, 1))
		hb.add_child(st_pill)

		var info := UiTheme.label("[%s]  %s  ·  Arena: %s  ·  Pemain: %d/%d  ·  👁 %d" % [code, host_nm, map_nm, cnt, max_p, specs], 15, Color(1, 1, 1), 3)
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info)

		var code_cap: String = code
		if cnt < max_p:
			var jb := LobbyKit.btn("GABUNG", Color(0.14, 0.74, 0.42), 14, Vector2(104, 38))
			jb.pressed.connect(func():
				_mabar_code_in.text = code_cap
				MabarNet.connect_room(code_cap, _mabar_name_in.text, int(_state["pc"]), false, String(_state["map"]), String(_state["diff"]), _mabar_role)
			)
			hb.add_child(jb)
		var sb := LobbyKit.btn("👁 TONTON", Color(0.54, 0.30, 0.88), 14, Vector2(114, 38))
		sb.pressed.connect(func():
			_mabar_code_in.text = code_cap
			MabarNet.connect_room(code_cap, _mabar_name_in.text, int(_state["pc"]), true)
		)
		hb.add_child(sb)

func _refresh_mabar_controls() -> void:
	var online: bool = MabarNet.is_online() and MabarNet.room_code != ""
	if _mabar_btn != null:
		if not online:
			_mabar_btn.text = "◈ MABAR"
			LobbyKit.restyle_btn(_mabar_btn, Color(0.10, 0.56, 0.88))
		elif MabarNet.is_spectator:
			_mabar_btn.text = "◉ " + MabarNet.room_code
			LobbyKit.restyle_btn(_mabar_btn, Color(0.54, 0.30, 0.88))
		elif MabarNet.is_host:
			_mabar_btn.text = "● " + MabarNet.room_code + " · HOST"
			LobbyKit.restyle_btn(_mabar_btn, Color(0.12, 0.74, 0.40))
		else:
			_mabar_btn.text = "● " + MabarNet.room_code
			LobbyKit.restyle_btn(_mabar_btn, Color(0.12, 0.74, 0.40))
	if _start_btn != null:
		if not online:
			_start_btn.text = "⚔ START PERTANDINGAN »"
			_start_btn.disabled = false
		elif MabarNet.is_spectator:
			_start_btn.text = "👁 MENUNGGU PERTANDINGAN..."
			_start_btn.disabled = true
		elif MabarNet.is_host:
			var cnt: int = maxi(1, MabarNet.peers.size())
			_start_btn.text = "⚔ START MABAR (%d/4) »" % cnt
			_start_btn.disabled = false
		else:
			_start_btn.text = "⏳ MENUNGGU HOST MULAI..."
			_start_btn.disabled = true

func _on_mabar_status(txt: String, _connected: bool) -> void:
	if _mabar_status != null:
		_mabar_status.text = "Status: " + txt
	_refresh_mabar_controls()
	if _mabar_modal != null and _mabar_modal.visible:
		MabarNet.fetch_open_rooms()

func _on_mabar_room_config(meta: Dictionary) -> void:
	if MabarNet.is_host:
		return
	var changed: bool = false
	if meta.has("map") and String(meta["map"]) != String(_state["map"]):
		_state["map"] = String(meta["map"])
		changed = true
	if meta.has("diff") and String(meta["diff"]) != String(_state["diff"]):
		_state["diff"] = String(meta["diff"])
		changed = true
	if meta.has("pc") and int(meta["pc"]) != int(_state["pc"]):
		_state["pc"] = int(meta["pc"])
		_state["ec"] = TeamColors.enemy_for(int(_state["pc"]))
		changed = true
	if changed:
		sync_state(_state)
		state_changed.emit(_state.duplicate())

func _on_mabar_roster(peers: Array, specs: int) -> void:
	# Perbarui 4 label nama di atas SquadStage (Player asli vs BOT AI)
	var slots: Array = []
	for i in range(4):
		slots.append({"text": "★ KAMU" if (i == 0 and not MabarNet.is_online()) else "BOT AI", "kind": "you" if (i == 0 and not MabarNet.is_online()) else "bot"})
	var summary: Array = []
	for p in peers:
		if p is Dictionary:
			var pid: int = int(p.get("peerId", 0))
			var nm: String = String(p.get("name", "Player"))
			var host_tag: bool = bool(p.get("isHost", false))
			var s_idx: int = clampi(pid - 1, 0, 3)
			var is_me: bool = (pid == MabarNet.peer_id and not MabarNet.is_spectator)
			slots[s_idx] = {
				"text": ("★ " + nm) if (is_me or host_tag) else ("● " + nm),
				"kind": "you" if is_me else "human",
			}
			var pcol: int = int(p.get("color", p.get("colorIdx", int(_state["pc"]))))
			var role_tag: String = " [HOST]" if host_tag else (" [MUSUH]" if (_mabar_role == "enemy" and pcol != int(_state["pc"])) else " [CO-OP]")
			summary.append("%s%s" % [nm, role_tag])
	if _squad_stage != null:
		_squad_stage.set_slot_labels(slots)
	if _mabar_roster != null:
		if summary.is_empty():
			_mabar_roster.text = "Skuad Aktif: belum terhubung ke room"
		else:
			_mabar_roster.text = "Skuad Room %s (%d/4): %s  |  👁 Spectator: %d" % [MabarNet.room_code, peers.size(), ", ".join(summary), specs]
	_refresh_mabar_controls()
	if _mabar_modal != null and _mabar_modal.visible:
		MabarNet.fetch_open_rooms()

# kolom kode room hanya menerima angka (tempel teks campur pun otomatis dibersihkan)
func _on_mabar_code_changed(t: String) -> void:
	var clean: String = MabarNet.digits_only(t)
	if clean != t and _mabar_code_in != null:
		_mabar_code_in.text = clean
		_mabar_code_in.caret_column = clean.length()

func _on_mabar_match_started(opts: Dictionary) -> void:
	if MabarNet.room_mode == "ludo":
		return   # `start` milik room Ludo — ditangani LudoLobby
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
