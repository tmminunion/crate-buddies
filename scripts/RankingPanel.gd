extends VBoxContainer
# RankingPanel.gd — Halaman Leaderboard Season, Misi Harian, Rival (H2H) & Riwayat bergaya AAA Hexagon HUD Cyber-Esports:
# - Header: tombol KEMBALI cyan ber-chevron, banner trapezoid LEADERBOARD & RIVAL bermahkota emas dua warna, & tombol SYNC
# - Strip Ringkasan Season: bingkai kaca cyan-magenta ber-armor sudut emas + progress bar neon menuju rank berikutnya
# - Tab Switcher Heksagonal: LEADERBOARD · MISI HARIAN · RIVAL (H2H) · RIWAYAT dengan ikon vektor & sorotan rel neon
# - Panel Daftar Utama: bingkai HUD cyan-ke-magenta dengan lencana peringkat heksagon (#1 emas bermahkota, #2 perak, #3 perunggu), avatar neon, & emblem rank

const UiTheme = preload("res://scripts/UiTheme.gd")
const AvatarCatalog = preload("res://scripts/AvatarCatalog.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const CyberPageKit = preload("res://scripts/CyberPageKit.gd")

const NEON: Color = Color(0.16, 0.88, 1.0)
const AQUA: Color = Color(0.14, 0.98, 0.92)
const GOLD: Color = Color(1.0, 0.80, 0.16)
const SILVER: Color = Color(0.76, 0.88, 1.0)
const BRONZE: Color = Color(0.96, 0.56, 0.22)
const EMERALD: Color = Color(0.16, 0.96, 0.60)
const MAGENTA: Color = Color(0.88, 0.24, 1.0)
const CRIMSON: Color = Color(0.98, 0.30, 0.42)
const PURPLE: Color = Color(0.66, 0.36, 1.0)

signal back_requested

var _season_lbl: Label = null
var _me_lbl: Label = null
var _next_tier_lbl: Label = null
var _tier_prog_bar: NeonProgressBar = null
var _status_lbl: Label = null
var _tab_lb_btn: HexTabBtn = null
var _tab_mis_btn: HexTabBtn = null
var _tab_riv_btn: HexTabBtn = null
var _tab_hist_btn: HexTabBtn = null
var _list_box: VBoxContainer = null
var _active_tab: String = "lb" # "lb" | "missions" | "rivals" | "history"

var _last_lb_rows: Array = []
var _last_missions: Array = []
var _last_rivals: Array = []
var _last_history: Array = []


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
		var hw: float = r * 1.15
		var top_y: float = center.y - r * 0.78
		var mid_y: float = center.y + r * 0.04
		var bot_y: float = center.y + r * 0.66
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
		canvas.draw_colored_polygon(facet, Color(hi_col.r, hi_col.g, hi_col.b, 0.50))
		canvas.draw_line(
			Vector2(center.x - hw * 0.78, bot_y + r * 0.14),
			Vector2(center.x + hw * 0.78, bot_y + r * 0.14),
			hi_col,
			maxf(1.5, r * 0.16),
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
		canvas.draw_line(Vector2(center.x, center.y + r * 0.10), Vector2(center.x, center.y + r * 0.50), col, 2.4, true)
		canvas.draw_line(Vector2(center.x - r * 0.42, center.y + r * 0.56), Vector2(center.x + r * 0.42, center.y + r * 0.56), col.lightened(0.28), 2.6, true)

	static func draw_swords(canvas: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		var s: float = r * 0.64
		canvas.draw_line(Vector2(center.x - s, center.y + s), Vector2(center.x + s, center.y - s), col.lightened(0.24), 2.2, true)
		canvas.draw_line(Vector2(center.x + s, center.y + s), Vector2(center.x - s, center.y - s), col.lightened(0.24), 2.2, true)
		canvas.draw_line(Vector2(center.x - s * 0.90, center.y + s * 0.24), Vector2(center.x - s * 0.24, center.y + s * 0.90), col, 2.0, true)
		canvas.draw_line(Vector2(center.x + s * 0.90, center.y + s * 0.24), Vector2(center.x + s * 0.24, center.y + s * 0.90), col, 2.0, true)

	static func draw_clock(canvas: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		canvas.draw_arc(center, r * 0.84, 0.0, TAU, 20, col, 1.8, true)
		canvas.draw_line(center, center + Vector2(0.0, -r * 0.48), col, 1.8, true)
		canvas.draw_line(center, center + Vector2(r * 0.38, r * 0.20), col, 1.8, true)
		canvas.draw_circle(center, 1.4, col)

	static func draw_clipboard(canvas: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		var bw: float = r * 1.18
		var bh: float = r * 1.48
		var rect := Rect2(center - Vector2(bw * 0.5, bh * 0.44), Vector2(bw, bh))
		canvas.draw_rect(rect, Color(col.r, col.g, col.b, 0.18), true)
		canvas.draw_rect(rect, col, false, 1.7)
		var clip := Rect2(Vector2(center.x - bw * 0.26, rect.position.y - r * 0.16), Vector2(bw * 0.52, r * 0.30))
		canvas.draw_rect(clip, col, true)
		for i in range(3):
			var yy: float = rect.position.y + bh * (0.34 + float(i) * 0.22)
			canvas.draw_line(
				Vector2(rect.position.x + bw * 0.24, yy),
				Vector2(rect.position.x + bw * 0.78, yy),
				col,
				1.6,
				true
			)

	static func draw_check(canvas: CanvasItem, center: Vector2, r: float, col: Color, width: float = 2.4) -> void:
		var p1: Vector2 = center + Vector2(-r * 0.66, r * 0.04)
		var p2: Vector2 = center + Vector2(-r * 0.14, r * 0.56)
		var p3: Vector2 = center + Vector2(r * 0.72, -r * 0.52)
		canvas.draw_line(p1, p2, col, width, true)
		canvas.draw_line(p2, p3, col, width, true)

	static func draw_refresh(canvas: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		var rad: float = r * 0.78
		canvas.draw_arc(center, rad, -PI * 0.82, PI * 0.72, 20, col, 2.2, true)
		var tip: Vector2 = center + Vector2(cos(-PI * 0.82), sin(-PI * 0.82)) * rad
		var head := PackedVector2Array([
			tip + Vector2(-r * 0.14, -r * 0.30),
			tip + Vector2(r * 0.34, -r * 0.04),
			tip + Vector2(-r * 0.16, r * 0.24),
		])
		canvas.draw_colored_polygon(head, col)

	static func draw_double_chevron(canvas: CanvasItem, center: Vector2, r: float, dir: float, col: Color) -> void:
		var offs: Array = [-r * 0.30, r * 0.26]
		for ox in offs:
			var cx: float = center.x + float(ox)
			canvas.draw_line(Vector2(cx - dir * r * 0.28, center.y - r * 0.54), Vector2(cx + dir * r * 0.26, center.y), col, 2.5, true)
			canvas.draw_line(Vector2(cx + dir * r * 0.26, center.y), Vector2(cx - dir * r * 0.28, center.y + r * 0.54), col, 2.5, true)

	static func draw_coin_star(canvas: CanvasItem, center: Vector2, r: float) -> void:
		canvas.draw_circle(center, r * 1.15, Color(1.0, 0.78, 0.14, 0.20))
		canvas.draw_circle(center, r, Color(0.76, 0.46, 0.04, 1.0))
		canvas.draw_circle(center, r * 0.84, Color(1.0, 0.78, 0.16, 1.0))
		canvas.draw_circle(center, r * 0.70, Color(0.94, 0.64, 0.08, 1.0))
		draw_star5(canvas, center + Vector2(0.0, 0.4), r * 0.50, Color(1.0, 0.98, 0.84, 1.0))


# =========================================================================
# IKON VEKTOR RINGAN
# =========================================================================
class VectorIcon extends Control:
	var kind: String = "trophy"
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

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.44
		if kind == "back":
			draw_circle(c, r * 0.98, Color(accent.r, accent.g, accent.b, 0.22))
			draw_arc(c, r * 0.98, 0.0, TAU, 22, Color(accent.r, accent.g, accent.b, 0.86), 1.6, true)
			Gfx.draw_double_chevron(self, c, r * 0.62, -1.0, Color(0.96, 0.99, 1.0))
		elif kind == "refresh":
			Gfx.draw_refresh(self, c, r, accent)
		elif kind == "trophy":
			Gfx.draw_trophy(self, c, r, accent)
		elif kind == "clipboard":
			Gfx.draw_clipboard(self, c, r, accent)
		elif kind == "swords":
			Gfx.draw_swords(self, c, r, accent)
		elif kind == "clock":
			Gfx.draw_clock(self, c, r, accent)
		elif kind == "check":
			Gfx.draw_check(self, c, r, accent, 2.5)
		elif kind == "crown":
			Gfx.draw_crown(self, c, r, accent, accent_hi)
		elif kind == "coin_star":
			Gfx.draw_coin_star(self, c, r * 0.92)
		elif kind == "hexstar":
			var hex := Gfx.hex_poly(c, r * 0.96, -30.0)
			var loop := hex.duplicate(); loop.append(hex[0])
			draw_colored_polygon(hex, Color(accent.r, accent.g, accent.b, 0.20))
			draw_polyline(loop, accent, 1.7, true)
			Gfx.draw_star5(self, c, r * 0.48, accent.lightened(0.32))
		else:
			Gfx.draw_star5(self, c, r, accent)


# =========================================================================
# TOMBOL AKSI CYBER CHAMFERED
# =========================================================================
class CyberActionBtn extends Button:
	var accent: Color = NEON
	var icon_kind: String = ""
	var label_text: String = ""
	var font_sz: int = 14
	var muted_mode: bool = false
	var _lbl: Label = null

	func _init(
		txt: String,
		col: Color,
		ico: String = "",
		sz: Vector2 = Vector2(120, 44),
		fsize: int = 14,
		is_muted: bool = false
	) -> void:
		label_text = txt
		accent = col
		icon_kind = ico
		font_sz = fsize
		muted_mode = is_muted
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

		if icon_kind != "":
			var ic_col: Color = Color(0.60, 0.72, 0.86) if muted_mode else (accent.lightened(0.45) if icon_kind == "back" else Color(0.96, 0.99, 1.0))
			var ic_sz: Vector2 = Vector2(24, 24) if icon_kind == "back" else Vector2(18, 18)
			hb.add_child(VectorIcon.new(icon_kind, ic_col, ic_sz))

		_lbl = UiTheme.label(label_text, font_sz, Color(0.64, 0.76, 0.90) if muted_mode else Color(0.98, 0.99, 1.0), 4)
		_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(_lbl)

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
		var cut: float = minf(12.0, h * 0.28)
		var poly := Gfx.chamfer_poly(w, h, cut, 2.0, 0.0)
		var loop := poly.duplicate(); loop.append(poly[0])

		var bg: Color
		var bd: Color
		if muted_mode or disabled:
			bg = Color(0.05, 0.11, 0.24, 0.82)
			bd = Color(0.24, 0.44, 0.70, 0.56)
		else:
			var base_bg := Color(accent.r * 0.16 + 0.03, accent.g * 0.28 + 0.06, accent.b * 0.44 + 0.14, 0.94)
			bg = base_bg.lightened(0.16 if prs else (0.10 if hov else 0.0))
			bd = accent.lightened(0.25 if hov else 0.08)

		if not (muted_mode or disabled):
			draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.36 if hov else 0.22), 7.0 if hov else 5.0, true)
		draw_colored_polygon(poly, bg)
		if not (muted_mode or disabled):
			var sheen := PackedVector2Array([
				Vector2(2.0 + cut, 3.0),
				Vector2(w - 2.0 - cut, 3.0),
				Vector2(w - 4.0, h * 0.44),
				Vector2(4.0, h * 0.44),
			])
			draw_colored_polygon(sheen, Color(1.0, 1.0, 1.0, 0.11 if hov else 0.07))
		draw_polyline(loop, bd, 2.2 if not (muted_mode or disabled) else 1.5, true)


# =========================================================================
# BANNER HEADER TENGAH: LEADERBOARD & RIVAL BERMAHKOTA
# =========================================================================
class LbHeaderBanner extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(440, 62)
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
		row.add_theme_constant_override("separation", 9)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(row)

		row.add_child(VectorIcon.new("crown", GOLD, Vector2(32, 28), Color(1.0, 0.96, 0.74)))

		var l_main := UiTheme.label("LEADERBOARD", 26, Color(0.97, 0.99, 1.0), 6)
		LobbyKit.slant(l_main)
		l_main.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(l_main)

		var l_sub_t := UiTheme.label("& RIVAL", 26, GOLD, 6)
		LobbyKit.slant(l_sub_t)
		l_sub_t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(l_sub_t)

		var sub := UiTheme.label("PERINGKAT GLOBAL MUSIM AKTIF", 11, Color(0.86, 0.95, 1.0), 3)
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(sub)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 140.0 or h < 36.0:
			return
		var cx: float = w * 0.5
		var half_top: float = minf(w * 0.48, 286.0)
		var half_bot: float = half_top - 34.0
		var wing := PackedVector2Array([
			Vector2(cx - half_top, 4.0),
			Vector2(cx + half_top, 4.0),
			Vector2(cx + half_bot, h - 4.0),
			Vector2(cx - half_bot, h - 4.0),
		])
		draw_colored_polygon(wing, Color(0.03, 0.08, 0.22, 0.86))
		var top_glaze := PackedVector2Array([
			Vector2(cx - half_top + 6.0, 5.0),
			Vector2(cx + half_top - 6.0, 5.0),
			Vector2(cx + half_top - 16.0, h * 0.46),
			Vector2(cx - half_top + 16.0, h * 0.46),
		])
		draw_colored_polygon(top_glaze, Color(0.10, 0.46, 0.92, 0.22))

		var loop := wing.duplicate(); loop.append(wing[0])
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.24), 7.0, true)
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.92), 2.0, true)

		# Sayap miring emas-cyan kiri & kanan
		draw_line(Vector2(cx - half_top - 18.0, 12.0), Vector2(cx - half_bot - 12.0, h - 8.0), Color(GOLD.r, GOLD.g, GOLD.b, 0.88), 2.8, true)
		draw_line(Vector2(cx + half_top + 18.0, 12.0), Vector2(cx + half_bot + 12.0, h - 8.0), Color(GOLD.r, GOLD.g, GOLD.b, 0.88), 2.8, true)

		var ty: float = h - 13.0
		for i in range(4):
			var dx: float = float(i) * 7.0
			draw_line(Vector2(cx - half_bot + 18.0 + dx, ty + 4.0), Vector2(cx - half_bot + 24.0 + dx, ty - 3.0), Color(NEON.r, NEON.g, NEON.b, 0.72), 2.0, true)
			draw_line(Vector2(cx + half_bot - 18.0 - dx, ty + 4.0), Vector2(cx + half_bot - 24.0 - dx, ty - 3.0), Color(NEON.r, NEON.g, NEON.b, 0.72), 2.0, true)


# =========================================================================
# PROGRESS BAR NEON KUSTOM
# =========================================================================
class NeonProgressBar extends Control:
	var fill_col: Color = EMERALD
	var fill_end: Color = NEON
	var ratio: float = 0.0

	func _init(bar_h: float = 11.0, c_start: Color = EMERALD, c_end: Color = NEON) -> void:
		fill_col = c_start
		fill_end = c_end
		custom_minimum_size = Vector2(80, bar_h)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_progress(cur: float, max_v: float) -> void:
		ratio = clampf(cur / maxf(1.0, max_v), 0.0, 1.0)
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 10.0 or h < 5.0:
			return
		var cut: float = minf(4.5, h * 0.42)
		var track := Gfx.chamfer_poly(w, h, cut, 1.0, 0.0)
		var t_loop := track.duplicate(); t_loop.append(track[0])
		draw_colored_polygon(track, Color(0.02, 0.06, 0.16, 0.92))
		draw_polyline(t_loop, Color(fill_end.r, fill_end.g, fill_end.b, 0.46), 1.3, true)

		if ratio <= 0.005:
			return
		var fw: float = maxf(h * 0.8, (w - 4.0) * ratio)
		var fill_poly := PackedVector2Array([
			Vector2(2.0 + cut * 0.6, 2.0),
			Vector2(2.0 + fw, 2.0),
			Vector2(2.0 + fw, h - 2.0),
			Vector2(2.0 + cut * 0.6, h - 2.0),
			Vector2(2.0, h * 0.5),
		])
		draw_rect(Rect2(Vector2(2.0, 0.0), Vector2(fw, h)), Color(fill_col.r, fill_col.g, fill_col.b, 0.22), true)
		draw_colored_polygon(fill_poly, fill_col)
		draw_line(Vector2(4.0, 3.2), Vector2(maxf(5.0, fw - 1.0), 3.2), Color(1.0, 1.0, 1.0, 0.58), maxf(1.4, h * 0.16), true)
		var tip := Vector2(2.0 + fw - 1.0, h * 0.5)
		draw_circle(tip, h * 0.50, Color(fill_col.r, fill_col.g, fill_col.b, 0.40))
		draw_circle(tip, h * 0.24, Color(1.0, 1.0, 1.0, 0.90))


# =========================================================================
# STRIP RINGKASAN SEASON & PEMAIN (ARMOR EMAS + CYAN-MAGENTA)
# =========================================================================
class SeasonSummaryFrame extends PanelContainer:
	func _init() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 14
		emp.content_margin_right = 14
		emp.content_margin_top = 10
		emp.content_margin_bottom = 10
		add_theme_stylebox_override("panel", emp)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 30.0 or h < 20.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 14.0, 2.0, 0.0)
		var loop := poly.duplicate(); loop.append(poly[0])
		draw_colored_polygon(poly, Color(0.02, 0.07, 0.20, 0.84))
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.24), 7.0, true)
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.84), 2.0, true)

		# Armor sudut emas kiri atas
		var arm_tl := PackedVector2Array([
			Vector2(2.0, 32.0),
			Vector2(2.0, 16.0),
			Vector2(16.0, 2.0),
			Vector2(76.0, 2.0),
		])
		draw_polyline(arm_tl, Color(GOLD.r, GOLD.g, GOLD.b, 0.94), 3.4, true)

		# Aksen magenta kanan bawah
		var arm_br := PackedVector2Array([
			Vector2(maxf(w * 0.78, w - 190.0), h - 2.0),
			Vector2(w - 16.0, h - 2.0),
			Vector2(w - 2.0, h - 16.0),
			Vector2(w - 2.0, 16.0),
		])
		draw_polyline(arm_br, Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.34), 7.0, true)
		draw_polyline(arm_br, Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.92), 2.4, true)


# =========================================================================
# TAB SWITCHER HEKSAGONAL (LEADERBOARD / MISI / RIVAL / RIWAYAT)
# =========================================================================
class HexTabBtn extends Button:
	var accent: Color = NEON
	var is_active: bool = false
	var _lbl: Label = null

	func _init(txt: String, icon_kind: String, col: Color) -> void:
		accent = col
		custom_minimum_size = Vector2(0, 44)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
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

		hb.add_child(VectorIcon.new(icon_kind, col.lightened(0.28), Vector2(18, 18)))
		_lbl = UiTheme.label(txt, 14, Color(0.96, 0.99, 1.0), 4)
		LobbyKit.slant(_lbl)
		_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(_lbl)

		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func set_active(active: bool) -> void:
		is_active = active
		if _lbl != null:
			_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0) if active else Color(0.70, 0.82, 0.96))
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 20.0 or h < 12.0:
			return
		var hov: bool = is_hovered()
		var cut: float = 12.0
		var poly := PackedVector2Array([
			Vector2(cut, 2.0),
			Vector2(w - cut, 2.0),
			Vector2(w - 2.0, h * 0.5),
			Vector2(w - cut, h - 2.0),
			Vector2(cut, h - 2.0),
			Vector2(2.0, h * 0.5),
		])
		var loop := poly.duplicate(); loop.append(poly[0])

		if is_active:
			draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.38), 7.0, true)
			draw_colored_polygon(poly, Color(accent.r * 0.24 + 0.04, accent.g * 0.30 + 0.07, accent.b * 0.42 + 0.14, 0.96))
			# Rel cahaya atas menyala
			draw_line(Vector2(cut + 8.0, 3.0), Vector2(w - cut - 8.0, 3.0), Color(1.0, 1.0, 1.0, 0.88), 2.4, true)
			draw_polyline(loop, accent.lightened(0.24), 2.3, true)
		else:
			draw_colored_polygon(poly, Color(0.03, 0.09, 0.22, 0.88 if hov else 0.76))
			draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.65 if hov else 0.36), 1.6, true)


# =========================================================================
# BINGKAI UTAMA DAFTAR (HUD CYAN-KE-MAGENTA + VENT TECH)
# =========================================================================
class HexOuterFrame extends PanelContainer:
	func _init() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 14
		emp.content_margin_right = 14
		emp.content_margin_top = 12
		emp.content_margin_bottom = 14
		add_theme_stylebox_override("panel", emp)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 40.0 or h < 40.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 16.0, 2.5, 0.0)
		var loop := poly.duplicate(); loop.append(poly[0])
		draw_colored_polygon(poly, Color(0.02, 0.07, 0.20, 0.82))
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.24), 8.0, true)
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.84), 2.2, true)

		var bl_acc := PackedVector2Array([
			Vector2(2.5, h - 52.0),
			Vector2(2.5, h - 18.5),
			Vector2(18.5, h - 2.5),
			Vector2(minf(220.0, w * 0.24), h - 2.5),
		])
		draw_polyline(bl_acc, Color(AQUA.r, AQUA.g, AQUA.b, 0.38), 6.5, true)
		draw_polyline(bl_acc, Color(0.46, 0.96, 1.0, 0.96), 2.6, true)

		var br_acc := PackedVector2Array([
			Vector2(maxf(w * 0.72, w - 260.0), h - 2.5),
			Vector2(w - 18.5, h - 2.5),
			Vector2(w - 2.5, h - 18.5),
			Vector2(w - 2.5, maxf(h * 0.56, h - 110.0)),
		])
		draw_polyline(br_acc, Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.38), 8.5, true)
		draw_polyline(br_acc, Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.96), 2.8, true)

		for i in range(4):
			var vx: float = w - 82.0 + float(i) * 12.0
			draw_line(Vector2(vx, h - 3.0), Vector2(vx + 7.0, h - 10.0), Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.76), 2.2, true)


# =========================================================================
# MEDALI PERINGKAT HEKSAGON (#1 EMAS BERMAHKOTA / #2 PERAK / #3 PERUNGGU / #4+ CYAN)
# =========================================================================
class HexRankBadge extends Control:
	var rank_num: int = 1
	var badge_text: String = ""
	var accent: Color = NEON

	func _init(rk: int, custom_txt: String = "", custom_col: Color = Color(0, 0, 0, 0)) -> void:
		rank_num = rk
		badge_text = custom_txt if custom_txt != "" else ("#%d" % rk)
		if custom_col.a > 0.01:
			accent = custom_col
		elif rk == 1:
			accent = GOLD
		elif rk == 2:
			accent = SILVER
		elif rk == 3:
			accent = BRONZE
		else:
			accent = NEON

		custom_minimum_size = Vector2(50, 48)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

		var cc := CenterContainer.new()
		cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(cc)

		var fs: int = 15 if badge_text.length() <= 3 else 11
		var lb := UiTheme.label(badge_text, fs, Color(1.0, 0.99, 0.92) if rk <= 3 else Color(0.92, 0.98, 1.0), 4)
		LobbyKit.slant(lb)
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cc.add_child(lb)

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.45
		var hex := Gfx.hex_poly(c, r, -30.0)
		var loop := hex.duplicate(); loop.append(hex[0])

		draw_circle(c, r * 1.15, Color(accent.r, accent.g, accent.b, 0.24 if rank_num <= 3 else 0.14))
		draw_colored_polygon(hex, Color(accent.r * 0.28 + 0.03, accent.g * 0.26 + 0.04, accent.b * 0.30 + 0.08, 0.96))
		draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.42), 5.0, true)
		draw_polyline(loop, accent.lightened(0.26), 2.2, true)
		if rank_num == 1 and badge_text.begins_with("#"):
			Gfx.draw_crown(self, Vector2(c.x, 7.0), 6.2, GOLD, Color(1.0, 0.98, 0.78))


# =========================================================================
# MEDALI IKON HEKSAGON UNTUK TAB MISI & RIVAL
# =========================================================================
class HexIconBadge extends Control:
	var kind: String = "clipboard"
	var accent: Color = NEON

	func _init(icon_kind: String, col: Color, sz: Vector2 = Vector2(46, 46)) -> void:
		kind = icon_kind
		accent = col
		custom_minimum_size = sz
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.44
		var hex := Gfx.hex_poly(c, r, -30.0)
		var loop := hex.duplicate(); loop.append(hex[0])
		draw_circle(c, r * 1.12, Color(accent.r, accent.g, accent.b, 0.16))
		draw_colored_polygon(hex, Color(accent.r * 0.24 + 0.03, accent.g * 0.24 + 0.04, accent.b * 0.30 + 0.08, 0.95))
		draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.36), 4.8, true)
		draw_polyline(loop, accent.lightened(0.24), 2.0, true)
		var ir: float = r * 0.52
		var ic := Color(1.0, 0.99, 0.95)
		if kind == "swords":
			Gfx.draw_swords(self, c, ir, ic)
		elif kind == "clipboard":
			Gfx.draw_clipboard(self, c, ir, ic)
		elif kind == "trophy":
			Gfx.draw_trophy(self, c, ir, ic)
		else:
			Gfx.draw_star5(self, c, ir, ic)


# =========================================================================
# KARTU BARIS CHAMFERED CYBER-GLASS
# =========================================================================
class CyberRowFrame extends PanelContainer:
	var border_col: Color = NEON
	var glow_strong: bool = false

	func _init(bd_col: Color, strong: bool = false, min_h: float = 66.0) -> void:
		border_col = bd_col
		glow_strong = strong
		custom_minimum_size = Vector2(0, min_h)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 12
		emp.content_margin_right = 12
		emp.content_margin_top = 8
		emp.content_margin_bottom = 8
		add_theme_stylebox_override("panel", emp)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 24.0 or h < 16.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 11.0, 1.5, 0.0)
		var loop := poly.duplicate(); loop.append(poly[0])
		var bg := Color(border_col.r * 0.14 + 0.03, border_col.g * 0.14 + 0.06, border_col.b * 0.18 + 0.14, 0.92) if glow_strong else Color(0.03, 0.09, 0.22, 0.85)
		draw_colored_polygon(poly, bg)
		draw_line(Vector2(16.0, 2.5), Vector2(w - 16.0, 2.5), Color(border_col.r, border_col.g, border_col.b, 0.34), 1.5, true)
		draw_polyline(loop, Color(border_col.r, border_col.g, border_col.b, 0.32 if glow_strong else 0.18), 5.5, true)
		draw_polyline(loop, Color(border_col.r, border_col.g, border_col.b, 0.94 if glow_strong else 0.66), 1.8, true)


# =========================================================================
# PIL STAT CHAMFERED KANAN (LP · W/M · XP)
# =========================================================================
class StatCapsule extends PanelContainer:
	var accent: Color = GOLD

	func _init(col: Color, pad_x: int = 12) -> void:
		accent = col
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = pad_x
		emp.content_margin_right = pad_x
		emp.content_margin_top = 5
		emp.content_margin_bottom = 5
		add_theme_stylebox_override("panel", emp)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 12.0 or h < 12.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 8.0, 1.5, 0.0)
		var loop := poly.duplicate(); loop.append(poly[0])
		draw_colored_polygon(poly, Color(0.04, 0.10, 0.24, 0.92))
		draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.24), 4.0, true)
		draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.78), 1.5, true)


# =========================================================================
# LIFECYCLE & LAYOUT UTAMA
# =========================================================================
func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_connect_client()
	_build_ui()
	refresh_all()

func _connect_client() -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc == null:
		return
	if rc.has_signal("leaderboard_loaded") and not rc.leaderboard_loaded.is_connected(_on_lb_loaded):
		rc.leaderboard_loaded.connect(_on_lb_loaded)
	if rc.has_signal("missions_loaded") and not rc.missions_loaded.is_connected(_on_missions_loaded):
		rc.missions_loaded.connect(_on_missions_loaded)
	if rc.has_signal("mission_claimed") and not rc.mission_claimed.is_connected(_on_mission_claimed):
		rc.mission_claimed.connect(_on_mission_claimed)
	if rc.has_signal("sync_completed") and not rc.sync_completed.is_connected(_on_sync_completed):
		rc.sync_completed.connect(_on_sync_completed)

func _build_ui() -> void:
	# 1. HEADER CYBER-ESPORTS (KEMBALI · BANNER LEADERBOARD & RIVAL · SYNC)
	var head := HBoxContainer.new()
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 10)
	add_child(head)

	var back_btn := CyberActionBtn.new("KEMBALI", NEON, "back", Vector2(138, 46), 14, false)
	back_btn.pressed.connect(func(): back_requested.emit())
	head.add_child(back_btn)

	head.add_child(LbHeaderBanner.new())

	var sync_b := CyberActionBtn.new("SYNC", NEON, "refresh", Vector2(118, 46), 14, false)
	sync_b.pressed.connect(func():
		var rc: Node = get_node_or_null("/root/RankingClient")
		if rc != null:
			if _status_lbl != null:
				_status_lbl.text = "Menyinkronkan ke server ranking..."
			if rc.has_method("flush_queue"):
				rc.flush_queue()
			if rc.has_method("fetch_leaderboard"):
				rc.fetch_leaderboard(100)
			if rc.has_method("fetch_missions"):
				rc.fetch_missions()
	)
	head.add_child(sync_b)

	# 2. STRIP RINGKASAN SEASON & PEMAIN
	var info_card := SeasonSummaryFrame.new()
	add_child(info_card)

	var info_vb := VBoxContainer.new()
	info_vb.add_theme_constant_override("separation", 6)
	info_card.add_child(info_vb)

	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 8)
	r1.alignment = BoxContainer.ALIGNMENT_CENTER
	info_vb.add_child(r1)

	r1.add_child(VectorIcon.new("hexstar", GOLD, Vector2(20, 20)))

	_season_lbl = UiTheme.label("Season: S1-2026", 14, GOLD, 3)
	_season_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_season_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	LobbyKit.slant(_season_lbl)
	r1.add_child(_season_lbl)

	_status_lbl = UiTheme.label("Data lokal siap · Klik SYNC untuk memperbarui", 11, Color(0.68, 0.92, 1.0), 2)
	r1.add_child(_status_lbl)

	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 10)
	info_vb.add_child(r2)

	_me_lbl = UiTheme.label("Tier: Rookie C · 100 LP · XP: 0", 14, Color(0.98, 0.99, 1.0), 3)
	_me_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_me_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r2.add_child(_me_lbl)

	_next_tier_lbl = UiTheme.label("Target berikutnya: memuat...", 12, EMERALD, 2)
	r2.add_child(_next_tier_lbl)

	_tier_prog_bar = NeonProgressBar.new(10.0, EMERALD, NEON)
	info_vb.add_child(_tier_prog_bar)

	# 3. TAB SWITCHER HEKSAGONAL (LEADERBOARD | MISI HARIAN | RIVAL | RIWAYAT)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	add_child(tabs)

	_tab_lb_btn = HexTabBtn.new("LEADERBOARD", "trophy", NEON)
	_tab_lb_btn.pressed.connect(func(): _set_tab("lb"))
	tabs.add_child(_tab_lb_btn)

	_tab_mis_btn = HexTabBtn.new("MISI HARIAN", "clipboard", EMERALD)
	_tab_mis_btn.pressed.connect(func(): _set_tab("missions"))
	tabs.add_child(_tab_mis_btn)

	_tab_riv_btn = HexTabBtn.new("RIVAL (H2H)", "swords", BRONZE)
	_tab_riv_btn.pressed.connect(func(): _set_tab("rivals"))
	tabs.add_child(_tab_riv_btn)

	_tab_hist_btn = HexTabBtn.new("RIWAYAT", "clock", PURPLE)
	_tab_hist_btn.pressed.connect(func(): _set_tab("history"))
	tabs.add_child(_tab_hist_btn)

	# 4. AREA DAFTAR SCROLLABLE BERBINGKAI HUD HEKSAGONAL CYAN-MAGENTA
	var list_card := HexOuterFrame.new()
	add_child(list_card)

	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_card.add_child(sc)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 8)
	sc.add_child(_list_box)

func _set_tab(t: String) -> void:
	_active_tab = t
	_render_active_tab()

func refresh_all() -> void:
	_connect_client()
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null:
		if "active_season" in rc and _season_lbl != null:
			var st: String = String(rc.active_season_title).strip_edges() if ("active_season_title" in rc) else ""
			if st != "":
				_season_lbl.text = "Season: %s (%s)" % [st, String(rc.active_season)]
			else:
				_season_lbl.text = "Season Aktif: %s" % String(rc.active_season)
		_update_me_label()
		if rc.has_method("get_merged_leaderboard"):
			_last_lb_rows = rc.call("get_merged_leaderboard") as Array
		elif "cached_leaderboard" in rc and rc.cached_leaderboard is Array:
			_last_lb_rows = rc.cached_leaderboard
		if "daily_missions" in rc and rc.daily_missions is Array:
			_last_missions = rc.daily_missions
		if "rivals_local" in rc and rc.rivals_local is Dictionary:
			var arr: Array = []
			for k in rc.rivals_local.keys():
				if rc.rivals_local[k] is Dictionary:
					arr.append(rc.rivals_local[k])
			_last_rivals = arr
		if "match_history_local" in rc and rc.match_history_local is Array:
			_last_history = rc.match_history_local
		var is_fresh: bool = rc.has_method("is_data_fresh") and bool(rc.call("is_data_fresh", 45))
		if is_fresh:
			if _status_lbl != null:
				_status_lbl.text = "Data siap (tersinkron saat startup)"
		else:
			if rc.has_method("fetch_leaderboard"):
				rc.fetch_leaderboard(100)
			if rc.has_method("fetch_missions"):
				rc.fetch_missions()
	_render_active_tab()

func _on_lb_loaded(ok: bool, data: Dictionary) -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and rc.has_method("get_merged_leaderboard"):
		_last_lb_rows = rc.call("get_merged_leaderboard") as Array
	elif data.has("leaderboard") and data["leaderboard"] is Array:
		_last_lb_rows = data["leaderboard"]
	if data.has("season") and data["season"] is Dictionary and _season_lbl != null:
		var s: Dictionary = data["season"] as Dictionary
		_season_lbl.text = "Season: %s (%s)" % [String(s.get("title", "Season")), String(s.get("season_id", ""))]
	if data.has("rivals") and data["rivals"] is Array and not (data["rivals"] as Array).is_empty():
		_last_rivals = data["rivals"]
	if _status_lbl != null:
		_status_lbl.text = "Leaderboard tersinkron ke server" if ok else "Menampilkan cache lokal (offline / belum tersinkron)"
	_update_me_label()
	if _active_tab in ["lb", "rivals"]:
		_render_active_tab()

func _on_missions_loaded(ok: bool, missions: Array, day_key: String) -> void:
	_last_missions = missions
	if _status_lbl != null:
		_status_lbl.text = "Misi Harian (%s) diperbarui" % day_key if ok else "Misi Harian lokal (%s)" % day_key
	if _active_tab == "missions":
		_render_active_tab()

func _on_mission_claimed(ok: bool, mission_id: String, rxp: int, rrp: int) -> void:
	if _status_lbl != null:
		_status_lbl.text = ("Hadiah misi %s diklaim (+%d XP, +%d LP)!" % [mission_id, rxp, rrp]) if ok else "Gagal mengklaim hadiah misi"
	_update_me_label()
	_render_active_tab()

func _on_sync_completed(ok: bool, info: Dictionary) -> void:
	if _status_lbl != null:
		if ok:
			_status_lbl.text = "Hasil pertandingan berhasil dikirim ke server ranking"
		else:
			var p: int = int(info.get("pending", 0))
			_status_lbl.text = "Tersimpan lokal (%d antrean menunggu koneksi)" % p
	_update_me_label()

func _update_me_label() -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and _me_lbl != null:
		var q_cnt: int = rc.pending_queue.size() if ("pending_queue" in rc and rc.pending_queue is Array) else 0
		var lv_n: int = int(rc.get_player_level()) if rc.has_method("get_player_level") else 1
		_me_lbl.text = "%s · Lv.%d · %s (%d LP) · XP: %d · Antrean: %d" % [
			String(rc.nickname), lv_n, rc.format_tier_badge(String(rc.tier)), int(rc.rank_points), int(rc.local_xp), q_cnt
		]
		if rc.has_method("next_tier_info"):
			var nti: Dictionary = rc.next_tier_info(int(rc.rank_points))
			if _tier_prog_bar != null:
				_tier_prog_bar.set_progress(float(nti.get("ratio", 0.0)), 1.0)
			if _next_tier_lbl != null:
				if bool(nti.get("is_max", false)):
					_next_tier_lbl.text = "Puncak Rank Tercapai: LEGENDARY (%d LP)" % int(rc.rank_points)
				else:
					var next_t: String = String(nti.get("next_tier", ""))
					var rem_rp: int = int(nti.get("remaining_rp", 0))
					var next_b: String = str(rc.tier_badge(next_t)) + " " if rc.has_method("tier_badge") else ""
					_next_tier_lbl.text = "Target berikutnya: %s%s (+%d LP lagi)" % [next_b, next_t, rem_rp]

func _render_active_tab() -> void:
	if _tab_lb_btn != null:
		_tab_lb_btn.set_active(_active_tab == "lb")
	if _tab_mis_btn != null:
		_tab_mis_btn.set_active(_active_tab == "missions")
	if _tab_riv_btn != null:
		_tab_riv_btn.set_active(_active_tab == "rivals")
	if _tab_hist_btn != null:
		_tab_hist_btn.set_active(_active_tab == "history")

	if _list_box == null:
		return
	for ch in _list_box.get_children():
		ch.queue_free()

	if _active_tab == "lb":
		_render_leaderboard()
	elif _active_tab == "missions":
		_render_missions()
	elif _active_tab == "rivals":
		_render_rivals()
	else:
		_render_history()

func _render_leaderboard() -> void:
	if _last_lb_rows.is_empty():
		var empty_l := UiTheme.label("Belum ada data peringkat global di season ini.", 14, Color(0.65, 0.76, 0.92), 3)
		_list_box.add_child(empty_l)
		return
	var rc_me: Node = get_node_or_null("/root/RankingClient")
	var my_pid: String = String(rc_me.player_id) if (rc_me != null and "player_id" in rc_me) else ""
	for i in range(_last_lb_rows.size()):
		var r: Variant = _last_lb_rows[i]
		if not (r is Dictionary):
			continue
		var d: Dictionary = r as Dictionary
		var rank_num: int = int(d.get("rank", i + 1))
		var row_pid: String = String(d.get("player_id", "")).strip_edges()
		var is_ai: bool = bool(d.get("is_ai", false)) or row_pid.begins_with("ai-bot-")
		var is_me: bool = (my_pid != "" and row_pid == my_pid)
		var nm: String = String(d.get("nickname", row_pid if row_pid != "" else "Player"))
		var tr: String = String(d.get("tier", "Rookie C"))
		var rp: int = int(d.get("rank_points", 100))
		var w: int = int(d.get("wins", 0))
		var m_cnt: int = int(d.get("matches_played", 0))
		var xp: int = int(d.get("total_xp", 0))
		var m_idx: int = CyberPageKit.major_index_for_rp(rp)

		var row_col: Color = GOLD if (rank_num == 1 or is_me) else (SILVER if rank_num == 2 else (BRONZE if rank_num == 3 else (PURPLE if is_ai else NEON)))
		var card := CyberRowFrame.new(row_col, rank_num <= 3 or is_me, 66.0)
		_list_box.add_child(card)

		var hb := HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 12)
		card.add_child(hb)

		# 1. Medali Peringkat Heksagon
		hb.add_child(HexRankBadge.new(rank_num))

		# 2. Avatar Bingkai Neon
		var av_id: String = String(d.get("avatar_id", "av_01"))
		var fr_id: String = String(d.get("frame_id", "cyan"))
		var av_ring := PanelContainer.new()
		av_ring.custom_minimum_size = Vector2(44, 44)
		av_ring.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var av_sb := StyleBoxFlat.new()
		av_sb.bg_color = Color(0.05, 0.10, 0.22)
		av_sb.set_corner_radius_all(22)
		av_sb.border_color = AvatarCatalog.frame_color(fr_id)
		av_sb.set_border_width_all(2)
		av_ring.add_theme_stylebox_override("panel", av_sb)
		hb.add_child(av_ring)
		var av_tex := TextureRect.new()
		av_tex.texture = AvatarCatalog.load_avatar(av_id)
		av_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		av_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		av_ring.add_child(av_tex)

		# 3. Emblem Rank PNG
		var emb_ico := TextureRect.new()
		emb_ico.texture = CyberPageKit.rank_texture(m_idx)
		emb_ico.custom_minimum_size = Vector2(40, 40)
		emb_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		emb_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hb.add_child(emb_ico)

		# 4. Nama & Tier
		var nv := VBoxContainer.new()
		nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nv.alignment = BoxContainer.ALIGNMENT_CENTER
		nv.add_theme_constant_override("separation", 1)
		hb.add_child(nv)

		var nm_display: String = ("%s  ★ KAMU" % nm) if is_me else nm
		var nm_col: Color = GOLD if is_me else Color(0.98, 0.99, 1.0)
		var name_l := UiTheme.label(nm_display, 16, nm_col, 4)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		nv.add_child(name_l)

		var role_txt: String = "  ·  BOT RANKED" if is_ai else ("  ·  AKUN KAMU" if is_me else "")
		var tier_l := UiTheme.label("%s  ·  %d★%s" % [tr, m_idx + 1, role_txt], 12, row_col.lightened(0.20), 2)
		tier_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		nv.add_child(tier_l)

		# 5. Pil Statistik Kanan
		var cap := StatCapsule.new(row_col, 12)
		hb.add_child(cap)
		var sv := VBoxContainer.new()
		sv.alignment = BoxContainer.ALIGNMENT_CENTER
		sv.add_theme_constant_override("separation", 0)
		cap.add_child(sv)

		var rp_l := UiTheme.label("%d LP" % rp, 14, GOLD, 3)
		LobbyKit.slant(rp_l)
		sv.add_child(rp_l)
		var rchg: int = int(d.get("rank_change", 0))
		var chg_txt: String = ("  ·  ▲+%d" % rchg) if rchg > 0 else (("  ·  ▼%d" % absi(rchg)) if rchg < 0 else "")
		var sub_col: Color = EMERALD if rchg > 0 else (CRIMSON.lightened(0.15) if rchg < 0 else Color(0.72, 0.92, 1.0))
		sv.add_child(UiTheme.label("%dW/%dM · %d XP%s" % [w, m_cnt, xp, chg_txt], 11, sub_col, 2))

func _render_missions() -> void:
	if _last_missions.is_empty():
		var empty_l := UiTheme.label("Belum ada misi harian untuk hari ini.", 14, Color(0.65, 0.76, 0.92), 3)
		_list_box.add_child(empty_l)
		return
	for m in _last_missions:
		if not (m is Dictionary):
			continue
		var d: Dictionary = m as Dictionary
		var mid: String = String(d.get("mission_id", ""))
		var title: String = String(d.get("title", "Misi"))
		var prog: int = int(d.get("progress", 0))
		var tgt: int = maxi(1, int(d.get("target", 1)))
		var rxp: int = int(d.get("reward_xp", 50))
		var rrp: int = int(d.get("reward_rp", 15))
		var claimed: bool = int(d.get("claimed", 0)) == 1
		var done: bool = prog >= tgt
		var ready: bool = done and not claimed

		var card := CyberRowFrame.new(EMERALD if ready else NEON, ready, 72.0)
		_list_box.add_child(card)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(hb)

		hb.add_child(HexIconBadge.new("clipboard", EMERALD if done else NEON, Vector2(46, 46)))

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 5)
		hb.add_child(vb)

		var tl := UiTheme.label(title, 15, Color(1.0, 1.0, 1.0), 4)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		vb.add_child(tl)

		var m_bar := NeonProgressBar.new(11.0, AQUA if done else NEON, NEON)
		m_bar.set_progress(float(mini(prog, tgt)), float(tgt))
		vb.add_child(m_bar)

		# Chip hadiah koin bintang
		var rew_cap := StatCapsule.new(NEON, 10)
		hb.add_child(rew_cap)
		var rhb := HBoxContainer.new()
		rhb.alignment = BoxContainer.ALIGNMENT_CENTER
		rhb.add_theme_constant_override("separation", 6)
		rew_cap.add_child(rhb)
		rhb.add_child(VectorIcon.new("coin_star", GOLD, Vector2(24, 24)))
		var rtv := VBoxContainer.new()
		rtv.add_theme_constant_override("separation", -1)
		rhb.add_child(rtv)
		rtv.add_child(UiTheme.label("+%d XP" % rxp, 12, Color(1.0, 1.0, 1.0), 2))
		rtv.add_child(UiTheme.label("+%d LP" % rrp, 10, Color(0.58, 0.94, 1.0), 2))

		if claimed:
			var cl_b := CyberActionBtn.new("DIKLAIM", Color(0.24, 0.44, 0.70), "check", Vector2(114, 42), 13, true)
			cl_b.disabled = true
			hb.add_child(cl_b)
		elif done:
			var mid_cap: String = mid
			var claim_b := CyberActionBtn.new("KLAIM", EMERALD, "check", Vector2(114, 42), 13, false)
			claim_b.pressed.connect(func():
				var rc: Node = get_node_or_null("/root/RankingClient")
				if rc != null and rc.has_method("claim_mission"):
					rc.claim_mission(mid_cap)
			)
			hb.add_child(claim_b)
		else:
			var pr_b := CyberActionBtn.new("%d / %d" % [prog, tgt], Color(0.24, 0.44, 0.70), "", Vector2(114, 42), 13, true)
			pr_b.disabled = true
			hb.add_child(pr_b)

func _render_rivals() -> void:
	if _last_rivals.is_empty():
		var empty_l := UiTheme.label("Belum ada rekam jejak pertemuan (head-to-head) dengan player lain.", 14, Color(0.65, 0.76, 0.92), 3)
		_list_box.add_child(empty_l)
		return
	for rv in _last_rivals:
		if not (rv is Dictionary):
			continue
		var d: Dictionary = rv as Dictionary
		var opp_nm: String = String(d.get("opponent_name", d.get("opponent_id", "Rival")))
		var w: int = int(d.get("wins", 0))
		var l: int = int(d.get("losses", 0))
		var k_on: int = int(d.get("kills_on_opp", 0))
		var d_by: int = int(d.get("deaths_by_opp", 0))

		var card := CyberRowFrame.new(BRONZE, w > l, 64.0)
		_list_box.add_child(card)
		var hb := HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 12)
		card.add_child(hb)

		hb.add_child(HexIconBadge.new("swords", BRONZE, Vector2(46, 46)))

		var nm_l := UiTheme.label("vs %s" % opp_nm, 16, Color(0.98, 0.99, 1.0), 4)
		nm_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		nm_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(nm_l)

		var cap := StatCapsule.new(GOLD if w >= l else CRIMSON, 12)
		hb.add_child(cap)
		var rec_l := UiTheme.label("W %d - L %d  ·  K %d / D %d" % [w, l, k_on, d_by], 13, GOLD, 3)
		cap.add_child(rec_l)

func _render_history() -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and "match_history_local" in rc and rc.match_history_local is Array:
		_last_history = rc.match_history_local
	if _last_history.is_empty():
		var empty_l := UiTheme.label("Belum ada riwayat pertandingan tercatat.", 14, Color(0.65, 0.76, 0.92), 3)
		_list_box.add_child(empty_l)
		return
	for item in _last_history:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item as Dictionary
		var won: bool = bool(d.get("won", false))
		var mode_s: String = String(d.get("mode", "tdm")).to_upper()
		var map_s: String = String(d.get("map_id", "island"))
		var xp_d: int = int(d.get("xp_delta", 0))
		var rp_d: int = int(d.get("rp_delta", 0))
		var vp_d: int = int(d.get("vp_delta", 0))
		var k_n: int = int(d.get("kills", 0))
		var b_n: int = int(d.get("bases_destroyed", 0))
		var is_mvp: bool = bool(d.get("mvp", false))

		var res_col: Color = EMERALD if won else CRIMSON
		var card := CyberRowFrame.new(res_col, won, 66.0)
		_list_box.add_child(card)
		var hb := HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 12)
		card.add_child(hb)

		hb.add_child(HexRankBadge.new(0, "WIN" if won else "LOSS", res_col))

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 2)
		hb.add_child(vb)

		var title_s: String = "%s · %s%s" % [mode_s, map_s, "  ★ MVP" if is_mvp else ""]
		var tl := UiTheme.label(title_s, 15, Color(1.0, 1.0, 1.0), 4)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		vb.add_child(tl)

		var sub_s: String = "K %d · Markas %d" % [k_n, b_n]
		var sl := UiTheme.label(sub_s, 12, Color(0.74, 0.88, 1.0), 2)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		vb.add_child(sl)

		var cap := StatCapsule.new(GOLD if won else CRIMSON, 12)
		hb.add_child(cap)
		var delta_s: String = "+%d XP · %s%d LP · +%d VP" % [xp_d, "+" if rp_d >= 0 else "", rp_d, vp_d]
		cap.add_child(UiTheme.label(delta_s, 12, GOLD, 2))

func open_missions_tab() -> void:
	_set_tab("missions")
	refresh_all()
