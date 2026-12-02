extends RefCounted
# Kit UI NEON-SIBER bersama untuk SEMUA sub-menu (lobi mode) agar serupa menu utama (scripts/LobbyMenu.gd).
# API sengaja mirip UiTheme (box ≙ comic_box, label, btn, pill, style_segment, style_swatch) sehingga konversi
# sebuah lobi cukup mengganti prefix + memakai header()/cta()/section_title().
#
#   const LobbyKit = preload("res://scripts/LobbyKit.gd")
#   add_child(LobbyKit.header("TEAM DEATHMATCH", "4v4v4v4 · 4 MARKAS", ACCENT, [pill1, pill2], func(): back_requested.emit()))

const UiTheme = preload("res://scripts/UiTheme.gd")
const PlayerProfile = preload("res://scripts/PlayerProfile.gd")
const AvatarCatalog = preload("res://scripts/AvatarCatalog.gd")
const PlayerWallet = preload("res://scripts/PlayerWallet.gd")

const NEON: Color = Color(0.18, 0.88, 1.0)
const NAVY: Color = Color(0.03, 0.08, 0.19, 0.92)
const CARD: Color = Color(0.04, 0.10, 0.23, 0.95)
const CARD_ON: Color = Color(0.05, 0.22, 0.40, 0.97)
const INK: Color = Color(0.03, 0.05, 0.12)
const TEXT: Color = Color(0.96, 0.98, 1.0)
const MUTED: Color = Color(0.62, 0.74, 0.90)
const GOLD: Color = Color(1.0, 0.80, 0.14)
const GREEN: Color = Color(0.14, 0.82, 0.44)

# Warna aksen mode yang sedang dibuka (diisi tiap lobi di _ready) — dipakai panah & komponen bersama
static var mode_accent: Color = Color(0.18, 0.88, 1.0)

# Buang emoji di luar BMP (tampil kotak kosong di font Godot)
static func clean_text(t: String) -> String:
	var out: String = ""
	for i in range(t.length()):
		if t.unicode_at(i) <= 0xFFFF:
			out += t[i]
	return out.strip_edges()


# ------------------------------------------------------------------ kotak neon (chamfered octagon futuristik, bebas kapsul)
static func neon_box(bg: Color, radius: int, border: Color, bw: int, glow: float = 0.0, margin: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_detail = 1
	sb.set_corner_radius_all(mini(radius, 12))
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
	return HexButton.new(txt, col, fs, min_size, false)

static func restyle_btn(b: Button, col: Color) -> void:
	if b is HexButton:
		(b as HexButton).set_accent(col)
		return
	var bg: Color = col.darkened(0.30)
	var rim: Color = col.lightened(0.38)
	b.add_theme_stylebox_override("normal", neon_box(bg, 10, rim, 2, 0.55))
	b.add_theme_stylebox_override("hover", neon_box(bg.lightened(0.14), 10, rim.lightened(0.2), 3, 0.85))
	b.add_theme_stylebox_override("pressed", neon_box(bg.darkened(0.16), 10, rim, 2, 0.30))

# Tombol aksi utama (MULAI / MAIN) heksagonal berpendar sesuai warna aksen mode
static func cta(txt: String, accent: Color, min_h: float = 78.0, fs: int = 26) -> Button:
	var b := HexButton.new(clean_text(txt), accent, fs, Vector2(0, maxf(54.0, min_h * 0.92)), true)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b

# Pelat neon heksagonal seragam untuk tombol sekunder (BACK, MABAR, SYNC, dst)
static func plate(txt: String, col: Color, fs: int = 17, min_size: Vector2 = Vector2(132, 48)) -> Button:
	return HexButton.new(txt, col, fs, min_size, false)

# Gaya input teks chamfered cyber-futuristik (menggantikan kotak/kapsul default LineEdit)
static func style_input(le: LineEdit, col: Color = NEON) -> void:
	var nsb := StyleBoxFlat.new()
	nsb.bg_color = Color(0.02, 0.06, 0.14, 0.94)
	nsb.corner_detail = 1
	nsb.set_corner_radius_all(8)
	nsb.border_color = Color(col.r, col.g, col.b, 0.78)
	nsb.set_border_width_all(2)
	nsb.content_margin_left = 12.0
	nsb.content_margin_right = 12.0
	nsb.content_margin_top = 6.0
	nsb.content_margin_bottom = 6.0
	var fsb := nsb.duplicate() as StyleBoxFlat
	fsb.bg_color = Color(0.03, 0.09, 0.20, 0.98)
	fsb.border_color = GOLD if col.is_equal_approx(NEON) else col.lightened(0.35)
	fsb.shadow_color = Color(fsb.border_color.r, fsb.border_color.g, fsb.border_color.b, 0.42)
	fsb.shadow_size = 8
	le.add_theme_stylebox_override("normal", nsb)
	le.add_theme_stylebox_override("focus", fsb)
	le.add_theme_stylebox_override("read_only", nsb)
	le.add_theme_color_override("font_color", Color(0.96, 0.99, 1.0))
	le.add_theme_color_override("font_placeholder_color", Color(0.54, 0.70, 0.88, 0.82))
	le.add_theme_color_override("caret_color", col.lightened(0.30))

# Tombol navigasi panah lancip futuristik (◀ lancip ke kiri, ▶ lancip ke kanan) + HUD glow
class CyberNavArrow extends Button:
	var dir: int = -1   # -1 = kiri (lancip ke kiri), +1 = kanan (lancip ke kanan)
	var accent: Color = Color(0.18, 0.88, 1.0)
	var _hover: bool = false
	var _down: bool = false

	func _init(txt: String, ac: Color, min_sz: Vector2 = Vector2(44, 64)) -> void:
		text = ""
		dir = -1 if ("◀" in txt or "<" in txt) else 1
		accent = ac
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = min_sz
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var empty := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(st, empty)
		mouse_entered.connect(func(): _hover = true; queue_redraw())
		mouse_exited.connect(func(): _hover = false; _down = false; queue_redraw())
		button_down.connect(func(): _down = true; queue_redraw())
		button_up.connect(func(): _down = false; queue_redraw())

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 16.0 or h < 20.0:
			return
		var pad: float = 2.5
		var nose: float = minf(15.0, w * 0.42)
		var cut: float = 7.0
		var my: float = h * 0.5
		var poly: PackedVector2Array
		if dir < 0:
			poly = PackedVector2Array([
				Vector2(pad, my),
				Vector2(pad + nose, pad),
				Vector2(w - pad - cut, pad),
				Vector2(w - pad, pad + cut),
				Vector2(w - pad, h - pad - cut),
				Vector2(w - pad - cut, h - pad),
				Vector2(pad + nose, h - pad),
			])
		else:
			poly = PackedVector2Array([
				Vector2(w - pad, my),
				Vector2(w - pad - nose, pad),
				Vector2(pad + cut, pad),
				Vector2(pad, pad + cut),
				Vector2(pad, h - pad - cut),
				Vector2(pad + cut, h - pad),
				Vector2(w - pad - nose, h - pad),
			])
		var bg := Color(0.03, 0.11, 0.26, 0.94)
		if _down:
			bg = Color(0.08, 0.24, 0.48, 0.98)
		elif _hover:
			bg = Color(0.06, 0.18, 0.38, 0.96)
		draw_colored_polygon(poly, bg)
		# Kilau kaca cyber atas
		var sheen: PackedVector2Array
		if dir < 0:
			sheen = PackedVector2Array([Vector2(pad, my), Vector2(pad + nose, pad), Vector2(w - pad - cut, pad), Vector2(w - pad, pad + cut), Vector2(w - pad, my)])
		else:
			sheen = PackedVector2Array([Vector2(w - pad, my), Vector2(w - pad - nose, pad), Vector2(pad + cut, pad), Vector2(pad, pad + cut), Vector2(pad, my)])
		draw_colored_polygon(sheen, Color(accent.r, accent.g, accent.b, 0.24 if _hover else 0.14))
		# HUD glow luar + bingkai neon lancip
		var rim := accent.lightened(0.35 if (_hover or _down) else 0.15)
		var loop := poly.duplicate()
		loop.append(poly[0])
		draw_polyline(loop, Color(rim.r, rim.g, rim.b, 0.50 if _hover else 0.30), 5.5, true)
		draw_polyline(loop, rim, 2.2, true)
		# Ikon segitiga panah putih berpendar di tengah
		var cx: float = w * (0.55 if dir < 0 else 0.45)
		var aw: float = 6.5
		var ah: float = 8.5
		var tri: PackedVector2Array
		if dir < 0:
			tri = PackedVector2Array([Vector2(cx - aw, my), Vector2(cx + aw * 0.75, my - ah), Vector2(cx + aw * 0.75, my + ah)])
		else:
			tri = PackedVector2Array([Vector2(cx + aw, my), Vector2(cx - aw * 0.75, my - ah), Vector2(cx - aw * 0.75, my + ah)])
		draw_colored_polygon(tri, Color(1, 1, 1, 0.96))

static func nav_btn(txt: String, min_size: Vector2 = Vector2(44, 64)) -> Button:
	return CyberNavArrow.new(txt, mode_accent, min_size)

# Badge HUD Heksagonal Futuristik (menggantikan kapsul bulat di semua header sub-menu & panel)
class HexPill extends Label:
	var hex_col: Color = Color(0.18, 0.88, 1.0)
	var fg_col: Color = Color(1, 1, 1)
	var font_sz: int = 13

	func _init(txt: String, bg: Color, fg: Color) -> void:
		text = txt
		hex_col = bg
		fg_col = fg
		horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_theme_font_size_override("font_size", font_sz)
		# Sembunyikan teks native agar ukuran minimum otomatis tetap akurat, lalu gambar teks di atas poligon di _draw()
		add_theme_color_override("font_color", Color(0, 0, 0, 0))
		add_theme_constant_override("outline_size", 0)
		var empty := StyleBoxEmpty.new()
		empty.content_margin_left = 18
		empty.content_margin_right = 18
		empty.content_margin_top = 6
		empty.content_margin_bottom = 6
		add_theme_stylebox_override("normal", empty)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 12.0 or h < 10.0:
			return
		var pad: float = 2.0
		var tip: float = minf(11.0, h * 0.36)
		var my: float = h * 0.5
		var poly := PackedVector2Array([
			Vector2(pad, my),
			Vector2(pad + tip, pad),
			Vector2(w - pad - tip, pad),
			Vector2(w - pad, my),
			Vector2(w - pad - tip, h - pad),
			Vector2(pad + tip, h - pad),
		])
		var fill_c: Color = Color(hex_col.r * 0.24, hex_col.g * 0.28, hex_col.b * 0.36, 0.92)
		var rim_c: Color = hex_col.lightened(0.26)
		draw_colored_polygon(poly, fill_c)
		var sheen := PackedVector2Array([
			Vector2(pad, my),
			Vector2(pad + tip, pad),
			Vector2(w - pad - tip, pad),
			Vector2(w - pad, my),
		])
		draw_colored_polygon(sheen, Color(rim_c.r, rim_c.g, rim_c.b, 0.16))
		var loop := poly.duplicate()
		loop.append(poly[0])
		draw_polyline(loop, Color(rim_c.r, rim_c.g, rim_c.b, 0.32), 5.0, true)
		draw_polyline(loop, rim_c, 2.0, true)
		# Gambar teks tajam DI ATAS poligon heksagon
		var font := get_theme_font("font")
		var ty: float = my + float(font_sz) * 0.36
		var outline_c := Color(0.02, 0.04, 0.10, 0.96)
		for off in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1.5)]:
			draw_string(font, Vector2(0.0, ty) + off, text, HORIZONTAL_ALIGNMENT_CENTER, w, font_sz, outline_c)
		draw_string(font, Vector2(0.0, ty), text, HORIZONTAL_ALIGNMENT_CENTER, w, font_sz, fg_col)

static func pill(txt: String, bg: Color, fg: Color) -> Label:
	return HexPill.new(txt, bg, fg)

# Tombol HUD Heksagonal Futuristik (menggantikan tombol kapsul di seluruh sub-menu, popup, dan CTA)
class HexButton extends Button:
	var hex_col: Color = Color(0.18, 0.88, 1.0)
	var font_sz: int = 16
	var is_cta: bool = false
	var _hover: bool = false
	var _down: bool = false

	func _init(txt: String, col: Color, fs: int = 16, min_sz: Vector2 = Vector2(148, 48), cta_mode: bool = false) -> void:
		text = txt
		hex_col = col
		font_sz = fs
		is_cta = cta_mode
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = min_sz
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_theme_font_size_override("font_size", fs)
		# Sembunyikan teks native agar tidak tertimpa poligon, lalu gambar teks tajam di atas poligon di _draw()
		add_theme_color_override("font_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_hover_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_pressed_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_disabled_color", Color(0, 0, 0, 0))
		add_theme_constant_override("outline_size", 0)
		var empty := StyleBoxEmpty.new()
		var hm: float = 24.0 if is_cta else 18.0
		empty.content_margin_left = hm
		empty.content_margin_right = hm
		empty.content_margin_top = 6
		empty.content_margin_bottom = 6
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(st, empty)
		mouse_entered.connect(func(): _hover = true; queue_redraw())
		mouse_exited.connect(func(): _hover = false; _down = false; queue_redraw())
		button_down.connect(func(): _down = true; queue_redraw())
		button_up.connect(func(): _down = false; queue_redraw())

	func set_accent(col: Color) -> void:
		hex_col = col
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 18.0 or h < 14.0:
			return
		var pad: float = 2.5
		var tip: float = minf(16.0 if is_cta else 13.0, minf(h * 0.40, w * 0.20))
		var my: float = h * 0.5
		var poly := PackedVector2Array([
			Vector2(pad, my),
			Vector2(pad + tip, pad),
			Vector2(w - pad - tip, pad),
			Vector2(w - pad, my),
			Vector2(w - pad - tip, h - pad),
			Vector2(pad + tip, h - pad),
		])
		var a_mul: float = 0.48 if disabled else 1.0
		var fill_c: Color
		var rim_c: Color
		if is_cta:
			fill_c = hex_col.darkened(0.08)
			if not disabled:
				if _down:
					fill_c = fill_c.darkened(0.14)
				elif _hover:
					fill_c = fill_c.lightened(0.14)
			else:
				fill_c = fill_c.darkened(0.45)
			fill_c.a = 0.96 * a_mul
			rim_c = hex_col.lightened(0.55 if (_hover and not disabled) else 0.38)
			rim_c.a = a_mul
		else:
			fill_c = Color(hex_col.r * 0.28, hex_col.g * 0.34, hex_col.b * 0.44, 0.94 * a_mul)
			if not disabled:
				if _down:
					fill_c = fill_c.lightened(0.22)
				elif _hover:
					fill_c = fill_c.lightened(0.12)
			rim_c = hex_col.lightened(0.42 if ((_hover or _down) and not disabled) else 0.28)
			rim_c.a = a_mul

		draw_colored_polygon(poly, fill_c)
		if is_cta:
			# Gradasi bawah hangat/gelap + kilau diagonal metalik untuk CTA utama
			var bot := PackedVector2Array([
				Vector2(pad, my),
				Vector2(w - pad, my),
				Vector2(w - pad - tip, h - pad),
				Vector2(pad + tip, h - pad),
			])
			draw_colored_polygon(bot, Color(0.04, 0.02, 0.08, 0.24 * a_mul))
			var band := PackedVector2Array([
				Vector2(w * 0.16, pad + 1.0),
				Vector2(w * 0.28, pad + 1.0),
				Vector2(w * 0.20, h - pad - 1.0),
				Vector2(w * 0.08, h - pad - 1.0),
			])
			draw_colored_polygon(band, Color(1.0, 1.0, 1.0, (0.24 if _hover else 0.16) * a_mul))
		else:
			var sheen := PackedVector2Array([
				Vector2(pad, my),
				Vector2(pad + tip, pad),
				Vector2(w - pad - tip, pad),
				Vector2(w - pad, my),
			])
			draw_colored_polygon(sheen, Color(rim_c.r, rim_c.g, rim_c.b, (0.24 if _hover else 0.16) * a_mul))
		# Flare garis atas & bawah agar senada dengan CyberBackButton
		draw_line(Vector2(pad + tip + 8.0, pad + 2.0), Vector2(w - pad - tip - 8.0, pad + 2.0), rim_c.lightened(0.25), 2.4 if is_cta else 2.0, true)
		draw_line(Vector2(pad + tip + 14.0, h - pad - 2.0), Vector2(w - pad - tip - 14.0, h - pad - 2.0), Color(rim_c.r, rim_c.g, rim_c.b, 0.70 * a_mul), 1.8, true)
		var loop := poly.duplicate()
		loop.append(poly[0])
		draw_polyline(loop, Color(rim_c.r, rim_c.g, rim_c.b, (0.56 if is_cta else 0.44 if _hover else 0.30) * a_mul), 7.5 if is_cta else 5.5, true)
		draw_polyline(loop, rim_c, 2.6 if is_cta else 2.2, true)
		# Gambar teks tegas + outline gelap DI ATAS poligon heksagon
		var font := get_theme_font("font")
		var ty: float = my + float(font_sz) * 0.36
		var txt_col: Color = Color(0.75, 0.80, 0.88, 0.72) if disabled else Color(1, 1, 1)
		var outline_c := Color(0.02, 0.04, 0.10, 0.96 * a_mul)
		for off in [Vector2(-1.4, 0), Vector2(1.4, 0), Vector2(0, -1.4), Vector2(0, 1.8)]:
			draw_string(font, Vector2(0.0, ty) + off, text, HORIZONTAL_ALIGNMENT_CENTER, w, font_sz, outline_c)
		draw_string(font, Vector2(0.0, ty), text, HORIZONTAL_ALIGNMENT_CENTER, w, font_sz, txt_col)

static func hex_btn(txt: String, col: Color, fs: int = 16, min_sz: Vector2 = Vector2(148, 48)) -> Button:
	return HexButton.new(txt, col, fs, min_sz, false)

# Bingkai media HUD Heksagon / Chamfered-Octagon futuristik untuk foto Skuad & kartu Map
class _HexClipMask extends Control:
	var cut: float = 20.0
	var pad: float = 4.0

	func _init(c: float = 20.0, p: float = 4.0) -> void:
		cut = c
		pad = p
		clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 24.0 or h < 24.0:
			return
		var k: float = minf(cut, minf(w, h) * 0.22)
		var p: float = pad
		var poly := PackedVector2Array([
			Vector2(p + k, p),
			Vector2(w - p - k, p),
			Vector2(w - p, p + k),
			Vector2(w - p, h - p - k),
			Vector2(w - p - k, h - p),
			Vector2(p + k, h - p),
			Vector2(p, h - p - k),
			Vector2(p, p + k),
		])
		draw_colored_polygon(poly, Color(1, 1, 1, 1))

class _HexFrameBorder extends Control:
	var accent: Color = Color(0.18, 0.88, 1.0)
	var cut: float = 20.0
	var pad: float = 4.0
	var border_w: float = 2.6
	var glow_a: float = 0.45

	func _init(ac: Color, c: float = 20.0, p: float = 4.0, bw: float = 2.6, ga: float = 0.45) -> void:
		accent = ac
		cut = c
		pad = p
		border_w = bw
		glow_a = ga
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 24.0 or h < 24.0:
			return
		var k: float = minf(cut, minf(w, h) * 0.22)
		var p: float = pad
		var poly := PackedVector2Array([
			Vector2(p + k, p),
			Vector2(w - p - k, p),
			Vector2(w - p, p + k),
			Vector2(w - p, h - p - k),
			Vector2(w - p - k, h - p),
			Vector2(p + k, h - p),
			Vector2(p, h - p - k),
			Vector2(p, p + k),
		])
		var loop := poly.duplicate()
		loop.append(poly[0])
		# Glow HUD luar
		draw_polyline(loop, Color(accent.r, accent.g, accent.b, glow_a), border_w * 2.8, true)
		# Bingkai neon tajam
		draw_polyline(loop, accent.lightened(0.20), border_w, true)
		# Braket sudut futuristik terang di 4 sudut chamfer
		var hi := accent.lightened(0.48)
		var bl: float = minf(16.0, k * 0.85)
		draw_polyline(PackedVector2Array([Vector2(p, p + k + bl), Vector2(p, p + k), Vector2(p + k, p), Vector2(p + k + bl, p)]), hi, border_w + 0.8, true)
		draw_polyline(PackedVector2Array([Vector2(w - p - k - bl, p), Vector2(w - p - k, p), Vector2(w - p, p + k), Vector2(w - p, p + k + bl)]), hi, border_w + 0.8, true)
		draw_polyline(PackedVector2Array([Vector2(w - p, h - p - k - bl), Vector2(w - p, h - p - k), Vector2(w - p - k, h - p), Vector2(w - p - k - bl, h - p)]), hi, border_w + 0.8, true)
		draw_polyline(PackedVector2Array([Vector2(p + k + bl, h - p), Vector2(p + k, h - p), Vector2(p, h - p - k), Vector2(p, h - p - k - bl)]), hi, border_w + 0.8, true)

class HexMediaFrame extends Control:
	var content: Control = null
	var _border: _HexFrameBorder = null

	func _init(ac: Color = Color(0.18, 0.88, 1.0), cut_px: float = 20.0, border_w: float = 2.6, glow_a: float = 0.45) -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		var mask := _HexClipMask.new(cut_px, 4.0)
		add_child(mask)
		content = Control.new()
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mask.add_child(content)
		_border = _HexFrameBorder.new(ac, cut_px, 4.0, border_w, glow_a)
		add_child(_border)

	func set_frame_color(ac: Color, glow_a: float = 0.50) -> void:
		if _border != null:
			_border.accent = ac
			_border.glow_a = glow_a
			_border.queue_redraw()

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
		sb = neon_box(col.darkened(0.08), 8, col.lightened(0.45), 2, 0.70)
	else:
		sb = neon_box(Color(1, 1, 1, 0.05), 8, Color(0.30, 0.50, 0.75, 0.35), 1)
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
	var tidx: int = UiTheme._team_idx_from_color(col)
	var tpath: String = "res://assets/ui/btn_team_%d.png" % tidx
	if ResourceLoader.exists(tpath):
		var sbt := StyleBoxTexture.new()
		sbt.texture = load(tpath) as Texture2D
		sbt.region_rect = UiTheme.team_btn_region(tidx)
		sbt.content_margin_left = 12.0
		sbt.content_margin_right = 12.0
		sbt.content_margin_top = 4.0
		sbt.content_margin_bottom = 4.0
		sbt.modulate_color = Color(1.18, 1.18, 1.18, 1.0) if selected else Color(0.68, 0.74, 0.84, 0.85)
		var hovt := sbt.duplicate() as StyleBoxTexture
		hovt.modulate_color = Color(1.24, 1.24, 1.24, 1.0)
		b.add_theme_stylebox_override("normal", sbt)
		b.add_theme_stylebox_override("hover", hovt)
		b.add_theme_stylebox_override("pressed", hovt)
	else:
		var rim: Color = Color(1, 1, 1, 0.95) if selected else Color(col.r, col.g, col.b, 0.60).lightened(0.2)
		var sb := neon_box(col.darkened(0.12), 10 if label_txt != "" else 16, rim, 4 if selected else 2, 0.85 if selected else 0.25)
		var hov := sb.duplicate() as StyleBoxFlat
		hov.bg_color = col.lightened(0.10)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", hov)
		b.add_theme_stylebox_override("pressed", hov)
	if label_txt != "":
		b.text = ("★ " + label_txt) if selected else label_txt
		b.add_theme_font_size_override("font_size", 17 if selected else 16)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		b.text = "★" if selected else ""
		b.add_theme_font_size_override("font_size", 24)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	b.add_theme_color_override("font_outline_color", INK)
	b.add_theme_constant_override("outline_size", 7)


# Huruf tebal miring (oblique) untuk judul panel — gaya lobi utama
static func slant(l: Label) -> void:
	var fv := FontVariation.new()
	fv.base_font = l.get_theme_default_font()
	fv.variation_embolden = 0.55
	fv.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(-0.22, 1.0), Vector2.ZERO)
	l.add_theme_font_override("font", fv)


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


# Header sub-menu seragam untuk semua 15 lobi mode:
# [◀ BACK] [ProfileHud] [Logo/Banner Mode expand] [Kontrol/Pill Kanan]
static func sub_header(mode_key: String, title_txt: String, fs: int, right_controls: Array, on_back: Callable) -> Control:
	var wrap := Control.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.custom_minimum_size = Vector2(0, 98)

	# Lapisan 1: Logo / Judul Mode tepat di TENGAH layar (true screen-center) dan lebih besar
	var center_layer := CenterContainer.new()
	center_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(center_layer)

	var logo := UiTheme.make_mode_logo(mode_key, title_txt, fs)
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center_layer.add_child(logo)

	# Lapisan 2: Kontrol kiri (KEMBALI + Profil) & kanan (Pill status/info) sejajar tanpa menggeser logo
	var head := HBoxContainer.new()
	head.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	head.add_theme_constant_override("separation", 12)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(head)

	var back := cyber_back("KEMBALI", Color(0.18, 0.88, 1.0), Vector2(152, 48))
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(on_back)
	head.add_child(back)

	var ph := profile_hud()
	ph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(ph)

	var mid_sp := Control.new()
	mid_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(mid_sp)

	var right_box := HBoxContainer.new()
	right_box.add_theme_constant_override("separation", 8)
	right_box.alignment = BoxContainer.ALIGNMENT_END
	right_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for rc in right_controls:
		if rc is Control:
			(rc as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
			right_box.add_child(rc)
	head.add_child(right_box)

	return wrap

# Tombol KEMBALI futuristik bersudut lancip kiri + ikon panah berpendar + HUD glow (gaya referensi)
class CyberBackButton extends Control:
	signal pressed
	var label_text: String = "KEMBALI"
	var accent: Color = Color(0.18, 0.88, 1.0)
	var _down: bool = false
	var _hover: bool = false

	func _init(txt: String = "KEMBALI", col: Color = Color(0.18, 0.88, 1.0), min_sz: Vector2 = Vector2(154, 48)) -> void:
		label_text = txt
		accent = col
		custom_minimum_size = min_sz
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(func(): _hover = true; queue_redraw())
		mouse_exited.connect(func(): _hover = false; _down = false; queue_redraw())

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mb := ev as InputEventMouseButton
			_down = mb.pressed
			if not _down and Rect2(Vector2.ZERO, size).has_point(mb.position):
				pressed.emit()
			queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 20.0 or h < 16.0:
			return
		var pad: float = 3.0
		var nose: float = 15.0
		var cut_r: float = 10.0
		var mid_y: float = h * 0.5
		# Poligon lancip ke kiri (chevron nose) + sudut chamfered di kanan
		var poly := PackedVector2Array([
			Vector2(pad, mid_y),
			Vector2(pad + nose, pad),
			Vector2(w - pad - cut_r, pad),
			Vector2(w - pad, pad + cut_r),
			Vector2(w - pad, h - pad - cut_r),
			Vector2(w - pad - cut_r, h - pad),
			Vector2(pad + nose, h - pad),
		])
		var bg: Color = Color(0.03, 0.11, 0.28, 0.94)
		if _down:
			bg = Color(0.08, 0.24, 0.50, 0.98)
		elif _hover:
			bg = Color(0.06, 0.18, 0.40, 0.96)
		draw_colored_polygon(poly, bg)

		# Kilau kaca cyber di separuh atas
		var sheen := PackedVector2Array([
			Vector2(pad, mid_y),
			Vector2(pad + nose, pad),
			Vector2(w - pad - cut_r, pad),
			Vector2(w - pad, pad + cut_r),
			Vector2(w - pad, mid_y),
		])
		draw_colored_polygon(sheen, Color(accent.r, accent.g, accent.b, 0.16 if not _hover else 0.26))

		# Garis flare terang di tepi atas & bawah
		draw_line(Vector2(pad + nose + 10.0, pad + 2.0), Vector2(w - pad - cut_r - 10.0, pad + 2.0), accent.lightened(0.35), 2.4, true)
		draw_line(Vector2(pad + nose + 18.0, h - pad - 2.0), Vector2(w - pad - cut_r - 18.0, h - pad - 2.0), Color(accent.r, accent.g, accent.b, 0.72), 2.0, true)

		# HUD glow luar + bingkai neon tajam
		var loop := poly.duplicate()
		loop.append(poly[0])
		draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.34 if not _hover else 0.52), 6.0, true)
		draw_polyline(loop, accent.lightened(0.24) if (_hover or _down) else accent, 2.3, true)

		# Lencana panah kiri berpendar di sisi kiri
		var ic := Vector2(pad + nose + 17.0, mid_y)
		var ir: float = minf(13.5, h * 0.29)
		draw_circle(ic, ir + 2.5, Color(accent.r, accent.g, accent.b, 0.28))
		draw_circle(ic, ir, Color(accent.r * 0.32, accent.g * 0.52, accent.b * 0.76, 0.95))
		draw_arc(ic, ir, 0.0, TAU, 24, accent.lightened(0.35), 2.0, true)
		# Panah putih tajam ke kiri (chevron + batang)
		var a_pts := PackedVector2Array([
			ic + Vector2(2.0, -5.5),
			ic + Vector2(-4.8, 0.0),
			ic + Vector2(2.0, 5.5),
		])
		draw_polyline(a_pts, Color(1, 1, 1), 2.8, true)
		draw_line(ic + Vector2(-3.8, 0.0), ic + Vector2(5.8, 0.0), Color(1, 1, 1), 2.4, true)

		# Teks KEMBALI tegas berwarna putih + shadow tipis
		var font := ThemeDB.fallback_font
		var tx_x: float = ic.x + ir + 8.0
		var tx_w: float = maxf(20.0, w - tx_x - pad - 8.0)
		var fs: int = 16 if h >= 44.0 else 14
		var ty: float = mid_y + float(fs) * 0.36
		draw_string(font, Vector2(tx_x, ty + 1.5), label_text, HORIZONTAL_ALIGNMENT_CENTER, tx_w, fs, Color(0.02, 0.04, 0.10, 0.95))
		draw_string(font, Vector2(tx_x, ty), label_text, HORIZONTAL_ALIGNMENT_CENTER, tx_w, fs, Color(0.97, 0.99, 1.0))

static func cyber_back(txt: String = "KEMBALI", col: Color = Color(0.18, 0.88, 1.0), min_sz: Vector2 = Vector2(154, 48)) -> CyberBackButton:
	return CyberBackButton.new(txt, col, min_sz)

static func header(title: String, sub: String, accent: Color, pills: Array, on_back: Callable) -> Control:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	var back := cyber_back("KEMBALI", accent, Vector2(158, 50))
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
		title_label = UiTheme.label(title_txt, 20, Color(1, 1, 1), 8)
		var fv := FontVariation.new()
		fv.base_font = title_label.get_theme_default_font()
		fv.variation_embolden = 0.55
		fv.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(-0.22, 1.0), Vector2.ZERO)
		title_label.add_theme_font_override("font", fv)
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
		# braket sudut futuristik (tanpa titik/lingkaran pojok)
		var hi := Color(accent.r, accent.g, accent.b, 1.0).lightened(0.45)
		var b_len: float = 22.0
		draw_polyline(PackedVector2Array([Vector2(0, y0 + c + b_len), Vector2(0, y0 + c), Vector2(c, y0), Vector2(c + b_len, y0)]), hi, 3.2, true)
		draw_polyline(PackedVector2Array([Vector2(w - c - b_len, y0), Vector2(w - c, y0), Vector2(w, y0 + c), Vector2(w, y0 + c + b_len)]), hi, 3.2, true)
		draw_polyline(PackedVector2Array([Vector2(w, h - c - b_len), Vector2(w, h - c), Vector2(w - c, h), Vector2(w - c - b_len, h)]), hi, 3.2, true)
		draw_polyline(PackedVector2Array([Vector2(c + b_len, h), Vector2(c, h), Vector2(0, h - c), Vector2(0, h - c - b_len)]), hi, 3.2, true)
		# bingkai tipis dalam
		var ic: float = c - 4.0
		var in_pts := PackedVector2Array([Vector2(ic + 6, y0 + 6), Vector2(w - ic - 6, y0 + 6), Vector2(w - 6, y0 + ic + 6), Vector2(w - 6, h - ic - 6), Vector2(w - ic - 6, h - 6), Vector2(ic + 6, h - 6), Vector2(6, h - ic - 6), Vector2(6, y0 + ic + 6), Vector2(ic + 6, y0 + 6)])
		draw_polyline(in_pts, Color(accent.r, accent.g, accent.b, 0.22), 1.2, true)

static func hud_panel(title_txt: String, accent: Color = NEON, extras: Array = []) -> HudPanel:
	return HudPanel.new(title_txt, accent, extras)


# ------------------------------------------------------------------ HUD profil mini (avatar · nama · level · koin · permata)
class HudIcon extends Control:
	var kind: String = "coin"

	func _init(k: String) -> void:
		kind = k
		custom_minimum_size = Vector2(20, 20)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		if kind == "coin":
			draw_circle(c, 9.0, Color(1.0, 0.78, 0.16))
			draw_arc(c, 9.0, 0.0, TAU, 24, Color(1.0, 0.95, 0.6), 1.6, true)
			draw_arc(c, 4.5, 0.0, TAU, 20, Color(0.75, 0.5, 0.05), 1.6, true)
		else:
			var pts := PackedVector2Array([c + Vector2(0, -9), c + Vector2(8, -2), c + Vector2(0, 9), c + Vector2(-8, -2)])
			draw_colored_polygon(pts, Color(0.30, 0.86, 1.0))
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.85, 0.98, 1.0), 1.5, true)


# Potret pembalap + kart balap dari gambar hasil generator (assets/racing/kart_buddy_*.png & kart_class_*.png)
class KartPortrait extends Control:
	var _tex_rect: TextureRect = null
	var _bob: bool = false
	var _t: float = 0.0
	var _color_idx: int = 0
	var _class_id: String = "speedster"

	const BUDDY_KARTS: Array = [
		preload("res://assets/racing/kart_buddy_0.png"),
		preload("res://assets/racing/kart_buddy_1.png"),
		preload("res://assets/racing/kart_buddy_2.png"),
		preload("res://assets/racing/kart_buddy_3.png"),
	]
	const CLASS_KARTS: Dictionary = {
		"speedster": preload("res://assets/racing/kart_class_speedster.png"),
		"drifter": preload("res://assets/racing/kart_class_drifter.png"),
		"tank": preload("res://assets/racing/kart_class_tank.png"),
	}

	func _init(w: int = 160, h: int = 160, do_bob: bool = true) -> void:
		custom_minimum_size = Vector2(w, h)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bob = do_bob

		var frame := PanelContainer.new()
		frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fsb := StyleBoxFlat.new()   # inline: kelas dalam tidak bisa memanggil static neon_box() milik kelas luar
		fsb.bg_color = Color(0.03, 0.09, 0.22, 0.90)
		fsb.corner_detail = 1
		fsb.set_corner_radius_all(12)
		fsb.border_color = Color(0.18, 0.88, 1.0)
		fsb.set_border_width_all(2)
		fsb.shadow_color = Color(0.18, 0.88, 1.0, 0.45)
		fsb.shadow_size = 12
		fsb.set_content_margin_all(4)
		frame.add_theme_stylebox_override("panel", fsb)
		add_child(frame)

		var clip := PanelContainer.new()
		clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
		clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color(0.02, 0.05, 0.12, 1.0)
		csb.corner_detail = 1
		csb.set_corner_radius_all(10)
		clip.add_theme_stylebox_override("panel", csb)
		frame.add_child(clip)

		_tex_rect = TextureRect.new()
		_tex_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tex_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tex_rect.texture = BUDDY_KARTS[0]
		clip.add_child(_tex_rect)
		set_process(do_bob)

	func set_kart_appearance(color_idx: int, class_id: String = "speedster") -> void:
		_color_idx = clampi(color_idx, 0, BUDDY_KARTS.size() - 1)
		_class_id = class_id
		if _tex_rect != null:
			if CLASS_KARTS.has(class_id) and color_idx == 0:
				_tex_rect.texture = CLASS_KARTS[class_id]
			else:
				_tex_rect.texture = BUDDY_KARTS[_color_idx]

	func _process(delta: float) -> void:
		if not is_visible_in_tree() or not _bob:
			return
		_t += delta
		if _tex_rect != null:
			_tex_rect.position.y = sin(_t * 2.8) * 3.0

class ProfileHud extends PanelContainer:
	var _name_l: Label
	var _lv_l: Label
	var _coin_l: Label
	var _gem_l: Label
	var _vp_l: Label
	var _avatar: TextureRect

	func _init() -> void:
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_STOP
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.03, 0.09, 0.20, 0.92)
		sb.corner_detail = 1
		sb.set_corner_radius_all(12)
		var empty_ph := StyleBoxEmpty.new()
		empty_ph.content_margin_left = 18
		empty_ph.content_margin_right = 18
		empty_ph.content_margin_top = 6
		empty_ph.content_margin_bottom = 6
		add_theme_stylebox_override("panel", empty_ph)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(row)
		_avatar = TextureRect.new()
		_avatar.texture = UiTheme.PORTRAITS[0]
		_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_avatar.custom_minimum_size = Vector2(36, 36)
		_avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(_avatar)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -2)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(v)
		_name_l = UiTheme.label("", 14, Color(1, 1, 1), 4)
		_name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(_name_l)
		_lv_l = UiTheme.label("", 11, Color(1.0, 0.86, 0.26), 3)
		_lv_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(_lv_l)
		row.add_child(HudIcon.new("coin"))
		_coin_l = UiTheme.label("", 13, Color(1, 1, 1), 4)
		row.add_child(_coin_l)
		row.add_child(HudIcon.new("gem"))
		_gem_l = UiTheme.label("", 13, Color(1, 1, 1), 4)
		row.add_child(_gem_l)
		_vp_l = UiTheme.label("", 13, Color(0.62, 0.96, 1.0), 4)
		row.add_child(_vp_l)
		tree_entered.connect(refresh)
		refresh()
		gui_input.connect(_on_gui_input)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 20.0 or h < 16.0:
			return
		var pad: float = 2.5
		var tip: float = 12.0
		var my: float = h * 0.5
		var poly := PackedVector2Array([
			Vector2(pad, my),
			Vector2(pad + tip, pad),
			Vector2(w - pad - tip, pad),
			Vector2(w - pad, my),
			Vector2(w - pad - tip, h - pad),
			Vector2(pad + tip, h - pad),
		])
		draw_colored_polygon(poly, Color(0.03, 0.09, 0.22, 0.92))
		var sheen := PackedVector2Array([
			Vector2(pad, my),
			Vector2(pad + tip, pad),
			Vector2(w - pad - tip, pad),
			Vector2(w - pad, my),
		])
		draw_colored_polygon(sheen, Color(0.18, 0.88, 1.0, 0.12))
		var loop := poly.duplicate()
		loop.append(poly[0])
		draw_polyline(loop, Color(0.18, 0.88, 1.0, 0.30), 5.5, true)
		draw_polyline(loop, Color(0.22, 0.90, 1.0, 0.92), 2.0, true)

	func refresh() -> void:
		if _avatar != null:
			_avatar.texture = AvatarCatalog.load_avatar(PlayerProfile.avatar_id())
		_name_l.text = PlayerProfile.player_name()
		_lv_l.text = "★ LV.%d" % PlayerProfile.level()
		_coin_l.text = PlayerWallet.fmt(PlayerWallet.coins())
		_gem_l.text = PlayerWallet.fmt(PlayerWallet.gems())
		if _vp_l != null and is_inside_tree():
			var rcn: Node = get_node_or_null("/root/RankingClient")
			var vpv: Variant = rcn.get("vp_total") if rcn != null else null
			_vp_l.text = ("VP %s" % PlayerWallet.fmt(int(vpv))) if vpv != null else ""

	func _on_gui_input(ev: InputEvent) -> void:
		var mb := ev as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_edit_name()

	func _edit_name() -> void:
		var dlg := AcceptDialog.new()
		dlg.title = "Nama pemain"
		dlg.ok_button_text = "Simpan"
		var le := LineEdit.new()
		le.text = PlayerProfile.player_name()
		le.max_length = PlayerProfile.MAX_NAME
		le.custom_minimum_size = Vector2(280, 44)
		le.select_all_on_focus = true
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 10)
		dlg.add_child(vb)
		vb.add_child(le)
		var dlg_h: int = 130
		var ga: Node = get_node_or_null("/root/GoogleAuth")
		if ga != null and ga.has_method("plugin_available") and ga.plugin_available():
			dlg_h = 230
			var g_lbl := Label.new()
			g_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			g_lbl.custom_minimum_size = Vector2(280, 0)
			vb.add_child(g_lbl)
			var g_btn := Button.new()
			g_btn.custom_minimum_size = Vector2(280, 44)
			vb.add_child(g_btn)
			var refresh_g := func():
				if ga.is_linked():
					g_lbl.text = "Akun Google tertaut: %s\nVP, item, dan progres musim aman." % String(ga.email_masked)
					g_btn.text = "Keluar dari akun Google"
				else:
					g_lbl.text = "Main sebagai tamu. Masuk dengan Google agar data tidak hilang saat ganti HP."
					g_btn.text = "Masuk dengan Google"
				g_btn.disabled = ga.is_busy()
			refresh_g.call()
			g_btn.pressed.connect(func():
				if ga.is_linked():
					ga.sign_out()
				else:
					ga.sign_in()
				refresh_g.call()
			)
			ga.sign_in_finished.connect(func(_ok: bool, msg: String):
				if is_instance_valid(g_lbl):
					refresh_g.call()
					if msg != "":
						g_lbl.text = msg
			)
		dlg.confirmed.connect(func():
			PlayerProfile.set_player_name(le.text)
			refresh()
		)
		dlg.canceled.connect(func(): dlg.queue_free())
		dlg.confirmed.connect(func(): dlg.queue_free())
		add_child(dlg)
		dlg.popup_centered(Vector2i(340, dlg_h))
		le.grab_focus()

static func profile_hud() -> Control:
	return ProfileHud.new()


# ------------------------------------------------------------------ pembungkus "muat layar"
# Bila isi lobi lebih tinggi/lebar dari ruang yang tersedia, seluruh isi dikecilkan proporsional (minimal 55%)
# sehingga tombol START dan opsi paling bawah SELALU terlihat. Bila muat, skala = 1 (tidak ada efek).
class FitBox extends Control:
	var _child: Control = null
	var _pending: bool = false
	var _frame: int = -1
	var _cnt: int = 0

	func _init(c: Control) -> void:
		_child = c
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
		c.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		resized.connect(_queue)
		c.minimum_size_changed.connect(_queue)

	# LobbyMenu memanggil sync_state() pada objek yang tersimpan di _lobbies (kini FitBox): teruskan ke lobi asli
	func sync_state(state: Dictionary) -> void:
		if _child != null and _child.has_method("sync_state"):
			_child.sync_state(state)

	func _queue() -> void:
		if _pending:
			return
		_pending = true
		call_deferred("_relayout")

	func _relayout() -> void:
		_pending = false
		if _child == null or size.x < 2.0 or size.y < 2.0:
			return
		var f: int = Engine.get_process_frames()
		if f == _frame:
			_cnt += 1
			if _cnt > 4:
				return   # cegah osilasi (label autowrap): maksimal beberapa kali per frame
		else:
			_frame = f
			_cnt = 0
		var need: Vector2 = _child.get_combined_minimum_size()
		var s: float = minf(1.0, minf(size.x / maxf(need.x, 1.0), size.y / maxf(need.y, 1.0)))
		s = maxf(s, 0.55)
		_child.scale = Vector2(s, s)
		_child.position = Vector2.ZERO
		_child.size = Vector2(maxf(size.x / s, need.x), maxf(size.y / s, need.y))

static func fit_box(c: Control) -> Control:
	return FitBox.new(c)
