extends VBoxContainer
# Menu utama & lobi bergaya Vector Cartoon Game:
#   - Beranda: profil + pratinjau KARAKTER 3D ASLI (buddy.glb) + kartu mode kartun
#   - Lobi   : 4 slot skuad pemain (4v4v4v4, 4 markas) dengan warna pilihan user,
#              pilih arena, level AI, dan tombol mulai chunky bergaris tepi tebal.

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
	{"id": "tdm", "name": "TEAM DEATHMATCH", "sub": "4v4v4v4  ·  4 Markas Offline AI", "open": true},
	{"id": "br", "name": "BATTLE ROYALE", "sub": "16 pemain  ·  zona menyempit  ·  tim terakhir menang", "open": true},
	{"id": "ranked", "name": "RANKED", "sub": "Terkunci  ·  segera hadir", "open": false},
	{"id": "tournament", "name": "TURNAMEN", "sub": "Terkunci  ·  segera hadir", "open": false},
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
var _home_avatar: BuddyPortrait
var _home_color_label: Label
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
	show_home()

func show_home() -> void:
	_home.visible = true
	_lobby.visible = false
	_br.visible = false
	_hint.text = "Pilih mode: Team Deathmatch 4v4v4v4 atau Battle Royale 16 pemain!"
	_hint.add_theme_color_override("font_color", COL_MUTED)
	_refresh()

func show_lobby() -> void:
	_home.visible = false
	_lobby.visible = _mode_id != "br"
	_br.visible = _mode_id == "br"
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


# ---------------------------------------------------------------- BERANDA (HOME)
func _build_home() -> Control:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)

	var title := _label("THE CUP TIP", 50, COL_GOLD, 12)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	title.add_theme_constant_override("shadow_offset_y", 5)
	root.add_child(title)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	root.add_child(row)

	# Kiri: Kartu Profil Kartun
	var prof := PanelContainer.new()
	prof.custom_minimum_size = Vector2(246, 0)
	prof.add_theme_stylebox_override("panel", _comic_box(COL_CARD, 22, COL_OUTLINE, 4, 8, 16))
	row.add_child(prof)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	prof.add_child(pv)
	pv.add_child(_pill("PEMAIN AKTIF", COL_CYAN, COL_OUTLINE))
	pv.add_child(_label("Cup Buddy", 26, COL_GOLD, 6))
	pv.add_child(_label("LV. 1 · SQUAD LEADER", 14, COL_TEXT, 4))
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 12)
	pv.add_child(sp)
	pv.add_child(_pill("OFFLINE · 4v4v4v4", COL_GREEN, COL_OUTLINE))
	pv.add_child(_label("Mode online & mabar:\nsegera hadir!", 13, COL_MUTED))

	# Tengah: Karakter 3D Asli (buddy.glb) di atas podium kartun
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 6)
	row.add_child(mid)
	_home_avatar = BuddyPortrait.new(250, 300, true, false)
	_home_avatar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mid.add_child(_home_avatar)
	_home_color_label = _pill("TIM: BIRU DONGKER", Color(0.09, 0.20, 0.50), Color(1, 1, 1))
	_home_color_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mid.add_child(_home_color_label)

	# Kanan: Daftar Mode Kartun
	var modes := VBoxContainer.new()
	modes.custom_minimum_size = Vector2(346, 0)
	modes.add_theme_constant_override("separation", 10)
	row.add_child(modes)
	for m in MODES:
		modes.add_child(_make_mode_card(m))

	_hint = _label("", 15, COL_MUTED, 4)
	root.add_child(_hint)
	return root

func _make_mode_card(m: Dictionary) -> Control:
	var is_open: bool = m["open"]
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 74)
	if is_open:
		card.add_theme_stylebox_override("panel", _comic_box(COL_CARD_ON, 20, COL_GOLD, 4, 8, 12))
	else:
		card.add_theme_stylebox_override("panel", _comic_box(COL_CARD_LOCK, 20, COL_OUTLINE, 3, 6, 12))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	card.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	var name_l := _label(String(m["name"]), 20, COL_TEXT if is_open else COL_MUTED, 5 if is_open else 0)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(name_l)
	var sub_l := _label(String(m["sub"]), 13, COL_MUTED)
	sub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(sub_l)
	var tag := _pill("MAIN ▶" if is_open else "KUNCI", COL_GREEN if is_open else Color(0.18, 0.22, 0.30), Color(1, 1, 1) if is_open else COL_MUTED)
	h.add_child(tag)
	_ignore_mouse(card)
	var mode_name: String = String(m["name"])
	var mode_id: String = String(m["id"])
	_make_tap(card, func():
		if is_open:
			_open_mode(mode_id)
		else:
			_hint.text = "%s segera hadir — saat ini fokus ke Team Deathmatch!" % mode_name
			_hint.add_theme_color_override("font_color", COL_GOLD)
	)
	return card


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

func _open_mode(mode_id: String) -> void:
	_mode_id = mode_id
	show_lobby()

func show_br() -> void:
	_mode_id = "br"
	show_lobby()

# ---------------------------------------------------------------- Sinkronisasi State
func _refresh() -> void:
	if _home_avatar == null:
		return
	var pp: Dictionary = TeamColors.palette(_pc)
	_home_avatar.set_team_color_idx(_pc)
	_home_color_label.text = "TIM: " + TeamColors.color_name(_pc).to_upper()
	var hc_sb := _comic_box(pp["main"], 14, COL_OUTLINE, 3, 5)
	hc_sb.content_margin_left = 14
	hc_sb.content_margin_right = 14
	hc_sb.content_margin_top = 5
	hc_sb.content_margin_bottom = 5
	_home_color_label.add_theme_stylebox_override("normal", hc_sb)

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
