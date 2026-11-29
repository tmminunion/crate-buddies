extends RefCounted
# Utilitas UI Vector Cartoon bersama untuk Main Menu dan semua Lobi Mode (modes/*/*Lobby.gd).
# Menjaga gaya visual seragam tanpa duplikasi kode antar mode.

const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")

const PORTRAITS: Array = [
	preload("res://assets/portraits/buddy_0.png"),
	preload("res://assets/portraits/buddy_1.png"),
	preload("res://assets/portraits/buddy_2.png"),
	preload("res://assets/portraits/buddy_3.png"),
]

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

const DIFF_KEYS: Array = ["easy", "normal", "hard"]
const DIFFS: Dictionary = {
	"easy": {"name": "Easy", "col": Color(0.16, 0.78, 0.44)},
	"normal": {"name": "Normal", "col": Color(0.98, 0.62, 0.12)},
	"hard": {"name": "Hard", "col": Color(0.92, 0.24, 0.24)},
}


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


static func comic_box(bg: Color, radius: int, border: Color = COL_OUTLINE, bw: int = 4, bottom_bw: int = 7, margin: int = 0) -> StyleBoxFlat:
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

static func label(txt: String, fs: int, col: Color, outline: int = 0) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", COL_OUTLINE)
		l.add_theme_constant_override("outline_size", outline)
	return l

static func btn(txt: String, col: Color, fs: int, min_size: Vector2) -> Button:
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

	var sb := comic_box(col, 22, COL_OUTLINE, 4, 8)
	sb.content_margin_bottom = 4
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = col.lightened(0.10)
	var prs := comic_box(col.darkened(0.08), 22, COL_OUTLINE, 4, 4)
	prs.content_margin_top = 4
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", prs)
	return b

static func pill(txt: String, bg: Color, fg: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", fg)
	l.add_theme_color_override("font_outline_color", COL_OUTLINE)
	l.add_theme_constant_override("outline_size", 4 if fg.v > 0.8 else 0)
	var sb := comic_box(bg, 14, COL_OUTLINE, 3, 4)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	l.add_theme_stylebox_override("normal", sb)
	return l

static func make_tap(ctrl: Control, cb: Callable) -> void:
	ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	ctrl.gui_input.connect(func(ev: InputEvent):
		var mb := ev as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			cb.call()
	)

static func ignore_mouse(node: Node) -> void:
	for c in node.get_children():
		if c is Control:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		ignore_mouse(c)

static func style_segment(b: Button, selected: bool, col: Color) -> void:
	var sb: StyleBoxFlat
	if selected:
		sb = comic_box(col, 20, COL_OUTLINE, 3, 5)
	else:
		sb = StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.04)
		sb.set_corner_radius_all(20)
	var hov := sb.duplicate() as StyleBoxFlat
	if not selected:
		hov.bg_color = Color(1, 1, 1, 0.12)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	var fc := Color(1, 1, 1) if selected else COL_MUTED
	b.add_theme_color_override("font_color", fc)
	b.add_theme_color_override("font_hover_color", fc)
	b.add_theme_color_override("font_pressed_color", fc)
	b.add_theme_color_override("font_outline_color", COL_OUTLINE)
	b.add_theme_constant_override("outline_size", 5 if selected else 0)

static func style_swatch(b: Button, col: Color, selected: bool) -> void:
	var border_col := COL_GOLD if selected else COL_OUTLINE
	var sb := comic_box(col, 24, border_col, 4 if selected else 3, 6 if selected else 5)
	if selected:
		sb.shadow_color = Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.55)
		sb.shadow_size = 10
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = col.lightened(0.14)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.text = "★" if selected else ""
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_color_override("font_outline_color", COL_OUTLINE)
	b.add_theme_constant_override("outline_size", 5)

static func make_map_card(key: String, on_select: Callable) -> PanelContainer:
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

	v.add_child(label(String(info["name"]), 16, COL_TEXT, 4))
	var d := label(String(info["desc"]), 11, COL_MUTED)
	d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(d)
	ignore_mouse(card)
	make_tap(card, func(): on_select.call(key))
	return card
