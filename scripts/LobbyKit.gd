extends RefCounted
# Kit UI NEON-SIBER bersama untuk SEMUA sub-menu (lobi mode) agar serupa menu utama (scripts/LobbyMenu.gd).
# API sengaja mirip UiTheme (box ≙ comic_box, label, btn, pill, style_segment, style_swatch) sehingga konversi
# sebuah lobi cukup mengganti prefix + memakai header()/cta()/section_title().
#
#   const LobbyKit = preload("res://scripts/LobbyKit.gd")
#   add_child(LobbyKit.header("TEAM DEATHMATCH", "4v4v4v4 · 4 MARKAS", ACCENT, [pill1, pill2], func(): back_requested.emit()))

const UiTheme = preload("res://scripts/UiTheme.gd")

const NEON: Color = Color(0.18, 0.88, 1.0)
const NAVY: Color = Color(0.03, 0.08, 0.19, 0.92)
const CARD: Color = Color(0.04, 0.10, 0.23, 0.95)
const CARD_ON: Color = Color(0.05, 0.22, 0.40, 0.97)
const INK: Color = Color(0.03, 0.05, 0.12)
const TEXT: Color = Color(0.96, 0.98, 1.0)
const MUTED: Color = Color(0.62, 0.74, 0.90)
const GOLD: Color = Color(1.0, 0.80, 0.14)
const GREEN: Color = Color(0.14, 0.82, 0.44)


# ------------------------------------------------------------------ kotak neon
static func neon_box(bg: Color, radius: int, border: Color, bw: int, glow: float = 0.0, margin: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(bw)
	if glow > 0.0:
		sb.shadow_color = Color(border.r, border.g, border.b, glow)
		sb.shadow_size = 12
	if margin > 0:
		sb.set_content_margin_all(margin)
	return sb

# Pengganti langsung UiTheme.comic_box(): garis tepi gelap -> rim neon; garis emas (terpilih) -> neon terang berpendar.
static func box(bg: Color, radius: int, border: Color = UiTheme.COL_OUTLINE, bw: int = 4, _bottom_bw: int = 7, margin: int = 0) -> StyleBoxFlat:
	var fill: Color = NAVY.lerp(Color(bg.r, bg.g, bg.b, NAVY.a), 0.30)
	if border.is_equal_approx(UiTheme.COL_OUTLINE):
		return neon_box(fill, radius, Color(NEON.r, NEON.g, NEON.b, 0.50), 2, 0.0, margin)
	if border.is_equal_approx(UiTheme.COL_GOLD):
		return neon_box(fill.lerp(CARD_ON, 0.5), radius, NEON.lightened(0.40), 3, 0.75, margin)
	return neon_box(fill, radius, border, maxi(2, bw - 1), 0.35, margin)

static func panel(accent: Color = NEON, margin: int = 16, radius: int = 18) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", neon_box(NAVY, radius, Color(accent.r, accent.g, accent.b, 0.70), 2, 0.30, margin))
	return p


# ------------------------------------------------------------------ teks, tombol, pil
static func label(txt: String, fs: int, col: Color, outline: int = 0) -> Label:
	return UiTheme.label(txt, fs, col, outline)

static func btn(txt: String, col: Color, fs: int, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	b.add_theme_color_override("font_outline_color", INK)
	b.add_theme_constant_override("outline_size", 5)
	restyle_btn(b, col)
	return b

static func restyle_btn(b: Button, col: Color) -> void:
	var bg: Color = col.darkened(0.30)
	var rim: Color = col.lightened(0.38)
	b.add_theme_stylebox_override("normal", neon_box(bg, 14, rim, 2, 0.55))
	b.add_theme_stylebox_override("hover", neon_box(bg.lightened(0.14), 14, rim.lightened(0.2), 3, 0.85))
	b.add_theme_stylebox_override("pressed", neon_box(bg.darkened(0.16), 14, rim, 2, 0.30))

# Tombol aksi utama (MULAI / MAIN) berpendar sesuai warna aksen mode
static func cta(txt: String, accent: Color, min_h: float = 84.0, fs: int = 28) -> Button:
	var b := btn(txt, accent, fs, Vector2(0, min_h))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg: Color = accent.darkened(0.10)
	var rim: Color = accent.lightened(0.55)
	b.add_theme_stylebox_override("normal", neon_box(bg, 16, rim, 3, 0.75))
	b.add_theme_stylebox_override("hover", neon_box(bg.lightened(0.12), 16, Color(1, 1, 1, 0.95), 3, 0.95))
	b.add_theme_stylebox_override("pressed", neon_box(bg.darkened(0.15), 16, rim, 3, 0.4))
	b.add_theme_font_size_override("font_size", fs)
	return b

# Tombol navigasi panah (◀ ▶) gaya menu utama
static func nav_btn(txt: String, min_size: Vector2 = Vector2(44, 64)) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", 24)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	b.add_theme_stylebox_override("normal", neon_box(Color(0.04, 0.11, 0.26), 16, NEON, 2, 0.5))
	b.add_theme_stylebox_override("hover", neon_box(Color(0.07, 0.18, 0.38), 16, NEON.lightened(0.4), 3, 0.85))
	b.add_theme_stylebox_override("pressed", neon_box(Color(0.03, 0.08, 0.18), 16, NEON, 2, 0.3))
	return b

static func pill(txt: String, bg: Color, fg: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", fg)
	var sb := neon_box(bg.darkened(0.50), 14, bg.lightened(0.15), 2, 0.0)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	l.add_theme_stylebox_override("normal", sb)
	return l

static func section_title(txt: String, accent: Color = NEON) -> Control:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 8)
	var bar := ColorRect.new()
	bar.color = accent
	bar.custom_minimum_size = Vector2(4, 18)
	h.add_child(bar)
	h.add_child(UiTheme.label(txt, 16, accent.lightened(0.45), 4))
	return h


# ------------------------------------------------------------------ segmen & swatch
static func style_segment(b: Button, selected: bool, col: Color) -> void:
	var sb: StyleBoxFlat
	if selected:
		sb = neon_box(col.darkened(0.08), 16, col.lightened(0.45), 2, 0.70)
	else:
		sb = neon_box(Color(1, 1, 1, 0.05), 16, Color(0.30, 0.50, 0.75, 0.35), 1)
	var hov := sb.duplicate() as StyleBoxFlat
	if not selected:
		hov.bg_color = Color(1, 1, 1, 0.12)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	var fc: Color = Color(1, 1, 1) if selected else MUTED
	b.add_theme_color_override("font_color", fc)
	b.add_theme_color_override("font_hover_color", fc)
	b.add_theme_color_override("font_pressed_color", fc)
	b.add_theme_color_override("font_outline_color", INK)
	b.add_theme_constant_override("outline_size", 5 if selected else 0)

static func style_swatch(b: Button, col: Color, selected: bool, label_txt: String = "") -> void:
	var rim: Color = Color(1, 1, 1, 0.95) if selected else Color(col.r, col.g, col.b, 0.60).lightened(0.2)
	var sb := neon_box(col.darkened(0.12), 14 if label_txt != "" else 22, rim, 4 if selected else 2, 0.85 if selected else 0.25)
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = col.lightened(0.10)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	if label_txt != "":
		b.text = ("★ " + label_txt) if selected else label_txt
		b.add_theme_font_size_override("font_size", 18 if selected else 16)
	else:
		b.text = "★" if selected else ""
		b.add_theme_font_size_override("font_size", 24)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	b.add_theme_color_override("font_outline_color", INK)
	b.add_theme_constant_override("outline_size", 6)


# ------------------------------------------------------------------ header bergaya menu utama
# Pita heksagon berpendar aksen mode dengan judul + subjudul (seperti pita "GAME MODES" di menu utama).
class ModeBanner extends Control:
	var accent: Color = Color(0.18, 0.88, 1.0)

	func _init(title_txt: String, sub_txt: String, ac: Color) -> void:
		accent = ac
		custom_minimum_size = Vector2(360, 58)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", -2)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(v)
		var t := Label.new()
		t.text = title_txt
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.add_theme_font_size_override("font_size", 28 if sub_txt != "" else 30)
		t.add_theme_color_override("font_color", Color(1, 1, 1))
		t.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.12))
		t.add_theme_constant_override("outline_size", 8)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(t)
		if sub_txt != "":
			var s := Label.new()
			s.text = sub_txt
			s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			s.add_theme_font_size_override("font_size", 12)
			s.add_theme_color_override("font_color", Color(ac.r, ac.g, ac.b).lightened(0.55))
			s.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.add_child(s)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var ch: float = h * 0.5
		var outer := PackedVector2Array([Vector2(0, ch), Vector2(ch, 0), Vector2(w - ch, 0), Vector2(w, ch), Vector2(w - ch, h), Vector2(ch, h)])
		draw_colored_polygon(outer, Color(0.03, 0.10, 0.25, 0.94))
		var l1 := outer.duplicate()
		l1.append(outer[0])
		draw_polyline(l1, Color(accent.r, accent.g, accent.b, 0.95), 3.0, true)
		var inner := PackedVector2Array([Vector2(9, ch), Vector2(ch + 2, 5), Vector2(w - ch - 2, 5), Vector2(w - 9, ch), Vector2(w - ch - 2, h - 5), Vector2(ch + 2, h - 5)])
		var l2 := inner.duplicate()
		l2.append(inner[0])
		draw_polyline(l2, Color(accent.r, accent.g, accent.b, 0.30), 1.5, true)

static func header(title: String, sub: String, accent: Color, pills: Array, on_back: Callable) -> Control:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	var back := btn("◀", Color(0.16, 0.46, 0.80), 26, Vector2(76, 56))
	back.pressed.connect(on_back)
	head.add_child(back)
	head.add_child(ModeBanner.new(title, sub, accent))
	for p in pills:
		head.add_child(p)
	return head


# ------------------------------------------------------------------ panel HUD berbingkai miring + tab judul (gaya referensi)
class HudTab extends Control:
	var accent: Color = Color(0.18, 0.88, 1.0)
	var _row: HBoxContainer = null

	func _init(ac: Color) -> void:
		accent = ac
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_row = HBoxContainer.new()
		_row.add_theme_constant_override("separation", 10)
		_row.alignment = BoxContainer.ALIGNMENT_CENTER
		_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_row.offset_left = 30.0
		_row.offset_right = -30.0
		add_child(_row)

	func row() -> HBoxContainer:
		return _row

	func _get_minimum_size() -> Vector2:
		var m: Vector2 = _row.get_combined_minimum_size()
		return Vector2(m.x + 60.0, maxf(m.y + 8.0, 36.0))

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var c: float = 14.0
		var pts := PackedVector2Array([Vector2(0, h), Vector2(c, 0), Vector2(w - c, 0), Vector2(w, h)])
		draw_colored_polygon(pts, Color(0.03, 0.10, 0.26, 0.97))
		var ln := pts.duplicate()
		draw_polyline(ln, Color(accent.r, accent.g, accent.b, 0.95), 2.5, true)
		draw_line(Vector2(0, h), Vector2(w, h), Color(0.03, 0.10, 0.26, 1.0), 3.0)

class HudPanel extends VBoxContainer:
	var accent: Color = Color(0.18, 0.88, 1.0)
	var title_label: Label = null
	var body: VBoxContainer = null
	var tab: HudTab = null
	const TAB_H: float = 36.0

	func _init(title_txt: String, ac: Color, extras: Array = []) -> void:
		accent = ac
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		add_theme_constant_override("separation", 0)
		tab = HudTab.new(ac)
		tab.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		add_child(tab)
		title_label = UiTheme.label(title_txt, 17, Color(1, 1, 1), 5)
		tab.row().add_child(title_label)
		for e in extras:
			tab.row().add_child(e)
		var mc := MarginContainer.new()
		mc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		mc.add_theme_constant_override("margin_left", 16)
		mc.add_theme_constant_override("margin_right", 16)
		mc.add_theme_constant_override("margin_top", 12)
		mc.add_theme_constant_override("margin_bottom", 14)
		add_child(mc)
		body = VBoxContainer.new()
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.add_theme_constant_override("separation", 10)
		mc.add_child(body)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var y0: float = TAB_H * 0.5
		var c: float = 20.0
		var pts := PackedVector2Array([Vector2(c, y0), Vector2(w - c, y0), Vector2(w, y0 + c), Vector2(w, h - c), Vector2(w - c, h), Vector2(c, h), Vector2(0, h - c), Vector2(0, y0 + c)])
		draw_colored_polygon(pts, Color(0.03, 0.08, 0.19, 0.88))
		var ln := pts.duplicate()
		ln.append(pts[0])
		draw_polyline(ln, Color(accent.r, accent.g, accent.b, 0.30), 7.0, true)
		draw_polyline(ln, Color(accent.r, accent.g, accent.b, 0.95), 2.5, true)
		# sudut aksen
		for p in [Vector2(w - c, y0), Vector2(w, y0 + c), Vector2(c, h), Vector2(0, h - c)]:
			draw_circle(p, 3.5, Color(1, 1, 1, 0.9))

static func hud_panel(title_txt: String, accent: Color = NEON, extras: Array = []) -> HudPanel:
	return HudPanel.new(title_txt, accent, extras)
