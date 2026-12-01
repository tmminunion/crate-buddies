extends VBoxContainer
# WorkshopPage.gd — Halaman Victory Shop & Bengkel Kustomisasi Buddy bergaya AAA Hexagon HUD Cyber-Esports:
# - Header: tombol KEMBALI cyan ber-chevron, banner trapezoid VICTORY SHOP bermahkota emas dua warna, pil saldo VP emas, & tombol SINKRON
# - Kolom Kiri: Showcase Buddy berbingkai cyber-glass ber-armor sudut emas + cincin radar heksagonal holografik + pil loadout aktif
# - Kolom Kanan: Panel Katalog berbingkai HUD cyan-ke-magenta + 4 tab kategori heksagonal + kartu item dengan lencana swatch heksagon & tombol aksi cyber

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const BuddyCosmetics = preload("res://scripts/BuddyCosmetics.gd")

const NEON: Color = Color(0.16, 0.88, 1.0)
const AQUA: Color = Color(0.14, 0.98, 0.92)
const GOLD: Color = Color(1.0, 0.80, 0.16)
const COPPER: Color = Color(0.94, 0.56, 0.18)
const EMERALD: Color = Color(0.16, 0.96, 0.60)
const MAGENTA: Color = Color(0.88, 0.24, 1.0)

signal back_requested

var _active_slot: String = "finish"
var _vp_pill: VpBalancePill = null
var _status_lbl: Label = null
var _preview: Control = null
var _loadout_box: VBoxContainer = null
var _items_box: VBoxContainer = null
var _tab_btns: Dictionary = {}
var _busy_item: String = ""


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

	static func draw_check(canvas: CanvasItem, center: Vector2, r: float, col: Color, width: float = 2.4) -> void:
		var p1: Vector2 = center + Vector2(-r * 0.66, r * 0.04)
		var p2: Vector2 = center + Vector2(-r * 0.14, r * 0.56)
		var p3: Vector2 = center + Vector2(r * 0.72, -r * 0.52)
		canvas.draw_line(p1, p2, col, width, true)
		canvas.draw_line(p2, p3, col, width, true)

	static func draw_lock(canvas: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		var bw: float = r * 1.12
		var bh: float = r * 0.86
		var body_rect := Rect2(Vector2(center.x - bw * 0.5, center.y - r * 0.08), Vector2(bw, bh))
		canvas.draw_arc(Vector2(center.x, center.y - r * 0.14), r * 0.38, PI, TAU, 14, col, 1.8, true)
		canvas.draw_rect(body_rect, Color(col.r, col.g, col.b, 0.25), true)
		canvas.draw_rect(body_rect, col, false, 1.6)
		canvas.draw_circle(Vector2(center.x, center.y + r * 0.34), maxf(1.2, r * 0.14), col)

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
		var loop := pts.duplicate(); loop.append(pts[0])
		canvas.draw_polyline(loop, col.lightened(0.35), 1.6, true)


# =========================================================================
# IKON VEKTOR RINGAN
# =========================================================================
class VectorIcon extends Control:
	var kind: String = "gem"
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
		elif kind == "crown":
			Gfx.draw_crown(self, c, r, accent, accent_hi)
		elif kind == "check":
			Gfx.draw_check(self, c, r, accent, 2.5)
		elif kind == "lock":
			Gfx.draw_lock(self, c, r, accent)
		elif kind == "gem":
			Gfx.draw_gem(self, c, r, accent)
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
		sz: Vector2 = Vector2(132, 44),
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
		hb.add_theme_constant_override("separation", 6)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(hb)

		if icon_kind != "":
			var ic_col: Color = Color(0.62, 0.74, 0.88) if muted_mode else (accent.lightened(0.45) if icon_kind == "back" else Color(0.98, 0.99, 1.0))
			var ic_sz: Vector2 = Vector2(24, 24) if icon_kind == "back" else Vector2(16, 16)
			hb.add_child(VectorIcon.new(icon_kind, ic_col, ic_sz))

		_lbl = UiTheme.label(label_text, font_sz, Color(0.66, 0.78, 0.92) if muted_mode else Color(0.98, 0.99, 1.0), 4)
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
			bg = Color(accent.r * 0.14 + 0.03, accent.g * 0.16 + 0.06, accent.b * 0.18 + 0.12, 0.84)
			bd = Color(accent.r, accent.g, accent.b, 0.52)
		else:
			var base_bg := Color(accent.r * 0.24 + 0.04, accent.g * 0.28 + 0.06, accent.b * 0.36 + 0.10, 0.95)
			bg = base_bg.lightened(0.16 if prs else (0.10 if hov else 0.0))
			bd = accent.lightened(0.24 if hov else 0.08)

		if not (muted_mode or disabled):
			draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.38 if hov else 0.22), 7.0 if hov else 5.0, true)
		draw_colored_polygon(poly, bg)
		if not (muted_mode or disabled):
			var sheen := PackedVector2Array([
				Vector2(2.0 + cut, 3.0),
				Vector2(w - 2.0 - cut, 3.0),
				Vector2(w - 4.0, h * 0.44),
				Vector2(4.0, h * 0.44),
			])
			draw_colored_polygon(sheen, Color(1.0, 1.0, 1.0, 0.12 if hov else 0.08))
		draw_polyline(loop, bd, 2.2 if not (muted_mode or disabled) else 1.5, true)


# =========================================================================
# BANNER HEADER TENGAH: VICTORY SHOP BERMAHKOTA EMAS
# =========================================================================
class ShopHeaderBanner extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(420, 62)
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

		var l_v := UiTheme.label("VICTORY", 26, Color(0.97, 0.99, 1.0), 6)
		LobbyKit.slant(l_v)
		l_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(l_v)

		var l_s := UiTheme.label("SHOP", 26, GOLD, 6)
		LobbyKit.slant(l_s)
		l_s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(l_s)

		var sub := UiTheme.label("BENGKEL KUSTOMISASI CUP TIP BUDDY", 11, Color(0.86, 0.95, 1.0), 3)
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(sub)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 140.0 or h < 36.0:
			return
		var cx: float = w * 0.5
		var half_top: float = minf(w * 0.48, 276.0)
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
		draw_colored_polygon(top_glaze, Color(0.10, 0.44, 0.88, 0.22))

		var loop := wing.duplicate(); loop.append(wing[0])
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.24), 7.0, true)
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.92), 2.0, true)

		# Sayap diagonal emas kiri & kanan
		draw_line(Vector2(cx - half_top - 18.0, 12.0), Vector2(cx - half_bot - 12.0, h - 8.0), Color(GOLD.r, GOLD.g, GOLD.b, 0.88), 2.8, true)
		draw_line(Vector2(cx + half_top + 18.0, 12.0), Vector2(cx + half_bot + 12.0, h - 8.0), Color(GOLD.r, GOLD.g, GOLD.b, 0.88), 2.8, true)

		var ty: float = h - 13.0
		for i in range(4):
			var dx: float = float(i) * 7.0
			draw_line(Vector2(cx - half_bot + 18.0 + dx, ty + 4.0), Vector2(cx - half_bot + 24.0 + dx, ty - 3.0), Color(GOLD.r, GOLD.g, GOLD.b, 0.78), 2.0, true)
			draw_line(Vector2(cx + half_bot - 18.0 - dx, ty + 4.0), Vector2(cx + half_bot - 24.0 - dx, ty - 3.0), Color(GOLD.r, GOLD.g, GOLD.b, 0.78), 2.0, true)


# =========================================================================
# PIL SALDO VP EMAS CHAMFERED
# =========================================================================
class VpBalancePill extends PanelContainer:
	var _lbl: Label = null

	func _init() -> void:
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 14
		emp.content_margin_right = 14
		emp.content_margin_top = 7
		emp.content_margin_bottom = 7
		add_theme_stylebox_override("panel", emp)

		var hb := HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 7)
		add_child(hb)

		hb.add_child(VectorIcon.new("trophy", GOLD, Vector2(18, 18)))
		_lbl = UiTheme.label("0 VP", 15, Color(1.0, 0.94, 0.68), 4)
		LobbyKit.slant(_lbl)
		hb.add_child(_lbl)

	func set_vp(val: int) -> void:
		if _lbl != null:
			_lbl.text = "%d VP" % val

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 12.0 or h < 12.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 10.0, 1.5, 0.0)
		var loop := poly.duplicate(); loop.append(poly[0])
		draw_colored_polygon(poly, Color(0.18, 0.12, 0.03, 0.92))
		draw_polyline(loop, Color(GOLD.r, GOLD.g, GOLD.b, 0.30), 5.5, true)
		draw_polyline(loop, GOLD.lightened(0.16), 1.8, true)


# =========================================================================
# BINGKAI KIRI SHOWCASE BUDDY (CYBER-GLASS + ARMOR SUDUT EMAS)
# =========================================================================
class BuddyShowcaseFrame extends PanelContainer:
	func _init() -> void:
		custom_minimum_size = Vector2(342, 0)
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 14
		emp.content_margin_right = 14
		emp.content_margin_top = 12
		emp.content_margin_bottom = 12
		add_theme_stylebox_override("panel", emp)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 30.0 or h < 30.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 16.0, 2.5, 0.0)
		var loop := poly.duplicate(); loop.append(poly[0])
		draw_colored_polygon(poly, Color(0.02, 0.07, 0.20, 0.84))
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.24), 7.5, true)
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.82), 2.0, true)

		# Armor sudut emas kanan atas & kiri bawah (senada dengan SeasonProgressPage)
		var tr_arm := PackedVector2Array([
			Vector2(w - 76.0, 2.5),
			Vector2(w - 18.5, 2.5),
			Vector2(w - 2.5, 18.5),
			Vector2(w - 2.5, 64.0),
		])
		draw_polyline(tr_arm, Color(GOLD.r, GOLD.g, GOLD.b, 0.36), 6.5, true)
		draw_polyline(tr_arm, Color(1.0, 0.88, 0.38, 0.96), 3.4, true)

		var bl_arm := PackedVector2Array([
			Vector2(2.5, h - 64.0),
			Vector2(2.5, h - 18.5),
			Vector2(18.5, h - 2.5),
			Vector2(76.0, h - 2.5),
		])
		draw_polyline(bl_arm, Color(GOLD.r, GOLD.g, GOLD.b, 0.36), 6.5, true)
		draw_polyline(bl_arm, Color(1.0, 0.84, 0.24, 0.95), 3.4, true)


# =========================================================================
# BINGKAI KANAN KATALOG (HUD CYAN-KE-MAGENTA + VENT TECH)
# =========================================================================
class ShopCatalogFrame extends PanelContainer:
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

		var br_acc := PackedVector2Array([
			Vector2(maxf(w * 0.68, w - 250.0), h - 2.5),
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
# TAB KATEGORI HEKSAGONAL (FINISH / TOPI / JEJAK / SELEBRASI)
# =========================================================================
class HexTabBtn extends Button:
	var accent: Color = GOLD
	var is_active: bool = false
	var _lbl: Label = null

	func _init(txt: String, col: Color = GOLD) -> void:
		accent = col
		custom_minimum_size = Vector2(0, 42)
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

		var cc := CenterContainer.new()
		cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(cc)

		_lbl = UiTheme.label(txt, 13, Color(0.96, 0.99, 1.0), 4)
		LobbyKit.slant(_lbl)
		_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cc.add_child(_lbl)

		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func set_active(active: bool) -> void:
		is_active = active
		if _lbl != null:
			_lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 0.88) if active else Color(0.72, 0.84, 0.98))
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 20.0 or h < 12.0:
			return
		var hov: bool = is_hovered()
		var cut: float = 11.0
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
			draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.38), 6.5, true)
			draw_colored_polygon(poly, Color(accent.r * 0.28 + 0.05, accent.g * 0.22 + 0.05, accent.b * 0.14 + 0.04, 0.96))
			draw_line(Vector2(cut + 8.0, 3.0), Vector2(w - cut - 8.0, 3.0), Color(1.0, 0.98, 0.78, 0.90), 2.2, true)
			draw_polyline(loop, accent.lightened(0.24), 2.2, true)
		else:
			draw_colored_polygon(poly, Color(0.03, 0.09, 0.22, 0.88 if hov else 0.76))
			draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.65 if hov else 0.38), 1.5, true)


# =========================================================================
# LENCANA SWATCH HEKSAGONAL UNTUK SETIAP ITEM SHOP
# =========================================================================
class HexSwatchBadge extends Control:
	var fill_col: Color = COPPER
	var rim_col: Color = GOLD

	func _init(bg: Color, acc: Color, icon_txt: String) -> void:
		fill_col = bg
		rim_col = acc
		custom_minimum_size = Vector2(56, 56)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

		var cc := CenterContainer.new()
		cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(cc)

		var ic := UiTheme.label(icon_txt, 22, Color(1.0, 1.0, 1.0), 4)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cc.add_child(ic)

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.45
		var hex := Gfx.hex_poly(c, r, -30.0)
		var hex_in := Gfx.hex_poly(c, r * 0.82, -30.0)
		var loop := hex.duplicate(); loop.append(hex[0])
		draw_circle(c, r * 1.18, Color(rim_col.r, rim_col.g, rim_col.b, 0.22))
		draw_colored_polygon(hex, fill_col.darkened(0.18))
		draw_colored_polygon(hex_in, fill_col)
		draw_polyline(loop, Color(rim_col.r, rim_col.g, rim_col.b, 0.42), 5.0, true)
		draw_polyline(loop, rim_col.lightened(0.24), 2.2, true)


# =========================================================================
# KARTU BARIS ITEM SHOP CHAMFERED CYBER-GLASS
# =========================================================================
class ShopItemRowFrame extends PanelContainer:
	var border_col: Color = NEON
	var glow_strong: bool = false

	func _init(bd_col: Color, strong: bool = false) -> void:
		border_col = bd_col
		glow_strong = strong
		custom_minimum_size = Vector2(0, 76)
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
		if w < 24.0 or h < 20.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 12.0, 1.5, 0.0)
		var loop := poly.duplicate(); loop.append(poly[0])
		var bg := Color(border_col.r * 0.14 + 0.03, border_col.g * 0.16 + 0.06, border_col.b * 0.18 + 0.14, 0.92) if glow_strong else Color(0.03, 0.09, 0.22, 0.86)
		draw_colored_polygon(poly, bg)
		draw_line(Vector2(18.0, 2.5), Vector2(w - 18.0, 2.5), Color(border_col.r, border_col.g, border_col.b, 0.34), 1.5, true)
		draw_polyline(loop, Color(border_col.r, border_col.g, border_col.b, 0.32 if glow_strong else 0.18), 5.5, true)
		draw_polyline(loop, Color(border_col.r, border_col.g, border_col.b, 0.94 if glow_strong else 0.68), 1.8, true)


# =========================================================================
# PIL RINGKASAN LOADOUT KIRI
# =========================================================================
class LoadoutPill extends PanelContainer:
	func _init() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 10
		emp.content_margin_right = 10
		emp.content_margin_top = 4
		emp.content_margin_bottom = 4
		add_theme_stylebox_override("panel", emp)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 16.0 or h < 10.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 7.0, 1.0, 0.0)
		var loop := poly.duplicate(); loop.append(poly[0])
		draw_colored_polygon(poly, Color(0.03, 0.09, 0.22, 0.82))
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.42), 1.2, true)


# =========================================================================
# PRATINJAU VEKTOR 2D CUP TIP BUDDY + RADAR HEKSAGONAL HOLOGRAFIK
# =========================================================================
class BuddyPreviewCanvas extends Control:
	var loadout: Dictionary = BuddyCosmetics.DEFAULT_LOADOUT.duplicate(true)
	var _t: float = 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(280, 255)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL

	func set_loadout(ld: Dictionary) -> void:
		loadout = BuddyCosmetics.sanitize_loadout(ld)
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var sz: Vector2 = size
		if sz.x < 40.0 or sz.y < 40.0:
			return
		var cx: float = sz.x * 0.5
		var bob: float = sin(_t * 3.1) * 4.5
		var base_y: float = sz.y * 0.78

		var finish_id: String = String(loadout.get("finish", "finish_copper"))
		var hat_id: String = String(loadout.get("hat", "hat_none"))
		var trail_id: String = String(loadout.get("trail", "trail_none"))
		var celeb_id: String = String(loadout.get("celeb", "celeb_classic"))

		var fin_item: Dictionary = BuddyCosmetics.get_item(finish_id)
		var body_col: Color = fin_item.get("color", Color(0.83, 0.45, 0.21))
		var body_hi: Color = fin_item.get("accent", Color(1.0, 0.74, 0.45))
		var celeb_d: Dictionary = BuddyCosmetics.celeb_theme(celeb_id)
		var accent_col: Color = celeb_d.get("accent", Color(1.0, 0.84, 0.18))
		var rim_col: Color = celeb_d.get("rim", Color(0.20, 0.90, 1.0))

		# 1. Cincin radar heksagonal holografik + aura panggung belakang
		var bg_c := Vector2(cx, sz.y * 0.46)
		var hex_r: float = minf(sz.x, sz.y) * 0.42
		var hex_outer := Gfx.hex_poly(bg_c, hex_r, -30.0 + _t * 6.0)
		var hex_o_loop := hex_outer.duplicate(); hex_o_loop.append(hex_outer[0])
		draw_polyline(hex_o_loop, Color(rim_col.r, rim_col.g, rim_col.b, 0.22), 1.6, true)
		var hex_inner := Gfx.hex_poly(bg_c, hex_r * 0.74, -30.0 - _t * 9.0)
		var hex_i_loop := hex_inner.duplicate(); hex_i_loop.append(hex_inner[0])
		draw_polyline(hex_i_loop, Color(accent_col.r, accent_col.g, accent_col.b, 0.18), 1.4, true)

		draw_circle(Vector2(cx, sz.y * 0.48), minf(sz.x, sz.y) * 0.40, Color(accent_col.r, accent_col.g, accent_col.b, 0.11))
		draw_circle(Vector2(cx, sz.y * 0.48), minf(sz.x, sz.y) * 0.28, Color(rim_col.r, rim_col.g, rim_col.b, 0.12))
		for s_i in range(6):
			var sa: float = _t * 0.9 + TAU * float(s_i) / 6.0
			var sr: float = 86.0 + sin(_t * 2.2 + float(s_i)) * 8.0
			var sp := Vector2(cx + cos(sa) * sr, sz.y * 0.46 + sin(sa) * (sr * 0.62))
			draw_circle(sp, 3.0 if s_i % 2 == 0 else 2.2, Color(accent_col.r, accent_col.g, accent_col.b, 0.55))

		# 2. Podium + efek trail animasi di pijakan kaki
		draw_set_transform(Vector2(cx, base_y + 16.0), 0.0, Vector2(1.0, 0.34))
		draw_circle(Vector2.ZERO, 88.0, Color(0.05, 0.11, 0.24, 0.90))
		draw_arc(Vector2.ZERO, 84.0, 0.0, TAU, 36, Color(rim_col.r, rim_col.g, rim_col.b, 0.85), 4.0)
		if trail_id == "trail_holo":
			var pulse_r: float = 52.0 + fmod(_t * 48.0, 44.0)
			var p_alpha: float = clampf(1.0 - (pulse_r - 52.0) / 44.0, 0.0, 1.0)
			draw_arc(Vector2.ZERO, pulse_r, 0.0, TAU, 32, Color(0.14, 0.94, 1.0, p_alpha * 0.9), 4.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		if trail_id == "trail_sparks" or trail_id == "trail_solar":
			var sp_col: Color = Color(1.0, 0.86, 0.22) if trail_id == "trail_solar" else Color(1.0, 0.54, 0.14)
			for k in range(7):
				var prog: float = fmod(_t * 1.4 + float(k) * 0.19, 1.0)
				var px: float = cx - 58.0 + float(k) * 19.0 + sin(_t * 4.0 + float(k)) * 5.0
				var py: float = base_y + 12.0 - prog * 44.0
				var sz_p: float = (1.0 - prog) * 6.0 + 1.5
				draw_rect(Rect2(px - sz_p * 0.5, py - sz_p * 0.5, sz_p, sz_p), Color(sp_col.r, sp_col.g, sp_col.b, 1.0 - prog))

		# 3. Kaki pendek + sepatu biru
		var by: float = base_y + bob
		for sx in [-22.0, 22.0]:
			draw_rect(Rect2(cx + sx - 10.0, by - 14.0, 20.0, 18.0), body_col.darkened(0.14))
			draw_circle(Vector2(cx + sx, by + 6.0), 14.0, Color(0.09, 0.22, 0.54))
			draw_rect(Rect2(cx + sx - 14.0, by + 10.0, 28.0, 7.0), Color(0.08, 0.10, 0.15))

		# 4. Lengan kiri & kanan mengikuti finish
		for sx in [-56.0, 56.0]:
			draw_rect(Rect2(cx + sx - 12.0, by - 78.0, 24.0, 20.0), Color(0.09, 0.22, 0.54))
			draw_rect(Rect2(cx + sx - 9.0, by - 60.0, 18.0, 34.0), body_col)
			draw_circle(Vector2(cx + sx, by - 22.0), 12.0, Color(0.09, 0.22, 0.54))

		# 5. Badan & kubah Cup Tip (silinder + kubah atas) sesuai finish aktif
		var body_w: float = 96.0
		var body_h: float = 114.0
		var body_top: float = by - 126.0
		draw_circle(Vector2(cx, body_top), body_w * 0.5, body_col)
		draw_rect(Rect2(cx - body_w * 0.5, body_top, body_w, body_h), body_col)
		draw_rect(Rect2(cx - body_w * 0.34, body_top - 10.0, 16.0, body_h + 6.0), Color(body_hi.r, body_hi.g, body_hi.b, 0.42))
		draw_circle(Vector2(cx - 18.0, body_top - 18.0), 13.0, Color(body_hi.r, body_hi.g, body_hi.b, 0.38))
		if finish_id == "finish_plasma":
			draw_arc(Vector2(cx, body_top), body_w * 0.52, PI, TAU, 24, Color(0.58, 0.28, 1.0, 0.85), 3.5)

		# 6. Cincin baju tim biru + garis neon cyan
		draw_rect(Rect2(cx - body_w * 0.5 - 3.0, by - 66.0, body_w + 6.0, 52.0), Color(0.09, 0.22, 0.54))
		draw_rect(Rect2(cx - body_w * 0.5 - 3.0, by - 44.0, body_w + 6.0, 6.0), Color(0.16, 0.92, 1.0))
		draw_rect(Rect2(cx - 15.0, by - 60.0, 30.0, 12.0), Color(0.86, 0.90, 0.96))

		# 7. Ikat kepala + headphone
		draw_rect(Rect2(cx - body_w * 0.5 - 2.0, body_top - 10.0, body_w + 4.0, 16.0), Color(0.09, 0.22, 0.54))
		for sx in [-52.0, 52.0]:
			draw_rect(Rect2(cx + sx - 8.0, body_top - 18.0, 16.0, 32.0), Color(0.10, 0.12, 0.18))
			draw_rect(Rect2(cx + sx - 4.0, body_top - 12.0, 8.0, 20.0), Color(0.16, 0.92, 1.0))

		# 8. Mata ekspresif + alis + senyum
		for sx in [-18.0, 18.0]:
			draw_circle(Vector2(cx + sx, body_top + 24.0), 12.0, Color(0.98, 0.99, 1.0))
			draw_circle(Vector2(cx + sx, body_top + 25.0), 6.5, Color(0.08, 0.10, 0.15))
			draw_circle(Vector2(cx + sx - 2.5, body_top + 22.0), 2.3, Color(1, 1, 1))
		draw_line(Vector2(cx - 28.0, body_top + 8.0), Vector2(cx - 8.0, body_top + 12.0), Color(0.08, 0.10, 0.15), 4.0)
		draw_line(Vector2(cx + 28.0, body_top + 8.0), Vector2(cx + 8.0, body_top + 12.0), Color(0.08, 0.10, 0.15), 4.0)
		draw_arc(Vector2(cx, body_top + 38.0), 10.0, 0.25, PI - 0.25, 14, Color(0.08, 0.10, 0.15), 3.2)

		# 9. Aksesori Kepala (hat)
		if hat_id == "hat_visor":
			draw_rect(Rect2(cx - 46.0, body_top - 22.0, 92.0, 28.0), Color(0.10, 0.14, 0.22))
			draw_rect(Rect2(cx - 38.0, body_top - 16.0, 76.0, 14.0), Color(0.14, 0.94, 1.0))
		elif hat_id == "hat_hardhat":
			draw_circle(Vector2(cx, body_top - 26.0), 46.0, Color(1.0, 0.78, 0.08))
			draw_rect(Rect2(cx - 56.0, body_top - 28.0, 112.0, 11.0), Color(0.95, 0.70, 0.05))
			draw_rect(Rect2(cx - 12.0, body_top - 42.0, 24.0, 14.0), Color(0.12, 0.15, 0.20))
			draw_circle(Vector2(cx, body_top - 35.0), 5.5, Color(0.95, 1.0, 0.90))
		elif hat_id == "hat_crown":
			var cy_base: float = body_top - 42.0
			var pts := PackedVector2Array([
				Vector2(cx - 34.0, cy_base),
				Vector2(cx - 38.0, cy_base - 26.0),
				Vector2(cx - 16.0, cy_base - 12.0),
				Vector2(cx, cy_base - 34.0),
				Vector2(cx + 16.0, cy_base - 12.0),
				Vector2(cx + 38.0, cy_base - 26.0),
				Vector2(cx + 34.0, cy_base),
			])
			draw_colored_polygon(pts, Color(1.0, 0.82, 0.16))
			draw_polyline(pts, Color(1.0, 0.95, 0.62), 2.0, true)
			draw_circle(Vector2(cx, cy_base - 9.0), 5.5, Color(0.16, 0.95, 1.0))


# =========================================================================
# LIFECYCLE & LAYOUT UTAMA
# =========================================================================
func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	_build_ui()
	_connect_signals()
	refresh()

func _build_ui() -> void:
	# 1. HEADER CYBER-ESPORTS (KEMBALI · BANNER VICTORY SHOP · VP PILL · SINKRON)
	var head := HBoxContainer.new()
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 10)
	add_child(head)

	var back_btn := CyberActionBtn.new("KEMBALI", NEON, "back", Vector2(138, 46), 14, false)
	back_btn.pressed.connect(func(): back_requested.emit())
	head.add_child(back_btn)

	head.add_child(ShopHeaderBanner.new())

	var right_hb := HBoxContainer.new()
	right_hb.alignment = BoxContainer.ALIGNMENT_END
	right_hb.add_theme_constant_override("separation", 8)
	head.add_child(right_hb)

	_vp_pill = VpBalancePill.new()
	right_hb.add_child(_vp_pill)

	var sync_b := CyberActionBtn.new("SINKRON", NEON, "refresh", Vector2(126, 46), 14, false)
	sync_b.pressed.connect(_on_sync_pressed)
	right_hb.add_child(sync_b)

	# 2. BODY 2 KOLOM: KIRI SHOWCASE BUDDY, KANAN KATALOG HEKSAGONAL
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	add_child(body)

	# Kolom Kiri — Showcase Buddy
	var left_card := BuddyShowcaseFrame.new()
	body.add_child(left_card)

	var left_vb := VBoxContainer.new()
	left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vb.add_theme_constant_override("separation", 8)
	left_card.add_child(left_vb)

	var sec_hb := HBoxContainer.new()
	sec_hb.alignment = BoxContainer.ALIGNMENT_BEGIN
	sec_hb.add_theme_constant_override("separation", 7)
	left_vb.add_child(sec_hb)
	sec_hb.add_child(VectorIcon.new("hexstar", GOLD, Vector2(20, 20)))
	var sec_l := UiTheme.label("PRATINJAU BUDDY AKTIF", 14, Color(0.96, 0.99, 1.0), 4)
	LobbyKit.slant(sec_l)
	sec_hb.add_child(sec_l)

	_preview = BuddyPreviewCanvas.new()
	left_vb.add_child(_preview)

	_loadout_box = VBoxContainer.new()
	_loadout_box.add_theme_constant_override("separation", 5)
	left_vb.add_child(_loadout_box)

	var tip_l := UiTheme.label("Semua item murni kosmetik · Beli pakai VP hasil menang!", 11, Color(0.70, 0.84, 0.98), 2)
	tip_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left_vb.add_child(tip_l)

	# Kolom Kanan — Tab Kategori Heksagonal + Katalog
	var right_card := ShopCatalogFrame.new()
	body.add_child(right_card)

	var right_vb := VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_theme_constant_override("separation", 10)
	right_card.add_child(right_vb)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 7)
	right_vb.add_child(tabs)

	for slot in BuddyCosmetics.SLOT_ORDER:
		var lbl: String = String(BuddyCosmetics.SLOT_META[slot]["label"])
		var tb := HexTabBtn.new(lbl.to_upper(), GOLD)
		var cap_slot: String = String(slot)
		tb.pressed.connect(func(): _select_slot(cap_slot))
		tabs.add_child(tb)
		_tab_btns[cap_slot] = tb

	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_child(sc)

	_items_box = VBoxContainer.new()
	_items_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_box.add_theme_constant_override("separation", 9)
	sc.add_child(_items_box)

	_status_lbl = UiTheme.label("Pilih kosmetik favoritmu untuk dipasang atau dibeli dengan VP.", 12, Color(0.78, 0.90, 1.0), 2)
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	right_vb.add_child(_status_lbl)

func _connect_signals() -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc == null:
		return
	if rc.has_signal("shop_loaded") and not rc.shop_loaded.is_connected(_on_shop_loaded):
		rc.shop_loaded.connect(_on_shop_loaded)
	if rc.has_signal("item_purchased") and not rc.item_purchased.is_connected(_on_item_purchased):
		rc.item_purchased.connect(_on_item_purchased)
	if rc.has_signal("cosmetics_changed") and not rc.cosmetics_changed.is_connected(_on_cosmetics_changed):
		rc.cosmetics_changed.connect(_on_cosmetics_changed)

func refresh() -> void:
	_redraw_all()
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and rc.has_method("fetch_shop"):
		rc.fetch_shop()

func refresh_all() -> void:
	refresh()

func _on_sync_pressed() -> void:
	_set_status("Menyinkronkan saldo VP & inventaris dari server...", NEON)
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and rc.has_method("fetch_shop"):
		rc.fetch_shop()

func _select_slot(slot: String) -> void:
	_active_slot = slot
	_redraw_all()

func _set_status(msg: String, col: Color = Color(0.78, 0.90, 1.0)) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", col)

func _on_shop_loaded(ok: bool, _data: Dictionary) -> void:
	_busy_item = ""
	if ok:
		_set_status("Victory Shop tersinkron dengan server!", EMERALD)
	else:
		_set_status("Mode offline · menampilkan katalog & loadout lokal tersimpan.", Color(0.98, 0.80, 0.36))
	_redraw_all()

func _on_item_purchased(ok: bool, _item_id: String, message: String) -> void:
	_busy_item = ""
	if ok:
		_set_status(message, EMERALD)
	else:
		_set_status(message, Color(1.0, 0.48, 0.42))
	_redraw_all()

func _on_cosmetics_changed(_loadout: Dictionary) -> void:
	_redraw_all()

func _redraw_all() -> void:
	var rc: Node = get_node_or_null("/root/RankingClient")
	var vp_val: int = int(rc.vp_total) if (rc != null and "vp_total" in rc) else 0
	var ld: Dictionary = rc.get_equipped_cosmetics() if (rc != null and rc.has_method("get_equipped_cosmetics")) else BuddyCosmetics.DEFAULT_LOADOUT.duplicate(true)
	var srv_cat: Array = rc.shop_catalog if (rc != null and "shop_catalog" in rc) else []

	if _vp_pill != null:
		_vp_pill.set_vp(vp_val)
	if _preview != null and _preview.has_method("set_loadout"):
		_preview.set_loadout(ld)

	for s_key in _tab_btns.keys():
		var tb: HexTabBtn = _tab_btns[s_key] as HexTabBtn
		if tb != null:
			tb.set_active(String(s_key) == _active_slot)

	# Ringkasan loadout aktif di kiri dalam pil chamfered
	if _loadout_box != null:
		for ch in _loadout_box.get_children():
			ch.queue_free()
		for slot in BuddyCosmetics.SLOT_ORDER:
			var cur_id: String = String(ld.get(slot, BuddyCosmetics.DEFAULT_LOADOUT[slot]))
			var info: Dictionary = BuddyCosmetics.get_item(cur_id)
			var lp := LoadoutPill.new()
			_loadout_box.add_child(lp)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			lp.add_child(row)
			var k_l := UiTheme.label(String(BuddyCosmetics.SLOT_META[slot]["short"]).to_upper(), 11, Color(0.68, 0.84, 0.98), 2)
			k_l.custom_minimum_size = Vector2(76, 0)
			k_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			row.add_child(k_l)
			var v_txt: String = "%s %s" % [String(info.get("icon", "•")), String(info.get("title", cur_id))]
			var v_l := UiTheme.label(v_txt, 12, GOLD, 2)
			v_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			row.add_child(v_l)

	# Daftar kartu item di tab aktif
	if _items_box == null:
		return
	for ch in _items_box.get_children():
		ch.queue_free()

	var items: Array = BuddyCosmetics.items_for_slot(_active_slot, srv_cat)
	var equipped_id: String = String(ld.get(_active_slot, ""))
	for item in items:
		var iid: String = String(item["item_id"])
		var cost: int = maxi(0, int(item.get("cost_vp", 0)))
		var owned: bool = (cost <= 0) or (rc != null and rc.has_method("is_cosmetic_owned") and rc.is_cosmetic_owned(iid))
		var equipped: bool = (iid == equipped_id)
		var can_buy: bool = (not owned) and (vp_val >= cost)

		var border_col: Color = EMERALD if equipped else (NEON if owned else (GOLD if can_buy else Color(0.28, 0.44, 0.68)))
		var card := ShopItemRowFrame.new(border_col, equipped or can_buy)
		_items_box.add_child(card)

		var hb := HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 12)
		card.add_child(hb)

		# Lencana Swatch Heksagonal
		var sw_col: Color = item.get("color", COPPER)
		var sw_acc: Color = item.get("accent", GOLD)
		hb.add_child(HexSwatchBadge.new(sw_col, sw_acc, String(item.get("icon", "✦"))))

		# Info Item
		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		info_vb.add_theme_constant_override("separation", 2)
		hb.add_child(info_vb)

		var name_l := UiTheme.label(String(item.get("title", iid)), 16, Color(0.98, 0.99, 1.0), 4)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		info_vb.add_child(name_l)

		var sub_l := UiTheme.label(String(item.get("subtitle", "")), 12, Color(0.76, 0.88, 1.0), 2)
		sub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_vb.add_child(sub_l)

		var pr_hb := HBoxContainer.new()
		pr_hb.alignment = BoxContainer.ALIGNMENT_BEGIN
		pr_hb.add_theme_constant_override("separation", 5)
		info_vb.add_child(pr_hb)
		if cost > 0 and not owned:
			pr_hb.add_child(VectorIcon.new("trophy", GOLD, Vector2(14, 14)))
		var price_txt: String = "GRATIS · Default" if cost <= 0 else ("DIMILIKI" if owned else "Harga: %d VP" % cost)
		var price_col: Color = EMERALD if owned else GOLD
		var price_l := UiTheme.label(price_txt, 12, price_col, 2)
		price_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		pr_hb.add_child(price_l)

		# Tombol Aksi Cyber
		var btn_txt: String = ""
		var btn_col: Color = NEON
		var btn_ico: String = ""
		var btn_disabled: bool = false
		var btn_muted: bool = false
		if equipped:
			btn_txt = "DIPAKAI"
			btn_col = EMERALD
			btn_ico = "check"
			btn_disabled = true
			btn_muted = true
		elif owned:
			btn_txt = "PASANG"
			btn_col = NEON
			btn_ico = "check"
		elif _busy_item == iid:
			btn_txt = "MEMBELI..."
			btn_col = GOLD
			btn_disabled = true
			btn_muted = true
		elif vp_val >= cost:
			btn_txt = "BELI · %d VP" % cost
			btn_col = GOLD
			btn_ico = "trophy"
		else:
			btn_txt = "%d VP" % cost
			btn_col = Color(0.28, 0.44, 0.68)
			btn_ico = "lock"
			btn_disabled = true
			btn_muted = true

		var act_b := CyberActionBtn.new(btn_txt, btn_col, btn_ico, Vector2(142, 46), 13, btn_muted)
		act_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		act_b.disabled = btn_disabled
		var cap_id: String = iid
		var cap_slot: String = _active_slot
		var cap_owned: bool = owned
		var cap_title: String = String(item.get("title", iid))
		act_b.pressed.connect(func():
			var rcn: Node = get_node_or_null("/root/RankingClient")
			if rcn == null:
				return
			if cap_owned:
				if rcn.has_method("equip_cosmetic") and rcn.equip_cosmetic(cap_slot, cap_id):
					_set_status("%s berhasil dipasang ke Buddy!" % cap_title, EMERALD)
			else:
				_busy_item = cap_id
				_set_status("Memproses pembelian %s..." % cap_title, GOLD)
				_redraw_all()
				if rcn.has_method("buy_cosmetic"):
					rcn.buy_cosmetic(cap_id)
		)
		hb.add_child(act_b)
