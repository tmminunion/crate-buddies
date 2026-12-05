extends VBoxContainer
# MissionsPage.gd — Halaman Battle Pass & Misi Harian AAA Cyber-Esports:
# - Header: tombol KEMBALI cyan ber-chevron, banner trapezoid BATTLE PASS & MISI bermahkota emas, pil Reset Timer, KLAIM SEMUA & REFRESH
# - Atas: Track horizontal SEASON BATTLE PASS berbingkai cyan-ke-magenta, panah < >, kartu hero Level emas + bar XP neon + 8 kartu tier chamfered dengan lencana oktagon & pil status vektor
# - Bawah: Panel MISI HARIAN AKTIF berbingkai HUD cyan-ke-magenta dengan tab sudut atas, baris misi berikon neon, progress bar aqua bercahaya, chip koin bintang 3D emas (+XP/+LP), & tombol KLAIM

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")

const NEON: Color = Color(0.16, 0.88, 1.0)
const AQUA: Color = Color(0.14, 0.98, 0.92)
const GOLD: Color = Color(1.0, 0.80, 0.16)
const AMBER: Color = Color(1.0, 0.62, 0.10)
const EMERALD: Color = Color(0.16, 0.96, 0.60)
const MAGENTA: Color = Color(0.88, 0.24, 1.0)
const CRIMSON: Color = Color(0.98, 0.28, 0.42)
const ELECTRIC_BLUE: Color = Color(0.12, 0.56, 1.0)

signal back_requested

var _daily_reset_pill: ClockPill = null
var _claim_all_btn: CyberActionBtn = null
var _pass_lv_lbl: Label = null
var _pass_xp_lbl: Label = null
var _bp_bar: NeonProgressBar = null
var _timer_lbl: Label = null
var _bp_scroll: ScrollContainer = null
var _bp_nodes_row: HBoxContainer = null
var _missions_hdr_lbl: Label = null
var _missions_reset_pill: ClockPill = null
var _status_lbl: Label = null
var _list_scroll: ScrollContainer = null
var _list_box: VBoxContainer = null
var _countdown_timer: Timer = null
var _last_missions: Array = []
var _claiming_all: bool = false

const BP_TIER_STYLE: Array = [
	{"kind": "star",   "tag": "2x KLAIM",  "col": Color(0.18, 0.84, 1.0)},
	{"kind": "tri",    "tag": "3x KLAIM",  "col": Color(0.16, 0.96, 0.60)},
	{"kind": "star",   "tag": "3x KLAIM",  "col": Color(1.0, 0.80, 0.16)},
	{"kind": "shield", "tag": "3x KLAIM",  "col": Color(0.96, 0.50, 0.14)},
	{"kind": "star",   "tag": "1.0x KLAIM","col": Color(0.98, 0.26, 0.42)},
	{"kind": "gem",    "tag": "5x KLAIM",  "col": Color(0.20, 0.88, 1.0)},
	{"kind": "gem",    "tag": "5x KLAIM",  "col": Color(0.76, 0.34, 1.0)},
	{"kind": "crown",  "tag": "10x KLAIM", "col": Color(1.0, 0.82, 0.18)},
]


# =========================================================================
# HELPER VEKTOR LOKAL (Aman diakses dari semua inner class tanpa class_name)
# =========================================================================
class Gfx:
	static func chamfer_poly(w: float, h: float, cut: float, inset: float = 2.0, top_pad: float = 0.0) -> PackedVector2Array:
		var c: float = minf(cut, minf(w, h) * 0.35)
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
		# Faset terang di tengah-kiri untuk kesan 3D metalik
		var facet := PackedVector2Array([
			Vector2(center.x, top_y),
			Vector2(center.x + hw * 0.40, mid_y),
			Vector2(center.x, bot_y),
			Vector2(center.x - hw * 0.40, mid_y),
		])
		canvas.draw_colored_polygon(facet, Color(hi_col.r, hi_col.g, hi_col.b, 0.52))
		# Garis dasar mahkota
		canvas.draw_line(
			Vector2(center.x - hw * 0.78, bot_y + r * 0.14),
			Vector2(center.x + hw * 0.78, bot_y + r * 0.14),
			hi_col,
			maxf(1.6, r * 0.16),
			true
		)
		# Permata puncak
		canvas.draw_circle(Vector2(center.x, top_y), maxf(1.3, r * 0.11), hi_col)
		canvas.draw_circle(Vector2(center.x - hw, top_y + r * 0.28), maxf(1.1, r * 0.09), hi_col)
		canvas.draw_circle(Vector2(center.x + hw, top_y + r * 0.28), maxf(1.1, r * 0.09), hi_col)

	static func draw_check(canvas: CanvasItem, center: Vector2, r: float, col: Color, width: float = 2.4) -> void:
		var p1: Vector2 = center + Vector2(-r * 0.66, r * 0.04)
		var p2: Vector2 = center + Vector2(-r * 0.14, r * 0.56)
		var p3: Vector2 = center + Vector2(r * 0.72, -r * 0.52)
		canvas.draw_line(p1, p2, col, width, true)
		canvas.draw_line(p2, p3, col, width, true)

	static func draw_clock(canvas: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		canvas.draw_arc(center, r * 0.88, 0.0, TAU, 22, col, 1.8, true)
		canvas.draw_line(center, center + Vector2(0.0, -r * 0.50), col, 1.8, true)
		canvas.draw_line(center, center + Vector2(r * 0.40, r * 0.22), col, 1.8, true)
		canvas.draw_circle(center, 1.5, col)

	static func draw_lock(canvas: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		var bw: float = r * 1.12
		var bh: float = r * 0.86
		var body_rect := Rect2(Vector2(center.x - bw * 0.5, center.y - r * 0.08), Vector2(bw, bh))
		canvas.draw_arc(
			Vector2(center.x, center.y - r * 0.14),
			r * 0.38,
			PI,
			TAU,
			14,
			col,
			1.8,
			true
		)
		canvas.draw_rect(body_rect, Color(col.r, col.g, col.b, 0.25), true)
		canvas.draw_rect(body_rect, col, false, 1.6)
		canvas.draw_circle(Vector2(center.x, center.y + r * 0.34), maxf(1.2, r * 0.14), col)

	static func draw_refresh(canvas: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		var rad: float = r * 0.78
		canvas.draw_arc(center, rad, -PI * 0.82, PI * 0.72, 20, col, 2.2, true)
		# Kepala panah atas kanan
		var tip: Vector2 = center + Vector2(cos(-PI * 0.82), sin(-PI * 0.82)) * rad
		var head := PackedVector2Array([
			tip + Vector2(-r * 0.14, -r * 0.30),
			tip + Vector2(r * 0.34, -r * 0.04),
			tip + Vector2(-r * 0.16, r * 0.24),
		])
		canvas.draw_colored_polygon(head, col)
		# Kepala panah bawah
		var tip2: Vector2 = center + Vector2(cos(PI * 0.72), sin(PI * 0.72)) * rad
		canvas.draw_circle(tip2, 1.6, col)

	static func draw_clipboard(canvas: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		var bw: float = r * 1.24
		var bh: float = r * 1.56
		var rect := Rect2(center - Vector2(bw * 0.5, bh * 0.45), Vector2(bw, bh))
		canvas.draw_rect(rect, Color(col.r, col.g, col.b, 0.18), true)
		canvas.draw_rect(rect, col, false, 1.8)
		# Penjepit atas
		var clip := Rect2(Vector2(center.x - bw * 0.26, rect.position.y - r * 0.18), Vector2(bw * 0.52, r * 0.32))
		canvas.draw_rect(clip, col, true)
		# 3 baris checklist
		for i in range(3):
			var yy: float = rect.position.y + bh * (0.34 + float(i) * 0.22)
			canvas.draw_circle(Vector2(rect.position.x + bw * 0.24, yy), 1.5, col)
			canvas.draw_line(
				Vector2(rect.position.x + bw * 0.40, yy),
				Vector2(rect.position.x + bw * 0.80, yy),
				col,
				1.6,
				true
			)

	static func draw_double_chevron(canvas: CanvasItem, center: Vector2, r: float, dir: float, col: Color) -> void:
		# dir = -1.0 untuk kiri («), +1.0 untuk kanan (»)
		var offs: Array = [-r * 0.30, r * 0.26]
		for ox in offs:
			var cx: float = center.x + float(ox)
			var p_top := Vector2(cx - dir * r * 0.28, center.y - r * 0.54)
			var p_mid := Vector2(cx + dir * r * 0.26, center.y)
			var p_bot := Vector2(cx - dir * r * 0.28, center.y + r * 0.54)
			canvas.draw_line(p_top, p_mid, col, 2.6, true)
			canvas.draw_line(p_mid, p_bot, col, 2.6, true)

	static func draw_coin_star(canvas: CanvasItem, center: Vector2, r: float) -> void:
		# Halo hangat luar
		canvas.draw_circle(center, r * 1.18, Color(1.0, 0.78, 0.14, 0.20))
		# Pinggiran emas gelap 3D
		canvas.draw_circle(center, r, Color(0.76, 0.46, 0.04, 1.0))
		# Muka koin emas terang
		canvas.draw_circle(center, r * 0.86, Color(1.0, 0.78, 0.16, 1.0))
		# Cincin dalam mengilap
		canvas.draw_circle(center, r * 0.72, Color(0.94, 0.64, 0.08, 1.0))
		canvas.draw_arc(center, r * 0.84, -PI * 0.85, -PI * 0.15, 16, Color(1.0, 0.97, 0.76, 0.85), 1.8, true)
		# Bintang putih-emas di tengah koin
		draw_star5(canvas, center + Vector2(0.0, 0.5), r * 0.52, Color(1.0, 0.98, 0.84, 1.0))


# =========================================================================
# IKON VEKTOR RINGAN UNTUK DIPASANG DI CONTAINER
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

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.44
		if kind == "crown":
			Gfx.draw_crown(self, c, r, accent, accent_hi)
		elif kind == "clock":
			Gfx.draw_clock(self, c, r, accent)
		elif kind == "clipboard":
			Gfx.draw_clipboard(self, c, r, accent)
		elif kind == "check":
			Gfx.draw_check(self, c, r, accent, 2.6)
		elif kind == "lock":
			Gfx.draw_lock(self, c, r, accent)
		elif kind == "refresh":
			Gfx.draw_refresh(self, c, r, accent)
		elif kind == "back":
			draw_circle(c, r * 0.98, Color(accent.r, accent.g, accent.b, 0.22))
			draw_arc(c, r * 0.98, 0.0, TAU, 22, Color(accent.r, accent.g, accent.b, 0.85), 1.6, true)
			Gfx.draw_double_chevron(self, c, r * 0.62, -1.0, Color(0.96, 0.99, 1.0))
		elif kind == "coin_star":
			Gfx.draw_coin_star(self, c, r * 0.94)
		else:
			Gfx.draw_star5(self, c, r, accent)


# =========================================================================
# TOMBOL AKSI CYBER CHAMFERED (KEMBALI / REFRESH / KLAIM SEMUA / KLAIM)
# =========================================================================
class CyberActionBtn extends Button:
	var accent: Color = Color(0.16, 0.88, 1.0)
	var fill_top: Color = Color(0.06, 0.28, 0.64, 0.92)
	var icon_kind: String = ""
	var label_text: String = ""
	var font_sz: int = 14
	var muted_mode: bool = false
	var _lbl: Label = null
	var _ico: VectorIcon = null

	func _init(
		txt: String,
		col: Color,
		ico: String = "",
		sz: Vector2 = Vector2(126, 44),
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
			var ic_sz: Vector2 = Vector2(24, 24) if icon_kind == "back" else (Vector2(18, 18) if icon_kind == "refresh" else Vector2(16, 16))
			_ico = VectorIcon.new(icon_kind, ic_col, ic_sz)
			hb.add_child(_ico)

		_lbl = UiTheme.label(label_text, font_sz, Color(0.62, 0.74, 0.88) if muted_mode else Color(0.98, 0.99, 1.0), 4)
		_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(_lbl)

		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)

	func set_caption(txt: String) -> void:
		label_text = txt
		if _lbl != null:
			_lbl.text = txt

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 10.0 or h < 10.0:
			return
		var hov: bool = is_hovered() and not disabled
		var prs: bool = button_pressed and not disabled
		var cut: float = minf(12.0, h * 0.28)
		var poly := Gfx.chamfer_poly(w, h, cut, 2.0, 0.0)
		var loop := poly.duplicate()
		loop.append(poly[0])

		var bg: Color
		var bd: Color
		if muted_mode or disabled:
			bg = Color(0.05, 0.11, 0.24, 0.82)
			bd = Color(0.24, 0.44, 0.70, 0.56)
		else:
			var base_bg := Color(accent.r * 0.16 + 0.03, accent.g * 0.28 + 0.06, accent.b * 0.44 + 0.14, 0.94)
			bg = base_bg.lightened(0.16 if prs else (0.10 if hov else 0.0))
			bd = accent.lightened(0.25 if hov else 0.08)

		# Bloom neon luar
		if not (muted_mode or disabled):
			draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.36 if hov else 0.22), 7.5 if hov else 5.5, true)

		draw_colored_polygon(poly, bg)

		# Kilau atas cyber-glass
		if not (muted_mode or disabled):
			var sheen := PackedVector2Array([
				Vector2(2.0 + cut, 3.0),
				Vector2(w - 2.0 - cut, 3.0),
				Vector2(w - 4.0, h * 0.44),
				Vector2(4.0, h * 0.44),
			])
			draw_colored_polygon(sheen, Color(1.0, 1.0, 1.0, 0.12 if hov else 0.08))

		draw_polyline(loop, bd, 2.2 if not (muted_mode or disabled) else 1.5, true)

		# Garis aksen terang di tengah bawah
		if not (muted_mode or disabled):
			draw_line(
				Vector2(w * 0.24, h - 2.0),
				Vector2(w * 0.76, h - 2.0),
				Color(1.0, 1.0, 1.0, 0.72),
				1.6,
				true
			)


# =========================================================================
# BANNER HEADER TENGAH: BATTLE PASS & MISI BERMAHKOTA EMAS
# =========================================================================
class BpHeaderBanner extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(450, 62)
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
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(row)

		var crown_ic := VectorIcon.new("crown", GOLD, Vector2(34, 30), Color(1.0, 0.96, 0.74))
		row.add_child(crown_ic)

		var title_lbl := UiTheme.label("BATTLE PASS & MISI", 27, Color(0.97, 0.99, 1.0), 6)
		LobbyKit.slant(title_lbl)
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(title_lbl)

		var sub_lbl := UiTheme.label("SELESAIKAN MISI, DAPATKAN HADIAH MENARIK!", 11, Color(0.88, 0.96, 1.0), 3)
		sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(sub_lbl)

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

		# Lapisan gradasi biru cyber di bagian atas banner
		var top_glaze := PackedVector2Array([
			Vector2(cx - half_top + 6.0, 5.0),
			Vector2(cx + half_top - 6.0, 5.0),
			Vector2(cx + half_top - 16.0, h * 0.48),
			Vector2(cx - half_top + 16.0, h * 0.48),
		])
		draw_colored_polygon(top_glaze, Color(0.10, 0.46, 0.92, 0.22))

		# Bingkai neon cyan luar
		var loop := wing.duplicate()
		loop.append(wing[0])
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.24), 7.0, true)
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.92), 2.0, true)

		# Sayap miring ganda kiri & kanan
		draw_line(
			Vector2(cx - half_top - 18.0, 12.0),
			Vector2(cx - half_bot - 12.0, h - 8.0),
			Color(0.56, 0.94, 1.0, 0.85),
			2.6,
			true
		)
		draw_line(
			Vector2(cx + half_top + 18.0, 12.0),
			Vector2(cx + half_bot + 12.0, h - 8.0),
			Color(0.56, 0.94, 1.0, 0.85),
			2.6,
			true
		)

		# Garis tech miring (///) di kiri & kanan subjudul
		var ty: float = h - 13.0
		for i in range(4):
			var dx: float = float(i) * 7.0
			draw_line(
				Vector2(cx - half_bot + 18.0 + dx, ty + 4.0),
				Vector2(cx - half_bot + 24.0 + dx, ty - 3.0),
				Color(NEON.r, NEON.g, NEON.b, 0.72),
				2.0,
				true
			)
			draw_line(
				Vector2(cx + half_bot - 18.0 - dx, ty + 4.0),
				Vector2(cx + half_bot - 24.0 - dx, ty - 3.0),
				Color(NEON.r, NEON.g, NEON.b, 0.72),
				2.0,
				true
			)


# =========================================================================
# PIL TIMER KACA NEON DENGAN IKON JAM VEKTOR
# =========================================================================
class ClockPill extends PanelContainer:
	var _lbl: Label = null
	var _accent: Color = NEON

	func _init(initial_text: String, col: Color = NEON, fsize: int = 12) -> void:
		_accent = col
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 12
		emp.content_margin_right = 12
		emp.content_margin_top = 6
		emp.content_margin_bottom = 6
		add_theme_stylebox_override("panel", emp)

		var hb := HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 6)
		add_child(hb)

		hb.add_child(VectorIcon.new("clock", Color(0.84, 0.96, 1.0), Vector2(16, 16)))
		_lbl = UiTheme.label(initial_text, fsize, Color(0.92, 0.98, 1.0), 3)
		hb.add_child(_lbl)

	func set_text(t: String) -> void:
		if _lbl != null:
			_lbl.text = t

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 12.0 or h < 12.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 8.0, 1.5, 0.0)
		var loop := poly.duplicate()
		loop.append(poly[0])
		draw_colored_polygon(poly, Color(0.03, 0.09, 0.22, 0.84))
		draw_polyline(loop, Color(_accent.r, _accent.g, _accent.b, 0.22), 4.5, true)
		draw_polyline(loop, Color(_accent.r, _accent.g, _accent.b, 0.78), 1.5, true)


# =========================================================================
# PROGRESS BAR NEON KUSTOM DENGAN CAHAYA & FLARE UJUNG
# =========================================================================
class NeonProgressBar extends Control:
	var fill_col: Color = AQUA
	var fill_end: Color = NEON
	var ratio: float = 0.0

	func _init(bar_h: float = 14.0, c_start: Color = AQUA, c_end: Color = NEON) -> void:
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
		if w < 10.0 or h < 6.0:
			return
		var cut: float = minf(5.0, h * 0.42)
		var track := Gfx.chamfer_poly(w, h, cut, 1.0, 0.0)
		var t_loop := track.duplicate()
		t_loop.append(track[0])
		draw_colored_polygon(track, Color(0.02, 0.06, 0.16, 0.92))
		draw_polyline(t_loop, Color(fill_end.r, fill_end.g, fill_end.b, 0.45), 1.3, true)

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
		# Bloom luar lembut
		draw_rect(
			Rect2(Vector2(2.0, 0.0), Vector2(fw, h)),
			Color(fill_col.r, fill_col.g, fill_col.b, 0.22),
			true
		)
		draw_colored_polygon(fill_poly, fill_col)
		# Kilau putih-cerah di sisi atas bar
		draw_line(
			Vector2(4.0, 3.6),
			Vector2(maxf(5.0, fw - 1.0), 3.6),
			Color(1.0, 1.0, 1.0, 0.62),
			maxf(1.6, h * 0.18),
			true
		)
		# Flare titik terang di ujung progres
		var tip := Vector2(2.0 + fw - 1.0, h * 0.5)
		draw_circle(tip, h * 0.52, Color(fill_col.r, fill_col.g, fill_col.b, 0.40))
		draw_circle(tip, h * 0.26, Color(1.0, 1.0, 1.0, 0.92))


# =========================================================================
# BINGKAI TRACK BATTLE PASS (CYAN KIRI -> MAGENTA KANAN BAWAH)
# =========================================================================
class BpTrackFrame extends PanelContainer:
	func _init() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 8
		emp.content_margin_right = 8
		emp.content_margin_top = 8
		emp.content_margin_bottom = 8
		add_theme_stylebox_override("panel", emp)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 24.0 or h < 24.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 14.0, 2.0, 0.0)
		var loop := poly.duplicate()
		loop.append(poly[0])
		draw_colored_polygon(poly, Color(0.02, 0.07, 0.19, 0.80))

		# Glow cyan global
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.24), 7.0, true)
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.82), 2.0, true)

		# Aksen neon magenta/ungu di tepi kanan & sudut kanan bawah (khas referensi)
		var mag_seg := PackedVector2Array([
			Vector2(w * 0.78, h - 2.0),
			Vector2(w - 16.0, h - 2.0),
			Vector2(w - 2.0, h - 16.0),
			Vector2(w - 2.0, 16.0),
			Vector2(w - 16.0, 2.0),
		])
		draw_polyline(mag_seg, Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.36), 8.0, true)
		draw_polyline(mag_seg, Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.94), 2.4, true)


# =========================================================================
# PANAH NAVIGASI TRACK BATTLE PASS (< / >)
# =========================================================================
class TrackArrowBtn extends Button:
	var dir: float = -1.0
	var accent: Color = NEON

	func _init(direction: float, col: Color) -> void:
		dir = direction
		accent = col
		custom_minimum_size = Vector2(30, 152)
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		text = ""
		var emp := StyleBoxEmpty.new()
		add_theme_stylebox_override("normal", emp)
		add_theme_stylebox_override("hover", emp)
		add_theme_stylebox_override("pressed", emp)
		add_theme_stylebox_override("disabled", emp)
		add_theme_stylebox_override("focus", emp)
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var hov: bool = is_hovered()
		var poly := Gfx.chamfer_poly(w, h, 8.0, 1.5, 0.0)
		var loop := poly.duplicate()
		loop.append(poly[0])
		draw_colored_polygon(poly, Color(0.04, 0.12, 0.28, 0.92 if hov else 0.78))
		draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.38 if hov else 0.20), 5.0, true)
		draw_polyline(loop, accent.lightened(0.25 if hov else 0.0), 2.0, true)

		var c: Vector2 = size * 0.5
		var s: float = 6.5
		var p1 := Vector2(c.x - dir * s * 0.55, c.y - s)
		var p2 := Vector2(c.x + dir * s * 0.55, c.y)
		var p3 := Vector2(c.x - dir * s * 0.55, c.y + s)
		draw_line(p1, p2, Color(1.0, 1.0, 1.0, 0.96), 2.6, true)
		draw_line(p2, p3, Color(1.0, 1.0, 1.0, 0.96), 2.6, true)


# =========================================================================
# KARTU HERO LEVEL EMAS KIRI (SEASON BATTLE PASS · Lv. XX)
# =========================================================================
class BpLevelCard extends PanelContainer:
	func _init() -> void:
		custom_minimum_size = Vector2(224, 156)
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 14
		emp.content_margin_right = 14
		emp.content_margin_top = 10
		emp.content_margin_bottom = 10
		add_theme_stylebox_override("panel", emp)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 20.0 or h < 20.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 14.0, 2.0, 0.0)
		var loop := poly.duplicate()
		loop.append(poly[0])

		# Latar gelap-emas hangat & aura radial
		draw_colored_polygon(poly, Color(0.16, 0.11, 0.03, 0.95))
		draw_circle(Vector2(w * 0.46, h * 0.42), w * 0.44, Color(1.0, 0.76, 0.16, 0.18))
		draw_circle(Vector2(w * 0.46, h * 0.42), w * 0.25, Color(1.0, 0.88, 0.34, 0.14))

		# Bingkai emas ganda bercahaya
		draw_polyline(loop, Color(GOLD.r, GOLD.g, GOLD.b, 0.32), 7.5, true)
		draw_polyline(loop, GOLD.lightened(0.14), 2.4, true)

		# Armor sudut emas tebal di kiri-atas & kanan-bawah
		var br_tl := PackedVector2Array([
			Vector2(2.0, 36.0),
			Vector2(2.0, 16.0),
			Vector2(16.0, 2.0),
			Vector2(56.0, 2.0),
		])
		draw_polyline(br_tl, Color(1.0, 0.94, 0.56, 0.95), 3.6, true)
		var br_bl := PackedVector2Array([
			Vector2(2.0, h - 32.0),
			Vector2(2.0, h - 16.0),
			Vector2(16.0, h - 2.0),
			Vector2(52.0, h - 2.0),
		])
		draw_polyline(br_bl, Color(1.0, 0.82, 0.22, 0.92), 3.2, true)


# =========================================================================
# LENCANA OKTAGON BERPENDAR UNTUK KARTU TIER
# =========================================================================
class OctagonBadge extends Control:
	var kind: String = "star"
	var accent: Color = Color(0.18, 0.88, 1.0)
	var lit: bool = true

	func _init(k: String, col: Color, is_lit: bool = true, sz: Vector2 = Vector2(54, 54)) -> void:
		kind = k
		accent = col
		lit = is_lit
		custom_minimum_size = sz
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.44
		var col: Color = accent if lit else accent.darkened(0.22)

		# Aura cahaya radial multi-lapis
		if lit:
			draw_circle(c, r * 1.26, Color(col.r, col.g, col.b, 0.16))
			draw_circle(c, r * 1.02, Color(col.r, col.g, col.b, 0.28))
		else:
			draw_circle(c, r * 1.06, Color(col.r, col.g, col.b, 0.12))

		# Poligon oktagon luar & dalam
		var oct := PackedVector2Array()
		var oct_in := PackedVector2Array()
		for i in range(8):
			var a: float = deg_to_rad(45.0 * float(i) + 22.5)
			var dir_v := Vector2(cos(a), sin(a))
			oct.append(c + dir_v * r)
			oct_in.append(c + dir_v * (r * 0.78))

		var fill_c: Color = Color(col.r * 0.34, col.g * 0.34, col.b * 0.40, 0.96) if lit else Color(col.r * 0.20, col.g * 0.18, col.b * 0.26, 0.94)
		draw_colored_polygon(oct, fill_c)
		draw_colored_polygon(oct_in, Color(col.r * 0.48, col.g * 0.48, col.b * 0.54, 0.42 if lit else 0.20))

		var loop := oct.duplicate()
		loop.append(oct[0])
		draw_polyline(loop, Color(col.r, col.g, col.b, 0.45 if lit else 0.22), 5.0, true)
		draw_polyline(loop, col.lightened(0.32) if lit else col, 2.4, true)

		# Ikon vektor terang di tengah
		var ic: Color = Color(1.0, 0.99, 0.94) if lit else Color(0.84, 0.90, 0.98, 0.86)
		var ir: float = r * 0.52
		if kind == "star":
			Gfx.draw_star5(self, c, ir, ic)
		elif kind == "tri":
			var pts := PackedVector2Array([
				c + Vector2(0.0, -ir * 0.96),
				c + Vector2(ir * 0.92, ir * 0.76),
				c + Vector2(-ir * 0.92, ir * 0.76),
			])
			draw_colored_polygon(pts, ic)
		elif kind == "gem":
			var pts := PackedVector2Array([
				c + Vector2(0.0, -ir),
				c + Vector2(ir * 0.78, 0.0),
				c + Vector2(0.0, ir),
				c + Vector2(-ir * 0.78, 0.0),
			])
			draw_colored_polygon(pts, ic)
			draw_line(c + Vector2(0.0, -ir), c + Vector2(0.0, ir), Color(col.r, col.g, col.b, 0.45), 1.4, true)
		elif kind == "crown":
			Gfx.draw_crown(self, c, ir * 0.84, ic, Color(1.0, 0.98, 0.80))
		elif kind == "shield":
			var sh := PackedVector2Array([
				c + Vector2(0.0, -ir * 0.92),
				c + Vector2(ir * 0.78, -ir * 0.48),
				c + Vector2(ir * 0.66, ir * 0.42),
				c + Vector2(0.0, ir * 0.96),
				c + Vector2(-ir * 0.66, ir * 0.42),
				c + Vector2(-ir * 0.78, -ir * 0.48),
			])
			draw_colored_polygon(sh, Color(col.r, col.g, col.b, 0.36))
			var sh_loop := sh.duplicate()
			sh_loop.append(sh[0])
			draw_polyline(sh_loop, ic, 2.0, true)
		else:
			Gfx.draw_star5(self, c, ir * 0.9, ic)


# =========================================================================
# PIL STATUS DI BAWAH KARTU TIER (✓ KLAIM EMAS / ✓ AKTIF BIRU / 🔒 Lv.X)
# =========================================================================
class TierStatusPill extends PanelContainer:
	var mode: String = "locked" # "passed", "active", "locked"

	func _init(pill_mode: String, txt: String) -> void:
		mode = pill_mode
		custom_minimum_size = Vector2(92, 24)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 8
		emp.content_margin_right = 8
		emp.content_margin_top = 2
		emp.content_margin_bottom = 2
		add_theme_stylebox_override("panel", emp)

		var hb := HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 4)
		add_child(hb)

		if mode == "locked":
			hb.add_child(VectorIcon.new("lock", Color(0.66, 0.80, 0.96), Vector2(12, 12)))
		else:
			hb.add_child(VectorIcon.new("check", Color(1.0, 1.0, 1.0), Vector2(12, 12)))

		var fg: Color = Color(1.0, 1.0, 1.0) if mode != "locked" else Color(0.72, 0.84, 0.98)
		var lb := UiTheme.label(txt, 11, fg, 3)
		hb.add_child(lb)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 10.0 or h < 10.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 7.0, 1.0, 0.0)
		var loop := poly.duplicate()
		loop.append(poly[0])
		if mode == "passed":
			draw_colored_polygon(poly, Color(0.86, 0.58, 0.06, 0.96))
			draw_line(Vector2(8.0, 2.5), Vector2(w - 8.0, 2.5), Color(1.0, 0.96, 0.68, 0.65), 1.6, true)
			draw_polyline(loop, Color(1.0, 0.86, 0.28, 0.95), 1.6, true)
		elif mode == "active":
			draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.35), 4.5, true)
			draw_colored_polygon(poly, Color(0.08, 0.44, 0.96, 0.98))
			draw_line(Vector2(8.0, 2.5), Vector2(w - 8.0, 2.5), Color(0.68, 0.94, 1.0, 0.72), 1.6, true)
			draw_polyline(loop, Color(0.32, 0.86, 1.0, 0.98), 1.8, true)
		else:
			draw_colored_polygon(poly, Color(0.06, 0.13, 0.28, 0.90))
			draw_polyline(loop, Color(0.26, 0.44, 0.72, 0.65), 1.3, true)


# =========================================================================
# KARTU TIER CHAMFERED DENGAN POINTER SEGITIGA EMAS PADA TIER AKTIF
# =========================================================================
class BpTierCard extends PanelContainer:
	var accent: Color = NEON
	var is_active: bool = false
	var is_passed: bool = false

	func _init(col: Color, active_flag: bool, passed_flag: bool) -> void:
		accent = col
		is_active = active_flag
		is_passed = passed_flag
		custom_minimum_size = Vector2(116, 156)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 8
		emp.content_margin_right = 8
		emp.content_margin_top = 13
		emp.content_margin_bottom = 8
		add_theme_stylebox_override("panel", emp)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 14.0 or h < 14.0:
			return
		var top_pad: float = 6.0
		var poly := Gfx.chamfer_poly(w, h, 12.0, 2.0, top_pad)
		var loop := poly.duplicate()
		loop.append(poly[0])

		var bg: Color
		if is_active:
			bg = Color(0.26, 0.18, 0.03, 0.95)
		elif is_passed:
			bg = Color(0.04, 0.13, 0.26, 0.90)
		else:
			bg = Color(0.03, 0.08, 0.20, 0.84)

		draw_colored_polygon(poly, bg)

		# Efek cahaya radial di dalam kartu aktif atau kartu terlewati
		if is_active:
			draw_circle(Vector2(w * 0.5, h * 0.46), w * 0.48, Color(1.0, 0.80, 0.18, 0.22))
			draw_circle(Vector2(w * 0.5, h * 0.46), w * 0.26, Color(1.0, 0.92, 0.44, 0.18))
			# Sinar diagonal lembut
			var ray := PackedVector2Array([
				Vector2(w * 0.22, top_pad + 4.0),
				Vector2(w * 0.44, top_pad + 4.0),
				Vector2(w * 0.78, h - 4.0),
				Vector2(w * 0.56, h - 4.0),
			])
			draw_colored_polygon(ray, Color(1.0, 0.92, 0.52, 0.09))
		elif is_passed:
			draw_circle(Vector2(w * 0.5, h * 0.44), w * 0.36, Color(accent.r, accent.g, accent.b, 0.12))

		var bd: Color = Color(1.0, 0.84, 0.22) if is_active else (Color(accent.r, accent.g, accent.b, 0.80) if is_passed else Color(0.24, 0.42, 0.72, 0.60))
		if is_active:
			draw_polyline(loop, Color(1.0, 0.80, 0.16, 0.38), 8.0, true)
		elif is_passed:
			draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.22), 5.0, true)
		draw_polyline(loop, bd, 2.8 if is_active else 1.8, true)

		# Pointer segitiga emas di puncak kartu aktif
		if is_active:
			var ptr := PackedVector2Array([
				Vector2(w * 0.5 - 8.5, 0.0),
				Vector2(w * 0.5 + 8.5, 0.0),
				Vector2(w * 0.5, 9.5),
			])
			draw_colored_polygon(ptr, Color(1.0, 0.90, 0.30))


# =========================================================================
# TAB SUDUT ATAS "MISI HARIAN AKTIF"
# =========================================================================
class MissionTabBadge extends PanelContainer:
	func _init() -> void:
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 14
		emp.content_margin_right = 24
		emp.content_margin_top = 7
		emp.content_margin_bottom = 7
		add_theme_stylebox_override("panel", emp)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 24.0 or h < 16.0:
			return
		var poly := PackedVector2Array([
			Vector2(10.0, 1.5),
			Vector2(w - 14.0, 1.5),
			Vector2(w - 2.0, h - 1.5),
			Vector2(1.5, h - 1.5),
			Vector2(1.5, 10.0),
		])
		var loop := poly.duplicate()
		loop.append(poly[0])
		draw_colored_polygon(poly, Color(0.06, 0.26, 0.62, 0.96))
		# Kilau atas
		var top_bar := PackedVector2Array([
			Vector2(10.0, 2.5),
			Vector2(w - 15.0, 2.5),
			Vector2(w - 9.0, h * 0.45),
			Vector2(2.5, h * 0.45),
		])
		draw_colored_polygon(top_bar, Color(0.28, 0.80, 1.0, 0.24))
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.36), 5.5, true)
		draw_polyline(loop, Color(0.32, 0.90, 1.0, 0.98), 2.0, true)


# =========================================================================
# BINGKAI UTAMA PANEL MISI HARIAN (CYAN ATAS/KIRI -> MAGENTA KANAN BAWAH)
# =========================================================================
class MissionsOuterFrame extends PanelContainer:
	func _init() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 16
		emp.content_margin_right = 16
		emp.content_margin_top = 12
		emp.content_margin_bottom = 14
		add_theme_stylebox_override("panel", emp)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 40.0 or h < 40.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 16.0, 2.5, 0.0)
		var loop := poly.duplicate()
		loop.append(poly[0])

		draw_colored_polygon(poly, Color(0.02, 0.07, 0.20, 0.82))

		# Bingkai cyan neon penuh
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.24), 8.0, true)
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.86), 2.2, true)

		# Aksen sudut bawah kiri cyan menyala
		var bl_acc := PackedVector2Array([
			Vector2(2.5, h - 54.0),
			Vector2(2.5, h - 18.5),
			Vector2(18.5, h - 2.5),
			Vector2(minf(240.0, w * 0.24), h - 2.5),
		])
		draw_polyline(bl_acc, Color(AQUA.r, AQUA.g, AQUA.b, 0.42), 7.0, true)
		draw_polyline(bl_acc, Color(0.46, 0.96, 1.0, 0.98), 2.8, true)

		# Aksen sudut kanan bawah neon magenta/ungu khas desain esports
		var br_acc := PackedVector2Array([
			Vector2(maxf(w * 0.72, w - 280.0), h - 2.5),
			Vector2(w - 18.5, h - 2.5),
			Vector2(w - 2.5, h - 18.5),
			Vector2(w - 2.5, maxf(h * 0.56, h - 110.0)),
		])
		draw_polyline(br_acc, Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.40), 9.0, true)
		draw_polyline(br_acc, Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.98), 3.0, true)

		# Garis vent tech diagonal di kanan bawah
		for i in range(4):
			var vx: float = w - 82.0 + float(i) * 12.0
			draw_line(
				Vector2(vx, h - 3.0),
				Vector2(vx + 7.0, h - 10.0),
				Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.78),
				2.2,
				true
			)


# =========================================================================
# KOTAK IKON KATEGORI MISI (54x54 CHAMFERED NEON)
# =========================================================================
class MissionIconBox extends Control:
	var kind: String = "star"
	var accent: Color = GOLD

	func _init(icon_kind: String, col: Color, sz: Vector2 = Vector2(54, 54)) -> void:
		kind = icon_kind
		accent = col
		custom_minimum_size = sz
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var c: Vector2 = size * 0.5
		var poly := Gfx.chamfer_poly(w, h, 9.0, 2.5, 0.0)
		var loop := poly.duplicate()
		loop.append(poly[0])

		draw_circle(c, minf(w, h) * 0.48, Color(accent.r, accent.g, accent.b, 0.16))
		draw_colored_polygon(poly, Color(accent.r * 0.22 + 0.02, accent.g * 0.22 + 0.04, accent.b * 0.26 + 0.08, 0.95))
		draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.36), 6.0, true)
		draw_polyline(loop, accent.lightened(0.24), 2.2, true)

		var r: float = minf(w, h) * 0.27
		var ic := Color(1.0, 0.99, 0.94)
		if kind == "star":
			Gfx.draw_star5(self, c, r * 1.08, ic)
		elif kind == "spark":
			var sp := PackedVector2Array([
				c + Vector2(0.0, -r * 1.12),
				c + Vector2(r * 0.34, -r * 0.34),
				c + Vector2(r * 1.12, 0.0),
				c + Vector2(r * 0.34, r * 0.34),
				c + Vector2(0.0, r * 1.12),
				c + Vector2(-r * 0.34, r * 0.34),
				c + Vector2(-r * 1.12, 0.0),
				c + Vector2(-r * 0.34, -r * 0.34),
			])
			draw_colored_polygon(sp, ic)
		elif kind == "calendar_check":
			# Kalender / objektif markas dengan tanda centang
			var box := Rect2(c - Vector2(r * 0.92, r * 0.78), Vector2(r * 1.84, r * 1.64))
			draw_rect(box, Color(accent.r, accent.g, accent.b, 0.22), true)
			draw_rect(box, ic, false, 2.0)
			draw_line(
				Vector2(box.position.x, box.position.y + r * 0.44),
				Vector2(box.position.x + box.size.x, box.position.y + r * 0.44),
				ic,
				1.8,
				true
			)
			# Pin kalender atas
			draw_line(Vector2(c.x - r * 0.44, box.position.y - 3.0), Vector2(c.x - r * 0.44, box.position.y + 3.0), ic, 2.2, true)
			draw_line(Vector2(c.x + r * 0.44, box.position.y - 3.0), Vector2(c.x + r * 0.44, box.position.y + 3.0), ic, 2.2, true)
			Gfx.draw_check(self, c + Vector2(0.0, r * 0.24), r * 0.56, ic, 2.2)
		else:
			var gem := PackedVector2Array([
				c + Vector2(0.0, -r * 1.04),
				c + Vector2(r * 0.84, 0.0),
				c + Vector2(0.0, r * 1.04),
				c + Vector2(-r * 0.84, 0.0),
			])
			draw_colored_polygon(gem, ic)


# =========================================================================
# BARIS KARTU MISI HARIAN CHAMFERED CYBER-GLASS
# =========================================================================
class MissionRowFrame extends PanelContainer:
	var border_col: Color = NEON
	var highlight_ready: bool = false

	func _init(bd_col: Color, is_ready: bool = false) -> void:
		border_col = bd_col
		highlight_ready = is_ready
		custom_minimum_size = Vector2(0, 74)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 12
		emp.content_margin_right = 12
		emp.content_margin_top = 8
		emp.content_margin_bottom = 8
		add_theme_stylebox_override("panel", emp)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 24.0 or h < 20.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 12.0, 1.5, 0.0)
		var loop := poly.duplicate()
		loop.append(poly[0])

		var bg := Color(0.04, 0.13, 0.28, 0.90) if highlight_ready else Color(0.03, 0.09, 0.22, 0.86)
		draw_colored_polygon(poly, bg)
		# Kilau garis halus atas
		draw_line(
			Vector2(18.0, 2.5),
			Vector2(w - 18.0, 2.5),
			Color(border_col.r, border_col.g, border_col.b, 0.34),
			1.5,
			true
		)
		draw_polyline(loop, Color(border_col.r, border_col.g, border_col.b, 0.32 if highlight_ready else 0.18), 5.5, true)
		draw_polyline(loop, Color(border_col.r, border_col.g, border_col.b, 0.92 if highlight_ready else 0.68), 1.8, true)


# =========================================================================
# CHIP HADIAH KOIN BINTANG EMAS (+XP / +LP)
# =========================================================================
class RewardCoinPill extends PanelContainer:
	func _init(rxp: int, rrp: int) -> void:
		custom_minimum_size = Vector2(130, 44)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 10
		emp.content_margin_right = 10
		emp.content_margin_top = 4
		emp.content_margin_bottom = 4
		add_theme_stylebox_override("panel", emp)

		var hb := HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 8)
		add_child(hb)

		hb.add_child(VectorIcon.new("coin_star", GOLD, Vector2(30, 30)))

		var tv := VBoxContainer.new()
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.add_theme_constant_override("separation", -1)
		hb.add_child(tv)

		var xp_l := UiTheme.label("+%d XP" % rxp, 13, Color(0.98, 0.99, 1.0), 3)
		xp_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		tv.add_child(xp_l)
		if rrp > 0:
			var rp_l := UiTheme.label("+%d LP" % rrp, 10, Color(0.56, 0.94, 1.0), 2)
			rp_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			tv.add_child(rp_l)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 12.0 or h < 12.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 10.0, 1.5, 0.0)
		var loop := poly.duplicate()
		loop.append(poly[0])
		draw_colored_polygon(poly, Color(0.04, 0.11, 0.26, 0.94))
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.24), 4.5, true)
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.78), 1.6, true)


# =========================================================================
# LIFECYCLE & LAYOUT UTAMA
# =========================================================================
func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_connect_client()
	_build_ui()
	refresh()

func _connect_client() -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc == null:
		return
	if rc.has_signal("missions_loaded") and not rc.missions_loaded.is_connected(_on_missions_loaded):
		rc.missions_loaded.connect(_on_missions_loaded)
	if rc.has_signal("mission_claimed") and not rc.mission_claimed.is_connected(_on_mission_claimed):
		rc.mission_claimed.connect(_on_mission_claimed)
	if rc.has_signal("leaderboard_loaded") and not rc.leaderboard_loaded.is_connected(_on_leaderboard_synced):
		rc.leaderboard_loaded.connect(_on_leaderboard_synced)

func _on_leaderboard_synced(_ok: bool, _data: Dictionary) -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	var xp: int = int(rc.local_xp) if (rc != null and "local_xp" in rc) else 0
	_refresh_bp_track(xp)

func _scroll_bp(delta: int) -> void:
	if _bp_scroll == null:
		return
	var target: int = maxi(0, _bp_scroll.scroll_horizontal + delta)
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_bp_scroll, "scroll_horizontal", target, 0.22)

func _build_ui() -> void:
	# 1. HEADER BAR FUTURISTIK (KEMBALI · BANNER BATTLE PASS & MISI · RESET TIMER · KLAIM SEMUA · REFRESH)
	var head := HBoxContainer.new()
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 10)
	add_child(head)

	var back_btn := CyberActionBtn.new("KEMBALI", NEON, "back", Vector2(138, 46), 14, false)
	back_btn.pressed.connect(func(): back_requested.emit())
	head.add_child(back_btn)

	var banner := BpHeaderBanner.new()
	head.add_child(banner)

	var right_hb := HBoxContainer.new()
	right_hb.alignment = BoxContainer.ALIGNMENT_END
	right_hb.add_theme_constant_override("separation", 8)
	head.add_child(right_hb)

	_daily_reset_pill = ClockPill.new("Reset dalam: --j --m", NEON, 12)
	right_hb.add_child(_daily_reset_pill)

	_claim_all_btn = CyberActionBtn.new("KLAIM SEMUA", EMERALD, "check", Vector2(142, 44), 13, false)
	_claim_all_btn.visible = false
	_claim_all_btn.pressed.connect(_on_claim_all_pressed)
	right_hb.add_child(_claim_all_btn)

	var sync_b := CyberActionBtn.new("REFRESH", NEON, "refresh", Vector2(124, 46), 14, false)
	sync_b.pressed.connect(func():
		var rc: Node = get_node_or_null("/root/RankingClient")
		if rc != null:
			if _status_lbl != null:
				_status_lbl.text = "Menyinkronkan Pass & Misi..."
			if rc.has_method("flush_queue"):
				rc.flush_queue()
			if rc.has_method("fetch_missions"):
				rc.fetch_missions()
	)
	right_hb.add_child(sync_b)

	_countdown_timer = Timer.new()
	_countdown_timer.wait_time = 30.0
	_countdown_timer.autostart = true
	_countdown_timer.timeout.connect(_update_timers)
	add_child(_countdown_timer)

	# 2. TRACK SEASON BATTLE PASS (Bingkai Cyan-Magenta + Panah < > + Kartu Level Emas + 8 Kartu Tier)
	var bp_frame := BpTrackFrame.new()
	add_child(bp_frame)

	var bp_hb := HBoxContainer.new()
	bp_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bp_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	bp_hb.add_theme_constant_override("separation", 7)
	bp_frame.add_child(bp_hb)

	var arr_l := TrackArrowBtn.new(-1.0, NEON)
	arr_l.pressed.connect(func(): _scroll_bp(-240))
	bp_hb.add_child(arr_l)

	# Kartu Level Emas Kiri (SEASON BATTLE PASS · Lv. XX · XP Bar)
	var lv_box := BpLevelCard.new()
	bp_hb.add_child(lv_box)

	var lv_vb := VBoxContainer.new()
	lv_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	lv_vb.add_theme_constant_override("separation", 4)
	lv_box.add_child(lv_vb)

	var tag_hb := HBoxContainer.new()
	tag_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	tag_hb.add_theme_constant_override("separation", 5)
	lv_vb.add_child(tag_hb)
	tag_hb.add_child(VectorIcon.new("crown", GOLD, Vector2(18, 16), Color(1.0, 0.96, 0.72)))
	var bp_tag := UiTheme.label("SEASON BATTLE PASS", 12, Color(1.0, 0.95, 0.80), 4)
	LobbyKit.slant(bp_tag)
	tag_hb.add_child(bp_tag)

	_pass_lv_lbl = UiTheme.label("Lv. 1", 36, Color(1.0, 0.96, 0.78), 8)
	LobbyKit.slant(_pass_lv_lbl)
	lv_vb.add_child(_pass_lv_lbl)

	_bp_bar = NeonProgressBar.new(12.0, GOLD, AMBER)
	lv_vb.add_child(_bp_bar)

	_pass_xp_lbl = UiTheme.label("0 / 100 XP (0%)", 12, Color(0.96, 0.98, 1.0), 3)
	lv_vb.add_child(_pass_xp_lbl)

	var st_hb := HBoxContainer.new()
	st_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	st_hb.add_theme_constant_override("separation", 4)
	lv_vb.add_child(st_hb)
	st_hb.add_child(VectorIcon.new("crown", GOLD, Vector2(14, 13), Color(1.0, 0.96, 0.72)))
	_timer_lbl = UiTheme.label("Super Pass Sudah Aktif", 11, Color(1.0, 0.88, 0.44), 3)
	st_hb.add_child(_timer_lbl)

	# Scrollbar Horizontal 8 Kartu Tier Battle Pass
	_bp_scroll = ScrollContainer.new()
	_bp_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bp_scroll.custom_minimum_size = Vector2(0, 158)
	_bp_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_bp_scroll.scroll_deadzone = 12
	_bp_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	bp_hb.add_child(_bp_scroll)

	_bp_nodes_row = HBoxContainer.new()
	_bp_nodes_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bp_nodes_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bp_nodes_row.add_theme_constant_override("separation", 6)
	_bp_scroll.add_child(_bp_nodes_row)

	var arr_r := TrackArrowBtn.new(1.0, MAGENTA)
	arr_r.pressed.connect(func(): _scroll_bp(240))
	bp_hb.add_child(arr_r)

	# 3. PANEL MISI HARIAN AKTIF (Bingkai HUD Cyan-Magenta Penuh Bawah)
	var list_card := MissionsOuterFrame.new()
	add_child(list_card)

	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 10)
	list_card.add_child(list_vb)

	# Baris Header Tab MISI HARIAN AKTIF + Timer + Status Sync
	var m_hdr := HBoxContainer.new()
	m_hdr.add_theme_constant_override("separation", 12)
	m_hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	list_vb.add_child(m_hdr)

	var tab_pn := MissionTabBadge.new()
	m_hdr.add_child(tab_pn)
	var tab_hb := HBoxContainer.new()
	tab_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	tab_hb.add_theme_constant_override("separation", 8)
	tab_pn.add_child(tab_hb)
	tab_hb.add_child(VectorIcon.new("clipboard", Color(0.86, 0.97, 1.0), Vector2(20, 20)))
	_missions_hdr_lbl = UiTheme.label("MISI HARIAN AKTIF", 17, Color(1.0, 1.0, 1.0), 5)
	LobbyKit.slant(_missions_hdr_lbl)
	tab_hb.add_child(_missions_hdr_lbl)

	_missions_reset_pill = ClockPill.new("SELESAI DALAM: --j --m", NEON, 12)
	m_hdr.add_child(_missions_reset_pill)

	var sp_hdr := Control.new()
	sp_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_hdr.add_child(sp_hdr)

	_status_lbl = UiTheme.label("Selesaikan misi untuk naikkan Level Pass & LP!", 12, Color(0.68, 0.98, 0.86), 3)
	m_hdr.add_child(_status_lbl)

	_list_scroll = ScrollContainer.new()
	_list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_list_scroll.scroll_deadzone = 12
	_list_scroll.follow_focus = false
	list_vb.add_child(_list_scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_list_box.add_theme_constant_override("separation", 9)
	_list_scroll.add_child(_list_box)

# Pastikan semua elemen di dalam ScrollContainer tidak memblokir gestur geser sentuh (Android)
func _make_scroll_friendly(node: Node) -> void:
	if node is BaseButton:
		var bb := node as BaseButton
		bb.mouse_filter = Control.MOUSE_FILTER_IGNORE if bb.disabled else Control.MOUSE_FILTER_PASS
	elif node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ch in node.get_children():
		_make_scroll_friendly(ch)

func _level_progress_from_xp(total_xp: int) -> Dictionary:
	var lv: int = 1
	var req: int = 100
	var rem: int = maxi(0, total_xp)
	while rem >= req and lv < 999:
		rem -= req
		lv += 1
		req += 50
	return {"level": lv, "in_lv": rem, "req": req}

func _mission_visual(mid: String, title: String) -> Dictionary:
	var s: String = (mid + " " + title).to_lower()
	if s.contains("win") or s.contains("menang"):
		return {"kind": "star", "col": GOLD}
	if s.contains("destroy") or s.contains("markas") or s.contains("boss") or s.contains("obj"):
		return {"kind": "calendar_check", "col": Color(1.0, 0.68, 0.16)}
	if s.contains("elim") or s.contains("kill") or s.contains("kalah") or s.contains("unit"):
		return {"kind": "spark", "col": NEON}
	return {"kind": "gem", "col": MAGENTA}

func _update_timers() -> void:
	var wib_sec: int = int(Time.get_unix_time_from_system()) + 7 * 3600
	var sec_in_day: int = posmod(wib_sec, 86400)
	var rem_s: int = maxi(0, 86400 - sec_in_day)
	var hrs: int = rem_s / 3600
	var mins: int = (rem_s % 3600) / 60
	if _daily_reset_pill != null:
		_daily_reset_pill.set_text("Reset dalam: %dj %02dm" % [hrs, mins])
	if _missions_reset_pill != null:
		_missions_reset_pill.set_text("SELESAI DALAM: %dj %02dm" % [hrs, mins])

	if _timer_lbl != null:
		var rc: Node = get_node_or_null("/root/RankingClient")
		if rc != null and rc.has_method("season_remaining_text"):
			var s_rem: String = String(rc.season_remaining_text())
			_timer_lbl.text = ("Season: %s" % s_rem) if s_rem != "" else "Super Pass Sudah Aktif"
		else:
			_timer_lbl.text = "Super Pass Sudah Aktif"

func _refresh_bp_track(xp: int) -> void:
	var lp: Dictionary = _level_progress_from_xp(xp)
	var lv_n: int = int(lp["level"])
	var in_lv: int = int(lp["in_lv"])
	var req_lv: int = maxi(1, int(lp["req"]))
	var pct_lv: int = clampi(int(round(float(in_lv) * 100.0 / float(req_lv))), 0, 100)

	if _pass_lv_lbl != null:
		_pass_lv_lbl.text = "Lv. %d" % lv_n
	if _pass_xp_lbl != null:
		_pass_xp_lbl.text = "%d / %d XP (%d%%)" % [in_lv, req_lv, pct_lv]
	if _bp_bar != null:
		_bp_bar.set_progress(float(in_lv), float(req_lv))
	_update_timers()

	if _bp_nodes_row == null:
		return
	for ch in _bp_nodes_row.get_children():
		ch.queue_free()

	# Tampilkan 8 tier berurutan dengan tier aktif berada di slot ke-3 (atau awal jika lv <= 2)
	var start_lv: int = maxi(1, lv_n - 2)
	for offset in range(8):
		var t_lv: int = start_lv + offset
		var st_d: Dictionary = BP_TIER_STYLE[(t_lv - 1) % BP_TIER_STYLE.size()]
		var t_col: Color = st_d["col"]
		var passed: bool = lv_n > t_lv
		var is_cur: bool = (lv_n == t_lv)

		var t_card := BpTierCard.new(t_col, is_cur, passed)
		_bp_nodes_row.add_child(t_card)

		var tvb := VBoxContainer.new()
		tvb.alignment = BoxContainer.ALIGNMENT_CENTER
		tvb.add_theme_constant_override("separation", 4)
		t_card.add_child(tvb)

		var hdr_col: Color = GOLD if is_cur else (Color(0.94, 0.99, 1.0) if passed else Color(0.70, 0.82, 0.96))
		var t_hdr := UiTheme.label("TIER %d" % t_lv, 11, hdr_col, 3)
		LobbyKit.slant(t_hdr)
		tvb.add_child(t_hdr)

		tvb.add_child(OctagonBadge.new(String(st_d["kind"]), GOLD if is_cur else t_col, is_cur or passed, Vector2(54, 54)))
		tvb.add_child(UiTheme.label(String(st_d["tag"]), 11, Color(1.0, 1.0, 1.0) if (is_cur or passed) else Color(0.70, 0.82, 0.96), 3))

		var pill_mode: String = "active" if is_cur else ("passed" if passed else "locked")
		var pill_txt: String = "AKTIF" if is_cur else ("KLAIM" if passed else "Lv.%d" % t_lv)
		tvb.add_child(TierStatusPill.new(pill_mode, pill_txt))

func _on_claim_all_pressed() -> void:
	_claiming_all = true
	_claim_next_ready()

func _claim_next_ready() -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc == null or not rc.has_method("claim_mission"):
		_claiming_all = false
		return
	for m in _last_missions:
		if m is Dictionary:
			var d: Dictionary = m as Dictionary
			var prog: int = int(d.get("progress", 0))
			var tgt: int = maxi(1, int(d.get("target", 1)))
			if int(d.get("claimed", 0)) == 0 and prog >= tgt:
				if _status_lbl != null:
					_status_lbl.text = "Mengklaim %s..." % String(d.get("title", "Misi"))
				rc.claim_mission(String(d.get("mission_id", "")))
				return
	_claiming_all = false

func refresh() -> void:
	_connect_client()
	var rc: Node = get_node_or_null("/root/RankingClient")
	var xp: int = 0
	if rc != null:
		if "daily_missions" in rc and rc.daily_missions is Array:
			_last_missions = rc.daily_missions
		if "local_xp" in rc:
			xp = int(rc.local_xp)
		var is_fresh: bool = rc.has_method("is_data_fresh") and bool(rc.call("is_data_fresh", 45))
		if not is_fresh and rc.has_method("fetch_missions"):
			rc.fetch_missions()
	_refresh_bp_track(xp)
	_render_list()

func refresh_all() -> void:
	refresh()

func _on_missions_loaded(ok: bool, missions: Array, _day_key: String) -> void:
	_last_missions = missions
	var rc: Node = get_node_or_null("/root/RankingClient")
	var xp: int = int(rc.local_xp) if (rc != null and "local_xp" in rc) else 0
	_refresh_bp_track(xp)
	if _status_lbl != null:
		_status_lbl.text = "Misi tersinkron ke server" if ok else "Mode offline · cache misi lokal"
	_render_list()

func _on_mission_claimed(ok: bool, mission_id: String, rxp: int, rrp: int) -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and "daily_missions" in rc and rc.daily_missions is Array:
		_last_missions = rc.daily_missions
	var xp: int = int(rc.local_xp) if (rc != null and "local_xp" in rc) else 0
	if _status_lbl != null:
		_status_lbl.text = ("Hadiah diklaim (+%d XP, +%d LP)!" % [rxp, rrp]) if ok else ("Gagal klaim misi %s" % mission_id)
	_refresh_bp_track(xp)
	_render_list()
	if ok and _claiming_all:
		_claim_next_ready()
	else:
		_claiming_all = false

func _render_list() -> void:
	if _list_box == null:
		return
	for ch in _list_box.get_children():
		ch.queue_free()

	var total_n: int = 0
	var done_n: int = 0
	var ready_n: int = 0
	for m in _last_missions:
		if m is Dictionary:
			total_n += 1
			var d0: Dictionary = m as Dictionary
			var done0: bool = int(d0.get("progress", 0)) >= maxi(1, int(d0.get("target", 1)))
			if done0:
				done_n += 1
				if int(d0.get("claimed", 0)) == 0:
					ready_n += 1

	if _missions_hdr_lbl != null:
		_missions_hdr_lbl.text = "MISI HARIAN AKTIF" if total_n == 0 else ("MISI HARIAN AKTIF (%d/%d)" % [done_n, total_n])
	if _claim_all_btn != null:
		_claim_all_btn.visible = ready_n > 0
		_claim_all_btn.set_caption("KLAIM SEMUA (%d)" % ready_n)

	if _last_missions.is_empty():
		_list_box.add_child(UiTheme.label("Belum ada misi harian untuk hari ini.", 14, Color(0.70, 0.82, 0.96), 3))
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
		var pct: int = clampi(int(round(float(prog) * 100.0 / float(tgt))), 0, 100)
		var vis: Dictionary = _mission_visual(mid, title)
		var vcol: Color = vis["col"]

		var ready_claim: bool = done and not claimed
		var row_bd: Color = EMERALD if ready_claim else NEON
		var card := MissionRowFrame.new(row_bd, ready_claim)
		_list_box.add_child(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 14)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(hb)

		# Kiri: Kotak Ikon Kategori Neon
		hb.add_child(MissionIconBox.new(String(vis["kind"]), vcol, Vector2(54, 54)))

		# Tengah: Judul Misi + Progress Bar Aqua-Cyan Bercahaya
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 7)
		hb.add_child(vb)

		var tl := UiTheme.label(title, 16, Color(0.98, 0.99, 1.0), 4)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		vb.add_child(tl)

		var m_bar := NeonProgressBar.new(13.0, AQUA if done else NEON, NEON)
		m_bar.set_progress(float(mini(prog, tgt)), float(tgt))
		vb.add_child(m_bar)

		# Status SELESAI + centang vektor hijau atau progres X / Y
		var st_hb := HBoxContainer.new()
		st_hb.custom_minimum_size = Vector2(104, 0)
		st_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		st_hb.add_theme_constant_override("separation", 5)
		hb.add_child(st_hb)
		if done:
			var sl := UiTheme.label("SELESAI", 15, EMERALD, 4)
			LobbyKit.slant(sl)
			st_hb.add_child(sl)
			st_hb.add_child(VectorIcon.new("check", EMERALD, Vector2(16, 16)))
		else:
			var pl := UiTheme.label("%d / %d" % [prog, tgt], 15, GOLD, 4)
			LobbyKit.slant(pl)
			st_hb.add_child(pl)

		# Chip Hadiah Koin Bintang Emas 3D (+XP / +LP)
		hb.add_child(RewardCoinPill.new(rxp, rrp))

		# Kanan: Tombol Pelat KLAIM Cyber
		if claimed:
			var cl_b := CyberActionBtn.new("KLAIM", Color(0.24, 0.44, 0.70), "check", Vector2(118, 44), 14, true)
			cl_b.disabled = true
			hb.add_child(cl_b)
		elif done:
			var mid_cap: String = mid
			var claim_b := CyberActionBtn.new("KLAIM", EMERALD, "check", Vector2(118, 44), 14, false)
			claim_b.pressed.connect(func():
				var rc: Node = get_node_or_null("/root/RankingClient")
				if rc != null and rc.has_method("claim_mission"):
					rc.claim_mission(mid_cap)
			)
			hb.add_child(claim_b)
		else:
			var pr_b := CyberActionBtn.new("%d%%" % pct, Color(0.24, 0.44, 0.70), "", Vector2(118, 44), 14, true)
			pr_b.disabled = true
			hb.add_child(pr_b)
		_make_scroll_friendly(card)

	# Ruang bawah agar kartu misi terakhir bisa digeser penuh tanpa terpotong tepi bingkai
	var bot_sp := Control.new()
	bot_sp.custom_minimum_size = Vector2(0, 20)
	bot_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list_box.add_child(bot_sp)
