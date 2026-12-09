extends RefCounted
# ToonStyle.gd — Token warna biru modern + pembuat StyleBox emboss 3D estetik untuk UI "toon" cerah
# (panel biru sapphire emboss bingkai emas, tombol 3D bevel tebal, dropdown & kartu bulat) dipakai seluruh menu & sub-menu.
# Murni static (tanpa kelas dalam) supaya aman dipanggil dari kelas dalam ToonKit.

const GOLD: Color = Color(1.0, 0.82, 0.24)
const GOLD_DK: Color = Color(0.76, 0.46, 0.06)
const PANEL_BLUE: Color = Color(0.11, 0.40, 0.88)
const PANEL_DEEP: Color = Color(0.06, 0.21, 0.60)
const PANEL_LIGHT: Color = Color(0.34, 0.70, 1.00)
const INK_BLUE: Color = Color(0.04, 0.14, 0.44)
const TEXT_SOFT: Color = Color(0.86, 0.95, 1.0)

# Warna tombol 3D per jenis (lebih cerah, modern, dan estetik)
const KIND_COLORS: Dictionary = {
	"gold": Color(1.00, 0.76, 0.14),
	"orange": Color(1.00, 0.54, 0.14),
	"blue": Color(0.16, 0.58, 1.00),
	"red": Color(0.96, 0.24, 0.30),
	"green": Color(0.16, 0.82, 0.44),
	"slate": Color(0.34, 0.48, 0.70),
}

# Warna tombol pilihan pion (indeks sama dengan TeamColors: biru, merah, kuning, hijau)
const TEAM_BTN: Array = [
	Color(0.16, 0.58, 1.00),
	Color(0.96, 0.24, 0.30),
	Color(1.00, 0.76, 0.14),
	Color(0.16, 0.82, 0.44),
]

static func kind_color(kind: String) -> Color:
	return KIND_COLORS.get(kind, KIND_COLORS["blue"]) as Color

static func team_btn_color(idx: int) -> Color:
	return TEAM_BTN[clampi(idx, 0, TEAM_BTN.size() - 1)] as Color

# Teks gelap bila latar terang (kuning/emas), putih bila latar gelap
static func contrast_text(bg: Color) -> Color:
	var lum: float = bg.r * 0.299 + bg.g * 0.587 + bg.b * 0.114
	return Color(0.20, 0.11, 0.02) if lum > 0.62 else Color(1, 1, 1)

static func with_margins(sb: StyleBoxFlat, l: float, t: float, r: float, b: float) -> StyleBoxFlat:
	sb.content_margin_left = l
	sb.content_margin_top = t
	sb.content_margin_right = r
	sb.content_margin_bottom = b
	return sb

# StyleBox panel/kartu emboss modern dengan anti-aliasing halus & bayangan berdimensi
static func sbox(bg: Color, radius: int, border: Color, bw: int, bottom_bw: int = -1, shadow: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.25
	sb.border_color = border
	sb.border_width_left = bw
	sb.border_width_top = bw
	sb.border_width_right = bw
	sb.border_width_bottom = (bw + 2) if bottom_bw < 0 else bottom_bw
	sb.border_blend = true
	if shadow > 0:
		sb.shadow_color = Color(0.01, 0.06, 0.26, 0.48)
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0, 4)
	return sb

# Kartu biru emboss dengan list (bingkai) emas: gaya futuristik utama kartu profil
static func card_box(radius: int = 16, active: bool = false, locked: bool = false) -> StyleBoxFlat:
	var bg: Color = Color(0.17, 0.50, 0.98) if active else (Color(0.05, 0.19, 0.50) if locked else Color(0.09, 0.34, 0.80))
	var rim: Color = GOLD if not locked else Color(0.66, 0.54, 0.26, 0.70)
	return sbox(bg, radius, rim, 3 if active else 2, 6 if active else 5, 5)

# StyleBox tombol 3D emboss: bevel samping/atas halus, bibir bawah tebal, bayangan lembut.
static func btn_box(base: Color, radius: int, pressed: bool, pad_h: float = 16.0) -> StyleBoxFlat:
	var rim: Color = base.darkened(0.46)
	var sb := StyleBoxFlat.new()
	sb.bg_color = base
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.25
	sb.border_color = rim
	sb.border_width_left = 3
	sb.border_width_top = 2
	sb.border_width_right = 3
	sb.border_width_bottom = 3 if pressed else 8
	sb.border_blend = true
	sb.shadow_color = Color(0.01, 0.06, 0.28, 0.44 if not pressed else 0.24)
	sb.shadow_size = 8 if not pressed else 2
	sb.shadow_offset = Vector2(0, 4 if not pressed else 1)
	if pressed:
		return with_margins(sb, pad_h, 11.0, pad_h, 5.0)
	return with_margins(sb, pad_h, 6.0, pad_h, 10.0)

static func style_button(b: Button, base: Color, fs: int, radius: int = 18, text_col: Color = Color(1, 1, 1), outline_col: Color = Color(-1, -1, -1), pad_h: float = 16.0) -> void:
	var ol: Color = outline_col if outline_col.r >= 0.0 else base.darkened(0.55)
	b.add_theme_stylebox_override("normal", btn_box(base, radius, false, pad_h))
	b.add_theme_stylebox_override("hover", btn_box(base.lightened(0.11), radius, false, pad_h))
	b.add_theme_stylebox_override("pressed", btn_box(base.darkened(0.10), radius, true, pad_h))
	b.add_theme_stylebox_override("disabled", btn_box(Color(0.34, 0.48, 0.70), radius, false, pad_h))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_size_override("font_size", fs)
	for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(cn, text_col)
	b.add_theme_color_override("font_disabled_color", Color(0.88, 0.94, 1.0, 0.86))
	b.add_theme_color_override("font_outline_color", ol)
	b.add_theme_constant_override("outline_size", maxi(4, int(fs * 0.34)))
