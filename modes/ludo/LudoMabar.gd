extends Control
# LudoMabar.gd — Halaman MABAR Online Estetik bergaya Kartu Neon Hybrid:
# 1) Hub Pilih Mode: Kartu Auto-Matchmaking (Main Cepat) + Kartu Room Teman (Buat/Gabung 6 angka) + Grid Kartu Room Terbuka
# 2) Ruang Tunggu 4 Kursi (Waiting Lobby): 4 Kartu Kursi Tim berwarna (Merah/Biru/Hijau/Kuning), Salin Kode, Countdown Matchmaking & Tombol Mulai Host.

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const LudoNetScript = preload("res://scripts/LudoNet.gd")
const LudoCatalog = preload("res://modes/ludo/LudoCatalog.gd")
const AvatarCatalog = preload("res://scripts/AvatarCatalog.gd")
const PlayerProfile = preload("res://scripts/PlayerProfile.gd")
const ToonKit = preload("res://scripts/ToonKit.gd")
const ToonStyle = preload("res://scripts/ToonStyle.gd")
const ToonSkin = preload("res://scripts/ToonSkin.gd")

signal closed
signal start_match_requested

const NEON: Color = Color(0.18, 0.88, 1.0)
const GOLD: Color = Color(1.0, 0.82, 0.20)
const EMERALD: Color = Color(0.16, 0.90, 0.56)
const MAGENTA: Color = Color(0.88, 0.34, 1.0)
const MATCH_COUNTDOWN_SEC: int = 10

var color_idx: int = 0      # warna pilihan pemain (diisi lobi saat open)
var board_id: String = ""   # papan terpilih (dikirim sebagai metadata room)
var player_count: int = 4   # 2 (1v1 diagonal) | 4

var _header_avatar: TextureRect = null
var _header_avatar_frame: PanelContainer = null
var _name_in: LineEdit = null
var _code_in: LineEdit = null
var _status: Label = null
var _hub_view: VBoxContainer = null
var _wait_view: VBoxContainer = null
var _rooms_grid: GridContainer = null
var _empty_rooms_lbl: Label = null
var _room_code_lbl: Label = null
var _room_role_lbl: Label = null
var _room_meta_lbl: Label = null
var _seat_cards: Array = []
var _start_btn: Button = null
var _wait_hint_lbl: Label = null
var _mm_btn: Button = null
var _mm_cancel_btn: Button = null

var _built: bool = false
var _quick_match_searching: bool = false
var _mm_countdown: int = -1
var _mm_timer: Timer = null

func _ready() -> void:
	z_index = 100
	z_as_relative = false
	top_level = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	MabarNet.status_changed.connect(_on_status)
	MabarNet.roster_updated.connect(_on_roster)
	MabarNet.open_rooms_loaded.connect(_on_rooms)
	MabarNet.packet_received.connect(_on_packet)

func open(pc: int, board: String, count: int, auto_match: bool = false) -> void:
	color_idx = pc
	board_id = board
	player_count = count
	if not _built:
		_build()
	visible = true
	_stop_mm_countdown()
	_refresh_header_avatar()
	_refresh_view_mode()
	_on_roster(MabarNet.peers, MabarNet.spectator_count)
	if auto_match and not (MabarNet.is_online() and MabarNet.room_mode == "ludo"):
		_on_quick_match_pressed()
	else:
		_quick_match_searching = false
		MabarNet.fetch_open_rooms()

func close() -> void:
	_quick_match_searching = false
	_stop_mm_countdown()
	visible = false
	closed.emit()

# ---------------------------------------------------------------- penugasan tim (statis, dipakai lobi saat host menekan MULAI)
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

static func too_many(peers: Array, count: int) -> bool:
	var humans: int = 0
	for p in peers:
		if p is Dictionary:
			humans += 1
	return humans > (2 if count <= 2 else 4)

# ---------------------------------------------------------------- UI BUILD
func _build() -> void:
	_built = true
	var bg_tex := TextureRect.new()
	bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://assets/ui/toon/bg.jpg"):
		bg_tex.texture = load("res://assets/ui/toon/bg.jpg") as Texture2D
	elif ResourceLoader.exists("res://assets/ludo/bg_sky_island.jpg"):
		bg_tex.texture = load("res://assets/ludo/bg_sky_island.jpg") as Texture2D
	add_child(bg_tex)

	var dim := ColorRect.new()
	dim.color = Color(0.12, 0.34, 0.78, 0.20)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var card := ToonKit.ToonPanel.new("MABAR ONLINE · 3D LUDO")
	ToonSkin.panel(card)
	margin.add_child(card)
	var vb: VBoxContainer = card.body
	vb.add_theme_constant_override("separation", 10)

	# --- HEADER BAR: Nama + Status + Refresh + Tutup ---
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	vb.add_child(top)

	_header_avatar_frame = PanelContainer.new()
	_header_avatar_frame.custom_minimum_size = Vector2(40, 40)
	_header_avatar_frame.add_theme_stylebox_override("panel", ToonStyle.sbox(ToonStyle.PANEL_DEEP, 20, ToonStyle.GOLD, 2, 3, 4))
	top.add_child(_header_avatar_frame)

	_header_avatar = TextureRect.new()
	_header_avatar.custom_minimum_size = Vector2(32, 32)
	_header_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_header_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_header_avatar.texture = AvatarCatalog.load_avatar(PlayerProfile.avatar_id())
	_header_avatar_frame.add_child(_header_avatar)

	top.add_child(UiTheme.label("NAMA:", 13, GOLD, 3))
	_name_in = LineEdit.new()
	_name_in.text = MabarNet.player_name
	_name_in.max_length = 16
	_name_in.custom_minimum_size = Vector2(170, 40)
	_name_in.add_theme_font_size_override("font_size", 15)
	_name_in.add_theme_stylebox_override("normal", ToonStyle.with_margins(ToonStyle.sbox(ToonStyle.PANEL_DEEP, 14, ToonStyle.PANEL_LIGHT, 2), 12.0, 4.0, 12.0, 4.0))
	_name_in.add_theme_stylebox_override("focus", ToonStyle.with_margins(ToonStyle.sbox(ToonStyle.PANEL_DEEP, 14, ToonStyle.GOLD, 2), 12.0, 4.0, 12.0, 4.0))
	_name_in.add_theme_color_override("font_color", Color(1, 1, 1))
	top.add_child(_name_in)

	_status = UiTheme.label("Siap mabar — pilih Main Cepat atau Room Teman", 13, Color(0.92, 0.97, 1.0), 3)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.clip_text = true
	top.add_child(_status)

	var ref_b := Button.new()
	ref_b.text = "REFRESH"
	ref_b.focus_mode = Control.FOCUS_NONE
	ref_b.custom_minimum_size = Vector2(106, 40)
	ToonStyle.style_button(ref_b, ToonStyle.kind_color("blue"), 13, 14)
	ref_b.pressed.connect(func(): MabarNet.fetch_open_rooms())
	top.add_child(ref_b)

	var close_b := Button.new()
	close_b.text = "TUTUP"
	close_b.focus_mode = Control.FOCUS_NONE
	close_b.custom_minimum_size = Vector2(94, 40)
	ToonStyle.style_button(close_b, ToonStyle.kind_color("red"), 13, 14)
	close_b.pressed.connect(close)
	top.add_child(close_b)

	# --- VIEW 1: HUB KARTU (2 Kartu Mode Besar + Grid Room Terbuka) ---
	_hub_view = VBoxContainer.new()
	_hub_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hub_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hub_view.add_theme_constant_override("separation", 12)
	vb.add_child(_hub_view)

	var mode_row := HBoxContainer.new()
	mode_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_row.add_theme_constant_override("separation", 12)
	_hub_view.add_child(mode_row)

	# KARTU 1: MAIN CEPAT (AUTO-MATCHMAKING)
	var mm_card := PanelContainer.new()
	mm_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mm_card.add_theme_stylebox_override("panel", ToonStyle.with_margins(ToonStyle.sbox(Color(0.06, 0.22, 0.60, 0.94), 20, Color(0.45, 0.88, 1.0, 0.80), 3, 5, 8), 16.0, 14.0, 16.0, 14.0))
	mode_row.add_child(mm_card)

	var mm_vb := VBoxContainer.new()
	mm_vb.add_theme_constant_override("separation", 8)
	mm_card.add_child(mm_vb)

	var mm_top := HBoxContainer.new()
	mm_top.add_theme_constant_override("separation", 8)
	mm_vb.add_child(mm_top)
	mm_top.add_child(ToonKit.ToonPill.new("AUTO-MATCH", ToonStyle.kind_color("green"), 12))
	var mm_title := UiTheme.label("MAIN CEPAT ONLINE", 17, Color(1, 1, 1), 3)
	mm_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mm_top.add_child(mm_title)

	var mm_desc := UiTheme.label("Otomatis masuk meja Ludo terbuka atau buka meja publik (countdown 10 dtk, slot kosong diisi AI).", 12, Color(0.76, 0.92, 0.96), 2)
	mm_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mm_vb.add_child(mm_desc)

	_mm_btn = Button.new()
	_mm_btn.text = "CARI LAWAN SEKARANG"
	_mm_btn.focus_mode = Control.FOCUS_NONE
	_mm_btn.custom_minimum_size = Vector2(0, 48)
	ToonStyle.style_button(_mm_btn, ToonStyle.kind_color("green"), 15, 18)
	_mm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mm_btn.pressed.connect(_on_quick_match_pressed)
	mm_vb.add_child(_mm_btn)

	# KARTU 2: ROOM BARENG TEMAN (BUAT / GABUNG KODE)
	var rm_card := PanelContainer.new()
	rm_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rm_card.add_theme_stylebox_override("panel", ToonStyle.with_margins(ToonStyle.sbox(Color(0.06, 0.22, 0.60, 0.94), 20, ToonStyle.GOLD, 3, 5, 8), 16.0, 14.0, 16.0, 14.0))
	mode_row.add_child(rm_card)

	var rm_vb := VBoxContainer.new()
	rm_vb.add_theme_constant_override("separation", 8)
	rm_card.add_child(rm_vb)

	var rm_top := HBoxContainer.new()
	rm_top.add_theme_constant_override("separation", 8)
	rm_vb.add_child(rm_top)
	rm_top.add_child(ToonKit.ToonPill.new("ROOM TEMAN", ToonStyle.kind_color("orange"), 12))
	var rm_title := UiTheme.label("BUAT / GABUNG KODE", 17, Color(1, 1, 1), 3)
	rm_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rm_top.add_child(rm_title)

	var code_row := HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 6)
	rm_vb.add_child(code_row)

	_code_in = LineEdit.new()
	_code_in.placeholder_text = "Kode 6 angka (mis. 482915)"
	_code_in.max_length = 6
	_code_in.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_code_in.text_changed.connect(_on_code_changed)
	_code_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_in.custom_minimum_size = Vector2(0, 42)
	_code_in.add_theme_font_size_override("font_size", 15)
	_code_in.add_theme_stylebox_override("normal", ToonStyle.with_margins(ToonStyle.sbox(ToonStyle.PANEL_DEEP, 14, ToonStyle.PANEL_LIGHT, 2), 12.0, 4.0, 12.0, 4.0))
	_code_in.add_theme_stylebox_override("focus", ToonStyle.with_margins(ToonStyle.sbox(ToonStyle.PANEL_DEEP, 14, ToonStyle.GOLD, 2), 12.0, 4.0, 12.0, 4.0))
	_code_in.add_theme_color_override("font_color", Color(1, 1, 1))
	code_row.add_child(_code_in)

	var join_b := Button.new()
	join_b.text = "GABUNG"
	join_b.focus_mode = Control.FOCUS_NONE
	join_b.custom_minimum_size = Vector2(98, 42)
	ToonStyle.style_button(join_b, ToonStyle.kind_color("blue"), 14, 14)
	join_b.pressed.connect(func():
		var code: String = _code_in.text.strip_edges()
		if not LudoNetScript.is_valid_code(code):
			_set_status("Kode room harus 6 angka (mis. 482915)")
			return
		_quick_match_searching = false
		_connect(code)
	)
	code_row.add_child(join_b)

	var create_b := Button.new()
	create_b.text = "+ BUAT ROOM BARU"
	create_b.focus_mode = Control.FOCUS_NONE
	create_b.custom_minimum_size = Vector2(0, 46)
	ToonStyle.style_button(create_b, ToonStyle.kind_color("gold"), 15, 18, Color(1, 1, 1), ToonStyle.GOLD_DK)
	create_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	create_b.pressed.connect(func():
		_quick_match_searching = false
		var code: String = LudoNetScript.make_room_code()
		_code_in.text = code
		DisplayServer.clipboard_set(code)
		_set_status("Room %s dibuat & kode disalin ke clipboard!" % code)
		_connect(code)
		get_tree().create_timer(0.8).timeout.connect(func(): MabarNet.fetch_open_rooms())
	)
	rm_vb.add_child(create_b)

	# DAFTAR ROOM TERBUKA (GRID KARTU 2 KOLOM)
	var list_hdr := UiTheme.label("MEJA LUDO TERBUKA (KLIK KARTU UNTUK GABUNG)", 13, ToonStyle.GOLD, 3)
	_hub_view.add_child(list_hdr)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hub_view.add_child(scroll)

	var list_wrap := VBoxContainer.new()
	list_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_wrap.add_theme_constant_override("separation", 8)
	scroll.add_child(list_wrap)

	_rooms_grid = GridContainer.new()
	_rooms_grid.columns = 2
	_rooms_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rooms_grid.add_theme_constant_override("h_separation", 10)
	_rooms_grid.add_theme_constant_override("v_separation", 10)
	list_wrap.add_child(_rooms_grid)

	_empty_rooms_lbl = UiTheme.label("Belum ada meja Ludo terbuka. Klik 'CARI LAWAN SEKARANG' atau '+ BUAT ROOM BARU'!", 14, Color(0.86, 0.94, 1.0), 3)
	_empty_rooms_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list_wrap.add_child(_empty_rooms_lbl)

	# --- VIEW 2: RUANG TUNGGU 4 KURSI (WAITING LOBBY ESTETIK) ---
	_wait_view = VBoxContainer.new()
	_wait_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wait_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_wait_view.add_theme_constant_override("separation", 12)
	_wait_view.visible = false
	vb.add_child(_wait_view)

	# Banner Kode Room Besar
	var banner := PanelContainer.new()
	banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	banner.add_theme_stylebox_override("panel", ToonStyle.with_margins(ToonStyle.sbox(ToonStyle.PANEL_DEEP, 18, ToonStyle.GOLD, 3, 5, 8), 16.0, 12.0, 16.0, 12.0))
	_wait_view.add_child(banner)

	var b_hb := HBoxContainer.new()
	b_hb.add_theme_constant_override("separation", 12)
	b_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	banner.add_child(b_hb)

	var b_left := VBoxContainer.new()
	b_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_hb.add_child(b_left)

	_room_code_lbl = UiTheme.label("ROOM 000000", 24, GOLD, 4)
	b_left.add_child(_room_code_lbl)

	_room_meta_lbl = UiTheme.label("Map: Cyber Sky Island · Format 4 Pemain", 13, Color(0.80, 0.92, 1.0), 2)
	b_left.add_child(_room_meta_lbl)

	_room_role_lbl = UiTheme.label("HOST", 14, EMERALD, 3)
	b_hb.add_child(_room_role_lbl)

	var copy_b := Button.new()
	copy_b.text = "SALIN KODE"
	copy_b.focus_mode = Control.FOCUS_NONE
	copy_b.custom_minimum_size = Vector2(132, 44)
	ToonStyle.style_button(copy_b, ToonStyle.kind_color("blue"), 14, 14)
	copy_b.pressed.connect(func():
		if MabarNet.room_code != "":
			DisplayServer.clipboard_set(MabarNet.room_code)
			_set_status("Kode room %s disalin! Bagikan ke temanmu." % MabarNet.room_code)
	)
	b_hb.add_child(copy_b)

	# 4 KARTU KURSI PEMAIN (MERAH, BIRU, HIJAU, KUNING)
	var seats_row := HBoxContainer.new()
	seats_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seats_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	seats_row.add_theme_constant_override("separation", 10)
	_wait_view.add_child(seats_row)

	_seat_cards.clear()
	for seat_i in range(4):
		var tc: Color = TeamColors.color_at(seat_i)
		var sc := PanelContainer.new()
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sc.add_theme_stylebox_override("panel", ToonStyle.with_margins(ToonStyle.sbox(Color(0.06, 0.22, 0.60, 0.94), 20, tc.lightened(0.15), 3, 5, 8), 12.0, 12.0, 12.0, 12.0))
		seats_row.add_child(sc)

		var sv := VBoxContainer.new()
		sv.alignment = BoxContainer.ALIGNMENT_CENTER
		sv.add_theme_constant_override("separation", 8)
		sc.add_child(sv)

		var team_pill_wrap := CenterContainer.new()
		sv.add_child(team_pill_wrap)
		var team_pill := LobbyKit.pill("TIM %s" % TeamColors.color_name(seat_i).to_upper(), tc.lightened(0.15), Color(0.04, 0.06, 0.12))
		team_pill_wrap.add_child(team_pill)

		# Bingkai Foto Profil / Buddy Avatar Estetik
		var av_center := CenterContainer.new()
		sv.add_child(av_center)

		var av_frame := PanelContainer.new()
		av_frame.custom_minimum_size = Vector2(92, 92)
		av_frame.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.04, 0.10, 0.24, 0.96), 46, tc.lightened(0.25), 3, 0.38, 6))
		av_center.add_child(av_frame)

		var av_tex := TextureRect.new()
		av_tex.custom_minimum_size = Vector2(78, 78)
		av_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		av_tex.texture = _buddy_avatar_for_seed(seat_i + 1)
		av_frame.add_child(av_tex)

		var nm_lbl := UiTheme.label("Bot %s" % TeamColors.color_name(seat_i), 16, Color(0.86, 0.93, 1.0), 3)
		nm_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm_lbl.clip_text = true
		sv.add_child(nm_lbl)

		var badge_wrap := CenterContainer.new()
		sv.add_child(badge_wrap)
		var badge_box := PanelContainer.new()
		badge_box.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.05, 0.12, 0.26, 0.90), 10, Color(tc.r, tc.g, tc.b, 0.50), 1, 0.12, 5))
		badge_wrap.add_child(badge_box)
		var badge_lbl := UiTheme.label("OTOMATIS BOT", 11, Color(0.72, 0.86, 0.98), 2)
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_box.add_child(badge_lbl)

		_seat_cards.append({
			"panel": sc,
			"color": tc,
			"avatar_frame": av_frame,
			"avatar_tex": av_tex,
			"name": nm_lbl,
			"badge_box": badge_box,
			"badge": badge_lbl,
		})

	# Bar Aksi Bawah Ruang Tunggu
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 10)
	act_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_wait_view.add_child(act_row)

	var leave_b := LobbyKit.btn("← KELUAR ROOM", Color(0.74, 0.22, 0.28), 14, Vector2(150, 48))
	leave_b.pressed.connect(func():
		_quick_match_searching = false
		_stop_mm_countdown()
		MabarNet.disconnect_room()
		_refresh_view_mode()
		MabarNet.fetch_open_rooms()
	)
	act_row.add_child(leave_b)

	_wait_hint_lbl = UiTheme.label("Slot kosong otomatis diisi Bot pintar saat mulai.", 13, Color(0.82, 0.92, 1.0), 2)
	_wait_hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wait_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	act_row.add_child(_wait_hint_lbl)

	_mm_cancel_btn = LobbyKit.btn("BATAL AUTO", Color(0.45, 0.36, 0.16), 13, Vector2(118, 48))
	_mm_cancel_btn.visible = false
	_mm_cancel_btn.pressed.connect(func():
		_stop_mm_countdown()
		_set_status("Countdown dibatalkan. Klik MULAI kapan saja.")
	)
	act_row.add_child(_mm_cancel_btn)

	_start_btn = LobbyKit.cta("▶ MULAI PERTANDINGAN", EMERALD, 48.0, 16)
	_start_btn.custom_minimum_size = Vector2(240, 48)
	_start_btn.pressed.connect(func():
		_stop_mm_countdown()
		visible = false
		start_match_requested.emit()
	)
	act_row.add_child(_start_btn)

	# Timer polling daftar room terbuka
	var poll_t := Timer.new()
	poll_t.wait_time = 4.0
	poll_t.autostart = true
	poll_t.one_shot = false
	poll_t.timeout.connect(func():
		if visible and not MabarNet.is_online():
			MabarNet.fetch_open_rooms()
	)
	add_child(poll_t)

	# Timer countdown 1 detik untuk Auto-Matchmaking
	_mm_timer = Timer.new()
	_mm_timer.wait_time = 1.0
	_mm_timer.one_shot = false
	_mm_timer.timeout.connect(_on_mm_tick)
	add_child(_mm_timer)

func _refresh_header_avatar() -> void:
	if _header_avatar != null:
		_header_avatar.texture = AvatarCatalog.load_avatar(PlayerProfile.avatar_id())
	if _header_avatar_frame != null:
		_header_avatar_frame.add_theme_stylebox_override(
			"panel",
			LobbyKit.neon_box(Color(0.04, 0.10, 0.24, 0.96), 20, AvatarCatalog.frame_color(PlayerProfile.frame_id()), 2, 0.30, 3)
		)

func _buddy_avatar_for_seed(seed_val: int) -> Texture2D:
	var pool: Array = AvatarCatalog.default_unlocked_ids()
	if pool.is_empty():
		return AvatarCatalog.load_avatar(PlayerProfile.DEFAULT_AVATAR)
	var idx: int = absi(seed_val) % pool.size()
	return AvatarCatalog.load_avatar(String(pool[idx]))

func _set_status(txt: String) -> void:
	if _status != null:
		_status.text = txt

func _refresh_view_mode() -> void:
	var in_room: bool = MabarNet.is_online() and MabarNet.room_mode == "ludo"
	if _hub_view != null:
		_hub_view.visible = not in_room
	if _wait_view != null:
		_wait_view.visible = in_room
	if in_room:
		if _room_code_lbl != null:
			_room_code_lbl.text = "ROOM %s" % MabarNet.room_code
		if _room_meta_lbl != null:
			var btitle: String = LudoCatalog.get_board_title(board_id) if board_id != "" else "Cyber Sky Island"
			_room_meta_lbl.text = "Map: %s  ·  Format %d Pemain" % [btitle, player_count]
		if _room_role_lbl != null:
			_room_role_lbl.text = "👑 HOST" if MabarNet.is_host else "🎮 TAMU"
			_room_role_lbl.add_theme_color_override("font_color", GOLD if MabarNet.is_host else NEON)
		if _start_btn != null:
			_start_btn.visible = MabarNet.is_host
			_start_btn.disabled = too_many(MabarNet.peers, player_count)

# ---------------------------------------------------------------- AUTO-MATCHMAKING
func _on_quick_match_pressed() -> void:
	_quick_match_searching = true
	_set_status("⚡ Mencari meja Ludo terbuka...")
	MabarNet.fetch_open_rooms()

func _start_mm_countdown() -> void:
	_mm_countdown = MATCH_COUNTDOWN_SEC
	if _mm_cancel_btn != null:
		_mm_cancel_btn.visible = true
	if _mm_timer != null and _mm_timer.is_stopped():
		_mm_timer.start()
	_update_mm_hint()

func _stop_mm_countdown() -> void:
	_mm_countdown = -1
	if _mm_timer != null and not _mm_timer.is_stopped():
		_mm_timer.stop()
	if _mm_cancel_btn != null:
		_mm_cancel_btn.visible = false
	if _wait_hint_lbl != null:
		_wait_hint_lbl.text = "Slot kosong otomatis diisi Bot pintar saat mulai."

func _update_mm_hint() -> void:
	if _wait_hint_lbl != null and _mm_countdown >= 0:
		_wait_hint_lbl.text = "⚡ Auto-Match: mulai otomatis dalam %d detik (atau klik MULAI sekarang)..." % _mm_countdown

func _on_mm_tick() -> void:
	if not visible or not MabarNet.is_online() or not MabarNet.is_host:
		_stop_mm_countdown()
		return
	if MabarNet.peers.size() >= player_count:
		_stop_mm_countdown()
		visible = false
		start_match_requested.emit()
		return
	_mm_countdown -= 1
	if _mm_countdown <= 0:
		_stop_mm_countdown()
		visible = false
		start_match_requested.emit()
		return
	_update_mm_hint()

func _connect(code: String) -> void:
	MabarNet.connect_room(code, _name_in.text, color_idx, false, board_id, "normal", "coop", "ludo")

func _on_code_changed(t: String) -> void:
	var clean: String = MabarNet.digits_only(t)
	if clean != t and _code_in != null:
		_code_in.text = clean
		_code_in.caret_column = clean.length()

# ---------------------------------------------------------------- CALLBACKS MABARNET
func _on_status(txt: String, _connected: bool) -> void:
	_set_status(txt)
	_refresh_view_mode()

func _on_roster(peers: Array, _specs: int) -> void:
	_refresh_view_mode()
	if _seat_cards.size() < 4:
		return
	var teams: Dictionary = assign_teams(peers, player_count)
	var by_team: Dictionary = {}
	for p in peers:
		if p is Dictionary:
			var pid: int = int(p.get("peerId", 0))
			var tm: int = int(teams.get(pid, -1))
			if tm >= 0:
				by_team[tm] = p

	var host_team: int = 0
	for p in peers:
		if p is Dictionary and bool(p.get("isHost", false)):
			host_team = int(teams.get(int(p.get("peerId", 0)), 0))
			break
	var active_2p: Array = [host_team, (host_team + 2) % 4]

	for seat_i in range(4):
		var sc_d: Dictionary = _seat_cards[seat_i] as Dictionary
		var panel: PanelContainer = sc_d["panel"] as PanelContainer
		var tc: Color = sc_d["color"] as Color
		var av_frame: PanelContainer = sc_d["avatar_frame"] as PanelContainer
		var av_tex: TextureRect = sc_d["avatar_tex"] as TextureRect
		var nm_l: Label = sc_d["name"] as Label
		var bg_box: PanelContainer = sc_d["badge_box"] as PanelContainer
		var bg_l: Label = sc_d["badge"] as Label

		var inactive_2p: bool = (player_count <= 2 and not active_2p.has(seat_i))
		if inactive_2p:
			panel.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.02, 0.04, 0.09, 0.65), 18, Color(0.25, 0.30, 0.42, 0.35), 1, 0.05, 12))
			av_frame.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.03, 0.05, 0.10, 0.70), 46, Color(0.28, 0.34, 0.46, 0.40), 2, 0.06, 6))
			av_tex.texture = _buddy_avatar_for_seed(seat_i + 1)
			av_tex.modulate = Color(0.45, 0.50, 0.60, 0.35)
			nm_l.text = "Nonaktif"
			bg_box.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.04, 0.06, 0.12, 0.75), 10, Color(0.30, 0.36, 0.48, 0.45), 1, 0.05, 5))
			bg_l.text = "MODE 1v1"
			bg_l.add_theme_color_override("font_color", UiTheme.COL_MUTED)
		elif by_team.has(seat_i):
			var p: Dictionary = by_team[seat_i] as Dictionary
			var pid: int = int(p.get("peerId", 0))
			var is_h: bool = bool(p.get("isHost", false))
			var is_me: bool = (pid == MabarNet.peer_id)
			var pname: String = String(p.get("name", "Pemain"))
			panel.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(tc.r * 0.22 + 0.04, tc.g * 0.22 + 0.06, tc.b * 0.22 + 0.12, 0.96), 18, tc.lightened(0.32), 3, 0.48, 12))
			var frame_col: Color = AvatarCatalog.frame_color(PlayerProfile.frame_id()) if is_me else (GOLD if is_h else tc.lightened(0.35))
			av_frame.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.05, 0.12, 0.28, 0.98), 46, frame_col, 3, 0.50, 6))
			var peer_av_id: String = String(p.get("avatar_id", "")).strip_edges()
			if is_me:
				av_tex.texture = AvatarCatalog.load_avatar(PlayerProfile.avatar_id())
			elif peer_av_id != "":
				av_tex.texture = AvatarCatalog.load_avatar(peer_av_id)
			else:
				av_tex.texture = _buddy_avatar_for_seed(pid + pname.hash())
			av_tex.modulate = Color(1.0, 1.0, 1.0, 1.0)
			nm_l.text = ("%s (Lv.%d)" % [pname, PlayerProfile.level()]) if is_me else pname
			var b_col: Color = GOLD if is_h else EMERALD
			bg_box.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(b_col.r * 0.18, b_col.g * 0.18, b_col.b * 0.18, 0.92), 10, b_col, 1, 0.26, 5))
			bg_l.text = "👑 HOST · KAMU" if (is_h and is_me) else ("👑 HOST" if is_h else ("⭐ KAMU · SIAP" if is_me else "✓ SIAP"))
			bg_l.add_theme_color_override("font_color", b_col.lightened(0.25))
		else:
			panel.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.03, 0.08, 0.18, 0.88), 18, Color(tc.r, tc.g, tc.b, 0.42), 2, 0.15, 12))
			av_frame.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.04, 0.09, 0.20, 0.92), 46, Color(tc.r, tc.g, tc.b, 0.55), 2, 0.20, 6))
			av_tex.texture = _buddy_avatar_for_seed(seat_i + 3)
			av_tex.modulate = Color(0.76, 0.88, 1.0, 0.78)
			nm_l.text = "Bot %s" % TeamColors.color_name(seat_i)
			bg_box.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.05, 0.12, 0.26, 0.86), 10, Color(0.32, 0.68, 0.96, 0.55), 1, 0.14, 5))
			bg_l.text = "🤖 SLOT AI"
			bg_l.add_theme_color_override("font_color", Color(0.70, 0.88, 1.0))

	if _wait_hint_lbl != null and _mm_countdown < 0:
		if too_many(peers, player_count):
			_wait_hint_lbl.text = "⚠ Kelebihan pemain untuk format 2P — ubah ke 4 Pemain di lobby."
		elif not MabarNet.is_host:
			_wait_hint_lbl.text = "⏳ Menunggu Host memulai pertandingan..."
		else:
			_wait_hint_lbl.text = "Pemain terhubung: %d/%d · Klik MULAI kapan saja (slot kosong diisi Bot)." % [peers.size(), player_count]

func _on_rooms(rooms: Array) -> void:
	if _rooms_grid == null:
		return

	# Jika sedang Auto-Matchmaking, langsung gabung room Ludo terbuka pertama yang muat!
	if _quick_match_searching and visible and not MabarNet.is_online():
		_quick_match_searching = false
		for r in rooms:
			if not (r is Dictionary):
				continue
			if String(r.get("mode", "tdm")) != "ludo":
				continue
			var cnt_q: int = int(r.get("players", 1))
			var max_q: int = int(r.get("maxPlayers", 4))
			var in_q: bool = bool(r.get("inMatch", false))
			var code_q: String = String(r.get("code", ""))
			if not in_q and cnt_q < max_q and LudoNetScript.is_valid_code(code_q):
				_set_status("⚡ Meja ditemukan! Bergabung ke Room %s..." % code_q)
				_connect(code_q)
				return
		# Belum ada meja terbuka -> buat room publik baru + countdown 10 detik
		var new_code: String = LudoNetScript.make_room_code()
		if _code_in != null:
			_code_in.text = new_code
		_set_status("⚡ Membuka meja publik %s · menunggu lawan (10 dtk)..." % new_code)
		_connect(new_code)
		_start_mm_countdown()
		return

	for c in _rooms_grid.get_children():
		c.queue_free()

	var shown: int = 0
	for r in rooms:
		if not (r is Dictionary):
			continue
		if String(r.get("mode", "tdm")) != "ludo":
			continue
		shown += 1
		var code: String = String(r.get("code", ""))
		var host_nm: String = String(r.get("hostName", "Host"))
		var map_id: String = String(r.get("map", ""))
		var map_nm: String = LudoCatalog.get_board_title(map_id) if map_id != "" else "Ludo 3D"
		var cnt: int = int(r.get("players", 1))
		var max_p: int = int(r.get("maxPlayers", 4))
		var in_m: bool = bool(r.get("inMatch", false))
		if MabarNet.is_online() and code == MabarNet.room_code:
			cnt = maxi(cnt, MabarNet.peers.size())

		var rc_card := PanelContainer.new()
		rc_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var rim_c: Color = Color(0.92, 0.44, 0.14, 0.65) if in_m else Color(NEON.r, NEON.g, NEON.b, 0.65)
		rc_card.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.03, 0.09, 0.22, 0.92), 14, rim_c, 2, 0.22, 12))
		_rooms_grid.add_child(rc_card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		rc_card.add_child(cv)

		var c_top := HBoxContainer.new()
		c_top.add_theme_constant_override("separation", 8)
		cv.add_child(c_top)
		c_top.add_child(LobbyKit.pill("MAIN" if in_m else "LOBI", Color(0.92, 0.44, 0.14) if in_m else EMERALD, Color(1, 1, 1)))
		var code_l := UiTheme.label("#%s" % code, 15, GOLD, 3)
		c_top.add_child(code_l)
		var cnt_l := UiTheme.label("%d/%d PEMAIN" % [cnt, max_p], 12, NEON, 2)
		cnt_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cnt_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		c_top.add_child(cnt_l)

		var c_bot := HBoxContainer.new()
		c_bot.add_theme_constant_override("separation", 8)
		cv.add_child(c_bot)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c_bot.add_child(info_v)
		info_v.add_child(UiTheme.label("Host: %s" % host_nm, 14, Color(1, 1, 1), 3))
		info_v.add_child(UiTheme.label("Map: %s" % map_nm, 12, Color(0.72, 0.86, 0.98), 2))

		var code_cap: String = code
		if cnt < max_p and not in_m:
			var jb := LobbyKit.btn("GABUNG ▶", EMERALD, 13, Vector2(106, 38))
			jb.pressed.connect(func():
				if _code_in != null:
					_code_in.text = code_cap
				_connect(code_cap)
			)
			c_bot.add_child(jb)

	if _empty_rooms_lbl != null:
		_empty_rooms_lbl.visible = (shown == 0)

func _on_packet(pkt: Dictionary) -> void:
	if visible and String(pkt.get("t", "")) == "ludo_color":
		_on_roster(MabarNet.peers, MabarNet.spectator_count)
