extends VBoxContainer
# ProfilePage.gd — Halaman Profil & Avatar Pemain bergaya AAA Hexagon HUD Cyber-Esports:
# - Header: tombol KEMBALI cyan ber-chevron, banner trapezoid PROFIL & AVATAR PEMAIN bermahkota dua warna, & pil status Rank/Dompet
# - Kolom Kiri: Bingkai HUD cyan-ke-magenta berisi preview avatar cincin neon, identitas + lencana status,
#   ubah nama (LineEdit + ACAK + SIMPAN), 4 kartu statistik HUD, 4 pelat warna tim bersayap, & CTA emas SELESAI & KEMBALI
# - Kolom Kanan: Bingkai HUD dengan 5 tab kategori heksagonal, info koleksi + 6 chip Bingkai Neon, & grid 5x2 kartu avatar berbintang

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const PlayerProfile = preload("res://scripts/PlayerProfile.gd")
const PlayerWallet = preload("res://scripts/PlayerWallet.gd")
const AvatarCatalog = preload("res://scripts/AvatarCatalog.gd")
const SurvivalLobby = preload("res://modes/survival/SurvivalLobby.gd")

const NEON: Color = Color(0.16, 0.88, 1.0)
const AQUA: Color = Color(0.14, 0.98, 0.92)
const GOLD: Color = Color(1.0, 0.80, 0.16)
const COPPER: Color = Color(0.96, 0.56, 0.14)
const EMERALD: Color = Color(0.14, 0.94, 0.56)
const VIOLET: Color = Color(0.66, 0.28, 1.0)
const MAGENTA: Color = Color(0.88, 0.24, 1.0)

signal back_requested
signal profile_updated
signal settings_requested
signal color_selected(color_idx: int)

var _color_idx: int = 0
var _sel_avatar: String = "av_01"
var _sel_frame: String = "cyan"
var _active_tab: int = 0

var _header_pill: HeaderStatusPill = null
var _avatar_preview: AvatarPreviewRing = null
var _avatar_title_lbl: Label = null
var _avatar_rarity_pill: StatusBadgePill = null
var _unlock_pill: StatusBadgePill = null
var _name_display: Label = null
var _name_input: LineEdit = null
var _save_status: Label = null
var _coins_tile: StatHudTile = null
var _gems_tile: StatHudTile = null
var _wave_tile: StatHudTile = null
var _trophy_tile: StatHudTile = null
var _gallery_hdr_lbl: Label = null
var _tab_meta_lbl: Label = null
var _swatches: Dictionary = {}
var _frame_btns: Dictionary = {}
var _tab_btns: Dictionary = {}
var _avatar_grid: GridContainer = null
var _avatar_tiles: Dictionary = {}
var _google_lbl: Label = null
var _google_btn: GoogleSignInBtn = null
var _google_pill: StatusBadgePill = null
var _online_pill: StatusBadgePill = null
var _filter_opt: OptionButton = null
var _filter_mode: int = 0   # 0 semua, 1 terbuka, 2 terkunci


# =========================================================================
# TOMBOL IKONIK GOOGLE SIGN-IN BESAR (Logo G 4-Warna Resmi Vektor)
# =========================================================================
class GoogleSignInBtn extends Button:
	var _linked: bool = false
	var _busy: bool = false

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		alignment = HORIZONTAL_ALIGNMENT_CENTER
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		set_linked_mode(false, false)

	func _make_sb(bg: Color, border: Color, bw: int, pad_l: int, pad_v: int) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = border
		sb.set_border_width_all(bw)
		sb.set_corner_radius_all(14)
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
		sb.shadow_size = 8
		sb.shadow_offset = Vector2(0, 3)
		sb.content_margin_left = pad_l
		sb.content_margin_right = 18
		sb.content_margin_top = pad_v
		sb.content_margin_bottom = pad_v
		return sb

	func set_linked_mode(linked: bool, busy: bool = false) -> void:
		_linked = linked
		_busy = busy
		disabled = busy
		if linked:
			custom_minimum_size = Vector2(0, 52)
			text = "KELUAR GOOGLE"
			add_theme_font_size_override("font_size", 16)
			add_theme_color_override("font_color", Color(1.0, 0.72, 0.76))
			add_theme_color_override("font_hover_color", Color(1.0, 0.88, 0.90))
			add_theme_color_override("font_pressed_color", Color(1.0, 0.94, 0.95))
			add_theme_color_override("font_disabled_color", Color(0.65, 0.52, 0.55))
			add_theme_constant_override("outline_size", 2)
			add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.04))
			add_theme_stylebox_override("normal", _make_sb(Color(0.18, 0.05, 0.09, 0.92), Color(0.96, 0.34, 0.44, 0.85), 2, 58, 10))
			add_theme_stylebox_override("hover", _make_sb(Color(0.28, 0.08, 0.14, 0.96), Color(1.0, 0.50, 0.58, 0.95), 2, 58, 10))
			add_theme_stylebox_override("pressed", _make_sb(Color(0.36, 0.10, 0.18, 0.98), Color(1.0, 0.72, 0.76, 1.0), 2, 58, 10))
			add_theme_stylebox_override("disabled", _make_sb(Color(0.12, 0.05, 0.08, 0.70), Color(0.50, 0.25, 0.30, 0.50), 2, 58, 10))
		else:
			custom_minimum_size = Vector2(0, 64)
			text = "Menghubungkan..." if busy else "Masuk dengan Google"
			add_theme_font_size_override("font_size", 20)
			add_theme_color_override("font_color", Color(0.12, 0.15, 0.20))
			add_theme_color_override("font_hover_color", Color(0.08, 0.11, 0.16))
			add_theme_color_override("font_pressed_color", Color(0.05, 0.08, 0.12))
			add_theme_color_override("font_disabled_color", Color(0.38, 0.44, 0.52))
			add_theme_constant_override("outline_size", 0)
			add_theme_stylebox_override("normal", _make_sb(Color(0.99, 0.99, 1.0), Color(0.26, 0.52, 0.96, 0.88), 2, 72, 14))
			add_theme_stylebox_override("hover", _make_sb(Color(0.93, 0.96, 1.0), Color(0.16, 0.88, 1.0, 0.98), 3, 72, 14))
			add_theme_stylebox_override("pressed", _make_sb(Color(0.86, 0.91, 0.98), Color(1.0, 0.80, 0.16, 1.0), 3, 72, 14))
			add_theme_stylebox_override("disabled", _make_sb(Color(0.84, 0.87, 0.92, 0.92), Color(0.48, 0.56, 0.68, 0.65), 2, 72, 14))
		queue_redraw()

	func _draw() -> void:
		var h: float = size.y
		if h <= 4.0:
			return
		var cy: float = h * 0.5
		var cx: float = 30.0 if _linked else 36.0
		var r: float = 10.5 if _linked else 14.5
		var w: float = 4.0 if _linked else 5.2

		# Lingkaran dasar putih lembut saat mode linked agar logo G tetap kontras di tombol gelap
		if _linked:
			draw_circle(Vector2(cx, cy), r + 4.0, Color(0.98, 0.99, 1.0, 0.96))
		else:
			draw_circle(Vector2(cx, cy), r + 5.0, Color(0.94, 0.96, 0.99, 1.0))

		# Logo ikonik Google "G" 4 warna resmi: Merah, Kuning, Hijau, Biru
		var col_red := Color(0.918, 0.263, 0.208)    # #EA4335
		var col_yellow := Color(0.984, 0.737, 0.020) # #FBBC05
		var col_green := Color(0.204, 0.659, 0.325)  # #34A853
		var col_blue := Color(0.259, 0.522, 0.957)   # #4285F4

		draw_arc(Vector2(cx, cy), r, deg_to_rad(-146.0), deg_to_rad(-36.0), 20, col_red, w, true)
		draw_arc(Vector2(cx, cy), r, deg_to_rad(142.0), deg_to_rad(216.0), 16, col_yellow, w, true)
		draw_arc(Vector2(cx, cy), r, deg_to_rad(36.0), deg_to_rad(146.0), 20, col_green, w, true)
		draw_arc(Vector2(cx, cy), r, deg_to_rad(-8.0), deg_to_rad(42.0), 16, col_blue, w, true)
		# Palang horizontal biru khas huruf G Google
		draw_rect(Rect2(cx - 0.5, cy - w * 0.46, r + w * 0.48, w * 0.92), col_blue, true)


# =========================================================================
# HELPER VEKTOR LOKAL (Aman diakses dari semua inner class tanpa class_name)
# =========================================================================
class Gfx:
	static func chamfer_poly(w: float, h: float, cut: float, inset: float = 2.0, top_pad: float = 0.0) -> PackedVector2Array:
		var c: float = minf(cut, minf(w, h) * 0.36)
		var l: float = inset
		var r: float = w - inset
		var t: float = inset + top_pad
		var b: float = h - inset
		return PackedVector2Array([
			Vector2(l + c, t),
			Vector2(r - c, t),
			Vector2(r, t + c),
			Vector2(r, b - c),
			Vector2(r - c, b),
			Vector2(l + c, b),
			Vector2(l, b - c),
			Vector2(l, t + c),
		])

	static func hex_poly(center: Vector2, r: float, rot_deg: float = -30.0) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in range(6):
			var a: float = deg_to_rad(60.0 * float(i) + rot_deg)
			pts.append(center + Vector2(cos(a), sin(a)) * r)
		return pts

	static func draw_star5(canvas: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array()
		var r_in: float = r * 0.44
		for i in range(10):
			var ang: float = -PI * 0.5 + float(i) * (PI / 5.0)
			var rad: float = r if (i % 2 == 0) else r_in
			pts.append(center + Vector2(cos(ang), sin(ang)) * rad)
		canvas.draw_colored_polygon(pts, col)

	static func draw_crown(canvas: CanvasItem, center: Vector2, r: float, fill_col: Color, hi_col: Color) -> void:
		var hw: float = r * 1.12
		var top_y: float = center.y - r * 0.76
		var mid_y: float = center.y + r * 0.04
		var bot_y: float = center.y + r * 0.64
		var body := PackedVector2Array([
			Vector2(center.x - hw * 0.78, bot_y),
			Vector2(center.x - hw, top_y + r * 0.28),
			Vector2(center.x - hw * 0.40, mid_y),
			Vector2(center.x, top_y),
			Vector2(center.x + hw * 0.40, mid_y),
			Vector2(center.x + hw, top_y + r * 0.28),
			Vector2(center.x + hw * 0.78, bot_y),
		])
		canvas.draw_colored_polygon(body, fill_col)
		var facet := PackedVector2Array([
			Vector2(center.x, top_y),
			Vector2(center.x + hw * 0.40, mid_y),
			Vector2(center.x, bot_y),
			Vector2(center.x - hw * 0.40, mid_y),
		])
		canvas.draw_colored_polygon(facet, Color(hi_col.r, hi_col.g, hi_col.b, 0.48))
		canvas.draw_line(
			Vector2(center.x - hw * 0.76, bot_y + r * 0.16),
			Vector2(center.x + hw * 0.76, bot_y + r * 0.16),
			hi_col,
			maxf(1.4, r * 0.16),
			true
		)

	static func draw_trophy(canvas: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		var cup := PackedVector2Array([
			Vector2(center.x - r * 0.60, center.y - r * 0.62),
			Vector2(center.x + r * 0.60, center.y - r * 0.62),
			Vector2(center.x + r * 0.38, center.y + r * 0.12),
			Vector2(center.x - r * 0.38, center.y + r * 0.12),
		])
		canvas.draw_colored_polygon(cup, col)
		canvas.draw_arc(Vector2(center.x - r * 0.56, center.y - r * 0.30), r * 0.24, PI * 0.5, PI * 1.5, 10, col, 1.8, true)
		canvas.draw_arc(Vector2(center.x + r * 0.56, center.y - r * 0.30), r * 0.24, -PI * 0.5, PI * 0.5, 10, col, 1.8, true)
		canvas.draw_line(Vector2(center.x, center.y + r * 0.10), Vector2(center.x, center.y + r * 0.50), col, 2.2, true)
		canvas.draw_line(Vector2(center.x - r * 0.42, center.y + r * 0.56), Vector2(center.x + r * 0.42, center.y + r * 0.56), col.lightened(0.28), 2.4, true)

	static func draw_gem(canvas: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array([
			center + Vector2(-r * 0.52, -r * 0.78),
			center + Vector2(r * 0.52, -r * 0.78),
			center + Vector2(r * 0.92, -r * 0.18),
			center + Vector2(0.0, r * 0.92),
			center + Vector2(-r * 0.92, -r * 0.18),
		])
		canvas.draw_colored_polygon(pts, col)
		var hi := PackedVector2Array([
			center + Vector2(-r * 0.52, -r * 0.78),
			center + Vector2(r * 0.52, -r * 0.78),
			center + Vector2(0.0, -r * 0.18),
		])
		canvas.draw_colored_polygon(hi, Color(1.0, 1.0, 1.0, 0.42))
		var loop := pts.duplicate()
		loop.append(pts[0])
		canvas.draw_polyline(loop, col.lightened(0.32), 1.5, true)

	static func draw_check(canvas: CanvasItem, center: Vector2, r: float, col: Color, width: float = 2.4) -> void:
		var p1: Vector2 = center + Vector2(-r * 0.66, r * 0.04)
		var p2: Vector2 = center + Vector2(-r * 0.14, r * 0.56)
		var p3: Vector2 = center + Vector2(r * 0.72, -r * 0.52)
		canvas.draw_line(p1, p2, col, width, true)
		canvas.draw_line(p2, p3, col, width, true)

	static func draw_lock(canvas: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		var bw: float = r * 1.14
		var bh: float = r * 0.88
		var body_rect := Rect2(Vector2(center.x - bw * 0.5, center.y - r * 0.06), Vector2(bw, bh))
		canvas.draw_arc(Vector2(center.x, center.y - r * 0.12), r * 0.38, PI, TAU, 14, col, 2.0, true)
		canvas.draw_rect(body_rect, Color(col.r, col.g, col.b, 0.28), true)
		canvas.draw_rect(body_rect, col, false, 1.8)
		canvas.draw_circle(Vector2(center.x, center.y + r * 0.36), maxf(1.4, r * 0.15), col)

	static func draw_dice(canvas: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		var s: float = r * 1.48
		var rect := Rect2(center - Vector2(s * 0.5, s * 0.5), Vector2(s, s))
		canvas.draw_rect(rect, Color(col.r, col.g, col.b, 0.24), true)
		canvas.draw_rect(rect, col, false, 1.7)
		var off: float = s * 0.24
		var dr: float = maxf(1.3, r * 0.14)
		canvas.draw_circle(center, dr, col)
		canvas.draw_circle(center + Vector2(-off, -off), dr, col)
		canvas.draw_circle(center + Vector2(off, -off), dr, col)
		canvas.draw_circle(center + Vector2(-off, off), dr, col)
		canvas.draw_circle(center + Vector2(off, off), dr, col)

	static func draw_shield(canvas: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array([
			center + Vector2(0.0, -r * 0.88),
			center + Vector2(r * 0.78, -r * 0.52),
			center + Vector2(r * 0.66, r * 0.22),
			center + Vector2(0.0, r * 0.90),
			center + Vector2(-r * 0.66, r * 0.22),
			center + Vector2(-r * 0.78, -r * 0.52),
		])
		canvas.draw_colored_polygon(pts, Color(col.r, col.g, col.b, 0.32))
		var loop := pts.duplicate()
		loop.append(pts[0])
		canvas.draw_polyline(loop, col, 1.6, true)
		draw_check(canvas, center + Vector2(0.0, r * 0.04), r * 0.46, Color(0.98, 0.99, 1.0), 1.8)

	static func draw_wings(canvas: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		var hi: Color = col.lightened(0.36)
		var lw := PackedVector2Array([
			center + Vector2(-r * 0.18, r * 0.12),
			center + Vector2(-r * 1.18, -r * 0.52),
			center + Vector2(-r * 0.94, r * 0.04),
			center + Vector2(-r * 0.58, r * 0.42),
		])
		var rw := PackedVector2Array([
			center + Vector2(r * 0.18, r * 0.12),
			center + Vector2(r * 1.18, -r * 0.52),
			center + Vector2(r * 0.94, r * 0.04),
			center + Vector2(r * 0.58, r * 0.42),
		])
		canvas.draw_colored_polygon(lw, col)
		canvas.draw_colored_polygon(rw, col)
		var gem := PackedVector2Array([
			center + Vector2(0.0, -r * 0.48),
			center + Vector2(r * 0.32, r * 0.08),
			center + Vector2(0.0, r * 0.56),
			center + Vector2(-r * 0.32, r * 0.08),
		])
		canvas.draw_colored_polygon(gem, hi)

	static func draw_pencil(canvas: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		var p1: Vector2 = center + Vector2(-r * 0.62, r * 0.62)
		var p2: Vector2 = center + Vector2(r * 0.58, -r * 0.58)
		canvas.draw_line(p1, p2, col, 2.2, true)
		var tip := PackedVector2Array([
			p1 + Vector2(-r * 0.14, r * 0.14),
			p1 + Vector2(r * 0.24, -r * 0.02),
			p1 + Vector2(r * 0.02, -r * 0.24),
		])
		canvas.draw_colored_polygon(tip, col.lightened(0.25))

	static func draw_double_chevron(canvas: CanvasItem, center: Vector2, r: float, dir: float, col: Color) -> void:
		var offs: Array = [-r * 0.30, r * 0.26]
		for ox in offs:
			var cx: float = center.x + float(ox)
			canvas.draw_line(Vector2(cx - dir * r * 0.28, center.y - r * 0.54), Vector2(cx + dir * r * 0.26, center.y), col, 2.5, true)
			canvas.draw_line(Vector2(cx + dir * r * 0.26, center.y), Vector2(cx - dir * r * 0.28, center.y + r * 0.54), col, 2.5, true)

	static func draw_wave_bolt(canvas: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array([
			center + Vector2(r * 0.14, -r * 0.84),
			center + Vector2(-r * 0.56, r * 0.08),
			center + Vector2(-r * 0.02, r * 0.08),
			center + Vector2(-r * 0.20, r * 0.86),
			center + Vector2(r * 0.58, -r * 0.10),
			center + Vector2(r * 0.04, -r * 0.10),
		])
		canvas.draw_colored_polygon(pts, col)


# =========================================================================
# IKON VEKTOR RINGAN
# =========================================================================
class VectorIcon extends Control:
	var kind: String = "star"
	var accent: Color = Color(1.0, 1.0, 1.0)
	var accent_hi: Color = Color(1.0, 0.96, 0.72)

	func _init(icon_kind: String, col: Color, sz: Vector2 = Vector2(20, 20), hi: Color = Color(1.0, 0.96, 0.72)) -> void:
		kind = icon_kind
		accent = col
		accent_hi = hi
		custom_minimum_size = sz
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_accent(col: Color) -> void:
		accent = col
		queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.44
		if kind == "back":
			draw_circle(c, r * 0.98, Color(accent.r, accent.g, accent.b, 0.22))
			draw_arc(c, r * 0.98, 0.0, TAU, 22, Color(accent.r, accent.g, accent.b, 0.86), 1.6, true)
			Gfx.draw_double_chevron(self, c, r * 0.62, -1.0, Color(0.96, 0.99, 1.0))
		elif kind == "chevron_r":
			Gfx.draw_double_chevron(self, c, r * 0.72, 1.0, accent)
		elif kind == "crown":
			Gfx.draw_crown(self, c, r, accent, accent_hi)
		elif kind == "trophy":
			Gfx.draw_trophy(self, c, r, accent)
		elif kind == "gem":
			Gfx.draw_gem(self, c, r, accent)
		elif kind == "check":
			Gfx.draw_check(self, c, r, accent, 2.5)
		elif kind == "lock":
			Gfx.draw_lock(self, c, r, accent)
		elif kind == "dice":
			Gfx.draw_dice(self, c, r, accent)
		elif kind == "shield":
			Gfx.draw_shield(self, c, r, accent)
		elif kind == "pencil":
			Gfx.draw_pencil(self, c, r, accent)
		elif kind == "wings":
			Gfx.draw_wings(self, c, r * 0.96, accent)
		elif kind == "gear":
			for gi in range(8):
				var ga: float = TAU * float(gi) / 8.0
				draw_line(c + Vector2(cos(ga), sin(ga)) * r * 0.78, c + Vector2(cos(ga), sin(ga)) * r * 1.18, accent, 2.6, true)
			draw_arc(c, r * 0.78, 0.0, TAU, 24, accent, 2.6, true)
			draw_circle(c, r * 0.30, accent)
		elif kind == "wave":
			Gfx.draw_wave_bolt(self, c, r, accent)
		elif kind == "dot":
			draw_circle(c, r * 0.84, Color(accent.r, accent.g, accent.b, 0.28))
			draw_circle(c, r * 0.50, accent)
		elif kind == "hexcoin":
			var hex := Gfx.hex_poly(c, r * 0.96, -30.0)
			var loop := hex.duplicate()
			loop.append(hex[0])
			draw_colored_polygon(hex, Color(accent.r, accent.g, accent.b, 0.24))
			draw_polyline(loop, accent, 1.6, true)
			Gfx.draw_star5(self, c, r * 0.48, accent_hi)
		else:
			Gfx.draw_star5(self, c, r, accent)


# =========================================================================
# TOMBOL AKSI CYBER CHAMFERED (Cyan / Violet / Emerald / Gold CTA)
# =========================================================================
class CyberActionBtn extends Button:
	var accent: Color = NEON
	var left_icon: String = ""
	var right_icon: String = ""
	var label_text: String = ""
	var font_sz: int = 14
	var is_gold_cta: bool = false
	var _lbl: Label = null

	func _init(
		txt: String,
		col: Color,
		l_ico: String = "",
		sz: Vector2 = Vector2(130, 44),
		fsize: int = 14,
		gold_cta: bool = false,
		r_ico: String = ""
	) -> void:
		label_text = txt
		accent = col
		left_icon = l_ico
		right_icon = r_ico
		font_sz = fsize
		is_gold_cta = gold_cta
		custom_minimum_size = sz
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		text = ""

		var emp := StyleBoxEmpty.new()
		add_theme_stylebox_override("normal", emp)
		add_theme_stylebox_override("hover", emp)
		add_theme_stylebox_override("pressed", emp)
		add_theme_stylebox_override("disabled", emp)
		add_theme_stylebox_override("focus", emp)

		var hb := HBoxContainer.new()
		hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 7)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(hb)

		var text_col: Color = Color(0.08, 0.05, 0.02) if is_gold_cta else Color(0.98, 0.99, 1.0)
		var out_sz: int = 0 if is_gold_cta else 4

		if left_icon != "":
			var ic_col: Color = text_col if is_gold_cta else (accent.lightened(0.45) if left_icon == "back" else Color(0.98, 0.99, 1.0))
			var ic_sz: Vector2 = Vector2(22, 22) if left_icon == "back" else Vector2(17, 17)
			hb.add_child(VectorIcon.new(left_icon, ic_col, ic_sz))

		_lbl = UiTheme.label(label_text, font_sz, text_col, out_sz)
		LobbyKit.slant(_lbl)
		_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(_lbl)

		if right_icon != "":
			hb.add_child(VectorIcon.new(right_icon, text_col, Vector2(18, 18)))

		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 10.0 or h < 10.0:
			return
		var hov: bool = is_hovered() and not disabled
		var prs: bool = button_pressed and not disabled
		var cut: float = minf(13.0, h * 0.30)
		var poly := Gfx.chamfer_poly(w, h, cut, 2.0, 0.0)
		var loop := poly.duplicate()
		loop.append(poly[0])

		if is_gold_cta:
			draw_polyline(loop, Color(GOLD.r, GOLD.g, GOLD.b, 0.42 if hov else 0.28), 8.0 if hov else 6.0, true)
			var base_gold := Color(0.96, 0.68, 0.10, 0.98)
			var fill_col := base_gold.lightened(0.14 if prs else (0.08 if hov else 0.0))
			draw_colored_polygon(poly, fill_col)
			var top_hi := PackedVector2Array([
				Vector2(2.0 + cut, 3.0),
				Vector2(w - 2.0 - cut, 3.0),
				Vector2(w - 4.0, h * 0.48),
				Vector2(4.0, h * 0.48),
			])
			draw_colored_polygon(top_hi, Color(1.0, 0.94, 0.56, 0.42 if hov else 0.32))
			# Aksen strip diagonal tech di kiri & kanan CTA emas
			for i in range(3):
				var ox: float = 16.0 + float(i) * 8.0
				draw_line(Vector2(ox, h - 8.0), Vector2(ox + 6.0, 8.0), Color(0.28, 0.16, 0.02, 0.22), 2.2, true)
				draw_line(Vector2(w - ox, h - 8.0), Vector2(w - ox - 6.0, 8.0), Color(0.28, 0.16, 0.02, 0.22), 2.2, true)
			draw_polyline(loop, Color(1.0, 0.94, 0.58), 2.4, true)
		else:
			var base_bg := Color(accent.r * 0.24 + 0.04, accent.g * 0.28 + 0.06, accent.b * 0.36 + 0.10, 0.95)
			var bg: Color = base_bg.lightened(0.16 if prs else (0.10 if hov else 0.0))
			var bd: Color = accent.lightened(0.24 if hov else 0.08)
			draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.38 if hov else 0.22), 7.0 if hov else 5.0, true)
			draw_colored_polygon(poly, bg)
			var sheen := PackedVector2Array([
				Vector2(2.0 + cut, 3.0),
				Vector2(w - 2.0 - cut, 3.0),
				Vector2(w - 4.0, h * 0.44),
				Vector2(4.0, h * 0.44),
			])
			draw_colored_polygon(sheen, Color(1.0, 1.0, 1.0, 0.12 if hov else 0.08))
			draw_polyline(loop, bd, 2.2, true)


# =========================================================================
# BANNER HEADER TENGAH: PROFIL & AVATAR PEMAIN
# =========================================================================
class CyberHeaderBanner extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(400, 60)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

		var vb := VBoxContainer.new()
		vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 1)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(vb)

		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(row)

		var l_a := UiTheme.label("PROFIL & AVATAR", 24, Color(0.96, 0.99, 1.0), 6)
		LobbyKit.slant(l_a)
		l_a.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(l_a)

		var l_b := UiTheme.label("PEMAIN", 24, GOLD, 6)
		LobbyKit.slant(l_b)
		l_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(l_b)

		var sub := UiTheme.label("CUSTOMIZE YOUR IDENTITY", 11, Color(0.84, 0.94, 1.0), 3)
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(sub)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 140.0 or h < 34.0:
			return
		var cx: float = w * 0.5
		var half_top: float = minf(w * 0.48, 290.0)
		var half_bot: float = half_top - 32.0
		var wing := PackedVector2Array([
			Vector2(cx - half_top, 3.0),
			Vector2(cx + half_top, 3.0),
			Vector2(cx + half_bot, h - 3.0),
			Vector2(cx - half_bot, h - 3.0),
		])
		draw_colored_polygon(wing, Color(0.03, 0.08, 0.22, 0.88))
		var top_glaze := PackedVector2Array([
			Vector2(cx - half_top + 6.0, 4.0),
			Vector2(cx + half_top - 6.0, 4.0),
			Vector2(cx + half_top - 16.0, h * 0.46),
			Vector2(cx - half_top + 16.0, h * 0.46),
		])
		draw_colored_polygon(top_glaze, Color(0.10, 0.44, 0.88, 0.22))

		var loop := wing.duplicate()
		loop.append(wing[0])
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.22), 7.0, true)
		# Sisi kiri cyan, sisi kanan emas
		draw_line(wing[0], Vector2(cx, 3.0), Color(NEON.r, NEON.g, NEON.b, 0.95), 2.2, true)
		draw_line(Vector2(cx, 3.0), wing[1], Color(GOLD.r, GOLD.g, GOLD.b, 0.95), 2.2, true)
		draw_line(wing[0], wing[3], Color(NEON.r, NEON.g, NEON.b, 0.90), 2.2, true)
		draw_line(wing[1], wing[2], Color(GOLD.r, GOLD.g, GOLD.b, 0.90), 2.2, true)
		draw_line(wing[3], Vector2(cx, h - 3.0), Color(NEON.r, NEON.g, NEON.b, 0.82), 2.0, true)
		draw_line(Vector2(cx, h - 3.0), wing[2], Color(GOLD.r, GOLD.g, GOLD.b, 0.82), 2.0, true)

		# Sayap diagonal cyber kiri (cyan) & kanan (emas)
		for i in range(2):
			var off: float = float(i) * 11.0
			draw_line(Vector2(cx - half_top - 12.0 - off, 9.0), Vector2(cx - half_bot - 6.0 - off, h - 7.0), Color(NEON.r, NEON.g, NEON.b, 0.86 - float(i) * 0.28), 3.0 - float(i) * 0.8, true)
			draw_line(Vector2(cx + half_top + 12.0 + off, 9.0), Vector2(cx + half_bot + 6.0 + off, h - 7.0), Color(GOLD.r, GOLD.g, GOLD.b, 0.86 - float(i) * 0.28), 3.0 - float(i) * 0.8, true)

		# Garis tipis di sisi subtitle
		var sy: float = h - 14.0
		draw_line(Vector2(cx - half_bot + 26.0, sy), Vector2(cx - 94.0, sy), Color(NEON.r, NEON.g, NEON.b, 0.50), 1.4, true)
		draw_line(Vector2(cx + 94.0, sy), Vector2(cx + half_bot - 26.0, sy), Color(GOLD.r, GOLD.g, GOLD.b, 0.50), 1.4, true)


# =========================================================================
# PIL STATUS KANAN HEADER (RANK/LEVEL + KOIN)
# =========================================================================
class HeaderStatusPill extends PanelContainer:
	var _rank_lbl: Label = null
	var _coin_lbl: Label = null

	func _init() -> void:
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 12
		emp.content_margin_right = 12
		emp.content_margin_top = 7
		emp.content_margin_bottom = 7
		add_theme_stylebox_override("panel", emp)

		var hb := HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 10)
		add_child(hb)

		var c1 := HBoxContainer.new()
		c1.alignment = BoxContainer.ALIGNMENT_CENTER
		c1.add_theme_constant_override("separation", 5)
		hb.add_child(c1)
		c1.add_child(VectorIcon.new("gem", MAGENTA.lightened(0.18), Vector2(16, 16)))
		_rank_lbl = UiTheme.label("LV.1 · ROOKIE", 12, Color(0.95, 0.98, 1.0), 3)
		c1.add_child(_rank_lbl)

		var sep := ColorRect.new()
		sep.custom_minimum_size = Vector2(1.5, 18)
		sep.color = Color(NEON.r, NEON.g, NEON.b, 0.45)
		hb.add_child(sep)

		var c2 := HBoxContainer.new()
		c2.alignment = BoxContainer.ALIGNMENT_CENTER
		c2.add_theme_constant_override("separation", 5)
		hb.add_child(c2)
		c2.add_child(VectorIcon.new("hexcoin", GOLD, Vector2(17, 17)))
		_coin_lbl = UiTheme.label("0", 13, Color(1.0, 0.93, 0.65), 3)
		c2.add_child(_coin_lbl)

	func set_data(rank_txt: String, coin_txt: String) -> void:
		if _rank_lbl != null:
			_rank_lbl.text = rank_txt
		if _coin_lbl != null:
			_coin_lbl.text = coin_txt

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 12.0 or h < 12.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 10.0, 1.5, 0.0)
		var loop := poly.duplicate()
		loop.append(poly[0])
		draw_colored_polygon(poly, Color(0.05, 0.08, 0.22, 0.92))
		draw_polyline(loop, Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.24), 5.0, true)
		draw_line(poly[0], poly[1], NEON, 1.8, true)
		draw_line(poly[1], poly[2], NEON.lerp(MAGENTA, 0.4), 1.8, true)
		draw_line(poly[2], poly[3], MAGENTA, 1.8, true)
		draw_line(poly[3], poly[4], MAGENTA, 1.8, true)
		draw_line(poly[4], poly[5], GOLD.lerp(MAGENTA, 0.4), 1.8, true)
		draw_line(poly[5], poly[6], NEON, 1.8, true)
		draw_line(poly[6], poly[7], NEON, 1.8, true)
		draw_line(poly[7], poly[0], NEON, 1.8, true)


# =========================================================================
# BINGKAI HUD CYBER-GLASS CYAN-KE-MAGENTA + ARMOR SUDUT EMAS
# =========================================================================
class GearBtn extends Button:
	func _init() -> void:
		custom_minimum_size = Vector2(46, 46)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var emp := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, emp)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 12.0 or h < 12.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 10.0, 1.5, 0.0)
		var loop := poly.duplicate()
		loop.append(poly[0])
		draw_colored_polygon(poly, Color(0.10, 0.20, 0.44, 0.96) if is_pressed() else Color(0.05, 0.08, 0.22, 0.92))
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.25), 5.0, true)
		draw_polyline(loop, NEON, 1.8, true)
		var c: Vector2 = size * 0.5
		var r: float = minf(w, h) * 0.26
		var col: Color = NEON.lightened(0.3)
		for gi in range(8):
			var ga: float = TAU * float(gi) / 8.0
			draw_line(c + Vector2(cos(ga), sin(ga)) * r * 1.0, c + Vector2(cos(ga), sin(ga)) * r * 1.5, col, 3.0, true)
		draw_arc(c, r, 0.0, TAU, 24, col, 3.0, true)
		draw_circle(c, r * 0.36, col)


class HudFrame extends PanelContainer:
	func _init(pad_x: int = 14, pad_y: int = 12) -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = pad_x
		emp.content_margin_right = pad_x
		emp.content_margin_top = pad_y
		emp.content_margin_bottom = pad_y
		add_theme_stylebox_override("panel", emp)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 30.0 or h < 30.0:
			return
		var cut: float = 16.0
		var poly := Gfx.chamfer_poly(w, h, cut, 2.5, 0.0)
		var loop := poly.duplicate()
		loop.append(poly[0])

		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.16), 9.0, true)
		draw_colored_polygon(poly, Color(0.03, 0.07, 0.16, 0.94))

		# Pendar atas tipis
		var top_glaze := PackedVector2Array([
			Vector2(2.5 + cut, 3.0),
			Vector2(w - 2.5 - cut, 3.0),
			Vector2(w - 6.0, minf(56.0, h * 0.14)),
			Vector2(6.0, minf(56.0, h * 0.14)),
		])
		draw_colored_polygon(top_glaze, Color(0.10, 0.42, 0.86, 0.12))

		# Bingkai gradasi cyan -> magenta
		var seg_cols: Array = [
			NEON,
			NEON.lerp(AQUA, 0.3),
			NEON.lerp(MAGENTA, 0.55),
			MAGENTA,
			MAGENTA.lerp(NEON, 0.55),
			NEON,
			NEON.lerp(AQUA, 0.4),
			NEON,
		]
		for i in range(8):
			var p_a: Vector2 = poly[i]
			var p_b: Vector2 = poly[(i + 1) % 8]
			var c: Color = seg_cols[i]
			draw_line(p_a, p_b, Color(c.r, c.g, c.b, 0.92), 2.3, true)

		# Armor sudut emas di 4 pojok
		var arm: float = 18.0
		var gold_col := Color(GOLD.r, GOLD.g, GOLD.b, 0.92)
		# Kiri atas
		draw_line(Vector2(2.5 + cut, 2.5), Vector2(2.5 + cut + arm, 2.5), gold_col, 3.0, true)
		draw_line(Vector2(2.5, 2.5 + cut), Vector2(2.5, 2.5 + cut + arm), gold_col, 3.0, true)
		# Kanan atas
		draw_line(Vector2(w - 2.5 - cut, 2.5), Vector2(w - 2.5 - cut - arm, 2.5), gold_col, 3.0, true)
		draw_line(Vector2(w - 2.5, 2.5 + cut), Vector2(w - 2.5, 2.5 + cut + arm), gold_col, 3.0, true)
		# Kiri bawah
		draw_line(Vector2(2.5 + cut, h - 2.5), Vector2(2.5 + cut + arm, h - 2.5), gold_col, 3.0, true)
		draw_line(Vector2(2.5, h - 2.5 - cut), Vector2(2.5, h - 2.5 - cut - arm), gold_col, 3.0, true)
		# Kanan bawah
		draw_line(Vector2(w - 2.5 - cut, h - 2.5), Vector2(w - 2.5 - cut - arm, h - 2.5), gold_col, 3.0, true)
		draw_line(Vector2(w - 2.5, h - 2.5 - cut), Vector2(w - 2.5, h - 2.5 - cut - arm), gold_col, 3.0, true)

		# Vent diagonal kanan bawah
		for i in range(4):
			var vx: float = w - 26.0 - float(i) * 9.0
			draw_line(Vector2(vx, h - 6.0), Vector2(vx + 5.0, h - 12.0), Color(NEON.r, NEON.g, NEON.b, 0.55), 1.8, true)


# =========================================================================
# PREVIEW AVATAR BESAR DENGAN CINCIN RADAR NEON
# =========================================================================
class AvatarPreviewRing extends Control:
	var frame_col: Color = NEON
	var _clip_panel: PanelContainer = null
	var _tex: TextureRect = null

	func _init() -> void:
		custom_minimum_size = Vector2(114, 114)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

		_clip_panel = PanelContainer.new()
		_clip_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_clip_panel.offset_left = 10
		_clip_panel.offset_top = 10
		_clip_panel.offset_right = -10
		_clip_panel.offset_bottom = -10
		_clip_panel.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		_clip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.11, 0.24, 1.0)
		sb.set_corner_radius_all(48)
		_clip_panel.add_theme_stylebox_override("panel", sb)
		add_child(_clip_panel)

		_tex = TextureRect.new()
		_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_clip_panel.add_child(_tex)

	func set_avatar(tex: Texture2D, col: Color) -> void:
		frame_col = col
		if _tex != null:
			_tex.texture = tex
		queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.5 - 4.0
		# Glow berlapis
		draw_arc(c, r - 3.0, 0.0, TAU, 48, Color(frame_col.r, frame_col.g, frame_col.b, 0.22), 10.0, true)
		draw_arc(c, r - 4.0, 0.0, TAU, 48, frame_col, 3.2, true)
		draw_arc(c, r - 7.5, 0.0, TAU, 44, Color(1.0, 1.0, 1.0, 0.55), 1.3, true)
		# Busur HUD luar terputus
		for k in range(4):
			var base_a: float = float(k) * PI * 0.5 - 0.36
			draw_arc(c, r + 1.5, base_a, base_a + 0.72, 12, Color(frame_col.r, frame_col.g, frame_col.b, 0.78), 2.0, true)
		# Aksen titik emas atas & bawah
		draw_circle(Vector2(c.x, c.y - r + 1.0), 3.0, GOLD)
		draw_circle(Vector2(c.x, c.y + r - 1.0), 3.0, GOLD)


# =========================================================================
# LENCANA STATUS IDENTITAS (RARITY / TERBUKA)
# =========================================================================
class StatusBadgePill extends PanelContainer:
	var accent: Color = NEON
	var _ico: VectorIcon = null
	var _lbl: Label = null

	func _init(ico_kind: String, txt: String, col: Color) -> void:
		accent = col
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 8
		emp.content_margin_right = 10
		emp.content_margin_top = 4
		emp.content_margin_bottom = 4
		add_theme_stylebox_override("panel", emp)

		var hb := HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 5)
		add_child(hb)

		_ico = VectorIcon.new(ico_kind, col, Vector2(14, 14))
		hb.add_child(_ico)
		_lbl = UiTheme.label(txt, 11, Color(0.95, 0.98, 1.0), 2)
		hb.add_child(_lbl)

	func set_badge(txt: String, col: Color) -> void:
		accent = col
		if _lbl != null:
			_lbl.text = txt
		if _ico != null:
			_ico.set_accent(col)
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 10.0 or h < 10.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 7.0, 1.0, 0.0)
		var loop := poly.duplicate()
		loop.append(poly[0])
		draw_colored_polygon(poly, Color(accent.r * 0.18 + 0.04, accent.g * 0.18 + 0.06, accent.b * 0.24 + 0.12, 0.92))
		draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.85), 1.6, true)


# =========================================================================
# KARTU STATISTIK RINGKAS HUD (4 SEJAJAR)
# =========================================================================
class StatHudTile extends PanelContainer:
	var accent: Color = GOLD
	var _val_lbl: Label = null

	func _init(ico_kind: String, title_txt: String, val_txt: String, col: Color) -> void:
		accent = col
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 7
		emp.content_margin_right = 7
		emp.content_margin_top = 6
		emp.content_margin_bottom = 6
		add_theme_stylebox_override("panel", emp)

		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 2)
		add_child(vb)

		var top := HBoxContainer.new()
		top.alignment = BoxContainer.ALIGNMENT_CENTER
		top.add_theme_constant_override("separation", 4)
		vb.add_child(top)
		top.add_child(VectorIcon.new(ico_kind, col, Vector2(14, 14)))
		var tl := UiTheme.label(title_txt, 10, Color(0.70, 0.84, 0.98), 2)
		top.add_child(tl)

		_val_lbl = UiTheme.label(val_txt, 16, Color(0.98, 0.99, 1.0), 4)
		_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(_val_lbl)

	func set_value(v: String) -> void:
		if _val_lbl != null:
			_val_lbl.text = v

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 12.0 or h < 12.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 9.0, 1.5, 0.0)
		var loop := poly.duplicate()
		loop.append(poly[0])
		draw_colored_polygon(poly, Color(0.05, 0.11, 0.24, 0.92))
		draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.22), 4.5, true)
		draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.72), 1.6, true)
		# Strip atas warna aksen
		draw_line(Vector2(12.0, 2.0), Vector2(w - 12.0, 2.0), accent, 2.0, true)


# =========================================================================
# PELAT PEMILIH WARNA TIM BERSAYAP
# =========================================================================
class TeamColorTile extends Button:
	signal selected(idx: int)

	var team_idx: int = 0
	var team_col: Color = NEON
	var is_active: bool = false
	var _lbl: Label = null

	func _init(idx: int, nm: String, col: Color) -> void:
		team_idx = idx
		team_col = col
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(0, 56)
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		text = ""

		var emp := StyleBoxEmpty.new()
		add_theme_stylebox_override("normal", emp)
		add_theme_stylebox_override("hover", emp)
		add_theme_stylebox_override("pressed", emp)
		add_theme_stylebox_override("disabled", emp)
		add_theme_stylebox_override("focus", emp)

		var vb := VBoxContainer.new()
		vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 2)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(vb)

		vb.add_child(VectorIcon.new("wings", col.lightened(0.28), Vector2(28, 20)))
		_lbl = UiTheme.label(nm, 12, Color(0.96, 0.99, 1.0), 3)
		LobbyKit.slant(_lbl)
		_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(_lbl)

		pressed.connect(func(): selected.emit(team_idx))
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func set_active(active: bool) -> void:
		is_active = active
		if _lbl != null:
			_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0) if active else Color(0.84, 0.90, 0.98))
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 12.0 or h < 12.0:
			return
		var hov: bool = is_hovered()
		var poly := Gfx.chamfer_poly(w, h, 10.0, 2.0, 0.0)
		var loop := poly.duplicate()
		loop.append(poly[0])

		var bg_alpha: float = 0.46 if is_active else (0.28 if hov else 0.18)
		var bg := Color(
			team_col.r * bg_alpha + 0.04,
			team_col.g * bg_alpha + 0.07,
			team_col.b * bg_alpha + 0.14,
			0.95
		)
		if is_active:
			draw_polyline(loop, Color(team_col.r, team_col.g, team_col.b, 0.45), 8.0, true)
		draw_colored_polygon(poly, bg)
		if is_active:
			var hi := PackedVector2Array([
				Vector2(12.0, 3.0),
				Vector2(w - 12.0, 3.0),
				Vector2(w - 5.0, h * 0.45),
				Vector2(5.0, h * 0.45),
			])
			draw_colored_polygon(hi, Color(1.0, 1.0, 1.0, 0.16))
		var bd: Color = team_col.lightened(0.32) if is_active else Color(team_col.r, team_col.g, team_col.b, 0.65)
		draw_polyline(loop, bd, 2.8 if is_active else 1.7, true)


# =========================================================================
# TAB KATEGORI HEKSAGONAL (5 TAB AVATAR)
# =========================================================================
class HexTabBtn extends Button:
	var accent: Color = GOLD
	var is_active: bool = false
	var _crown: VectorIcon = null
	var _lbl: Label = null

	func _init(txt: String, col: Color) -> void:
		accent = col
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(0, 38)
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		text = ""

		var emp := StyleBoxEmpty.new()
		add_theme_stylebox_override("normal", emp)
		add_theme_stylebox_override("hover", emp)
		add_theme_stylebox_override("pressed", emp)
		add_theme_stylebox_override("disabled", emp)
		add_theme_stylebox_override("focus", emp)

		var hb := HBoxContainer.new()
		hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 5)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(hb)

		_crown = VectorIcon.new("crown", GOLD, Vector2(15, 14))
		_crown.visible = false
		hb.add_child(_crown)

		_lbl = UiTheme.label(txt, 12, Color(0.82, 0.90, 0.98), 3)
		LobbyKit.slant(_lbl)
		_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(_lbl)

		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func set_active(active: bool) -> void:
		is_active = active
		if _crown != null:
			_crown.visible = active
			_crown.set_accent(accent.lerp(GOLD, 0.45))
		if _lbl != null:
			_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.78) if active else Color(0.74, 0.84, 0.95))
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 12.0 or h < 12.0:
			return
		var hov: bool = is_hovered()
		var cut: float = 11.0
		var poly := PackedVector2Array([
			Vector2(cut, 2.0),
			Vector2(w - cut, 2.0),
			Vector2(w - 2.0, h - 2.0),
			Vector2(2.0, h - 2.0),
		])
		var loop := poly.duplicate()
		loop.append(poly[0])
		var glow_col: Color = accent.lerp(GOLD, 0.42)
		if is_active:
			draw_polyline(loop, Color(glow_col.r, glow_col.g, glow_col.b, 0.40), 6.5, true)
			draw_colored_polygon(poly, Color(glow_col.r * 0.34 + 0.08, glow_col.g * 0.28 + 0.06, glow_col.b * 0.16 + 0.05, 0.96))
			draw_polyline(loop, glow_col.lightened(0.24), 2.3, true)
			draw_line(Vector2(cut + 4.0, h - 3.5), Vector2(w - cut - 4.0, h - 3.5), GOLD, 2.4, true)
		else:
			var bg := Color(0.06, 0.12, 0.25, 0.90) if not hov else Color(0.09, 0.18, 0.36, 0.94)
			draw_colored_polygon(poly, bg)
			draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.56 if hov else 0.34), 1.5, true)


# =========================================================================
# CHIP PEMILIH BINGKAI NEON (6 WARNA)
# =========================================================================
class FrameChipBtn extends Button:
	var frame_col: Color = NEON
	var is_active: bool = false
	var _lbl: Label = null

	func _init(txt: String, col: Color) -> void:
		frame_col = col
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(0, 28)
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		text = ""

		var emp := StyleBoxEmpty.new()
		add_theme_stylebox_override("normal", emp)
		add_theme_stylebox_override("hover", emp)
		add_theme_stylebox_override("pressed", emp)
		add_theme_stylebox_override("disabled", emp)
		add_theme_stylebox_override("focus", emp)

		var hb := HBoxContainer.new()
		hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 4)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(hb)

		hb.add_child(VectorIcon.new("dot", col, Vector2(11, 11)))
		_lbl = UiTheme.label(txt, 10, Color(0.84, 0.92, 1.0), 2)
		_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(_lbl)

		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func set_active(active: bool) -> void:
		is_active = active
		if _lbl != null:
			_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0) if active else Color(0.76, 0.86, 0.96))
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 10.0 or h < 10.0:
			return
		var hov: bool = is_hovered()
		var poly := Gfx.chamfer_poly(w, h, 7.0, 1.2, 0.0)
		var loop := poly.duplicate()
		loop.append(poly[0])
		if is_active:
			draw_polyline(loop, Color(frame_col.r, frame_col.g, frame_col.b, 0.36), 5.0, true)
			draw_colored_polygon(poly, Color(frame_col.r * 0.32 + 0.06, frame_col.g * 0.32 + 0.08, frame_col.b * 0.36 + 0.12, 0.96))
			draw_polyline(loop, frame_col.lightened(0.28), 2.1, true)
		else:
			draw_colored_polygon(poly, Color(0.05, 0.10, 0.22, 0.88 if not hov else 0.95))
			draw_polyline(loop, Color(frame_col.r, frame_col.g, frame_col.b, 0.62 if hov else 0.38), 1.4, true)


# =========================================================================
# OVERLAY KARTU AVATAR (BORDER GLOW + CENTANG EMAS + BINTANG + GEMBOK)
# =========================================================================
class AvatarCardOverlay extends Control:
	var rarity_col: Color = NEON
	var star_count: int = 1
	var is_unlocked: bool = true
	var is_selected: bool = false

	func _init(rcol: Color, stars: int, unlocked: bool) -> void:
		rarity_col = rcol
		star_count = stars
		is_unlocked = unlocked
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_selected(sel: bool) -> void:
		is_selected = sel
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 18.0 or h < 18.0:
			return
		var cut: float = 10.0
		var poly := Gfx.chamfer_poly(w, h, cut, 2.0, 0.0)
		var loop := poly.duplicate()
		loop.append(poly[0])

		var bd_col: Color = GOLD if is_selected else (rarity_col if is_unlocked else Color(0.32, 0.42, 0.60, 0.72))
		if is_selected:
			draw_polyline(loop, Color(GOLD.r, GOLD.g, GOLD.b, 0.44), 8.5, true)
			draw_polyline(loop, Color(1.0, 0.92, 0.46), 3.0, true)
		elif is_unlocked:
			draw_polyline(loop, Color(bd_col.r, bd_col.g, bd_col.b, 0.24), 5.0, true)
			draw_polyline(loop, bd_col.lightened(0.14), 2.0, true)
		else:
			draw_polyline(loop, bd_col, 1.5, true)

		# Bintang rarity di bagian bawah kartu
		var star_y: float = h - 11.0
		var star_r: float = 4.6
		var gap: float = 11.0
		var total_w: float = float(star_count - 1) * gap
		var start_x: float = w * 0.5 - total_w * 0.5
		var star_col: Color = GOLD if is_unlocked else Color(0.46, 0.54, 0.66, 0.75)
		for i in range(star_count):
			Gfx.draw_star5(self, Vector2(start_x + float(i) * gap, star_y), star_r, star_col)

		# Lencana centang emas kanan atas bila terpilih
		if is_selected:
			var bc := Vector2(w - 15.0, 15.0)
			draw_circle(bc, 11.0, Color(GOLD.r, GOLD.g, GOLD.b, 0.35))
			draw_circle(bc, 8.8, GOLD)
			draw_arc(bc, 8.8, 0.0, TAU, 20, Color(1.0, 0.97, 0.78), 1.5, true)
			Gfx.draw_check(self, bc, 5.2, Color(0.12, 0.06, 0.01), 2.2)


# =========================================================================
# KARTU AVATAR GRID 5×2
# =========================================================================
class AvatarCardTile extends Button:
	signal tapped

	var _overlay: AvatarCardOverlay = null

	func _init(aid: String, aname: String, rar: String, rcol: Color, unlocked: bool, gtag: String) -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(0, 120)
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		text = ""

		var emp := StyleBoxEmpty.new()
		add_theme_stylebox_override("normal", emp)
		add_theme_stylebox_override("hover", emp)
		add_theme_stylebox_override("pressed", emp)
		add_theme_stylebox_override("disabled", emp)
		add_theme_stylebox_override("focus", emp)

		# Container potret terklip
		var clip := PanelContainer.new()
		clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		clip.offset_left = 3
		clip.offset_top = 3
		clip.offset_right = -3
		clip.offset_bottom = -3
		clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var clip_sb := StyleBoxFlat.new()
		clip_sb.bg_color = Color(0.05, 0.10, 0.22, 0.96) if unlocked else Color(0.03, 0.06, 0.13, 0.94)
		clip_sb.set_corner_radius_all(8)
		clip.add_theme_stylebox_override("panel", clip_sb)
		add_child(clip)

		var tex := TextureRect.new()
		tex.texture = AvatarCatalog.load_avatar(aid)
		tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not unlocked:
			tex.modulate = Color(0.28, 0.34, 0.46, 0.78)
		clip.add_child(tex)

		# Scrim gelap bagian bawah agar nama & bintang selalu terbaca tajam
		var scrim := ColorRect.new()
		scrim.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		scrim.offset_top = -42
		scrim.color = Color(0.02, 0.05, 0.12, 0.84)
		scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip.add_child(scrim)

		# Overlay gembok bila terkunci
		if not unlocked:
			var veil := ColorRect.new()
			veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			veil.color = Color(0.02, 0.04, 0.10, 0.42)
			veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
			clip.add_child(veil)

			var lock_cc := CenterContainer.new()
			lock_cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			lock_cc.offset_bottom = -24
			lock_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			clip.add_child(lock_cc)

			var lvb := VBoxContainer.new()
			lvb.alignment = BoxContainer.ALIGNMENT_CENTER
			lvb.add_theme_constant_override("separation", 4)
			lvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lock_cc.add_child(lvb)

			var lock_ico := VectorIcon.new("lock", Color(0.84, 0.92, 1.0), Vector2(24, 24))
			lvb.add_child(lock_ico)

			var tag_pn := PanelContainer.new()
			tag_pn.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var tsb := StyleBoxFlat.new()
			tsb.bg_color = Color(0.12, 0.08, 0.02, 0.92)
			tsb.border_color = GOLD
			tsb.set_border_width_all(1)
			tsb.set_corner_radius_all(6)
			tsb.content_margin_left = 6
			tsb.content_margin_right = 6
			tsb.content_margin_top = 2
			tsb.content_margin_bottom = 2
			tag_pn.add_theme_stylebox_override("panel", tsb)
			lvb.add_child(tag_pn)

			var tag_lbl := UiTheme.label(gtag, 9, GOLD, 2)
			tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tag_pn.add_child(tag_lbl)

		# Nama avatar di bagian bawah
		var nl := UiTheme.label(aname.to_upper(), 10, Color(0.96, 0.99, 1.0) if unlocked else Color(0.64, 0.72, 0.84), 3)
		nl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		nl.offset_left = 5
		nl.offset_right = -5
		nl.offset_top = -34
		nl.offset_bottom = -17
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip.add_child(nl)

		var stars: int = 1
		if rar == "RARE":
			stars = 2
		elif rar == "EPIC":
			stars = 3
		elif rar == "LEGEND":
			stars = 5

		_overlay = AvatarCardOverlay.new(rcol, stars, unlocked)
		add_child(_overlay)

		pressed.connect(func(): tapped.emit())

	func set_selected(sel: bool) -> void:
		if _overlay != null:
			_overlay.set_selected(sel)


# =========================================================================
# LIFECYCLE & SINKRONISASI SERVER
# =========================================================================
func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_build_ui()
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and rc.has_signal("profile_synced") and not rc.profile_synced.is_connected(_on_server_profile_synced):
		rc.profile_synced.connect(_on_server_profile_synced)
	if rc != null and rc.has_signal("profile_bootstrapped") and not rc.profile_bootstrapped.is_connected(_on_server_profile_bootstrapped):
		rc.profile_bootstrapped.connect(_on_server_profile_bootstrapped)
	var ga: Node = get_node_or_null("/root/GoogleAuth")
	if ga != null:
		if ga.has_signal("state_changed"):
			ga.connect("state_changed", _refresh_google_account)
		if ga.has_signal("sign_in_finished"):
			ga.connect("sign_in_finished", func(ok: bool, msg: String):
				_refresh_google_account()
				if _google_lbl != null and msg != "":
					_google_lbl.text = msg
					_google_lbl.add_theme_color_override("font_color", EMERALD if ok else GOLD)
			)
	refresh(_color_idx)


func _sync_profile_online() -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc == null:
		return
	if rc.has_method("set_profile"):
		rc.set_profile(PlayerProfile.player_name(), _color_idx, _sel_avatar, _sel_frame)
	if rc.has_method("sync_profile_to_server"):
		if _save_status != null:
			_save_status.text = "Menyinkronkan profil ke server..."
			_save_status.add_theme_color_override("font_color", NEON)
		rc.sync_profile_to_server()


func _on_server_profile_synced(ok: bool, _pl: Dictionary) -> void:
	if _save_status == null:
		return
	if ok:
		_save_status.text = "Tersimpan & tersinkron ke server!"
		_save_status.add_theme_color_override("font_color", EMERALD)
	else:
		_save_status.text = "Tersimpan lokal (offline · akan sync saat online)"
		_save_status.add_theme_color_override("font_color", GOLD)


func _input_box_style(border_col: Color, bw: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.07, 0.16, 0.96)
	sb.set_corner_radius_all(10)
	sb.border_color = border_col
	sb.set_border_width_all(bw)
	sb.shadow_color = Color(border_col.r, border_col.g, border_col.b, 0.24)
	sb.shadow_size = 6
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _make_section_divider(title_txt: String) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 8)

	var l_line := ColorRect.new()
	l_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l_line.custom_minimum_size = Vector2(20, 1.5)
	l_line.color = Color(GOLD.r, GOLD.g, GOLD.b, 0.45)
	hb.add_child(l_line)

	var lbl := UiTheme.label(title_txt, 12, GOLD, 3)
	LobbyKit.slant(lbl)
	hb.add_child(lbl)

	var r_line := ColorRect.new()
	r_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r_line.custom_minimum_size = Vector2(20, 1.5)
	r_line.color = Color(GOLD.r, GOLD.g, GOLD.b, 0.45)
	hb.add_child(r_line)
	return hb


# =========================================================================
# PEMBANGUNAN UI UTAMA
# =========================================================================
func _build_ui() -> void:
	# 1. Header Bar Cyber-Esports
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(head)

	var back := CyberActionBtn.new("KEMBALI", NEON, "back", Vector2(142, 46), 14, false)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func(): back_requested.emit())
	head.add_child(back)

	head.add_child(CyberHeaderBanner.new())

	_header_pill = HeaderStatusPill.new()
	head.add_child(_header_pill)

	var gear := GearBtn.new()
	gear.pressed.connect(func(): settings_requested.emit())
	head.add_child(gear)

	# 2. Body 2 Kolom Full-Height
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	add_child(body)

	# ---------------- KOLOM KIRI: Identitas + Edit Nama + Statistik + Warna Tim + CTA ----------------
	var left := HudFrame.new(14, 12)
	left.size_flags_stretch_ratio = 0.86
	body.add_child(left)

	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 9)
	left.add_child(lv)

	# Kartu Identitas Atas (Preview Avatar Cincin Neon + Nama + Rarity/Status)
	var top_card := HBoxContainer.new()
	top_card.alignment = BoxContainer.ALIGNMENT_CENTER
	top_card.add_theme_constant_override("separation", 14)
	lv.add_child(top_card)

	_avatar_preview = AvatarPreviewRing.new()
	top_card.add_child(_avatar_preview)

	var info_col := VBoxContainer.new()
	info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info_col.add_theme_constant_override("separation", 5)
	top_card.add_child(info_col)

	var name_row := HBoxContainer.new()
	name_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	name_row.add_theme_constant_override("separation", 7)
	info_col.add_child(name_row)

	_name_display = UiTheme.label(PlayerProfile.player_name(), 24, Color(1.0, 1.0, 1.0), 5)
	_name_display.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_name_display.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name_display.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(_name_display)
	name_row.add_child(VectorIcon.new("pencil", NEON.lightened(0.25), Vector2(16, 16)))

	var sub_row := HBoxContainer.new()
	sub_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	sub_row.add_theme_constant_override("separation", 5)
	info_col.add_child(sub_row)
	sub_row.add_child(VectorIcon.new("star", NEON, Vector2(13, 13)))
	_avatar_title_lbl = UiTheme.label("Cyber Rookie", 14, Color(0.72, 0.92, 1.0), 3)
	_avatar_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	sub_row.add_child(_avatar_title_lbl)

	var badge_row := HBoxContainer.new()
	badge_row.add_theme_constant_override("separation", 7)
	info_col.add_child(badge_row)
	_avatar_rarity_pill = StatusBadgePill.new("star", "COMMON", NEON)
	badge_row.add_child(_avatar_rarity_pill)
	_google_pill = StatusBadgePill.new("shield", "TAMU", Color(0.70, 0.82, 0.96))
	badge_row.add_child(_google_pill)
	_online_pill = StatusBadgePill.new("dot", "OFFLINE", Color(0.62, 0.66, 0.76))
	badge_row.add_child(_online_pill)

	# Bagian Ubah Nama Pemain
	lv.add_child(_make_section_divider("UBAH NAMA PEMAIN (MAKS %d KARAKTER)" % PlayerProfile.MAX_NAME))

	var input_row := HBoxContainer.new()
	input_row.add_theme_constant_override("separation", 7)
	lv.add_child(input_row)

	_name_input = LineEdit.new()
	_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_input.custom_minimum_size = Vector2(0, 42)
	_name_input.max_length = PlayerProfile.MAX_NAME
	_name_input.placeholder_text = "Ketik nama kamu..."
	_name_input.text = PlayerProfile.player_name()
	_name_input.add_theme_font_size_override("font_size", 16)
	_name_input.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	_name_input.add_theme_color_override("font_placeholder_color", Color(0.54, 0.68, 0.84))
	_name_input.add_theme_stylebox_override("normal", _input_box_style(NEON, 2))
	_name_input.add_theme_stylebox_override("focus", _input_box_style(GOLD, 2))
	_name_input.text_submitted.connect(func(_t: String): _on_save_name())
	input_row.add_child(_name_input)

	var reroll_btn := CyberActionBtn.new("ACAK", VIOLET, "dice", Vector2(96, 42), 13, false)
	reroll_btn.pressed.connect(_on_reroll_profile)
	input_row.add_child(reroll_btn)

	var save_btn := CyberActionBtn.new("SIMPAN", EMERALD, "check", Vector2(108, 42), 13, false)
	save_btn.pressed.connect(_on_save_name)
	input_row.add_child(save_btn)

	_save_status = UiTheme.label("Avatar & nama otomatis tersimpan lokal", 11, Color(0.62, 0.78, 0.94), 2)
	_save_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lv.add_child(_save_status)

	# Statistik & Dompet Ringkas (4 Kartu HUD Sejajar)
	var stat_row := HBoxContainer.new()
	stat_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stat_row.add_theme_constant_override("separation", 7)
	lv.add_child(stat_row)
	_coins_tile = StatHudTile.new("trophy", "K/D RATIO", "0.00", GOLD)
	stat_row.add_child(_coins_tile)
	_gems_tile = StatHudTile.new("gem", "SEASON RP", "0", NEON)
	stat_row.add_child(_gems_tile)
	_wave_tile = StatHudTile.new("crown", "WIN RATE", "0%", EMERALD)
	stat_row.add_child(_wave_tile)
	_trophy_tile = StatHudTile.new("star", "TOTAL MATCH", "0", COPPER)
	stat_row.add_child(_trophy_tile)

	# Warna Tim Favorit (4 Pelat Bersayap)
	lv.add_child(_make_section_divider("WARNA TIM FAVORIT"))

	var color_bar := HBoxContainer.new()
	color_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_bar.add_theme_constant_override("separation", 7)
	lv.add_child(color_bar)
	for i in range(TeamColors.NAMES.size()):
		var pal: Dictionary = TeamColors.palette(i)
		var nm: String = String(TeamColors.NAMES[i]).to_upper()
		var tile := TeamColorTile.new(i, nm, pal["main"])
		tile.selected.connect(func(ci: int):
			_color_idx = ci
			_refresh_colors()
			color_selected.emit(ci)
			_sync_profile_online()
		)
		color_bar.add_child(tile)
		_swatches[i] = tile

	# Bagian Akun Google (tautkan & pulihkan progres lintas HP)
	lv.add_child(_make_section_divider("AKUN GOOGLE · SIMPAN PROGRES"))
	var g_box := PanelContainer.new()
	g_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g_box.add_theme_stylebox_override("panel", _input_box_style(NEON, 1))
	lv.add_child(g_box)
	var g_col := VBoxContainer.new()
	g_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g_col.add_theme_constant_override("separation", 8)
	g_box.add_child(g_col)
	_google_lbl = UiTheme.label("Mode Tamu · Tautkan Google agar progres & VP aman", 12, Color(0.76, 0.90, 1.0), 2)
	_google_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_google_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	g_col.add_child(_google_lbl)
	_google_btn = GoogleSignInBtn.new()
	_google_btn.pressed.connect(_on_google_btn_pressed)
	g_col.add_child(_google_btn)

	var l_grow := Control.new()
	l_grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(l_grow)

	var done_btn := CyberActionBtn.new("SELESAI & KEMBALI", GOLD, "check", Vector2(0, 52), 18, true, "chevron_r")
	done_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	done_btn.pressed.connect(func():
		_on_save_name()
		back_requested.emit()
	)
	lv.add_child(done_btn)

	# ---------------- KOLOM KANAN: 5 Tab Heksagonal + Galeri Info + Bingkai Neon + Grid 5×2 ----------------
	var right := HudFrame.new(14, 10)
	right.size_flags_stretch_ratio = 1.18
	body.add_child(right)

	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 8)
	right.add_child(rv)

	# 5 Tab Kategori Heksagonal
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	rv.add_child(tab_row)
	for ti in range(AvatarCatalog.TABS.size()):
		var tinfo: Dictionary = AvatarCatalog.TABS[ti]
		var tb := HexTabBtn.new(String(tinfo["label"]), tinfo["col"])
		var idx_cap: int = ti
		tb.pressed.connect(func():
			if _active_tab == idx_cap:
				return
			_active_tab = idx_cap
			_rebuild_avatar_grid()
			_refresh_tab_btns()
		)
		tab_row.add_child(tb)
		_tab_btns[ti] = tb

	# Baris Info Galeri Avatar
	var gal_hdr := HBoxContainer.new()
	gal_hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	gal_hdr.add_theme_constant_override("separation", 7)
	rv.add_child(gal_hdr)
	gal_hdr.add_child(VectorIcon.new("crown", GOLD, Vector2(18, 16)))
	_gallery_hdr_lbl = UiTheme.label("GALERI AVATAR (26 / 50)", 13, GOLD, 3)
	LobbyKit.slant(_gallery_hdr_lbl)
	gal_hdr.add_child(_gallery_hdr_lbl)

	_tab_meta_lbl = UiTheme.label("", 11, Color(0.70, 0.88, 1.0), 2)
	_tab_meta_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_tab_meta_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	gal_hdr.add_child(_tab_meta_lbl)

	_filter_opt = OptionButton.new()
	_filter_opt.focus_mode = Control.FOCUS_NONE
	_filter_opt.custom_minimum_size = Vector2(138, 34)
	_filter_opt.add_item("SEMUA", 0)
	_filter_opt.add_item("TERBUKA", 1)
	_filter_opt.add_item("TERKUNCI", 2)
	_filter_opt.add_theme_font_size_override("font_size", 13)
	_filter_opt.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	for fst in ["normal", "hover", "pressed", "focus"]:
		_filter_opt.add_theme_stylebox_override(fst, _input_box_style(NEON if fst != "hover" else GOLD, 2))
	_filter_opt.item_selected.connect(func(i: int):
		_filter_mode = i
		_rebuild_avatar_grid()
	)
	gal_hdr.add_child(_filter_opt)

	# Baris Pilih Bingkai Neon (6 Warna)
	var frame_hdr := HBoxContainer.new()
	frame_hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	frame_hdr.add_theme_constant_override("separation", 5)
	rv.add_child(frame_hdr)
	var f_lbl := UiTheme.label("BINGKAI:", 11, Color(0.76, 0.88, 1.0), 2)
	LobbyKit.slant(f_lbl)
	frame_hdr.add_child(f_lbl)
	for f in AvatarCatalog.FRAMES:
		var fid: String = String(f["id"])
		var fcol: Color = f["col"]
		var short_name: String = String(f["name"]).split(" ")[0].to_upper()
		var fb := FrameChipBtn.new(short_name, fcol)
		fb.pressed.connect(func():
			_sel_frame = fid
			PlayerProfile.set_frame_id(fid)
			_refresh_avatar_preview()
			_refresh_frame_btns()
			profile_updated.emit()
			_sync_profile_online()
		)
		frame_hdr.add_child(fb)
		_frame_btns[fid] = fb

	# Grid Ringan 5 Kolom × 2 Baris (10 Avatar)
	_avatar_grid = GridContainer.new()
	_avatar_grid.columns = 5
	_avatar_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_avatar_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_avatar_grid.add_theme_constant_override("h_separation", 8)
	_avatar_grid.add_theme_constant_override("v_separation", 8)
	rv.add_child(_avatar_grid)

	_rebuild_avatar_grid()


# =========================================================================
# PEMBARUAN GRID & WIDGET
# =========================================================================
func _rebuild_avatar_grid() -> void:
	if _avatar_grid == null:
		return
	for ch in _avatar_grid.get_children():
		ch.queue_free()
	_avatar_tiles.clear()

	var items: Array = AvatarCatalog.get_tab_avatars(_active_tab)
	var unlocked_in_tab: int = 0
	var locked_in_tab: int = 0
	var shown: int = 0

	for av in items:
		var aid: String = String(av["id"])
		var aname: String = String(av["name"])
		var rar: String = String(av["rarity"])
		var rcol: Color = AvatarCatalog.rarity_color(rar)
		var is_unlocked: bool = PlayerProfile.is_avatar_unlocked(aid)
		var gtag: String = AvatarCatalog.gift_tag(aid)
		if is_unlocked:
			unlocked_in_tab += 1
		else:
			locked_in_tab += 1
		if (_filter_mode == 1 and not is_unlocked) or (_filter_mode == 2 and is_unlocked):
			continue
		shown += 1

		var tile := AvatarCardTile.new(aid, aname, rar, rcol, is_unlocked, gtag)
		if is_unlocked:
			tile.tapped.connect(func():
				_sel_avatar = aid
				PlayerProfile.set_avatar_id(aid)
				_refresh_avatar_preview()
				_refresh_avatar_tiles()
				profile_updated.emit()
				_sync_profile_online()
			)
		else:
			tile.tapped.connect(func():
				if _save_status != null:
					_save_status.text = "%s terkunci (%s) — dapatkan dari Hadiah / Gift!" % [aname, gtag]
					_save_status.add_theme_color_override("font_color", GOLD)
			)
		_avatar_grid.add_child(tile)
		_avatar_tiles[aid] = tile

	if shown == 0:
		var empty_l := UiTheme.label("Tidak ada avatar di filter ini", 13, Color(0.70, 0.84, 0.98), 2)
		_avatar_grid.add_child(empty_l)

	if _tab_meta_lbl != null:
		var tlabel: String = String(AvatarCatalog.TABS[clampi(_active_tab, 0, AvatarCatalog.TABS.size() - 1)]["label"])
		if locked_in_tab > 0:
			_tab_meta_lbl.text = "%s · %d Terbuka · %d Gift" % [tlabel, unlocked_in_tab, locked_in_tab]
		else:
			_tab_meta_lbl.text = "%s · %d Terbuka Gratis" % [tlabel, unlocked_in_tab]

	_refresh_avatar_tiles()


func _refresh_avatar_tiles() -> void:
	for aid in _avatar_tiles.keys():
		var tile: AvatarCardTile = _avatar_tiles[aid]
		if tile != null:
			tile.set_selected(String(aid) == _sel_avatar)


func _refresh_frame_btns() -> void:
	for fid in _frame_btns.keys():
		var b: FrameChipBtn = _frame_btns[fid]
		if b != null:
			b.set_active(String(fid) == _sel_frame)


func _refresh_tab_btns() -> void:
	for ti in _tab_btns.keys():
		var b: HexTabBtn = _tab_btns[ti]
		if b != null:
			b.set_active(int(ti) == _active_tab)


func _refresh_avatar_preview() -> void:
	var fcol: Color = AvatarCatalog.frame_color(_sel_frame)
	if _avatar_preview != null:
		_avatar_preview.set_avatar(AvatarCatalog.load_avatar(_sel_avatar), fcol)
	var av_info: Dictionary = AvatarCatalog.get_info(_sel_avatar)
	if _avatar_title_lbl != null:
		_avatar_title_lbl.tooltip_text = String(av_info["name"])
	var rar: String = String(av_info["rarity"])
	var rcol: Color = AvatarCatalog.rarity_color(rar)
	if _avatar_rarity_pill != null:
		_avatar_rarity_pill.set_badge(rar, rcol)
	var unlocked_cnt: int = PlayerProfile.unlocked_avatar_count()
	var total_cnt: int = AvatarCatalog.AVATARS.size()
	if _unlock_pill != null:
		_unlock_pill.set_badge("%d/%d TERBUKA" % [unlocked_cnt, total_cnt], EMERALD)
	if _gallery_hdr_lbl != null:
		_gallery_hdr_lbl.text = "GALERI AVATAR (%d / %d)" % [unlocked_cnt, total_cnt]


func _on_reroll_profile() -> void:
	var loc_name: String = PlayerProfile.roll_local_nickname()
	var loc_av: String = PlayerProfile.roll_random_avatar_id()
	var loc_fr: String = PlayerProfile.roll_random_frame_id()
	PlayerProfile.apply_bootstrapped_profile(loc_name, loc_av, loc_fr, false)
	_sel_avatar = PlayerProfile.avatar_id()
	_sel_frame = PlayerProfile.frame_id()
	_active_tab = AvatarCatalog.find_tab_index(_sel_avatar)
	var pn: String = PlayerProfile.player_name()
	if _name_input != null:
		_name_input.text = pn
	if _name_display != null:
		_name_display.text = pn
	_refresh_avatar_preview()
	_refresh_frame_btns()
	_refresh_tab_btns()
	_rebuild_avatar_grid()
	profile_updated.emit()

	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and rc.has_method("bootstrap_profile"):
		if _save_status != null:
			_save_status.text = "Mengacak gamertag unik dari server..."
			_save_status.add_theme_color_override("font_color", NEON)
		rc.bootstrap_profile(true)
	elif _save_status != null:
		_save_status.text = "Profil acak lokal siap: %s" % pn
		_save_status.add_theme_color_override("font_color", GOLD)


func _on_server_profile_bootstrapped(ok: bool, _pl: Dictionary) -> void:
	_sel_avatar = PlayerProfile.avatar_id()
	_sel_frame = PlayerProfile.frame_id()
	_active_tab = AvatarCatalog.find_tab_index(_sel_avatar)
	var pn: String = PlayerProfile.player_name()
	if _name_input != null:
		_name_input.text = pn
	if _name_display != null:
		_name_display.text = pn
	_refresh_avatar_preview()
	_refresh_frame_btns()
	_refresh_tab_btns()
	_rebuild_avatar_grid()
	profile_updated.emit()
	if _save_status != null:
		if ok:
			_save_status.text = "Profil acak unik: %s" % pn
			_save_status.add_theme_color_override("font_color", EMERALD)
		else:
			_save_status.text = "Profil acak lokal siap (offline)"
			_save_status.add_theme_color_override("font_color", GOLD)


func _on_save_name() -> void:
	if _name_input == null:
		return
	var raw: String = _name_input.text.strip_edges()
	PlayerProfile.set_player_name(raw)
	var saved: String = PlayerProfile.player_name()
	_name_input.text = saved
	if _name_display != null:
		_name_display.text = saved
	if _save_status != null:
		_save_status.text = "Disimpan: %s" % saved
		_save_status.add_theme_color_override("font_color", EMERALD)
	profile_updated.emit()
	_sync_profile_online()


func _refresh_colors() -> void:
	for i in _swatches.keys():
		var tile: TeamColorTile = _swatches[i]
		if tile != null:
			tile.set_active(int(i) == _color_idx)


func refresh(color_idx: int) -> void:
	_color_idx = color_idx
	_sel_avatar = PlayerProfile.avatar_id()
	_sel_frame = PlayerProfile.frame_id()
	_active_tab = AvatarCatalog.find_tab_index(_sel_avatar)
	if _name_display == null:
		return
	var pn: String = PlayerProfile.player_name()
	_name_display.text = pn
	if _name_input != null:
		_name_input.text = pn
	var vp_val: int = PlayerProfile.vp_total()
	var rp_val: int = PlayerProfile.rank_points()
	var vp_str: String = "%s VP" % PlayerWallet.fmt(vp_val)
	var rc_p: Node = get_node_or_null("/root/RankingClient")
	var season_id: String = String(rc_p.get("active_season")) if rc_p != null and "active_season" in rc_p else "S1"
	if _header_pill != null:
		_header_pill.set_data(season_id, vp_str)
	if _avatar_title_lbl != null:
		_avatar_title_lbl.text = "LV.%d · %s" % [PlayerProfile.level(), PlayerProfile.rank_title().to_upper()]
	var t_kills: int = int(rc_p.get("total_kills")) if rc_p != null and "total_kills" in rc_p else 0
	var t_deaths: int = int(rc_p.get("total_deaths")) if rc_p != null and "total_deaths" in rc_p else 0
	var t_matches: int = int(rc_p.get("local_matches")) if rc_p != null and "local_matches" in rc_p else 0
	var t_wins: int = int(rc_p.get("local_wins")) if rc_p != null and "local_wins" in rc_p else 0
	if _coins_tile != null:
		_coins_tile.set_value("%.2f" % (float(t_kills) / maxf(1.0, float(t_deaths))))
	if _gems_tile != null:
		_gems_tile.set_value(PlayerWallet.fmt(rp_val))
	if _wave_tile != null:
		_wave_tile.set_value("%d%%" % (int(round(100.0 * float(t_wins) / float(t_matches))) if t_matches > 0 else 0))
	if _trophy_tile != null:
		_trophy_tile.set_value(PlayerWallet.fmt(t_matches))
	_refresh_status_pills()
	if _save_status != null:
		_save_status.text = "Avatar & nama otomatis tersimpan lokal"
		_save_status.add_theme_color_override("font_color", Color(0.62, 0.78, 0.94))
	_refresh_avatar_preview()
	_refresh_frame_btns()
	_refresh_tab_btns()
	_rebuild_avatar_grid()
	_refresh_colors()
	_refresh_google_account()


func _refresh_status_pills() -> void:
	var ga0: Node = get_node_or_null("/root/GoogleAuth")
	var linked: bool = ga0 != null and ga0.has_method("is_linked") and bool(ga0.call("is_linked"))
	if _google_pill != null:
		if linked:
			_google_pill.set_badge("GOOGLE ✓", EMERALD)
		else:
			_google_pill.set_badge("TAMU", Color(0.70, 0.82, 0.96))
	if _online_pill != null:
		var rc0: Node = get_node_or_null("/root/RankingClient")
		var last_sync: int = int(rc0.get("last_server_sync_unix")) if rc0 != null and "last_server_sync_unix" in rc0 else 0
		var online: bool = last_sync > 0 and (int(Time.get_unix_time_from_system()) - last_sync) < 1800
		_online_pill.set_badge("ONLINE" if online else "OFFLINE", EMERALD if online else Color(0.62, 0.66, 0.76))


func _refresh_google_account() -> void:
	_refresh_status_pills()
	if _google_lbl == null or _google_btn == null:
		return
	var ga: Node = get_node_or_null("/root/GoogleAuth")
	if ga == null or not ga.has_method("plugin_available") or not bool(ga.call("plugin_available")):
		_google_lbl.text = "Mode Tamu · Login Google aktif di build Play Store (AAB)"
		_google_lbl.add_theme_color_override("font_color", Color(0.68, 0.80, 0.94))
		_google_btn.visible = false
		return
	var is_busy_now: bool = bool(ga.call("is_busy"))
	if bool(ga.call("is_linked")):
		_google_lbl.text = "✓ Tertaut: %s (Data aman lintas HP)" % String(ga.email_masked)
		_google_lbl.add_theme_color_override("font_color", EMERALD)
		_google_btn.visible = true
		_google_btn.set_linked_mode(true, is_busy_now)
	else:
		if ga.has_method("login_ready") and not bool(ga.call("login_ready")) and ga.has_method("retry_probe"):
			ga.call("retry_probe")
		if is_busy_now:
			_google_lbl.text = "Membuka akun Google dari HP..."
			_google_lbl.add_theme_color_override("font_color", GOLD)
		else:
			_google_lbl.text = "Mode Tamu · Tautkan Google agar VP & progres aman"
			_google_lbl.add_theme_color_override("font_color", Color(0.82, 0.94, 1.0))
		_google_btn.visible = true
		_google_btn.set_linked_mode(false, is_busy_now)


func _on_google_btn_pressed() -> void:
	var ga: Node = get_node_or_null("/root/GoogleAuth")
	if ga == null:
		return
	if bool(ga.call("is_linked")):
		ga.call("sign_out")
	else:
		if _google_lbl != null:
			_google_lbl.text = "Membuka login Google..."
			_google_lbl.add_theme_color_override("font_color", GOLD)
		ga.call("sign_in")
	_refresh_google_account()
