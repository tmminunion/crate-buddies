extends VBoxContainer
# RacingLobby.gd — Lobi terisolasi untuk mode CUP RACING bergaya AAA Cyber-Esports Hexagon HUD:
# - Header: tombol KEMBALI cyan ber-chevron, banner trapezoid CUP RACING (6 RACERS · DRIFT & ITEM CIRCUIT),
#   dan 2 pil status chamfered (6 PEMBALAP oranye · DRIFT + ITEM cyan)
# - Kolom Kiri: Bingkai HUD cyan-ke-oranye berisi Panggung Hologram Kart (KartShowcaseStage),
#   4 bar telemetri statistik live (KECEPATAN, AKSELERASI, KELINCAHAN, KETAHANAN),
#   4 pelat livery warna kart bersayap, pemilih jumlah lap heksagonal, & strip tips drift
# - Kolom Kanan: Bingkai HUD emas-ke-cyan berisi MapCarousel futuristik, pemilih variasi trek 3D +
#   toggle efek grafis, pemilih AI Level, grid 3x3 kelas kendaraan (9 kelas), & CTA emas START CUP RACING >>

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const SubWidgets = preload("res://scripts/SubLobbyWidgets.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const MapLoader = preload("res://scripts/MapLoader.gd")
const RaceTrackScript = preload("res://modes/racing/RaceTrack.gd")
const KartRacerScript = preload("res://modes/racing/KartRacer.gd")
const RacingCatalog = preload("res://modes/racing/RacingCatalog.gd")

const NEON: Color = Color(0.16, 0.88, 1.0)
const AQUA: Color = Color(0.14, 0.98, 0.92)
const ORANGE: Color = Color(1.0, 0.56, 0.14)
const GOLD: Color = Color(1.0, 0.80, 0.16)
const EMERALD: Color = Color(0.14, 0.94, 0.56)
const VIOLET: Color = Color(0.66, 0.28, 1.0)
const MAGENTA: Color = Color(0.88, 0.24, 1.0)

signal back_requested
signal state_changed(state: Dictionary)
signal start_mode_requested(mode_id: String, options: Dictionary)

var _state: Dictionary = {"map": MapLoader.DEFAULT_ID, "diff": "normal", "pc": 0, "ec": 1}

var _race_laps: int = 3
var _race_mode: String = "gp"
var _race_fx: String = "high"
var _fx_toggle: HexChipBtn = null
var _race_track: String = ""
var _race_class: String = "speedster"
var _race_acc: String = "acc_none"

var _showcase: KartShowcaseStage = null
var _stats_box: TelemetryStatsBox = null
var _race_swatches: Dictionary = {}
var _race_lap_btns: Dictionary = {}
var _mode_btns: Dictionary = {}
var _map_carousel: SubWidgets.MapCarousel = null
var _trk_row: HBoxContainer = null
var _trk_btns: Dictionary = {}
var _trk_map_built: String = ""
var _race_diff_btns: Dictionary = {}
var _cls_btns: Dictionary = {}
var _acc_btns: Dictionary = {}
var _rc_unlock_row: HBoxContainer = null
var _rc_unlock_lbl: Label = null
var _rc_buy_btn: Button = null
var _rc_buy_id: String = ""
var _rc_buy_pending: bool = false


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

	static func draw_double_chevron(ci: CanvasItem, center: Vector2, sz: float, dir: float, col: Color, w: float = 2.2) -> void:
		for off in [-sz * 0.34, sz * 0.24]:
			var cx: float = center.x + off * dir
			var pts := PackedVector2Array([
				Vector2(cx - sz * 0.32 * dir, center.y - sz * 0.56),
				Vector2(cx + sz * 0.28 * dir, center.y),
				Vector2(cx - sz * 0.32 * dir, center.y + sz * 0.56),
			])
			ci.draw_polyline(pts, col, w, true)

	static func draw_flag(ci: CanvasItem, center: Vector2, r: float, col: Color, hi: Color = Color(1.0, 0.96, 0.80)) -> void:
		# Tiang bendera miring
		var pole_top := Vector2(center.x - r * 0.65, center.y - r * 0.80)
		var pole_bot := Vector2(center.x - r * 0.85, center.y + r * 0.85)
		ci.draw_line(pole_top, pole_bot, hi, 2.4, true)
		ci.draw_circle(pole_top, 2.2, col)
		# Kain bendera balap kotak-kotak 3x2
		var fw: float = r * 1.48
		var fh: float = r * 0.92
		var ox: float = pole_top.x + 2.0
		var oy: float = pole_top.y + 1.0
		var cw: float = fw / 3.0
		var ch: float = fh / 2.0
		for row in range(2):
			for col_i in range(3):
				var wave_y: float = sin(float(col_i) * 1.2) * 1.6
				var p0 := Vector2(ox + float(col_i) * cw, oy + float(row) * ch + wave_y)
				var p1 := Vector2(p0.x + cw, p0.y + sin(float(col_i + 1) * 1.2) * 1.6 - wave_y)
				var p2 := Vector2(p1.x, p1.y + ch)
				var p3 := Vector2(p0.x, p0.y + ch)
				var is_light: bool = ((row + col_i) % 2 == 0)
				var sq_col: Color = hi if is_light else col.darkened(0.42)
				ci.draw_colored_polygon(PackedVector2Array([p0, p1, p2, p3]), sq_col)
		var border_pts := PackedVector2Array([
			Vector2(ox, oy),
			Vector2(ox + fw, oy + sin(3.6) * 1.6),
			Vector2(ox + fw, oy + fh + sin(3.6) * 1.6),
			Vector2(ox, oy + fh),
			Vector2(ox, oy),
		])
		ci.draw_polyline(border_pts, col, 1.5, true)

	static func draw_bolt(ci: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array([
			center + Vector2(r * 0.16, -r * 0.92),
			center + Vector2(-r * 0.56, r * 0.08),
			center + Vector2(-r * 0.02, r * 0.08),
			center + Vector2(-r * 0.20, r * 0.92),
			center + Vector2(r * 0.58, -r * 0.10),
			center + Vector2(r * 0.04, -r * 0.10),
		])
		ci.draw_colored_polygon(pts, col)

	static func draw_wings(ci: CanvasItem, center: Vector2, r: float, col: Color) -> void:
		var hi: Color = col.lightened(0.35)
		var sh := PackedVector2Array([
			center + Vector2(0.0, -r * 0.68),
			center + Vector2(r * 0.42, -r * 0.34),
			center + Vector2(r * 0.34, r * 0.36),
			center + Vector2(0.0, r * 0.72),
			center + Vector2(-r * 0.34, r * 0.36),
			center + Vector2(-r * 0.42, -r * 0.34),
		])
		for sgn in [-1.0, 1.0]:
			for f in range(3):
				var fy: float = -r * 0.30 + float(f) * r * 0.24
				var fw: float = r * (1.06 - float(f) * 0.14)
				var wing := PackedVector2Array([
					center + Vector2(sgn * r * 0.36, fy - r * 0.08),
					center + Vector2(sgn * fw, fy - r * 0.20),
					center + Vector2(sgn * (fw - r * 0.12), fy + r * 0.08),
					center + Vector2(sgn * r * 0.36, fy + r * 0.10),
				])
				ci.draw_colored_polygon(wing, hi if f == 0 else col)
		ci.draw_colored_polygon(sh, col.darkened(0.18))
		var sloop := sh.duplicate()
		sloop.append(sh[0])
		ci.draw_polyline(sloop, hi, 1.4, true)

	static func draw_check(ci: CanvasItem, center: Vector2, r: float, col: Color, w: float = 2.6) -> void:
		var pts := PackedVector2Array([
			center + Vector2(-r * 0.58, r * 0.04),
			center + Vector2(-r * 0.14, r * 0.50),
			center + Vector2(r * 0.64, -r * 0.48),
		])
		ci.draw_polyline(pts, col, w, true)

	static func draw_gradient_chamfer(ci: CanvasItem, poly: PackedVector2Array, col_l: Color, col_r: Color, width: float, alpha_mul: float = 1.0) -> void:
		var n: int = poly.size()
		for i in range(n):
			var a: Vector2 = poly[i]
			var b: Vector2 = poly[(i + 1) % n]
			var t: float = float(i) / float(n)
			var seg_col: Color = col_l.lerp(col_r, absf(t * 2.0 - 1.0))
			seg_col.a *= alpha_mul
			ci.draw_line(a, b, seg_col, width, true)

	static func draw_corner_armor(ci: CanvasItem, w: float, h: float, cut: float, inset: float, col: Color, arm: float = 14.0) -> void:
		var l: float = inset
		var r: float = w - inset
		var t: float = inset
		var b: float = h - inset
		var c: float = minf(cut, minf(w, h) * 0.32)
		# Kiri atas
		ci.draw_polyline(PackedVector2Array([
			Vector2(l, t + c + arm),
			Vector2(l, t + c),
			Vector2(l + c, t),
			Vector2(l + c + arm, t),
		]), col, 2.4, true)
		# Kanan atas
		ci.draw_polyline(PackedVector2Array([
			Vector2(r - c - arm, t),
			Vector2(r - c, t),
			Vector2(r, t + c),
			Vector2(r, t + c + arm),
		]), col, 2.4, true)
		# Kanan bawah
		ci.draw_polyline(PackedVector2Array([
			Vector2(r, b - c - arm),
			Vector2(r, b - c),
			Vector2(r - c, b),
			Vector2(r - c - arm, b),
		]), col, 2.4, true)
		# Kiri bawah
		ci.draw_polyline(PackedVector2Array([
			Vector2(l + c + arm, b),
			Vector2(l + c, b),
			Vector2(l, b - c),
			Vector2(l, b - c - arm),
		]), col, 2.4, true)


# =========================================================================
# IKON VEKTOR RINGAN
# =========================================================================
class VectorIcon extends Control:
	var kind: String = "flag"
	var accent: Color = Color(1.0, 1.0, 1.0)
	var accent_hi: Color = Color(1.0, 0.96, 0.78)

	func _init(icon_kind: String, col: Color, sz: Vector2 = Vector2(20, 20), hi: Color = Color(1.0, 0.96, 0.78)) -> void:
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
			draw_arc(c, r * 0.98, 0.0, TAU, 22, Color(accent.r, accent.g, accent.b, 0.88), 1.6, true)
			Gfx.draw_double_chevron(self, c, r * 0.62, -1.0, Color(0.96, 0.99, 1.0))
		elif kind == "chevron_r":
			Gfx.draw_double_chevron(self, c, r * 0.74, 1.0, accent, 2.5)
		elif kind == "flag":
			Gfx.draw_flag(self, c, r, accent, accent_hi)
		elif kind == "bolt":
			Gfx.draw_bolt(self, c, r, accent)
		elif kind == "wings":
			Gfx.draw_wings(self, c, r * 0.95, accent)
		elif kind == "check":
			Gfx.draw_check(self, c, r, accent, 2.4)
		elif kind == "dot":
			draw_circle(c, r * 0.85, Color(accent.r, accent.g, accent.b, 0.28))
			draw_circle(c, r * 0.50, accent)


# =========================================================================
# TOMBOL KEMBALI CYBER CHAMFERED
# =========================================================================
class CyberBackBtn extends Button:
	var accent: Color = NEON

	func _init(txt: String = "KEMBALI", col: Color = NEON, sz: Vector2 = Vector2(138, 46)) -> void:
		accent = col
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
		hb.add_theme_constant_override("separation", 8)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(hb)

		hb.add_child(VectorIcon.new("back", accent, Vector2(22, 22)))
		var lbl := UiTheme.label(txt, 14, Color(0.96, 0.99, 1.0), 4)
		LobbyKit.slant(lbl)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(lbl)

		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 10.0 or h < 10.0:
			return
		var hov: bool = is_hovered()
		var prs: bool = button_pressed
		var poly := Gfx.chamfer_poly(w, h, 11.0, 2.0)
		var loop := poly.duplicate()
		loop.append(poly[0])
		var bg := Color(0.04, 0.12, 0.24, 0.94)
		if prs:
			bg = Color(0.08, 0.24, 0.40, 0.98)
		elif hov:
			bg = Color(0.06, 0.18, 0.34, 0.96)
		draw_colored_polygon(poly, bg)
		# Highlight strip tipis di atas
		draw_line(Vector2(15.0, 4.0), Vector2(w - 15.0, 4.0), Color(accent.r, accent.g, accent.b, 0.45 if hov else 0.22), 2.0, true)
		# Outer glow + core rim
		draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.40 if hov else 0.22), 6.0, true)
		draw_polyline(loop, accent.lightened(0.28) if hov else accent, 2.2, true)


# =========================================================================
# PIL STATUS HEADER CHAMFERED
# =========================================================================
class StatusPill extends Control:
	var accent: Color = ORANGE
	var _lbl: Label = null

	func _init(txt: String, col: Color, ico_kind: String = "dot", min_w: float = 122.0) -> void:
		accent = col
		custom_minimum_size = Vector2(min_w, 34)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

		var hb := HBoxContainer.new()
		hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 6)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(hb)

		hb.add_child(VectorIcon.new(ico_kind, accent, Vector2(14, 14)))
		_lbl = UiTheme.label(txt, 12, Color(0.96, 0.99, 1.0), 3)
		LobbyKit.slant(_lbl)
		_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(_lbl)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 10.0 or h < 10.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 8.0, 1.5)
		var loop := poly.duplicate()
		loop.append(poly[0])
		draw_colored_polygon(poly, Color(0.03, 0.08, 0.18, 0.90))
		draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.30), 4.5, true)
		draw_polyline(loop, accent, 1.8, true)


# =========================================================================
# HEADER BANNER TRAPEZOID AAA CYBER-ESPORTS
# =========================================================================
class CyberHeaderBanner extends HBoxContainer:
	class CenterBanner extends Control:
		func _init() -> void:
			size_flags_horizontal = Control.SIZE_EXPAND_FILL
			custom_minimum_size = Vector2(340, 62)
			mouse_filter = Control.MOUSE_FILTER_IGNORE

			var vb := VBoxContainer.new()
			vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			vb.alignment = BoxContainer.ALIGNMENT_CENTER
			vb.add_theme_constant_override("separation", 0)
			vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(vb)

			var title_row := HBoxContainer.new()
			title_row.alignment = BoxContainer.ALIGNMENT_CENTER
			title_row.add_theme_constant_override("separation", 8)
			title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_child(title_row)

			title_row.add_child(VectorIcon.new("flag", ORANGE, Vector2(24, 24), GOLD))
			var l1 := UiTheme.label("CUP", 24, Color(0.98, 0.99, 1.0), 6)
			LobbyKit.slant(l1)
			l1.mouse_filter = Control.MOUSE_FILTER_IGNORE
			title_row.add_child(l1)

			var l2 := UiTheme.label("RACING", 24, GOLD, 6)
			LobbyKit.slant(l2)
			l2.mouse_filter = Control.MOUSE_FILTER_IGNORE
			title_row.add_child(l2)
			title_row.add_child(VectorIcon.new("bolt", NEON, Vector2(20, 20)))

			var sub := UiTheme.label("6 RACERS  ·  DRIFT & ITEM CIRCUIT", 10, Color(0.68, 0.90, 1.0, 0.92), 2)
			sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_child(sub)

		func _draw() -> void:
			var w: float = size.x
			var h: float = size.y
			if w < 40.0 or h < 20.0:
				return
			# Trapezoid cyber dengan chamfer bawah & sayap samping
			var inset_x: float = 16.0
			var poly := PackedVector2Array([
				Vector2(inset_x + 14.0, 3.0),
				Vector2(w - inset_x - 14.0, 3.0),
				Vector2(w - inset_x, 15.0),
				Vector2(w - inset_x - 18.0, h - 4.0),
				Vector2(inset_x + 18.0, h - 4.0),
				Vector2(inset_x, 15.0),
			])
			draw_colored_polygon(poly, Color(0.03, 0.07, 0.17, 0.95))
			# Pendaran emas-oranye tipis di tengah bawah
			var glow_r := Rect2(w * 0.24, h * 0.52, w * 0.52, h * 0.36)
			draw_rect(glow_r, Color(ORANGE.r, ORANGE.g, ORANGE.b, 0.10))
			# Garis diagonal vent samping kiri & kanan
			for i in range(3):
				var lx: float = inset_x + 28.0 + float(i) * 9.0
				draw_line(Vector2(lx, 12.0), Vector2(lx - 6.0, 24.0), Color(NEON.r, NEON.g, NEON.b, 0.36), 2.0, true)
				var rx: float = w - inset_x - 28.0 - float(i) * 9.0
				draw_line(Vector2(rx, 12.0), Vector2(rx + 6.0, 24.0), Color(ORANGE.r, ORANGE.g, ORANGE.b, 0.36), 2.0, true)
			# Border gradien cyan -> oranye
			Gfx.draw_gradient_chamfer(self, poly, NEON, ORANGE, 6.0, 0.26)
			Gfx.draw_gradient_chamfer(self, poly, NEON, GOLD, 2.2, 0.98)
			# Aksen emas di tengah atas & bawah
			draw_line(Vector2(w * 0.34, 3.0), Vector2(w * 0.66, 3.0), GOLD, 3.0, true)
			draw_line(Vector2(w * 0.38, h - 4.0), Vector2(w * 0.62, h - 4.0), ORANGE, 2.6, true)

	func _init(on_back: Callable) -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(0, 62)
		alignment = BoxContainer.ALIGNMENT_CENTER
		add_theme_constant_override("separation", 10)

		var back_btn := CyberBackBtn.new("KEMBALI", NEON, Vector2(138, 46))
		back_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		back_btn.pressed.connect(on_back)
		add_child(back_btn)

		add_child(CenterBanner.new())

		var pills := HBoxContainer.new()
		pills.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pills.add_theme_constant_override("separation", 8)
		add_child(pills)
		pills.add_child(StatusPill.new("6 PEMBALAP", ORANGE, "flag", 122.0))
		pills.add_child(StatusPill.new("DRIFT + ITEM", NEON, "bolt", 122.0))


# =========================================================================
# BINGKAI HUD CHAMFERED-OCTAGON BER-ARMOR SUDUT EMAS
# =========================================================================
class HudFrame extends PanelContainer:
	var accent_l: Color = NEON
	var accent_r: Color = ORANGE
	var body: VBoxContainer = null
	var _title_lbl: Label = null

	func _init(title_txt: String, col_l: Color = NEON, col_r: Color = ORANGE, tag_txt: String = "") -> void:
		accent_l = col_l
		accent_r = col_r
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL

		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 14.0
		emp.content_margin_right = 14.0
		emp.content_margin_top = 10.0
		emp.content_margin_bottom = 12.0
		add_theme_stylebox_override("panel", emp)

		var outer := VBoxContainer.new()
		outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		outer.add_theme_constant_override("separation", 8)
		add_child(outer)

		# Header strip di atas panel
		var hdr := HBoxContainer.new()
		hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hdr.alignment = BoxContainer.ALIGNMENT_CENTER
		hdr.add_theme_constant_override("separation", 8)
		outer.add_child(hdr)

		hdr.add_child(VectorIcon.new("dot", accent_l, Vector2(12, 12)))
		_title_lbl = UiTheme.label(title_txt, 14, Color(0.95, 0.98, 1.0), 4)
		LobbyKit.slant(_title_lbl)
		_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hdr.add_child(_title_lbl)

		if tag_txt != "":
			var tag_l := UiTheme.label(tag_txt, 11, accent_r.lightened(0.22), 2)
			LobbyKit.slant(tag_l)
			hdr.add_child(tag_l)

		# Garis pemisah neon tipis
		var div := ColorRect.new()
		div.custom_minimum_size = Vector2(0, 2)
		div.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		div.color = Color(accent_l.r, accent_l.g, accent_l.b, 0.34)
		div.mouse_filter = Control.MOUSE_FILTER_IGNORE
		outer.add_child(div)

		body = VBoxContainer.new()
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.add_theme_constant_override("separation", 7)
		outer.add_child(body)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 24.0 or h < 24.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 16.0, 2.5)
		draw_colored_polygon(poly, Color(0.024, 0.056, 0.135, 0.94))
		# Header backdrop halus di atas
		var top_poly := PackedVector2Array([
			Vector2(18.5, 2.5),
			Vector2(w - 18.5, 2.5),
			Vector2(w - 2.5, 18.5),
			Vector2(w - 2.5, 35.0),
			Vector2(2.5, 35.0),
			Vector2(2.5, 18.5),
		])
		draw_colored_polygon(top_poly, Color(accent_l.r, accent_l.g, accent_l.b, 0.10))
		# Diagonal tech vents di kanan atas
		for i in range(4):
			var vx: float = w - 28.0 - float(i) * 8.0
			draw_line(Vector2(vx, 8.0), Vector2(vx - 5.0, 18.0), Color(accent_r.r, accent_r.g, accent_r.b, 0.34), 2.0, true)
		# Border gradien luar (glow + inti tajam)
		Gfx.draw_gradient_chamfer(self, poly, accent_l, accent_r, 6.5, 0.24)
		Gfx.draw_gradient_chamfer(self, poly, accent_l, accent_r, 2.0, 0.92)
		# Corner armor brackets emas
		Gfx.draw_corner_armor(self, w, h, 16.0, 2.5, GOLD, 15.0)


# =========================================================================
# PANGGUNG HOLOGRAM KART PEMBALAP (Live Class + Livery + Animated Rings)
# =========================================================================
class KartShowcaseStage extends Control:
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

	var _t: float = 0.0
	var _team_col: Color = NEON
	var _tex_rect: TextureRect = null
	var _class_lbl: Label = null
	var _team_lbl: Label = null
	var _desc_lbl: Label = null

	func _init() -> void:
		custom_minimum_size = Vector2(0, 178)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE

		# Backdrop banner halus (opsional bila aset ada)
		if ResourceLoader.exists("res://assets/sub/race_banner.png"):
			var bg_tex := TextureRect.new()
			bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			bg_tex.texture = load("res://assets/sub/race_banner.png") as Texture2D
			bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			bg_tex.modulate = Color(0.55, 0.72, 0.95, 0.22)
			bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(bg_tex)

		# Render 3D Garasi Kart futuristik full-bleed di panggung
		var wrap := MarginContainer.new()
		wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		wrap.add_theme_constant_override("margin_left", 4)
		wrap.add_theme_constant_override("margin_right", 4)
		wrap.add_theme_constant_override("margin_top", 4)
		wrap.add_theme_constant_override("margin_bottom", 4)
		wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(wrap)

		_tex_rect = TextureRect.new()
		_tex_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tex_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_tex_rect.texture = BUDDY_KARTS[0]
		_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.add_child(_tex_rect)

		# Badge kelas kiri atas
		var top_bar := HBoxContainer.new()
		top_bar.anchor_left = 0.0; top_bar.anchor_right = 1.0
		top_bar.anchor_top = 0.0; top_bar.anchor_bottom = 0.0
		top_bar.offset_left = 10.0; top_bar.offset_right = -10.0
		top_bar.offset_top = 6.0; top_bar.offset_bottom = 30.0
		top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(top_bar)

		_class_lbl = UiTheme.label("SPEEDSTER", 13, GOLD, 4)
		LobbyKit.slant(_class_lbl)
		_class_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_class_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_class_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_bar.add_child(_class_lbl)

		_team_lbl = UiTheme.label("BIRU", 12, NEON, 3)
		LobbyKit.slant(_team_lbl)
		_team_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_team_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_bar.add_child(_team_lbl)

		# Deskripsi kelas di pita bawah
		_desc_lbl = UiTheme.label("Paling kencang, belok berat", 12, Color(0.86, 0.94, 1.0), 3)
		_desc_lbl.anchor_left = 0.0; _desc_lbl.anchor_right = 1.0
		_desc_lbl.anchor_top = 1.0; _desc_lbl.anchor_bottom = 1.0
		_desc_lbl.offset_left = 10.0; _desc_lbl.offset_right = -10.0
		_desc_lbl.offset_top = -26.0; _desc_lbl.offset_bottom = -4.0
		_desc_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_desc_lbl)

		set_process(true)

	func set_kart(color_idx: int, class_id: String, class_name_txt: String, class_desc: String, team_col: Color, team_name: String) -> void:
		var idx: int = clampi(color_idx, 0, BUDDY_KARTS.size() - 1)
		_team_col = team_col
		if _tex_rect != null:
			_tex_rect.texture = BUDDY_KARTS[idx]
		if _class_lbl != null:
			_class_lbl.text = "CLASS · %s" % class_name_txt
		if _team_lbl != null:
			_team_lbl.text = "LIVERY · %s" % team_name
			_team_lbl.add_theme_color_override("font_color", team_col.lightened(0.25))
		if _desc_lbl != null:
			_desc_lbl.text = class_desc
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_t += delta
		# Full-bleed 3D garage render tetap stabil (tanpa menggeser tepi gambar)
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 24.0 or h < 24.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 14.0, 2.0)
		var loop := poly.duplicate()
		loop.append(poly[0])
		draw_colored_polygon(poly, Color(0.018, 0.045, 0.115, 0.90))

		# Pendaran hologram lantai + cincin radar berputar
		var ctr := Vector2(w * 0.5, h * 0.62)
		var pulse: float = 0.5 + 0.5 * sin(_t * 3.0)
		draw_circle(ctr, minf(w, h) * 0.34, Color(_team_col.r, _team_col.g, _team_col.b, 0.12 + 0.05 * pulse))
		var rx: float = minf(w * 0.36, 130.0)
		var ry: float = minf(h * 0.16, 26.0)
		var ell := PackedVector2Array()
		for i in range(37):
			var a: float = TAU * float(i) / 36.0
			ell.append(ctr + Vector2(cos(a) * rx, sin(a) * ry + 20.0))
		draw_polyline(ell, Color(_team_col.r, _team_col.g, _team_col.b, 0.55), 2.0, true)

		# Heksagon latar halus berputar pelan
		var hex_bg := Gfx.hex_poly(Vector2(w * 0.5, h * 0.48), minf(w, h) * 0.36, -30.0 + _t * 10.0)
		var hloop := hex_bg.duplicate()
		hloop.append(hex_bg[0])
		draw_polyline(hloop, Color(NEON.r, NEON.g, NEON.b, 0.22), 1.6, true)

		# Garis scanline lembut
		var scan_y: float = fmod(_t * 36.0, h - 24.0) + 12.0
		draw_line(Vector2(14.0, scan_y), Vector2(w - 14.0, scan_y), Color(NEON.r, NEON.g, NEON.b, 0.14), 1.5, true)

		# Pita gelap bawah untuk keterbacaan deskripsi kelas
		draw_rect(Rect2(4.0, h - 28.0, w - 8.0, 24.0), Color(0.015, 0.038, 0.095, 0.84))
		draw_line(Vector2(14.0, h - 28.0), Vector2(w - 14.0, h - 28.0), Color(_team_col.r, _team_col.g, _team_col.b, 0.40), 1.2, true)

		# Border chamfered menyala sesuai livery tim
		draw_polyline(loop, Color(_team_col.r, _team_col.g, _team_col.b, 0.32), 5.0, true)
		draw_polyline(loop, _team_col.lightened(0.18), 1.8, true)


# =========================================================================
# TELEMETRI 4 BAR STATISTIK KENDARAAN (SPEED, ACCEL, HANDLING, ARMOR)
# =========================================================================
class TelemetryStatsBox extends Control:
	var _bars: Array = [3, 3, 3, 3]
	const STAT_NAMES: Array = ["SPEED", "ACCEL", "DRIFT/TURN", "ARMOR"]
	const STAT_COLS: Array = [NEON, GOLD, EMERALD, ORANGE]

	func _init() -> void:
		custom_minimum_size = Vector2(0, 62)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_bars(bars: Array) -> void:
		_bars = bars.duplicate()
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 40.0 or h < 28.0:
			return
		var poly := Gfx.chamfer_poly(w, h, 10.0, 1.5)
		var loop := poly.duplicate()
		loop.append(poly[0])
		draw_colored_polygon(poly, Color(0.02, 0.05, 0.125, 0.88))
		draw_polyline(loop, Color(NEON.r, NEON.g, NEON.b, 0.34), 1.4, true)

		var font: Font = ThemeDB.fallback_font
		var pad_x: float = 12.0
		var pad_y: float = 7.0
		var col_gap: float = 16.0
		var cell_w: float = (w - pad_x * 2.0 - col_gap) * 0.5
		var row_h: float = (h - pad_y * 2.0) * 0.5

		for idx in range(4):
			var c_i: int = idx % 2
			var r_i: int = idx / 2
			var x0: float = pad_x + float(c_i) * (cell_w + col_gap)
			var y0: float = pad_y + float(r_i) * row_h
			var val: int = clampi(int(_bars[idx]) if idx < _bars.size() else 3, 1, 5)
			var col: Color = STAT_COLS[idx]
			var lbl: String = STAT_NAMES[idx]

			# Label kiri
			var ty: float = y0 + row_h * 0.64
			draw_string(font, Vector2(x0, ty), lbl, HORIZONTAL_ALIGNMENT_LEFT, 76.0, 11, Color(0.84, 0.93, 1.0))

			# 5 segmen miring neon
			var bx: float = x0 + 72.0
			var bw: float = maxf(cell_w - 74.0, 44.0)
			var seg_gap: float = 3.5
			var seg_w: float = (bw - seg_gap * 4.0) / 5.0
			var sy: float = y0 + row_h * 0.22
			var sh: float = row_h * 0.52
			var slant: float = 3.5
			for s in range(5):
				var sx: float = bx + float(s) * (seg_w + seg_gap)
				var sp := PackedVector2Array([
					Vector2(sx + slant, sy),
					Vector2(sx + seg_w + slant, sy),
					Vector2(sx + seg_w, sy + sh),
					Vector2(sx, sy + sh),
				])
				if s < val:
					draw_colored_polygon(sp, col)
					# Kilau atas tipis
					draw_line(sp[0], sp[1], col.lightened(0.45), 1.4, true)
				else:
					draw_colored_polygon(sp, Color(0.10, 0.16, 0.28, 0.72))


# =========================================================================
# PELAT WARNA LIVERY KART BERSAYAP
# =========================================================================
class TeamLiveryTile extends Button:
	var team_col: Color = NEON
	var team_name: String = "BIRU"
	var is_active: bool = false
	var _lbl: Label = null

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(0, 50)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		text = ""

		var emp := StyleBoxEmpty.new()
		add_theme_stylebox_override("normal", emp)
		add_theme_stylebox_override("hover", emp)
		add_theme_stylebox_override("pressed", emp)
		add_theme_stylebox_override("disabled", emp)
		add_theme_stylebox_override("focus", emp)

		_lbl = UiTheme.label("BIRU", 11, Color(0.98, 0.99, 1.0), 3)
		LobbyKit.slant(_lbl)
		_lbl.anchor_left = 0.0; _lbl.anchor_right = 1.0
		_lbl.anchor_top = 1.0; _lbl.anchor_bottom = 1.0
		_lbl.offset_top = -18.0; _lbl.offset_bottom = -2.0
		_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_lbl)

		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)

	func set_tile(col: Color, label_txt: String, active: bool) -> void:
		team_col = col
		team_name = label_txt
		is_active = active
		if _lbl != null:
			_lbl.text = label_txt
			_lbl.add_theme_color_override("font_color", GOLD if active else Color(0.92, 0.96, 1.0))
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 16.0 or h < 16.0:
			return
		var hov: bool = is_hovered()
		var poly := Gfx.chamfer_poly(w, h, 9.0, 2.0)
		var loop := poly.duplicate()
		loop.append(poly[0])

		var bg: Color = Color(team_col.r * 0.24, team_col.g * 0.24, team_col.b * 0.28, 0.94) if is_active else Color(0.03, 0.075, 0.165, 0.90)
		if hov and not is_active:
			bg = bg.lightened(0.08)
		draw_colored_polygon(poly, bg)

		# Emblem sayap warna tim di tengah atas
		Gfx.draw_wings(self, Vector2(w * 0.5, h * 0.36), minf(w * 0.22, 14.0), team_col)

		# Border & glow
		var rim_col: Color = GOLD if is_active else (team_col.lightened(0.20) if hov else Color(team_col.r, team_col.g, team_col.b, 0.65))
		if is_active:
			draw_polyline(loop, Color(GOLD.r, GOLD.g, GOLD.b, 0.36), 5.5, true)
		draw_polyline(loop, rim_col, 2.2 if is_active else 1.6, true)

		# Badge centang emas di kanan atas saat terpilih
		if is_active:
			var bc := Vector2(w - 13.0, 12.0)
			draw_circle(bc, 7.5, GOLD)
			Gfx.draw_check(self, bc, 5.2, Color(0.08, 0.05, 0.02), 2.0)


# =========================================================================
# CHIP PILIHAN HEKSAGONAL (Lap / Trek / Efek / AI Level / Kelas Mobil)
# =========================================================================
class HexChipBtn extends Button:
	var accent: Color = NEON
	var is_active: bool = false
	var _lbl: Label = null

	func _init(txt: String = "", col: Color = NEON, min_sz: Vector2 = Vector2(78, 34), font_sz: int = 13) -> void:
		accent = col
		focus_mode = Control.FOCUS_NONE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size = min_sz
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		text = ""

		var emp := StyleBoxEmpty.new()
		add_theme_stylebox_override("normal", emp)
		add_theme_stylebox_override("hover", emp)
		add_theme_stylebox_override("pressed", emp)
		add_theme_stylebox_override("disabled", emp)
		add_theme_stylebox_override("focus", emp)

		_lbl = UiTheme.label(txt, font_sz, Color(0.92, 0.96, 1.0), 3)
		LobbyKit.slant(_lbl)
		_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_lbl)

		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)

	func set_chip(label_txt: String, col: Color, active: bool) -> void:
		accent = col
		is_active = active
		if _lbl != null:
			_lbl.text = label_txt
			_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0) if active else Color(0.76, 0.86, 0.96))
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 12.0 or h < 12.0:
			return
		var hov: bool = is_hovered()
		var prs: bool = button_pressed
		var poly := Gfx.chamfer_poly(w, h, 8.0, 1.5)
		var loop := poly.duplicate()
		loop.append(poly[0])

		var bg: Color
		if is_active:
			bg = Color(accent.r * 0.34, accent.g * 0.34, accent.b * 0.38, 0.96)
		else:
			bg = Color(0.032, 0.078, 0.175, 0.88)
		if prs:
			bg = bg.lightened(0.14)
		elif hov:
			bg = bg.lightened(0.08)
		draw_colored_polygon(poly, bg)

		# Aksen bar atas saat aktif
		if is_active:
			draw_line(Vector2(11.0, 3.0), Vector2(w - 11.0, 3.0), accent.lightened(0.45), 2.4, true)
			draw_polyline(loop, Color(accent.r, accent.g, accent.b, 0.38), 5.0, true)
			draw_polyline(loop, accent.lightened(0.22), 2.0, true)
		else:
			var idle_rim := Color(accent.r, accent.g, accent.b, 0.56) if hov else Color(NEON.r, NEON.g, NEON.b, 0.28)
			draw_polyline(loop, idle_rim, 1.4, true)


# =========================================================================
# TOMBOL CTA EMAS-ORANYE: START CUP RACING >>
# =========================================================================
class CyberStartBtn extends Button:
	func _init(txt: String = "START CUP RACING") -> void:
		focus_mode = Control.FOCUS_NONE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(0, 54)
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
		hb.add_theme_constant_override("separation", 10)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(hb)

		hb.add_child(VectorIcon.new("bolt", Color(0.10, 0.05, 0.01), Vector2(22, 22)))
		var lbl := UiTheme.label(txt, 21, Color(0.09, 0.05, 0.01), 0)
		LobbyKit.slant(lbl)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(lbl)
		hb.add_child(VectorIcon.new("chevron_r", Color(0.10, 0.05, 0.01), Vector2(22, 22)))

		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 24.0 or h < 20.0:
			return
		var hov: bool = is_hovered()
		var prs: bool = button_pressed
		var poly := Gfx.chamfer_poly(w, h, 14.0, 2.5)
		var loop := poly.duplicate()
		loop.append(poly[0])

		# Outer glow oranye-emas
		draw_polyline(loop, Color(ORANGE.r, ORANGE.g, ORANGE.b, 0.48 if hov else 0.30), 8.0, true)

		var base_col: Color = Color(1.0, 0.74, 0.14) if not prs else Color(0.88, 0.56, 0.10)
		if hov and not prs:
			base_col = Color(1.0, 0.82, 0.24)
		draw_colored_polygon(poly, base_col)

		# Bagian bawah lebih hangat (gradasi oranye)
		var bot_poly := PackedVector2Array([
			Vector2(2.5, h * 0.54),
			Vector2(w - 2.5, h * 0.54),
			Vector2(w - 2.5, h - 16.5),
			Vector2(w - 16.5, h - 2.5),
			Vector2(16.5, h - 2.5),
			Vector2(2.5, h - 16.5),
		])
		draw_colored_polygon(bot_poly, Color(0.95, 0.48, 0.08, 0.44))

		# Kilau diagonal metalik
		var sheen := PackedVector2Array([
			Vector2(w * 0.16, 4.0),
			Vector2(w * 0.28, 4.0),
			Vector2(w * 0.20, h - 4.0),
			Vector2(w * 0.08, h - 4.0),
		])
		draw_colored_polygon(sheen, Color(1.0, 0.98, 0.86, 0.24))

		# Highlight garis atas & rim tajam
		draw_line(Vector2(18.0, 5.0), Vector2(w - 18.0, 5.0), Color(1.0, 0.98, 0.82, 0.78), 2.2, true)
		draw_polyline(loop, Color(1.0, 0.95, 0.65), 2.4, true)


# =========================================================================
# LIFECYCLE & PEMBANGUNAN UI
# =========================================================================
func _ready() -> void:
	LobbyKit.mode_accent = ORANGE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	_build_ui()
	var dlc: Node = get_node_or_null("/root/DlcManager")
	if dlc != null and dlc.has_signal("dlc_updated"):
		dlc.connect("dlc_updated", func(): sync_state(_state))
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and rc.has_signal("item_purchased"):
		rc.connect("item_purchased", _on_rc_item_purchased)
	sync_state(_state)

func _on_rc_item_purchased(ok: bool, item_id: String, msg: String) -> void:
	if not item_id.begins_with("rc_") and not item_id.begins_with("dlc_"):
		return
	_rc_buy_pending = false
	if ok:
		sync_state(_state)
	elif _rc_unlock_lbl != null:
		_rc_unlock_lbl.text = msg if msg != "" else "Pembelian gagal"
		if _rc_buy_btn != null:
			_rc_buy_btn.disabled = false

func _on_rc_buy_pressed() -> void:
	if _rc_buy_pending or _rc_buy_id == "":
		return
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and rc.has_method("buy_cosmetic"):
		_rc_buy_pending = true
		if _rc_buy_btn != null:
			_rc_buy_btn.disabled = true
		if _rc_unlock_lbl != null:
			_rc_unlock_lbl.text = "Memproses pembelian VP..."
		rc.call("buy_cosmetic", _rc_buy_id)

func _sec_lbl(txt: String, col: Color = GOLD) -> Label:
	var l := UiTheme.label(txt, 12, col, 3)
	LobbyKit.slant(l)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l

func _build_ui() -> void:
	# Header AAA Cyber-Esports
	var head := CyberHeaderBanner.new(func(): back_requested.emit())
	add_child(head)

	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	add_child(body)

	# --------------------------------------------------------- KOLOM KIRI
	var left := HudFrame.new("GARASI PEMBALAP & KART", NEON, ORANGE, "HOLOGRAM BAY")
	left.size_flags_stretch_ratio = 0.92
	body.add_child(left)
	var lv: VBoxContainer = left.body

	_showcase = KartShowcaseStage.new()
	lv.add_child(_showcase)

	_stats_box = TelemetryStatsBox.new()
	lv.add_child(_stats_box)

	lv.add_child(_sec_lbl("WARNA LIVERY KART", GOLD))
	var color_bar := HBoxContainer.new()
	color_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	color_bar.add_theme_constant_override("separation", 7)
	lv.add_child(color_bar)
	_race_swatches.clear()
	for i in range(TeamColors.NAMES.size()):
		var sw := TeamLiveryTile.new()
		var idx_cap: int = i
		sw.pressed.connect(func():
			_state["pc"] = idx_cap
			_state["ec"] = TeamColors.enemy_for(idx_cap)
			state_changed.emit(_state.duplicate())
		)
		color_bar.add_child(sw)
		_race_swatches[i] = sw

	var mode_bar := HBoxContainer.new()
	mode_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	mode_bar.add_theme_constant_override("separation", 7)
	lv.add_child(mode_bar)
	var mode_lbl := _sec_lbl("MODE BALAP :", GOLD)
	mode_lbl.custom_minimum_size = Vector2(96, 0)
	mode_bar.add_child(mode_lbl)
	_mode_btns.clear()
	for md in [["gp", "GP CIRCUIT"], ["street", "STREET RUNNER"]]:
		var md_id: String = String(md[0])
		var md_nm: String = String(md[1])
		var mb := HexChipBtn.new(md_nm, NEON, Vector2(126, 32), 11)
		mb.pressed.connect(func():
			_race_mode = md_id
			sync_state(_state)
		)
		mode_bar.add_child(mb)
		_mode_btns[md_id] = mb

	var lap_bar := HBoxContainer.new()
	lap_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lap_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	lap_bar.add_theme_constant_override("separation", 7)
	lv.add_child(lap_bar)
	var lap_lbl := _sec_lbl("JUMLAH LAP :", GOLD)
	lap_lbl.custom_minimum_size = Vector2(96, 0)
	lap_bar.add_child(lap_lbl)
	_race_lap_btns.clear()
	for lp in [2, 3, 5]:
		var lb := HexChipBtn.new("%d LAP" % lp, ORANGE, Vector2(74, 36), 13)
		var lp_cap: int = lp
		lb.pressed.connect(func():
			_race_laps = lp_cap
			sync_state(_state)
		)
		lap_bar.add_child(lb)
		_race_lap_btns[lp] = lb

	var tip_lbl := UiTheme.label("Pad Kiri belok halus  ·  Tahan DRIFT untuk Mini-Turbo 3 tier!", 11, Color(0.66, 0.84, 0.96, 0.90), 2)
	lv.add_child(tip_lbl)

	# Aksesori 3D Balap (Shop VP / Battle Pass / Gift Misi)
	lv.add_child(_sec_lbl("AKSESORI 3D BALAP", GOLD))
	var acc_bar := HBoxContainer.new()
	acc_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acc_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	acc_bar.add_theme_constant_override("separation", 5)
	lv.add_child(acc_bar)
	_acc_btns.clear()
	for aid in RacingCatalog.ACC_ORDER:
		var aid_s: String = String(aid)
		var aname: String = String((RacingCatalog.ACCESSORIES[aid_s] as Dictionary)["name"])
		var ab := HexChipBtn.new(aname, NEON, Vector2(68, 30), 10)
		ab.pressed.connect(func():
			_race_acc = aid_s
			sync_state(_state)
		)
		acc_bar.add_child(ab)
		_acc_btns[aid_s] = ab

	_rc_unlock_row = HBoxContainer.new()
	_rc_unlock_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_rc_unlock_row.add_theme_constant_override("separation", 8)
	_rc_unlock_row.visible = false
	lv.add_child(_rc_unlock_row)
	_rc_unlock_lbl = UiTheme.label("", 11, GOLD, 2)
	_rc_unlock_row.add_child(_rc_unlock_lbl)
	_rc_buy_btn = Button.new()
	_rc_buy_btn.text = "🔓 BELI VP"
	_rc_buy_btn.custom_minimum_size = Vector2(118, 28)
	_rc_buy_btn.add_theme_font_size_override("font_size", 11)
	_rc_buy_btn.add_theme_color_override("font_color", Color(0.06, 0.08, 0.12))
	var rbsb := StyleBoxFlat.new()
	rbsb.bg_color = GOLD
	rbsb.set_corner_radius_all(8)
	rbsb.content_margin_left = 8; rbsb.content_margin_right = 8
	_rc_buy_btn.add_theme_stylebox_override("normal", rbsb)
	_rc_buy_btn.add_theme_stylebox_override("hover", rbsb)
	_rc_buy_btn.add_theme_stylebox_override("pressed", rbsb)
	_rc_buy_btn.pressed.connect(_on_rc_buy_pressed)
	_rc_unlock_row.add_child(_rc_buy_btn)

	# --------------------------------------------------------- KOLOM KANAN
	var right := HudFrame.new("SIRKUIT & SETELAN BALAP", GOLD, NEON, "GRAND PRIX")
	right.size_flags_stretch_ratio = 1.08
	body.add_child(right)
	var rcol: VBoxContainer = right.body

	_map_carousel = SubWidgets.MapCarousel.new(RacingCatalog.list_track_ids(), 194.0, Callable(RacingCatalog, "list_track_ids"))
	_map_carousel.map_selected.connect(func(k: String):
		_state["map"] = k
		state_changed.emit(_state.duplicate())
	)
	rcol.add_child(_map_carousel)

	# Variasi Trek + Toggle Efek Grafis
	var trk_bar := HBoxContainer.new()
	trk_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trk_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	trk_bar.add_theme_constant_override("separation", 7)
	rcol.add_child(trk_bar)
	var trk_lbl := _sec_lbl("TREK :", GOLD)
	trk_lbl.custom_minimum_size = Vector2(72, 0)
	trk_bar.add_child(trk_lbl)
	_trk_row = HBoxContainer.new()
	_trk_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trk_row.add_theme_constant_override("separation", 6)
	trk_bar.add_child(_trk_row)

	_fx_toggle = HexChipBtn.new("EFEK: TINGGI", NEON, Vector2(126, 36), 12)
	_fx_toggle.size_flags_horizontal = Control.SIZE_SHRINK_END
	_fx_toggle.pressed.connect(func():
		_race_fx = "low" if _race_fx == "high" else "high"
		sync_state(_state)
	)
	trk_bar.add_child(_fx_toggle)

	# AI Level
	var diff_bar := HBoxContainer.new()
	diff_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diff_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	diff_bar.add_theme_constant_override("separation", 7)
	rcol.add_child(diff_bar)
	var diff_lbl := _sec_lbl("AI LEVEL :", GOLD)
	diff_lbl.custom_minimum_size = Vector2(72, 0)
	diff_bar.add_child(diff_lbl)
	_race_diff_btns.clear()
	for key in UiTheme.DIFF_KEYS:
		var b := HexChipBtn.new(String(UiTheme.DIFFS[key]["name"]).to_upper(), UiTheme.DIFFS[key]["col"], Vector2(82, 36), 13)
		var k_cap: String = key
		b.pressed.connect(func():
			_state["diff"] = k_cap
			state_changed.emit(_state.duplicate())
		)
		diff_bar.add_child(b)
		_race_diff_btns[key] = b

	# Kelas Kendaraan (Grid 3x3)
	rcol.add_child(_sec_lbl("KELAS KENDARAAN", GOLD))
	var cls_grid := GridContainer.new()
	cls_grid.columns = 3
	cls_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cls_grid.add_theme_constant_override("h_separation", 6)
	cls_grid.add_theme_constant_override("v_separation", 5)
	rcol.add_child(cls_grid)
	_cls_btns.clear()
	for cid in KartRacerScript.CLASS_ORDER:
		var cid_s: String = String(cid)
		var cname: String = String(KartRacerScript.CLASSES[cid_s]["name"])
		var cb := HexChipBtn.new(cname, ORANGE, Vector2(90, 32), 12)
		cb.pressed.connect(func():
			_race_class = cid_s
			sync_state(_state)
		)
		cls_grid.add_child(cb)
		_cls_btns[cid_s] = cb

	# Tombol CTA Utama
	var start := CyberStartBtn.new("START CUP RACING")
	start.pressed.connect(func():
		var trk_key: String = String(_state.get("map", "island"))
		for pair in [["track", trk_key], ["car", _race_class], ["acc", _race_acc]]:
			var info: Dictionary = RacingCatalog.get_lock_info(String(pair[0]), String(pair[1]))
			if not bool(info.get("unlocked", true)):
				if _rc_unlock_row != null and _rc_unlock_lbl != null:
					_rc_unlock_row.visible = true
					_rc_unlock_lbl.text = "🔒 " + String(info.get("hint", "Item terkunci!"))
				return
		start_mode_requested.emit("racing", {
			"race_mode": _race_mode,
			"laps": _race_laps,
			"track": _race_track,
			"kart_class": _race_class,
			"kart_accessory": _race_acc,
			"fx": _race_fx,
		})
	)
	rcol.add_child(start)


func sync_state(state: Dictionary) -> void:
	_state = state.duplicate()
	var valid_tracks: Array = RacingCatalog.list_track_ids()
	if not valid_tracks.has(String(_state.get("map", "island"))):
		_state["map"] = String(valid_tracks[0]) if not valid_tracks.is_empty() else "island"
	if _showcase == null:
		return
	var pc: int = int(_state["pc"])
	var pal_active: Dictionary = TeamColors.palette(pc)
	var team_nm: String = String(TeamColors.NAMES[clampi(pc, 0, TeamColors.NAMES.size() - 1)]).to_upper()
	var cdef: Dictionary = KartRacerScript.CLASSES.get(_race_class, KartRacerScript.CLASSES["speedster"])

	_showcase.set_kart(
		pc,
		_race_class,
		String(cdef["name"]),
		String(cdef["desc"]),
		pal_active["main"],
		team_nm
	)
	if _stats_box != null:
		_stats_box.set_bars(cdef["bars"])

	for i in _race_swatches.keys():
		var idx_i: int = int(i)
		var pal: Dictionary = TeamColors.palette(idx_i)
		var nm: String = String(TeamColors.NAMES[idx_i]).to_upper()
		var tile: TeamLiveryTile = _race_swatches[i]
		tile.set_tile(pal["main"], nm, idx_i == pc)

	if _map_carousel != null:
		_map_carousel.set_selected(String(_state["map"]))

	if String(_state["map"]) != _trk_map_built:
		_trk_map_built = String(_state["map"])
		_rebuild_track_row()

	for tk in _trk_btns.keys():
		var tb: HexChipBtn = _trk_btns[tk]
		tb.set_chip(tb._lbl.text if tb._lbl != null else String(tk), EMERALD, String(tk) == _race_track)

	if _fx_toggle != null:
		var fx_high: bool = (_race_fx == "high")
		_fx_toggle.set_chip("EFEK: TINGGI" if fx_high else "EFEK: RENDAH", NEON if fx_high else Color(0.55, 0.68, 0.84), fx_high)

	for ck in _cls_btns.keys():
		var cb: HexChipBtn = _cls_btns[ck]
		var ck_s: String = String(ck)
		var cname: String = String(KartRacerScript.CLASSES[ck_s]["name"])
		var c_open: bool = RacingCatalog.is_unlocked("car", ck_s)
		cb.set_chip(cname if c_open else ("🔒 " + cname), ORANGE if c_open else Color(0.55, 0.58, 0.68), ck_s == _race_class)

	for ak in _acc_btns.keys():
		var ab: HexChipBtn = _acc_btns[ak]
		var ak_s: String = String(ak)
		var aname: String = String((RacingCatalog.ACCESSORIES[ak_s] as Dictionary)["name"])
		var a_open: bool = RacingCatalog.is_unlocked("acc", ak_s)
		ab.set_chip(aname if a_open else ("🔒 " + aname), NEON if a_open else Color(0.55, 0.58, 0.68), ak_s == _race_acc)

	if _rc_unlock_row != null and _rc_unlock_lbl != null and _rc_buy_btn != null:
		var locked_info: Dictionary = {}
		var car_info: Dictionary = RacingCatalog.get_lock_info("car", _race_class)
		var acc_info: Dictionary = RacingCatalog.get_lock_info("acc", _race_acc)
		if not bool(car_info.get("unlocked", true)):
			locked_info = car_info
		elif not bool(acc_info.get("unlocked", true)):
			locked_info = acc_info
		if not locked_info.is_empty():
			_rc_unlock_row.visible = true
			_rc_unlock_lbl.text = String(locked_info.get("hint", "Item terkunci"))
			var can_buy: bool = bool(locked_info.get("can_buy", false))
			_rc_buy_id = String(locked_info.get("buy_id", ""))
			_rc_buy_btn.visible = can_buy and _rc_buy_id != ""
			_rc_buy_btn.disabled = _rc_buy_pending
			if can_buy:
				_rc_buy_btn.text = "🔓 BELI %d VP" % int(locked_info.get("cost_vp", 0))
		else:
			_rc_unlock_row.visible = false
			_rc_buy_id = ""
			_rc_buy_pending = false

	for lp in _race_lap_btns.keys():
		var lb: HexChipBtn = _race_lap_btns[lp]
		lb.set_chip("%d LAP" % int(lp), ORANGE, int(lp) == _race_laps)

	for mk in _mode_btns.keys():
		var mb: HexChipBtn = _mode_btns[mk]
		var mk_s: String = String(mk)
		var m_lbl: String = "GP CIRCUIT" if mk_s == "gp" else "STREET RUNNER"
		mb.set_chip(m_lbl, NEON if mk_s == "street" else GOLD, mk_s == _race_mode)

	for k in _race_diff_btns.keys():
		var db: HexChipBtn = _race_diff_btns[k]
		var dinfo: Dictionary = UiTheme.DIFFS[k]
		db.set_chip(String(dinfo["name"]).to_upper(), dinfo["col"], k == String(_state["diff"]))


# Tombol pilihan trek untuk peta terpilih: KLASIK + variasi trek 3D yang tersedia
func _rebuild_track_row() -> void:
	if _trk_row == null:
		return
	var map_key: String = String(_state["map"])
	var opts: Array = [{"id": "", "name": "KLASIK"}]
	for v in RaceTrackScript.list_variants(map_key):
		opts.append(v)
	var valid: bool = false
	for o in opts:
		if String(o["id"]) == _race_track:
			valid = true
	if not valid:
		_race_track = ""
	for c in _trk_row.get_children():
		_trk_row.remove_child(c)
		c.queue_free()
	_trk_btns.clear()
	for o in opts:
		var id_cap: String = String(o["id"])
		var nm_cap: String = String(o["name"]).to_upper()
		var b := HexChipBtn.new(nm_cap, EMERALD, Vector2(82, 36), 12)
		b.pressed.connect(func():
			_race_track = id_cap
			sync_state(_state)
		)
		_trk_row.add_child(b)
		_trk_btns[id_cap] = b
