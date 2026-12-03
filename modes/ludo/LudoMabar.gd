extends Control
# LudoMabar.gd — modal MABAR (online) untuk lobi Ludo 3D (LM2 di LUDO_MABAR_PLAN.md).
# Kode room = 6 angka (sama dengan TDM). Room Ludo dibedakan dari TDM oleh server lewat parameter `mode=ludo`.
# Modal ini hanya mengurus koneksi room (buat / gabung / keluar / daftar room terbuka / daftar pemain).
# Tombol MULAI tetap tombol START di LudoLobby (hanya host); lobi yang memanggil MabarNet.send_start().

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const LudoNetScript = preload("res://scripts/LudoNet.gd")

signal closed

var color_idx: int = 0      # warna pilihan pemain (diisi lobi saat open)
var board_id: String = ""   # papan terpilih (dikirim sebagai metadata room)
var player_count: int = 4   # 2 (1v1 diagonal) | 4

var _name_in: LineEdit = null
var _code_in: LineEdit = null
var _status: Label = null
var _rooms_box: VBoxContainer = null
var _roster: Label = null
var _built: bool = false

func _ready() -> void:
	top_level = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	MabarNet.status_changed.connect(_on_status)
	MabarNet.roster_updated.connect(_on_roster)
	MabarNet.open_rooms_loaded.connect(_on_rooms)
	MabarNet.packet_received.connect(_on_packet)

func open(pc: int, board: String, count: int) -> void:
	color_idx = pc
	board_id = board
	player_count = count
	if not _built:
		_build()
	visible = true
	_on_roster(MabarNet.peers, MabarNet.spectator_count)
	MabarNet.fetch_open_rooms()

func close() -> void:
	visible = false
	closed.emit()

# ---------------------------------------------------------------- penugasan tim (statis, dipakai lobi saat host menekan MULAI)
# peers: roster MabarNet [{peerId, name, color, isHost}, ...]  ->  {peerId: tim 0..3}
# 2 pemain (1v1 diagonal): host = warna pilihannya, tamu = warna diagonalnya (+2).
# 4 pemain: warna pilihan bila masih bebas, bentrok -> warna bebas terkecil.
static func assign_teams(peers: Array, count: int) -> Dictionary:
	var ordered: Array = []
	for p in peers:
		if p is Dictionary:
			ordered.append(p)
	ordered.sort_custom(func(a, b): return int(a.get("peerId", 0)) < int(b.get("peerId", 0)))
	var out: Dictionary = {}
	if ordered.is_empty():
		return out
	if count <= 2:
		var host: Dictionary = ordered[0]
		for p in ordered:
			if bool(p.get("isHost", false)):
				host = p
		var host_team: int = clampi(int(host.get("color", 0)), 0, 3)
		out[int(host.get("peerId", 0))] = host_team
		for p in ordered:
			if int(p.get("peerId", 0)) != int(host.get("peerId", 0)):
				out[int(p.get("peerId", 0))] = (host_team + 2) % 4
				break
		return out
	var used: Dictionary = {}
	for p in ordered:
		var pref: int = clampi(int(p.get("color", 0)), 0, 3)
		var team: int = pref
		if used.has(team):
			for t in range(4):
				if not used.has(t):
					team = t
					break
		used[team] = true
		out[int(p.get("peerId", 0))] = team
	return out

# True bila jumlah pemain manusia melebihi kapasitas format (2 untuk 1v1, 4 untuk 4 pemain)
static func too_many(peers: Array, count: int) -> bool:
	var humans: int = 0
	for p in peers:
		if p is Dictionary:
			humans += 1
	return humans > (2 if count <= 2 else 4)

# ---------------------------------------------------------------- UI
func _build() -> void:
	_built = true
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.03, 0.09, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 44)
	margin.add_theme_constant_override("margin_right", 44)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 26)
	add_child(margin)

	var card := LobbyKit.hud_panel("MABAR LUDO 3D · ROOM ONLINE (2–4 PEMAIN)", LobbyKit.NEON)
	margin.add_child(card)
	var vb: VBoxContainer = card.body

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	vb.add_child(top)
	top.add_child(UiTheme.label("NAMA:", 14, UiTheme.COL_GOLD, 3))
	_name_in = LineEdit.new()
	_name_in.text = MabarNet.player_name
	_name_in.max_length = 16
	_name_in.custom_minimum_size = Vector2(170, 42)
	_name_in.add_theme_font_size_override("font_size", 16)
	LobbyKit.style_input(_name_in, LobbyKit.NEON)
	top.add_child(_name_in)

	var create_b := LobbyKit.btn("+ BUAT ROOM LUDO", Color(0.14, 0.76, 0.42), 15, Vector2(0, 44))
	create_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	create_b.pressed.connect(func():
		var code: String = LudoNetScript.make_room_code()
		_code_in.text = code
		DisplayServer.clipboard_set(code)
		_connect(code)
		get_tree().create_timer(0.8).timeout.connect(func(): MabarNet.fetch_open_rooms())
	)
	top.add_child(create_b)

	var ref_b := LobbyKit.btn("REFRESH", Color(0.12, 0.48, 0.82), 15, Vector2(116, 44))
	ref_b.pressed.connect(func(): MabarNet.fetch_open_rooms())
	top.add_child(ref_b)

	var close_b := LobbyKit.btn("TUTUP", Color(0.32, 0.36, 0.48), 15, Vector2(100, 44))
	close_b.pressed.connect(close)
	top.add_child(close_b)

	_status = UiTheme.label("Status: Offline — buat room baru atau pilih room terbuka di bawah", 14, UiTheme.COL_CYAN, 3)
	vb.add_child(_status)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)
	_rooms_box = VBoxContainer.new()
	_rooms_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rooms_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_rooms_box)

	var bot := HBoxContainer.new()
	bot.add_theme_constant_override("separation", 8)
	vb.add_child(bot)
	_code_in = LineEdit.new()
	_code_in.placeholder_text = "Kode Room (6 angka, mis. 482915)"
	_code_in.max_length = 6
	_code_in.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_code_in.text_changed.connect(_on_code_changed)
	_code_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_in.custom_minimum_size = Vector2(0, 44)
	_code_in.add_theme_font_size_override("font_size", 16)
	LobbyKit.style_input(_code_in, LobbyKit.GOLD)
	bot.add_child(_code_in)

	var join_b := LobbyKit.btn("GABUNG", Color(0.12, 0.56, 0.92), 15, Vector2(130, 44))
	join_b.pressed.connect(func():
		var code: String = _code_in.text.strip_edges()
		if not LudoNetScript.is_valid_code(code):
			_status.text = "Status: kode room harus 6 angka (mis. 482915)"
			return
		_connect(code)
	)
	bot.add_child(join_b)

	var leave_b := LobbyKit.btn("KELUAR ROOM", Color(0.76, 0.22, 0.26), 14, Vector2(130, 44))
	leave_b.pressed.connect(func():
		MabarNet.disconnect_room()
		MabarNet.fetch_open_rooms()
	)
	bot.add_child(leave_b)

	_roster = UiTheme.label("Pemain: belum terhubung ke room", 13, UiTheme.COL_TEXT, 3)
	_roster.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_roster)

	var poll_t := Timer.new()
	poll_t.wait_time = 4.0
	poll_t.autostart = true
	poll_t.one_shot = false
	poll_t.timeout.connect(func():
		if visible:
			MabarNet.fetch_open_rooms()
	)
	add_child(poll_t)

func _connect(code: String) -> void:
	# metadata room: papan terpilih sebagai "map"; peran "coop" (Ludo tidak memakai peran, tiap peer punya tim sendiri)
	MabarNet.connect_room(code, _name_in.text, color_idx, false, board_id, "normal", "coop", "ludo")

# kolom kode room hanya menerima angka (tempel teks campur pun otomatis dibersihkan)
func _on_code_changed(t: String) -> void:
	var clean: String = MabarNet.digits_only(t)
	if clean != t and _code_in != null:
		_code_in.text = clean
		_code_in.caret_column = clean.length()

# ---------------------------------------------------------------- umpan balik MabarNet
func _on_status(txt: String, _connected: bool) -> void:
	if _status != null:
		_status.text = "Status: " + txt

func _on_roster(peers: Array, _specs: int) -> void:
	if _roster == null:
		return
	if not MabarNet.is_online() or peers.is_empty():
		_roster.text = "Pemain: belum terhubung ke room"
		return
	var teams: Dictionary = assign_teams(peers, player_count)
	var parts: Array = []
	for p in peers:
		if not (p is Dictionary):
			continue
		var pid: int = int(p.get("peerId", 0))
		var nm: String = String(p.get("name", "Player"))
		var tag: String = " [HOST]" if bool(p.get("isHost", false)) else ""
		var me: String = "★ " if pid == MabarNet.peer_id else "● "
		var tm: int = int(teams.get(pid, -1))
		var col: String = TeamColors.color_name(tm).to_upper() if tm >= 0 else "?"
		parts.append("%s%s%s (%s)" % [me, nm, tag, col])
	var warn: String = ""
	if too_many(peers, player_count):
		warn = "  |  KELEBIHAN PEMAIN untuk format ini — ganti ke 4 PEMAIN"
	_roster.text = "Room %s (%d): %s%s" % [MabarNet.room_code, peers.size(), ", ".join(parts), warn]

func _on_rooms(rooms: Array) -> void:
	if _rooms_box == null:
		return
	for c in _rooms_box.get_children():
		c.queue_free()
	var shown: int = 0
	for r in rooms:
		if not (r is Dictionary):
			continue
		var code: String = String(r.get("code", ""))
		if String(r.get("mode", "tdm")) != "ludo":
			continue   # hanya room Ludo (room TDM punya lobinya sendiri)
		shown += 1
		var host_nm: String = String(r.get("hostName", "Host"))
		var cnt: int = int(r.get("players", 1))
		var max_p: int = int(r.get("maxPlayers", 4))
		var in_m: bool = bool(r.get("inMatch", false))
		if MabarNet.is_online() and code == MabarNet.room_code:
			cnt = maxi(cnt, MabarNet.peers.size())

		var row_p := PanelContainer.new()
		row_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_p.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.03, 0.09, 0.22, 0.90), 12, Color(0.18, 0.88, 1.0, 0.55), 2, 0.20, 10))
		_rooms_box.add_child(row_p)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		row_p.add_child(hb)
		hb.add_child(LobbyKit.pill("SEDANG MAIN" if in_m else "LOBI", Color(0.92, 0.44, 0.14) if in_m else UiTheme.COL_GREEN, Color(1, 1, 1)))
		var info := UiTheme.label("[%s]  %s  ·  Pemain: %d/%d" % [code, host_nm, cnt, max_p], 15, Color(1, 1, 1), 3)
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info)
		var code_cap: String = code
		if cnt < max_p and not in_m:
			var jb := LobbyKit.btn("GABUNG", Color(0.14, 0.74, 0.42), 14, Vector2(104, 38))
			jb.pressed.connect(func():
				_code_in.text = code_cap
				_connect(code_cap)
			)
			hb.add_child(jb)
	if shown == 0:
		_rooms_box.add_child(UiTheme.label("Belum ada room Ludo terbuka. Klik '+ BUAT ROOM LUDO' untuk memulai!", 15, UiTheme.COL_MUTED, 3))

func _on_packet(pkt: Dictionary) -> void:
	if visible and String(pkt.get("t", "")) == "ludo_color":
		_on_roster(MabarNet.peers, MabarNet.spectator_count)
