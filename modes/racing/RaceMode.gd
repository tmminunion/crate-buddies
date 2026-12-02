extends Node3D

const VictoryShowcase = preload("res://scripts/VictoryShowcase.gd")
# Pengelola Mode CUP RACING (CTR-Style Arcade Kart Racing):
#   - 6 pembalap (1 pemain + 5 AI), 3-2-1-GO countdown, kamera chase dinamis dengan FOV boost
#   - 6 Senjata/Item CTR: Turbo, Misil, Triple Misil, Perisai, Bom, Shockwave
#   - HUD sentuh presisi: STIR ANALOG berputar (kiri) + GAS, REM/MUNDUR, DRIFT/BOOST, & SENJATA (kanan)

const RaceTrackScript = preload("res://modes/racing/RaceTrack.gd")
const KartRacerScript = preload("res://modes/racing/KartRacer.gd")
const StreetRunModeScript = preload("res://modes/racing/StreetRunMode.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const UnifiedTouchPad = preload("res://scripts/UnifiedTouchPad.gd")

const MatchStatsScript = preload("res://scripts/MatchStats.gd")
var _reward_txt: String = ""   # ringkasan hadiah ranking untuk layar finis
signal exit_requested
signal restart_requested

const AI_NAMES: Array = ["NITRO BOT", "TURBO REX", "DRIFT MAX", "BLITZ CUP", "APEX Z"]
const ITEM_LABELS: Dictionary = {
	"": "SENJATA\nKOSONG",
	"turbo": "TURBO\n⚡",
	"missile": "MISIL\n🚀",
	"triple_missile": "3x MISIL\n🚀🚀",
	"shield": "PERISAI\n🛡",
	"bomb": "BOM\n💣",
	"shockwave": "SHOCK\nWAVE 💥",
	"oil": "OLI\nLICIN",
	"emp": "EMP\n⚡",
	"mine": "RANJAU\nMAGNET",
	"well": "SUMUR\nGRAVITASI",
	"laser": "LASER\nSINAR",
	"slow": "WAKTU\nLAMBAT",
}
const ITEM_COLORS: Dictionary = {
	"": Color(0.20, 0.24, 0.34, 0.85),
	"turbo": Color(0.14, 0.86, 0.44),
	"missile": Color(0.96, 0.32, 0.20),
	"triple_missile": Color(0.92, 0.16, 0.38),
	"shield": Color(0.18, 0.84, 1.0),
	"bomb": Color(0.98, 0.68, 0.12),
	"shockwave": Color(0.68, 0.24, 0.98),
	"oil": Color(0.46, 0.30, 0.70),
	"emp": Color(0.30, 0.92, 1.0),
	"mine": Color(0.20, 0.86, 0.80),
	"well": Color(0.22, 0.38, 1.0),
	"laser": Color(0.40, 1.0, 0.95),
	"slow": Color(0.62, 0.50, 1.0),
}

var track_id: String = "island"
var total_laps: int = 3
var difficulty: String = "normal"
var player_color_idx: int = 0
var player_class: String = "speedster"
var _sfx_owner: Node = null

var _track: Node3D
var _racers: Array = []
var _player: Node3D = null
var _cam: Camera3D
var _pl_seg: int = -1
var _tun_t: float = 0.0                 # 0 = di luar terowongan, 1 = di dalam
var _tun_base: Dictionary = {}
var _tun_omni: OmniLight3D = null
var _missiles: Array = []
var _bombs: Array = []
var _oils: Array = []
var _wells: Array = []

var _countdown: float = 3.2
var _last_cd_int: int = 4
var _race_active: bool = false
var _race_over: bool = false
var _race_time: float = 0.0

# Input sentuh & keyboard
var _wheel: SteeringWheel
var _hold_gas: bool = false
var _hold_brake: bool = false
var _hold_drift: bool = false

# HUD nodes
var _canvas: CanvasLayer
var _pos_lbl: Label
var _lap_lbl: Label
var _time_lbl: Label
var _speed_lbl: Label
var _banner_lbl: Label
var _banner_timer: float = 0.0
var _lock_lbl: Label                 # R1: peringatan "DIKUNCI MISIL" untuk pemain
var _lock_timer: float = 0.0
var _lock_dist: float = 0.0
var _lock_beep: float = 0.0
var _roul_active: bool = false       # R3: roulette item pemain sedang berputar
var _roul_slot: int = -1
var _weather: CPUParticles3D = null  # R7: cuaca/atmosfer per peta, mengikuti pemain
var _weather_off: Vector3 = Vector3.ZERO
var _weather_gust: bool = false
var _tod_base: Dictionary = {}       # R7b: warna cahaya/langit awal (siklus waktu peta island)
var _tod_clock: float = 0.0
var _fx_q: float = 1.0               # R7: kualitas efek (1.0 = TINGGI, 0.35 = RENDAH)
var _cd_lbl: Label
var _touch_pad: Control
var _drift_bar: ProgressBar
var _race_hud: RaceHud = null
var _radar: Control = null
var _finish_overlay: Control
var _finish_title: Label
var _finish_list: Label


# ---------------------------------------------------------------- Roda Stir Analog Interaktif
class SteeringWheel extends Control:
	var steer_val: float = 0.0       # +1.0 = kiri, -1.0 = kanan
	var _touch_id: int = -1
	var _vis_angle: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(184, 184)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(ev: InputEvent) -> void:
		var ctr := size * 0.5
		if ev is InputEventScreenTouch:
			var st := ev as InputEventScreenTouch
			if st.pressed and _touch_id == -1:
				_touch_id = st.index
				_update_from_pos(st.position - ctr)
				accept_event()
			elif not st.pressed and st.index == _touch_id:
				_touch_id = -1
				steer_val = 0.0
				accept_event()
		elif ev is InputEventScreenDrag:
			var sd := ev as InputEventScreenDrag
			if sd.index == _touch_id:
				_update_from_pos(sd.position - ctr)
				accept_event()
		elif ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_touch_id = 99
					_update_from_pos(mb.position - ctr)
				else:
					_touch_id = -1
					steer_val = 0.0
				accept_event()
		elif ev is InputEventMouseMotion and _touch_id == 99:
			_update_from_pos((ev as InputEventMouseMotion).position - ctr)
			accept_event()

	func _update_from_pos(rel: Vector2) -> void:
		var max_x: float = maxf(size.x * 0.38, 1.0)
		# Geser ke kiri (rel.x < 0) -> steer_val positif (+1), geser ke kanan -> negatif (-1)
		steer_val = clampf(-rel.x / max_x, -1.0, 1.0)

	func _process(delta: float) -> void:
		var target_ang: float = -steer_val * 1.25
		_vis_angle = lerpf(_vis_angle, target_ang, minf(1.0, 14.0 * delta))
		queue_redraw()

	func _draw() -> void:
		var ctr := size * 0.5
		var rad: float = minf(size.x, size.y) * 0.44
		# Latar transparan gelap
		draw_circle(ctr, rad + 6.0, Color(0.05, 0.09, 0.18, 0.58))
		# Lingkaran luar stir
		draw_arc(ctr, rad, 0.0, TAU, 48, Color(0.14, 0.20, 0.30, 0.95), 18.0, true)
		draw_arc(ctr, rad, 0.0, TAU, 48, Color(0.22, 0.86, 1.0, 0.85), 4.0, true)

		# 3 Palang stir ikut berputar sesuai _vis_angle
		for a_off in [0.0, PI * 0.72, -PI * 0.72]:
			var a: float = _vis_angle - PI * 0.5 + a_off
			var p_end := ctr + Vector2(cos(a), sin(a)) * (rad - 6.0)
			draw_line(ctr, p_end, Color(0.24, 0.30, 0.42, 0.96), 11.0, true)

		# Penanda merah di puncak atas stir (top-center marker)
		var top_a: float = _vis_angle - PI * 0.5
		var top_p := ctr + Vector2(cos(top_a), sin(top_a)) * rad
		draw_circle(top_p, 8.5, Color(1.0, 0.28, 0.20))

		# Pusat stir (klakson / emblem emas)
		draw_circle(ctr, 24.0, Color(0.08, 0.12, 0.22))
		draw_arc(ctr, 24.0, 0.0, TAU, 28, Color(1.0, 0.82, 0.16), 3.5, true)


# ---------------------------------------------------------------- HUD atas: speedometer + posisi/lap/waktu (kaca transparan 3D)
class RaceHud extends Control:
	var speed_kmh: float = 0.0
	var max_kmh: float = 190.0
	var pos: int = 6
	var total: int = 6
	var lap: int = 1
	var laps: int = 3
	var time_txt: String = "00:00.0"
	var drift: float = 0.0      # detik muatan drift (0..3)
	var boost: bool = false
	var _t: float = 0.0
	var _shown: float = 0.0
	var _sb_side: StyleBoxFlat = null
	var _sb_gold: StyleBoxFlat = null
	var _sb_cyan: StyleBoxFlat = null

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sb_side = _mk_box(Color(0.02, 0.04, 0.09, 0.38), Color(0, 0, 0, 0), 0)
		_sb_gold = _mk_box(Color(0.07, 0.12, 0.22, 0.30), Color(1.0, 0.80, 0.14, 0.60), 2)
		_sb_cyan = _mk_box(Color(0.07, 0.12, 0.22, 0.30), Color(0.30, 0.88, 1.0, 0.60), 2)

	func _mk_box(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.set_corner_radius_all(18)
		sb.set_border_width_all(bw)
		sb.border_color = border
		return sb

	func _process(delta: float) -> void:
		_t += delta
		_shown = lerpf(_shown, speed_kmh, minf(1.0, 10.0 * delta))
		queue_redraw()

	func _panel(rect: Rect2, face: StyleBoxFlat) -> void:
		draw_style_box(_sb_side, Rect2(rect.position + Vector2(0, 5), rect.size))
		draw_style_box(face, rect)
		draw_line(rect.position + Vector2(18, 3), rect.position + Vector2(rect.size.x - 18, 3), Color(1, 1, 1, 0.30), 2.0)

	func _speed_col(ratio: float) -> Color:
		if boost:
			return Color(0.95, 0.30, 1.0)
		if ratio < 0.55:
			return Color(0.18, 0.94, 0.50)
		if ratio < 0.80:
			return Color(1.0, 0.84, 0.16)
		return Color(1.0, 0.42, 0.18)

	func _draw() -> void:
		var font: Font = ThemeDB.fallback_font
		var cx: float = size.x * 0.5
		var cy: float = 72.0
		var R: float = 54.0
		var c := Vector2(cx, cy)
		var muted := Color(0.78, 0.86, 0.96, 0.85)
		var gold := Color(1.0, 0.84, 0.16)
		var cyan := Color(0.30, 0.90, 1.0)

		# panel kiri: POS besar + LAP
		var lp := Rect2(cx - R - 14.0 - 196.0, 18.0, 196.0, 72.0)
		_panel(lp, _sb_gold)
		draw_string(font, lp.position + Vector2(16, 22), "POS", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, muted)
		var ps: String = str(pos)
		draw_string_outline(font, lp.position + Vector2(16, 62), ps, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, 6, Color(0.03, 0.05, 0.10, 0.9))
		draw_string(font, lp.position + Vector2(16, 62), ps, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, gold)
		var pw: float = font.get_string_size(ps, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
		draw_string(font, lp.position + Vector2(20 + pw, 62), "/%d" % total, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, muted)
		draw_line(lp.position + Vector2(112, 14), lp.position + Vector2(112, 58), Color(1, 1, 1, 0.18), 2.0)
		draw_string(font, lp.position + Vector2(126, 22), "LAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, muted)
		var lap_s: String = "%d/%d" % [mini(lap, laps), laps]
		draw_string_outline(font, lp.position + Vector2(124, 58), lap_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 5, Color(0.03, 0.05, 0.10, 0.9))
		draw_string(font, lp.position + Vector2(124, 58), lap_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, cyan)

		# panel kanan: waktu
		var rp := Rect2(cx + R + 14.0, 18.0, 196.0, 72.0)
		_panel(rp, _sb_cyan)
		draw_string(font, rp.position + Vector2(0, 22), "WAKTU", HORIZONTAL_ALIGNMENT_CENTER, rp.size.x, 12, muted)
		draw_string_outline(font, rp.position + Vector2(0, 58), time_txt, HORIZONTAL_ALIGNMENT_CENTER, rp.size.x, 34, 6, Color(0.03, 0.05, 0.10, 0.9))
		draw_string(font, rp.position + Vector2(0, 58), time_txt, HORIZONTAL_ALIGNMENT_CENTER, rp.size.x, 34, Color(0.96, 0.98, 1.0))

		# speedometer bundar di tengah
		var a0: float = deg_to_rad(135.0)
		var sweep: float = deg_to_rad(270.0)
		var ratio: float = clampf(_shown / max_kmh, 0.0, 1.0)
		var col: Color = _speed_col(ratio)
		draw_circle(c + Vector2(0, 7), R + 6.0, Color(0, 0, 0, 0.18))
		draw_circle(c, R + 6.0, Color(0.04, 0.07, 0.14, 0.42))
		draw_circle(c, R - 8.0, Color(0.08, 0.14, 0.26, 0.30))
		draw_arc(c, R + 5.0, 0.0, TAU, 56, Color(0.78, 0.92, 1.0, 0.50), 2.5, true)
		draw_arc(c, R + 5.0, deg_to_rad(200.0), deg_to_rad(330.0), 20, Color(1, 1, 1, 0.45), 2.0, true)
		if boost:
			draw_arc(c, R + 10.0, 0.0, TAU, 56, Color(0.95, 0.30, 1.0, 0.35 + 0.25 * sin(_t * 18.0)), 4.0, true)
		draw_arc(c, R - 3.0, a0, a0 + sweep, 48, Color(1, 1, 1, 0.12), 7.0, true)
		if ratio > 0.01:
			draw_arc(c, R - 3.0, a0, a0 + sweep * ratio, 48, col, 7.0, true)
		for i in range(0, 21):
			var ta: float = a0 + sweep * float(i) / 20.0
			var td := Vector2(cos(ta), sin(ta))
			var major: bool = (i % 2 == 0)
			var r_out: float = R - 11.0
			var r_in: float = R - (21.0 if major else 17.0)
			var tcol := Color(1, 1, 1, 0.65 if major else 0.30)
			if float(i) / 20.0 <= ratio:
				tcol = Color(col.r, col.g, col.b, 0.95)
			draw_line(c + td * r_in, c + td * r_out, tcol, 2.0 if major else 1.4, true)
		# jarum + poros
		var na: float = a0 + sweep * ratio
		var nd := Vector2(cos(na), sin(na))
		draw_line(c + nd * 4.0, c + nd * (R - 16.0), Color(1.0, 0.30, 0.24), 3.0, true)
		draw_circle(c, 6.0, Color(0.82, 0.88, 0.96))
		draw_circle(c, 3.0, Color(0.20, 0.26, 0.36))
		# angka kecepatan di celah bawah
		var sp_s: String = str(int(roundf(_shown)))
		draw_string_outline(font, Vector2(cx - 40.0, cy + 32.0), sp_s, HORIZONTAL_ALIGNMENT_CENTER, 80.0, 30, 6, Color(0.03, 0.05, 0.10, 0.9))
		draw_string(font, Vector2(cx - 40.0, cy + 32.0), sp_s, HORIZONTAL_ALIGNMENT_CENTER, 80.0, 30, Color(1, 1, 1))
		draw_string(font, Vector2(cx - 40.0, cy + 45.0), "KM/H", HORIZONTAL_ALIGNMENT_CENTER, 80.0, 10, muted)

		# 3 segmen muatan drift (biru -> oranye -> ungu) di bawah speedometer
		var lows: Array = [0.0, 1.25, 2.10]
		var highs: Array = [1.25, 2.10, 3.0]
		var cols: Array = [Color(0.20, 0.94, 1.0), Color(1.0, 0.56, 0.12), Color(0.95, 0.28, 1.0)]
		for k in range(3):
			var seg := Rect2(cx - 48.0 + float(k) * 33.0, cy + R + 12.0, 30.0, 7.0)
			draw_rect(seg, Color(0, 0, 0, 0.35), true)
			var f: float = clampf((drift - float(lows[k])) / (float(highs[k]) - float(lows[k])), 0.0, 1.0)
			if f > 0.0:
				var cc: Color = cols[k]
				draw_rect(Rect2(seg.position, Vector2(seg.size.x * f, seg.size.y)), cc, true)
			draw_rect(seg, Color(1, 1, 1, 0.35), false, 1.2)


# Radar bulat (berputar mengikuti arah kart): jalan sekitar, jembatan/terowongan berwarna, kotak item, lawan
class RadarView extends Control:
	const RANGE_M: float = 125.0
	var track: Node3D = null
	var racers: Array = []
	var player: Node3D = null

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_d: float) -> void:
		if visible:
			queue_redraw()

	func _map(p: Vector3, pp: Vector3, fwd: Vector3, rgt: Vector3, sc: float, c: Vector2) -> Vector2:
		var rel: Vector3 = p - pp
		return c + Vector2(rel.dot(rgt), -rel.dot(fwd)) * sc

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var R: float = minf(size.x, size.y) * 0.5 - 3.0
		draw_circle(c + Vector2(0, 5), R, Color(0, 0, 0, 0.18))
		draw_circle(c, R, Color(0.04, 0.07, 0.14, 0.58))
		if track == null or player == null or track.points.size() < 3:
			draw_arc(c, R, 0.0, TAU, 48, Color(0.30, 0.90, 1.0, 0.8), 3.0, true)
			return
		var yaw: float = float(player.yaw)
		var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
		var rgt := Vector3(-cos(yaw), 0.0, sin(yaw))
		var sc: float = R / RANGE_M
		var pp: Vector3 = player.global_position
		var pts: PackedVector3Array = track.points
		var n: int = pts.size()
		var segs: Array = []
		var prev: Vector2 = _map(pts[0], pp, fwd, rgt, sc, c)
		var first: Vector2 = prev
		for i in range(1, n + 1):
			var cur: Vector2 = first if i == n else _map(pts[i], pp, fwd, rgt, sc, c)
			if (prev - c).length() <= R * 0.99 and (cur - c).length() <= R * 0.99:
				var kind: String = String(track.section_kind[i - 1]) if (i - 1) < track.section_kind.size() else ""
				segs.append([prev, cur, kind])
			prev = cur
		for sg in segs:
			draw_line(sg[0], sg[1], Color(0.02, 0.04, 0.09, 0.95), 10.0, true)
		for sg in segs:
			var col := Color(0.62, 0.70, 0.84)
			if sg[2] == "bridge":
				col = Color(0.30, 0.86, 1.0)
			elif sg[2] == "tunnel":
				col = Color(0.74, 0.46, 1.0)
			draw_line(sg[0], sg[1], col, 5.5, true)
		for e in track.item_boxes:
			if float(e["cooldown"]) > 0.0:
				continue
			var q: Vector2 = _map(e["pos"], pp, fwd, rgt, sc, c)
			if (q - c).length() <= R - 4.0:
				draw_rect(Rect2(q - Vector2(3, 3), Vector2(6, 6)), Color(1.0, 0.86, 0.20), true)
		for r in racers:
			if r == player or not is_instance_valid(r):
				continue
			var q2: Vector2 = _map(r.global_position, pp, fwd, rgt, sc, c)
			var ahead: bool = float(r.race_progress) > float(player.race_progress)
			var rc: Color = Color(1.0, 0.36, 0.30) if ahead else Color(0.55, 0.78, 1.0)
			if (q2 - c).length() <= R - 5.0:
				draw_circle(q2, 5.0, Color(0.02, 0.04, 0.09))
				draw_circle(q2, 3.6, rc)
			else:
				var e2: Vector2 = c + (q2 - c).normalized() * (R - 5.0)
				draw_circle(e2, 3.2, Color(rc.r, rc.g, rc.b, 0.55))
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -9), c + Vector2(-6.5, 7), c + Vector2(6.5, 7)]), Color(1.0, 1.0, 1.0))
		draw_arc(c, R, 0.0, TAU, 56, Color(0.78, 0.92, 1.0, 0.55), 2.5, true)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -R - 1), c + Vector2(-6, -R + 9), c + Vector2(6, -R + 9)]), Color(1.0, 0.80, 0.14))

# Tombol kaca bulat tanpa teks (panah kembali ke lobi)
class GlassBack extends Control:
	signal pressed
	var _down: bool = false

	func _init() -> void:
		custom_minimum_size = Vector2(56, 56)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_down = true
				elif _down:
					_down = false
					pressed.emit()
				queue_redraw()
				accept_event()

	func _draw() -> void:
		var c := size * 0.5
		var r: float = minf(size.x, size.y) * 0.46
		var off: float = 4.0 if _down else 0.0
		var fc := c + Vector2(0, off)
		draw_circle(c + Vector2(0, 9), r, Color(0, 0, 0, 0.18))
		draw_circle(c + Vector2(0, 5.0 - off), r, Color(0.02, 0.04, 0.09, 0.50))
		draw_circle(fc, r, Color(0.30, 0.38, 0.55, 0.40 if not _down else 0.62))
		draw_arc(fc, r - 1.5, deg_to_rad(190.0), deg_to_rad(350.0), 20, Color(1, 1, 1, 0.75), 3.0, true)
		draw_arc(fc, r - 1.5, deg_to_rad(10.0), deg_to_rad(170.0), 20, Color(0, 0, 0, 0.30), 3.0, true)
		draw_arc(fc, r, 0.0, TAU, 32, Color(0.85, 0.92, 1.0, 0.65), 2.0, true)
		var w := Color(1, 1, 1, 0.95)
		draw_polyline(PackedVector2Array([fc + Vector2(5, -12), fc + Vector2(-7, 0), fc + Vector2(5, 12)]), w, 4.0, true)


func start_mode(cfg: Dictionary) -> void:
	var opts: Dictionary = cfg.get("options", {})
	if String(opts.get("race_mode", "gp")) == "street":
		var sr := Node3D.new()
		sr.set_script(StreetRunModeScript)
		sr.exit_requested.connect(func(): exit_requested.emit())
		sr.restart_requested.connect(func(): restart_requested.emit())
		add_child(sr)
		sr.start_mode(cfg)
		set_process(false)
		set_physics_process(false)
		return
	start_race(
		String(cfg.get("map", "island")),
		int(opts.get("laps", 3)),
		String(cfg.get("difficulty", "normal")),
		int(cfg.get("player_color", 0)),
		cfg.get("sfx_owner", null),
		String(opts.get("track", "")),
		String(opts.get("kart_class", "speedster")),
		String(opts.get("fx", "high")),
		String(opts.get("kart_accessory", "acc_none"))
	)

var player_accessory: String = "acc_none"

func start_race(map_key: String, laps: int, diff: String, p_color: int, sfx_node: Node, track_file: String = "", p_class: String = "speedster", fx_quality: String = "high", p_acc: String = "acc_none") -> void:
	player_class = p_class if KartRacerScript.CLASSES.has(p_class) else "speedster"
	player_accessory = p_acc if p_acc != "" else "acc_none"
	track_id = map_key
	total_laps = clampi(laps, 1, 5)
	difficulty = diff
	player_color_idx = p_color
	_sfx_owner = sfx_node

	_track = Node3D.new()
	_track.set_script(RaceTrackScript)
	add_child(_track)
	_track.build_track(track_file if track_file != "" else map_key, map_key)   # track_file kosong = trek klasik peta
	_fx_q = 1.0 if fx_quality != "low" else 0.35
	_build_weather(map_key)
	_build_factory_presses()
	_build_arctic_aurora()

	_cam = Camera3D.new()
	_cam.fov = 56.0
	_cam.far = 520.0
	add_child(_cam)
	_cam.current = true

	_spawn_racers()
	_build_hud()
	_snap_camera()

func _spawn_racers() -> void:
	_racers.clear()
	var base_skill: float = 0.88 if difficulty == "easy" else (1.06 if difficulty == "hard" else 0.97)
	# R11: lawan memakai kelas mobil yang berbeda-beda (tanpa kembar, di luar kelas pemain)
	var ai_classes: Array = KartRacerScript.CLASS_ORDER.duplicate()
	ai_classes.erase(player_class)
	ai_classes.shuffle()
	for i in range(6):
		var is_p: bool = (i == 5)
		var cidx: int = player_color_idx if is_p else ((player_color_idx + i + 1) % TeamColors.NAMES.size())
		var rname: String = "KAMU" if is_p else String(AI_NAMES[i % AI_NAMES.size()])
		var skill: float = base_skill + (float(4 - i) * 0.015)
		var grid: Dictionary = _track.get_start_grid_transform(i)
		var kart := Node3D.new()
		kart.set_script(KartRacerScript)
		kart.kart_class = player_class if is_p else String(ai_classes[i % ai_classes.size()])
		kart.kart_accessory = player_accessory if is_p else "acc_none"
		add_child(kart)
		kart.setup_racer(i, rname, cidx, is_p, skill, grid)
		_racers.append(kart)
		if is_p:
			_player = kart

func _snap_camera() -> void:
	if _player == null or _cam == null:
		return
	var fwd := Vector3(sin(_player.yaw), 0.0, cos(_player.yaw))
	_cam.position = _player.global_position - fwd * 10.5 + Vector3(0, 5.2, 0)
	_cam.look_at(_player.global_position + fwd * 6.0 + Vector3(0, 1.2, 0), Vector3.UP)

func _play_sfx(name: String, vol: float = 0.0) -> void:
	if _sfx_owner != null and _sfx_owner.has_method("play_sfx"):
		_sfx_owner.play_sfx(name, vol)

func _show_banner(txt: String) -> void:
	if _banner_lbl != null:
		_banner_lbl.text = txt
		_banner_lbl.visible = true
		_banner_timer = 2.0

func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0 and _banner_lbl != null:
			_banner_lbl.visible = false

	_update_time_of_day(delta)

	# R7: cuaca mengikuti pemain (salju / debu / percikan / serbuk sari)
	if _weather != null and _player != null and is_instance_valid(_player):
		_weather.global_position = _player.global_position + _weather_off
		if _weather_gust:
			_weather.speed_scale = 1.0 + 0.45 * sin(float(Time.get_ticks_msec()) * 0.0009)

	# R1: peringatan dikunci misil — berkedip, makin dekat makin cepat berbunyi
	if _lock_lbl != null:
		if _lock_timer > 0.0 and not _race_over:
			_lock_timer -= delta
			var pulse: float = 0.5 + 0.5 * absf(sin(float(Time.get_ticks_msec()) * 0.014))
			_lock_lbl.visible = true
			_lock_lbl.text = "DIKUNCI MISIL!  %d m" % int(_lock_dist)
			_lock_lbl.modulate = Color(1.0, 0.55 + 0.45 * pulse, 0.55 + 0.45 * pulse, 0.55 + 0.45 * pulse)
			_lock_beep -= delta
			if _lock_beep <= 0.0:
				_lock_beep = clampf(_lock_dist / 90.0, 0.16, 0.7)
				_play_sfx("switch", -2.0)
		else:
			_lock_lbl.visible = false

	# Countdown 3 - 2 - 1 - GO!
	if not _race_active and not _race_over:
		_countdown -= delta
		var c_int: int = int(ceilf(_countdown))
		if c_int != _last_cd_int:
			_last_cd_int = c_int
			if c_int >= 1 and c_int <= 3:
				_cd_lbl.text = str(c_int)
				_cd_lbl.modulate = Color(1.0, 0.80, 0.14) if c_int > 1 else Color(1.0, 0.35, 0.22)
				_play_sfx("switch")
			elif c_int <= 0:
				_race_active = true
				_cd_lbl.text = "GO!!"
				_cd_lbl.modulate = Color(0.16, 0.96, 0.48)
				_play_sfx("build", 1.5)
				var tw := create_tween()
				tw.tween_interval(0.75)
				tw.tween_callback(func():
					if is_instance_valid(_cd_lbl):
						_cd_lbl.visible = false
				)

	if _race_active:
		_race_time += delta

	# Input kemudi halus dari Pad Joystick Kiri (deadzone + kurva progresif agar tidak terlalu sensitif) + Keyboard
	var p_steer: float = 0.0
	if _touch_pad != null:
		var jx: float = _touch_pad.joystick_vector.x
		var deadzone: float = 0.15
		if absf(jx) > deadzone:
			var mag: float = clampf((absf(jx) - deadzone) / (1.0 - deadzone), 0.0, 1.0)
			# Geser kiri (jx < 0) -> p_steer positif (+1 belok kiri), geser kanan -> negatif (-1 belok kanan)
			p_steer = -signf(jx) * pow(mag, 1.55)
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		p_steer = 1.0
	elif Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		p_steer = -1.0
	var p_gas: bool = (_touch_pad != null and _touch_pad.is_held("gas")) or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var p_brake: bool = (_touch_pad != null and _touch_pad.is_held("brake")) or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	var p_drift: bool = (_touch_pad != null and _touch_pad.is_held("drift")) or Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_SPACE)
	if _player != null:
		_player.nos_held = (_touch_pad != null and _touch_pad.is_held("nos")) or Input.is_key_pressed(KEY_N) or Input.is_key_pressed(KEY_CTRL)

	var leader_prog: float = 0.0
	for r in _racers:
		leader_prog = maxf(leader_prog, float(r.race_progress))

	for r in _racers:
		r.step_racer(delta, _track, _race_active, total_laps, _race_time, p_steer, p_gas, p_brake, p_drift, leader_prog, self)

	# Tabrakan antar kart
	for i in range(_racers.size()):
		for j in range(i + 1, _racers.size()):
			var a: Node3D = _racers[i]
			var b: Node3D = _racers[j]
			var diff: Vector3 = b.global_position - a.global_position
			diff.y = 0.0
			var d: float = diff.length()
			if d > 0.01 and d < 2.2:
				var push: Vector3 = diff.normalized() * (2.2 - d) * 0.5
				a.global_position -= push
				b.global_position += push

	_update_projectiles(delta)
	_update_tunnel_fx(delta)
	_update_camera(delta)
	_update_hud()

# Terowongan: redupkan matahari/ambient & nyalakan lampu di atas kart pemain saat di dalam
func _tunnel_env() -> Dictionary:
	var o = _sfx_owner
	var d: Dictionary = {}
	if o != null and o.get("_sun") != null:
		d["sun"] = o.get("_sun")
		d["fill"] = o.get("_fill_light")
		var we = o.get("_world_env")
		if we != null and we.environment != null:
			d["env"] = we.environment
	return d

func _update_tunnel_fx(delta: float) -> void:
	if _player == null or _track == null or not _track.has_tunnel:
		return
	var proj: Dictionary = _track.project_position(_player.global_position, _pl_seg)
	_pl_seg = int(proj["seg"])
	_tun_t = move_toward(_tun_t, 1.0 if _track.is_tunnel(_pl_seg) else 0.0, delta * 2.2)
	var nd: Dictionary = _tunnel_env()
	if _tun_base.is_empty() and not nd.is_empty():
		if nd.has("sun") and is_instance_valid(nd["sun"]):
			_tun_base["sun"] = (nd["sun"] as DirectionalLight3D).light_energy
		if nd.has("fill") and nd["fill"] != null and is_instance_valid(nd["fill"]):
			_tun_base["fill"] = (nd["fill"] as DirectionalLight3D).light_energy
		if nd.has("env"):
			_tun_base["amb"] = (nd["env"] as Environment).ambient_light_energy
	var k: float = lerpf(1.0, 0.22, _tun_t)
	if _tun_base.has("sun") and nd.has("sun") and is_instance_valid(nd["sun"]):
		(nd["sun"] as DirectionalLight3D).light_energy = float(_tun_base["sun"]) * k
	if _tun_base.has("fill") and nd.has("fill") and nd["fill"] != null and is_instance_valid(nd["fill"]):
		(nd["fill"] as DirectionalLight3D).light_energy = float(_tun_base["fill"]) * k
	if _tun_base.has("amb") and nd.has("env"):
		(nd["env"] as Environment).ambient_light_energy = float(_tun_base["amb"]) * lerpf(1.0, 0.45, _tun_t)
	if _tun_omni == null:
		_tun_omni = OmniLight3D.new()
		_tun_omni.omni_range = 20.0
		_tun_omni.light_color = Color(1.0, 0.93, 0.78)
		_tun_omni.position = Vector3(0.0, 4.2, 0.0)
		_player.add_child(_tun_omni)
	_tun_omni.light_energy = 2.4 * _tun_t
	_tun_omni.visible = _tun_t > 0.01

# R7b: siklus waktu peta island — siang perlahan menuju senja selama balapan (hanya warna + sudut matahari; energi cahaya tetap
# dikendalikan efek terowongan). Dikembalikan saat keluar mode.
func _update_time_of_day(delta: float) -> void:
	if track_id != "island" or not _race_active:
		return
	var nd: Dictionary = _tunnel_env()
	if nd.is_empty() or not nd.has("sun") or nd["sun"] == null or not is_instance_valid(nd["sun"]):
		return
	var sun: DirectionalLight3D = nd["sun"]
	var env: Environment = null
	if nd.has("env"):
		env = nd["env"]
	var sky_mat: ProceduralSkyMaterial = null
	if env != null and env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
		sky_mat = env.sky.sky_material
	if _tod_base.is_empty():
		_tod_base["sun_col"] = sun.light_color
		_tod_base["sun_rx"] = sun.rotation_degrees.x
		if env != null:
			_tod_base["amb"] = env.ambient_light_color
			_tod_base["fog"] = env.fog_light_color
		if sky_mat != null:
			_tod_base["sky_top"] = sky_mat.sky_top_color
			_tod_base["sky_hor"] = sky_mat.sky_horizon_color
			_tod_base["gnd_hor"] = sky_mat.ground_horizon_color
	_tod_clock += delta
	var ph: float = smoothstep(0.0, 1.0, clampf(_tod_clock / 210.0, 0.0, 1.0))   # ±3,5 menit menuju senja
	sun.light_color = (_tod_base["sun_col"] as Color).lerp(Color(1.0, 0.58, 0.32), ph)
	sun.rotation_degrees.x = lerpf(float(_tod_base["sun_rx"]), float(_tod_base["sun_rx"]) * 0.45, ph)
	if env != null and _tod_base.has("amb"):
		env.ambient_light_color = (_tod_base["amb"] as Color).lerp(Color(0.78, 0.56, 0.62), ph)
		env.fog_light_color = (_tod_base["fog"] as Color).lerp(Color(0.95, 0.60, 0.42), ph)
	if sky_mat != null and _tod_base.has("sky_top"):
		sky_mat.sky_top_color = (_tod_base["sky_top"] as Color).lerp(Color(0.30, 0.22, 0.46), ph)
		sky_mat.sky_horizon_color = (_tod_base["sky_hor"] as Color).lerp(Color(1.0, 0.62, 0.38), ph)
		sky_mat.ground_horizon_color = (_tod_base["gnd_hor"] as Color).lerp(Color(0.85, 0.5, 0.36), ph)

func _restore_time_of_day() -> void:
	if _tod_base.is_empty():
		return
	var nd: Dictionary = _tunnel_env()
	if nd.has("sun") and nd["sun"] != null and is_instance_valid(nd["sun"]):
		var sun: DirectionalLight3D = nd["sun"]
		sun.light_color = _tod_base["sun_col"]
		sun.rotation_degrees.x = float(_tod_base["sun_rx"])
	if nd.has("env") and _tod_base.has("amb"):
		var env: Environment = nd["env"]
		env.ambient_light_color = _tod_base["amb"]
		env.fog_light_color = _tod_base["fog"]
		if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial and _tod_base.has("sky_top"):
			var sm: ProceduralSkyMaterial = env.sky.sky_material
			sm.sky_top_color = _tod_base["sky_top"]
			sm.sky_horizon_color = _tod_base["sky_hor"]
			sm.ground_horizon_color = _tod_base["gnd_hor"]
	_tod_base.clear()

func _exit_tree() -> void:
	_restore_time_of_day()
	# kembalikan pencahayaan dunia bila keluar mode saat berada di terowongan
	if _tun_base.is_empty():
		return
	var nd: Dictionary = _tunnel_env()
	if nd.has("sun") and is_instance_valid(nd["sun"]) and _tun_base.has("sun"):
		(nd["sun"] as DirectionalLight3D).light_energy = float(_tun_base["sun"])
	if nd.has("fill") and nd["fill"] != null and is_instance_valid(nd["fill"]) and _tun_base.has("fill"):
		(nd["fill"] as DirectionalLight3D).light_energy = float(_tun_base["fill"])
	if nd.has("env") and _tun_base.has("amb"):
		(nd["env"] as Environment).ambient_light_energy = float(_tun_base["amb"])

func _update_camera(delta: float) -> void:
	if _player == null or _cam == null:
		return
	var fwd := Vector3(sin(_player.yaw), 0.0, cos(_player.yaw))
	var dist: float = (11.2 if _player.boost_timer > 0.0 else 9.8) - _tun_t * 1.6
	var cam_h: float = lerpf(4.9, 3.3, _tun_t)   # di terowongan kamera turun agar tidak menembus atap
	var target_pos: Vector3 = _player.global_position - fwd * dist + Vector3(0, cam_h, 0)
	_cam.position = _cam.position.lerp(target_pos, minf(1.0, 7.5 * delta))
	_cam.look_at(_player.global_position + fwd * 7.0 + Vector3(0, 1.3, 0), Vector3.UP)
	var target_fov: float = 68.0 if _player.boost_timer > 0.0 else (60.0 if _player.is_drifting else 55.0)
	_cam.fov = lerpf(_cam.fov, target_fov, 6.0 * delta)

func _get_sorted_standings() -> Array:
	var list: Array = _racers.duplicate()
	list.sort_custom(func(a, b):
		if a.finished and b.finished:
			return a.finish_time < b.finish_time
		if a.finished != b.finished:
			return a.finished
		return a.race_progress > b.race_progress
	)
	return list

func _update_hud() -> void:
	if _player == null:
		return
	var standings: Array = _get_sorted_standings()
	var rank: int = standings.find(_player) + 1
	if _race_hud != null:
		var mins: int = int(_race_time) / 60
		var secs: float = fmod(_race_time, 60.0)
		_race_hud.pos = rank
		_race_hud.total = _racers.size()
		_race_hud.lap = _player.lap
		_race_hud.laps = total_laps
		_race_hud.time_txt = "%02d:%04.1f" % [mins, secs]
		_race_hud.speed_kmh = absf(_player.speed) * 3.8
		_race_hud.drift = _player.drift_charge if _player.is_drifting else 0.0
		_race_hud.boost = _player.boost_timer > 0.0

	if _touch_pad != null:
		var it: String = _player.held_item
		var roul: bool = float(_player.item_roulette) > 0.0
		if roul:
			# R3: roulette — ikon item berputar cepat sebelum item sebenarnya terungkap
			var rkeys: Array = ["turbo", "missile", "triple_missile", "shield", "bomb", "shockwave", "oil", "emp", "mine", "well", "laser", "slow"]
			var slot: int = int(float(Time.get_ticks_msec()) / 85.0) % rkeys.size()
			it = String(rkeys[slot])
			if slot != _roul_slot:
				_roul_slot = slot
				_play_sfx("switch", -9.0)
		elif _roul_active and _player.held_item != "":
			_play_sfx("switch", 0.8)
			_show_banner("SENJATA: " + String(ITEM_LABELS.get(_player.held_item, String(_player.held_item).to_upper())).replace("\n", " "))
		_roul_active = roul
		var icon_map: Dictionary = {"": "empty", "turbo": "turbo", "missile": "missile", "triple_missile": "triple", "shield": "shield", "bomb": "bomb", "shockwave": "shock", "oil": "oil", "emp": "emp", "mine": "mine", "well": "well", "laser": "laser", "slow": "slow"}
		_touch_pad.update_button("item", "", ITEM_COLORS.get(it, ITEM_COLORS[""]), String(icon_map.get(it, "empty")))
		_touch_pad.set_button_glow("item", it != "" and not roul)   # item terisi -> tombol menyala berdenyut
		_touch_pad.set_button_glow("drift", _player.is_drifting and _player.drift_charge > 1.25)   # mini-turbo siap
		_touch_pad.set_button_fill("nos", _player.nos / 100.0, _player.nos_locked)   # R10: cincin tangki NOS (isi ulang terlihat)
	if _radar != null and (_radar as RadarView).track == null:
		(_radar as RadarView).track = _track
		(_radar as RadarView).racers = _racers
		(_radar as RadarView).player = _player

# ---------------------------------------------------------------- 6 Senjata & Item CTR
func use_racer_item(racer: Node3D) -> void:
	if racer == null or racer.held_item == "" or not _race_active or float(racer.item_roulette) > 0.0:
		return
	var it: String = racer.held_item
	racer.held_item = ""
	if it == "turbo":
		racer.apply_boost(2.2)
		if racer.is_player:
			_play_sfx("build", 1.2)
			_show_banner("TURBO BOOST AKTIF!!")
	elif it == "shield":
		racer.shield_timer = 7.5
		if racer.is_player:
			_play_sfx("switch", 1.0)
			_show_banner("PERISAI ENERGI AKTIF!")
	elif it == "missile":
		_spawn_missile(racer, 0.0)
		if racer.is_player:
			_play_sfx("explosion", -3.0)
			_show_banner("MISIL PELACAK DILUNCURKAN!")
	elif it == "triple_missile":
		for ang_off in [-0.22, 0.0, 0.22]:
			_spawn_missile(racer, ang_off)
		if racer.is_player:
			_play_sfx("explosion", 0.5)
			_show_banner("TRIPLE MISIL DILUNCURKAN!!")
	elif it == "bomb":
		_spawn_bomb(racer)
		if racer.is_player:
			_play_sfx("drop")
			_show_banner("BOM DIJATUHKAN DI BELAKANG!")
	elif it == "shockwave":
		_trigger_shockwave(racer)
	elif it == "oil":
		_drop_oil(racer)
		if racer.is_player:
			_play_sfx("drop")
			_show_banner("OLI LICIN DITUMPAHKAN!")
	elif it == "emp":
		_trigger_emp(racer)
	elif it == "mine":
		_spawn_mine(racer)
		if racer.is_player:
			_play_sfx("drop", 0.6)
			_show_banner("RANJAU MAGNET DIPASANG!")
	elif it == "well":
		_spawn_well(racer)
		if racer.is_player:
			_play_sfx("switch", 0.4)
			_show_banner("SUMUR GRAVITASI AKTIF!")
	elif it == "laser":
		_fire_laser(racer)
	elif it == "slow":
		_cast_time_slow(racer)

# R5: time slow — semua lawan (yang tak berperisai) diperlambat ±4,5 dtk
func _cast_time_slow(racer: Node3D) -> void:
	for r in _racers:
		if r == racer or float(r.shield_timer) > 0.0:
			continue
		r.time_slow = 4.5
		_vfx_burst(r.global_position + Vector3(0, 0.9, 0), Color(0.7, 0.6, 1.0, 0.9), Color(0.35, 0.3, 0.9), 14, 0.22, 4.0, 0.7)
		if r.is_player:
			_play_sfx("switch", 0.6)
			_show_banner("WAKTU DILAMBATKAN LAWAN!")
	if racer.is_player:
		_play_sfx("switch", 0.8)
		_show_banner("WAKTU LAMBAT: LAWAN MELAMBAT!")

# R4: laser — sinar lurus ke depan (±52 m), mengenai semua lawan di jalurnya; pemakai tidak terkena
func _fire_laser(racer: Node3D) -> void:
	var fwd := Vector3(sin(racer.yaw), 0.0, cos(racer.yaw))
	var origin: Vector3 = racer.global_position + Vector3(0, 0.8, 0)
	var length: float = 52.0
	for r in _racers:
		if r == racer:
			continue
		var rel: Vector3 = r.global_position - racer.global_position
		var along: float = rel.x * fwd.x + rel.z * fwd.z
		if along < 1.0 or along > length:
			continue
		var side: float = absf(rel.x * fwd.z - rel.z * fwd.x)
		if side < 2.3 and r.apply_hit():
			_vfx_burst(r.global_position + Vector3(0, 0.8, 0), Color(0.5, 1.0, 1.0, 0.95), Color(0.2, 0.5, 1.0), 18, 0.2, 7.0, 0.45)
			if r.is_player:
				_play_sfx("explosion", 0.5)
				_show_banner("DISAMBAR LASER!")
	var beam := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.3, 0.3, length)
	beam.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.45, 1.0, 0.95, 0.9)
	beam.material_override = mat
	beam.position = origin + fwd * (length * 0.5)
	beam.rotation.y = racer.yaw
	add_child(beam)
	var tw := create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.35)
	tw.tween_callback(beam.queue_free)
	if racer.is_player:
		_play_sfx("explosion", -4.0)
		_show_banner("LASER DITEMBAKKAN!")

# S9: peluang item menurut posisi — juara depan dapat item lemah, yang tertinggal dapat item kuat
func roll_item(racer: Node3D) -> String:
	var st: Array = _get_sorted_standings()
	var rank: int = st.find(racer)
	var n: int = st.size()
	var pool: Array
	if rank <= 1:
		pool = ["shield", "bomb", "oil", "mine", "turbo", "oil", "shield"]
	elif rank >= n - 2:
		pool = ["turbo", "triple_missile", "missile", "shockwave", "emp", "well", "laser", "slow", "turbo", "triple_missile"]
	else:
		pool = ["turbo", "missile", "shield", "oil", "well", "mine", "emp", "bomb", "shockwave", "laser", "slow"]
	return String(pool[randi() % pool.size()])

func _flat_disc(col: Color, emit_col: Color, rad: float, emit: float, alpha: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = rad
	cm.bottom_radius = rad
	cm.height = 0.05
	cm.radial_segments = 20
	mi.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(col.r, col.g, col.b, alpha)
	mat.roughness = 0.15
	mat.metallic = 0.6
	if alpha < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit > 0.0:
		mat.emission_enabled = true
		mat.emission = emit_col
		mat.emission_energy_multiplier = emit
	mi.material_override = mat
	return mi

func _drop_oil(owner_r: Node3D) -> void:
	var fwd := Vector3(sin(owner_r.yaw), 0.0, cos(owner_r.yaw))
	var pos: Vector3 = owner_r.global_position - fwd * 3.2
	var mi: MeshInstance3D = _flat_disc(Color(0.05, 0.04, 0.08), Color(0.5, 0.2, 0.9), 3.4, 0.35, 0.92)
	mi.position = Vector3(pos.x, pos.y - 0.08, pos.z)
	add_child(mi)
	_oils.append({"node": mi, "owner": owner_r, "pos": pos, "life": 14.0})

func _trigger_emp(owner_r: Node3D) -> void:
	var origin: Vector3 = owner_r.global_position
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 1.0
	tor.outer_radius = 1.25
	ring.mesh = tor
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.95, 1.0, 0.9)
	mat.emission_enabled = true
	mat.emission = Color(0.3, 0.95, 1.0)
	mat.emission_energy_multiplier = 2.4
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = mat
	ring.position = origin + Vector3(0, 0.8, 0)
	add_child(ring)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector3(38.0, 1.0, 38.0), 0.6)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.6)
	tw.tween_callback(ring.queue_free)
	var hit: int = 0
	for r in _racers:
		if r == owner_r:
			continue
		if Vector2(origin.x - r.global_position.x, origin.z - r.global_position.z).length() < 45.0:
			if r.held_item != "" or r.boost_timer > 0.0:
				r.held_item = ""
				r.boost_timer = 0.0
				hit += 1
				if r.is_player:
					_play_sfx("explosion", 0.4)
					_show_banner("ITEM-MU DIHANCURKAN EMP!")
	if owner_r.is_player:
		_play_sfx("switch", 1.4)
		_show_banner("EMP!! (%d LAWAN TERKENA)" % hit if hit > 0 else "EMP DILEPASKAN!")

func _spawn_mine(owner_r: Node3D) -> void:
	var fwd := Vector3(sin(owner_r.yaw), 0.0, cos(owner_r.yaw))
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.5
	sph.height = 1.0
	mi.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.14, 0.16)
	mat.emission_enabled = true
	mat.emission = Color(0.2, 0.95, 0.85)
	mat.emission_energy_multiplier = 1.6
	mi.material_override = mat
	var bpos: Vector3 = owner_r.global_position - fwd * 2.8 + Vector3(0, 0.55, 0)
	mi.position = bpos
	add_child(mi)
	_bombs.append({"node": mi, "owner": owner_r, "pos": bpos, "arm": 1.0, "life": 22.0, "mag": true})

func _spawn_well(owner_r: Node3D) -> void:
	var fwd := Vector3(sin(owner_r.yaw), 0.0, cos(owner_r.yaw))
	var pos: Vector3 = owner_r.global_position + fwd * 16.0
	var root := Node3D.new()
	root.position = Vector3(pos.x, pos.y + 0.2, pos.z)
	add_child(root)
	var disc: MeshInstance3D = _flat_disc(Color(0.1, 0.2, 0.9), Color(0.3, 0.5, 1.0), 12.0, 1.0, 0.28)
	root.add_child(disc)
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.3
	sm.height = 2.6
	core.mesh = sm
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.1, 0.2, 1.0, 0.7)
	cmat.emission_enabled = true
	cmat.emission = Color(0.3, 0.5, 1.0)
	cmat.emission_energy_multiplier = 2.4
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core.material_override = cmat
	core.position = Vector3(0, 1.2, 0)
	root.add_child(core)
	_wells.append({"node": root, "owner": owner_r, "pos": pos, "life": 5.0})

func _trigger_shockwave(owner_r: Node3D) -> void:
	var origin: Vector3 = owner_r.global_position
	# Efek cincin gelombang kejut 3D
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 1.0
	tor.outer_radius = 1.5
	ring.mesh = tor
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.30, 1.0, 0.90)
	mat.emission_enabled = true
	mat.emission = Color(0.80, 0.35, 1.0)
	mat.emission_energy_multiplier = 2.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = mat
	ring.position = origin + Vector3(0, 0.7, 0)
	add_child(ring)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector3(11.0, 1.0, 11.0), 0.45)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.45)
	tw.tween_callback(ring.queue_free)

	var hits: int = 0
	for r in _racers:
		if r == owner_r:
			continue
		if Vector2(origin.x - r.global_position.x, origin.z - r.global_position.z).length() < 14.5:
			if r.apply_hit():
				hits += 1
				if r.is_player:
					_play_sfx("explosion", 0.6)
					_show_banner("TERKENA SHOCKWAVE LAWAN!")
	if owner_r.is_player:
		_play_sfx("explosion", 1.0)
		_show_banner("SHOCKWAVE!! (%d LAWAN TERPENTAL)" % hits if hits > 0 else "SHOCKWAVE AKTIF!")

func _spawn_missile(owner_r: Node3D, yaw_offset: float) -> void:
	var standings: Array = _get_sorted_standings()
	var idx: int = standings.find(owner_r)
	var target_r: Node3D = standings[idx - 1] if idx > 0 else standings[0]
	if target_r == owner_r:
		target_r = null
	var m_yaw: float = owner_r.yaw + yaw_offset
	var fwd := Vector3(sin(m_yaw), 0.0, cos(m_yaw))
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.45
	sph.height = 0.9
	mi.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.30, 0.14)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.42, 0.10)
	mat.emission_energy_multiplier = 2.0
	mi.material_override = mat
	var start_p: Vector3 = owner_r.global_position + fwd * 2.4 + Vector3(0, 0.9, 0)
	mi.position = start_p
	add_child(mi)
	_attach_missile_smoke(mi)
	_missiles.append({"node": mi, "owner": owner_r, "target": target_r, "pos": start_p, "dir": fwd, "life": 5.0})

func _spawn_bomb(owner_r: Node3D) -> void:
	var fwd := Vector3(sin(owner_r.yaw), 0.0, cos(owner_r.yaw))
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.62
	sph.height = 1.24
	mi.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.14, 0.14, 0.18)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.25, 0.10)
	mat.emission_energy_multiplier = 1.1
	mi.material_override = mat
	var bpos: Vector3 = owner_r.global_position - fwd * 2.8 + Vector3(0, 0.65, 0)
	mi.position = bpos
	add_child(mi)
	_bombs.append({"node": mi, "owner": owner_r, "pos": bpos, "arm": 0.45, "life": 18.0})

# R7b-2: mesin pres factory — dekor bergerak naik-turun di tepi trek (tidak menghalangi jalan)
func _build_factory_presses() -> void:
	if track_id != "factory" or _track == null:
		return
	var count: int = 8 if _fx_q >= 1.0 else 4
	var step: int = maxi(1, int(_track.SAMPLES / count))
	var mat_dark := StandardMaterial3D.new()
	mat_dark.albedo_color = Color(0.16, 0.18, 0.22)
	mat_dark.metallic = 0.6
	mat_dark.roughness = 0.5
	var mat_head := StandardMaterial3D.new()
	mat_head.albedo_color = Color(0.95, 0.72, 0.12)
	mat_head.metallic = 0.5
	mat_head.roughness = 0.4
	var mat_lamp := StandardMaterial3D.new()
	mat_lamp.albedo_color = Color(1.0, 0.45, 0.1)
	mat_lamp.emission_enabled = true
	mat_lamp.emission = Color(1.0, 0.4, 0.05)
	mat_lamp.emission_energy_multiplier = 2.5
	var placed: int = 0
	for n in range(count):
		var i: int = (n * step + int(step * 0.5)) % _track.SAMPLES
		var clear: bool = true
		for k in range(i - 4, i + 5):
			if String(_track.section_kind[posmod(k, _track.SAMPLES)]) != "":
				clear = false
				break
		if not clear:
			continue
		var side: float = 1.0 if n % 2 == 0 else -1.0
		var p: Vector3 = _track.points[i] + _track.rights[i] * side * (float(_track.widths[i]) + 11.0)
		var root := Node3D.new()
		root.position = Vector3(p.x, p.y, p.z)
		root.rotation.y = atan2(_track.rights[i].x, _track.rights[i].z)
		add_child(root)
		_fx_box(root, Vector3(6.4, 0.8, 6.4), Vector3(0, 0.4, 0), mat_dark)
		for sx in [-2.6, 2.6]:
			_fx_box(root, Vector3(0.9, 8.0, 0.9), Vector3(sx, 4.4, 0), mat_dark)
		_fx_box(root, Vector3(6.4, 0.7, 1.4), Vector3(0, 8.6, 0), mat_dark)
		_fx_box(root, Vector3(0.5, 0.5, 0.5), Vector3(0, 9.2, 0), mat_lamp)
		var head := _fx_box(root, Vector3(4.6, 1.5, 4.6), Vector3(0, 6.0, 0), mat_head)
		_fx_box(head, Vector3(4.8, 0.25, 4.8), Vector3(0, -0.6, 0), mat_dark)
		head.position.y = randf_range(1.8, 6.0)
		var wp: Vector3 = root.position
		var tw := create_tween().set_loops()
		tw.tween_property(head, "position:y", 6.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_interval(0.4)
		tw.tween_property(head, "position:y", 1.7, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func(): _vfx_burst(wp + Vector3(0, 0.6, 0), Color(0.85, 0.85, 0.85, 0.5), Color(0.5, 0.5, 0.5), 6, 0.22, 2.6, 0.45))
		tw.tween_interval(0.5)
		placed += 1

func _fx_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

# R7b-3: pita cahaya aurora borealis animasi di langit peta arctic (3 pita [1 bila EFEK RENDAH], 0 beban CPU)
func _build_arctic_aurora() -> void:
	if track_id != "arctic":
		return
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform float phase_off = 0.0;
void vertex() {
	float sway = sin(UV.x * 10.0 + TIME * 0.55 + phase_off) * 9.0 + cos(UV.x * 5.0 - TIME * 0.35) * 5.0;
	VERTEX.z += sway * UV.y;
}
void fragment() {
	float w1 = sin(UV.x * 16.0 + TIME * 0.85 + phase_off) * 0.5 + 0.5;
	float w2 = sin(UV.x * 29.0 - TIME * 1.25 + phase_off * 1.7) * 0.5 + 0.5;
	float curtain = pow(clamp(w1 * 0.65 + w2 * 0.35, 0.0, 1.0), 1.35);
	float v_fade = smoothstep(0.0, 0.28, UV.y) * smoothstep(1.0, 0.18, UV.y);
	float h_fade = smoothstep(0.0, 0.14, UV.x) * smoothstep(1.0, 0.86, UV.x);
	vec3 c_green = vec3(0.14, 0.96, 0.56);
	vec3 c_cyan = vec3(0.16, 0.86, 1.0);
	vec3 c_violet = vec3(0.62, 0.28, 1.0);
	vec3 col = mix(c_green, c_cyan, clamp(UV.y * 1.25, 0.0, 1.0));
	col = mix(col, c_violet, smoothstep(0.48, 0.95, UV.y));
	ALBEDO = col * (0.75 + 0.65 * curtain);
	ALPHA = clamp(curtain * v_fade * h_fade * 0.58, 0.0, 0.68);
}
"""
	var rib_count: int = 3 if _fx_q >= 1.0 else 1
	var configs: Array = [
		{"r": 385.0, "y": 88.0, "h": 44.0, "a0": -1.15, "a1": 1.35, "phase": 0.0},
		{"r": 430.0, "y": 106.0, "h": 52.0, "a0": 0.85, "a1": 3.35, "phase": 2.1},
		{"r": 355.0, "y": 78.0, "h": 38.0, "a0": -2.85, "a1": -0.75, "phase": 4.2},
	]
	var segs: int = 24
	for ri in range(rib_count):
		var cfg: Dictionary = configs[ri] as Dictionary
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("phase_off", float(cfg["phase"]))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var rad: float = float(cfg["r"])
		var base_y: float = float(cfg["y"])
		var h: float = float(cfg["h"])
		var a0: float = float(cfg["a0"])
		var a1: float = float(cfg["a1"])
		for si in range(segs + 1):
			var u: float = float(si) / float(segs)
			var ang: float = lerpf(a0, a1, u)
			var wave_r: float = rad + sin(u * TAU * 1.5 + float(ri)) * 28.0
			var x: float = cos(ang) * wave_r
			var z: float = sin(ang) * wave_r
			st.set_uv(Vector2(u, 0.0))
			st.add_vertex(Vector3(x, base_y, z))
			st.set_uv(Vector2(u, 1.0))
			st.add_vertex(Vector3(x, base_y + h, z))
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

# R7: partikel atmosfer per peta; jumlah mengikuti opsi EFEK (TINGGI / RENDAH)
func _build_weather(map_key: String) -> void:
	if _weather != null and is_instance_valid(_weather):
		_weather.queue_free()
	var p := CPUParticles3D.new()
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	var g := Gradient.new()
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.vertex_color_use_as_albedo = true
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_weather_gust = false
	if map_key == "arctic":
		# salju turun
		p.amount = int(300.0 * _fx_q)
		p.lifetime = 5.0
		p.emission_box_extents = Vector3(34, 2, 34)
		_weather_off = Vector3(0, 13, 0)
		p.direction = Vector3(0.15, -1, 0.1)
		p.spread = 18.0
		p.gravity = Vector3(0, -1.0, 0)
		p.initial_velocity_min = 1.5
		p.initial_velocity_max = 3.0
		var sm := SphereMesh.new()
		sm.radius = 0.08
		sm.height = 0.16
		sm.radial_segments = 5
		sm.rings = 2
		sm.material = pm
		p.mesh = sm
		g.set_color(0, Color(1, 1, 1, 0.9))
		g.set_color(1, Color(0.85, 0.92, 1.0, 0.0))
	elif map_key == "canyon":
		# badai debu: guratan debu horizontal, berhembus berombak
		p.amount = int(130.0 * _fx_q)
		p.lifetime = 2.6
		p.emission_box_extents = Vector3(30, 4, 30)
		_weather_off = Vector3(-18, 3, 0)
		p.direction = Vector3(1, 0.04, 0.25)
		p.spread = 6.0
		p.gravity = Vector3.ZERO
		p.initial_velocity_min = 16.0
		p.initial_velocity_max = 26.0
		var bm := BoxMesh.new()
		bm.size = Vector3(1.8, 0.05, 0.05)
		bm.material = pm
		p.mesh = bm
		g.set_color(0, Color(0.92, 0.72, 0.46, 0.0))
		g.set_color(1, Color(0.92, 0.72, 0.46, 0.0))
		g.add_point(0.3, Color(0.92, 0.74, 0.5, 0.42))
		_weather_gust = true
	elif map_key == "factory":
		# percikan api naik dari tanah
		p.amount = int(70.0 * _fx_q)
		p.lifetime = 1.7
		p.emission_box_extents = Vector3(32, 0.5, 32)
		_weather_off = Vector3(0, 0.4, 0)
		p.direction = Vector3.UP
		p.spread = 28.0
		p.gravity = Vector3(0, -2.5, 0)
		p.initial_velocity_min = 3.0
		p.initial_velocity_max = 7.0
		var sm2 := SphereMesh.new()
		sm2.radius = 0.07
		sm2.height = 0.14
		sm2.radial_segments = 5
		sm2.rings = 2
		sm2.material = pm
		p.mesh = sm2
		g.set_color(0, Color(1.0, 0.75, 0.25, 0.95))
		g.set_color(1, Color(1.0, 0.25, 0.08, 0.0))
	else:
		# island (dan peta lain): serbuk sari / kelopak melayang pelan
		p.amount = int(90.0 * _fx_q)
		p.lifetime = 6.0
		p.emission_box_extents = Vector3(32, 6, 32)
		_weather_off = Vector3(0, 4, 0)
		p.direction = Vector3(0.4, -0.1, 0.25)
		p.spread = 40.0
		p.gravity = Vector3(0, -0.15, 0)
		p.initial_velocity_min = 0.6
		p.initial_velocity_max = 1.4
		var sm3 := SphereMesh.new()
		sm3.radius = 0.09
		sm3.height = 0.18
		sm3.radial_segments = 5
		sm3.rings = 2
		sm3.material = pm
		p.mesh = sm3
		g.set_color(0, Color(1.0, 0.95, 0.6, 0.0))
		g.set_color(1, Color(1.0, 0.95, 0.7, 0.0))
		g.add_point(0.3, Color(1.0, 0.96, 0.7, 0.6))
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.5
	p.color_ramp = g
	add_child(p)
	p.emitting = true
	_weather = p

# R2: ledakan partikel sekali-jalan (otomatis dibersihkan)
func _vfx_burst(pos: Vector3, col_a: Color, col_b: Color, amount: int, size: float, speed: float, life: float) -> void:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.95
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 180.0
	p.gravity = Vector3(0, -4.0, 0)
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.4
	var sm := SphereMesh.new()
	sm.radius = size
	sm.height = size * 2.0
	sm.radial_segments = 6
	sm.rings = 3
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.vertex_color_use_as_albedo = true
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.material = pm
	p.mesh = sm
	var g := Gradient.new()
	g.set_color(0, col_a)
	g.set_color(1, Color(col_b.r, col_b.g, col_b.b, 0.0))
	p.color_ramp = g
	add_child(p)
	p.emitting = true
	get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)

# R2: jejak asap di belakang misil (partikel dunia, tidak ikut bergerak bersama misil)
func _attach_missile_smoke(node: Node3D) -> void:
	var p := CPUParticles3D.new()
	p.amount = 28
	p.lifetime = 0.7
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 20.0
	p.gravity = Vector3(0, 0.8, 0)
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.9
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.5
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.4
	sm.radial_segments = 6
	sm.rings = 3
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.vertex_color_use_as_albedo = true
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.material = pm
	p.mesh = sm
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.62, 0.22, 0.9))
	g.set_color(1, Color(0.5, 0.5, 0.55, 0.0))
	g.add_point(0.25, Color(0.6, 0.6, 0.64, 0.6))
	p.color_ramp = g
	node.add_child(p)
	p.emitting = true

func _update_projectiles(delta: float) -> void:
	var keep_m: Array = []
	var lock_d: float = INF   # jarak misil terdekat yang mengunci pemain
	for m in _missiles:
		m["life"] = float(m["life"]) - delta
		var node: Node3D = m["node"]
		var hit_done: bool = false
		if float(m["life"]) > 0.0 and is_instance_valid(node):
			var pos: Vector3 = m["pos"]
			var dir: Vector3 = m["dir"]
			var tgt: Node3D = m["target"]
			if tgt != null and is_instance_valid(tgt) and not tgt.finished:
				if tgt == _player:
					lock_d = minf(lock_d, Vector2(pos.x - tgt.global_position.x, pos.z - tgt.global_position.z).length())
				var to_t: Vector3 = tgt.global_position + Vector3(0, 0.8, 0) - pos
				to_t.y = 0.0
				if to_t.length_squared() > 0.1:
					dir = dir.lerp(to_t.normalized(), minf(1.0, 7.5 * delta)).normalized()
			pos += dir * 56.0 * delta
			m["pos"] = pos
			m["dir"] = dir
			node.position = pos
			for r in _racers:
				if r == m["owner"]:
					continue
				if Vector2(pos.x - r.global_position.x, pos.z - r.global_position.z).length() < 2.2:
					if r.apply_hit() and r.is_player:
						_play_sfx("explosion", 0.5)
						_show_banner("TERKENA MISIL!")
					hit_done = true
					break
		if hit_done or float(m["life"]) <= 0.0:
			if is_instance_valid(node):
				if hit_done:
					_vfx_burst(node.position, Color(1.0, 0.75, 0.25, 0.95), Color(0.9, 0.25, 0.1), 26, 0.28, 9.0, 0.55)
				else:
					_vfx_burst(node.position, Color(0.8, 0.8, 0.85, 0.7), Color(0.5, 0.5, 0.55), 10, 0.2, 3.0, 0.4)
				node.queue_free()
		else:
			keep_m.append(m)
	_missiles = keep_m
	if lock_d < INF:
		_lock_timer = 0.3
		_lock_dist = lock_d

	var keep_b: Array = []
	for b in _bombs:
		b["life"] = float(b["life"]) - delta
		b["arm"] = maxf(0.0, float(b["arm"]) - delta)
		var node: Node3D = b["node"]
		var hit_done: bool = false
		if float(b["life"]) > 0.0 and is_instance_valid(node) and float(b["arm"]) <= 0.0:
			var bpos: Vector3 = b["pos"]
			if b.has("mag"):
				# ranjau magnet: tertarik ke pembalap terdekat (selain pemasang)
				var near_r: Node3D = null
				var near_d: float = 11.0
				for r in _racers:
					if r == b["owner"]:
						continue
					var dd: float = Vector2(bpos.x - r.global_position.x, bpos.z - r.global_position.z).length()
					if dd < near_d:
						near_d = dd
						near_r = r
				if near_r != null:
					var to_r: Vector3 = near_r.global_position + Vector3(0, 0.55, 0) - bpos
					to_r.y = 0.0
					if to_r.length_squared() > 0.01:
						bpos += to_r.normalized() * 15.0 * delta
						b["pos"] = bpos
						node.position = bpos
			for r in _racers:
				if Vector2(bpos.x - r.global_position.x, bpos.z - r.global_position.z).length() < 2.1:
					if r.apply_hit() and r.is_player:
						_play_sfx("explosion", 0.5)
						_show_banner("KENA BOM LINTASAN!")
					hit_done = true
					break
		if hit_done or float(b["life"]) <= 0.0:
			if is_instance_valid(node):
				if hit_done:
					_vfx_burst(node.position, Color(1.0, 0.6, 0.2, 0.95), Color(0.3, 0.3, 0.35), 22, 0.26, 8.0, 0.55)
				node.queue_free()
		else:
			keep_b.append(b)
	_bombs = keep_b

	# S9: genangan oli & sumur gravitasi
	var keep_o: Array = []
	for o in _oils:
		o["life"] = float(o["life"]) - delta
		var onode: Node3D = o["node"]
		if float(o["life"]) > 0.0 and is_instance_valid(onode):
			var opos: Vector3 = o["pos"]
			for r in _racers:
				if r == o["owner"]:
					continue
				if Vector2(opos.x - r.global_position.x, opos.z - r.global_position.z).length() < 3.4:
					var was_slip: bool = r.slip_timer > 0.05
					if r.apply_slip(1.8) and r.is_player and not was_slip:
						_play_sfx("switch", 0.2)
						_show_banner("KENA OLI! LICIN!")
			keep_o.append(o)
		elif is_instance_valid(onode):
			onode.queue_free()
	_oils = keep_o
	var keep_w: Array = []
	for w in _wells:
		w["life"] = float(w["life"]) - delta
		var wnode: Node3D = w["node"]
		if float(w["life"]) > 0.0 and is_instance_valid(wnode):
			wnode.rotation.y += delta * 3.0
			var wpos: Vector3 = w["pos"]
			for r in _racers:
				if r == w["owner"]:
					continue
				if Vector2(wpos.x - r.global_position.x, wpos.z - r.global_position.z).length() < 12.0:
					r.speed *= maxf(0.0, 1.0 - 0.8 * delta)
			keep_w.append(w)
		elif is_instance_valid(wnode):
			wnode.queue_free()
	_wells = keep_w

func on_player_drift_boost(tier: int) -> void:
	_play_sfx("switch", 1.2)
	var names: Array = ["", "MINI TURBO!", "SUPER TURBO!!", "ULTRA TURBO CTR!!!"]
	_show_banner(String(names[clampi(tier, 1, 3)]))

func on_player_pad_boost() -> void:
	_play_sfx("build", 0.5)
	_show_banner("BOOST PAD!!")

func on_player_got_item(it: String) -> void:
	_play_sfx("switch", 0.5)
	if _touch_pad != null:
		_show_banner("MENGACAK SENJATA...")   # R3: hasil diumumkan setelah roulette selesai
	else:
		_show_banner("SENJATA: " + String(ITEM_LABELS.get(it, it.to_upper())).replace("\n", " "))

func on_racer_finished(racer: Node3D) -> void:
	if racer.is_player and not _race_over:
		_race_over = true
		var standings: Array = _get_sorted_standings()
		var rank: int = standings.find(_player) + 1
		_play_sfx("victory" if rank <= 3 else "defeat", 1.0)
		_reward_txt = MatchStatsScript.report(self, rank == 1, maxi(0, 4 - rank), {"placement": rank, "racers": standings.size()})
		_show_finish_screen(rank, standings)

func _show_finish_screen(rank: int, standings: Array) -> void:
	if _finish_overlay == null:
		return
	VictoryShowcase.hide_hud_except(_finish_overlay)
	_finish_title.text = "JUARA 1! PODIUM EMAS!" if rank == 1 else ("PODIUM #%d!" % rank if rank <= 3 else "FINIS POSISI #%d" % rank)
	if rank <= 3:
		_finish_overlay.anchor_top = 0.42
		VictoryShowcase.launch(self, Color(0.96, 0.42, 0.14), Color(1.0, 0.84, 0.18), 3)
	var lines: Array = []
	for i in range(standings.size()):
		var r: Node3D = standings[i]
		var tag: String = " ◀ KAMU" if r.is_player else ""
		var t_str: String = "%05.2fs" % r.finish_time if r.finished else "Berjalan..."
		lines.append("#%d  %s%s   (%s)" % [i + 1, r.racer_name, tag, t_str])
	if _reward_txt != "":
		lines.append(_reward_txt)
	_finish_list.text = "\n".join(lines)
	_finish_overlay.visible = true

# ---------------------------------------------------------------- HUD Sentuh: STIR + GAS + REM + DRIFT + SENJATA
func _make_box(bg: Color, radius: int, border: Color = Color(0.05, 0.08, 0.14), bw: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(bw)
	return sb

func _hud_lbl(txt: String, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.12))
	l.add_theme_constant_override("outline_size", 6)
	return l

func _build_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 15
	add_child(_canvas)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	_canvas.add_child(root)

	# HUD atas: speedometer bulat + panel POS/LAP/WAKTU (kaca transparan) + tombol kembali tanpa teks
	_race_hud = RaceHud.new()
	_race_hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_race_hud.offset_top = 0
	_race_hud.offset_bottom = 150
	root.add_child(_race_hud)

	var back_btn := GlassBack.new()
	back_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	back_btn.offset_left = -76
	back_btn.offset_right = -20
	back_btn.offset_top = 18
	back_btn.offset_bottom = 74
	back_btn.pressed.connect(func(): exit_requested.emit())
	root.add_child(back_btn)

	# Radar di bawah tombol kembali (kanan atas)
	_radar = RadarView.new()
	_radar.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_radar.offset_left = -200
	_radar.offset_right = -20
	_radar.offset_top = 86
	_radar.offset_bottom = 266
	root.add_child(_radar)

	_banner_lbl = _hud_lbl("", 24, Color(1.0, 0.86, 0.18))
	_banner_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner_lbl.offset_left = -280
	_banner_lbl.offset_right = 280
	_banner_lbl.offset_top = 158
	_banner_lbl.visible = false
	root.add_child(_banner_lbl)

	_lock_lbl = _hud_lbl("DIKUNCI MISIL!", 30, Color(1.0, 0.25, 0.20))
	_lock_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_lock_lbl.offset_left = -280
	_lock_lbl.offset_right = 280
	_lock_lbl.offset_top = 108
	_lock_lbl.visible = false
	_lock_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_lock_lbl)

	_cd_lbl = _hud_lbl("3", 96, Color(1.0, 0.82, 0.14))
	_cd_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_cd_lbl.offset_left = -160
	_cd_lbl.offset_right = 160
	_cd_lbl.offset_top = -70
	_cd_lbl.offset_bottom = 70
	root.add_child(_cd_lbl)

	# Kiri Bawah: Pad Joystick seragam (sama seperti mode lain) + Kanan Bawah: Tombol Bulat Multi-Touch
	_touch_pad = UnifiedTouchPad.new()
	root.add_child(_touch_pad)
	_touch_pad.setup_buttons([
		{"id": "gas",   "icon": "gas",   "label": "", "col": Color(0.14, 0.82, 0.44), "r": 78.0, "off": Vector2(-120.0, -130.0)},
		{"id": "brake", "icon": "brake", "label": "", "col": Color(0.92, 0.24, 0.24), "r": 62.0, "off": Vector2(-290.0, -110.0)},
		{"id": "drift", "icon": "skid",  "label": "", "col": Color(0.22, 0.62, 1.0),  "r": 66.0, "off": Vector2(-110.0, -290.0)},
		{"id": "nos",   "icon": "dash",  "label": "", "col": Color(1.0, 0.78, 0.12),  "r": 60.0, "off": Vector2(-460.0, -195.0)},
		{"id": "item",  "icon": "empty", "label": "", "col": ITEM_COLORS[""],         "r": 68.0, "off": Vector2(-285.0, -265.0)},
	], true)
	_touch_pad.button_pressed.connect(func(btn_id: String):
		if btn_id == "item":
			use_racer_item(_player)
	)

	# Overlay Podium Finis
	_finish_overlay = CenterContainer.new()
	_finish_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_finish_overlay.visible = false
	root.add_child(_finish_overlay)

	var fpanel := PanelContainer.new()
	fpanel.custom_minimum_size = Vector2(520, 0)
	fpanel.add_theme_stylebox_override("panel", _make_box(Color(0.08, 0.13, 0.25, 0.96), 26, Color(1.0, 0.80, 0.14), 5))
	_finish_overlay.add_child(fpanel)
	var fm := MarginContainer.new()
	fm.add_theme_constant_override("margin_left", 22)
	fm.add_theme_constant_override("margin_right", 22)
	fm.add_theme_constant_override("margin_top", 14)
	fm.add_theme_constant_override("margin_bottom", 14)
	fpanel.add_child(fm)
	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 8)
	fm.add_child(fv)
	_finish_title = _hud_lbl("JUARA 1!", 28, Color(1.0, 0.82, 0.16))
	fv.add_child(_finish_title)
	_finish_list = _hud_lbl("", 15, Color(0.95, 0.97, 1.0))
	fv.add_child(_finish_list)

	var fbtns := HBoxContainer.new()
	fbtns.alignment = BoxContainer.ALIGNMENT_CENTER
	fbtns.add_theme_constant_override("separation", 12)
	fv.add_child(fbtns)
	var again_btn := Button.new()
	again_btn.text = "BALAP LAGI ▶"
	again_btn.focus_mode = Control.FOCUS_NONE
	again_btn.custom_minimum_size = Vector2(190, 46)
	again_btn.add_theme_font_size_override("font_size", 18)
	again_btn.add_theme_stylebox_override("normal", _make_box(Color(0.14, 0.82, 0.44), 18))
	again_btn.pressed.connect(func(): restart_requested.emit())
	fbtns.add_child(again_btn)

	var lobby_btn := Button.new()
	lobby_btn.text = "KEMBALI KE LOBI"
	lobby_btn.focus_mode = Control.FOCUS_NONE
	lobby_btn.custom_minimum_size = Vector2(190, 46)
	lobby_btn.add_theme_font_size_override("font_size", 17)
	lobby_btn.add_theme_stylebox_override("normal", _make_box(Color(0.26, 0.34, 0.48), 20))
	lobby_btn.pressed.connect(func(): exit_requested.emit())
	fbtns.add_child(lobby_btn)
