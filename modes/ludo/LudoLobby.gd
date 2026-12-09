extends VBoxContainer
# LudoLobby.gd — Sub-menu persiapan pertandingan 3D Ludo:
# Kiri: Preview 3D karakter pion (.glb) live + pilihan karakter GLB + warna pion.
# Kanan: Banner map aktif + dropdown Mode/Pemain/Format + tombol MULAI MAIN.
# Gaya toon cerah (ToonKit): panel biru bingkai emas, pita judul, tombol 3D, dropdown bulat.

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const PawnCatalog = preload("res://scripts/PawnCatalog.gd")
const PlayerProfile = preload("res://scripts/PlayerProfile.gd")
const LudoCatalog = preload("res://modes/ludo/LudoCatalog.gd")
const LudoMabarScript = preload("res://modes/ludo/LudoMabar.gd")
const ToonKit = preload("res://scripts/ToonKit.gd")
const ToonStyle = preload("res://scripts/ToonStyle.gd")
const ToonSkin = preload("res://scripts/ToonSkin.gd")
const AvatarCatalog = preload("res://scripts/AvatarCatalog.gd")
const PlayerWallet = preload("res://scripts/PlayerWallet.gd")

const ACCENT: Color = Color(0.24, 0.88, 1.0)
const GOLD: Color = Color(1.0, 0.84, 0.20)
const START_TXT: String = "MULAI MAIN »"

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)
signal change_map_requested
signal rank_requested

var _state: Dictionary = {"map": "sky_island", "diff": "normal", "pc": 0, "ec": 1}
var _player_count: int = 4     # 2 (1v1 Diagonal) | 4 (4 Pemain)
var _pawns_per_player: int = 4 # 4 (Klasik) | 2 (Cepat)
var _board_id: String = LudoCatalog.DEFAULT_BOARD_ID
var _dice_id: String = LudoCatalog.DEFAULT_DICE_ID
var _flag_id: String = LudoCatalog.DEFAULT_FLAG_ID
var _pawn_id: String = PawnCatalog.DEFAULT_PAWN_ID
var _gameplay_mode: String = "classic"

const GAMEPLAY_MODES: Array = [
	{"id": "classic",    "icon_path": "res://assets/ui/toon/icon_rule_dice.png",    "title": "KLASIK LUDO",     "sub": "Aturan Ludo 3D standar (bisa di semua map)",                       "col": Color(0.28, 0.86, 1.00)},
	{"id": "powerup",    "icon_path": "res://assets/ui/toon/icon_mode_turbo.png",   "title": "LUDO TURBO",      "sub": "Kotak Power-Up 3D: Perisai, Swap Posisi, Dash +3 & Ranjau",        "col": Color(1.00, 0.78, 0.20)},
	{"id": "reverse",    "icon_path": "res://assets/ui/toon/icon_mode_reverse.png", "title": "REVERSE CHAOS",   "sub": "4 Portal Panah membalik arah putaran seluruh papan",               "col": Color(0.76, 0.44, 1.00)},
	{"id": "meteor",     "icon_path": "res://assets/ui/toon/icon_mode_meteor.png",  "title": "METEOR ARENA",    "sub": "Zona merah peringatan + hantaman Meteor 3D tiap 4 ronde",          "col": Color(1.00, 0.42, 0.24)},
	{"id": "skill_card", "icon_path": "res://assets/ui/toon/icon_mode_skill.png",   "title": "ULTIMATE DADU",   "sub": "Bar ULTI penuh: Dadu Kendali 1-6, Dadu Ganda, Bekukan",            "col": Color(0.24, 0.92, 0.62)},
	{"id": "king_crown", "icon_path": "res://assets/ui/toon/icon_bp_crown.png",     "title": "REBUT MAHKOTA",   "sub": "Ambil Mahkota Emas 3D di jalur, kumpulkan 15 poin untuk menang",   "col": Color(1.00, 0.84, 0.24)},
]
var _gmode_icon_tex: TextureRect = null
var _gmode_title_lbl: Label = null
var _gmode_sub_lbl: Label = null
var _gmode_idx_lbl: Label = null
var _gmode_ring: PanelContainer = null

var _swatches: Dictionary = {}
var _mode_opt: OptionButton = null
var _count_opt: OptionButton = null
var _format_opt: OptionButton = null
var _board_ids: Array = []
var _pawn_list: Array = []
var _pawn_idx_lbl: Label = null

var _play_mode: String = "offline" # "offline" (VS AI) | "local_pvp" (Mabar 1 HP) | "online" (Mabar / Quick Match)
var _count_row: Control = null
var _local_pvp_box: PanelContainer = null
var _local_pvp_hdr_lbl: Label = null
var _local_slots: Dictionary = {} # TeamColors idx (0..3) -> {"role": "player"|"ai"|"off", "name": String}
var _local_slot_ui: Dictionary = {} # TeamColors idx (0..3) -> Button (1-tap cycle HUMAN -> AI -> OFF)
var _online_box: PanelContainer = null
var _online_idle_box: VBoxContainer = null
var _online_room_box: VBoxContainer = null
var _online_room_title: Label = null
var _online_roster_lbl: Label = null

# Tab panel kanan: "match" (Pertandingan) | "cosmetic" (Dadu & Bendera)
var _tab_match_box: VBoxContainer = null

# Panggung 3D live di kiri (karakter .glb + warna pion)
var _team_title: Label = null
var _rarity_pill: ToonKit.ToonPill = null
var _stage_frame: ToonKit.ToonStage = null
var _stage_pill: ToonKit.ToonPill = null
var _preview_cam: Camera3D = null
var _preview_pivot: Node3D = null
var _preview_pedestal_mat: StandardMaterial3D = null
var _preview_last_key: String = ""

# Badge map aktif di kanan
var _board_title_lbl: Label = null
var _board_sub_lbl: Label = null
var _board_idx_lbl: Label = null
var _board_thumb: TextureRect = null
var _board_picker_overlay: ColorRect = null
var _thumb_key: String = ""

# HUD profil di header
var _hud_avatar: TextureRect = null
var _hud_name: Label = null
var _hud_lv: Label = null
var _hud_vp: Label = null
var _hud_pts: Label = null

var _summary_lbl: Label = null
var _start_btn: Button = null
var _mabar_modal: Control = null
var _mabar_peer_colors: Dictionary = {} # peerId -> indeks warna TeamColors (0..3)

const PAWN_COLOR_ICONS: Dictionary = {
	0: "res://assets/ludo/pawn_blue.jpg",
	1: "res://assets/ludo/pawn_red.jpg",
	2: "res://assets/ludo/pawn_yellow.jpg",
	3: "res://assets/ludo/pawn_green.jpg",
}

static func _load_pawn_color_icon(team_idx: int) -> Texture2D:
	var path: String = String(PAWN_COLOR_ICONS.get(team_idx, ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path) as Texture2D
	if tex == null:
		return null
	var img: Image = tex.get_image()
	if img != null:
		img = img.duplicate() as Image
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		var w: int = img.get_width()
		var h: int = img.get_height()
		var rad_f: float = float(mini(w, h)) * 0.5
		var cx: float = float(w) * 0.5
		var cy: float = float(h) * 0.5
		for y in range(h):
			for x in range(w):
				var dx: float = float(x) + 0.5 - cx
				var dy: float = float(y) + 0.5 - cy
				var dist: float = sqrt(dx * dx + dy * dy)
				if dist >= rad_f:
					img.set_pixel(x, y, Color(0, 0, 0, 0))
				elif dist > rad_f - 1.5:
					var a: float = clampf((rad_f - dist) / 1.5, 0.0, 1.0)
					var c: Color = img.get_pixel(x, y)
					img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
		return ImageTexture.create_from_image(img)
	return tex

func _ready() -> void:
	LobbyKit.mode_accent = ACCENT
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_pawn_id = PlayerProfile.pawn_id()
	_build_ui()
	_refresh_profile_hud()
	_connect_profile_signals()
	if _preview_cam != null and _preview_cam.is_inside_tree():
		_preview_cam.look_at(Vector3(0.0, 0.70, 0.0), Vector3.UP)
	MabarNet.status_changed.connect(_on_mabar_changed)
	MabarNet.roster_updated.connect(_on_mabar_roster)
	MabarNet.match_started.connect(_on_mabar_match_started)
	MabarNet.packet_received.connect(_on_mabar_packet)
	if _play_mode == "online" and not _net_active():
		_start_quick_match()
		return
	if _net_active():
		_play_mode = "online"
	_connect_dlc()
	_rebuild_board_list()
	_rebuild_pawn_buttons()
	_dice_id = PlayerProfile.dice_id()
	_flag_id = PlayerProfile.flag_id()
	_refresh_option_buttons()
	sync_state(_state)

# Latar desain digambar menutupi seluruh layar di belakang isi sub-menu
func _draw() -> void:
	var t: Texture2D = ToonSkin.tex("bg")
	if t == null:
		return
	var vp: Vector2 = get_viewport_rect().size
	var k: float = maxf(vp.x / t.get_width(), vp.y / t.get_height())
	var sz: Vector2 = t.get_size() * k
	draw_texture_rect(t, Rect2((vp - sz) * 0.5 - global_position, sz), false)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_SORT_CHILDREN:
		queue_redraw()

func _process(delta: float) -> void:
	if _preview_pivot != null and is_instance_valid(_preview_pivot):
		_preview_pivot.rotation.y += delta * 0.75

func _connect_profile_signals() -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc == null:
		return
	for sn in ["profile_synced", "profile_bootstrapped"]:
		if rc.has_signal(sn) and not rc.is_connected(sn, _on_profile_signal):
			rc.connect(sn, _on_profile_signal)

func _exit_tree() -> void:
	var rc_x: Node = get_node_or_null("/root/RankingClient")
	if rc_x != null:
		for sn in ["profile_synced", "profile_bootstrapped"]:
			if rc_x.has_signal(sn) and rc_x.is_connected(sn, _on_profile_signal):
				rc_x.disconnect(sn, _on_profile_signal)
	if MabarNet.status_changed.is_connected(_on_mabar_changed):
		MabarNet.status_changed.disconnect(_on_mabar_changed)
	if MabarNet.roster_updated.is_connected(_on_mabar_roster):
		MabarNet.roster_updated.disconnect(_on_mabar_roster)
	if MabarNet.match_started.is_connected(_on_mabar_match_started):
		MabarNet.match_started.disconnect(_on_mabar_match_started)
	if MabarNet.packet_received.is_connected(_on_mabar_packet):
		MabarNet.packet_received.disconnect(_on_mabar_packet)

func _connect_dlc() -> void:
	var dlc: Node = get_node_or_null("/root/DlcManager")
	if dlc != null and dlc.has_signal("dlc_updated") and not dlc.dlc_updated.is_connected(_on_dlc_updated):
		dlc.dlc_updated.connect(_on_dlc_updated)

func _on_dlc_updated() -> void:
	_rebuild_board_list()
	_rebuild_pawn_buttons()
	_dice_id = PlayerProfile.dice_id()
	_flag_id = PlayerProfile.flag_id()
	_refresh_3d_preview(true)
	_refresh_option_buttons()

# ---------------------------------------------------------------- HEADER (profil · dompet · logo · aksi)
func _build_ui() -> void:
	add_child(_build_toon_header())
	add_child(_build_sub_menu_view())

func _build_toon_header() -> Control:
	var head := Control.new()
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.custom_minimum_size = Vector2(0, 104)

	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 12)
	head.add_child(row)

	# Kiri: profil + dompet
	var left := HBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left.alignment = BoxContainer.ALIGNMENT_BEGIN
	left.add_theme_constant_override("separation", 8)
	row.add_child(left)
	left.add_child(_build_profile_pill())
	left.add_child(_build_wallet_pill("coin"))
	left.add_child(_build_wallet_pill("gem"))

	# Kanan: peringkat · teman/Mabar · kembali
	var right := HBoxContainer.new()
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 10)
	row.add_child(right)

	var rank_b := ToonSkin.icon_button("icon_trophy", Vector2(54, 54))
	rank_b.pressed.connect(func(): rank_requested.emit())
	right.add_child(rank_b)

	var friends_b := ToonSkin.icon_button("icon_friends", Vector2(54, 54))
	friends_b.pressed.connect(_toggle_mabar)
	right.add_child(friends_b)

	var exit_b := ToonSkin.icon_button("icon_exit", Vector2(48, 50))
	exit_b.pressed.connect(func(): back_requested.emit())
	right.add_child(exit_b)

	# Logo selalu tepat di tengah layar (lapisan terpisah, tidak menghalangi sentuhan)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(ToonSkin.logo(104.0))
	head.add_child(cc)
	return head

func _build_profile_pill() -> Control:
	var pc := PanelContainer.new()
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pc.add_theme_stylebox_override("panel", ToonStyle.with_margins(ToonStyle.sbox(Color(0.07, 0.22, 0.62, 0.96), 32, ToonStyle.GOLD, 3, 4, 6), 6.0, 4.0, 20.0, 6.0))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	pc.add_child(hb)

	var ring := PanelContainer.new()
	ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ring.add_theme_stylebox_override("panel", ToonStyle.with_margins(ToonStyle.sbox(ToonStyle.GOLD, 32, ToonStyle.GOLD_DK, 2, 2), 3.0, 3.0, 3.0, 3.0))
	hb.add_child(ring)
	_hud_avatar = ToonKit.round_tex_rect(AvatarCatalog.load_avatar(PlayerProfile.avatar_id()), Vector2(46, 46), 23.0)
	ring.add_child(_hud_avatar)

	var vb := VBoxContainer.new()
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.add_theme_constant_override("separation", -2)
	hb.add_child(vb)
	_hud_name = UiTheme.label("", 18, Color(1, 1, 1), 5)
	_hud_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	vb.add_child(_hud_name)
	_hud_lv = UiTheme.label("", 14, GOLD, 4)
	_hud_lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	vb.add_child(_hud_lv)
	return pc

func _build_wallet_pill(kind: String) -> Control:
	var pc := PanelContainer.new()
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pc.add_theme_stylebox_override("panel", ToonStyle.with_margins(ToonStyle.sbox(Color(0.07, 0.22, 0.62, 0.96), 26, Color(0.04, 0.14, 0.44), 3, 4, 5), 8.0, 4.0, 16.0, 6.0))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	pc.add_child(hb)
	var ic := LobbyKit.HudIcon.new(kind)
	ic.custom_minimum_size = Vector2(26, 26)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ic)
	var lb := UiTheme.label("", 17, Color(1, 1, 1), 5)
	hb.add_child(lb)
	if kind == "coin":
		_hud_vp = lb
	else:
		_hud_pts = lb
	return pc

func _refresh_profile_hud() -> void:
	if _hud_avatar != null:
		_hud_avatar.texture = AvatarCatalog.load_avatar(PlayerProfile.avatar_id())
	if _hud_name != null:
		_hud_name.text = PlayerProfile.player_name()
	if _hud_lv != null:
		_hud_lv.text = "★ Lv. %d" % PlayerProfile.level()
	if _hud_vp != null:
		_hud_vp.text = "%s VP" % PlayerWallet.fmt(PlayerProfile.vp_total())
	if _hud_pts != null:
		_hud_pts.text = "%s PTS" % PlayerWallet.fmt(PlayerProfile.rank_points())

func _on_profile_signal(_ok: bool, _player: Dictionary) -> void:
	_refresh_profile_hud()

# ---------------------------------------------------------------- BODY SUB-MENU (2 PANEL BIRU BINGKAI EMAS)
func _build_sub_menu_view() -> Control:
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 20)

	# --- KOLOM KIRI: panggung 3D karakter The Cup Tip + warna pion ---
	_rarity_pill = ToonKit.ToonPill.new("THE CUP TIP", Color(0.24, 0.56, 0.78), Color(1, 1, 1), 12)
	_pawn_idx_lbl = UiTheme.label("1 / 1", 13, GOLD, 3)
	_pawn_idx_lbl.visible = false
	var left := ToonKit.ToonPanel.new("KARAKTER THE CUP TIP", [_rarity_pill])
	left.size_flags_stretch_ratio = 1.0
	body.add_child(left)
	ToonSkin.panel(left)
	_team_title = left.title_label
	var lcol: VBoxContainer = left.body
	lcol.add_theme_constant_override("separation", 10)

	var stage_row := HBoxContainer.new()
	stage_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_row.add_theme_constant_override("separation", 8)
	lcol.add_child(stage_row)

	_stage_frame = ToonKit.ToonStage.new()
	_stage_frame.custom_minimum_size = Vector2(0, 220)
	stage_row.add_child(_stage_frame)
	_build_3d_stage_inside(_stage_frame)

	# Pil nama karakter + warna aktif
	_stage_pill = ToonKit.ToonPill.new("BUDDY KLASIK · BIRU", ToonStyle.PANEL_DEEP, Color(1, 1, 1), 18)
	_stage_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lcol.add_child(_stage_pill)

	# Pilihan warna pion
	var color_box := PanelContainer.new()
	color_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_box.add_theme_stylebox_override("panel", ToonStyle.with_margins(ToonStyle.sbox(Color(0.05, 0.17, 0.52, 0.80), 20, Color(0.50, 0.76, 1.0, 0.55), 2), 10.0, 8.0, 10.0, 10.0))
	lcol.add_child(color_box)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	color_box.add_child(cv)
	var clbl := UiTheme.label("WARNA PION KAMU", 14, ToonStyle.TEXT_SOFT, 4)
	clbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	cv.add_child(clbl)

	var bar := HBoxContainer.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_theme_constant_override("separation", 8)
	cv.add_child(bar)
	for i in range(TeamColors.NAMES.size()):
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 52)
		var p_tex: Texture2D = _load_pawn_color_icon(i)
		if p_tex != null:
			b.icon = p_tex
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_constant_override("icon_max_width", 32)
		var cap_i: int = i
		b.pressed.connect(func(): _pick_color(cap_i))
		bar.add_child(b)
		_swatches[i] = b
		ToonKit.style_team_btn(b, i, false, TeamColors.short_name(i).to_upper())
		ToonSkin.team_button(b, i, false)

	# --- KOLOM KANAN: map aktif + dropdown Mode/Pemain/Format + MULAI MAIN ---
	var right := ToonKit.ToonPanel.new("PENGATURAN MAIN")
	right.size_flags_stretch_ratio = 1.12
	body.add_child(right)
	ToonSkin.panel(right)
	var rcol: VBoxContainer = right.body
	rcol.add_theme_constant_override("separation", 8)

	# 0. Pemilih MAP / PAPAN LUDO (◀ [Thumbnail + Nama + SEMUA ▦] ▶)
	var board_bar := HBoxContainer.new()
	board_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_bar.add_theme_constant_override("separation", 8)
	rcol.add_child(board_bar)

	var prev_bd := ToonKit.btn("◀", "blue", 18, Vector2(46, 62))
	prev_bd.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ToonSkin.button(prev_bd, "btn_blue", 18.0, 18.0)
	prev_bd.pressed.connect(func(): _step_board(-1))
	board_bar.add_child(prev_bd)

	var bd_box := PanelContainer.new()
	bd_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bd_box.add_theme_stylebox_override("panel", ToonStyle.with_margins(ToonStyle.sbox(Color(0.04, 0.14, 0.44, 0.92), 20, Color(0.45, 0.82, 1.0, 0.55), 2), 8.0, 6.0, 10.0, 6.0))
	board_bar.add_child(bd_box)

	var bd_row := HBoxContainer.new()
	bd_row.add_theme_constant_override("separation", 10)
	bd_box.add_child(bd_row)

	var bd_ring := PanelContainer.new()
	bd_ring.custom_minimum_size = Vector2(54, 54)
	bd_ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bd_ring.add_theme_stylebox_override("panel", ToonStyle.with_margins(ToonStyle.sbox(Color(0.08, 0.24, 0.58), 14, GOLD, 2, 2), 3.0, 3.0, 3.0, 3.0))
	bd_row.add_child(bd_ring)

	_board_thumb = TextureRect.new()
	_board_thumb.custom_minimum_size = Vector2(46, 46)
	_board_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_board_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bd_ring.add_child(_board_thumb)

	var bdv := VBoxContainer.new()
	bdv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bdv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bdv.add_theme_constant_override("separation", 1)
	bd_row.add_child(bdv)

	var bd_top := HBoxContainer.new()
	bd_top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bd_top.add_theme_constant_override("separation", 6)
	bdv.add_child(bd_top)

	var bd_pick_lbl := UiTheme.label("Pilih Papan Ludo", 11, ToonStyle.TEXT_SOFT, 2)
	bd_pick_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	bd_pick_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bd_top.add_child(bd_pick_lbl)

	_board_idx_lbl = UiTheme.label("1 / 21", 11, ToonStyle.TEXT_SOFT, 2)
	_board_idx_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bd_top.add_child(_board_idx_lbl)

	_board_title_lbl = UiTheme.label("PULAU LANGIT", 17, GOLD, 4)
	_board_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_board_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_title_lbl.clip_text = true
	_board_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bdv.add_child(_board_title_lbl)

	_board_sub_lbl = UiTheme.label("Papan Ludo 3D klasik", 11, ToonStyle.TEXT_SOFT, 2)
	_board_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_board_sub_lbl.clip_text = true
	_board_sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bdv.add_child(_board_sub_lbl)

	var all_bd_btn := ToonKit.btn("SEMUA ▦", "gold", 12, Vector2(78, 44))
	all_bd_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	all_bd_btn.pressed.connect(_open_board_picker_popup)
	bd_row.add_child(all_bd_btn)

	var next_bd := ToonKit.btn("▶", "blue", 18, Vector2(46, 62))
	next_bd.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ToonSkin.button(next_bd, "btn_blue", 18.0, 18.0)
	next_bd.pressed.connect(func(): _step_board(1))
	board_bar.add_child(next_bd)

	# 1. Pemilih MODE GAME
	var mode_bar := HBoxContainer.new()
	mode_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_bar.add_theme_constant_override("separation", 8)
	rcol.add_child(mode_bar)

	var prev_gm := ToonKit.btn("◀", "orange", 18, Vector2(48, 62))
	prev_gm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ToonSkin.button(prev_gm, "btn_orange", 18.0, 18.0)
	prev_gm.pressed.connect(func(): _step_gameplay_mode(-1))
	mode_bar.add_child(prev_gm)

	var map_box := PanelContainer.new()
	map_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_box.add_theme_stylebox_override("panel", ToonStyle.with_margins(ToonStyle.sbox(Color(0.04, 0.14, 0.44, 0.92), 22, Color(0.50, 0.76, 1.0, 0.45), 2), 10.0, 8.0, 14.0, 8.0))
	mode_bar.add_child(map_box)

	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 12)
	map_box.add_child(mrow)

	_gmode_ring = PanelContainer.new()
	_gmode_ring.custom_minimum_size = Vector2(56, 56)
	_gmode_ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_gmode_ring.add_theme_stylebox_override("panel", ToonStyle.with_margins(ToonStyle.sbox(Color(0.08, 0.24, 0.58), 16, GOLD, 2, 2), 4.0, 4.0, 4.0, 4.0))
	mrow.add_child(_gmode_ring)
	_gmode_icon_tex = TextureRect.new()
	_gmode_icon_tex.custom_minimum_size = Vector2(46, 46)
	_gmode_icon_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_gmode_icon_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists("res://assets/ui/toon/icon_rule_dice.png"):
		_gmode_icon_tex.texture = load("res://assets/ui/toon/icon_rule_dice.png") as Texture2D
	_gmode_ring.add_child(_gmode_icon_tex)

	var miv := VBoxContainer.new()
	miv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	miv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	miv.add_theme_constant_override("separation", 1)
	mrow.add_child(miv)

	var pick_lbl := UiTheme.label("Pilih Mode Game", 12, ToonStyle.TEXT_SOFT, 2)
	pick_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	miv.add_child(pick_lbl)

	var mt_row := HBoxContainer.new()
	mt_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mt_row.add_theme_constant_override("separation", 8)
	miv.add_child(mt_row)

	_gmode_title_lbl = UiTheme.label("KLASIK LUDO", 19, GOLD, 5)
	_gmode_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_gmode_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gmode_title_lbl.clip_text = true
	mt_row.add_child(_gmode_title_lbl)

	_gmode_idx_lbl = UiTheme.label("1 / 6", 12, ToonStyle.TEXT_SOFT, 2)
	_gmode_idx_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mt_row.add_child(_gmode_idx_lbl)

	_gmode_sub_lbl = UiTheme.label("Aturan Ludo 3D standar (bisa di semua map)", 11, ToonStyle.TEXT_SOFT, 2)
	_gmode_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_gmode_sub_lbl.clip_text = true
	_gmode_sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	miv.add_child(_gmode_sub_lbl)

	var next_gm := ToonKit.btn("▶", "orange", 18, Vector2(48, 62))
	next_gm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ToonSkin.button(next_gm, "btn_orange", 18.0, 18.0)
	next_gm.pressed.connect(func(): _step_gameplay_mode(1))
	mode_bar.add_child(next_gm)

	# 2. Dropdown Mode · Pemain · Format
	_tab_match_box = VBoxContainer.new()
	_tab_match_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_match_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tab_match_box.add_theme_constant_override("separation", 10)
	rcol.add_child(_tab_match_box)

	_mode_opt = ToonKit.dropdown([[0, "OFFLINE · VS AI"], [2, "OFFLINE · MABAR 1 HP (PvP)"], [1, "ONLINE · MABAR"]])
	_mode_opt.item_selected.connect(func(i: int):
		var mid: int = _mode_opt.get_item_id(i)
		_set_play_mode("online" if mid == 1 else ("local_pvp" if mid == 2 else "offline"))
	)
	_tab_match_box.add_child(ToonKit.form_row("friends", "MODE", _mode_opt))

	_count_opt = ToonKit.dropdown([[2, "2P · 1v1"], [4, "4P · vs 3 AI"]])
	_count_opt.item_selected.connect(func(i: int):
		_player_count = _count_opt.get_item_id(i)
		_refresh_option_buttons()
	)
	_count_row = ToonKit.form_row("friends", "PEMAIN", _count_opt)
	_tab_match_box.add_child(_count_row)

	_format_opt = ToonKit.dropdown([[4, "KLASIK (4 PION)"], [2, "CEPAT (2 PION)"]])
	_format_opt.item_selected.connect(func(i: int):
		_pawns_per_player = _format_opt.get_item_id(i)
		_refresh_option_buttons()
	)
	_tab_match_box.add_child(ToonKit.form_row("gear", "FORMAT", _format_opt))

	for ob in [_mode_opt, _count_opt, _format_opt]:
		ToonSkin.button(ob as Button, "dropdown", 22.0, 48.0, 22.0)
		(ob as OptionButton).add_theme_icon_override("arrow", ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8)))

	_local_pvp_box = _build_local_pvp_panel()
	_local_pvp_box.visible = false
	_tab_match_box.add_child(_local_pvp_box)

	_online_box = _build_online_inline_panel()
	_online_box.visible = false
	_tab_match_box.add_child(_online_box)

	# 3. Ringkasan + tombol MULAI MAIN
	_summary_lbl = UiTheme.label("4P · 4 Pion · Buddy Klasik · Candy Lollipop", 13, ToonStyle.TEXT_SOFT, 3)
	_summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rcol.add_child(_summary_lbl)

	_start_btn = ToonKit.cta(START_TXT, 66.0, 30)
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ToonSkin.button(_start_btn, "btn_cta", 40.0, 40.0, 30.0)
	_start_btn.pressed.connect(_on_start_pressed)
	rcol.add_child(_start_btn)

	return body

func _build_3d_stage_inside(stage: ToonKit.ToonStage) -> void:
	# Latar (gradien langit + sorot + bintang) digambar ToonStage; di sini hanya dunia 3D transparan
	var svc := SubViewportContainer.new()
	svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_content(svc)

	var svp := SubViewport.new()
	svp.transparent_bg = true
	svp.own_world_3d = true
	svp.msaa_3d = Viewport.MSAA_2X
	svp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(svp)

	var stage_root := Node3D.new()
	svp.add_child(stage_root)

	_preview_cam = Camera3D.new()
	_preview_cam.position = Vector3(0.0, 1.12, 2.65)
	_preview_cam.fov = 38.0
	stage_root.add_child(_preview_cam)

	var key_l := DirectionalLight3D.new()
	key_l.rotation_degrees = Vector3(-38.0, 32.0, 0.0)
	key_l.light_energy = 1.95
	stage_root.add_child(key_l)

	var rim_l := DirectionalLight3D.new()
	rim_l.rotation_degrees = Vector3(-18.0, -145.0, 0.0)
	rim_l.light_color = Color(0.45, 0.88, 1.0)
	rim_l.light_energy = 0.95
	stage_root.add_child(rim_l)

	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.72, 0.92)
	env.ambient_light_energy = 0.95
	var we := WorldEnvironment.new()
	we.environment = env
	stage_root.add_child(we)

	# Podium bercahaya (cincin warna tim lewat emission)
	var ped := MeshInstance3D.new()
	var pcm := CylinderMesh.new()
	pcm.top_radius = 0.62
	pcm.bottom_radius = 0.70
	pcm.height = 0.10
	ped.mesh = pcm
	ped.position = Vector3(0.0, -0.05, 0.0)
	_preview_pedestal_mat = StandardMaterial3D.new()
	_preview_pedestal_mat.albedo_color = Color(0.80, 0.88, 1.0)
	_preview_pedestal_mat.metallic = 0.35
	_preview_pedestal_mat.roughness = 0.30
	_preview_pedestal_mat.emission_enabled = true
	_preview_pedestal_mat.emission = Color(0.18, 0.75, 1.0)
	_preview_pedestal_mat.emission_energy_multiplier = 0.55
	ped.material_override = _preview_pedestal_mat
	stage_root.add_child(ped)

	_preview_pivot = Node3D.new()
	stage_root.add_child(_preview_pivot)

func _board_thumb_tex(board_id: String) -> Texture2D:
	var p: String = "res://assets/ludo/poster_%s.jpg" % board_id
	if ResourceLoader.exists(p):
		return load(p) as Texture2D
	p = "res://assets/ludo/bg_%s.jpg" % board_id
	if ResourceLoader.exists(p):
		return load(p) as Texture2D
	return LudoCatalog.get_thumb_texture(board_id)

# ---------------------------------------------------------------- DAFTAR PAPAN / PION GLB / DADU / BENDERA
func _step_gameplay_mode(dir: int) -> void:
	if _net_active() and not MabarNet.is_host:
		return
	var cur_i: int = _gameplay_mode_index(_gameplay_mode)
	var next_i: int = (cur_i + dir + GAMEPLAY_MODES.size()) % GAMEPLAY_MODES.size()
	_gameplay_mode = String((GAMEPLAY_MODES[next_i] as Dictionary).get("id", "classic"))
	_refresh_option_buttons()
	if _net_active() and MabarNet.is_host:
		MabarNet.send_packet({"t": "ludo_gmode_lobby", "gameplay_mode": _gameplay_mode})

func _gameplay_mode_index(mid: String) -> int:
	for i in range(GAMEPLAY_MODES.size()):
		if String((GAMEPLAY_MODES[i] as Dictionary).get("id", "")) == mid:
			return i
	return 0

func _gameplay_mode_info(mid: String) -> Dictionary:
	return GAMEPLAY_MODES[_gameplay_mode_index(mid)] as Dictionary

func _rebuild_board_list() -> void:
	_board_ids = LudoCatalog.list_board_ids()
	if not _board_ids.has(_board_id) and not _board_ids.is_empty():
		_board_id = String(_board_ids[0])

func _step_board(dir: int) -> void:
	if _net_active() and not MabarNet.is_host:
		return
	if _board_ids.is_empty():
		_rebuild_board_list()
	if _board_ids.is_empty():
		return
	var cur_i: int = maxi(0, _board_ids.find(_board_id))
	var next_i: int = (cur_i + dir + _board_ids.size()) % _board_ids.size()
	_select_board(String(_board_ids[next_i]))

func _select_board(bid: String) -> void:
	if bid == "":
		return
	_board_id = bid
	_state["map"] = bid
	_state["ludo_board"] = bid
	_thumb_key = ""
	_refresh_option_buttons()
	if _net_active() and MabarNet.is_host:
		MabarNet.send_packet({"t": "ludo_board_lobby", "board_id": _board_id})

func _close_board_picker_popup() -> void:
	if _board_picker_overlay != null and is_instance_valid(_board_picker_overlay):
		_board_picker_overlay.queue_free()
	_board_picker_overlay = null

func _open_board_picker_popup() -> void:
	if _net_active() and not MabarNet.is_host:
		return
	_close_board_picker_popup()
	_rebuild_board_list()

	_board_picker_overlay = ColorRect.new()
	_board_picker_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_board_picker_overlay.color = Color(0.02, 0.05, 0.14, 0.80)
	_board_picker_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_board_picker_overlay)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	_board_picker_overlay.add_child(margin)

	var close_btn := ToonKit.btn("TUTUP ✕", "red", 14, Vector2(104, 38))
	close_btn.pressed.connect(_close_board_picker_popup)
	var popup_panel := ToonKit.ToonPanel.new("PILIH PAPAN LUDO (%d MAP)" % _board_ids.size(), [close_btn])
	popup_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	popup_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(popup_panel)
	ToonSkin.panel(popup_panel)

	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	popup_panel.body.add_child(sc)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	sc.add_child(grid)

	for raw_id in _board_ids:
		var bid: String = String(raw_id)
		var is_sel: bool = (bid == _board_id)
		var li: Dictionary = LudoCatalog.get_lock_info(bid)
		var unlocked: bool = bool(li.get("unlocked", true))
		var is_dlc: bool = LudoCatalog.is_dlc_board(bid)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 146)
		var border_col: Color = GOLD if is_sel else (Color(0.38, 0.85, 1.0, 0.72) if is_dlc else Color(0.42, 0.65, 0.96, 0.45))
		var bg_col: Color = Color(0.10, 0.28, 0.64, 0.96) if is_sel else Color(0.05, 0.14, 0.40, 0.92)
		card.add_theme_stylebox_override("panel", ToonStyle.with_margins(ToonStyle.sbox(bg_col, 16, border_col, 3 if is_sel else 2), 6.0, 6.0, 6.0, 6.0))
		grid.add_child(card)

		var cv := VBoxContainer.new()
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)

		var th := TextureRect.new()
		th.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		th.size_flags_vertical = Control.SIZE_EXPAND_FILL
		th.custom_minimum_size = Vector2(0, 82)
		th.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		th.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		th.texture = _board_thumb_tex(bid)
		cv.add_child(th)

		var ttl: String = LudoCatalog.get_board_title(bid).to_upper()
		if is_dlc:
			ttl = "★ " + ttl
		var nm_lbl := UiTheme.label(ttl, 12, GOLD if is_sel else Color(1, 1, 1), 3)
		nm_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm_lbl.clip_text = true
		nm_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cv.add_child(nm_lbl)

		var st_txt: String = "AKTIF ✓" if is_sel else (("DLC" if is_dlc else "GRATIS") if unlocked else String(li.get("badge", "TERKUNCI")))
		var st_col: Color = Color(0.45, 1.0, 0.58) if is_sel else (Color(0.55, 0.88, 1.0) if unlocked else Color(1.0, 0.65, 0.42))
		var st_lbl := UiTheme.label(st_txt, 10, st_col, 2)
		st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(st_lbl)

		var click_btn := Button.new()
		click_btn.flat = true
		click_btn.focus_mode = Control.FOCUS_NONE
		click_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var cap_bid: String = bid
		click_btn.pressed.connect(func():
			_select_board(cap_bid)
			_close_board_picker_popup()
		)
		card.add_child(click_btn)

func _rebuild_pawn_buttons() -> void:
	_pawn_list = PawnCatalog.all_pawns()
	var found_cur: bool = false
	for p in _pawn_list:
		if String((p as Dictionary).get("id", "")) == _pawn_id:
			found_cur = true
			break
	if not found_cur and not _pawn_list.is_empty():
		_pawn_id = String((_pawn_list[0] as Dictionary).get("id", PawnCatalog.DEFAULT_PAWN_ID))

func _pick_pawn_step(dir: int) -> void:
	if _pawn_list.is_empty():
		return
	var cur_idx: int = 0
	for i in range(_pawn_list.size()):
		if String((_pawn_list[i] as Dictionary).get("id", "")) == _pawn_id:
			cur_idx = i
			break
	var next_idx: int = (cur_idx + dir + _pawn_list.size()) % _pawn_list.size()
	var next_id: String = String((_pawn_list[next_idx] as Dictionary).get("id", PawnCatalog.DEFAULT_PAWN_ID))
	_pick_pawn(next_id)

func _pick_pawn(pid: String) -> void:
	var info: Dictionary = PawnCatalog.find_pawn(pid)
	var clean_id: String = String(info.get("id", PawnCatalog.DEFAULT_PAWN_ID))
	_pawn_id = clean_id
	if bool(info.get("installed", false)):
		PlayerProfile.set_pawn_id(clean_id)
	else:
		var dlc: Node = get_node_or_null("/root/DlcManager")
		if dlc != null and dlc.has_method("download_package"):
			dlc.download_package(clean_id)
			if _summary_lbl != null:
				_summary_lbl.text = "Mengunduh karakter 3D '%s'..." % String(info.get("name", clean_id))
	_refresh_3d_preview(false)
	_refresh_option_buttons()

func _refresh_3d_preview(force: bool = false) -> void:
	if _preview_pivot == null:
		return
	var pc: int = clampi(int(_state.get("pc", 0)), 0, TeamColors.NAMES.size() - 1)
	var key: String = "%s|%d" % [_pawn_id, pc]
	if not force and key == _preview_last_key:
		return
	_preview_last_key = key

	for ch in _preview_pivot.get_children():
		ch.queue_free()

	var pal: Dictionary = TeamColors.palette(pc)
	var tcol: Color = pal["main"] as Color
	if _preview_pedestal_mat != null:
		_preview_pedestal_mat.emission = tcol

	var res: Dictionary = PawnCatalog.instantiate_pawn(_pawn_id, tcol)
	var node: Node3D = res.get("node", null) as Node3D
	if node != null:
		_preview_pivot.add_child(node)

	var info: Dictionary = PawnCatalog.find_pawn(_pawn_id)
	var pname: String = String(info.get("name", "Buddy Klasik")).to_upper()
	var rar: String = String(info.get("rarity", "COMMON")).to_upper()
	if _rarity_pill != null:
		_rarity_pill.label.text = rar
		var rbg: Color = Color(0.24, 0.56, 0.78)
		if rar == "LEGEND":
			rbg = GOLD
		elif rar == "EPIC":
			rbg = Color(0.74, 0.30, 0.96)
		elif rar == "RARE":
			rbg = Color(0.18, 0.74, 0.98)
		_rarity_pill.set_colors(rbg, ToonStyle.contrast_text(rbg))
	if _stage_pill != null:
		_stage_pill.label.text = "★ %s · %s" % [pname, TeamColors.color_name(pc).to_upper()]
		var tcc: Color = ToonStyle.team_btn_color(pc)
		_stage_pill.set_colors(tcc, ToonStyle.contrast_text(tcc))

func _pick_color(idx: int) -> void:
	if _net_active():
		var owner: Dictionary = _mabar_color_owner(idx)
		if not owner.is_empty():
			if _summary_lbl != null:
				_summary_lbl.text = "Warna %s sudah dipakai %s — pilih warna lain!" % [TeamColors.color_name(idx).to_upper(), String(owner.get("name", "Pemain"))]
			return
	_state["pc"] = idx
	_state["ec"] = TeamColors.enemy_for(idx)
	if _net_active() and MabarNet.peer_id > 0:
		_mabar_peer_colors[MabarNet.peer_id] = idx
		_sync_peer_color_in_roster(MabarNet.peer_id, idx)
		MabarNet.send_packet({"t": "ludo_color", "color": idx})
	state_changed.emit(_state.duplicate())
	sync_state(_state)

func _on_start_pressed() -> void:
	var gm_idx: int = _gameplay_mode_index(_gameplay_mode)
	var gm_d: Dictionary = GAMEPLAY_MODES[gm_idx] as Dictionary
	var gm_col: Color = gm_d.get("col", GOLD) as Color
	if _gmode_icon_tex != null:
		var ip: String = String(gm_d.get("icon_path", "res://assets/ui/toon/icon_rule_dice.png"))
		if ResourceLoader.exists(ip):
			_gmode_icon_tex.texture = load(ip) as Texture2D
	if _gmode_ring != null:
		_gmode_ring.add_theme_stylebox_override("panel", ToonStyle.with_margins(ToonStyle.sbox(Color(0.08, 0.24, 0.58), 16, gm_col, 2, 2), 4.0, 4.0, 4.0, 4.0))
	if _gmode_title_lbl != null:
		_gmode_title_lbl.text = String(gm_d.get("title", "KLASIK LUDO"))
		_gmode_title_lbl.add_theme_color_override("font_color", gm_col.lightened(0.18))
	if _gmode_sub_lbl != null:
		_gmode_sub_lbl.text = String(gm_d.get("sub", ""))
	if _gmode_idx_lbl != null:
		_gmode_idx_lbl.text = "%d / %d" % [gm_idx + 1, GAMEPLAY_MODES.size()]

	var li: Dictionary = LudoCatalog.get_lock_info(_board_id)
	if not bool(li.get("unlocked", true)):
		var can_buy: bool = bool(li.get("can_buy", false))
		var buy_id: String = String(li.get("buy_id", ""))
		var rc: Node = get_node_or_null("/root/RankingClient")
		if can_buy and buy_id != "" and rc != null and rc.has_method("buy_cosmetic"):
			rc.call("buy_cosmetic", buy_id)
			if _summary_lbl != null:
				_summary_lbl.text = "Membeli papan DLC %s..." % LudoCatalog.get_board_title(_board_id)
		else:
			if _summary_lbl != null:
				_summary_lbl.text = String(li.get("hint", "Papan DLC ini masih terkunci."))
		return
	var dli: Dictionary = LudoCatalog.get_dice_lock_info(_dice_id)
	if not bool(dli.get("unlocked", true)):
		var can_buy_d: bool = bool(dli.get("can_buy", false))
		var buy_id_d: String = String(dli.get("buy_id", ""))
		var rc2: Node = get_node_or_null("/root/RankingClient")
		if can_buy_d and buy_id_d != "" and rc2 != null and rc2.has_method("buy_cosmetic"):
			rc2.call("buy_cosmetic", buy_id_d)
			if _summary_lbl != null:
				_summary_lbl.text = "Membeli skin dadu DLC %s..." % LudoCatalog.get_dice_title(_dice_id)
		else:
			if _summary_lbl != null:
				_summary_lbl.text = String(dli.get("hint", "Skin dadu DLC ini masih terkunci."))
		return
	var fli: Dictionary = LudoCatalog.get_flag_lock_info(_flag_id)
	if not bool(fli.get("unlocked", true)):
		var can_buy_f: bool = bool(fli.get("can_buy", false))
		var buy_id_f: String = String(fli.get("buy_id", ""))
		var rc3: Node = get_node_or_null("/root/RankingClient")
		if can_buy_f and buy_id_f != "" and rc3 != null and rc3.has_method("buy_cosmetic"):
			rc3.call("buy_cosmetic", buy_id_f)
			if _summary_lbl != null:
				_summary_lbl.text = "Membeli bendera DLC %s..." % LudoCatalog.get_flag_title(_flag_id)
		else:
			if _summary_lbl != null:
				_summary_lbl.text = String(fli.get("hint", "Bendera markas ini masih terkunci."))
		return

	# Bila tab mode = online tetapi belum masuk room, langsung jalankan Quick Match
	if _play_mode == "online" and not _net_active():
		_start_quick_match()
		return

	var pinfo: Dictionary = PawnCatalog.find_pawn(_pawn_id)
	if bool(pinfo.get("installed", false)):
		PlayerProfile.set_pawn_id(_pawn_id)

	var opts: Dictionary = {
		"player_count": _player_count,
		"pawns_per_player": _pawns_per_player,
		"board_id": _board_id,
		"dice_id": _dice_id,
		"flag_id": _flag_id,
		"pawn_id": _pawn_id,
		"gameplay_mode": _gameplay_mode,
	}
	opts["dice_seed"] = absi(randi()) | 1
	if _play_mode == "local_pvp" and not _net_active():
		_init_local_slots_if_empty()
		var cnts: Dictionary = _local_pvp_counts()
		if int(cnts["total"]) < 2 or int(cnts["players"]) < 1:
			if _summary_lbl != null:
				_summary_lbl.text = "Pilih minimal 2 warna aktif (minimal 1 HUMAN)!"
			return
		var slots_out: Dictionary = {}
		var p_ord: int = 0
		var my_pc: int = clampi(int(_state.get("pc", 0)), 0, 3)
		for ci in range(4):
			var sd: Dictionary = _local_slots.get(ci, {"role": "off", "name": ""}) as Dictionary
			var role: String = String(sd.get("role", "off"))
			var nm: String = String(sd.get("name", "")).strip_edges()
			if role == "player":
				p_ord += 1
				if nm == "":
					if ci == my_pc or (p_ord == 1 and String((_local_slots.get(my_pc, {}) as Dictionary).get("role", "off")) != "player"):
						nm = PlayerProfile.player_name()
					else:
						nm = "Pemain %s" % TeamColors.short_name(ci)
			slots_out[ci] = {"role": role, "name": nm}
		opts["player_count"] = int(cnts["total"])
		opts["local_pvp"] = {
			"enabled": true,
			"slots": slots_out,
		}
		start_mode_requested.emit("ludo", opts)
		return
	if _net_active():
		if not MabarNet.is_host:
			if _summary_lbl != null:
				_summary_lbl.text = "Menunggu host memulai pertandingan..."
			return
		if LudoMabarScript.too_many(MabarNet.peers, _player_count):
			if _summary_lbl != null:
				_summary_lbl.text = "Pemain di room melebihi format ini — pilih 4 PEMAIN."
			return
		var teams: Dictionary = LudoMabarScript.assign_teams(MabarNet.peers, _player_count)
		var host_team: int = int(teams.get(MabarNet.peer_id, int(_state.get("pc", 0))))
		var peer_names: Dictionary = {}
		for p in MabarNet.peers:
			if p is Dictionary:
				peer_names[int(p.get("peerId", 0))] = String(p.get("name", "Player"))
		var match_token: String = "%s-%d" % [MabarNet.room_code if MabarNet.room_code != "" else "LUDO", Time.get_ticks_msec()]
		opts["mabar"] = {
			"peers": teams,
			"peer_names": peer_names,
			"host_peer": MabarNet.peer_id,
			"host_team": host_team,
			"match_token": match_token,
		}
		MabarNet.send_start(opts)
		return
	start_mode_requested.emit("ludo", opts)

# ---------------------------------------------------------------- SINKRON TAMPILAN
func sync_state(st: Dictionary) -> void:
	_state = st.duplicate()
	var incoming_board: String = String(_state.get("ludo_board", _state.get("map", ""))).strip_edges()
	if incoming_board != "":
		_board_id = incoming_board
		_state["map"] = incoming_board
		_state["ludo_board"] = incoming_board
	var pc: int = clampi(int(_state.get("pc", 0)), 0, TeamColors.NAMES.size() - 1)
	var pal: Dictionary = TeamColors.palette(pc)

	if _stage_frame != null:
		_stage_frame.set_frame_color(pal["glow"], 0.50)
	if _team_title != null:
		_team_title.add_theme_color_override("font_color", Color(pal["glow"]).lightened(0.6))

	_refresh_3d_preview(false)
	_refresh_color_swatches()
	_refresh_option_buttons()

func _refresh_option_buttons() -> void:
	if _net_active():
		_play_mode = "online"
	if _count_opt != null:
		var i4: int = _count_opt.get_item_index(4)
		if i4 >= 0:
			_count_opt.set_item_text(i4, "4P · ONLINE" if _play_mode == "online" else "4P · vs 3 AI")
	if _count_row != null:
		_count_row.visible = (_play_mode != "local_pvp")
	if _local_pvp_box != null:
		_local_pvp_box.visible = (_play_mode == "local_pvp")
	if _play_mode == "local_pvp":
		_init_local_slots_if_empty()
		_refresh_local_pvp_panel()
	if _online_box != null:
		_online_box.visible = (_play_mode == "online")
	_refresh_online_inline_panel()

	ToonKit.select_id(_mode_opt, 1 if _play_mode == "online" else (2 if _play_mode == "local_pvp" else 0))
	ToonKit.select_id(_count_opt, _player_count)
	ToonKit.select_id(_format_opt, _pawns_per_player)
	_dice_id = PlayerProfile.dice_id()
	_flag_id = PlayerProfile.flag_id()

	if _pawn_idx_lbl != null:
		var p_idx: int = 0
		for i in range(_pawn_list.size()):
			if String((_pawn_list[i] as Dictionary).get("id", "")) == _pawn_id:
				p_idx = i
				break
		_pawn_idx_lbl.text = "%d / %d" % [p_idx + 1, maxi(1, _pawn_list.size())]

	var gm_idx: int = _gameplay_mode_index(_gameplay_mode)
	var gm_d: Dictionary = GAMEPLAY_MODES[gm_idx] as Dictionary
	var gm_col: Color = gm_d.get("col", GOLD) as Color
	if _gmode_icon_tex != null:
		var ip: String = String(gm_d.get("icon_path", "res://assets/ui/toon/icon_rule_dice.png"))
		if ResourceLoader.exists(ip):
			_gmode_icon_tex.texture = load(ip) as Texture2D
	if _gmode_ring != null:
		_gmode_ring.add_theme_stylebox_override("panel", ToonStyle.with_margins(ToonStyle.sbox(Color(0.08, 0.24, 0.58), 16, gm_col, 2, 2), 4.0, 4.0, 4.0, 4.0))
	if _gmode_title_lbl != null:
		_gmode_title_lbl.text = String(gm_d.get("title", "KLASIK LUDO"))
		_gmode_title_lbl.add_theme_color_override("font_color", gm_col.lightened(0.18))
	if _gmode_sub_lbl != null:
		_gmode_sub_lbl.text = String(gm_d.get("sub", ""))
	if _gmode_idx_lbl != null:
		_gmode_idx_lbl.text = "%d / %d" % [gm_idx + 1, GAMEPLAY_MODES.size()]

	var li: Dictionary = LudoCatalog.get_lock_info(_board_id)
	var unlocked: bool = bool(li.get("unlocked", true))

	if _board_title_lbl != null:
		var ttl: String = LudoCatalog.get_board_title(_board_id).to_upper()
		var badge: String = String(li.get("badge", ""))
		if not unlocked and badge != "":
			ttl = "%s (%s)" % [ttl, badge]
		elif LudoCatalog.is_dlc_board(_board_id):
			ttl = "★ " + ttl
		_board_title_lbl.text = ttl
	if _board_sub_lbl != null:
		_board_sub_lbl.text = _board_blurb(_board_id)
	if _board_thumb != null and _thumb_key != _board_id:
		_thumb_key = _board_id
		_board_thumb.texture = _board_thumb_tex(_board_id)
	if _board_idx_lbl != null:
		_board_idx_lbl.text = "%d / %d" % [maxi(0, _board_ids.find(_board_id)) + 1, maxi(1, _board_ids.size())]

	var dli: Dictionary = LudoCatalog.get_dice_lock_info(_dice_id)
	var d_unlocked: bool = bool(dli.get("unlocked", true))
	var fli: Dictionary = LudoCatalog.get_flag_lock_info(_flag_id)
	var f_unlocked: bool = bool(fli.get("unlocked", true))
	if _start_btn != null:
		if not unlocked:
			_start_btn.text = ("BUKA PAPAN (%d VP)" % int(li.get("cost_vp", 0))) if bool(li.get("can_buy", false)) else ("TERKUNCI (%s)" % String(li.get("badge", "DLC")))
		elif not d_unlocked:
			_start_btn.text = ("BUKA DADU (%d VP)" % int(dli.get("cost_vp", 0))) if bool(dli.get("can_buy", false)) else ("DADU (%s)" % String(dli.get("badge", "DLC")))
		elif not f_unlocked:
			_start_btn.text = ("BUKA BENDERA (%d VP)" % int(fli.get("cost_vp", 0))) if bool(fli.get("can_buy", false)) else ("BENDERA (%s)" % String(fli.get("badge", "BP/DLC")))
		else:
			_start_btn.text = START_TXT
		_start_btn.queue_redraw()
	_refresh_mabar_start(unlocked and d_unlocked and f_unlocked)
	if _summary_lbl != null:
		if not unlocked:
			_summary_lbl.text = String(li.get("hint", "Papan DLC terkunci"))
		elif not d_unlocked:
			_summary_lbl.text = String(dli.get("hint", "Skin dadu DLC terkunci"))
		elif not f_unlocked:
			_summary_lbl.text = String(fli.get("hint", "Bendera markas terkunci (DLC / Battle Pass)"))
		else:
			var p_nm: String = String(PawnCatalog.find_pawn(_pawn_id).get("name", "Buddy Klasik"))
			var gm_nm: String = String(_gameplay_mode_info(_gameplay_mode).get("title", "KLASIK"))
			if _play_mode == "local_pvp":
				var cnts: Dictionary = _local_pvp_counts()
				var p_c: int = int(cnts["players"])
				var ai_c: int = int(cnts["ais"])
				if int(cnts["total"]) < 2 or p_c < 1:
					_summary_lbl.text = "⚠ Pilih minimal 2 warna aktif (minimal 1 HUMAN)!"
				else:
					var ai_part: String = (" + %d AI" % ai_c) if ai_c > 0 else ""
					_summary_lbl.text = "MABAR 1 HP · %d Human%s · %s · %d Pion · %s" % [
						p_c,
						ai_part,
						gm_nm,
						_pawns_per_player,
						LudoCatalog.get_board_title(_board_id),
					]
			else:
				_summary_lbl.text = "%s · %dP · %d Pion · %s · %s" % [
					gm_nm,
					_player_count,
					_pawns_per_player,
					p_nm,
					LudoCatalog.get_board_title(_board_id),
				]

# ---------------------------------------------------------------- PANEL MABAR OFFLINE 1 HP (PvP 1-4)
func _init_local_slots_if_empty() -> void:
	if _local_slots.size() == 4:
		return
	var pc: int = clampi(int(_state.get("pc", 0)), 0, 3)
	var diag: int = (pc + 2) % 4
	_local_slots.clear()
	for ci in range(4):
		var role: String = "off"
		if ci == pc or ci == diag:
			role = "player"
		_local_slots[ci] = {"role": role, "name": ""}

func _local_pvp_counts() -> Dictionary:
	var p_cnt: int = 0
	var ai_cnt: int = 0
	for ci in range(4):
		var r: String = String((_local_slots.get(ci, {}) as Dictionary).get("role", "off"))
		if r == "player":
			p_cnt += 1
		elif r == "ai":
			ai_cnt += 1
	return {"players": p_cnt, "ais": ai_cnt, "total": p_cnt + ai_cnt}

func _cycle_local_slot_role(color_idx: int) -> void:
	_init_local_slots_if_empty()
	var sd: Dictionary = _local_slots.get(color_idx, {"role": "off", "name": ""}) as Dictionary
	var cur: String = String(sd.get("role", "off"))
	var nxt: String = "ai" if cur == "player" else ("off" if cur == "ai" else "player")
	sd["role"] = nxt
	_local_slots[color_idx] = sd
	_refresh_option_buttons()

func _style_local_color_tile(b: Button, color_idx: int, role: String) -> void:
	var tcol: Color = ToonStyle.team_btn_color(color_idx)
	var bg: Color
	var bd: Color
	var fg: Color
	var role_txt: String
	if role == "player":
		bg = tcol
		bd = Color(1.0, 0.96, 0.72, 1.0)
		fg = ToonStyle.contrast_text(tcol)
		role_txt = "HUMAN"
	elif role == "ai":
		bg = tcol.darkened(0.48)
		bd = Color(1.0, 0.76, 0.24, 0.96)
		fg = Color(1.0, 0.94, 0.76)
		role_txt = "AI"
	else:
		bg = Color(0.08, 0.13, 0.26, 0.78)
		bd = Color(0.36, 0.46, 0.64, 0.45)
		fg = Color(0.64, 0.72, 0.86, 0.78)
		role_txt = "OFF"
	b.text = "%s\n%s" % [TeamColors.short_name(color_idx).to_upper(), role_txt]
	var sb_n: StyleBoxFlat = ToonStyle.with_margins(ToonStyle.sbox(bg, 14, bd, 3 if role == "player" else 2, 3 if role != "off" else 0), 4.0, 6.0, 4.0, 6.0)
	var sb_h: StyleBoxFlat = ToonStyle.with_margins(ToonStyle.sbox(bg.lightened(0.08), 14, bd, 3 if role == "player" else 2, 3 if role != "off" else 0), 4.0, 6.0, 4.0, 6.0)
	var sb_p: StyleBoxFlat = ToonStyle.with_margins(ToonStyle.sbox(bg.darkened(0.10), 14, bd, 2, 0), 4.0, 6.0, 4.0, 6.0)
	b.add_theme_stylebox_override("normal", sb_n)
	b.add_theme_stylebox_override("hover", sb_h)
	b.add_theme_stylebox_override("pressed", sb_p)
	b.add_theme_stylebox_override("focus", sb_n)
	for c_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c_name, fg)
	b.add_theme_font_size_override("font_size", 13)

func _build_local_pvp_panel() -> PanelContainer:
	_init_local_slots_if_empty()
	_local_slot_ui.clear()

	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_stylebox_override("panel", ToonStyle.with_margins(ToonStyle.sbox(Color(0.05, 0.17, 0.52, 0.90), 20, Color(0.46, 0.82, 1.0, 0.65), 2), 10.0, 8.0, 10.0, 8.0))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	box.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	vb.add_child(hdr)
	hdr.add_child(ToonKit.ToonPill.new("MABAR 1 HP", Color(0.16, 0.82, 0.52), Color(0.02, 0.12, 0.08), 11))
	_local_pvp_hdr_lbl = UiTheme.label("Tap kotak warna: HUMAN · AI · OFF", 11, Color(0.84, 0.95, 1.0), 2)
	_local_pvp_hdr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_local_pvp_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_local_pvp_hdr_lbl.clip_text = true
	hdr.add_child(_local_pvp_hdr_lbl)

	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)

	for ci in range(4):
		var cap_ci: int = ci
		var tile := Button.new()
		tile.focus_mode = Control.FOCUS_NONE
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.custom_minimum_size = Vector2(0, 62)
		tile.pressed.connect(func(): _cycle_local_slot_role(cap_ci))
		row.add_child(tile)
		_local_slot_ui[ci] = tile

	_refresh_local_pvp_panel()
	return box

func _refresh_local_pvp_panel() -> void:
	if _local_slot_ui.is_empty():
		return
	_init_local_slots_if_empty()
	var cnts: Dictionary = _local_pvp_counts()
	if _local_pvp_hdr_lbl != null:
		var p_c: int = int(cnts["players"])
		var ai_c: int = int(cnts["ais"])
		_local_pvp_hdr_lbl.text = "%d Human · %d AI (tap kotak ganti)" % [p_c, ai_c]
	for ci in range(4):
		var tile: Button = _local_slot_ui.get(ci, null) as Button
		if tile == null:
			continue
		var sd: Dictionary = _local_slots.get(ci, {"role": "off", "name": ""}) as Dictionary
		var role: String = String(sd.get("role", "off"))
		_style_local_color_tile(tile, ci, role)

# ---------------------------------------------------------------- KARTU PELUNCUR MABAR ONLINE
func _build_online_inline_panel() -> PanelContainer:
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_stylebox_override("panel", ToonStyle.with_margins(ToonStyle.sbox(Color(0.05, 0.17, 0.52, 0.88), 22, Color(0.50, 0.76, 1.0, 0.60), 2), 12.0, 10.0, 12.0, 10.0))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	box.add_child(vb)

	_online_idle_box = VBoxContainer.new()
	_online_idle_box.add_theme_constant_override("separation", 8)
	vb.add_child(_online_idle_box)

	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 8)
	_online_idle_box.add_child(hdr_row)
	hdr_row.add_child(ToonKit.ToonPill.new("ONLINE MABAR", Color(0.16, 0.80, 0.50), Color(0.02, 0.12, 0.08), 13))
	var hdr_lbl := UiTheme.label("Matchmaking Cepat atau Room Bareng Teman", 12, Color(0.82, 0.94, 1.0), 2)
	hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_lbl.clip_text = true
	hdr_row.add_child(hdr_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	_online_idle_box.add_child(btn_row)

	var qm_b := ToonKit.btn("MAIN CEPAT", "green", 15, Vector2(0, 46))
	qm_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qm_b.pressed.connect(_start_quick_match)
	btn_row.add_child(qm_b)

	var hub_b := ToonKit.btn("LOBI MABAR & ROOM", "gold", 15, Vector2(0, 46))
	hub_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hub_b.pressed.connect(_toggle_mabar)
	btn_row.add_child(hub_b)

	_online_room_box = VBoxContainer.new()
	_online_room_box.visible = false
	_online_room_box.add_theme_constant_override("separation", 6)
	vb.add_child(_online_room_box)

	var r_top := HBoxContainer.new()
	r_top.add_theme_constant_override("separation", 6)
	_online_room_box.add_child(r_top)

	_online_room_title = UiTheme.label("ROOM ------ · 1/4 PEMAIN", 13, GOLD, 3)
	_online_room_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_online_room_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_top.add_child(_online_room_title)

	var wait_b := ToonKit.btn("RUANG TUNGGU", "blue", 13, Vector2(124, 36))
	wait_b.pressed.connect(_toggle_mabar)
	r_top.add_child(wait_b)

	var copy_b := ToonKit.btn("SALIN", "gold", 13, Vector2(72, 36))
	copy_b.pressed.connect(func():
		if MabarNet.room_code != "":
			DisplayServer.clipboard_set(MabarNet.room_code)
			if _summary_lbl != null:
				_summary_lbl.text = "Kode room %s disalin! Bagikan ke teman." % MabarNet.room_code
	)
	r_top.add_child(copy_b)

	var leave_b := ToonKit.btn("KELUAR", "red", 13, Vector2(78, 36))
	leave_b.pressed.connect(func():
		MabarNet.disconnect_room()
		_refresh_option_buttons()
	)
	r_top.add_child(leave_b)

	_online_roster_lbl = UiTheme.label("Menunggu pemain bergabung...", 12, Color(0.84, 0.96, 1.0), 2)
	_online_roster_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_online_roster_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_online_room_box.add_child(_online_roster_lbl)

	return box

func _set_play_mode(mode_id: String) -> void:
	var target: String = "online" if mode_id == "online" else ("local_pvp" if mode_id == "local_pvp" else "offline")
	if target == _play_mode:
		return
	_play_mode = target
	if _play_mode == "local_pvp":
		_init_local_slots_if_empty()
	if _play_mode != "online" and _net_active():
		MabarNet.disconnect_room()
	_refresh_option_buttons()

func _start_quick_match() -> void:
	_play_mode = "online"
	if _mabar_modal == null:
		_mabar_modal = LudoMabarScript.new()
		_mabar_modal.z_index = 100
		_mabar_modal.z_as_relative = false
		_mabar_modal.top_level = true
		_mabar_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_mabar_modal.start_match_requested.connect(_on_start_pressed)
		add_child(_mabar_modal)
	_mabar_modal.open(int(_state.get("pc", 0)), _board_id, _player_count, true)

func _refresh_online_inline_panel() -> void:
	if _online_idle_box == null or _online_room_box == null:
		return
	var in_room: bool = _net_active()
	_online_idle_box.visible = not in_room
	_online_room_box.visible = in_room
	if not in_room:
		return
	var peers: Array = MabarNet.peers
	if _online_room_title != null:
		var role_tag: String = "HOST" if MabarNet.is_host else "TAMU"
		_online_room_title.text = "ROOM %s (%s) · %d/%d PEMAIN" % [MabarNet.room_code, role_tag, maxi(1, peers.size()), _player_count]
	if _online_roster_lbl != null:
		var teams: Dictionary = LudoMabarScript.assign_teams(peers, _player_count)
		var parts: Array = []
		for p_item in peers:
			if not (p_item is Dictionary):
				continue
			var pid: int = int(p_item.get("peerId", 0))
			var nm: String = String(p_item.get("name", "Player"))
			var me: String = "★ " if pid == MabarNet.peer_id else "● "
			var tm: int = int(teams.get(pid, -1))
			var col_nm: String = TeamColors.short_name(tm).to_upper() if tm >= 0 else "?"
			parts.append("%s%s (%s)" % [me, nm, col_nm])
		_online_roster_lbl.text = ", ".join(parts) if not parts.is_empty() else "Terhubung ke room %s" % MabarNet.room_code

# ---------------------------------------------------------------- MABAR (ONLINE)
func _net_active() -> bool:
	return MabarNet.is_online() and MabarNet.room_mode == "ludo" and not MabarNet.is_spectator

func _toggle_mabar() -> void:
	if _mabar_modal == null:
		_mabar_modal = LudoMabarScript.new()
		_mabar_modal.z_index = 100
		_mabar_modal.z_as_relative = false
		_mabar_modal.top_level = true
		_mabar_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_mabar_modal.start_match_requested.connect(_on_start_pressed)
		add_child(_mabar_modal)
	if _mabar_modal.visible:
		_mabar_modal.close()
		return
	_mabar_modal.open(int(_state.get("pc", 0)), _board_id, _player_count)

func _refresh_mabar_start(all_unlocked: bool) -> void:
	if _start_btn == null or not all_unlocked:
		return
	if _net_active():
		if MabarNet.is_host:
			_start_btn.text = "START MABAR (%d/%d) »" % [maxi(1, MabarNet.peers.size()), _player_count]
			_start_btn.disabled = false
		else:
			_start_btn.text = "MENUNGGU HOST MULAI..."
			_start_btn.disabled = true
	elif _play_mode == "online":
		_start_btn.text = "⚡ CARI LAWAN ONLINE »"
		_start_btn.disabled = false
	elif _play_mode == "local_pvp":
		var cnts: Dictionary = _local_pvp_counts()
		var ok_pvp: bool = (int(cnts["total"]) >= 2 and int(cnts["players"]) >= 1)
		_start_btn.text = ("MULAI MABAR %dP »" % int(cnts["total"])) if ok_pvp else "PILIH MIN. 2 WARNA"
		_start_btn.disabled = not ok_pvp
	else:
		_start_btn.disabled = false
	_start_btn.queue_redraw()

func _sync_peer_color_in_roster(pid: int, col: int) -> void:
	for p in MabarNet.peers:
		if p is Dictionary and int(p.get("peerId", 0)) == pid:
			p["color"] = col

func _mabar_color_owner(color_idx: int) -> Dictionary:
	if not _net_active():
		return {}
	for p in MabarNet.peers:
		if not (p is Dictionary):
			continue
		var pid: int = int(p.get("peerId", 0))
		if pid <= 0 or pid == MabarNet.peer_id:
			continue
		var pcol: int = int(_mabar_peer_colors.get(pid, int(p.get("color", 0))))
		if pcol == color_idx:
			return {"peer_id": pid, "name": String(p.get("name", "Pemain"))}
	return {}

func _first_available_mabar_color() -> int:
	for c in range(TeamColors.NAMES.size()):
		if _mabar_color_owner(c).is_empty():
			return c
	return int(_state.get("pc", 0))

func _refresh_color_swatches() -> void:
	var pc: int = clampi(int(_state.get("pc", 0)), 0, TeamColors.NAMES.size() - 1)
	var online: bool = _net_active()
	for k in _swatches.keys():
		var idx: int = int(k)
		var b: Button = _swatches[k] as Button
		var base_lbl: String = TeamColors.short_name(idx).to_upper()
		if online:
			var owner: Dictionary = _mabar_color_owner(idx)
			if not owner.is_empty():
				var oname: String = String(owner.get("name", "Pemain")).substr(0, 9)
				b.disabled = true
				b.modulate = Color(0.58, 0.60, 0.68, 0.78)
				ToonKit.style_team_btn(b, idx, false, "%s\n🔒 %s" % [base_lbl, oname])
				ToonSkin.team_button(b, idx, false)
			else:
				b.disabled = false
				b.modulate = Color(1, 1, 1, 1)
				ToonKit.style_team_btn(b, idx, idx == pc, ("%s ★" % base_lbl) if idx == pc else base_lbl)
				ToonSkin.team_button(b, idx, idx == pc)
		else:
			b.disabled = false
			b.modulate = Color(1, 1, 1, 1)
			ToonKit.style_team_btn(b, idx, idx == pc, ("%s ★" % base_lbl) if idx == pc else base_lbl)
			ToonSkin.team_button(b, idx, idx == pc)

func _on_mabar_changed(_txt: String, connected: bool) -> void:
	if not connected:
		_mabar_peer_colors.clear()
	_refresh_color_swatches()
	_refresh_option_buttons()

func _on_mabar_roster(peers: Array, _specs: int) -> void:
	if not _net_active():
		_mabar_peer_colors.clear()
		_refresh_color_swatches()
		_refresh_option_buttons()
		return
	var alive: Dictionary = {}
	for p in peers:
		if not (p is Dictionary):
			continue
		var pid: int = int(p.get("peerId", 0))
		if pid <= 0:
			continue
		alive[pid] = true
		if not _mabar_peer_colors.has(pid):
			_mabar_peer_colors[pid] = clampi(int(p.get("color", 0)), 0, 3)
		else:
			p["color"] = int(_mabar_peer_colors[pid])
	for old_pid in _mabar_peer_colors.keys():
		if not alive.has(int(old_pid)):
			_mabar_peer_colors.erase(old_pid)

	var my_pc: int = clampi(int(_state.get("pc", 0)), 0, 3)
	var conflict: Dictionary = _mabar_color_owner(my_pc)
	if not conflict.is_empty():
		var avail: int = _first_available_mabar_color()
		if avail != my_pc:
			_state["pc"] = avail
			_state["ec"] = TeamColors.enemy_for(avail)
			my_pc = avail
			state_changed.emit(_state.duplicate())
	if MabarNet.peer_id > 0:
		_mabar_peer_colors[MabarNet.peer_id] = my_pc
		_sync_peer_color_in_roster(MabarNet.peer_id, my_pc)
		MabarNet.send_packet({"t": "ludo_color", "color": my_pc})
		if MabarNet.is_host:
			MabarNet.send_packet({"t": "ludo_gmode_lobby", "gameplay_mode": _gameplay_mode})
			MabarNet.send_packet({"t": "ludo_board_lobby", "board_id": _board_id})
	sync_state(_state)

func _on_mabar_packet(pkt: Dictionary) -> void:
	if not _net_active():
		return
	var pt: String = String(pkt.get("t", ""))
	if pt == "ludo_gmode_lobby":
		if not MabarNet.is_host:
			var gm: String = String(pkt.get("gameplay_mode", "classic")).strip_edges().to_lower()
			if gm in ["classic", "powerup", "reverse", "meteor", "skill_card", "king_crown"]:
				_gameplay_mode = gm
				_refresh_option_buttons()
	elif pt == "ludo_board_lobby":
		if not MabarNet.is_host:
			var bid: String = String(pkt.get("board_id", "")).strip_edges()
			if bid != "":
				_board_id = bid
				_state["map"] = bid
				_state["ludo_board"] = bid
				_thumb_key = ""
				_refresh_option_buttons()
		return
	if pt != "ludo_color":
		return
	var from_pid: int = int(pkt.get("from", 0))
	var col: int = clampi(int(pkt.get("color", 0)), 0, 3)
	if from_pid <= 0:
		return
	_mabar_peer_colors[from_pid] = col
	_sync_peer_color_in_roster(from_pid, col)
	if from_pid != MabarNet.peer_id and col == int(_state.get("pc", 0)) and MabarNet.peer_id > from_pid:
		var avail: int = _first_available_mabar_color()
		if avail != col:
			_pick_color(avail)
			return
	_refresh_color_swatches()

func _on_mabar_match_started(opts: Dictionary) -> void:
	if MabarNet.room_mode != "ludo" or MabarNet.is_spectator:
		return
	var o: Dictionary = opts.duplicate(true)
	var mb: Dictionary = {}
	if o.get("mabar") is Dictionary:
		mb = o["mabar"]
	mb["net_role"] = "host" if MabarNet.is_host else "guest"
	mb["my_peer"] = MabarNet.peer_id
	o["mabar"] = mb
	if _mabar_modal != null:
		_mabar_modal.visible = false
	start_mode_requested.emit("ludo", o)

func _board_blurb(board_id: String) -> String:
	var d: Dictionary = LudoCatalog.load_board(board_id)
	var rules: Dictionary = d.get("rules", {}) as Dictionary
	var blurb: String = String(rules.get("blurb", "")).strip_edges()
	if blurb != "":
		return blurb
	return LudoCatalog.get_board_subtitle(board_id)
