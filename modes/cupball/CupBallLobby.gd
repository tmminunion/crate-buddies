extends VBoxContainer
# Lobi terisolasi untuk mode CUP BALL 5v5 (Futsal Stadion + Turnamen 3 Babak · Full-Screen).
# Katalog Stadion, Skin Bola, & Selebrasi Gol mandiri via BallCatalog (DLC, Shop VP, Battle Pass, Gift Misi).

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const ACCENT: Color = Color(0.16, 0.94, 0.56)   # sama dengan accent di ModeRegistry
const SubWidgets = preload("res://scripts/SubLobbyWidgets.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const SurvivalLobby = preload("res://modes/survival/SurvivalLobby.gd")
const BallCatalog = preload("res://modes/cupball/BallCatalog.gd")

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

var _state: Dictionary = {"map": "island", "diff": "normal", "pc": 0, "ec": 1}
var _format: String = "cup"       # "quick" (1 match) | "cup" (Turnamen 3 Babak)
var _ball_skin: String = "ball_classic"
var _celeb_id: String = "celeb_classic"
var _stage_frame: PanelContainer = null
var _stage_tex: TextureRect = null
var _stage_badge: Label = null
var _trophy_lbl: Label
var _swatches: Dictionary = {}
var _map_carousel: SubWidgets.MapCarousel = null
var _fmt_btns: Dictionary = {}
var _diff_btns: Dictionary = {}
var _ball_btns: Dictionary = {}
var _celeb_btns: Dictionary = {}
var _lock_bar: PanelContainer = null
var _lock_lbl: Label = null
var _buy_btn: Button = null
var _pending_buy_id: String = ""
var _start_btn: Button = null

func _ready() -> void:
	LobbyKit.mode_accent = ACCENT
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	_build_ui()
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null:
		if rc.has_signal("item_purchased"):
			rc.connect("item_purchased", func(_ok: bool, _id: String, msg: String):
				if _lock_lbl != null and msg != "":
					_lock_lbl.text = msg
				sync_state(_state)
			)
		if rc.has_signal("shop_loaded"):
			rc.connect("shop_loaded", func(_ok: bool, _data: Dictionary): sync_state(_state))
	sync_state(_state)

func _build_ui() -> void:
	var _hdr_right: Array = [LobbyKit.pill("5 vs 5 STADION", UiTheme.COL_GREEN, Color(1, 1, 1)), LobbyKit.pill("2 BABAK · 5 MENIT", UiTheme.COL_CYAN, Color(1, 1, 1))]
	var head := LobbyKit.sub_header("cupball", "CUP BALL · 5v5", 28, _hdr_right, func(): back_requested.emit())
	add_child(head)
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	add_child(body)

	# Kiri: Profil Piala + Karakter + Warna Tim Besar + Format (Full Height)
	var left := LobbyKit.hud_panel("TIM FUTSAL 5v5", ACCENT)
	left.size_flags_stretch_ratio = 0.90
	body.add_child(left)
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 10)
	left.body.add_child(lv)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	lv.add_child(top_bar)
	_trophy_lbl = LobbyKit.pill("PIALA TURNAMEN: 0", Color(0.74, 0.52, 0.08), Color(1.0, 0.96, 0.78))
	top_bar.add_child(_trophy_lbl)
	var cb_sp := Control.new()
	cb_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(cb_sp)
	_stage_badge = LobbyKit.pill("TIM BIRU · 5v5", Color(0.10, 0.42, 0.86), Color(1, 1, 1))
	top_bar.add_child(_stage_badge)

	_stage_frame = PanelContainer.new()
	_stage_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage_frame.custom_minimum_size = Vector2(0, 190)
	_stage_frame.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.03, 0.08, 0.18, 0.96), 16, ACCENT, 2, 0.55, 2))
	lv.add_child(_stage_frame)
	var cb_clip := PanelContainer.new()
	cb_clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	cb_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cb_clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var cb_csb := StyleBoxFlat.new()
	cb_csb.bg_color = Color(0.04, 0.08, 0.18, 1.0)
	cb_csb.set_corner_radius_all(12)
	cb_clip.add_theme_stylebox_override("panel", cb_csb)
	_stage_frame.add_child(cb_clip)
	_stage_tex = TextureRect.new()
	_stage_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_stage_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_stage_tex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_tex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cb_clip.add_child(_stage_tex)

	var color_box := PanelContainer.new()
	color_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_box.add_theme_stylebox_override("panel", LobbyKit.box(Color(0.025, 0.065, 0.165, 0.70), 18, Color(0.14, 0.84, 1.0, 0.78), 2, 4, 10))
	lv.add_child(color_box)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	color_box.add_child(cv)
	cv.add_child(UiTheme.label("PILIH WARNA JERSEY", 14, UiTheme.COL_GOLD, 5))
	var color_bar := HBoxContainer.new()
	color_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_bar.add_theme_constant_override("separation", 10)
	cv.add_child(color_bar)
	for i in range(TeamColors.NAMES.size()):
		var sw := Button.new()
		sw.focus_mode = Control.FOCUS_NONE
		sw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sw.custom_minimum_size = Vector2(0, 68)
		var idx_cap: int = i
		sw.pressed.connect(func():
			_state["pc"] = idx_cap
			_state["ec"] = TeamColors.enemy_for(idx_cap)
			state_changed.emit(_state.duplicate())
		)
		color_bar.add_child(sw)
		_swatches[i] = sw

	var fmt_bar := HBoxContainer.new()
	fmt_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	fmt_bar.add_theme_constant_override("separation", 10)
	lv.add_child(fmt_bar)
	for entry in [["cup", "Turnamen 3 Babak"], ["quick", "Quick Match"]]:
		var fb := Button.new()
		fb.text = String(entry[1])
		fb.focus_mode = Control.FOCUS_NONE
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.custom_minimum_size = Vector2(140, 42)
		fb.add_theme_font_size_override("font_size", 15)
		var f_cap: String = String(entry[0])
		fb.pressed.connect(func():
			_format = f_cap
			sync_state(_state)
		)
		fmt_bar.add_child(fb)
		_fmt_btns[f_cap] = fb

	lv.add_child(UiTheme.label("Pilih Stadion DLC, Bola 3D, & Selebrasi Gol! Menang 3 babak untuk Piala Emas.", 12, UiTheme.COL_MUTED))

	# Kanan: Stadion Carousel (Terisolasi dari TDM) + Bola + Selebrasi + Lock/Buy + AI + Start
	var right := LobbyKit.hud_panel("STADION, BOLA & SELEBRASI", ACCENT)
	right.size_flags_stretch_ratio = 1.10
	body.add_child(right)

	var rcol := VBoxContainer.new()
	rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rcol.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rcol.add_theme_constant_override("separation", 8)
	right.body.add_child(rcol)

	_map_carousel = SubWidgets.MapCarousel.new(BallCatalog.list_stadium_ids(), 176.0, Callable(BallCatalog, "list_stadium_ids"))
	_map_carousel.map_selected.connect(func(k: String):
		_state["map"] = k
		state_changed.emit(_state.duplicate())
		_refresh_unlock_state()
	)
	rcol.add_child(_map_carousel)

	# Pemilih Skin Bola (6 tekstur)
	var ball_bar := HBoxContainer.new()
	ball_bar.add_theme_constant_override("separation", 6)
	rcol.add_child(ball_bar)
	var b_lbl := UiTheme.label("BOLA:", 13, UiTheme.COL_GOLD, 4)
	b_lbl.custom_minimum_size = Vector2(78, 0)
	ball_bar.add_child(b_lbl)
	for bid in BallCatalog.BALL_ORDER:
		var b_cap: String = String(bid)
		var bb := Button.new()
		bb.focus_mode = Control.FOCUS_NONE
		bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bb.custom_minimum_size = Vector2(0, 34)
		bb.add_theme_font_size_override("font_size", 12)
		bb.pressed.connect(func():
			_ball_skin = b_cap
			_refresh_unlock_state()
		)
		ball_bar.add_child(bb)
		_ball_btns[b_cap] = bb

	# Pemilih Selebrasi Gol (5 efek)
	var celeb_bar := HBoxContainer.new()
	celeb_bar.add_theme_constant_override("separation", 6)
	rcol.add_child(celeb_bar)
	var c_lbl := UiTheme.label("SELEBRASI:", 13, UiTheme.COL_CYAN, 4)
	c_lbl.custom_minimum_size = Vector2(78, 0)
	celeb_bar.add_child(c_lbl)
	for cid in BallCatalog.CELEB_ORDER:
		var c_cap: String = String(cid)
		var cb := Button.new()
		cb.focus_mode = Control.FOCUS_NONE
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.custom_minimum_size = Vector2(0, 34)
		cb.add_theme_font_size_override("font_size", 12)
		cb.pressed.connect(func():
			_celeb_id = c_cap
			_refresh_unlock_state()
		)
		celeb_bar.add_child(cb)
		_celeb_btns[c_cap] = cb

	# Strip info kunci + tombol Beli VP instan (Offline-First)
	_lock_bar = PanelContainer.new()
	_lock_bar.visible = false
	_lock_bar.add_theme_stylebox_override("panel", LobbyKit.box(Color(0.22, 0.08, 0.04, 0.88), 12, Color(1.0, 0.68, 0.16, 0.9), 2, 4, 8))
	rcol.add_child(_lock_bar)
	var lh := HBoxContainer.new()
	lh.add_theme_constant_override("separation", 8)
	_lock_bar.add_child(lh)
	_lock_lbl = UiTheme.label("", 12, Color(1.0, 0.90, 0.64), 3)
	_lock_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lock_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lh.add_child(_lock_lbl)
	_buy_btn = Button.new()
	_buy_btn.text = "BELI VP"
	_buy_btn.focus_mode = Control.FOCUS_NONE
	_buy_btn.custom_minimum_size = Vector2(118, 32)
	_buy_btn.add_theme_font_size_override("font_size", 12)
	_buy_btn.pressed.connect(_on_buy_pressed)
	lh.add_child(_buy_btn)

	var diff_bar := HBoxContainer.new()
	diff_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	diff_bar.add_theme_constant_override("separation", 10)
	rcol.add_child(diff_bar)
	diff_bar.add_child(UiTheme.label("LEVEL AI:", 15, UiTheme.COL_GOLD, 5))
	var seg := PanelContainer.new()
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seg.add_theme_stylebox_override("panel", LobbyKit.box(Color(0.03, 0.08, 0.19, 0.72), 18, UiTheme.COL_OUTLINE, 2, 4, 4))
	diff_bar.add_child(seg)
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 6)
	seg.add_child(diff_row)
	for key in UiTheme.DIFF_KEYS:
		var b := Button.new()
		b.text = String(UiTheme.DIFFS[key]["name"])
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(90, 40)
		b.add_theme_font_size_override("font_size", 16)
		var k_cap: String = key
		b.pressed.connect(func():
			_state["diff"] = k_cap
			state_changed.emit(_state.duplicate())
		)
		diff_row.add_child(b)
		_diff_btns[key] = b

	_start_btn = LobbyKit.cta("⚽ START CUP BALL 5v5 »", Color(0.14, 0.84, 0.46), 68.0, 23)
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_btn.pressed.connect(_on_start_pressed)
	rcol.add_child(_start_btn)

func _first_locked_info() -> Dictionary:
	var std_info: Dictionary = BallCatalog.get_lock_info("stadium", String(_state.get("map", "island")))
	if not bool(std_info.get("unlocked", true)):
		return std_info
	var ball_info: Dictionary = BallCatalog.get_lock_info("ball", _ball_skin)
	if not bool(ball_info.get("unlocked", true)):
		return ball_info
	var cel_info: Dictionary = BallCatalog.get_lock_info("celeb", _celeb_id)
	if not bool(cel_info.get("unlocked", true)):
		return cel_info
	return {}

func _refresh_unlock_state() -> void:
	for bid in _ball_btns.keys():
		var b_btn: Button = _ball_btns[bid]
		var b_info: Dictionary = BallCatalog.get_lock_info("ball", String(bid))
		var b_name: String = String((BallCatalog.BALLS[bid] as Dictionary).get("name", String(bid)))
		var b_locked: bool = not bool(b_info.get("unlocked", true))
		b_btn.text = ("🔒 " + b_name) if b_locked else b_name
		UiTheme.style_segment(b_btn, String(bid) == _ball_skin, Color(1.0, 0.72, 0.16) if not b_locked else Color(0.65, 0.32, 0.16))

	for cid in _celeb_btns.keys():
		var c_btn: Button = _celeb_btns[cid]
		var c_info: Dictionary = BallCatalog.get_lock_info("celeb", String(cid))
		var c_name: String = String((BallCatalog.CELEBS[cid] as Dictionary).get("name", String(cid)))
		var c_locked: bool = not bool(c_info.get("unlocked", true))
		c_btn.text = ("🔒 " + c_name) if c_locked else c_name
		UiTheme.style_segment(c_btn, String(cid) == _celeb_id, UiTheme.COL_CYAN if not c_locked else Color(0.65, 0.32, 0.16))

	var locked: Dictionary = _first_locked_info()
	if _lock_bar != null:
		if locked.is_empty():
			_lock_bar.visible = false
			_pending_buy_id = ""
			if _start_btn != null:
				_start_btn.text = "⚽ START CUP BALL 5v5 »"
		else:
			_lock_bar.visible = true
			_lock_lbl.text = "🔒 " + String(locked.get("hint", "Item masih terkunci."))
			var can_buy: bool = bool(locked.get("can_buy", false))
			var cost_vp: int = int(locked.get("cost_vp", 0))
			_pending_buy_id = String(locked.get("buy_id", ""))
			_buy_btn.visible = can_buy and cost_vp > 0 and _pending_buy_id != ""
			_buy_btn.text = "BELI %d VP" % cost_vp
			if _start_btn != null:
				_start_btn.text = "🔒 BUKA ITEM TERKUNCI DULU"

func _on_buy_pressed() -> void:
	if _pending_buy_id == "":
		return
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and rc.has_method("purchase_item"):
		rc.call("purchase_item", _pending_buy_id)

func _on_start_pressed() -> void:
	var locked: Dictionary = _first_locked_info()
	if not locked.is_empty():
		_refresh_unlock_state()
		return
	start_mode_requested.emit("cupball", {
		"format": _format,
		"round": 1,
		"ball_skin": _ball_skin,
		"celeb_id": _celeb_id,
	})

func sync_state(state: Dictionary) -> void:
	_state = state.duplicate()
	var valid_stadiums: Array = BallCatalog.list_stadium_ids()
	if not valid_stadiums.has(String(_state.get("map", ""))):
		_state["map"] = "island"
	if _stage_tex == null:
		return
	var pc: int = int(_state["pc"])
	var pp: Dictionary = TeamColors.palette(pc)
	var stage_path: String = "res://assets/sub/stage_cupball.jpg" if ResourceLoader.exists("res://assets/sub/stage_cupball.jpg") else ("res://assets/squad/squad_%d.jpg" % clampi(pc, 0, 3))
	if ResourceLoader.exists(stage_path):
		_stage_tex.texture = load(stage_path) as Texture2D
	if _stage_frame != null:
		_stage_frame.add_theme_stylebox_override("panel", LobbyKit.neon_box(Color(0.03, 0.08, 0.18, 0.96), 16, pp["glow"], 2, 0.55, 2))
	if _stage_badge != null:
		_stage_badge.text = "TIM %s · 5v5" % TeamColors.color_name(pc).to_upper()
		var bsb := LobbyKit.neon_box(Color(pp["main"]).darkened(0.45), 14, pp["glow"], 2, 0.35, 3)
		bsb.content_margin_left = 12; bsb.content_margin_right = 12; bsb.content_margin_top = 4; bsb.content_margin_bottom = 4
		_stage_badge.add_theme_stylebox_override("normal", bsb)
	var prog: Dictionary = SurvivalLobby.load_progress()
	_trophy_lbl.text = "PIALA TURNAMEN: %d" % int(prog.get("cup_trophies", 0))
	for i in _swatches.keys():
		var pal: Dictionary = TeamColors.palette(int(i))
		var nm: String = String(TeamColors.NAMES[int(i)]).to_upper()
		UiTheme.style_swatch(_swatches[i], pal["main"], int(i) == pc, nm)
	if _map_carousel != null:
		_map_carousel.set_selected(String(_state["map"]))
	for f_k in _fmt_btns.keys():
		UiTheme.style_segment(_fmt_btns[f_k], String(f_k) == _format, UiTheme.COL_ORANGE)
	for k in _diff_btns.keys():
		UiTheme.style_segment(_diff_btns[k], k == String(_state["diff"]), UiTheme.DIFFS[k]["col"])
	_refresh_unlock_state()
