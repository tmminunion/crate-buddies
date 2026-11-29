extends VBoxContainer
# Menu utama ala CODM:
#   Beranda -> pilih mode (Team Deathmatch aktif, lainnya terkunci / segera hadir)
#   Lobi    -> 4 slot karakter (2 vs 2), warna tiap tim, arena, level AI, tombol mulai.
# Tiap slot punya flag is_ai, jadi nanti slot bisa diisi pemain online (tunggu / join).

const TeamColors = preload("res://scripts/TeamColors.gd")

signal colors_changed(player_idx: int, enemy_idx: int)
signal start_requested(map_key: String, difficulty: String, player_idx: int, enemy_idx: int)

const COL_TEXT := Color(0.96, 0.98, 1.0)
const COL_MUTED := Color(0.62, 0.72, 0.86)
const COL_LINE := Color(1, 1, 1, 0.12)
const COL_CARD := Color(0.09, 0.13, 0.22, 0.95)
const COL_CARD_ON := Color(0.07, 0.19, 0.30, 0.98)
const COL_GOLD := Color(1.0, 0.78, 0.14)
const COL_CYAN := Color(0.18, 0.86, 1.0)
const COL_GREEN := Color(0.10, 0.80, 0.48)

const MODES: Array = [
	{"id": "tdm", "name": "TEAM DEATHMATCH", "sub": "2 vs 2  ·  Offline lawan AI", "open": true},
	{"id": "br", "name": "BATTLE ROYALE", "sub": "Terkunci  ·  segera hadir", "open": false},
	{"id": "ranked", "name": "RANKED", "sub": "Terkunci  ·  segera hadir", "open": false},
	{"id": "tournament", "name": "TURNAMEN", "sub": "Terkunci  ·  segera hadir", "open": false},
]
const MAP_KEYS: Array = ["island", "canyon", "factory"]
const MAPS: Dictionary = {
	"island": {"name": "Island", "desc": "Padang hijau", "sky": Color(0.32, 0.68, 0.96), "ground": Color(0.18, 0.72, 0.22)},
	"canyon": {"name": "Canyon", "desc": "Lembah gurun", "sky": Color(0.95, 0.66, 0.42), "ground": Color(0.76, 0.44, 0.24)},
	"factory": {"name": "Factory", "desc": "Pabrik malam", "sky": Color(0.17, 0.24, 0.40), "ground": Color(0.36, 0.39, 0.46)},
}
const DIFF_KEYS: Array = ["easy", "normal", "hard"]
const DIFFS: Dictionary = {
	"easy": {"name": "Easy", "col": Color(0.16, 0.72, 0.46)},
	"normal": {"name": "Normal", "col": Color(0.96, 0.62, 0.12)},
	"hard": {"name": "Hard", "col": Color(0.90, 0.26, 0.24)},
}

# Slot lobi. is_ai = false nantinya untuk pemain online yang join.
var _slots: Array = [
	{"team": 0, "name": "KAMU", "status": "Pemain", "is_ai": false},
	{"team": 0, "name": "REKAN", "status": "AI  ·  slot terbuka", "is_ai": true},
	{"team": 1, "name": "BOT 1", "status": "AI", "is_ai": true},
	{"team": 1, "name": "BOT 2", "status": "AI", "is_ai": true},
]

var _map: String = "island"
var _diff: String = "normal"
var _pc: int = 0   # warna tim kamu
var _ec: int = 1   # warna tim lawan

var _home: Control
var _lobby: Control
var _hint: Label
var _home_avatar: Avatar
var _home_color_label: Label
var _slot_avatars: Array = []     # {"avatar": Avatar, "team": int}
var _team_titles: Array = [null, null]
var _swatches: Array = [{}, {}]   # [team] -> {idx: Button}
var _map_cards: Dictionary = {}
var _diff_btns: Dictionary = {}


# ---------------------------------------------------------------- avatar buddy
class Avatar extends Control:
	var main_col: Color = Color(0.14, 0.54, 1.0)
	var plate_col: Color = Color(0.08, 0.30, 0.64)
	var glow_col: Color = Color(0.25, 0.95, 1.0)
	var bob: bool = false
	var _t: float = 0.0

	func _init(w: float = 80.0, h: float = 104.0, do_bob: bool = false) -> void:
		custom_minimum_size = Vector2(w, h)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		bob = do_bob
		set_process(do_bob)

	func set_palette(pal: Dictionary) -> void:
		main_col = pal["main"]
		plate_col = pal["plate"]
		glow_col = pal["glow"]
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _sb(col: Color, r_top: int, r_bot: int) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.corner_radius_top_left = r_top
		sb.corner_radius_top_right = r_top
		sb.corner_radius_bottom_left = r_bot
		sb.corner_radius_bottom_right = r_bot
		return sb

	func _draw() -> void:
		var sc: float = minf(size.x / 100.0, size.y / 130.0)
		if sc <= 0.0:
			return
		var ox: float = (size.x - 100.0 * sc) * 0.5
		var oy: float = size.y - 130.0 * sc
		# bayangan
		draw_set_transform(Vector2(ox + 50.0 * sc, oy + 126.0 * sc), 0.0, Vector2(sc, sc * 0.26))
		draw_circle(Vector2.ZERO, 36.0, Color(0, 0, 0, 0.35))
		var lift: float = (sin(_t * 2.4) * 3.0) if bob else 0.0
		draw_set_transform(Vector2(ox, oy + lift * sc), 0.0, Vector2(sc, sc))
		var dark := Color(0.14, 0.16, 0.22)
		# kaki
		draw_style_box(_sb(dark, 4, 6), Rect2(31, 94, 15, 30))
		draw_style_box(_sb(dark, 4, 6), Rect2(54, 94, 15, 30))
		# lengan
		draw_style_box(_sb(plate_col, 7, 7), Rect2(14, 60, 14, 34))
		draw_style_box(_sb(plate_col, 7, 7), Rect2(72, 60, 14, 34))
		# badan (apron) + saku
		draw_style_box(_sb(main_col, 10, 8), Rect2(26, 56, 48, 44))
		draw_style_box(_sb(plate_col, 4, 4), Rect2(36, 80, 28, 14))
		# kepala cangkir tembaga berkubah
		var copper := Color(0.80, 0.47, 0.22)
		draw_style_box(_sb(copper, 22, 6), Rect2(26, 8, 48, 50))
		draw_style_box(_sb(Color(1, 1, 1, 0.16), 6, 6), Rect2(32, 14, 8, 24))
		# ikat kepala warna tim
		draw_rect(Rect2(26, 36, 48, 9), main_col)
		# mata neon
		draw_circle(Vector2(41, 26), 4.2, glow_col)
		draw_circle(Vector2(59, 26), 4.2, glow_col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------------------------------------------------------------- setup
func _ready() -> void:
	_home = _build_home()
	add_child(_home)
	_lobby = _build_lobby()
	add_child(_lobby)
	show_home()

func show_home() -> void:
	_home.visible = true
	_lobby.visible = false
	_hint.text = "Ketuk Team Deathmatch untuk masuk ke lobi"
	_hint.add_theme_color_override("font_color", COL_MUTED)
	_refresh()

func show_lobby() -> void:
	_home.visible = false
	_lobby.visible = true
	_refresh()


# ---------------------------------------------------------------- helpers
func _box(bg: Color, radius: int, border: Color = Color(0, 0, 0, 0), bw: int = 0, margin: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	if margin > 0:
		sb.set_content_margin_all(margin)
	return sb

func _label(txt: String, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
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
	var sb := _box(col, 20)
	sb.border_color = col.darkened(0.38)
	sb.border_width_bottom = 6
	sb.content_margin_bottom = 4
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = col.lightened(0.08)
	var prs := sb.duplicate() as StyleBoxFlat
	prs.bg_color = col.darkened(0.1)
	prs.border_width_bottom = 2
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
	var sb: StyleBoxFlat = _box(col, 22) if selected else _box(Color(1, 1, 1, 0), 22)
	var hov := sb.duplicate() as StyleBoxFlat
	if not selected:
		hov.bg_color = Color(1, 1, 1, 0.08)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	var fc := Color(1, 1, 1) if selected else COL_MUTED
	btn.add_theme_color_override("font_color", fc)
	btn.add_theme_color_override("font_hover_color", fc)
	btn.add_theme_color_override("font_pressed_color", fc)

func _style_swatch(btn: Button, col: Color, selected: bool, taken: bool) -> void:
	var sb := _box(col, 24, Color(1, 1, 1, 1.0) if selected else Color(0, 0, 0, 0.45), 5 if selected else 3)
	if selected:
		sb.shadow_color = Color(col.r, col.g, col.b, 0.6)
		sb.shadow_size = 12
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = col.lightened(0.12)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	btn.modulate.a = 0.5 if taken else 1.0


# ---------------------------------------------------------------- beranda
func _build_home() -> Control:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)

	var title := _label("THE CUP TIP", 48, COL_GOLD)
	title.add_theme_color_override("font_outline_color", Color(0.36, 0.2, 0.02))
	title.add_theme_constant_override("outline_size", 12)
	root.add_child(title)
	root.add_child(_label("Pilih mode permainan", 15, COL_MUTED))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	root.add_child(row)

	# kiri: profil
	var prof := PanelContainer.new()
	prof.custom_minimum_size = Vector2(250, 0)
	prof.add_theme_stylebox_override("panel", _box(COL_CARD, 20, COL_LINE, 2, 18))
	row.add_child(prof)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	prof.add_child(pv)
	pv.add_child(_label("PEMAIN", 14, COL_MUTED))
	pv.add_child(_label("Cup Buddy", 26, COL_GOLD))
	pv.add_child(_label("LV. 1", 16, COL_TEXT))
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 14)
	pv.add_child(sp)
	pv.add_child(_label("Status: OFFLINE", 15, COL_GREEN))
	pv.add_child(_label("Lawan: AI", 15, COL_TEXT))
	pv.add_child(_label("Online / join teman:\nsegera hadir", 14, COL_MUTED))

	# tengah: karakter
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 6)
	row.add_child(mid)
	_home_avatar = Avatar.new(230.0, 300.0, true)
	_home_avatar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mid.add_child(_home_avatar)
	_home_color_label = _label("Warna tim: Biru", 16, COL_MUTED)
	mid.add_child(_home_color_label)

	# kanan: daftar mode
	var modes := VBoxContainer.new()
	modes.custom_minimum_size = Vector2(340, 0)
	modes.add_theme_constant_override("separation", 10)
	row.add_child(modes)
	for m in MODES:
		modes.add_child(_make_mode_card(m))

	_hint = _label("", 15, COL_MUTED)
	root.add_child(_hint)
	return root

func _make_mode_card(m: Dictionary) -> Control:
	var is_open: bool = m["open"]
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 76)
	if is_open:
		card.add_theme_stylebox_override("panel", _box(COL_CARD_ON, 18, COL_CYAN, 3, 12))
	else:
		card.add_theme_stylebox_override("panel", _box(Color(0.07, 0.09, 0.14, 0.8), 18, COL_LINE, 2, 12))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	card.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	var name_l := _label(String(m["name"]), 21, COL_TEXT if is_open else COL_MUTED)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(name_l)
	var sub_l := _label(String(m["sub"]), 13, COL_MUTED)
	sub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(sub_l)
	var tag := Label.new()
	tag.text = "MAIN" if is_open else "KUNCI"
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 14)
	tag.add_theme_color_override("font_color", Color(0.02, 0.2, 0.1) if is_open else COL_MUTED)
	var tag_sb := _box(COL_GREEN if is_open else Color(1, 1, 1, 0.08), 12)
	tag_sb.content_margin_left = 10
	tag_sb.content_margin_right = 10
	tag_sb.content_margin_top = 4
	tag_sb.content_margin_bottom = 4
	tag.add_theme_stylebox_override("normal", tag_sb)
	h.add_child(tag)
	_ignore_mouse(card)
	var mode_name: String = String(m["name"])
	_make_tap(card, func():
		if is_open:
			show_lobby()
		else:
			_hint.text = "%s segera hadir — saat ini fokus ke Team Deathmatch." % mode_name
			_hint.add_theme_color_override("font_color", COL_GOLD)
	)
	return card


# ---------------------------------------------------------------- lobi
func _build_lobby() -> Control:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)

	# header
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	root.add_child(head)
	var back := _btn("Kembali", Color(0.24, 0.26, 0.34), 18, Vector2(140, 48))
	back.pressed.connect(show_home)
	head.add_child(back)
	var title := _label("TEAM DEATHMATCH", 32, COL_GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_outline_color", Color(0.36, 0.2, 0.02))
	title.add_theme_constant_override("outline_size", 8)
	head.add_child(title)
	head.add_child(_pill("OFFLINE · AI", COL_GREEN, Color(0.02, 0.2, 0.1)))
	head.add_child(_pill("ONLINE · SEGERA", Color(1, 1, 1, 0.08), COL_MUTED))

	# badan
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 22)
	root.add_child(body)

	# kiri: slot pemain
	var left := PanelContainer.new()
	left.custom_minimum_size = Vector2(610, 0)
	left.add_theme_stylebox_override("panel", _box(Color(0, 0, 0, 0.22), 20, COL_LINE, 1, 16))
	body.add_child(left)
	var teams := HBoxContainer.new()
	teams.add_theme_constant_override("separation", 10)
	left.add_child(teams)
	teams.add_child(_build_team_col(0))
	var vs := _label("VS", 26, COL_GOLD)
	vs.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	teams.add_child(vs)
	teams.add_child(_build_team_col(1))

	# kanan: arena, level AI, mulai
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(420, 0)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	body.add_child(right)

	right.add_child(_label("PILIH ARENA", 14, COL_MUTED))
	var map_row := HBoxContainer.new()
	map_row.add_theme_constant_override("separation", 8)
	right.add_child(map_row)
	for key in MAP_KEYS:
		var card := _make_map_card(key)
		map_row.add_child(card)
		_map_cards[key] = card

	right.add_child(_label("LEVEL AI LAWAN", 14, COL_MUTED))
	var seg := PanelContainer.new()
	seg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var seg_sb := _box(Color(0, 0, 0, 0.35), 28, COL_LINE, 1)
	seg_sb.set_content_margin_all(5)
	seg.add_theme_stylebox_override("panel", seg_sb)
	right.add_child(seg)
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 4)
	seg.add_child(diff_row)
	for key in DIFF_KEYS:
		var b := Button.new()
		b.text = String(DIFFS[key]["name"])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(112, 44)
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(func():
			_diff = key
			_refresh()
		)
		diff_row.add_child(b)
		_diff_btns[key] = b

	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(grow)

	var start := _btn("MULAI PERTANDINGAN", COL_GREEN, 24, Vector2(0, 68))
	start.add_theme_color_override("font_outline_color", Color(0.02, 0.3, 0.16))
	start.add_theme_constant_override("outline_size", 6)
	start.pressed.connect(func(): start_requested.emit(_map, _diff, _pc, _ec))
	right.add_child(start)
	return root

func _pill(txt: String, bg: Color, fg: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", fg)
	var sb := _box(bg, 14)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	l.add_theme_stylebox_override("normal", sb)
	return l

func _build_team_col(team: int) -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)

	var t := _label("TIM KAMU" if team == 0 else "TIM LAWAN", 18, COL_TEXT)
	col.add_child(t)
	_team_titles[team] = t

	var slots_row := HBoxContainer.new()
	slots_row.alignment = BoxContainer.ALIGNMENT_CENTER
	slots_row.add_theme_constant_override("separation", 8)
	col.add_child(slots_row)
	for s in _slots:
		if int(s["team"]) == team:
			slots_row.add_child(_make_slot_card(s))

	col.add_child(_label("Warna tim", 14, COL_MUTED))
	var sw_row := HBoxContainer.new()
	sw_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sw_row.add_theme_constant_override("separation", 8)
	col.add_child(sw_row)
	for i in range(TeamColors.NAMES.size()):
		var sw := Button.new()
		sw.focus_mode = Control.FOCUS_NONE
		sw.custom_minimum_size = Vector2(48, 48)
		sw.pressed.connect(func(): _pick_color(team, i))
		sw_row.add_child(sw)
		_swatches[team][i] = sw
	return col

func _make_slot_card(s: Dictionary) -> Control:
	var is_me: bool = not bool(s["is_ai"])
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(130, 0)
	card.add_theme_stylebox_override("panel", _box(COL_CARD, 16, COL_GOLD if is_me else COL_LINE, 3 if is_me else 2, 8))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	card.add_child(v)
	var av := Avatar.new(84.0, 108.0, is_me)
	av.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(av)
	v.add_child(_label(String(s["name"]), 16, COL_GOLD if is_me else COL_TEXT))
	var st := _label(String(s["status"]), 12, COL_MUTED)
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st.custom_minimum_size = Vector2(110, 32)
	v.add_child(st)
	_slot_avatars.append({"avatar": av, "team": int(s["team"])})
	return card

func _make_map_card(key: String) -> Control:
	var info: Dictionary = MAPS[key]
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	var sky := ColorRect.new()
	sky.color = info["sky"]
	sky.custom_minimum_size = Vector2(0, 28)
	v.add_child(sky)
	var ground := ColorRect.new()
	ground.color = info["ground"]
	ground.custom_minimum_size = Vector2(0, 28)
	v.add_child(ground)
	v.add_child(_label(String(info["name"]), 17, COL_TEXT))
	var d := _label(String(info["desc"]), 12, COL_MUTED)
	d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(d)
	_ignore_mouse(card)
	_make_tap(card, func():
		_map = key
		_refresh()
	)
	return card

func _pick_color(team: int, idx: int) -> void:
	if team == 0:
		_pc = idx
		if _ec == _pc:
			_ec = TeamColors.enemy_for(_pc)
	else:
		_ec = idx
		if _pc == _ec:
			_pc = TeamColors.enemy_for(_ec)
	_refresh()
	colors_changed.emit(_pc, _ec)


# ---------------------------------------------------------------- tampilan ikut state
func _refresh() -> void:
	if _home_avatar == null:
		return
	var pp: Dictionary = TeamColors.palette(_pc)
	var ep: Dictionary = TeamColors.palette(_ec)
	_home_avatar.set_palette(pp)
	_home_color_label.text = "Warna tim: " + TeamColors.color_name(_pc)

	for e in _slot_avatars:
		var av: Avatar = e["avatar"]
		av.set_palette(pp if int(e["team"]) == 0 else ep)
	for team in range(2):
		var tl: Label = _team_titles[team]
		if tl != null:
			var main_col: Color = pp["main"] if team == 0 else ep["main"]
			tl.add_theme_color_override("font_color", main_col.lightened(0.25))
		var own_idx: int = _pc if team == 0 else _ec
		var other_idx: int = _ec if team == 0 else _pc
		var sw: Dictionary = _swatches[team]
		for i in sw.keys():
			var pal: Dictionary = TeamColors.palette(int(i))
			_style_swatch(sw[i], pal["main"], int(i) == own_idx, int(i) == other_idx)

	for k in _map_cards.keys():
		var card: PanelContainer = _map_cards[k]
		var on: bool = k == _map
		card.add_theme_stylebox_override("panel", _box(COL_CARD_ON if on else COL_CARD, 16, COL_CYAN if on else COL_LINE, 3 if on else 2, 8))
	for k in _diff_btns.keys():
		_style_segment(_diff_btns[k], k == _diff, DIFFS[k]["col"])
