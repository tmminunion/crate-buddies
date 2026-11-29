extends VBoxContainer
# Menu utama & lobi bergaya Hero Poster Carousel + Vector Cartoon Game:
#   - Beranda: header profil ringkas + 4 kartu poster mode vertikal yang bisa digeser (swipe/panah)
#              bergaya hero poster (Team Deathmatch, Battle Royale, Ranked, Turnamen).
#   - Lobi   : 4 slot skuad pemain (4v4v4v4, 4 markas) dengan warna pilihan user,
#              pilih arena, level AI, dan tombol mulai chunky bergaris tepi tebal.
#   - BR     : pratinjau peta & zona menyempit + aturan main Battle Royale.

const TeamColors = preload("res://scripts/TeamColors.gd")
const PORTRAITS: Array = [
	preload("res://assets/portraits/buddy_0.png"),
	preload("res://assets/portraits/buddy_1.png"),
	preload("res://assets/portraits/buddy_2.png"),
	preload("res://assets/portraits/buddy_3.png"),
]

signal colors_changed(player_idx: int, enemy_idx: int)
signal start_requested(map_key: String, difficulty: String, player_idx: int, enemy_idx: int)
signal mode_options(mode_id: String, options: Dictionary)   # dikirim tepat sebelum start_requested

# ---- Palet Vector Cartoon Game ----
const COL_OUTLINE := Color(0.05, 0.08, 0.14, 1.0)
const COL_PANEL := Color(0.11, 0.17, 0.30, 0.98)
const COL_CARD := Color(0.15, 0.23, 0.40, 1.0)
const COL_CARD_ON := Color(0.11, 0.32, 0.56, 1.0)
const COL_CARD_LOCK := Color(0.10, 0.13, 0.21, 0.94)
const COL_TEXT := Color(0.99, 0.99, 1.0)
const COL_MUTED := Color(0.70, 0.80, 0.94)
const COL_GOLD := Color(1.0, 0.80, 0.14)
const COL_ORANGE := Color(1.0, 0.50, 0.12)
const COL_CYAN := Color(0.20, 0.86, 1.0)
const COL_GREEN := Color(0.14, 0.82, 0.44)

const MODES: Array = [
	{
		"id": "tdm",
		"name": "TEAM\nDEATHMATCH",
		"badge": "4v4v4v4 · 4 MARKAS",
		"sub": "Skuad 4 pemain · Offline lawan AI",
		"open": true,
		"top_col": Color(0.06, 0.22, 0.58),
		"bot_col": Color(0.05, 0.10, 0.28),
		"accent": Color(0.18, 0.86, 1.0),
		"portrait": 0,
		"rival_portrait": 1,
		"theme": "tdm",
	},
	{
		"id": "br",
		"name": "BATTLE\nROYALE",
		"badge": "16 PEMAIN · ZONA",
		"sub": "Zona menyempit · tim terakhir menang",
		"open": true,
		"top_col": Color(0.32, 0.10, 0.54),
		"bot_col": Color(0.14, 0.06, 0.24),
		"accent": Color(1.0, 0.46, 0.18),
		"portrait": 2,
		"rival_portrait": -1,
		"theme": "br",
	},
	{
		"id": "racing",
		"name": "CUP\nRACING",
		"badge": "6 PEMBALAP · DRIFT CTR",
		"sub": "Balap kart drift + item box ala CTR",
		"open": true,
		"top_col": Color(0.76, 0.24, 0.08),
		"bot_col": Color(0.24, 0.06, 0.08),
		"accent": Color(1.0, 0.84, 0.14),
		"portrait": 0,
		"rival_portrait": -1,
		"theme": "racing",
	},
	{
		"id": "ranked",
		"name": "RANKED\nARENA",
		"badge": "KOMPETITIF",
		"sub": "Peringkat musim · segera hadir",
		"open": false,
		"top_col": Color(0.42, 0.10, 0.18),
		"bot_col": Color(0.14, 0.05, 0.10),
		"accent": Color(1.0, 0.78, 0.18),
		"portrait": 1,
		"rival_portrait": -1,
		"theme": "ranked",
	},
	{
		"id": "tournament",
		"name": "TURNAMEN\nCUP",
		"badge": "PIALA SKUAD",
		"sub": "Kejuaraan 4 markas · segera hadir",
		"open": false,
		"top_col": Color(0.05, 0.34, 0.38),
		"bot_col": Color(0.04, 0.14, 0.18),
		"accent": Color(0.16, 0.92, 0.62),
		"portrait": 3,
		"rival_portrait": -1,
		"theme": "tournament",
	},
]

# daftar arena dibaca otomatis dari res://maps/*.json (lihat MapLoader.gd)
const MapLoader = preload("res://scripts/MapLoader.gd")
const DIFF_KEYS: Array = ["easy", "normal", "hard"]
const DIFFS: Dictionary = {
	"easy": {"name": "Easy", "col": Color(0.16, 0.78, 0.44)},
	"normal": {"name": "Normal", "col": Color(0.98, 0.62, 0.12)},
	"hard": {"name": "Hard", "col": Color(0.92, 0.24, 0.24)},
}

var _slots: Array = [
	{"team": 0, "name": "KAMU", "status": "Pemain · Soldier", "is_ai": false},
	{"team": 0, "name": "REKAN 1", "status": "AI · Medic", "is_ai": true},
	{"team": 0, "name": "REKAN 2", "status": "AI · Engineer", "is_ai": true},
	{"team": 0, "name": "REKAN 3", "status": "AI · Soldier", "is_ai": true},
]

var _map: String = MapLoader.DEFAULT_ID
var _diff: String = "normal"
var _pc: int = 0   # Biru Dongker default
var _ec: int = 1   # Warna tim lawan pertama (otomatis berbeda dari user)

var _home: Control
var _lobby: Control
var _hint: Label
var _home_color_label: Label
var _carousel_scroll: ScrollContainer
var _mode_cards: Array = []       # Array of Dictionary {card, mode, hero_tex, rival_tex, cta_btn}
var _mode_dots: Array = []        # Array of Button
var _selected_mode_idx: int = 0
var _scroll_tween: Tween = null
var _slot_avatars: Array = []     # Array of BuddyPortrait (semua warna tim user)
var _team_title: Label = null
var _swatches: Dictionary = {}    # idx -> Button (pemilih warna tim user)
var _map_cards: Dictionary = {}
var _diff_btns: Dictionary = {}
var _mode_id: String = "tdm"
var _br: Control
var _br_preview: ZonePreview
var _br_preview_note: Label
var _br_team_pill: Label
var _br_map_cards: Dictionary = {}
var _br_btns: Dictionary = {}     # "grup:nilai" -> Button
var _br_opts: Dictionary = {"zone": "normal", "loot": "normal", "respawn": "off"}
var _racing: Control
var _race_avatar: BuddyPortrait
var _race_swatches: Dictionary = {}
var _race_map_cards: Dictionary = {}
var _race_lap_btns: Dictionary = {}
var _race_diff_btns: Dictionary = {}
var _race_laps: int = 3


# ---------------------------------------------------------------- Pratinjau Karakter PNG (Render 3D Asli buddy.glb)
class BuddyPortrait extends Control:
	var _tex: TextureRect
	var _bob: bool = false
	var _t: float = 0.0

	func _init(w: int = 112, h: int = 136, do_bob: bool = false, flip_right: bool = false) -> void:
		custom_minimum_size = Vector2(w, h)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bob = do_bob

		_tex = TextureRect.new()
		_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_tex.flip_h = flip_right
		_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tex.texture = PORTRAITS[0]
		add_child(_tex)
		set_process(do_bob)

	func set_team_color_idx(idx: int) -> void:
		var ci := clampi(idx, 0, PORTRAITS.size() - 1)
		_tex.texture = PORTRAITS[ci]

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_t += delta
		_tex.position.y = sin(_t * 2.5) * 4.0


# ---------------------------------------------------------------- Latar Poster Mode (Gradient + Efek Dinamis)
class ModePosterArt extends Control:
	var top_col: Color = Color(0.1, 0.2, 0.5)
	var bot_col: Color = Color(0.05, 0.1, 0.25)
	var accent: Color = Color(0.2, 0.85, 1.0)
	var theme_id: String = "tdm"
	var is_open: bool = true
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
		# Vertical gradient bands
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

		# Radial spotlight glow behind character
		draw_circle(ctr, sz.x * 0.44 * pulse, Color(accent.r, accent.g, accent.b, 0.11 if is_open else 0.06))
		draw_circle(ctr, sz.x * 0.28, Color(accent.r, accent.g, accent.b, 0.18 if is_open else 0.09))

		# Mode-specific geometric art accents
		if theme_id == "tdm":
			# Dynamic diagonal action rays
			for r in range(6):
				var ang: float = -0.7 + float(r) * 0.28 + sin(_t * 0.8) * 0.04
				var p1 := ctr + Vector2(cos(ang), sin(ang)) * 18.0
				var p2 := ctr + Vector2(cos(ang), sin(ang)) * (sz.x * 0.72)
				draw_line(p1, p2, Color(accent.r, accent.g, accent.b, 0.16), 3.0, true)
			draw_arc(ctr + Vector2(0, 62), sz.x * 0.36, 0.0, TAU, 48, Color(accent.r, accent.g, accent.b, 0.32), 2.5, true)
		elif theme_id == "br":
			# Shrinking storm rings
			for k in range(3):
				var phase: float = fmod(_t * 0.22 + float(k) * 0.33, 1.0)
				var rad: float = lerpf(sz.x * 0.54, sz.x * 0.14, phase)
				var alpha: float = (1.0 - phase) * 0.45
				draw_arc(ctr, rad, 0.0, TAU, 56, Color(accent.r, accent.g, accent.b, alpha), 3.0, true)
			draw_arc(ctr, sz.x * 0.22, 0.0, TAU, 48, Color(0.25, 0.92, 1.0, 0.45), 2.0, true)
		elif theme_id == "ranked":
			# Prestige rank chevrons
			for c_idx in range(3):
				var cy: float = sz.y * 0.20 + float(c_idx) * 26.0
				var pts := PackedVector2Array([
					Vector2(sz.x * 0.24, cy),
					Vector2(sz.x * 0.50, cy + 16.0),
					Vector2(sz.x * 0.76, cy),
				])
				draw_polyline(pts, Color(accent.r, accent.g, accent.b, 0.24), 4.0, true)
		elif theme_id == "racing":
			# Checkered racing banner + high-speed streaks
			for s_i in range(8):
				var sy: float = sz.y * (0.14 + float(s_i) * 0.08)
				draw_line(Vector2(0.0, sy), Vector2(sz.x, sy - 22.0), Color(accent.r, accent.g, accent.b, 0.16), 2.5, true)
			var sq_sz: float = 16.0
			for cx in range(int(sz.x / sq_sz) + 1):
				for cy in range(2):
					var col_sq: Color = Color(1, 1, 1, 0.22) if ((cx + cy) % 2 == 0) else Color(0.05, 0.05, 0.08, 0.28)
					draw_rect(Rect2(float(cx) * sq_sz, sz.y * 0.11 + float(cy) * sq_sz, sq_sz, sq_sz), col_sq)
		elif theme_id == "tournament":
			# Stadium light beams
			var top_l := Vector2(sz.x * 0.12, 0.0)
			var top_r := Vector2(sz.x * 0.88, 0.0)
			draw_colored_polygon(PackedVector2Array([top_l, Vector2(sz.x * 0.42, sz.y * 0.72), Vector2(sz.x * 0.62, sz.y * 0.72)]), Color(accent.r, accent.g, accent.b, 0.09))
			draw_colored_polygon(PackedVector2Array([top_r, Vector2(sz.x * 0.38, sz.y * 0.72), Vector2(sz.x * 0.58, sz.y * 0.72)]), Color(accent.r, accent.g, accent.b, 0.09))

		# Dark cinematic bottom vignette for crisp title readability
		for i in range(6):
			var yf: float = 0.54 + float(i) * 0.078
			var a: float = float(i + 1) * 0.135
			draw_rect(Rect2(0.0, sz.y * yf, sz.x, sz.y * 0.09), Color(0.03, 0.05, 0.11, a))


# ---------------------------------------------------------------- Pratinjau Peta & Zona (digambar dari JSON peta)
class ZonePreview extends Control:
	const _MapLoader = preload("res://scripts/MapLoader.gd")
	const _TeamColors = preload("res://scripts/TeamColors.gd")
	const COMPASS: Array = ["N", "E", "S", "W"]
	var def: Dictionary = {}
	var phases: int = 4
	var _t: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 268)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func setup(d: Dictionary, ph: int) -> void:
		def = d
		phases = ph
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_t += delta
		queue_redraw()

	func _ellipse(c: Vector2, r: Vector2) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in range(28):
			var a := TAU * float(i) / 28.0
			pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
		return pts

	func _draw() -> void:
		var sz := size
		if def.is_empty() or sz.x < 20.0:
			return
		var menu: Dictionary = def["menu"]
		var ground: Color = _MapLoader.color(menu["ground"])

		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.05, 0.09, 0.17, 1.0)
		bg.set_corner_radius_all(18)
		bg.border_color = Color(0.05, 0.08, 0.14, 1.0)
		bg.set_border_width_all(3)
		draw_style_box(bg, Rect2(Vector2.ZERO, sz))

		var hx: float = float(def["arena"]["half_x"])
		var hz: float = float(def["arena"]["half_z"])
		var pad := 16.0
		var k: float = minf((sz.x - pad * 2.0) / (hx * 2.0), (sz.y - pad * 2.0) / (hz * 2.0))
		var ctr := sz * 0.5
		var arena := Rect2(ctr - Vector2(hx, hz) * k, Vector2(hx, hz) * 2.0 * k)
		var gsb := StyleBoxFlat.new()
		gsb.bg_color = ground
		gsb.set_corner_radius_all(10)
		gsb.border_color = ground.darkened(0.45)
		gsb.set_border_width_all(3)
		draw_style_box(gsb, arena)

		# danau
		var water: Color = _MapLoader.color(def["palette"].get("water", [0.2, 0.5, 0.9]))
		for l in def["lakes"]:
			var lc: Vector2 = ctr + Vector2(float(l[0]), float(l[1])) * k
			draw_colored_polygon(_ellipse(lc, Vector2(float(l[2]), float(l[3])) * k), Color(water.r, water.g, water.b, 0.9))

		# fase zona: dari tepi arena menyempit ke plato tengah
		var r0: float = minf(hx, hz) * k * 0.98
		var rf: float = minf(hx, hz) * k * 0.16
		var safe := Color(0.25, 0.92, 1.0)
		for i in range(phases):
			var f: float = float(i) / float(maxi(phases - 1, 1))
			draw_arc(ctr, lerpf(r0, rf, f), 0.0, TAU, 72, Color(safe.r, safe.g, safe.b, 0.32 + 0.5 * f), 2.0 + f * 1.5, true)
		draw_circle(ctr, rf, Color(safe.r, safe.g, safe.b, 0.18 + 0.06 * sin(_t * 3.0)))

		# tepi badai bergerak menyempit (animasi)
		var cyc: float = fmod(_t * 0.28, 1.0)
		var storm_r: float = lerpf(r0, rf, cyc * cyc)
		draw_arc(ctr, storm_r, 0.0, TAU, 72, Color(1.0, 0.30, 0.28, 0.75 * (1.0 - cyc * 0.5)), 3.5, true)

		# Peti Emas di titik tengah
		draw_circle(ctr, 7.0, Color(0.05, 0.08, 0.14))
		draw_circle(ctr, 5.0, Color(1.0, 0.80, 0.14))

		# 4 markas (arah mata angin)
		var bases: Array = def["bases"]
		var font := ThemeDB.fallback_font
		for i in range(mini(bases.size(), 4)):
			var b: Array = bases[i]
			var p: Vector2 = ctr + Vector2(float(b[0]), float(b[1])) * k
			draw_circle(p, 12.0, Color(0.05, 0.08, 0.14))
			draw_circle(p, 9.5, _TeamColors.palette(i)["main"])
			draw_string(font, p + Vector2(-4.0, 5.0), String(COMPASS[i]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, Color(1, 1, 1))


# ---------------------------------------------------------------- setup
func _ready() -> void:
	_home = _build_home()
	add_child(_home)
	_lobby = _build_lobby()
	add_child(_lobby)
	_br = _build_br()
	add_child(_br)
	_racing = _build_racing()
	add_child(_racing)
	show_home()

func show_home() -> void:
	_home.visible = true
	_lobby.visible = false
	_br.visible = false
	_racing.visible = false
	_hint.text = "Geser kartu atau ketuk mode untuk mulai bertempur / balapan!"
	_hint.add_theme_color_override("font_color", COL_MUTED)
	_refresh()

func show_lobby() -> void:
	_home.visible = false
	_lobby.visible = (_mode_id != "br" and _mode_id != "racing")
	_br.visible = (_mode_id == "br")
	_racing.visible = (_mode_id == "racing")
	_refresh()


# ---------------------------------------------------------------- Vector Cartoon Helpers
func _comic_box(bg: Color, radius: int, border: Color = COL_OUTLINE, bw: int = 4, bottom_bw: int = 7, margin: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.border_width_left = bw
	sb.border_width_top = bw
	sb.border_width_right = bw
	sb.border_width_bottom = bottom_bw
	sb.shadow_color = Color(0.02, 0.03, 0.08, 0.42)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 4)
	if margin > 0:
		sb.set_content_margin_all(margin)
	return sb

func _label(txt: String, fs: int, col: Color, outline: int = 0) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", COL_OUTLINE)
		l.add_theme_constant_override("outline_size", outline)
	return l

func _btn(txt: String, col: Color, fs: int, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	b.add_theme_color_override("font_outline_color", COL_OUTLINE)
	b.add_theme_constant_override("outline_size", 6)

	var sb := _comic_box(col, 22, COL_OUTLINE, 4, 8)
	sb.content_margin_bottom = 4
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = col.lightened(0.10)
	var prs := _comic_box(col.darkened(0.08), 22, COL_OUTLINE, 4, 4)
	prs.content_margin_top = 4
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", prs)
	return b

func _make_tap(ctrl: Control, cb: Callable) -> void:
	ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	ctrl.gui_input.connect(func(ev: InputEvent):
		var mb := ev as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			cb.call()
	)

func _ignore_mouse(node: Node) -> void:
	for c in node.get_children():
		if c is Control:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse(c)

func _style_segment(btn: Button, selected: bool, col: Color) -> void:
	var sb: StyleBoxFlat
	if selected:
		sb = _comic_box(col, 20, COL_OUTLINE, 3, 5)
	else:
		sb = StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.04)
		sb.set_corner_radius_all(20)
	var hov := sb.duplicate() as StyleBoxFlat
	if not selected:
		hov.bg_color = Color(1, 1, 1, 0.12)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	var fc := Color(1, 1, 1) if selected else COL_MUTED
	btn.add_theme_color_override("font_color", fc)
	btn.add_theme_color_override("font_hover_color", fc)
	btn.add_theme_color_override("font_pressed_color", fc)
	btn.add_theme_color_override("font_outline_color", COL_OUTLINE)
	btn.add_theme_constant_override("outline_size", 5 if selected else 0)

func _style_swatch(btn: Button, col: Color, selected: bool) -> void:
	var border_col := COL_GOLD if selected else COL_OUTLINE
	var sb := _comic_box(col, 24, border_col, 4 if selected else 3, 6 if selected else 5)
	if selected:
		sb.shadow_color = Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.55)
		sb.shadow_size = 10
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = col.lightened(0.14)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	btn.text = "★" if selected else ""
	btn.add_theme_font_size_override("font_size", 20)
	btn.add_theme_color_override("font_color", Color(1, 1, 1))
	btn.add_theme_color_override("font_outline_color", COL_OUTLINE)
	btn.add_theme_constant_override("outline_size", 5)


# ---------------------------------------------------------------- BERANDA (HERO POSTER CAROUSEL)
func _build_home() -> Control:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)

	# Header bar elegan: Profil kiri · Judul tengah · Status kanan
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root.add_child(header)

	var prof_chip := PanelContainer.new()
	prof_chip.add_theme_stylebox_override("panel", _comic_box(COL_CARD, 18, COL_OUTLINE, 3, 5, 8))
	header.add_child(prof_chip)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 8)
	prof_chip.add_child(ph)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 0)
	ph.add_child(pv)
	var pn := _label("Cup Buddy", 17, COL_GOLD, 5)
	pn.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	pv.add_child(pn)
	var pl := _label("LV. 1 · SQUAD LEADER", 11, COL_MUTED)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	pv.add_child(pl)
	_home_color_label = _pill("BIRU DONGKER", Color(0.09, 0.20, 0.50), Color(1, 1, 1))
	ph.add_child(_home_color_label)

	var title := _label("THE CUP TIP", 40, COL_GOLD, 10)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	title.add_theme_constant_override("shadow_offset_y", 4)
	header.add_child(title)

	var right_pills := HBoxContainer.new()
	right_pills.add_theme_constant_override("separation", 8)
	header.add_child(right_pills)
	right_pills.add_child(_pill("OFFLINE · AI", COL_GREEN, Color(1, 1, 1)))
	right_pills.add_child(_pill("5 MODE", Color(0.22, 0.30, 0.48), COL_GOLD))

	# Baris Carousel: Tombol Kiri + ScrollContainer Geser + Tombol Kanan
	var car_row := HBoxContainer.new()
	car_row.add_theme_constant_override("separation", 8)
	root.add_child(car_row)

	var prev_btn := _btn("◀", Color(0.18, 0.26, 0.44), 22, Vector2(44, 88))
	prev_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prev_btn.pressed.connect(func(): _select_mode_card(_selected_mode_idx - 1))
	car_row.add_child(prev_btn)

	_carousel_scroll = ScrollContainer.new()
	_carousel_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_carousel_scroll.custom_minimum_size = Vector2(948, 368)
	_carousel_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_carousel_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_carousel_scroll.scroll_deadzone = 12
	car_row.add_child(_carousel_scroll)

	var track := HBoxContainer.new()
	track.add_theme_constant_override("separation", 16)
	track.alignment = BoxContainer.ALIGNMENT_CENTER
	_carousel_scroll.add_child(track)

	# Padding kiri-kanan agar kartu ujung tetap lega saat digeser
	var pad_l := Control.new()
	pad_l.custom_minimum_size = Vector2(6, 0)
	track.add_child(pad_l)

	_mode_cards.clear()
	for i in range(MODES.size()):
		var entry: Dictionary = _make_poster_card(MODES[i], i)
		track.add_child(entry["card"])
		_mode_cards.append(entry)

	var pad_r := Control.new()
	pad_r.custom_minimum_size = Vector2(6, 0)
	track.add_child(pad_r)

	var next_btn := _btn("▶", Color(0.18, 0.26, 0.44), 22, Vector2(44, 88))
	next_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	next_btn.pressed.connect(func(): _select_mode_card(_selected_mode_idx + 1))
	car_row.add_child(next_btn)

	# Baris indikator halaman (dots) + hint
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 16)
	root.add_child(foot)

	var dots_row := HBoxContainer.new()
	dots_row.add_theme_constant_override("separation", 8)
	foot.add_child(dots_row)
	_mode_dots.clear()
	for i in range(MODES.size()):
		var dot := Button.new()
		dot.focus_mode = Control.FOCUS_NONE
		dot.custom_minimum_size = Vector2(28, 10)
		var idx_capture: int = i
		dot.pressed.connect(func(): _select_mode_card(idx_capture))
		dots_row.add_child(dot)
		_mode_dots.append(dot)

	_hint = _label("", 14, COL_MUTED, 4)
	foot.add_child(_hint)
	return root

func _make_poster_card(m: Dictionary, idx: int) -> Dictionary:
	var is_open: bool = bool(m["open"])
	var accent: Color = m["accent"]
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(298, 356)
	card.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	card.add_theme_stylebox_override("panel", _comic_box(Color(0.06, 0.10, 0.20), 22, COL_OUTLINE, 4, 8, 0))

	# Lapisan penuh: latar poster gradien + karakter + teks + tombol CTA
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_child(layer)

	var art := ModePosterArt.new(m["top_col"], m["bot_col"], accent, String(m["theme"]), is_open)
	layer.add_child(art)

	# Karakter 3D Asli (render buddy.glb) di bagian tengah poster
	var hero_tex := TextureRect.new()
	hero_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hero_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_tex.texture = PORTRAITS[clampi(int(m["portrait"]), 0, PORTRAITS.size() - 1)]
	var rival_idx: int = int(m.get("rival_portrait", -1))
	var rival_tex: TextureRect = null

	if rival_idx >= 0:
		# TDM: 2 karakter saling berhadapan (tim user vs lawan)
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
		rival_tex.texture = PORTRAITS[clampi(rival_idx, 0, PORTRAITS.size() - 1)]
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

	# Overlay konten (badge atas, judul poster bold, subjudul, tombol MAIN / SEGERA)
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

	var top_badge := _pill(String(m["badge"]), accent.darkened(0.28) if is_open else Color(0.14, 0.17, 0.26), Color(1, 1, 1) if is_open else COL_MUTED)
	top_badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	top_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(top_badge)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(spacer)

	var title_l := _label(String(m["name"]), 27, Color(1, 1, 1) if is_open else Color(0.84, 0.88, 0.96), 8)
	title_l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	title_l.add_theme_constant_override("shadow_offset_y", 3)
	title_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(title_l)

	var sub_l := _label(String(m["sub"]), 12, Color(0.92, 0.96, 1.0) if is_open else COL_MUTED, 4)
	sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(sub_l)

	var mode_id: String = String(m["id"])
	var mode_clean_name: String = String(m["name"]).replace("\n", " ")
	var cta_btn: Button
	if is_open:
		cta_btn = _btn("MAIN ▶", COL_GOLD if idx == 0 else COL_GREEN, 18, Vector2(180, 44))
		cta_btn.add_theme_color_override("font_color", Color(1, 1, 1))
	else:
		cta_btn = _btn("SEGERA HADIR", Color(0.20, 0.24, 0.34), 15, Vector2(180, 42))
	cta_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cta_btn.pressed.connect(func():
		_select_mode_card(idx)
		if is_open:
			_open_mode(mode_id)
		else:
			_hint.text = "%s sedang disiapkan untuk update berikutnya!" % mode_clean_name
			_hint.add_theme_color_override("font_color", COL_GOLD)
	)
	ov.add_child(cta_btn)

	# Tap pada kartu (selain tombol CTA) -> fokuskan kartu (atau buka jika sudah terpilih & terbuka)
	layer.gui_input.connect(func(ev: InputEvent):
		var mb := ev as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if _selected_mode_idx == idx:
				if is_open:
					_open_mode(mode_id)
				else:
					_hint.text = "%s sedang disiapkan untuk update berikutnya!" % mode_clean_name
					_hint.add_theme_color_override("font_color", COL_GOLD)
			else:
				_select_mode_card(idx)
	)

	return {
		"card": card,
		"mode": m,
		"hero_tex": hero_tex,
		"rival_tex": rival_tex,
		"cta_btn": cta_btn,
	}

func _select_mode_card(idx: int) -> void:
	if _mode_cards.is_empty():
		return
	_selected_mode_idx = clampi(idx, 0, _mode_cards.size() - 1)
	_refresh_carousel()
	if _carousel_scroll != null:
		# Geser mulus agar kartu terpilih masuk fokus di layar
		var card_stride: float = 314.0
		var target_x: float = maxf(0.0, float(_selected_mode_idx) * card_stride - 160.0)
		if _scroll_tween != null and _scroll_tween.is_valid():
			_scroll_tween.kill()
		_scroll_tween = create_tween()
		_scroll_tween.tween_property(_carousel_scroll, "scroll_horizontal", int(target_x), 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _refresh_carousel() -> void:
	for i in range(_mode_cards.size()):
		var entry: Dictionary = _mode_cards[i]
		var card: PanelContainer = entry["card"]
		var m: Dictionary = entry["mode"]
		var sel: bool = (i == _selected_mode_idx)
		var is_open: bool = bool(m["open"])
		var border_col: Color = Color(1.0, 1.0, 1.0) if (sel and is_open) else (COL_GOLD if sel else COL_OUTLINE)
		var sb := _comic_box(Color(0.06, 0.10, 0.20), 22, border_col, 5 if sel else 3, 9 if sel else 7, 0)
		if sel:
			var glow: Color = m["accent"]
			sb.shadow_color = Color(glow.r, glow.g, glow.b, 0.55)
			sb.shadow_size = 16
		card.add_theme_stylebox_override("panel", sb)
		# Sinkronkan karakter TDM & Racing dengan warna tim user
		if String(m["id"]) == "racing":
			var rht: TextureRect = entry["hero_tex"]
			if rht != null:
				rht.texture = PORTRAITS[clampi(_pc, 0, PORTRAITS.size() - 1)]
		if String(m["id"]) == "tdm":
			var ht: TextureRect = entry["hero_tex"]
			var rt: TextureRect = entry["rival_tex"]
			if ht != null:
				ht.texture = PORTRAITS[clampi(_pc, 0, PORTRAITS.size() - 1)]
			if rt != null:
				rt.texture = PORTRAITS[clampi(_ec, 0, PORTRAITS.size() - 1)]

	for i in range(_mode_dots.size()):
		var dot: Button = _mode_dots[i]
		var sel: bool = (i == _selected_mode_idx)
		dot.custom_minimum_size = Vector2(36 if sel else 14, 10)
		var dsb := StyleBoxFlat.new()
		dsb.bg_color = COL_GOLD if sel else Color(1, 1, 1, 0.25)
		dsb.set_corner_radius_all(5)
		dot.add_theme_stylebox_override("normal", dsb)
		dot.add_theme_stylebox_override("hover", dsb)
		dot.add_theme_stylebox_override("pressed", dsb)


# ---------------------------------------------------------------- LOBI (4v4v4v4 — Skuad 4 Pemain)
func _build_lobby() -> Control:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)

	# Header kartun
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	root.add_child(head)
	var back := _btn("◀ Kembali", Color(0.28, 0.34, 0.48), 17, Vector2(138, 48))
	back.pressed.connect(show_home)
	head.add_child(back)
	var title := _label("TEAM DEATHMATCH · 4v4v4v4", 30, COL_GOLD, 9)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_pill("OFFLINE · AI", COL_GREEN, Color(1, 1, 1)))
	head.add_child(_pill("ONLINE · SEGERA", Color(0.18, 0.22, 0.32), COL_MUTED))

	# Badan Lobi
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	root.add_child(body)

	# Kiri: 4 Slot Skuad User (warna user) + Pemilih Warna Tim User
	var left := PanelContainer.new()
	left.custom_minimum_size = Vector2(620, 0)
	left.add_theme_stylebox_override("panel", _comic_box(COL_PANEL, 24, COL_OUTLINE, 4, 8, 14))
	body.add_child(left)
	left.add_child(_build_player_squad_col())

	# Kanan: Pilih Arena, Level AI, Tombol Mulai
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(410, 0)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	body.add_child(right)

	right.add_child(_label("PILIH ARENA", 15, COL_GOLD, 5))
	var map_row := HBoxContainer.new()
	map_row.add_theme_constant_override("separation", 8)
	right.add_child(map_row)
	for key in MapLoader.list_ids():
		var card := _make_map_card(key)
		map_row.add_child(card)
		_map_cards[key] = card

	right.add_child(_label("LEVEL AI LAWAN", 15, COL_GOLD, 5))
	var seg := PanelContainer.new()
	seg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	seg.add_theme_stylebox_override("panel", _comic_box(Color(0.07, 0.11, 0.20), 24, COL_OUTLINE, 3, 5, 5))
	right.add_child(seg)
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 6)
	seg.add_child(diff_row)
	for key in DIFF_KEYS:
		var b := Button.new()
		b.text = String(DIFFS[key]["name"])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(114, 44)
		b.add_theme_font_size_override("font_size", 17)
		b.pressed.connect(func():
			_diff = key
			_refresh()
		)
		diff_row.add_child(b)
		_diff_btns[key] = b

	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(grow)

	var start := _btn("MULAI PERTANDINGAN ▶", COL_GREEN, 23, Vector2(0, 68))
	start.pressed.connect(func():
		mode_options.emit("tdm", {})
		start_requested.emit(_map, _diff, _pc, _ec)
	)
	right.add_child(start)
	return root

func _pill(txt: String, bg: Color, fg: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", fg)
	l.add_theme_color_override("font_outline_color", COL_OUTLINE)
	l.add_theme_constant_override("outline_size", 4 if fg.v > 0.8 else 0)
	var sb := _comic_box(bg, 14, COL_OUTLINE, 3, 4)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	l.add_theme_stylebox_override("normal", sb)
	return l

func _build_player_squad_col() -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 10)

	var top_bar := HBoxContainer.new()
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_theme_constant_override("separation", 12)
	col.add_child(top_bar)

	_team_title = _label("SKUAD KAMU · 4 PEMAIN", 19, COL_TEXT, 6)
	top_bar.add_child(_team_title)
	top_bar.add_child(_pill("VS 3 TIM AI (4v4v4v4)", COL_ORANGE, Color(1, 1, 1)))

	var slots_row := HBoxContainer.new()
	slots_row.alignment = BoxContainer.ALIGNMENT_CENTER
	slots_row.add_theme_constant_override("separation", 10)
	col.add_child(slots_row)
	for s in _slots:
		slots_row.add_child(_make_slot_card(s))

	var color_bar := HBoxContainer.new()
	color_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	color_bar.add_theme_constant_override("separation", 12)
	col.add_child(color_bar)
	color_bar.add_child(_label("PILIH WARNA TIM:", 14, COL_MUTED, 4))
	for i in range(TeamColors.NAMES.size()):
		var sw := Button.new()
		sw.focus_mode = Control.FOCUS_NONE
		sw.custom_minimum_size = Vector2(46, 46)
		sw.pressed.connect(func(): _pick_color(i))
		color_bar.add_child(sw)
		_swatches[i] = sw

	col.add_child(_label("3 tim AI lawan otomatis memakai 3 warna lainnya · Respawn jeda 10 dtk/unit", 12, COL_MUTED))
	return col

func _make_slot_card(s: Dictionary) -> Control:
	var is_me: bool = not bool(s["is_ai"])
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(134, 0)
	card.add_theme_stylebox_override("panel", _comic_box(COL_CARD, 18, COL_GOLD if is_me else COL_OUTLINE, 4 if is_me else 3, 7, 6))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	card.add_child(v)

	var av := BuddyPortrait.new(118, 140, is_me, false)
	av.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(av)
	v.add_child(_label(String(s["name"]), 15, COL_GOLD if is_me else COL_TEXT, 5))
	var st := _label(String(s["status"]), 11, COL_MUTED)
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st.custom_minimum_size = Vector2(114, 28)
	v.add_child(st)
	_slot_avatars.append(av)
	return card

func _make_map_card(key: String) -> Control:
	var def: Dictionary = MapLoader.load_map(key)
	var menu_def: Dictionary = def["menu"]
	var info: Dictionary = {
		"name": String(menu_def["name"]), "desc": String(menu_def["desc"]),
		"sky": MapLoader.color(menu_def["sky"]), "ground": MapLoader.color(menu_def["ground"]),
	}
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)

	var sky := Panel.new()
	sky.custom_minimum_size = Vector2(0, 28)
	var sky_sb := StyleBoxFlat.new()
	sky_sb.bg_color = info["sky"]
	sky_sb.corner_radius_top_left = 10
	sky_sb.corner_radius_top_right = 10
	sky.add_theme_stylebox_override("panel", sky_sb)
	v.add_child(sky)

	var ground := Panel.new()
	ground.custom_minimum_size = Vector2(0, 24)
	var gr_sb := StyleBoxFlat.new()
	gr_sb.bg_color = info["ground"]
	gr_sb.corner_radius_bottom_left = 10
	gr_sb.corner_radius_bottom_right = 10
	ground.add_theme_stylebox_override("panel", gr_sb)
	v.add_child(ground)

	v.add_child(_label(String(info["name"]), 16, COL_TEXT, 4))
	var d := _label(String(info["desc"]), 11, COL_MUTED)
	d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(d)
	_ignore_mouse(card)
	_make_tap(card, func():
		_map = key
		_refresh()
	)
	return card

func _pick_color(idx: int) -> void:
	_pc = idx
	_ec = TeamColors.enemy_for(_pc)
	_refresh()
	colors_changed.emit(_pc, _ec)


# ---------------------------------------------------------------- BATTLE ROYALE (persiapan)
const BR_RULES: Array = [
	{"id": "zone", "label": "Zona menyempit", "opts": [["slow", "Lambat"], ["normal", "Normal"], ["fast", "Cepat"]]},
	{"id": "loot", "label": "Jumlah peti", "opts": [["low", "Sedikit"], ["normal", "Normal"], ["high", "Banyak"]]},
	{"id": "respawn", "label": "Setelah kalah", "opts": [["off", "Eliminasi"], ["on", "Respawn 10 dtk"]]},
]
const BR_COLORS: Dictionary = {
	"zone": Color(0.92, 0.28, 0.28),
	"loot": Color(0.98, 0.62, 0.12),
	"respawn": Color(0.40, 0.42, 0.96),
}
const ZONE_PHASES: Dictionary = {"slow": 5, "normal": 4, "fast": 3}
const ZONE_NAMES: Dictionary = {"slow": "lambat", "normal": "normal", "fast": "cepat"}

func _build_br() -> Control:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	root.add_child(head)
	var back := _btn("◀ Kembali", Color(0.28, 0.34, 0.48), 17, Vector2(138, 48))
	back.pressed.connect(show_home)
	head.add_child(back)
	var title := _label("BATTLE ROYALE · 16 PEMAIN", 30, COL_GOLD, 9)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_pill("OFFLINE · AI", COL_GREEN, Color(1, 1, 1)))
	head.add_child(_pill("PERSIAPAN", COL_ORANGE, Color(1, 1, 1)))

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	root.add_child(body)

	# Kiri: pratinjau peta + zona, lalu pilih peta
	var left := PanelContainer.new()
	left.custom_minimum_size = Vector2(520, 0)
	left.add_theme_stylebox_override("panel", _comic_box(COL_PANEL, 24, COL_OUTLINE, 4, 8, 14))
	body.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left.add_child(lv)
	lv.add_child(_label("PETA & ZONA AKHIR", 15, COL_GOLD, 5))
	_br_preview = ZonePreview.new()
	lv.add_child(_br_preview)
	_br_preview_note = _label("", 12, COL_MUTED)
	lv.add_child(_br_preview_note)
	var map_row := HBoxContainer.new()
	map_row.add_theme_constant_override("separation", 8)
	lv.add_child(map_row)
	for key in MapLoader.list_ids():
		var card := _make_map_card(key)
		map_row.add_child(card)
		_br_map_cards[key] = card

	# Kanan: aturan main + ringkasan + mulai
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	body.add_child(right)

	var rules := PanelContainer.new()
	rules.add_theme_stylebox_override("panel", _comic_box(COL_PANEL, 24, COL_OUTLINE, 4, 8, 14))
	right.add_child(rules)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	rules.add_child(rv)
	rv.add_child(_label("ATURAN MAIN", 15, COL_GOLD, 5))
	for rule in BR_RULES:
		rv.add_child(_make_rule_row(String(rule["label"]), String(rule["id"]), rule["opts"]))
	var diff_opts: Array = []
	for k in DIFF_KEYS:
		diff_opts.append([k, String(DIFFS[k]["name"])])
	rv.add_child(_make_rule_row("Level AI", "diff", diff_opts))

	var sum := HBoxContainer.new()
	sum.alignment = BoxContainer.ALIGNMENT_CENTER
	sum.add_theme_constant_override("separation", 8)
	right.add_child(sum)
	sum.add_child(_pill("16 PEMAIN · 4 SKUAD", COL_ORANGE, Color(1, 1, 1)))
	_br_team_pill = _pill("SKUAD: BIRU DONGKER", Color(0.09, 0.20, 0.50), Color(1, 1, 1))
	sum.add_child(_br_team_pill)

	var note := _label("Zona menyempit & eliminasi masih tahap persiapan. Pertandingan berjalan sebagai uji coba dengan peta dan level AI pilihanmu; aturan di atas sudah tersimpan untuk rilis berikutnya.", 12, COL_MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(300, 0)
	right.add_child(note)

	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(grow)

	var start := _btn("MULAI UJI COBA ▶", COL_GREEN, 23, Vector2(0, 68))
	start.pressed.connect(func():
		mode_options.emit("br", _br_opts.duplicate())
		start_requested.emit(_map, _diff, _pc, _ec)
	)
	right.add_child(start)
	return root

func _make_rule_row(label: String, group: String, opts: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var l := _label(label, 16, COL_TEXT, 4)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.custom_minimum_size = Vector2(132, 0)
	row.add_child(l)
	var seg := PanelContainer.new()
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seg.add_theme_stylebox_override("panel", _comic_box(Color(0.07, 0.11, 0.20), 24, COL_OUTLINE, 3, 5, 5))
	row.add_child(seg)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	seg.add_child(h)
	for o in opts:
		var key: String = o[0]
		var b := Button.new()
		b.text = String(o[1])
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 40)
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(func():
			if group == "diff":
				_diff = key
			else:
				_br_opts[group] = key
			_refresh()
		)
		h.add_child(b)
		_br_btns[group + ":" + key] = b
	return row

func _refresh_br(pp: Dictionary) -> void:
	if _br_preview == null:
		return
	for k in _br_map_cards.keys():
		var card: PanelContainer = _br_map_cards[k]
		var on: bool = k == _map
		card.add_theme_stylebox_override("panel", _comic_box(COL_CARD_ON if on else COL_CARD, 16, COL_GOLD if on else COL_OUTLINE, 4 if on else 3, 7 if on else 5, 8))
	for key in _br_btns.keys():
		var parts: PackedStringArray = String(key).split(":")
		var grp: String = parts[0]
		var val: String = parts[1]
		var sel: bool = (_diff == val) if grp == "diff" else (String(_br_opts[grp]) == val)
		var col: Color = DIFFS[val]["col"] if grp == "diff" else BR_COLORS[grp]
		_style_segment(_br_btns[key], sel, col)
	var def: Dictionary = MapLoader.load_map(_map)
	var phases: int = int(ZONE_PHASES[_br_opts["zone"]])
	_br_preview.setup(def, phases)
	var ar: Dictionary = def["arena"]
	_br_preview_note.text = "%s · arena %d×%d · %d fase zona (%s) · zona akhir di plato tengah" % [
		String(def["menu"]["name"]), int(float(ar["half_x"]) * 2.0), int(float(ar["half_z"]) * 2.0),
		phases, String(ZONE_NAMES[_br_opts["zone"]])]
	_br_team_pill.text = "SKUAD: " + TeamColors.color_name(_pc).to_upper()
	var tsb := _comic_box(pp["main"], 14, COL_OUTLINE, 3, 4)
	tsb.content_margin_left = 12
	tsb.content_margin_right = 12
	tsb.content_margin_top = 5
	tsb.content_margin_bottom = 5
	_br_team_pill.add_theme_stylebox_override("normal", tsb)

# ---------------------------------------------------------------- CUP RACING LOBBY (CTR Arcade)
func _build_racing() -> Control:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	root.add_child(head)
	var back := _btn("◀ Kembali", Color(0.28, 0.34, 0.48), 17, Vector2(138, 48))
	back.pressed.connect(show_home)
	head.add_child(back)
	var title := _label("CUP RACING · CTR ARCADE", 30, COL_GOLD, 9)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_pill("6 PEMBALAP", COL_ORANGE, Color(1, 1, 1)))
	head.add_child(_pill("DRIFT + ITEM", COL_CYAN, COL_OUTLINE))

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	root.add_child(body)

	# Kiri: Karakter pembalap + Pilih Warna Kart + Jumlah Lap
	var left := PanelContainer.new()
	left.custom_minimum_size = Vector2(460, 0)
	left.add_theme_stylebox_override("panel", _comic_box(COL_PANEL, 24, COL_OUTLINE, 4, 8, 14))
	body.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left.add_child(lv)
	lv.add_child(_label("PEMBALAP & KART KAMU", 17, COL_GOLD, 5))

	_race_avatar = BuddyPortrait.new(170, 190, true, false)
	_race_avatar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lv.add_child(_race_avatar)

	var color_bar := HBoxContainer.new()
	color_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	color_bar.add_theme_constant_override("separation", 10)
	lv.add_child(color_bar)
	color_bar.add_child(_label("WARNA KART:", 13, COL_MUTED, 4))
	for i in range(TeamColors.NAMES.size()):
		var sw := Button.new()
		sw.focus_mode = Control.FOCUS_NONE
		sw.custom_minimum_size = Vector2(44, 44)
		sw.pressed.connect(func(): _pick_color(i))
		color_bar.add_child(sw)
		_race_swatches[i] = sw

	var lap_bar := HBoxContainer.new()
	lap_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	lap_bar.add_theme_constant_override("separation", 8)
	lv.add_child(lap_bar)
	lap_bar.add_child(_label("JUMLAH LAP:", 13, COL_MUTED, 4))
	for lp in [2, 3, 5]:
		var lb := Button.new()
		lb.text = "%d Lap" % lp
		lb.focus_mode = Control.FOCUS_NONE
		lb.custom_minimum_size = Vector2(82, 38)
		lb.add_theme_font_size_override("font_size", 15)
		var lp_cap: int = lp
		lb.pressed.connect(func():
			_race_laps = lp_cap
			_refresh()
		)
		lap_bar.add_child(lb)
		_race_lap_btns[lp] = lb

	lv.add_child(_label("Tahan tombol DRIFT saat belok untuk Mini-Turbo 3 tahap!", 12, COL_MUTED))

	# Kanan: Pilih Sirkuit + Level AI + Mulai Balapan
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	body.add_child(right)

	right.add_child(_label("PILIH SIRKUIT", 15, COL_GOLD, 5))
	var map_row := HBoxContainer.new()
	map_row.add_theme_constant_override("separation", 8)
	right.add_child(map_row)
	for key in MapLoader.list_ids():
		var card := _make_map_card(key)
		map_row.add_child(card)
		_race_map_cards[key] = card

	right.add_child(_label("LEVEL AI PEMBALAP", 15, COL_GOLD, 5))
	var seg := PanelContainer.new()
	seg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	seg.add_theme_stylebox_override("panel", _comic_box(Color(0.07, 0.11, 0.20), 24, COL_OUTLINE, 3, 5, 5))
	right.add_child(seg)
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 6)
	seg.add_child(diff_row)
	for key in DIFF_KEYS:
		var b := Button.new()
		b.text = String(DIFFS[key]["name"])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(114, 44)
		b.add_theme_font_size_override("font_size", 17)
		b.pressed.connect(func():
			_diff = key
			_refresh()
		)
		diff_row.add_child(b)
		_race_diff_btns[key] = b

	var info_box := _label("Item Box (?): Turbo Boost ⚡ · Misil Pelacak 🚀 · Perisai 🛡 · Bom 💣", 13, COL_TEXT, 4)
	info_box.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(info_box)

	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(grow)

	var start := _btn("MULAI BALAPAN ▶", COL_GREEN, 23, Vector2(0, 68))
	start.pressed.connect(func():
		mode_options.emit("racing", {"laps": _race_laps})
		start_requested.emit(_map, _diff, _pc, _ec)
	)
	right.add_child(start)
	return root

func _refresh_racing() -> void:
	if _race_avatar == null:
		return
	_race_avatar.set_team_color_idx(_pc)
	for i in _race_swatches.keys():
		var pal: Dictionary = TeamColors.palette(int(i))
		_style_swatch(_race_swatches[i], pal["main"], int(i) == _pc)
	for k in _race_map_cards.keys():
		var card: PanelContainer = _race_map_cards[k]
		var on: bool = k == _map
		card.add_theme_stylebox_override("panel", _comic_box(COL_CARD_ON if on else COL_CARD, 16, COL_GOLD if on else COL_OUTLINE, 4 if on else 3, 7 if on else 5, 8))
	for lp in _race_lap_btns.keys():
		_style_segment(_race_lap_btns[lp], int(lp) == _race_laps, COL_ORANGE)
	for k in _race_diff_btns.keys():
		_style_segment(_race_diff_btns[k], k == _diff, DIFFS[k]["col"])

func _open_mode(mode_id: String) -> void:
	_mode_id = mode_id
	show_lobby()

func show_br() -> void:
	_mode_id = "br"
	show_lobby()

# ---------------------------------------------------------------- Sinkronisasi State
func _refresh() -> void:
	if _home_color_label == null:
		return
	var pp: Dictionary = TeamColors.palette(_pc)
	_home_color_label.text = TeamColors.color_name(_pc).to_upper()
	var hc_sb := _comic_box(pp["main"], 14, COL_OUTLINE, 3, 5)
	hc_sb.content_margin_left = 12
	hc_sb.content_margin_right = 12
	hc_sb.content_margin_top = 5
	hc_sb.content_margin_bottom = 5
	_home_color_label.add_theme_stylebox_override("normal", hc_sb)

	_refresh_carousel()

	for av in _slot_avatars:
		(av as BuddyPortrait).set_team_color_idx(_pc)
	if _team_title != null:
		_team_title.add_theme_color_override("font_color", pp["glow"])
	for i in _swatches.keys():
		var pal: Dictionary = TeamColors.palette(int(i))
		_style_swatch(_swatches[i], pal["main"], int(i) == _pc)

	for k in _map_cards.keys():
		var card: PanelContainer = _map_cards[k]
		var on: bool = k == _map
		card.add_theme_stylebox_override("panel", _comic_box(COL_CARD_ON if on else COL_CARD, 16, COL_GOLD if on else COL_OUTLINE, 4 if on else 3, 7 if on else 5, 8))
	for k in _diff_btns.keys():
		_style_segment(_diff_btns[k], k == _diff, DIFFS[k]["col"])
	_refresh_br(pp)
	_refresh_racing()
