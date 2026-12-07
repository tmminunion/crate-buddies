extends Node3D
# LudoMode.gd — Gameplay Ludo 3D modular berbasis JSON (papan bawaan & DLC).
# Mendukung 2P (1v1 diagonal) atau 4P (1 manusia vs 3 AI), dadu 3D animasi lempar,
# pion Cup Tip 3D, tap 3D raycast + tombol cepat pion, minimap 2D live, & RankingClient.

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const PlayerProfile = preload("res://scripts/PlayerProfile.gd")
const LudoCatalog = preload("res://modes/ludo/LudoCatalog.gd")
const LudoBoardBuilder = preload("res://modes/ludo/LudoBoardBuilder.gd")
const LudoSyncScript = preload("res://modes/ludo/LudoSync.gd")
const AvatarCatalog = preload("res://scripts/AvatarCatalog.gd")

signal exit_requested
signal restart_requested

const NEON: Color = Color(0.18, 0.88, 1.0)
const GOLD: Color = Color(1.0, 0.82, 0.20)
const TEAM_LABELS: Array = ["Merah", "Biru", "Hijau", "Kuning"]
const AI_NAMES: Array = ["Neng", "TeminUnity", "Kumis", "BaimBot"]
const AI_AVATARS: Array = ["av_07", "av_12", "av_18", "av_23"]

# Pemetaan index warna TeamColors (0=Biru, 1=Merah, 2=Kuning, 3=Hijau) -> slot papan Ludo (0=Merah, 1=Biru, 2=Hijau, 3=Kuning)
const TEAM_COLOR_TO_LUDO: Array = [1, 0, 3, 2]

var _board_id: String = "sky_island"
var _dice_id: String = "classic"
var _flag_id: String = "classic"
var _board_def: Dictionary = {}
var _difficulty: String = "normal"
var _player_count: int = 4
var _pawns_per_player: int = 4
var _human_team: int = 0
var _active_teams: Array = [0, 1, 2, 3]

var _tile_h: float = 0.22
var _team_colors: Array = []
var _safe_stars: Array = []
var _bonus_on_six: bool = true
var _bonus_on_capture: bool = true
var _sfx_owner: Node = null
var _sync = LudoSyncScript.new()   # LM3-LM7: modul sinkronisasi Mabar (pasif 100% saat offline)

var _cam: Camera3D = null
var _cam_top_mode: bool = false
var _cam_orbit_yaw: float = 0.0
var _cam_drag_active: bool = false
var _cam_drag_touch_id: int = -1
var _cam_drag_last_pos: Vector2 = Vector2.ZERO
var _ludo_env: Environment = null
var _backdrop_quad: MeshInstance3D = null
var _backdrop_mode: String = "quad"
var _http_bg: HTTPRequest = null
var _saved_parent_env: Environment = null
var _parent_world_env: WorldEnvironment = null
var _hidden_parent_lights: Array = []
var _crown_node: Node3D = null
var _blackhole: Dictionary = {}
var _yard_flags: Array = []
var _yard_neons: Dictionary = {}
const ROLL_TURN_TIMEOUT: float = 10.0
const PICK_TURN_TIMEOUT: float = 20.0   # batas waktu memilih pion setelah dadu keluar
var _pick_countdown: float = 0.0
var _pick_countdown_active: bool = false
var _roll_countdown: float = 0.0
var _roll_countdown_active: bool = false
var _cam_fill_light: DirectionalLight3D = null
var _track_tiles: Dictionary = {}
var _home_tiles: Dictionary = {}
var _steam_puffs: Array = []
var _yard_elev: float = 0.42
var _home_step_rise: float = 0.05
var _crown_base_y: float = 0.92
var _center_style: String = "blackhole"
var _lounge_enabled: bool = true
var _dice_node: Node3D = null

# Data pemain & pion: _pawns[team][pawn_idx] = {steps: int (-1=yard, 0..50=track, 51..55=home, 56=done), node: Node3D, ring: MeshInstance3D, body: StaticBody3D}
var _players: Dictionary = {} # team_idx -> {name, is_ai, stars, finished, captures}
var _pawns: Dictionary = {}   # team_idx -> Array of Dictionary

var _turn_ptr: int = 0
var _phase: String = "wait_roll" # wait_roll | rolling | choose_pawn | moving | game_over
var _dice_val: int = 1
var _consec_six: int = 0
var _movable_pawns: Array = []
var _match_start_ms: int = 0
var _winner_team: int = -1
var _recorded: bool = false
var _finish_order: Array = []          # urutan tim yang semua pionnya sudah finis (juara 1, 2, 3, ...)
var _human_done_prompted: bool = false # pemain manusia sudah finis & ditawari nonton / main lagi / lobi
var _finish_prompt: Control = null
var _match_ai_teams: Dictionary = {}   # team_idx -> Dictionary akun AI ranked dari RankingClient
var _last_match_reward: Dictionary = {}

# HUD refs
var _hud_layer: CanvasLayer = null
var _player_cards: Dictionary = {} # team_idx -> {panel, stars_l, avatar, dice, last_val}
var _res_star_lbl: Label = null
var _res_coin_lbl: Label = null
var _roll_btn: GlassCircleBtn = null
var _dice_val_lbl: Label = null
var _chat_lbl: Label = null
var _pawn_bar: GridContainer = null
var _minimap: Control = null
var _victory_panel: Control = null

var _anim_t: float = 0.0
var _dice_state: String = "hover" # hover | lifting | falling | settling | landed
var _dice_lift_tween: Tween = null
var _dice_vel: Vector3 = Vector3.ZERO
var _dice_ang_vel: Vector3 = Vector3.ZERO
var _dice_bounces: int = 0
var _dice_settle_t: float = 0.0
var _dice_start_rot: Quaternion = Quaternion.IDENTITY
var _dice_target_rot: Quaternion = Quaternion.IDENTITY
var _dice_hover_pos: Vector3 = Vector3(0.0, 5.2, -2.6)
var _dice_floor_y: float = 1.04
var _dice_ready_ring: MeshInstance3D = null
var _dice_impact_ring: MeshInstance3D = null
var _dice_impact_t: float = 0.0

class LudoMinimap extends Control:
	var mode_ref = null

	func _init(m_ref) -> void:
		mode_ref = m_ref
		custom_minimum_size = Vector2(118, 118)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		draw_rect(Rect2(0, 0, w, h), Color(0.03, 0.09, 0.22, 0.90), true)
		if mode_ref == null:
			return
		var cols: Array = mode_ref._team_colors
		if cols.size() < 4:
			return
		var pad: float = 6.0
		var span: float = minf(w, h) - pad * 2.0
		var cell: float = span / 15.0
		var o := Vector2(pad + (w - pad * 2.0 - span) * 0.5, pad + (h - pad * 2.0 - span) * 0.5)
		# Jalur putih bentuk salib (gaya papan referensi)
		for gy in range(15):
			for gx in range(15):
				var on_arm: bool = (gx >= 6 and gx <= 8) or (gy >= 6 and gy <= 8)
				var in_mid: bool = (gx >= 6 and gx <= 8) and (gy >= 6 and gy <= 8)
				if on_arm and not in_mid:
					draw_rect(Rect2(o.x + gx * cell + 0.5, o.y + gy * cell + 0.5, cell - 1.0, cell - 1.0), Color(0.92, 0.96, 1.0, 0.92), true)
		# Jalur pulang berwarna tim
		for k in range(1, 6):
			var lanes: Array = [Vector2(k, 7), Vector2(7, k), Vector2(14 - k, 7), Vector2(7, 14 - k)]
			for ti in range(4):
				var lc: Vector2 = lanes[ti]
				draw_rect(Rect2(o.x + lc.x * cell + 0.5, o.y + lc.y * cell + 0.5, cell - 1.0, cell - 1.0), cols[ti], true)
		# 4 sudut markas (bingkai warna tim + isi terang)
		var yards: Array = [Vector2(0, 0), Vector2(9, 0), Vector2(9, 9), Vector2(0, 9)]
		for ti in range(4):
			var y0: Vector2 = yards[ti]
			var tc: Color = cols[ti]
			draw_rect(Rect2(o.x + y0.x * cell + 0.5, o.y + y0.y * cell + 0.5, cell * 6.0 - 1.0, cell * 6.0 - 1.0), tc, true)
			draw_rect(Rect2(o.x + (y0.x + 1.0) * cell, o.y + (y0.y + 1.0) * cell, cell * 4.0, cell * 4.0), tc.lightened(0.55), true)
		# Tengah: 4 segitiga warna tim menuju finish
		var c0 := Vector2(o.x + 6.0 * cell, o.y + 6.0 * cell)
		var c1 := Vector2(o.x + 9.0 * cell, o.y + 6.0 * cell)
		var c2 := Vector2(o.x + 9.0 * cell, o.y + 9.0 * cell)
		var c3 := Vector2(o.x + 6.0 * cell, o.y + 9.0 * cell)
		var cm := Vector2(o.x + 7.5 * cell, o.y + 7.5 * cell)
		draw_colored_polygon(PackedVector2Array([c0, cm, c3]), cols[0])
		draw_colored_polygon(PackedVector2Array([c0, c1, cm]), cols[1])
		draw_colored_polygon(PackedVector2Array([c1, c2, cm]), cols[2])
		draw_colored_polygon(PackedVector2Array([c3, cm, c2]), cols[3])
		draw_circle(cm, cell * 0.55, Color(1.0, 0.82, 0.20))
		# Pion live (x memakai offset kiri papan, y memakai offset atas papan)
		pad = o.x
		# Pion
		for ti in mode_ref._active_teams:
			var plist: Array = mode_ref._pawns.get(ti, [])
			var tc: Color = cols[ti]
			for pw in plist:
				var pos3: Vector3 = (pw["node"] as Node3D).position
				var gx: float = (pos3.x / LudoBoardBuilder.TILE_STEP) + LudoBoardBuilder.BOARD_ORIGIN_OFFSET
				var gz: float = (pos3.z / LudoBoardBuilder.TILE_STEP) + LudoBoardBuilder.BOARD_ORIGIN_OFFSET
				var pt := Vector2(pad + clampf(gx + 0.5, 0.5, 14.5) * cell, o.y + clampf(gz + 0.5, 0.5, 14.5) * cell)
				draw_circle(pt, 4.6, Color(0.05, 0.08, 0.16, 0.85))
				draw_circle(pt, 3.6, Color(1, 1, 1, 0.98))
				draw_circle(pt, 2.6, tc)


# Tombol kaca bulat 3D transparan seragam gaya Cup Racing (UnifiedTouchPad / GlassBack)
class GlassCircleBtn extends Control:
	signal pressed
	var accent: Color = Color(0.18, 0.88, 1.0)
	var icon_kind: String = "dice" # "back" | "camera" | "dice" | "number"
	var label_text: String = ""
	var sub_text: String = ""
	var disabled: bool = false
	var pulse_glow: bool = false
	var timer_ratio: float = -1.0
	var timer_sec: int = 0
	var _down: bool = false
	var _t: float = 0.0

	func _init(sz: float, col: Color, kind: String, txt: String = "", sub: String = "") -> void:
		custom_minimum_size = Vector2(sz, sz)
		accent = col
		icon_kind = kind
		label_text = txt
		sub_text = sub
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func set_accent(col: Color) -> void:
		accent = col
		queue_redraw()

	func _process(delta: float) -> void:
		if pulse_glow and not disabled:
			_t += delta
			queue_redraw()

	func _gui_input(ev: InputEvent) -> void:
		if disabled:
			return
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
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.44
		var off: float = 4.0 if _down else 0.0
		var fc: Vector2 = c + Vector2(0.0, off)
		var base_c := Color(accent.r, accent.g, accent.b, 1.0)
		var a_mul: float = 0.48 if disabled else 1.0

		# Halo & cincin berputar saat tombol siap ditekan (seperti tombol aktif Racing)
		if pulse_glow and not disabled:
			var pulse: float = 0.5 + 0.5 * sin(_t * 5.6)
			draw_circle(c, r + 9.0 + 4.5 * pulse, Color(base_c.r, base_c.g, base_c.b, 0.10 + 0.14 * pulse))
			draw_arc(c, r + 5.5, _t * 2.2, _t * 2.2 + TAU * 0.68, 36, base_c.lightened(0.45), 3.6, true)
			draw_arc(c, r + 5.5, _t * 2.2 + TAU * 0.78, _t * 2.2 + TAU * 0.92, 14, base_c.lightened(0.45), 3.6, true)

		# Bayangan jatuh & sisi ketebalan extrude 3D
		draw_circle(c + Vector2(0.0, 9.0), r * 0.96, Color(0.0, 0.0, 0.0, 0.20 * a_mul))
		var rim_y: float = 2.0 if _down else 5.0
		draw_circle(c + Vector2(0.0, rim_y), r, Color(base_c.r * 0.30, base_c.g * 0.34, base_c.b * 0.40, 0.58 * a_mul))

		# Permukaan kaca bulat transparan + kubah gradasi lembut
		var face_a: float = (0.56 if _down else 0.34) * a_mul
		draw_circle(fc, r, Color(base_c.r, base_c.g, base_c.b, face_a))
		for k in range(1, 5):
			var kr: float = r * (1.0 - float(k) * 0.16)
			draw_circle(fc + Vector2(0.0, -float(k) * 1.2), kr, Color(1.0, 1.0, 1.0, (0.036 + float(k) * 0.008) * a_mul))

		# Bevel 3D (terang di atas, gelap di bawah) + bingkai luar + kilau kaca
		draw_arc(fc, r - 1.5, deg_to_rad(190.0), deg_to_rad(350.0), 24, Color(1.0, 1.0, 1.0, 0.80 * a_mul), 3.0, true)
		draw_arc(fc, r - 1.5, deg_to_rad(10.0), deg_to_rad(170.0), 24, Color(0.0, 0.0, 0.0, 0.32 * a_mul), 3.0, true)
		var ring_c: Color = base_c.lightened(0.45)
		draw_arc(fc, r, 0.0, TAU, 36, Color(ring_c.r, ring_c.g, ring_c.b, 0.72 * a_mul), 2.0, true)
		draw_arc(fc, r * 0.72, deg_to_rad(205.0), deg_to_rad(320.0), 16, Color(1.0, 1.0, 1.0, 0.48 * a_mul), maxf(2.0, r * 0.09), true)

		var fg := Color(1.0, 1.0, 1.0, 0.97 * a_mul)
		var sh := Color(0.0, 0.0, 0.0, 0.36 * a_mul)
		if icon_kind == "back":
			draw_polyline(PackedVector2Array([fc + Vector2(5, -11), fc + Vector2(-7, 0), fc + Vector2(5, 11)]), sh, 4.2, true)
			draw_polyline(PackedVector2Array([fc + Vector2(5, -12), fc + Vector2(-7, -1), fc + Vector2(5, 10)]), fg, 3.8, true)
		elif icon_kind == "camera":
			var bw: float = r * 0.96
			var bh: float = r * 0.64
			draw_rect(Rect2(fc - Vector2(bw * 0.5, bh * 0.5 - 2.0), Vector2(bw, bh)), fg, false, 2.8)
			draw_rect(Rect2(fc + Vector2(-bw * 0.22, -bh * 0.5 - 3.5), Vector2(bw * 0.44, 5.5)), fg, true)
			draw_arc(fc + Vector2(0.0, 2.0), r * 0.20, 0.0, TAU, 18, fg, 2.6, true)
		elif icon_kind == "dice":
			var ds: float = r * 0.66
			var dc: Vector2 = fc + Vector2(0.0, -r * 0.14)
			draw_rect(Rect2(dc - Vector2(ds * 0.5, ds * 0.5), Vector2(ds, ds)), Color(1.0, 1.0, 1.0, 0.18 * a_mul), true)
			draw_rect(Rect2(dc - Vector2(ds * 0.5, ds * 0.5), Vector2(ds, ds)), fg, false, 3.0)
			var pd: float = ds * 0.26
			for p_off in [Vector2(-pd, -pd), Vector2(pd, -pd), Vector2(0, 0), Vector2(-pd, pd), Vector2(pd, pd)]:
				draw_circle(dc + p_off, maxf(2.4, ds * 0.095), fg)
			var font: Font = get_theme_font("font")
			var l_sz: int = int(maxf(12.0, r * 0.28))
			var ly: float = fc.y + r * 0.58
			var roll_txt: String = ("ROLL %ds" % timer_sec) if (timer_ratio >= 0.0 and not disabled) else "ROLL"
			var roll_fg: Color = Color(1.0, 0.42, 0.36, a_mul) if (timer_ratio >= 0.0 and not disabled and timer_sec <= 3) else fg
			draw_string(font, Vector2(0.0, ly + 1.5), roll_txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, l_sz, sh)
			draw_string(font, Vector2(0.0, ly), roll_txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, l_sz, roll_fg)
			if timer_ratio >= 0.0 and not disabled:
				var t_col: Color = Color(1.0, 0.34, 0.30, 0.96) if timer_sec <= 3 else Color(0.22, 0.96, 1.0, 0.95)
				draw_arc(fc, r + 9.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(timer_ratio, 0.0, 1.0), 40, t_col, 4.5, true)
		elif icon_kind == "number":
			var font: Font = get_theme_font("font")
			var fsz: int = int(maxf(20.0, r * 0.88))
			var ty: float = fc.y + float(fsz) * 0.34 - (4.0 if sub_text != "" else 0.0)
			draw_string(font, Vector2(0.0, ty + 2.0), label_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, fsz, sh)
			draw_string(font, Vector2(0.0, ty), label_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, fsz, fg)
			if sub_text != "":
				var s_sz: int = 12
				draw_string(font, Vector2(0.0, fc.y + r * 0.64), sub_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, s_sz, Color(1.0, 0.92, 0.45, a_mul))

class LudoDraw:
	static func star_points(cc: Vector2, rr: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in range(10):
			var a: float = -PI * 0.5 + TAU * float(i) / 10.0
			var rad: float = rr if i % 2 == 0 else rr * 0.46
			pts.append(cc + Vector2(cos(a), sin(a)) * rad)
		return pts

	static func closed(pts: PackedVector2Array) -> PackedVector2Array:
		var out := PackedVector2Array(pts)
		if out.size() > 0:
			out.append(out[0])
		return out


# Avatar bulat bertekstur + cincin warna tim + lencana mahkota (pemain) / bintang (AI) — gaya kartu referensi
class LudoAvatarBadge extends Control:
	var tex: Texture2D = null
	var ring: Color = Color(1, 1, 1)
	var badge_kind: String = "star"
	var active: bool = false
	var _t: float = 0.0

	func _init(t: Texture2D, col: Color, kind: String, sz: float = 54.0) -> void:
		tex = t
		ring = col
		badge_kind = kind
		custom_minimum_size = Vector2(sz, sz)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_active(on: bool) -> void:
		if active != on:
			active = on
			queue_redraw()

	func _process(delta: float) -> void:
		if active:
			_t += delta
			queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.5 - 4.0
		if active:
			var p: float = 0.5 + 0.5 * sin(_t * 5.0)
			draw_circle(c, r + 3.0 + 2.5 * p, Color(ring.r, ring.g, ring.b, 0.28 + 0.26 * p))
		draw_circle(c + Vector2(0, 2.5), r + 1.0, Color(0, 0, 0, 0.35))
		draw_circle(c, r, ring.lightened(0.12))
		var ir: float = r - 3.5
		draw_circle(c, ir, Color(0.86, 0.93, 1.0))
		if tex != null:
			var pts := PackedVector2Array()
			var uvs := PackedVector2Array()
			for i in range(36):
				var a: float = TAU * float(i) / 36.0
				var d := Vector2(cos(a), sin(a))
				pts.append(c + d * ir)
				uvs.append(Vector2(0.5, 0.5) + d * 0.5)
			draw_polygon(pts, PackedColorArray([Color(1, 1, 1)]), uvs, tex)
		draw_arc(c, ir, 0.0, TAU, 40, Color(1, 1, 1, 0.85), 1.6, true)
		draw_arc(c, r, deg_to_rad(200.0), deg_to_rad(340.0), 20, Color(1, 1, 1, 0.55), 1.8, true)
		var bc: Vector2 = c + Vector2(-r * 0.80, -r * 0.80)
		if badge_kind == "crown":
			var w: float = r * 0.70
			var h: float = r * 0.48
			var by: float = bc.y + h * 0.5
			var poly := PackedVector2Array([
				Vector2(bc.x - w * 0.5, by), Vector2(bc.x - w * 0.5, bc.y - h * 0.38),
				Vector2(bc.x - w * 0.22, bc.y + h * 0.02), Vector2(bc.x, bc.y - h * 0.58),
				Vector2(bc.x + w * 0.22, bc.y + h * 0.02), Vector2(bc.x + w * 0.5, bc.y - h * 0.38),
				Vector2(bc.x + w * 0.5, by)])
			draw_colored_polygon(poly, Color(1.0, 0.80, 0.16))
			draw_polyline(LudoDraw.closed(poly), Color(0.52, 0.30, 0.02), 1.4, true)
		else:
			var sp: PackedVector2Array = LudoDraw.star_points(bc, r * 0.34)
			draw_colored_polygon(sp, ring.lightened(0.30))
			draw_polyline(LudoDraw.closed(sp), Color(0, 0, 0, 0.45), 1.2, true)


# Ikon dadu 3D mini berwarna tim di kartu pemain (beranimasi saat giliran / melempar)
class LudoDiceIcon extends Control:
	var col: Color = Color(1, 1, 1)
	var value: int = 5
	var active: bool = false
	var rolling: bool = false
	var finish_rank: int = 0   # >0 bila tim sudah finis semua pion: tampilkan lencana angka juara (1, 2, 3, 4)
	var _t: float = 0.0
	var _sb_face: StyleBoxFlat = null
	var _sb_side: StyleBoxFlat = null

	func _init(c: Color, sz: float = 36.0) -> void:
		col = c
		custom_minimum_size = Vector2(sz, sz)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sb_face = StyleBoxFlat.new()
		_sb_face.bg_color = c
		_sb_face.set_corner_radius_all(7)
		_sb_face.border_color = c.lightened(0.45)
		_sb_face.border_width_top = 2
		_sb_face.border_width_left = 1
		_sb_side = StyleBoxFlat.new()
		_sb_side.bg_color = c.darkened(0.45)
		_sb_side.set_corner_radius_all(7)

	func set_state(v: int, is_active: bool, is_rolling: bool, rank: int = 0) -> void:
		finish_rank = maxi(0, rank)
		if finish_rank > 0:
			active = false
			rolling = false
		else:
			if not is_rolling:
				value = clampi(v, 1, 6)
			active = is_active
			rolling = is_rolling
		queue_redraw()

	func _process(delta: float) -> void:
		if finish_rank > 0:
			return
		if rolling or active:
			_t += delta
			if rolling:
				value = 1 + (int(_t * 14.0) % 6)
			queue_redraw()

	func _draw() -> void:
		var s: float = minf(size.x, size.y) - 6.0
		if finish_rank > 0:
			var c: Vector2 = size * 0.5
			var r: float = s * 0.54
			var bg_c: Color = Color(0.98, 0.78, 0.14) if finish_rank == 1 else (
				Color(0.78, 0.86, 0.96) if finish_rank == 2 else (
					Color(0.84, 0.52, 0.22) if finish_rank == 3 else Color(0.42, 0.50, 0.64)
				)
			)
			if finish_rank == 1:
				draw_circle(c, r + 4.5, Color(1.0, 0.84, 0.18, 0.28))
			draw_circle(c + Vector2(0.0, 2.2), r, bg_c.darkened(0.55))
			draw_circle(c, r, bg_c)
			draw_arc(c, r - 1.0, 0.0, TAU, 28, bg_c.lightened(0.45), 2.0, true)
			draw_circle(c, r * 0.76, bg_c.darkened(0.18))
			var font: Font = ThemeDB.fallback_font
			if font != null:
				var txt: String = str(finish_rank)
				var fsz: int = 20
				var ts: Vector2 = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsz)
				var pos := Vector2(c.x - ts.x * 0.5, c.y + font.get_ascent(fsz) * 0.38)
				draw_string_outline(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, 4, Color(0.06, 0.04, 0.02, 0.92))
				draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color(1.0, 1.0, 1.0, 1.0))
			return
		var off := Vector2.ZERO
		var ang: float = 0.0
		if rolling:
			ang = sin(_t * 18.0) * 0.30
		elif active:
			off.y = -3.0 * absf(sin(_t * 4.0))
		draw_set_transform(size * 0.5 + off, ang, Vector2.ONE)
		var rect := Rect2(Vector2(-s * 0.5, -s * 0.5), Vector2(s, s))
		if active:
			draw_circle(Vector2.ZERO, s * 0.78, Color(col.r, col.g, col.b, 0.22))
		_sb_side.draw(get_canvas_item(), Rect2(rect.position + Vector2(0, 3.5), rect.size))
		_sb_face.draw(get_canvas_item(), rect)
		var pd: float = s * 0.26
		var pr: float = maxf(2.0, s * 0.085)
		var layout: Array = []
		match value:
			1: layout = [Vector2.ZERO]
			2: layout = [Vector2(-pd, -pd), Vector2(pd, pd)]
			3: layout = [Vector2(-pd, -pd), Vector2.ZERO, Vector2(pd, pd)]
			4: layout = [Vector2(-pd, -pd), Vector2(pd, -pd), Vector2(-pd, pd), Vector2(pd, pd)]
			5: layout = [Vector2(-pd, -pd), Vector2(pd, -pd), Vector2.ZERO, Vector2(-pd, pd), Vector2(pd, pd)]
			_: layout = [Vector2(-pd, -pd), Vector2(pd, -pd), Vector2(-pd, 0), Vector2(pd, 0), Vector2(-pd, pd), Vector2(pd, pd)]
		for p_off in layout:
			draw_circle(p_off + Vector2(0, 0.8), pr, Color(0, 0, 0, 0.25))
			draw_circle(p_off, pr, Color(1, 1, 1, 0.98))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# Ikon kecil HUD: "star" (bintang emas), "coin" (koin VP), "chat" (gelembung chat biru)
class LudoHudIcon extends Control:
	var kind: String = "star"

	func _init(k: String, sz: float = 26.0) -> void:
		kind = k
		custom_minimum_size = Vector2(sz, sz)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.5 - 1.5
		if kind == "star":
			var sp: PackedVector2Array = LudoDraw.star_points(c + Vector2(0, 1.5), r)
			draw_colored_polygon(sp, Color(0.62, 0.36, 0.02))
			sp = LudoDraw.star_points(c, r)
			draw_colored_polygon(sp, Color(1.0, 0.80, 0.16))
			draw_colored_polygon(LudoDraw.star_points(c + Vector2(-r * 0.12, -r * 0.14), r * 0.45), Color(1.0, 0.93, 0.55))
		elif kind == "coin":
			draw_circle(c + Vector2(0, 1.5), r, Color(0.62, 0.36, 0.02))
			draw_circle(c, r, Color(1.0, 0.76, 0.12))
			draw_arc(c, r * 0.70, 0.0, TAU, 28, Color(0.80, 0.50, 0.04), 2.0, true)
			draw_colored_polygon(LudoDraw.star_points(c, r * 0.42), Color(1.0, 0.92, 0.50))
			draw_arc(c, r - 1.0, deg_to_rad(200.0), deg_to_rad(300.0), 12, Color(1, 1, 1, 0.70), 1.6, true)
		else:
			draw_circle(c + Vector2(0, 2.0), r, Color(0.02, 0.10, 0.30, 0.6))
			draw_circle(c, r, Color(0.16, 0.52, 1.0))
			draw_arc(c, r - 1.0, 0.0, TAU, 32, Color(0.62, 0.86, 1.0), 2.0, true)
			var bw: float = r * 1.05
			var bh: float = r * 0.70
			var br := Rect2(c - Vector2(bw * 0.5, bh * 0.62), Vector2(bw, bh))
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(1, 1, 1)
			sb.set_corner_radius_all(int(bh * 0.40))
			sb.draw(get_canvas_item(), br)
			draw_colored_polygon(PackedVector2Array([
				Vector2(br.position.x + bw * 0.22, br.end.y - 1.0),
				Vector2(br.position.x + bw * 0.46, br.end.y - 1.0),
				Vector2(br.position.x + bw * 0.16, br.end.y + bh * 0.34)]), Color(1, 1, 1))
			for k in range(3):
				draw_circle(Vector2(br.position.x + bw * (0.28 + 0.22 * float(k)), br.get_center().y), maxf(1.6, r * 0.09), Color(0.16, 0.52, 1.0))


func start_mode(cfg: Dictionary) -> void:
	_sfx_owner = cfg.get("sfx_owner", null) as Node
	var opts: Dictionary = cfg.get("options", {}) as Dictionary
	_difficulty = String(cfg.get("difficulty", "normal"))
	_player_count = clampi(int(opts.get("player_count", 4)), 2, 4)
	_pawns_per_player = clampi(int(opts.get("pawns_per_player", 4)), 2, 4)
	_board_id = String(opts.get("board_id", String(opts.get("board_theme", LudoCatalog.DEFAULT_BOARD_ID))))
	_dice_id = String(opts.get("dice_id", LudoCatalog.DEFAULT_DICE_ID))
	_flag_id = String(opts.get("flag_id", LudoCatalog.DEFAULT_FLAG_ID))
	if _board_id == "sky":
		_board_id = "sky_island"
	elif _board_id == "copper":
		_board_id = "copper_lab"
	elif _board_id == "royal":
		_board_id = "royal_gold"
	elif _board_id == "neon" or _board_id == "nexus":
		_board_id = "neon_nexus"

	var pc_idx: int = clampi(int(cfg.get("player_color", 0)), 0, 3)
	var mabar_cfg: Dictionary = opts.get("mabar", {}) as Dictionary
	var mabar_node: Node = get_node_or_null("/root/MabarNet")
	if _sync.setup(mabar_cfg, TEAM_COLOR_TO_LUDO, mabar_node):
		if not _sync.peer_left_team.is_connected(_on_sync_peer_left):
			_sync.peer_left_team.connect(_on_sync_peer_left)
		if not _sync.connection_lost.is_connected(_on_sync_connection_lost):
			_sync.connection_lost.connect(_on_sync_connection_lost)
		_human_team = _sync.my_team()
		_active_teams = _sync.canonical_active_teams(_player_count)
	else:
		_human_team = int(TEAM_COLOR_TO_LUDO[pc_idx])
		if _player_count == 2:
			_active_teams = [_human_team, (_human_team + 2) % 4]
		else:
			_active_teams = [_human_team, (_human_team + 1) % 4, (_human_team + 2) % 4, (_human_team + 3) % 4]

	_board_def = LudoCatalog.load_board(_board_id)
	var rules: Dictionary = _board_def.get("rules", {}) as Dictionary
	_bonus_on_six = bool(rules.get("bonus_on_six", true))
	_bonus_on_capture = bool(rules.get("bonus_on_capture", true))

	# Bendera kustom di markas pemain memakai pilihan DLC/Battle Pass, sedangkan markas lawan memakai bendera klasik
	var team_flag_defs: Dictionary = {}
	var default_flag_def: Dictionary = LudoCatalog.load_flag_def(LudoCatalog.DEFAULT_FLAG_ID)
	for ti_f in range(4):
		team_flag_defs[ti_f] = LudoCatalog.load_flag_def(_flag_id) if ti_f == _human_team else default_flag_def
	var built: Dictionary = LudoBoardBuilder.build_scene(self, _board_def, team_flag_defs)
	_ludo_env = built.get("environment", null) as Environment
	_apply_exclusive_environment(_ludo_env)
	_crown_node = built.get("crown", null) as Node3D
	_blackhole = built.get("blackhole", {}) as Dictionary
	_yard_flags = built.get("yard_flags", []) as Array
	_yard_neons = built.get("yard_neons", {}) as Dictionary
	_cam_fill_light = built.get("cam_fill_light", null) as DirectionalLight3D
	_track_tiles = built.get("track_tiles", {}) as Dictionary
	_home_tiles = built.get("home_tiles", {}) as Dictionary
	_steam_puffs = built.get("steam_puffs", []) as Array
	_tile_h = float(built.get("tile_height", 0.24))
	_yard_elev = float(built.get("yard_elevation", 0.42))
	_home_step_rise = float(built.get("home_step_rise", 0.05))
	_center_style = String(built.get("center_style", "blackhole"))
	_lounge_enabled = bool(built.get("lounge_enabled", true))
	_crown_base_y = _crown_node.position.y if _crown_node != null else (_tile_h + 0.68)
	_team_colors = built.get("team_colors", []) as Array
	_safe_stars = built.get("safe_stars", [0, 8, 13, 21, 26, 34, 39, 47]) as Array

	_setup_camera()
	_setup_dice()
	_setup_players_and_pawns()
	_build_hud()

	_match_start_ms = Time.get_ticks_msec()
	_turn_ptr = 0
	_phase = "wait_roll"
	_set_chat("%s: Ayo main Ludo 3D di %s!" % [PlayerProfile.player_name(), String(_board_def.get("title", _board_id))])
	_refresh_hud()

	var analytics_node: Node = get_node_or_null("/root/Analytics")
	if analytics_node != null:
		analytics_node.call("log_event", "ludo_match_start", {
			"board_id": _board_id,
			"difficulty": _difficulty,
			"player_count": _player_count,
			"is_mabar": _sync.is_online(),
		})

	_begin_turn()

func _apply_exclusive_environment(ludo_env: Environment) -> void:
	var par: Node = get_parent()
	_hidden_parent_lights.clear()
	if par != null:
		for ch in par.get_children():
			if ch == self:
				continue
			if ch is DirectionalLight3D and (ch as DirectionalLight3D).visible:
				(ch as DirectionalLight3D).visible = false
				_hidden_parent_lights.append(ch)
			elif ch is WorldEnvironment and _parent_world_env == null:
				_parent_world_env = ch as WorldEnvironment
				_saved_parent_env = _parent_world_env.environment
				if ludo_env != null:
					_parent_world_env.environment = ludo_env
	if _parent_world_env == null and ludo_env != null:
		var own_we := WorldEnvironment.new()
		own_we.environment = ludo_env
		add_child(own_we)

func _exit_tree() -> void:
	if _sync != null:
		_sync.teardown()
	for lt in _hidden_parent_lights:
		if is_instance_valid(lt):
			(lt as DirectionalLight3D).visible = true
	_hidden_parent_lights.clear()
	if is_instance_valid(_parent_world_env) and _saved_parent_env != null:
		_parent_world_env.environment = _saved_parent_env
	_parent_world_env = null
	_saved_parent_env = null

func _setup_camera() -> void:
	_cam = Camera3D.new()
	_cam.fov = 42.0
	_cam.far = 260.0
	_cam.current = true
	add_child(_cam)
	_setup_backdrop()
	_apply_camera_pose()
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_fit_backdrop):
		vp.size_changed.connect(_fit_backdrop)

func _setup_backdrop() -> void:
	var bd: Dictionary = _board_def.get("backdrop", {}) as Dictionary
	_backdrop_mode = String(bd.get("mode", "quad")).strip_edges().to_lower()
	var tint_s: String = String(bd.get("tint", "#ffffff")).strip_edges()
	var tint_c: Color = Color.from_string(tint_s, Color(1, 1, 1)) if tint_s != "" else Color(1, 1, 1)
	var bright: float = float(bd.get("brightness", 0.96))
	var tex: Texture2D = LudoCatalog.resolve_backdrop_texture(_board_id, _board_def)

	if _backdrop_mode == "panorama":
		if tex != null and _ludo_env != null:
			LudoBoardBuilder.apply_panorama_to_env(_ludo_env, tex)
	else:
		_backdrop_quad = LudoBoardBuilder.create_camera_backdrop(_cam, tex, tint_c, bright)
		_fit_backdrop()

	# Jika JSON DLC menyediakan URL gambar backdrop eksternal yang belum tersimpan lokal, unduh & cache otomatis
	var bg_url: String = String(bd.get("url", String(_board_def.get("backdrop_url", "")))).strip_edges()
	if tex == null and bg_url.begins_with("http"):
		_http_bg = HTTPRequest.new()
		_http_bg.timeout = 20.0
		_http_bg.accept_gzip = false
		add_child(_http_bg)
		_http_bg.request_completed.connect(_on_bg_downloaded)
		_http_bg.request(bg_url)

func _on_bg_downloaded(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or body.size() < 32:
		return
	var cache_path: String = LudoCatalog.get_backdrop_cache_path(_board_id)
	DirAccess.make_dir_recursive_absolute(LudoCatalog.DLC_DIR)
	var f := FileAccess.open(cache_path, FileAccess.WRITE)
	if f != null:
		f.store_buffer(body)
		f.close()
	var tex: Texture2D = LudoCatalog.load_image_texture_from_file(cache_path)
	if tex == null:
		return
	if _backdrop_mode == "panorama" and _ludo_env != null:
		LudoBoardBuilder.apply_panorama_to_env(_ludo_env, tex)
	elif _backdrop_quad != null:
		var mat: StandardMaterial3D = _backdrop_quad.material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_texture = tex
		_backdrop_quad.visible = true
		_fit_backdrop()

func _fit_backdrop() -> void:
	if _backdrop_quad == null or _cam == null:
		return
	var vp: Viewport = get_viewport()
	if vp != null:
		LudoBoardBuilder.fit_camera_backdrop(_backdrop_quad, _cam, vp.get_visible_rect().size)

func _apply_camera_pose() -> void:
	if _cam == null:
		return
	var target := Vector3(0.0, -0.25 if not _cam_top_mode else 0.0, 0.25 if not _cam_top_mode else 0.0)
	var radius: float = 15.2 if not _cam_top_mode else 3.2
	var height_y: float = 12.6 if not _cam_top_mode else 21.5
	var pos := Vector3(
		sin(_cam_orbit_yaw) * radius,
		height_y,
		cos(_cam_orbit_yaw) * radius
	)
	_cam.position = pos
	_cam.look_at(target, Vector3.UP)
	if _cam_fill_light != null:
		_cam_fill_light.rotation = Vector3(deg_to_rad(-32.0), _cam_orbit_yaw + deg_to_rad(18.0), 0.0)
	_fit_backdrop()

func _setup_dice() -> void:
	var d_def: Dictionary = LudoCatalog.load_dice_def(_dice_id)
	_dice_floor_y = _tile_h + 0.80
	_dice_node = LudoBoardBuilder.create_dice_mesh(d_def)
	_dice_node.position = _dice_hover_pos
	add_child(_dice_node)

	# Cincin neon interaktif di sekitar dadu saat giliran pemain (tanda siap diketuk)
	_dice_ready_ring = MeshInstance3D.new()
	var rtm := TorusMesh.new()
	rtm.inner_radius = 1.18
	rtm.outer_radius = 1.32
	_dice_ready_ring.mesh = rtm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.24, 0.92, 1.0)
	rmat.emission_enabled = true
	rmat.emission = Color(0.24, 0.92, 1.0)
	rmat.emission_energy_multiplier = 1.8
	_dice_ready_ring.material_override = rmat
	_dice_ready_ring.position = _dice_hover_pos + Vector3(0.0, -0.95, 0.0)
	add_child(_dice_ready_ring)

	# Cincin gelombang tumbukan saat dadu memantul jatuh ke papan
	_dice_impact_ring = MeshInstance3D.new()
	var itm := TorusMesh.new()
	itm.inner_radius = 0.85
	itm.outer_radius = 1.05
	_dice_impact_ring.mesh = itm
	var imat := StandardMaterial3D.new()
	imat.albedo_color = Color(1.0, 0.86, 0.24)
	imat.emission_enabled = true
	imat.emission = Color(1.0, 0.86, 0.24)
	imat.emission_energy_multiplier = 2.0
	imat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dice_impact_ring.material_override = imat
	_dice_impact_ring.visible = false
	add_child(_dice_impact_ring)

func _setup_players_and_pawns() -> void:
	_players.clear()
	_pawns.clear()
	_match_ai_teams.clear()
	var rc_ai: Node = get_node_or_null("/root/RankingClient")
	var online_mabar: bool = _is_online_mabar()
	var ai_slots: Array = []
	for ti in _active_teams:
		var slot_is_ai: bool = (not _sync.is_team_human(int(ti))) if online_mabar else (int(ti) != _human_team)
		if slot_is_ai:
			ai_slots.append(ti)
	if rc_ai != null and rc_ai.has_method("pick_match_ai_opponents") and not ai_slots.is_empty():
		var opps: Array = rc_ai.call("pick_match_ai_opponents", ai_slots.size()) as Array
		for i in range(mini(ai_slots.size(), opps.size())):
			if opps[i] is Dictionary:
				_match_ai_teams[int(ai_slots[i])] = (opps[i] as Dictionary).duplicate(true)

	var ai_i: int = 0
	for ti in _active_teams:
		var is_ai: bool = (not _sync.is_team_human(int(ti))) if online_mabar else (int(ti) != _human_team)
		var pname: String = PlayerProfile.player_name()
		var av_id: String = PlayerProfile.avatar_id()
		var ai_pid: String = ""
		var owner_peer: int = _sync.team_owner_peer(int(ti)) if online_mabar else 0
		if is_ai:
			var ai_acc: Dictionary = _match_ai_teams.get(ti, {}) as Dictionary
			var anick: String = String(ai_acc.get("nickname", "")).strip_edges()
			pname = anick if anick != "" else String(AI_NAMES[ai_i % AI_NAMES.size()])
			var aav: String = String(ai_acc.get("avatar_id", "")).strip_edges()
			av_id = aav if aav != "" else String(AI_AVATARS[ai_i % AI_AVATARS.size()])
			ai_pid = String(ai_acc.get("player_id", "")).strip_edges()
			ai_i += 1
		elif online_mabar and int(ti) != _human_team:
			var remote_nm: String = _sync.team_owner_name(int(ti))
			pname = remote_nm if remote_nm != "" else ("Pemain %d" % (int(ti) + 1))
			av_id = String(AI_AVATARS[int(ti) % AI_AVATARS.size()])
		_players[ti] = {
			"name": pname,
			"player_id": ai_pid,
			"owner_peer": owner_peer,
			"avatar_id": av_id,
			"is_ai": is_ai,
			"stars": 0,
			"finished": 0,
			"captures": 0,
		}
		var plist: Array = []
		var tc: Color = _team_colors[ti] as Color
		var rc_cos: Node = get_node_or_null("/root/RankingClient")
		var player_ld: Dictionary = rc_cos.get_equipped_cosmetics() if (not is_ai and rc_cos != null and rc_cos.has_method("get_equipped_cosmetics")) else {}
		for pi in range(_pawns_per_player):
			var built_p: Dictionary = LudoBoardBuilder.create_pawn_mesh(tc, player_ld, pi + 1)
			var pnode: Node3D = built_p["root"] as Node3D
			var spawn_pos: Vector3 = LudoBoardBuilder.pawn_world_pos(ti, pi, -1, _tile_h, _yard_elev, _lounge_enabled, _home_step_rise)
			pnode.position = spawn_pos
			pnode.rotation = Vector3(0.0, atan2(-spawn_pos.x, -spawn_pos.z), 0.0)
			add_child(pnode)
			var sb: StaticBody3D = built_p["body"] as StaticBody3D
			sb.set_meta("team", ti)
			sb.set_meta("pawn", pi)
			plist.append({
				"steps": -1,
				"node": pnode,
				"ring": built_p["ring"],
				"callout": built_p["callout"],
				"callout_lbl": built_p["callout_lbl"],
				"callout_arrow": built_p["callout_arrow"],
				"body": sb,
			})
		_pawns[ti] = plist

func _panel_sb(bg: Color, border: Color, rad: int = 12, pad: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(rad)
	sb.set_content_margin_all(pad)
	return sb

func _card_sb(tc: Color, is_cur: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if is_cur:
		sb.bg_color = Color(tc.r * 0.30 + 0.04, tc.g * 0.30 + 0.06, tc.b * 0.30 + 0.12, 0.94)
		sb.border_color = GOLD
		sb.set_border_width_all(2)
		sb.shadow_color = Color(tc.r, tc.g, tc.b, 0.55)
		sb.shadow_size = 8
	else:
		sb.bg_color = Color(0.04, 0.09, 0.22, 0.80)
		sb.border_color = Color(tc.r, tc.g, tc.b, 0.70)
		sb.set_border_width_all(1)
	sb.border_width_left = 4
	sb.set_corner_radius_all(16)
	sb.corner_radius_top_left = 30
	sb.corner_radius_bottom_left = 30
	sb.content_margin_left = 4; sb.content_margin_right = 10
	sb.content_margin_top = 4; sb.content_margin_bottom = 4
	return sb

func _make_res_pill(parent: Control, kind: String, txt: String) -> Label:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.custom_minimum_size = Vector2(118, 0)
	var sb := _panel_sb(Color(0.03, 0.08, 0.20, 0.86), Color(NEON.r, NEON.g, NEON.b, 0.45), 20, 4)
	sb.content_margin_left = 6; sb.content_margin_right = 14
	pc.add_theme_stylebox_override("panel", sb)
	parent.add_child(pc)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(hb)
	hb.add_child(LudoHudIcon.new(kind, 28.0))
	var l := UiTheme.label(txt, 16, Color(1, 1, 1), 3)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hb.add_child(l)
	return l

func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 10
	add_child(_hud_layer)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(root)

	# --- KANAN ATAS: Tombol Bulat Kaca 3D Transparan (Kamera & Kembali, tanpa bar tulisan atas) ---
	var cam_b := GlassCircleBtn.new(54.0, NEON, "camera")
	cam_b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	cam_b.offset_left = -132; cam_b.offset_right = -78
	cam_b.offset_top = 14; cam_b.offset_bottom = 68
	cam_b.pressed.connect(func():
		_cam_top_mode = not _cam_top_mode
		_apply_camera_pose()
	)
	root.add_child(cam_b)

	var exit_b := GlassCircleBtn.new(54.0, Color(0.32, 0.44, 0.64), "back")
	exit_b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	exit_b.offset_left = -68; exit_b.offset_right = -14
	exit_b.offset_top = 14; exit_b.offset_bottom = 68
	exit_b.pressed.connect(func(): _request_exit())
	root.add_child(exit_b)

	# --- KANAN ATAS: Pill Bintang (match) & Koin VP (musim) seperti referensi ---
	var res_row := HBoxContainer.new()
	res_row.anchor_left = 1.0; res_row.anchor_right = 1.0
	res_row.offset_left = -430; res_row.offset_right = -144
	res_row.offset_top = 20; res_row.offset_bottom = 62
	res_row.alignment = BoxContainer.ALIGNMENT_END
	res_row.add_theme_constant_override("separation", 10)
	res_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(res_row)
	_res_star_lbl = _make_res_pill(res_row, "star", "0")
	_res_coin_lbl = _make_res_pill(res_row, "coin", str(PlayerProfile.vp_total()))

	# --- KIRI ATAS: Kartu Pemain (avatar bulat + nama + pill bintang + dadu warna tim) ---
	var left_col := VBoxContainer.new()
	left_col.anchor_left = 0.0; left_col.anchor_top = 0.0
	left_col.offset_left = 14; left_col.offset_top = 16
	left_col.offset_right = 236; left_col.offset_bottom = 340
	left_col.add_theme_constant_override("separation", 10)
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(left_col)

	_player_cards.clear()
	var ai_av_i: int = 0
	for ti in _active_teams:
		var pd: Dictionary = _players[ti]
		var tc: Color = _team_colors[ti] as Color
		var is_ai: bool = bool(pd["is_ai"])
		var pc := PanelContainer.new()
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pc.add_theme_stylebox_override("panel", _card_sb(tc, false))
		left_col.add_child(pc)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pc.add_child(hb)

		var av_tex: Texture2D = null
		if is_ai:
			var a_av_id: String = String(pd.get("avatar_id", String(AI_AVATARS[ai_av_i % AI_AVATARS.size()])))
			av_tex = AvatarCatalog.load_avatar(a_av_id)
			ai_av_i += 1
		else:
			av_tex = AvatarCatalog.load_avatar(PlayerProfile.avatar_id())
		if av_tex == null:
			av_tex = UiTheme.PORTRAITS[int(ti) % UiTheme.PORTRAITS.size()] as Texture2D
		var av := LudoAvatarBadge.new(av_tex, tc, "star" if is_ai else "crown", 54.0)
		hb.add_child(av)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 3)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(vb)

		var nl := UiTheme.label(String(pd["name"]), 14, Color(1, 1, 1), 3)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		nl.clip_text = true
		vb.add_child(nl)

		var pill := PanelContainer.new()
		pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var psb := _panel_sb(Color(0.01, 0.04, 0.12, 0.78), Color(1, 1, 1, 0.10), 10, 2)
		psb.content_margin_left = 8; psb.content_margin_right = 10
		pill.add_theme_stylebox_override("panel", psb)
		vb.add_child(pill)
		var sl := UiTheme.label("★ 0", 12, GOLD, 2)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		pill.add_child(sl)

		var dice_i := LudoDiceIcon.new(tc, 38.0)
		dice_i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(dice_i)

		_player_cards[ti] = {"panel": pc, "name_l": nl, "stars_l": sl, "avatar": av, "dice": dice_i, "last_val": 5}

	# --- KANAN ATAS: Minimap 2D Live ---
	var mm_wrap := PanelContainer.new()
	mm_wrap.anchor_left = 1.0; mm_wrap.anchor_right = 1.0
	mm_wrap.anchor_top = 0.0; mm_wrap.anchor_bottom = 0.0
	mm_wrap.offset_left = -150; mm_wrap.offset_right = -14
	mm_wrap.offset_top = 80; mm_wrap.offset_bottom = 216
	var mm_sb := _panel_sb(Color(0.02, 0.06, 0.16, 0.86), NEON, 14, 5)
	mm_sb.set_border_width_all(3)
	mm_sb.shadow_color = Color(NEON.r, NEON.g, NEON.b, 0.35)
	mm_sb.shadow_size = 6
	mm_wrap.add_theme_stylebox_override("panel", mm_sb)
	root.add_child(mm_wrap)
	_minimap = LudoMinimap.new(self)
	mm_wrap.add_child(_minimap)

	# --- KIRI BAWAH: Ikon chat bulat biru + gelembung pesan ---
	var chat_row := HBoxContainer.new()
	chat_row.anchor_left = 0.0; chat_row.anchor_right = 0.0
	chat_row.anchor_top = 1.0; chat_row.anchor_bottom = 1.0
	chat_row.offset_left = 14; chat_row.offset_right = 420
	chat_row.offset_top = -62; chat_row.offset_bottom = -14
	chat_row.add_theme_constant_override("separation", 8)
	chat_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(chat_row)
	var chat_ic := LudoHudIcon.new("chat", 46.0)
	chat_row.add_child(chat_ic)
	var chat_box := PanelContainer.new()
	chat_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chat_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var csb := _panel_sb(Color(0.03, 0.09, 0.22, 0.86), Color(NEON.r, NEON.g, NEON.b, 0.55), 20, 9)
	csb.content_margin_left = 14; csb.content_margin_right = 14
	chat_box.add_theme_stylebox_override("panel", csb)
	chat_row.add_child(chat_box)
	_chat_lbl = UiTheme.label("Selamat bermain Ludo 3D!", 13, Color(0.90, 0.97, 1.0), 2)
	_chat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_chat_lbl.clip_text = true
	chat_box.add_child(_chat_lbl)

	# --- KANAN (DI ATAS TOMBOL ROLL): Tombol Pilihan Unit Besar (1 / 2 / 3 / 4) untuk satu jempol ---
	_pawn_bar = GridContainer.new()
	_pawn_bar.columns = 2
	_pawn_bar.anchor_left = 1.0; _pawn_bar.anchor_right = 1.0
	_pawn_bar.anchor_top = 1.0; _pawn_bar.anchor_bottom = 1.0
	_pawn_bar.offset_left = -204; _pawn_bar.offset_right = -16
	_pawn_bar.offset_top = -384; _pawn_bar.offset_bottom = -196
	_pawn_bar.add_theme_constant_override("h_separation", 12)
	_pawn_bar.add_theme_constant_override("v_separation", 12)
	_pawn_bar.visible = false
	root.add_child(_pawn_bar)

	# --- KANAN BAWAH: Tombol ROLL Bulat Kaca 3D Besar (nyaman untuk satu jempol) ---
	var roll_vb := VBoxContainer.new()
	roll_vb.anchor_left = 1.0; roll_vb.anchor_right = 1.0
	roll_vb.anchor_top = 1.0; roll_vb.anchor_bottom = 1.0
	roll_vb.offset_left = -174; roll_vb.offset_right = -16
	roll_vb.offset_top = -188; roll_vb.offset_bottom = -14
	roll_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	roll_vb.add_theme_constant_override("separation", 4)
	root.add_child(roll_vb)

	_dice_val_lbl = UiTheme.label("", 15, GOLD, 4)
	roll_vb.add_child(_dice_val_lbl)

	_roll_btn = GlassCircleBtn.new(146.0, NEON, "dice")
	_roll_btn.pressed.connect(_on_roll_pressed)
	roll_vb.add_child(_roll_btn)

func _set_chat(msg: String) -> void:
	if _chat_lbl != null:
		_chat_lbl.text = msg

func _is_online_mabar() -> bool:
	return _sync != null and _sync.is_online()

func _is_local_turn(team_idx: int) -> bool:
	if _is_online_mabar():
		return _sync.is_team_local_human(team_idx)
	return not bool((_players.get(team_idx, {}) as Dictionary).get("is_ai", true))

func _current_team() -> int:
	return int(_active_teams[_turn_ptr % _active_teams.size()])

func _refresh_hud() -> void:
	var cur_t: int = _current_team()
	var cur_p: Dictionary = _players[cur_t]
	for ti in _player_cards.keys():
		var card_d: Dictionary = _player_cards[ti]
		var pd: Dictionary = _players[ti]
		var is_cur: bool = (int(ti) == cur_t)
		var tc: Color = _team_colors[int(ti)] as Color
		(card_d["panel"] as PanelContainer).add_theme_stylebox_override("panel", _card_sb(tc, is_cur))
		if card_d.has("name_l") and card_d["name_l"] != null:
			(card_d["name_l"] as Label).text = String(pd["name"])
		(card_d["stars_l"] as Label).text = "★ %d   %d/%d" % [int(pd["stars"]), int(pd["finished"]), _pawns_per_player]
		(card_d["avatar"] as LudoAvatarBadge).set_active(is_cur)
		var fin_idx: int = _finish_order.find(int(ti))
		var fin_rank: int = (fin_idx + 1) if fin_idx >= 0 else 0
		if fin_rank == 0 and _phase == "game_over":
			fin_rank = int(_compute_ludo_placements(_winner_team).get(int(ti), 0))
		var is_rolling: bool = is_cur and _phase == "rolling" and _dice_state != "landed" and fin_rank == 0
		if is_cur and not is_rolling and _phase != "wait_roll" and fin_rank == 0:
			card_d["last_val"] = _dice_val
		(card_d["dice"] as LudoDiceIcon).set_state(int(card_d["last_val"]), is_cur and fin_rank == 0, is_rolling, fin_rank)
		if int(ti) == _human_team and _res_star_lbl != null:
			_res_star_lbl.text = str(int(pd["stars"]))

	var can_human_roll: bool = (_phase == "wait_roll" and _is_local_turn(cur_t) and not _sync.pending_roll_req)
	_set_dice_collider_enabled(can_human_roll)
	if _roll_btn != null:
		_roll_btn.disabled = not can_human_roll
		_roll_btn.pulse_glow = can_human_roll
		if _team_colors.size() > _human_team:
			_roll_btn.set_accent((_team_colors[_human_team] as Color) if can_human_roll else Color(0.28, 0.40, 0.58))
	if _minimap != null:
		_minimap.queue_redraw()

func _begin_turn() -> void:
	if _phase == "game_over":
		return
	_phase = "wait_roll"
	_sync.clear_turn_pending()
	_movable_pawns.clear()
	_clear_pawn_highlights()
	if _pawn_bar != null:
		_pawn_bar.visible = false
	var cur_t: int = _current_team()
	var pd: Dictionary = _players[cur_t]
	_lift_dice_to_ready()
	_refresh_hud()
	if bool(pd["is_ai"]):
		_roll_countdown_active = false
		if _roll_btn != null:
			_roll_btn.timer_ratio = -1.0
			_roll_btn.queue_redraw()
		if _sync.can_run_authority():
			get_tree().create_timer(0.65).timeout.connect(func():
				if is_inside_tree() and _phase == "wait_roll" and _current_team() == cur_t:
					_do_roll()
			)
		elif _dice_val_lbl != null:
			_dice_val_lbl.text = "%s MELEMPAR..." % String(pd["name"]).to_upper()
	elif _is_local_turn(cur_t):
		_roll_countdown = ROLL_TURN_TIMEOUT
		_roll_countdown_active = true
		if _roll_btn != null:
			_roll_btn.timer_ratio = 1.0
			_roll_btn.timer_sec = int(ROLL_TURN_TIMEOUT)
			_roll_btn.queue_redraw()
		if _dice_val_lbl != null:
			_dice_val_lbl.text = "GILIRANMU · 10s"
	else:
		# Giliran pemain manusia lain (remote peer di Mabar)
		if _roll_btn != null:
			_roll_btn.timer_ratio = -1.0
			_roll_btn.queue_redraw()
		if _sync.is_host():
			_roll_countdown = ROLL_TURN_TIMEOUT
			_roll_countdown_active = true
		else:
			_roll_countdown_active = false
		if _dice_val_lbl != null:
			_dice_val_lbl.text = "GILIRAN %s..." % String(pd["name"]).to_upper()

func _request_local_roll() -> void:
	if _phase != "wait_roll":
		return
	var cur_t: int = _current_team()
	if not _is_local_turn(cur_t):
		return
	if _sync.is_guest():
		if _sync.send_roll_req(cur_t):
			_refresh_hud()
			if _dice_val_lbl != null:
				_dice_val_lbl.text = "MENUNGGU HOST..."
		return
	_do_roll()

func _on_roll_pressed() -> void:
	_request_local_roll()

func _set_dice_collider_enabled(enabled: bool) -> void:
	if _dice_node == null:
		return
	var sb: Node = _dice_node.get_node_or_null("DiceCollider")
	if sb != null:
		var cs: CollisionShape3D = sb.get_node_or_null("DiceCollision") as CollisionShape3D
		if cs != null:
			cs.disabled = not enabled

func _lift_dice_to_ready() -> void:
	if _dice_node == null:
		return
	if _dice_lift_tween != null and _dice_lift_tween.is_valid():
		_dice_lift_tween.kill()
	_dice_state = "lifting"
	_dice_lift_tween = create_tween()
	_dice_lift_tween.tween_property(_dice_node, "position", _dice_hover_pos, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_dice_lift_tween.tween_callback(func():
		if _dice_state == "lifting":
			_dice_state = "hover"
	)

func _trigger_dice_impact(pos: Vector3) -> void:
	if _dice_impact_ring == null:
		return
	_dice_impact_ring.position = Vector3(pos.x, _tile_h + 0.10, pos.z)
	_dice_impact_ring.scale = Vector3(0.55, 1.0, 0.55)
	_dice_impact_ring.visible = true
	_dice_impact_t = 0.32

# Angka dadu yang akan membuat pion satu tim mendarat di kotak yang sudah ditempati pion timnya sendiri
# (dua pion bertumpuk dalam satu kotak). Pion di base (-1) dan yang sudah selesai (56) tidak dihitung.
func _stack_blocked_numbers(team_idx: int) -> Array:
	var blocked: Array = []
	var plist: Array = _pawns.get(team_idx, []) as Array
	for v in range(1, 7):
		var stacks: bool = false
		for pi in range(plist.size()):
			var st: int = int((plist[pi] as Dictionary).get("steps", -1))
			if st < 0 or st >= 56 or st + v >= 56:
				continue   # pion di base & pion yang sudah selesai tidak dihitung
			var nxt: int = st + v
			for qi in range(plist.size()):
				if qi != pi and int((plist[qi] as Dictionary).get("steps", -1)) == nxt:
					stacks = true
					break
			if stacks:
				break
		if stacks:
			blocked.append(v)
	return blocked

func _roll_dice_for_team(team_idx: int) -> int:
	# Pool dasar 1..6 + satu angka 6 tambahan untuk setiap pion tim yang masih diam di home base (steps < 0).
	# Contoh: 0 di base -> [1..6], 2 di base -> [1..6,6,6], 3 di base -> [1..6,6,6,6], 4 di base -> [1..6,6,6,6,6].
	var pool: Array[int] = [1, 2, 3, 4, 5, 6]
	var plist: Array = _pawns.get(team_idx, []) as Array
	for pw_v in plist:
		if int((pw_v as Dictionary).get("steps", -1)) < 0:
			pool.append(6)
	# Algoritma anti-tumpuk: buang angka yang membuat pion kita mendarat di kotak pion kita sendiri
	var blocked: Array = _stack_blocked_numbers(team_idx)
	if not blocked.is_empty():
		var filtered: Array[int] = []
		for n in pool:
			if not blocked.has(n):
				filtered.append(n)
		if not filtered.is_empty():
			pool = filtered
	return pool[randi_range(0, pool.size() - 1)]

func _do_roll(forced_val: int = -1) -> void:
	if _dice_lift_tween != null and _dice_lift_tween.is_valid():
		_dice_lift_tween.kill()
		_dice_lift_tween = null
	_roll_countdown_active = false
	_sync.pending_roll_req = false
	if _roll_btn != null:
		_roll_btn.timer_ratio = -1.0
		_roll_btn.queue_redraw()
	_phase = "rolling"
	var cur_t: int = _current_team()
	_dice_val = forced_val if (forced_val >= 1 and forced_val <= 6) else _roll_dice_for_team(cur_t)
	if _sync.is_host():
		_sync.broadcast_roll(cur_t, _dice_val)
	_play_sfx("ludo_dice_roll", 0.5)
	_dice_state = "falling"
	_dice_bounces = 0
	_dice_settle_t = 0.0
	if _dice_ready_ring != null:
		_dice_ready_ring.visible = false
	if _dice_node != null:
		# Dadu dilempar dari ketinggian atas, meluncur jatuh & memantul di area depan papan
		var start_x: float = randf_range(-2.2, 2.2)
		var start_z: float = randf_range(-3.6, -1.6)
		var target_x: float = randf_range(-1.6, 1.6)
		var target_z: float = randf_range(1.7, 3.3)
		_dice_node.position = Vector3(start_x, 9.4, start_z)
		_dice_vel = Vector3((target_x - start_x) * 1.15, -2.5, (target_z - start_z) * 1.15)
		_dice_ang_vel = Vector3(
			randf_range(11.0, 17.0) * (1.0 if randf() > 0.5 else -1.0),
			randf_range(9.0, 15.0) * (1.0 if randf() > 0.5 else -1.0),
			randf_range(10.0, 16.0) * (1.0 if randf() > 0.5 else -1.0)
		)
	_refresh_hud()
	if _dice_val_lbl != null:
		_dice_val_lbl.text = "MELEMPAR..."

func _on_roll_finished() -> void:
	var cur_t: int = _current_team()
	var pd: Dictionary = _players[cur_t]
	if _dice_val_lbl != null:
		_dice_val_lbl.text = "DADU: %d" % _dice_val
	_refresh_hud()
	_set_chat("%s melempar dadu: angka %d!" % [String(pd["name"]), _dice_val])

	if _dice_val == 6:
		_consec_six += 1
		if _consec_six >= 3:
			_consec_six = 0
			_set_chat("%s dapat angka 6 tiga kali berturut-turut — giliran hangus!" % String(pd["name"]))
			_advance_turn()
			return
	else:
		_consec_six = 0

	_movable_pawns = _get_movable_pawns(cur_t, _dice_val)
	if _movable_pawns.is_empty():
		_set_chat("%s tidak bisa jalan (dadu %d)." % [String(pd["name"]), _dice_val])
		_refresh_hud()
		get_tree().create_timer(0.75).timeout.connect(func():
			if is_inside_tree() and _phase != "game_over":
				_advance_turn()
		)
		return

	if bool(pd["is_ai"]):
		_phase = "choose_pawn"
		if _sync.can_run_authority():
			var chosen: int = _ai_choose_pawn(cur_t, _movable_pawns, _dice_val)
			get_tree().create_timer(0.45).timeout.connect(func():
				if is_inside_tree() and _phase == "choose_pawn" and _current_team() == cur_t:
					if _sync.is_host():
						_sync.broadcast_pick(cur_t, chosen)
					_execute_move(cur_t, chosen, _dice_val)
			)
		else:
			_set_chat("%s (AI) sedang memilih pion..." % String(pd["name"]))
	else:
		if _movable_pawns.size() == 1:
			_execute_move(cur_t, int(_movable_pawns[0]), _dice_val)
		elif _is_local_turn(cur_t):
			_phase = "choose_pawn"
			_set_chat("Dadu %d! Pilih unit 1-4 atau ketuk langsung di papan (20 dtk)." % _dice_val)
			_highlight_movable_pawns(cur_t, _movable_pawns)
			_show_pawn_choice_bar(cur_t, _movable_pawns)
			_pick_countdown = PICK_TURN_TIMEOUT
			_pick_countdown_active = true
			if _roll_btn != null:
				_roll_btn.timer_ratio = 1.0
				_roll_btn.timer_sec = int(PICK_TURN_TIMEOUT)
				_roll_btn.queue_redraw()
		else:
			# Giliran pemain manusia lain memilih pion
			_phase = "choose_pawn"
			_set_chat("Menunggu %s memilih pion..." % String(pd["name"]))
			if _sync.is_host():
				_pick_countdown = PICK_TURN_TIMEOUT
				_pick_countdown_active = true
			else:
				_pick_countdown_active = false
			if _dice_val_lbl != null:
				_dice_val_lbl.text = "MENUNGGU %s..." % String(pd["name"]).to_upper()
	_refresh_hud()

func _get_movable_pawns(team_idx: int, roll: int) -> Array:
	var out: Array = []
	var plist: Array = _pawns.get(team_idx, [])
	for pi in range(plist.size()):
		var st: int = int((plist[pi] as Dictionary)["steps"])
		if st == -1:
			if roll == 6:
				out.append(pi)
		elif st < 56 and st + roll <= 56:
			out.append(pi)
	return out

func _enemy_capture_info(team_idx: int, g_idx: int) -> Dictionary:
	var count: int = 0
	var max_steps: int = 0
	if _safe_stars.has(g_idx):
		return {"count": 0, "max_steps": 0}
	for other_t in _active_teams:
		if int(other_t) == team_idx:
			continue
		for pw in (_pawns[other_t] as Array):
			var ost: int = int((pw as Dictionary)["steps"])
			if ost >= 0 and ost <= 50:
				var og: int = (int(LudoBoardBuilder.START_TRACK_INDEX[int(other_t)]) + ost) % 52
				if og == g_idx:
					count += 1
					max_steps = maxi(max_steps, ost)
	return {"count": count, "max_steps": max_steps}

func _threat_count_behind(team_idx: int, g_idx: int) -> int:
	if _safe_stars.has(g_idx):
		return 0
	var threats: int = 0
	for other_t in _active_teams:
		if int(other_t) == team_idx:
			continue
		for pw in (_pawns[other_t] as Array):
			var ost: int = int((pw as Dictionary)["steps"])
			if ost >= 0 and ost <= 50:
				var og: int = (int(LudoBoardBuilder.START_TRACK_INDEX[int(other_t)]) + ost) % 52
				var dist: int = (g_idx - og + 52) % 52
				if dist >= 1 and dist <= 6 and (ost + dist) <= 50:
					threats += 1
	return threats

func _enemy_ahead_within_six(team_idx: int, g_idx: int) -> int:
	var targets: int = 0
	for other_t in _active_teams:
		if int(other_t) == team_idx:
			continue
		for pw in (_pawns[other_t] as Array):
			var ost: int = int((pw as Dictionary)["steps"])
			if ost >= 0 and ost <= 50:
				var og: int = (int(LudoBoardBuilder.START_TRACK_INDEX[int(other_t)]) + ost) % 52
				if _safe_stars.has(og):
					continue
				var dist: int = (og - g_idx + 52) % 52
				if dist >= 1 and dist <= 6:
					targets += 1
	return targets

func _can_pawn_capture(team_idx: int, pawn_idx: int, roll: int) -> bool:
	var plist: Array = _pawns.get(team_idx, [])
	if pawn_idx < 0 or pawn_idx >= plist.size():
		return false
	var st: int = int((plist[pawn_idx] as Dictionary)["steps"])
	var nxt: int = 0 if st == -1 else (st + roll)
	if nxt < 0 or nxt > 50:
		return false
	var g_idx: int = (int(LudoBoardBuilder.START_TRACK_INDEX[team_idx]) + nxt) % 52
	return int(_enemy_capture_info(team_idx, g_idx)["count"]) > 0

func _ai_choose_pawn(team_idx: int, cands: Array, roll: int) -> int:
	var best_pi: int = int(cands[0])
	var best_score: float = -9999.0
	var plist: Array = _pawns[team_idx]
	var active_on_board: int = 0
	for pw in plist:
		var pst: int = int((pw as Dictionary)["steps"])
		if pst >= 0 and pst < 56:
			active_on_board += 1

	for pi_v in cands:
		var pi: int = int(pi_v)
		var st: int = int((plist[pi] as Dictionary)["steps"])
		var nxt: int = 0 if st == -1 else (st + roll)
		var score: float = float(nxt) * 0.65

		# 1. PRIORITAS UTAMA: Hancurkan / makan pion lawan (+bonus lempar & rusak progres lawan)
		if nxt >= 0 and nxt <= 50:
			var g_idx: int = (int(LudoBoardBuilder.START_TRACK_INDEX[team_idx]) + nxt) % 52
			var cap_info: Dictionary = _enemy_capture_info(team_idx, g_idx)
			var cap_n: int = int(cap_info["count"])
			if cap_n > 0:
				var cap_base: float = 140.0 if _difficulty == "easy" else 320.0
				score += cap_base * float(cap_n) + float(int(cap_info["max_steps"])) * 1.8

		# 2. Masuk Mahkota Emas Tengah (finish + bonus lempar)
		if nxt == 56:
			score += 175.0
		# 3. Masuk jalur pulang berwarna (kebal dari makan)
		elif st <= 50 and nxt >= 51:
			score += 78.0

		# 4. Evaluasi posisi tujuan di jalur keliling (aman vs terancam vs memburu)
		if nxt >= 0 and nxt <= 50:
			var dst_g: int = (int(LudoBoardBuilder.START_TRACK_INDEX[team_idx]) + nxt) % 52
			if _safe_stars.has(dst_g):
				score += 40.0
			else:
				var dst_threats: int = _threat_count_behind(team_idx, dst_g)
				var danger_pen: float = 10.0 if _difficulty == "easy" else (28.0 if _difficulty == "normal" else 42.0)
				score -= float(dst_threats) * danger_pen
			# Proaktif memburu lawan 1..6 petak di depan
			if _difficulty != "easy":
				score += float(_enemy_ahead_within_six(team_idx, dst_g)) * 16.0

		# 5. Kabur dari ancaman saat ini (jika pion sedang diincar dari belakang)
		if st >= 0 and st <= 50:
			var cur_g: int = (int(LudoBoardBuilder.START_TRACK_INDEX[team_idx]) + st) % 52
			var cur_threats: int = _threat_count_behind(team_idx, cur_g)
			if cur_threats > 0:
				var escape_bonus: float = 20.0 if _difficulty == "easy" else (48.0 if _difficulty == "normal" else 64.0)
				score += float(cur_threats) * escape_bonus + float(st) * 0.45
			# Jangan tinggalkan petak Bintang kecuali untuk makan/masuk rumah/progres besar
			if _safe_stars.has(cur_g) and nxt <= 50:
				score -= 14.0

		# 6. Membuka pion baru dari markas saat dadu 6
		if st == -1:
			score += 56.0 if active_on_board == 0 else (42.0 if active_on_board == 1 else 28.0)

		# Noise tingkat kesulitan (Hard = murni taktis; Normal = sedikit variasi; Easy = santai)
		if _difficulty == "easy":
			score += randf_range(-24.0, 24.0)
		elif _difficulty == "normal":
			score += randf_range(-5.0, 5.0)

		if score > best_score:
			best_score = score
			best_pi = pi
	return best_pi

func _highlight_movable_pawns(team_idx: int, cands: Array) -> void:
	var plist: Array = _pawns[team_idx]
	for pi in range(plist.size()):
		var pw: Dictionary = plist[pi] as Dictionary
		var active: bool = cands.has(pi)
		(pw["ring"] as MeshInstance3D).visible = active
		var co: Node3D = pw.get("callout", null) as Node3D
		if co != null:
			co.visible = active
			if active:
				var can_cap: bool = _can_pawn_capture(team_idx, pi, _dice_val)
				var clbl: Label3D = pw.get("callout_lbl", null) as Label3D
				if clbl != null:
					clbl.text = ("%d ⚔" % (pi + 1)) if can_cap else str(pi + 1)
					clbl.modulate = Color(1.0, 0.36, 0.28) if can_cap else Color(1.0, 0.96, 0.52)

func _clear_pawn_highlights() -> void:
	for ti in _active_teams:
		for pw in (_pawns[ti] as Array):
			((pw as Dictionary)["ring"] as MeshInstance3D).visible = false
			var co: Node3D = (pw as Dictionary).get("callout", null) as Node3D
			if co != null:
				co.visible = false

func _show_pawn_choice_bar(team_idx: int, cands: Array) -> void:
	if _pawn_bar == null:
		return
	for ch in _pawn_bar.get_children():
		ch.queue_free()
	var tc: Color = _team_colors[team_idx] as Color
	for pi_v in cands:
		var pi: int = int(pi_v)
		var can_cap: bool = _can_pawn_capture(team_idx, pi, _dice_val)
		var b := GlassCircleBtn.new(88.0, Color(0.98, 0.26, 0.22) if can_cap else tc, "number", str(pi + 1), "⚔" if can_cap else "")
		b.pulse_glow = true
		var cap_pi: int = pi
		b.pressed.connect(func():
			if _phase == "choose_pawn" and _current_team() == team_idx:
				_request_local_pick(team_idx, cap_pi)
		)
		_pawn_bar.add_child(b)
	_pawn_bar.visible = true

func _request_local_pick(team_idx: int, pawn_idx: int) -> void:
	if _phase != "choose_pawn" or _current_team() != team_idx:
		return
	if not _is_local_turn(team_idx) or not _movable_pawns.has(pawn_idx):
		return
	if _sync.is_guest():
		if _sync.send_pick_req(team_idx, pawn_idx):
			_pick_countdown_active = false
			_clear_pawn_highlights()
			if _pawn_bar != null:
				_pawn_bar.visible = false
			if _dice_val_lbl != null:
				_dice_val_lbl.text = "MENUNGGU HOST..."
		return
	if _sync.is_host():
		_sync.broadcast_pick(team_idx, pawn_idx)
	_execute_move(team_idx, pawn_idx, _dice_val)

func _try_raycast_3d(screen_pos: Vector2) -> bool:
	if _cam == null:
		return false
	var cur_t: int = _current_team()
	if not _is_local_turn(cur_t):
		return false
	var from: Vector3 = _cam.project_ray_origin(screen_pos)
	var to: Vector3 = from + _cam.project_ray_normal(screen_pos) * 90.0
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	var col_obj: Object = hit.get("collider", null)
	if col_obj is StaticBody3D:
		var sb: StaticBody3D = col_obj as StaticBody3D
		if _phase == "wait_roll" and sb.has_meta("dice"):
			_request_local_roll()
			return true
		if _phase == "choose_pawn" and sb.has_meta("team") and int(sb.get_meta("team")) == cur_t:
			var pi: int = int(sb.get_meta("pawn"))
			if _movable_pawns.has(pi):
				_request_local_pick(cur_t, pi)
				return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	if _cam == null or _phase == "game_over":
		return

	# Touch screen (HP/Tablet): geser kiri-kanan untuk orbit 360°, tap singkat untuk pilih unit/dadu
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and _cam_drag_touch_id == -1:
			_cam_drag_touch_id = st.index
			_cam_drag_last_pos = st.position
			_cam_drag_active = false
		elif not st.pressed and st.index == _cam_drag_touch_id:
			var was_drag: bool = _cam_drag_active
			_cam_drag_touch_id = -1
			_cam_drag_active = false
			if not was_drag:
				_try_raycast_3d(st.position)
		return

	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _cam_drag_touch_id:
			var dx: float = sd.position.x - _cam_drag_last_pos.x
			if absf(dx) > 4.0 or _cam_drag_active:
				_cam_drag_active = true
				_cam_orbit_yaw = wrapf(_cam_orbit_yaw - dx * 0.0085, -PI, PI)
				_apply_camera_pose()
			_cam_drag_last_pos = sd.position
		return

	# Mouse / Emulator: drag kiri untuk orbit 360°, klik tanpa geser untuk pilih unit/dadu
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_cam_drag_touch_id = 99
				_cam_drag_last_pos = mb.position
				_cam_drag_active = false
			elif _cam_drag_touch_id == 99:
				var was_drag_m: bool = _cam_drag_active
				_cam_drag_touch_id = -1
				_cam_drag_active = false
				if not was_drag_m:
					_try_raycast_3d(mb.position)
		return

	if event is InputEventMouseMotion and _cam_drag_touch_id == 99:
		var mm := event as InputEventMouseMotion
		var dx_m: float = mm.position.x - _cam_drag_last_pos.x
		if absf(dx_m) > 4.0 or _cam_drag_active:
			_cam_drag_active = true
			_cam_orbit_yaw = wrapf(_cam_orbit_yaw - dx_m * 0.0085, -PI, PI)
			_apply_camera_pose()
		_cam_drag_last_pos = mm.position

func _execute_move(team_idx: int, pawn_idx: int, roll: int) -> void:
	_phase = "moving"
	if _pick_countdown_active:
		_pick_countdown_active = false
		if _roll_btn != null:
			_roll_btn.timer_ratio = -1.0
			_roll_btn.queue_redraw()
	_clear_pawn_highlights()
	if _pawn_bar != null:
		_pawn_bar.visible = false

	var pw: Dictionary = (_pawns[team_idx] as Array)[pawn_idx] as Dictionary
	var pnode: Node3D = pw["node"] as Node3D
	var old_st: int = int(pw["steps"])
	var path_steps: Array = []
	if old_st == -1:
		path_steps.append(0)
	else:
		for s in range(old_st + 1, mini(56, old_st + roll) + 1):
			path_steps.append(s)

	# Pastikan pion selalu tegak (tidak miring) dan menghadap maju ke depan di setiap langkah
	pnode.rotation.x = 0.0
	pnode.rotation.z = 0.0
	var cur_pos: Vector3 = pnode.position
	var cur_yaw: float = pnode.rotation.y
	var tw := create_tween()
	for s_v in path_steps:
		var s: int = int(s_v)
		if s >= 56 and _lounge_enabled:
			# Masuk ke portal Blackhole tengah, tersedot berputar lalu teleport ke kursi santai ngopi!
			var portal_p: Vector3 = LudoBoardBuilder.center_portal_pos(_tile_h, _home_step_rise)
			var pdx: float = portal_p.x - cur_pos.x
			var pdz: float = portal_p.z - cur_pos.z
			var p_yaw: float = cur_yaw + angle_difference(cur_yaw, atan2(pdx, pdz))
			var p_mid: Vector3 = cur_pos.lerp(portal_p, 0.5) + Vector3(0.0, 0.65, 0.0)
			tw.tween_property(pnode, "position", p_mid, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(pnode, "rotation:y", p_yaw, 0.08)
			tw.tween_property(pnode, "position", portal_p, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			# Tersedot masuk portal
			tw.tween_property(pnode, "scale", Vector3(0.05, 0.05, 0.05), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(pnode, "rotation:y", p_yaw + TAU * 1.5, 0.28)
			# Teleport muncul duduk di kursi kafe + pegang cangkir kopi
			var seat_p: Vector3 = LudoBoardBuilder.lounge_seat_pos(team_idx, pawn_idx, _tile_h)
			var seat_yaw: float = LudoBoardBuilder.lounge_seat_yaw(team_idx)
			tw.tween_callback(func():
				pnode.position = seat_p
				pnode.rotation = Vector3(0.0, seat_yaw, 0.0)
				if pnode.get_node_or_null("CoffeeMug") == null:
					var mug: Node3D = LudoBoardBuilder.create_coffee_mug((_team_colors[team_idx] as Color).lightened(0.55))
					mug.position = Vector3(0.24, 0.42, 0.30)
					pnode.add_child(mug)
			)
			tw.tween_property(pnode, "scale", Vector3.ONE, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			cur_pos = seat_p
			cur_yaw = seat_yaw
			continue
		var dst: Vector3 = LudoBoardBuilder.pawn_world_pos(team_idx, pawn_idx, s, _tile_h, _yard_elev, _lounge_enabled, _home_step_rise)
		var dx: float = dst.x - cur_pos.x
		var dz: float = dst.z - cur_pos.z
		var step_dist: float = sqrt(dx * dx + dz * dz)
		var target_yaw: float = cur_yaw
		if step_dist > 0.01:
			var raw_yaw: float = atan2(dx, dz)
			target_yaw = cur_yaw + angle_difference(cur_yaw, raw_yaw)
		var hop_h: float = 0.42 if step_dist < 2.2 else 0.72
		var mid: Vector3 = cur_pos.lerp(dst, 0.5) + Vector3(0.0, hop_h, 0.0)
		tw.tween_property(pnode, "position", mid, 0.10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if absf(target_yaw - cur_yaw) > 0.005:
			tw.parallel().tween_property(pnode, "rotation:y", target_yaw, 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(pnode, "position", dst, 0.10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		var cap_s: int = s
		tw.tween_callback(func():
			_pulse_tile(team_idx, cap_s)
			_play_sfx("ludo_step", -1.0)
		)
		cur_pos = dst
		cur_yaw = target_yaw

	var final_st: int = int(path_steps[path_steps.size() - 1])
	pw["steps"] = final_st
	tw.finished.connect(func():
		if is_inside_tree():
			_after_move_landed(team_idx, pawn_idx, final_st, roll)
	)

func _after_move_landed(team_idx: int, _pawn_idx: int, final_st: int, roll: int) -> void:
	var pd: Dictionary = _players[team_idx] as Dictionary
	var bonus_turn: bool = (_bonus_on_six and roll == 6)

	# Cek makan pion lawan di petak keliling non-bintang
	if final_st >= 0 and final_st <= 50:
		var g_idx: int = (int(LudoBoardBuilder.START_TRACK_INDEX[team_idx]) + final_st) % 52
		if not _safe_stars.has(g_idx):
			for other_t in _active_teams:
				if int(other_t) == team_idx:
					continue
				var olist: Array = _pawns[other_t] as Array
				for opi in range(olist.size()):
					var opw: Dictionary = olist[opi] as Dictionary
					var ost: int = int(opw["steps"])
					if ost >= 0 and ost <= 50:
						var og: int = (int(LudoBoardBuilder.START_TRACK_INDEX[int(other_t)]) + ost) % 52
						if og == g_idx:
							opw["steps"] = -1
							var home_p: Vector3 = LudoBoardBuilder.pawn_world_pos(int(other_t), opi, -1, _tile_h, _yard_elev, _lounge_enabled, _home_step_rise)
							var onode: Node3D = opw["node"] as Node3D
							onode.rotation.x = 0.0
							onode.rotation.z = 0.0
							var arc_mid: Vector3 = onode.position.lerp(home_p, 0.5) + Vector3(0.0, 3.2, 0.0)
							var rtw := create_tween()
							rtw.tween_property(onode, "position", arc_mid, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
							rtw.parallel().tween_property(onode, "rotation:y", onode.rotation.y + TAU * 1.5, 0.44)
							rtw.tween_property(onode, "position", home_p, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
							rtw.tween_property(onode, "rotation:y", atan2(-home_p.x, -home_p.z), 0.14)
							pd["stars"] = int(pd["stars"]) + 10
							pd["captures"] = int(pd["captures"]) + 1
							_play_sfx("ludo_kill", 2.0)
							if _bonus_on_capture:
								bonus_turn = true
							_set_chat("💥 %s memakan pion %s! (+10 ★ & bonus lempar!)" % [String(pd["name"]), String((_players[other_t] as Dictionary)["name"])])

	# Cek pion masuk Mahkota Emas Tengah
	if final_st >= 56:
		pd["finished"] = int(pd["finished"]) + 1
		_play_sfx("victory", 1.5)
		pd["stars"] = int(pd["stars"]) + 25
		bonus_turn = true
		_set_chat("👑 Pion %s mencapai Mahkota Emas! (+25 ★)" % String(pd["name"]))
		if int(pd["finished"]) >= _pawns_per_player:
			_on_team_finished(team_idx)
			return

	_refresh_hud()
	if bonus_turn:
		_begin_turn()
	else:
		_consec_six = 0
		_advance_turn()

func _play_sfx(sfx_name: String, vol_db: float = 0.0) -> void:
	if _sfx_owner != null and _sfx_owner.has_method("play_sfx"):
		_sfx_owner.call("play_sfx", sfx_name, vol_db)

func _pulse_tile(team_idx: int, step_idx: int) -> void:
	var tile_n: MeshInstance3D = null
	if step_idx >= 0 and step_idx <= 50:
		var g_idx: int = (int(LudoBoardBuilder.START_TRACK_INDEX[team_idx]) + step_idx) % 52
		tile_n = _track_tiles.get(g_idx, null) as MeshInstance3D
	elif step_idx >= 51 and step_idx <= 55:
		var l_arr: Array = _home_tiles.get(team_idx, []) as Array
		var hi: int = step_idx - 51
		if hi >= 0 and hi < l_arr.size():
			tile_n = l_arr[hi] as MeshInstance3D
	if tile_n == null or not is_instance_valid(tile_n):
		return
	var base_y: float = float(tile_n.get_meta("base_y", tile_n.position.y))
	if not tile_n.has_meta("base_y"):
		tile_n.set_meta("base_y", base_y)
	var ttw := create_tween()
	ttw.tween_property(tile_n, "position:y", base_y - 0.06, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ttw.tween_property(tile_n, "position:y", base_y, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _team_done(t: int) -> bool:
	var pd: Dictionary = _players.get(t, {}) as Dictionary
	return int(pd.get("finished", 0)) >= _pawns_per_player

func _advance_turn() -> void:
	_consec_six = 0   # hitungan 6 beruntun milik satu pemain — jangan terbawa ke tim berikutnya (mis. 6 tapi tak bisa jalan / finis)
	# Lewati tim yang semua pionnya sudah finis
	for _i in range(_active_teams.size()):
		_turn_ptr = (_turn_ptr + 1) % _active_teams.size()
		if not _team_done(_current_team()):
			break
	_begin_turn()

# Simpan hasil ranking (termasuk peringkat AI) bila belum; aman dipanggil berulang
func _request_exit() -> void:
	if _human_done_prompted:
		_record_ranking_once()
	exit_requested.emit()

func _request_restart() -> void:
	if _human_done_prompted:
		_record_ranking_once()
	restart_requested.emit()

# Satu tim menyelesaikan semua pionnya: permainan terus berlanjut sampai tinggal satu tim tersisa
func _on_team_finished(team_idx: int) -> void:
	if not _finish_order.has(team_idx):
		_finish_order.append(team_idx)
	var place: int = _finish_order.size()
	var pname: String = String((_players[team_idx] as Dictionary)["name"])
	_set_chat("🏁 %s finis di peringkat #%d!" % [pname, place])
	var remaining: int = 0
	for t in _active_teams:
		if not _team_done(int(t)):
			remaining += 1
	if remaining <= 1:
		_finish_game(int(_finish_order[0]))
		return
	_refresh_hud()
	if team_idx == _human_team and not _human_done_prompted:
		_human_done_prompted = true
		_show_human_finished_modal(place)
		if _is_online_mabar():
			_advance_turn()
		return
	_advance_turn()

func _show_human_finished_modal(place: int) -> void:
	if _hud_layer == null:
		_advance_turn()
		return
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.03, 0.09, 0.66)
	_hud_layer.add_child(dim)
	_finish_prompt = dim
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(cc)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(470, 240)
	card.add_theme_stylebox_override("panel", _panel_sb(Color(0.04, 0.10, 0.24, 0.97), GOLD if place == 1 else NEON, 18, 18))
	cc.add_child(card)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)
	vb.add_child(UiTheme.label("🏁 KAMU FINIS DI PERINGKAT #%d!" % place, 24, GOLD if place == 1 else NEON, 6))
	vb.add_child(UiTheme.label("Pertandingan berlanjut sampai peringkat lainnya ditentukan. Hasil ranking tetap dihitung untuk semua pemain.", 13, Color(0.90, 0.96, 1.0), 3))
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 10)
	vb.add_child(btn_row)
	var watch_b := LobbyKit.cta("NONTON", Color(0.16, 0.62, 0.98), 52.0, 16)
	watch_b.custom_minimum_size = Vector2(140, 50)
	watch_b.pressed.connect(func():
		if _finish_prompt != null and is_instance_valid(_finish_prompt):
			_finish_prompt.queue_free()
		_finish_prompt = null
		if not _is_online_mabar():
			_advance_turn()
	)
	btn_row.add_child(watch_b)
	var replay_b := LobbyKit.cta("MAIN LAGI", Color(0.14, 0.86, 0.48), 52.0, 16)
	replay_b.custom_minimum_size = Vector2(140, 50)
	replay_b.pressed.connect(func(): _request_restart())
	btn_row.add_child(replay_b)
	var home_b := LobbyKit.hex_btn("LOBI", NEON, 15, Vector2(120, 50))
	home_b.pressed.connect(func(): _request_exit())
	btn_row.add_child(home_b)

func _team_total_steps(ti: int) -> int:
	var total: int = 0
	for pw_v in (_pawns.get(ti, []) as Array):
		var st: int = int((pw_v as Dictionary).get("steps", -1))
		if st > 0:
			total += st
	return total

func _compute_ludo_placements(_winner_t: int = -1) -> Dictionary:
	# Peringkat: urutan finis lebih dulu, sisanya diurutkan menurut kemajuan (pion selesai, total langkah, makan, bintang)
	var placements: Dictionary = {}
	var rank: int = 1
	for ft in _finish_order:
		placements[int(ft)] = rank
		rank += 1
	var rest: Array = []
	for ti in _active_teams:
		if not placements.has(int(ti)):
			rest.append(int(ti))
	rest.sort_custom(func(a: int, b: int) -> bool:
		var pa: Dictionary = _players.get(a, {}) as Dictionary
		var pb: Dictionary = _players.get(b, {}) as Dictionary
		var fa: int = int(pa.get("finished", 0))
		var fb: int = int(pb.get("finished", 0))
		if fa != fb:
			return fa > fb
		var sa: int = _team_total_steps(a)
		var sb: int = _team_total_steps(b)
		if sa != sb:
			return sa > sb
		var ca: int = int(pa.get("captures", 0))
		var cb: int = int(pb.get("captures", 0))
		if ca != cb:
			return ca > cb
		return int(pa.get("stars", 0)) > int(pb.get("stars", 0))
	)
	for ti in rest:
		placements[int(ti)] = rank
		rank += 1
	return placements

func _finish_game(winner_t: int) -> void:
	var analytics_node: Node = get_node_or_null("/root/Analytics")
	if analytics_node != null:
		var dur_s: int = int((Time.get_ticks_msec() - _match_start_ms) / 1000.0)
		analytics_node.call("log_event", "ludo_match_end", {
			"board_id": _board_id,
			"difficulty": _difficulty,
			"is_mabar": _sync.is_online(),
			"duration_s": dur_s,
			"result": "win" if winner_t == _human_team else "lose",
		})

	_roll_countdown_active = false
	_pick_countdown_active = false
	if _roll_btn != null:
		_roll_btn.timer_ratio = -1.0
		_roll_btn.queue_redraw()
	_phase = "game_over"
	_winner_team = winner_t
	_clear_pawn_highlights()
	if _pawn_bar != null:
		_pawn_bar.visible = false
	var placements_map: Dictionary = _compute_ludo_placements(winner_t)
	if _sync.is_host():
		var ordered_end: Array = []
		for r in range(1, _active_teams.size() + 1):
			for ti_k in placements_map.keys():
				if int(placements_map[ti_k]) == r:
					ordered_end.append(int(ti_k))
		if not ordered_end.is_empty():
			_sync.broadcast_end(ordered_end)
	var human_place: int = int(placements_map.get(_human_team, _active_teams.size()))
	var human_won: bool = (human_place == 1)
	var hpd: Dictionary = _players[_human_team] as Dictionary
	var wpd: Dictionary = _players[winner_t] as Dictionary
	if _finish_prompt != null and is_instance_valid(_finish_prompt):
		_finish_prompt.queue_free()
		_finish_prompt = null

	_refresh_hud()
	_record_ranking_once()

	_show_victory_modal(human_won, String(wpd["name"]), int(hpd["stars"]), int(hpd["captures"]), human_place)

func _record_ranking_once() -> void:
	if _recorded:
		return
	_recorded = true
	_last_match_reward = {}
	var placements_map: Dictionary = _compute_ludo_placements()
	var human_place: int = int(placements_map.get(_human_team, _active_teams.size()))
	var human_won: bool = (human_place == 1)
	var hpd: Dictionary = _players[_human_team] as Dictionary
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and rc.has_method("record_match_result"):
		var dur_s: int = maxi(1, int((Time.get_ticks_msec() - _match_start_ms) / 1000))
		var ai_participants: Array = []
		var rivals_arr: Array = []
		for ti in _active_teams:
			if int(ti) == _human_team:
				continue
			var apd: Dictionary = _players.get(ti, {}) as Dictionary
			var ad: Dictionary = _match_ai_teams.get(ti, {}) as Dictionary
			var ai_pid: String = String(ad.get("player_id", apd.get("player_id", ""))).strip_edges()
			if ai_pid == "":
				continue
			var ai_nick: String = String(ad.get("nickname", apd.get("name", ai_pid)))
			var ai_place: int = int(placements_map.get(ti, _active_teams.size()))
			var ai_won: bool = (ai_place == 1)
			ai_participants.append({
				"player_id": ai_pid,
				"nickname": ai_nick,
				"team": int(ti),
				"color_idx": int(ti),
				"won": ai_won,
				"placement": ai_place,
				"kills": int(apd.get("captures", 0)),
				"bases_destroyed": int(apd.get("finished", 0)),
			})
			rivals_arr.append({
				"opponent_id": ai_pid,
				"opponent_name": ai_nick,
				"won": human_won,
				"kills_on_opp": 0,
				"deaths_by_opp": 0,
			})
		var pid_str: String = String(rc.get("player_id")) if ("player_id" in rc) else "local"
		var m_id: String = _sync.make_match_id(pid_str) if (_sync != null and _sync.match_token() != "") else ("%s-ludo-%d" % [pid_str, Time.get_ticks_msec()])
		var res_v: Variant = rc.call("record_match_result", {
			"match_id": m_id,
			"won": human_won,
			"mode": "ludo",
			"map_id": _board_id,
			"difficulty": _difficulty,
			"kills": int(hpd["captures"]),
			"bases_destroyed": int(hpd["finished"]),
			"objectives": int(hpd["finished"]),
			"placement": human_place,
			"mvp": human_won,
			"duration_s": dur_s,
			"xp_delta": 40 if human_won else 15,
			"rivals": rivals_arr,
			"ai_participants": ai_participants,
			"human_team_color": _human_team,
		})
		if res_v is Dictionary:
			_last_match_reward = res_v as Dictionary

func _show_victory_modal(human_won: bool, winner_name: String, stars: int, caps: int, placement: int = 1) -> void:
	if _hud_layer == null:
		return
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.03, 0.09, 0.72)
	_hud_layer.add_child(dim)
	_victory_panel = dim

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(cc)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(440, 250)
	card.add_theme_stylebox_override("panel", _panel_sb(Color(0.04, 0.10, 0.24, 0.97), GOLD if human_won else NEON, 18, 18))
	cc.add_child(card)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	vb.add_child(UiTheme.label("👑 KEMENANGAN LUDO 3D!" if human_won else "PERTANDINGAN SELESAI", 26, GOLD if human_won else NEON, 6))
	vb.add_child(UiTheme.label("Pemenang: %s  ·  Peringkat #%d  ·  ★ %d  ·  Makan: %d" % [winner_name, placement, stars, caps], 14, Color(0.90, 0.96, 1.0), 3))
	if not _last_match_reward.is_empty():
		var rp_d: int = int(_last_match_reward.get("rp_delta", 0))
		var xp_d: int = int(_last_match_reward.get("xp_delta", 0))
		var vp_d: int = int(_last_match_reward.get("vp_delta", 0))
		var tier_s: String = String(_last_match_reward.get("tier", ""))
		var rp_sign: String = "+" if rp_d >= 0 else ""
		var rew_txt: String = "Rank: %s%d LP  ·  +%d XP  ·  +%d VP%s" % [rp_sign, rp_d, xp_d, vp_d, ("  ·  " + tier_s) if tier_s != "" else ""]
		vb.add_child(UiTheme.label(rew_txt, 13, GOLD if rp_d >= 0 else Color(1.0, 0.56, 0.56), 2))

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	vb.add_child(btn_row)

	var replay_b := LobbyKit.cta("MAIN LAGI", Color(0.14, 0.86, 0.48), 52.0, 17)
	replay_b.custom_minimum_size = Vector2(174, 50)
	replay_b.pressed.connect(func(): _request_restart())
	btn_row.add_child(replay_b)

	var home_b := LobbyKit.hex_btn("LOBI UTAMA", NEON, 16, Vector2(174, 50))
	home_b.pressed.connect(func(): _request_exit())
	btn_row.add_child(home_b)

func _pump_sync_packets() -> void:
	for _step in range(4):
		if _phase == "game_over":
			return
		var pkt: Dictionary = _sync.pop_packet(_phase)
		if pkt.is_empty():
			return
		var t: String = String(pkt.get("t", ""))
		match t:
			"ludo_roll_req":
				if _sync.is_host() and _phase == "wait_roll":
					var tm: int = int(pkt.get("team", -1))
					if tm == _current_team() and not bool((_players.get(tm, {}) as Dictionary).get("is_ai", true)):
						_do_roll()
						return
			"ludo_roll":
				if _sync.is_guest() and _phase == "wait_roll":
					var tm: int = int(pkt.get("team", -1))
					var rv: int = int(pkt.get("val", 0))
					if tm == _current_team() and rv >= 1 and rv <= 6:
						_do_roll(rv)
						return
			"ludo_pick_req":
				if _sync.is_host() and _phase == "choose_pawn":
					var tm: int = int(pkt.get("team", -1))
					var pw: int = int(pkt.get("pawn", -1))
					if tm == _current_team() and _movable_pawns.has(pw):
						_pick_countdown_active = false
						_sync.broadcast_pick(tm, pw)
						_execute_move(tm, pw, _dice_val)
						return
			"ludo_pick":
				if _sync.is_guest() and _phase == "choose_pawn":
					var tm: int = int(pkt.get("team", -1))
					var pw: int = int(pkt.get("pawn", -1))
					if tm == _current_team() and _movable_pawns.has(pw):
						_pick_countdown_active = false
						_sync.pending_pick_req = false
						_execute_move(tm, pw, _dice_val)
						return
			"ludo_ai":
				var tm: int = int(pkt.get("team", -1))
				_apply_team_ai_takeover(tm, false)
			"ludo_end":
				var pl = pkt.get("placements", [])
				if pl is Array and not (pl as Array).is_empty():
					_sync.remote_end_placements = (pl as Array).duplicate()
					if _phase != "game_over":
						_finish_game(int((pl as Array)[0]))
						return

func _apply_team_ai_takeover(team_idx: int, schedule_if_active: bool) -> void:
	if not _players.has(team_idx):
		return
	_sync.mark_team_ai(team_idx)
	var pd: Dictionary = _players[team_idx] as Dictionary
	pd["is_ai"] = true
	var nm: String = String(pd.get("name", "Pemain"))
	if not nm.ends_with(" (AI)"):
		pd["name"] = nm + " (AI)"
	_set_chat("⚡ %s keluar — diambil alih AI!" % nm)
	_refresh_hud()
	if schedule_if_active and _sync.can_run_authority() and _current_team() == team_idx:
		if _phase == "wait_roll":
			_roll_countdown_active = false
			get_tree().create_timer(0.65).timeout.connect(func():
				if is_inside_tree() and _phase == "wait_roll" and _current_team() == team_idx:
					_do_roll()
			)
		elif _phase == "choose_pawn" and not _movable_pawns.is_empty():
			_pick_countdown_active = false
			var chosen: int = _ai_choose_pawn(team_idx, _movable_pawns, _dice_val)
			get_tree().create_timer(0.45).timeout.connect(func():
				if is_inside_tree() and _phase == "choose_pawn" and _current_team() == team_idx:
					if _sync.is_host():
						_sync.broadcast_pick(team_idx, chosen)
					_execute_move(team_idx, chosen, _dice_val)
			)

func _on_sync_peer_left(team_idx: int, _peer_name: String) -> void:
	_apply_team_ai_takeover(team_idx, true)

func _on_sync_connection_lost() -> void:
	if _phase == "game_over":
		return
	for ti in _active_teams:
		var t_i: int = int(ti)
		if t_i != _human_team and _players.has(t_i):
			(_players[t_i] as Dictionary)["is_ai"] = true
	_set_chat("⚠ Koneksi Mabar terputus — permainan dilanjutkan lokal bersama AI.")
	_refresh_hud()
	var cur_t: int = _current_team()
	if cur_t != _human_team:
		if _phase == "wait_roll":
			get_tree().create_timer(0.65).timeout.connect(func():
				if is_inside_tree() and _phase == "wait_roll" and _current_team() == cur_t:
					_do_roll()
			)
		elif _phase == "choose_pawn" and not _movable_pawns.is_empty():
			var chosen: int = _ai_choose_pawn(cur_t, _movable_pawns, _dice_val)
			get_tree().create_timer(0.45).timeout.connect(func():
				if is_inside_tree() and _phase == "choose_pawn" and _current_team() == cur_t:
					_execute_move(cur_t, chosen, _dice_val)
			)

func _process(delta: float) -> void:
	_anim_t += delta
	if _is_online_mabar():
		_pump_sync_packets()
	if _crown_node != null:
		_crown_node.rotate_y(delta * 1.1)
		_crown_node.position.y = _crown_base_y + sin(_anim_t * 2.6) * 0.06

	# Animasi pusaran Blackhole Portal tengah
	if not _blackhole.is_empty():
		var r_in: Node3D = _blackhole.get("ring_in", null) as Node3D
		var r_out: Node3D = _blackhole.get("ring_out", null) as Node3D
		var motes: Node3D = _blackhole.get("motes", null) as Node3D
		if r_in != null:
			r_in.rotate_y(delta * 2.4)
		if r_out != null:
			r_out.rotate_y(-delta * 1.5)
		if motes != null:
			motes.rotate_y(delta * 1.9)

	# Animasi kibaran 4 bendera markas
	for yf_v in _yard_flags:
		var yf: Dictionary = yf_v as Dictionary
		var piv: Node3D = yf.get("pivot", null) as Node3D
		if piv != null:
			piv.rotation.y = sin(_anim_t * 3.6 + float(yf.get("phase", 0.0))) * 0.18

	# Lampu neon lantai & bingkai homebase menyala berdenyut saat giliran tim aktif
	if not _yard_neons.is_empty():
		var active_t: int = _current_team() if _phase != "game_over" else -1
		var neon_pulse: float = 0.5 + 0.5 * sin(_anim_t * 5.8)
		for ti_k in _yard_neons.keys():
			var yn: Dictionary = _yard_neons[ti_k] as Dictionary
			var rim_m: StandardMaterial3D = yn.get("rim_mat", null) as StandardMaterial3D
			var flr_m: StandardMaterial3D = yn.get("floor_mat", null) as StandardMaterial3D
			var tc: Color = yn.get("color", NEON) as Color
			var is_turn_yard: bool = (int(ti_k) == active_t)
			if rim_m != null:
				if is_turn_yard:
					rim_m.emission = tc.lightened(0.48)
					rim_m.emission_energy_multiplier = lerpf(1.35, 2.75, neon_pulse)
				else:
					rim_m.emission = Color(0.95, 0.97, 1.0)
					rim_m.emission_energy_multiplier = 0.08
			if flr_m != null:
				if is_turn_yard:
					flr_m.emission = tc.lightened(0.25)
					flr_m.emission_energy_multiplier = lerpf(0.30, 0.76, neon_pulse)
				else:
					flr_m.emission = tc.darkened(0.06)
					flr_m.emission_energy_multiplier = 0.04

	# Timer 10 detik pada tombol ROLL saat giliran pemain manual — lewat 10 detik otomatis kocok dadu (otoritatif di Host)
	if _roll_countdown_active and _phase == "wait_roll" and not _players.is_empty():
		var cur_rt: int = _current_team()
		var cur_pd: Dictionary = _players.get(cur_rt, {}) as Dictionary
		if not bool(cur_pd.get("is_ai", true)):
			_roll_countdown = maxf(0.0, _roll_countdown - delta)
			var sec_left: int = int(ceilf(_roll_countdown))
			var is_local_r: bool = _is_local_turn(cur_rt)
			if is_local_r and _roll_btn != null:
				_roll_btn.timer_ratio = _roll_countdown / ROLL_TURN_TIMEOUT
				_roll_btn.timer_sec = sec_left
				_roll_btn.queue_redraw()
			if _dice_val_lbl != null:
				_dice_val_lbl.text = ("GILIRANMU · %ds" % sec_left) if is_local_r else ("GILIRAN %s · %ds" % [String(cur_pd.get("name", "")).to_upper(), sec_left])
			if _roll_countdown <= 0.0:
				_roll_countdown_active = false
				if _sync.can_run_authority():
					_set_chat("Waktu habis (10 dtk) — dadu dikocok otomatis!")
					_do_roll()
				elif is_local_r:
					_request_local_roll()

	# Timer 20 detik memilih pion — habis: pion dipilih otomatis (otoritatif di Host)
	if _pick_countdown_active and _phase == "choose_pawn" and not _movable_pawns.is_empty():
		var cur_pick_t: int = _current_team()
		var is_local_p: bool = _is_local_turn(cur_pick_t)
		_pick_countdown = maxf(0.0, _pick_countdown - delta)
		var pick_left: int = int(ceilf(_pick_countdown))
		if is_local_p and _roll_btn != null:
			_roll_btn.timer_ratio = _pick_countdown / PICK_TURN_TIMEOUT
			_roll_btn.timer_sec = pick_left
			_roll_btn.queue_redraw()
		if _dice_val_lbl != null:
			_dice_val_lbl.text = ("PILIH PION · %ds" % pick_left) if is_local_p else ("MENUNGGU %s · %ds" % [String((_players.get(cur_pick_t, {}) as Dictionary).get("name", "")).to_upper(), pick_left])
		if _pick_countdown <= 0.0:
			_pick_countdown_active = false
			if _sync.can_run_authority():
				var auto_pw: int = _ai_choose_pawn(cur_pick_t, _movable_pawns, _dice_val)
				_set_chat("Waktu pilih habis (20 dtk) — pion dipilih otomatis!")
				if _sync.is_host():
					_sync.broadcast_pick(cur_pick_t, auto_pw)
				_execute_move(cur_pick_t, auto_pw, _dice_val)
			elif is_local_p:
				_request_local_pick(cur_pick_t, _ai_choose_pawn(cur_pick_t, _movable_pawns, _dice_val))

	# Animasi uap kopi naik di teras kafe
	for sp_v in _steam_puffs:
		var sp: Dictionary = sp_v as Dictionary
		var pn: MeshInstance3D = sp.get("node", null) as MeshInstance3D
		if pn != null:
			var ph: float = fmod(_anim_t * 0.65 + float(sp.get("phase", 0.0)), 1.0)
			pn.position.y = float(sp.get("base_y", 0.68)) + ph * 0.42
			var s_sc: float = lerpf(0.65, 1.35, ph)
			pn.scale = Vector3(s_sc, s_sc, s_sc)
			var pmat: StandardMaterial3D = pn.material_override as StandardMaterial3D
			if pmat != null:
				pmat.albedo_color.a = sin(ph * PI) * 0.44

	# Animasi santai (goyang lembut) pion yang sudah finish ngopi di kursi
	if _lounge_enabled and _phase != "moving":
		for ti in _active_teams:
			for pw_v in (_pawns.get(ti, []) as Array):
				var pw: Dictionary = pw_v as Dictionary
				if int(pw["steps"]) >= 56:
					var pnode: Node3D = pw["node"] as Node3D
					if pnode != null:
						pnode.rotation.z = sin(_anim_t * 2.2 + float(ti) * 1.4) * 0.055

	# Animasi melayang (bobbing) untuk callout 1/2/3/4 di atas Buddy saat fase pilih pion
	if _phase == "choose_pawn":
		var cur_t: int = _current_team()
		var plist: Array = _pawns.get(cur_t, [])
		for pi in range(plist.size()):
			var pw: Dictionary = plist[pi] as Dictionary
			var co: Node3D = pw.get("callout", null) as Node3D
			if co != null and co.visible:
				co.position.y = 1.88 + sin(_anim_t * 6.0 + float(pi) * 1.1) * 0.14
				var arr: MeshInstance3D = pw.get("callout_arrow", null) as MeshInstance3D
				if arr != null:
					arr.rotate_y(delta * 3.0)

	# Animasi cincin tumbukan pantulan dadu
	if _dice_impact_t > 0.0 and _dice_impact_ring != null:
		_dice_impact_t = maxf(0.0, _dice_impact_t - delta)
		var k: float = 1.0 - (_dice_impact_t / 0.32)
		var sc: float = lerpf(0.60, 2.25, k)
		_dice_impact_ring.scale = Vector3(sc, 1.0, sc)
		var imat: StandardMaterial3D = _dice_impact_ring.material_override as StandardMaterial3D
		if imat != null:
			imat.albedo_color.a = 1.0 - k
		if _dice_impact_t <= 0.0:
			_dice_impact_ring.visible = false

	# Animasi cincin siap-ketuk saat giliran pemain
	if _dice_ready_ring != null:
		var show_ready: bool = (_phase == "wait_roll" and (_dice_state == "hover" or _dice_state == "lifting") and _is_local_turn(_current_team()) and not _sync.pending_roll_req)
		_dice_ready_ring.visible = show_ready
		if show_ready:
			var pulse: float = 1.0 + sin(_anim_t * 5.0) * 0.10
			_dice_ready_ring.scale = Vector3(pulse, 1.0, pulse)
			_dice_ready_ring.rotate_y(delta * 1.8)
			if _dice_node != null:
				_dice_ready_ring.position = Vector3(_dice_node.position.x, _dice_node.position.y - 0.92, _dice_node.position.z)

	if _dice_node == null:
		return

	if _phase == "rolling":
		if _dice_state == "falling":
			# Gravitasi jatuh dari atas ke permukaan papan + pantulan
			_dice_vel.y -= 36.0 * delta
			_dice_node.position += _dice_vel * delta
			_dice_node.position.x = clampf(_dice_node.position.x, -4.8, 4.8)
			_dice_node.position.z = clampf(_dice_node.position.z, -4.8, 4.8)
			_dice_node.rotate_x(_dice_ang_vel.x * delta)
			_dice_node.rotate_y(_dice_ang_vel.y * delta)
			_dice_node.rotate_z(_dice_ang_vel.z * delta)

			if _dice_node.position.y <= _dice_floor_y:
				_dice_node.position.y = _dice_floor_y
				_dice_bounces += 1
				_play_sfx("ludo_dice_bounce", -1.0 - float(_dice_bounces - 1) * 2.5)
				_trigger_dice_impact(_dice_node.position)
				if _dice_bounces >= 3 or absf(_dice_vel.y) < 3.2:
					_dice_state = "settling"
					_dice_settle_t = 0.0
					_dice_start_rot = _dice_node.basis.get_rotation_quaternion()
					var target_deg: Vector3 = LudoBoardBuilder.dice_rotation_for_value(_dice_val)
					_dice_target_rot = Basis.from_euler(Vector3(deg_to_rad(target_deg.x), deg_to_rad(target_deg.y), deg_to_rad(target_deg.z))).get_rotation_quaternion()
				else:
					_dice_vel.y = absf(_dice_vel.y) * 0.48
					_dice_vel.x *= 0.56
					_dice_vel.z *= 0.56
					_dice_ang_vel *= 0.58
		elif _dice_state == "settling":
			_dice_settle_t += delta / 0.16
			var t_clamped: float = clampf(_dice_settle_t, 0.0, 1.0)
			_dice_node.basis = Basis(_dice_start_rot.slerp(_dice_target_rot, t_clamped))
			_dice_node.position.y = _dice_floor_y + sin(t_clamped * PI) * 0.18
			if t_clamped >= 1.0:
				_dice_node.basis = Basis(_dice_target_rot)
				_dice_node.position.y = _dice_floor_y
				_dice_state = "landed"
				_on_roll_finished()
	elif _dice_state == "hover":
		_dice_node.position.y = _dice_hover_pos.y + sin(_anim_t * 2.8) * 0.18
		_dice_node.rotate_y(delta * 0.65)
