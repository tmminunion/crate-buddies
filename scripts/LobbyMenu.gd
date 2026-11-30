extends VBoxContainer
# Shell Main Menu (Hero Poster Carousel) + Router Lobi Modular.
# Daftar mode & script lobi dibaca otomatis dari ModeRegistry.gd — setiap mode
# memiliki folder sendiri di res://modes/<id>/ agar dapat dikerjakan paralel oleh banyak agent AI.

const UiTheme = preload("res://scripts/UiTheme.gd")
const ModeRegistry = preload("res://scripts/ModeRegistry.gd")
const Loc = preload("res://scripts/Loc.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")
const NEON: Color = Color(0.18, 0.86, 1.0)
const CARD_W: float = 318.0
const CARD_H: float = 420.0
const CARD_GAP: float = 16.0

signal colors_changed(player_idx: int, enemy_idx: int)
signal start_requested(map_key: String, difficulty: String, player_idx: int, enemy_idx: int)
signal mode_options(mode_id: String, options: Dictionary)

var _state: Dictionary = {
	"map": MapLoader.DEFAULT_ID,
	"diff": "normal",
	"pc": 0,
	"ec": 1,
}
var _mode_id: String = "tdm"
var _home: Control
var _hint: Label
var _home_color_label: Label
var _lang_btn: Button = null
var _modes_pill: Label = null
var _sec_lbl: Label = null
var _carousel_scroll: ScrollContainer
var _mode_cards: Array = []
var _mode_dots: Array = []
var _selected_mode_idx: int = 0
var _scroll_tween: Tween = null
var _lobbies: Dictionary = {}   # mode_id -> Control (di-instantiate otomatis dari ModeRegistry)


# ---------------------------------------------------------------- Latar Poster Mode (Gradient + Efek Dinamis)
class ModePosterArt extends Control:
	var top_col: Color
	var bot_col: Color
	var accent: Color
	var theme_id: String
	var is_open: bool
	var _t: float = 0.0

	func _init(tc: Color, bc: Color, ac: Color, tid: String, open_flag: bool) -> void:
		top_col = tc
		bot_col = bc
		accent = ac
		theme_id = tid
		is_open = open_flag
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		set_process(true)

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var sz := size
		if sz.x < 10.0 or sz.y < 10.0:
			return
		var steps := 14
		for i in range(steps):
			var f0: float = float(i) / float(steps)
			var f1: float = float(i + 1) / float(steps)
			var c: Color = top_col.lerp(bot_col, f0)
			if not is_open:
				c = c.lerp(Color(0.08, 0.10, 0.15), 0.35)
			draw_rect(Rect2(0.0, sz.y * f0, sz.x, sz.y * (f1 - f0) + 1.0), c)

		var ctr := Vector2(sz.x * 0.5, sz.y * 0.42)
		var pulse: float = 0.85 + 0.15 * sin(_t * 2.4)
		draw_circle(ctr, sz.x * 0.44 * pulse, Color(accent.r, accent.g, accent.b, 0.11 if is_open else 0.06))
		draw_circle(ctr, sz.x * 0.28, Color(accent.r, accent.g, accent.b, 0.18 if is_open else 0.09))

		if theme_id == "tdm":
			for r in range(6):
				var ang: float = -0.7 + float(r) * 0.28 + sin(_t * 0.8) * 0.04
				var p1 := ctr + Vector2(cos(ang), sin(ang)) * 18.0
				var p2 := ctr + Vector2(cos(ang), sin(ang)) * (sz.x * 0.72)
				draw_line(p1, p2, Color(accent.r, accent.g, accent.b, 0.16), 3.0, true)
			draw_arc(ctr + Vector2(0, 62), sz.x * 0.36, 0.0, TAU, 48, Color(accent.r, accent.g, accent.b, 0.32), 2.5, true)
		elif theme_id == "br":
			for k in range(3):
				var phase: float = fmod(_t * 0.22 + float(k) * 0.33, 1.0)
				var rad: float = lerpf(sz.x * 0.54, sz.x * 0.14, phase)
				var alpha: float = (1.0 - phase) * 0.45
				draw_arc(ctr, rad, 0.0, TAU, 56, Color(accent.r, accent.g, accent.b, alpha), 3.0, true)
			draw_arc(ctr, sz.x * 0.22, 0.0, TAU, 48, Color(0.25, 0.92, 1.0, 0.45), 2.0, true)
		elif theme_id == "racing":
			for s_i in range(8):
				var sy: float = sz.y * (0.14 + float(s_i) * 0.08)
				draw_line(Vector2(0.0, sy), Vector2(sz.x, sy - 22.0), Color(accent.r, accent.g, accent.b, 0.16), 2.5, true)
			var sq_sz: float = 16.0
			for cx in range(int(sz.x / sq_sz) + 1):
				for cy in range(2):
					var col_sq: Color = Color(1, 1, 1, 0.22) if ((cx + cy) % 2 == 0) else Color(0.05, 0.05, 0.08, 0.28)
					draw_rect(Rect2(float(cx) * sq_sz, sz.y * 0.11 + float(cy) * sq_sz, sq_sz, sq_sz), col_sq)
		elif theme_id == "ranked":
			for c_idx in range(3):
				var cy: float = sz.y * 0.20 + float(c_idx) * 26.0
				var pts := PackedVector2Array([
					Vector2(sz.x * 0.24, cy),
					Vector2(sz.x * 0.50, cy + 16.0),
					Vector2(sz.x * 0.76, cy),
				])
				draw_polyline(pts, Color(accent.r, accent.g, accent.b, 0.24), 4.0, true)
		elif theme_id == "tournament":
			var top_l := Vector2(sz.x * 0.12, 0.0)
			var top_r := Vector2(sz.x * 0.88, 0.0)
			draw_colored_polygon(PackedVector2Array([top_l, Vector2(sz.x * 0.42, sz.y * 0.72), Vector2(sz.x * 0.62, sz.y * 0.72)]), Color(accent.r, accent.g, accent.b, 0.09))
			draw_colored_polygon(PackedVector2Array([top_r, Vector2(sz.x * 0.38, sz.y * 0.72), Vector2(sz.x * 0.58, sz.y * 0.72)]), Color(accent.r, accent.g, accent.b, 0.09))
		elif theme_id == "bomb":
			# Lingkaran radar timer bom berdenyut + garis bahaya diagonal
			var bp: float = 0.75 + 0.25 * absf(sin(_t * 4.2))
			draw_arc(ctr, sz.x * 0.34 * bp, 0.0, TAU, 48, Color(accent.r, accent.g, accent.b, 0.38), 3.0, true)
			draw_arc(ctr, sz.x * 0.20, 0.0, TAU, 36, Color(1.0, 0.82, 0.18, 0.35), 2.0, true)
			for h_i in range(6):
				var hx: float = sz.x * (0.10 + float(h_i) * 0.16)
				draw_line(Vector2(hx, sz.y * 0.12), Vector2(hx + 22.0, sz.y * 0.18), Color(1.0, 0.78, 0.16, 0.22), 4.0, true)
		elif theme_id == "flags":
			# Pita bendera berkibar & dua tiang diagonal
			for f_i in range(3):
				var fy: float = sz.y * (0.18 + float(f_i) * 0.10)
				var wave: float = sin(_t * 3.0 + float(f_i)) * 8.0
				draw_line(Vector2(sz.x * 0.14, fy), Vector2(sz.x * 0.86, fy + wave), Color(accent.r, accent.g, accent.b, 0.24), 4.0, true)
			draw_line(Vector2(sz.x * 0.22, sz.y * 0.14), Vector2(sz.x * 0.32, sz.y * 0.56), Color(1, 1, 1, 0.22), 3.0, true)
			draw_line(Vector2(sz.x * 0.78, sz.y * 0.14), Vector2(sz.x * 0.68, sz.y * 0.56), Color(1, 1, 1, 0.22), 3.0, true)
		elif theme_id == "kill":
			# Bidikan crosshair tajam + garis slash aksi
			draw_arc(ctr, sz.x * 0.26, 0.0, TAU, 48, Color(accent.r, accent.g, accent.b, 0.38), 2.5, true)
			draw_line(ctr + Vector2(-sz.x * 0.36, 0), ctr + Vector2(sz.x * 0.36, 0), Color(accent.r, accent.g, accent.b, 0.26), 2.0, true)
			draw_line(ctr + Vector2(0, -sz.x * 0.36), ctr + Vector2(0, sz.x * 0.36), Color(accent.r, accent.g, accent.b, 0.26), 2.0, true)
		elif theme_id == "fortress":
			# Siluet menara benteng & 3 panji takluk berkibar
			draw_rect(Rect2(sz.x * 0.20, sz.y * 0.36, sz.x * 0.60, sz.y * 0.16), Color(accent.r, accent.g, accent.b, 0.18))
			for fi in range(3):
				var fx: float = sz.x * (0.28 + float(fi) * 0.22)
				var fw: float = sin(_t * 3.5 + float(fi)) * 4.0
				draw_line(Vector2(fx, sz.y * 0.36), Vector2(fx, sz.y * 0.14), Color(1, 0.92, 0.65, 0.36), 2.5, true)
				draw_line(Vector2(fx, sz.y * 0.17), Vector2(fx + 22.0, sz.y * 0.19 + fw), Color(accent.r, accent.g, accent.b, 0.45), 6.0, true)
		elif theme_id == "koth":
			draw_arc(ctr, sz.x * (0.24 + sin(_t * 2.5) * 0.03), 0.0, TAU, 48, Color(accent.r, accent.g, accent.b, 0.40), 3.0, true)
			draw_arc(ctr, sz.x * 0.14, 0.0, TAU, 36, Color(1, 0.92, 0.5, 0.28), 2.0, true)
		elif theme_id == "zombie":
			for zi in range(3):
				var zr: float = sz.x * (0.12 + float(zi) * 0.11 + fmod(_t * 0.08, 0.08))
				draw_arc(ctr, zr, 0.0, TAU, 36, Color(accent.r, accent.g, accent.b, 0.24), 2.2, true)
		elif theme_id == "payload":
			var px: float = sz.x * (0.30 + (sin(_t * 1.6) * 0.5 + 0.5) * 0.40)
			draw_line(Vector2(sz.x * 0.10, sz.y * 0.42), Vector2(sz.x * 0.90, sz.y * 0.42), Color(1, 1, 1, 0.22), 3.0, true)
			draw_rect(Rect2(px - 22.0, sz.y * 0.26, 44.0, 26.0), Color(accent.r, accent.g, accent.b, 0.36))
		elif theme_id == "bossraid":
			var ang: float = _t * 1.4
			draw_arc(ctr, sz.x * 0.24, 0.0, TAU, 40, Color(accent.r, accent.g, accent.b, 0.36), 3.0, true)
			draw_line(ctr, ctr + Vector2(cos(ang), sin(ang)) * sz.x * 0.42, Color(1.0, 0.2, 0.3, 0.45), 4.0, true)
		elif theme_id == "sumo":
			var sr: float = sz.x * (0.34 - fmod(_t * 0.07, 0.18))
			draw_arc(ctr, sr, 0.0, TAU, 48, Color(0.98, 0.24, 0.68, 0.42), 3.5, true)
			draw_arc(ctr, sz.x * 0.14, 0.0, TAU, 32, Color(accent.r, accent.g, accent.b, 0.32), 2.0, true)
		elif theme_id == "tank":
			var tang: float = sin(_t * 1.1) * 0.45
			draw_rect(Rect2(ctr.x - 36.0, ctr.y - 18.0, 72.0, 36.0), Color(accent.r, accent.g, accent.b, 0.26))
			draw_arc(ctr, 20.0, 0.0, TAU, 32, Color(accent.r, accent.g, accent.b, 0.45), 3.0, true)
			draw_line(ctr, ctr + Vector2(cos(tang), sin(tang)) * 56.0, Color(1.0, 0.88, 0.34, 0.55), 5.5, true)

		for i in range(6):
			var yf: float = 0.54 + float(i) * 0.078
			var a: float = float(i + 1) * 0.135
			draw_rect(Rect2(0.0, sz.y * yf, sz.x, sz.y * 0.09), Color(0.03, 0.05, 0.11, a))


# ---------------------------------------------------------------- Setup & Routing
func _ready() -> void:
	_home = _build_home()
	add_child(_home)
	_build_registered_lobbies()
	show_home()

func _build_registered_lobbies() -> void:
	_lobbies.clear()
	for m in ModeRegistry.MODES:
		var mid: String = String(m["id"])
		var lpath: String = String(m.get("lobby_script", ""))
		if lpath == "":
			continue
		var script_res := load(lpath)
		if script_res == null:
			continue
		var lob: Control = script_res.new()
		lob.visible = false
		add_child(lob)
		lob.back_requested.connect(show_home)
		lob.state_changed.connect(_on_lobby_state_changed)
		lob.start_mode_requested.connect(_on_lobby_start_requested)
		_lobbies[mid] = lob

func _on_lobby_state_changed(new_state: Dictionary) -> void:
	var old_pc: int = int(_state["pc"])
	var old_ec: int = int(_state["ec"])
	_state = new_state.duplicate()
	_refresh()
	if int(_state["pc"]) != old_pc or int(_state["ec"]) != old_ec:
		colors_changed.emit(int(_state["pc"]), int(_state["ec"]))

func _on_lobby_start_requested(mode_id: String, opts: Dictionary) -> void:
	_mode_id = mode_id
	mode_options.emit(mode_id, opts)
	start_requested.emit(String(_state["map"]), String(_state["diff"]), int(_state["pc"]), int(_state["ec"]))


func _apply_language() -> void:
	if _lang_btn != null:
		_lang_btn.text = Loc.lang_label()
	if _modes_pill != null:
		_modes_pill.text = Loc.f("menu.modes_pill", [ModeRegistry.MODES.size()], "%d MODE")
	if _sec_lbl != null:
		_sec_lbl.text = Loc.t("menu.modes_header", "MODE GAME")
	if _hint != null:
		_hint.text = Loc.t("menu.hint", "Geser kartu atau ketuk mode untuk mulai bertempur / balapan!")
	for entry in _mode_cards:
		var m: Dictionary = entry["mode"]
		var mid: String = String(m["id"])
		var is_open: bool = bool(m["open"])
		var bl: Label = entry.get("badge_l", null)
		if bl != null:
			bl.text = Loc.t("mode.%s.badge" % mid, String(m["badge"]))
		var tl: Label = entry.get("title_l", null)
		if tl != null:
			tl.text = Loc.t("mode.%s.name" % mid, String(m["name"]))
		var sl: Label = entry.get("sub_l", null)
		if sl != null:
			sl.text = Loc.t("mode.%s.sub" % mid, String(m["sub"]))
		var cta: Button = entry.get("cta_btn", null)
		if cta != null:
			cta.text = Loc.t("menu.play", "MAIN ▶") if is_open else Loc.t("menu.soon", "SEGERA HADIR")
	for k in _lobbies.keys():
		Loc.translate_tree(_lobbies[k])

func show_home() -> void:
	_home.visible = true
	for k in _lobbies.keys():
		(_lobbies[k] as Control).visible = false
	_apply_language()
	_hint.add_theme_color_override("font_color", UiTheme.COL_MUTED)
	_refresh()

func show_lobby() -> void:
	_home.visible = false
	var opened: bool = false
	for k in _lobbies.keys():
		var vis: bool = (String(k) == _mode_id)
		(_lobbies[k] as Control).visible = vis
		if vis:
			opened = true
	if not opened and _lobbies.has("tdm"):
		(_lobbies["tdm"] as Control).visible = true
	_refresh()
	if _lobbies.has(_mode_id):
		Loc.translate_tree(_lobbies[_mode_id])

func show_br() -> void:
	_mode_id = "br"
	show_lobby()

func _open_mode(mode_id: String) -> void:
	_mode_id = mode_id
	show_lobby()


# ---------------------------------------------------------------- BERANDA (HERO POSTER CAROUSEL)
func _build_home() -> Control:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root.add_child(header)

	var prof_chip := PanelContainer.new()
	var chip_sb: StyleBoxFlat = _neon_box(Color(0.05, 0.09, 0.20, 0.92), 14, Color(NEON.r, NEON.g, NEON.b, 0.8), 2, 0.4)
	chip_sb.set_content_margin_all(8)
	prof_chip.add_theme_stylebox_override("panel", chip_sb)
	header.add_child(prof_chip)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 8)
	prof_chip.add_child(ph)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 0)
	ph.add_child(pv)
	var pn := UiTheme.label("Cup Buddy", 17, UiTheme.COL_GOLD, 5)
	pn.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	pv.add_child(pn)
	var pl := UiTheme.label("LV. 1 · SQUAD LEADER", 11, UiTheme.COL_MUTED)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	pv.add_child(pl)
	_home_color_label = UiTheme.pill("BIRU DONGKER", Color(0.09, 0.20, 0.50), Color(1, 1, 1))
	ph.add_child(_home_color_label)

	var title := UiTheme.label("THE CUP TIP", 46, UiTheme.COL_GOLD, 10)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	title.add_theme_constant_override("shadow_offset_y", 4)
	header.add_child(title)

	var right_pills := HBoxContainer.new()
	right_pills.add_theme_constant_override("separation", 8)
	header.add_child(right_pills)
	_lang_btn = UiTheme.btn(Loc.lang_label(), Color(0.14, 0.24, 0.44), 15, Vector2(92, 38))
	_lang_btn.pressed.connect(func():
		Loc.cycle_lang()
		_apply_language()
	)
	right_pills.add_child(_lang_btn)
	right_pills.add_child(UiTheme.pill("OFFLINE · AI", UiTheme.COL_GREEN, Color(1, 1, 1)))
	_modes_pill = UiTheme.pill(Loc.f("menu.modes_pill", [ModeRegistry.MODES.size()], "%d MODE"), Color(0.22, 0.30, 0.48), UiTheme.COL_GOLD)
	right_pills.add_child(_modes_pill)

	var sec_row := HBoxContainer.new()
	sec_row.add_theme_constant_override("separation", 14)
	sec_row.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(sec_row)
	sec_row.add_child(_fx_line())
	_sec_lbl = UiTheme.label(Loc.t("menu.modes_header", "MODE GAME"), 26, NEON, 6)
	sec_row.add_child(_sec_lbl)
	sec_row.add_child(_fx_line())

	var car_row := HBoxContainer.new()
	car_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	car_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	car_row.add_theme_constant_override("separation", 10)
	root.add_child(car_row)

	var prev_btn := _fx_btn("◀", Color(0.05, 0.11, 0.24), 38, Vector2(64, 160), NEON)
	prev_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prev_btn.pressed.connect(func(): _select_mode_card(_selected_mode_idx - 1))
	car_row.add_child(prev_btn)

	_carousel_scroll = ScrollContainer.new()
	_carousel_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_carousel_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_carousel_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_carousel_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_carousel_scroll.scroll_deadzone = 12
	car_row.add_child(_carousel_scroll)

	var track := HBoxContainer.new()
	track.size_flags_vertical = Control.SIZE_EXPAND_FILL
	track.add_theme_constant_override("separation", int(CARD_GAP))
	track.alignment = BoxContainer.ALIGNMENT_CENTER
	_carousel_scroll.add_child(track)

	var pad_l := Control.new()
	pad_l.custom_minimum_size = Vector2(6, 0)
	track.add_child(pad_l)

	_mode_cards.clear()
	for i in range(ModeRegistry.MODES.size()):
		var entry: Dictionary = _make_poster_card(ModeRegistry.MODES[i], i)
		track.add_child(entry["card"])
		_mode_cards.append(entry)

	var pad_r := Control.new()
	pad_r.custom_minimum_size = Vector2(6, 0)
	track.add_child(pad_r)

	var next_btn := _fx_btn("▶", Color(0.05, 0.11, 0.24), 38, Vector2(64, 160), NEON)
	next_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	next_btn.pressed.connect(func(): _select_mode_card(_selected_mode_idx + 1))
	car_row.add_child(next_btn)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 16)
	root.add_child(foot)

	var dots_row := HBoxContainer.new()
	dots_row.add_theme_constant_override("separation", 8)
	foot.add_child(dots_row)
	_mode_dots.clear()
	for i in range(ModeRegistry.MODES.size()):
		var dot := Button.new()
		dot.focus_mode = Control.FOCUS_NONE
		dot.custom_minimum_size = Vector2(32, 12)
		var idx_cap: int = i
		dot.pressed.connect(func(): _select_mode_card(idx_cap))
		dots_row.add_child(dot)
		_mode_dots.append(dot)

	_hint = UiTheme.label("", 14, UiTheme.COL_MUTED, 4)
	foot.add_child(_hint)
	return root

func _make_poster_card(m: Dictionary, idx: int) -> Dictionary:
	var is_open: bool = bool(m["open"])
	var accent: Color = m["accent"]
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(CARD_W, 0)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	card.add_theme_stylebox_override("panel", _neon_box(Color(0.05, 0.08, 0.17), 16, Color(0.22, 0.30, 0.46), 2, 0.0))

	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_child(layer)

	layer.add_child(ModePosterArt.new(m["top_col"], m["bot_col"], accent, String(m["theme"]), is_open))

	var hero_tex := TextureRect.new()
	hero_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hero_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_tex.texture = UiTheme.PORTRAITS[clampi(int(m["portrait"]), 0, UiTheme.PORTRAITS.size() - 1)]
	var rival_idx: int = int(m.get("rival_portrait", -1))
	var rival_tex: TextureRect = null

	if rival_idx >= 0:
		hero_tex.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		hero_tex.offset_left = -132.0
		hero_tex.offset_right = 28.0
		hero_tex.offset_top = -142.0
		hero_tex.offset_bottom = 66.0
		layer.add_child(hero_tex)

		rival_tex = TextureRect.new()
		rival_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rival_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rival_tex.flip_h = true
		rival_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rival_tex.texture = UiTheme.PORTRAITS[clampi(rival_idx, 0, UiTheme.PORTRAITS.size() - 1)]
		rival_tex.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		rival_tex.offset_left = -28.0
		rival_tex.offset_right = 132.0
		rival_tex.offset_top = -142.0
		rival_tex.offset_bottom = 66.0
		layer.add_child(rival_tex)
	else:
		hero_tex.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		hero_tex.offset_left = -98.0
		hero_tex.offset_right = 98.0
		hero_tex.offset_top = -148.0
		hero_tex.offset_bottom = 66.0
		if not is_open:
			hero_tex.modulate = Color(0.76, 0.80, 0.88, 0.88)
		layer.add_child(hero_tex)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 14)
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	layer.add_child(margin)

	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", 6)
	ov.mouse_filter = Control.MOUSE_FILTER_PASS
	margin.add_child(ov)

	var top_badge := UiTheme.pill(String(m["badge"]), accent.darkened(0.28) if is_open else Color(0.14, 0.17, 0.26), Color(1, 1, 1) if is_open else UiTheme.COL_MUTED)
	top_badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	top_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(top_badge)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(spacer)

	var title_l := UiTheme.label(String(m["name"]), 30, Color(1, 1, 1) if is_open else Color(0.84, 0.88, 0.96), 8)
	title_l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	title_l.add_theme_constant_override("shadow_offset_y", 3)
	title_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(title_l)

	var sub_l := UiTheme.label(String(m["sub"]), 14, Color(0.92, 0.96, 1.0) if is_open else UiTheme.COL_MUTED, 4)
	sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(sub_l)

	var mode_id: String = String(m["id"])
	var mode_clean_name: String = String(m["name"]).replace("\n", " ")
	var cta_btn: Button
	if is_open:
		var cta_col: Color = UiTheme.COL_GOLD if idx == 0 else UiTheme.COL_GREEN
		cta_btn = _fx_btn("MAIN ▶", cta_col.darkened(0.18), 24, Vector2(224, 62), cta_col.lightened(0.3))
	else:
		cta_btn = _fx_btn("SEGERA HADIR", Color(0.12, 0.15, 0.24), 18, Vector2(224, 54), Color(0.40, 0.46, 0.60))
	cta_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cta_btn.pressed.connect(func():
		_select_mode_card(idx)
		if is_open:
			_open_mode(mode_id)
		else:
			_hint.text = "%s sedang disiapkan untuk update berikutnya!" % mode_clean_name
			_hint.add_theme_color_override("font_color", UiTheme.COL_GOLD)
	)
	ov.add_child(cta_btn)

	layer.gui_input.connect(func(ev: InputEvent):
		var mb := ev as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if _selected_mode_idx == idx:
				if is_open:
					_open_mode(mode_id)
				else:
					_hint.text = "%s sedang disiapkan untuk update berikutnya!" % mode_clean_name
					_hint.add_theme_color_override("font_color", UiTheme.COL_GOLD)
			else:
				_select_mode_card(idx)
	)

	return {"card": card, "mode": m, "hero_tex": hero_tex, "rival_tex": rival_tex, "cta_btn": cta_btn, "badge_l": top_badge, "title_l": title_l, "sub_l": sub_l}

func _select_mode_card(idx: int) -> void:
	if _mode_cards.is_empty():
		return
	_selected_mode_idx = clampi(idx, 0, _mode_cards.size() - 1)
	_refresh_carousel()
	if _carousel_scroll != null:
		var vis_w: float = _carousel_scroll.size.x if _carousel_scroll.size.x > 100.0 else 900.0
		var target_x: float = maxf(0.0, 6.0 + float(_selected_mode_idx) * (CARD_W + CARD_GAP) + CARD_W * 0.5 - vis_w * 0.5)
		if _scroll_tween != null and _scroll_tween.is_valid():
			_scroll_tween.kill()
		_scroll_tween = create_tween()
		_scroll_tween.tween_property(_carousel_scroll, "scroll_horizontal", int(target_x), 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _refresh_carousel() -> void:
	var pc: int = int(_state["pc"])
	var ec: int = int(_state["ec"])
	for i in range(_mode_cards.size()):
		var entry: Dictionary = _mode_cards[i]
		var card: PanelContainer = entry["card"]
		var m: Dictionary = entry["mode"]
		var sel: bool = (i == _selected_mode_idx)
		var is_open: bool = bool(m["open"])
		var acc: Color = m["accent"]
		var border_col: Color = acc.lightened(0.35) if (sel and is_open) else (UiTheme.COL_GOLD if sel else Color(0.22, 0.30, 0.46))
		var sb: StyleBoxFlat = _neon_box(Color(0.05, 0.08, 0.17), 16, border_col, 4 if sel else 2, 0.9 if (sel and is_open) else (0.5 if sel else 0.0))
		if sel:
			sb.shadow_size = 16
		card.add_theme_stylebox_override("panel", sb)
		var cta: Button = entry.get("cta_btn", null)
		if cta != null and is_open:
			var cta_col: Color = UiTheme.COL_GOLD if sel else UiTheme.COL_GREEN
			_style_fx_btn(cta, cta_col.darkened(0.18), cta_col.lightened(0.3))
		var mid: String = String(m["id"])
		if mid == "tdm" or mid == "racing":
			var ht: TextureRect = entry["hero_tex"]
			if ht != null:
				ht.texture = UiTheme.PORTRAITS[clampi(pc, 0, UiTheme.PORTRAITS.size() - 1)]
			if mid == "tdm" and entry["rival_tex"] != null:
				(entry["rival_tex"] as TextureRect).texture = UiTheme.PORTRAITS[clampi(ec, 0, UiTheme.PORTRAITS.size() - 1)]

	for i in range(_mode_dots.size()):
		var dot: Button = _mode_dots[i]
		var sel: bool = (i == _selected_mode_idx)
		dot.custom_minimum_size = Vector2(48 if sel else 18, 12)
		var dsb := StyleBoxFlat.new()
		dsb.bg_color = UiTheme.COL_GOLD if sel else Color(1, 1, 1, 0.25)
		dsb.set_corner_radius_all(5)
		dot.add_theme_stylebox_override("normal", dsb)
		dot.add_theme_stylebox_override("hover", dsb)
		dot.add_theme_stylebox_override("pressed", dsb)

func _refresh() -> void:
	if _home_color_label == null:
		return
	var pc: int = int(_state["pc"])
	var pp: Dictionary = TeamColors.palette(pc)
	_home_color_label.text = TeamColors.color_name(pc).to_upper()
	var hc_sb := UiTheme.comic_box(pp["main"], 14, UiTheme.COL_OUTLINE, 3, 5)
	hc_sb.content_margin_left = 12
	hc_sb.content_margin_right = 12
	hc_sb.content_margin_top = 5
	hc_sb.content_margin_bottom = 5
	_home_color_label.add_theme_stylebox_override("normal", hc_sb)
	_refresh_carousel()
	for k in _lobbies.keys():
		var lob: Control = _lobbies[k]
		if lob.has_method("sync_state"):
			lob.sync_state(_state)


# ---------------------------------------------------------------- Latar layar penuh & gaya futuristik
func _neon_box(bg: Color, radius: int, border: Color, bw: int, glow: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.shadow_color = Color(border.r, border.g, border.b, glow * 0.6)
	sb.shadow_size = 10 if glow > 0.0 else 0
	sb.shadow_offset = Vector2.ZERO
	return sb

func _fx_btn(txt: String, fill: Color, fs: int, min_size: Vector2, neon: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	b.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.10, 0.9))
	b.add_theme_constant_override("outline_size", 5)
	_style_fx_btn(b, fill, neon)
	return b

func _style_fx_btn(b: Button, fill: Color, neon: Color) -> void:
	b.add_theme_stylebox_override("normal", _neon_box(fill, 12, neon, 2, 0.55))
	b.add_theme_stylebox_override("hover", _neon_box(fill.lightened(0.12), 12, neon.lightened(0.25), 3, 0.8))
	b.add_theme_stylebox_override("pressed", _neon_box(fill.darkened(0.15), 12, neon, 3, 0.35))

func _fx_line() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(NEON.r, NEON.g, NEON.b, 0.45)
	r.custom_minimum_size = Vector2(0, 3)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
