extends Node3D
# LudoMode.gd — Gameplay Ludo 3D modular berbasis JSON (papan bawaan & DLC).
# Mendukung 2P (1v1 diagonal) atau 4P (1 manusia vs 3 AI), dadu 3D animasi lempar,
# pion Cup Tip 3D, tap 3D raycast + tombol cepat pion, minimap 2D live, & RankingClient.

const UiTheme = preload("res://scripts/UiTheme.gd")
const LobbyKit = preload("res://scripts/LobbyKit.gd")
const ToonKit = preload("res://scripts/ToonKit.gd")
const ToonStyle = preload("res://scripts/ToonStyle.gd")
const TeamColors = preload("res://scripts/TeamColors.gd")
const PlayerProfile = preload("res://scripts/PlayerProfile.gd")
const LudoCatalog = preload("res://modes/ludo/LudoCatalog.gd")
const LudoEmoteCatalog = preload("res://modes/ludo/LudoEmoteCatalog.gd")
const LudoVfx = preload("res://modes/ludo/LudoVfx.gd")
const LudoBoardBuilder = preload("res://modes/ludo/LudoBoardBuilder.gd")
const LudoSyncScript = preload("res://modes/ludo/LudoSync.gd")
const AvatarCatalog = preload("res://scripts/AvatarCatalog.gd")
const PawnCatalog = preload("res://scripts/PawnCatalog.gd")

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
var _ai_team_diff: Dictionary = {}   # team_idx -> "normal" | "hard" (selalu 1 Hard acak + sisanya Normal; takeover = Hard)
var _player_count: int = 4
var _pawns_per_player: int = 4
var _human_team: int = 0
var _active_teams: Array = [0, 1, 2, 3]
var _is_local_pvp: bool = false
var _local_pvp_human_count: int = 1
var _local_slot_roles: Dictionary = {} # ludo_team (0..3) -> "player" | "ai" | "off"
var _local_slot_names: Dictionary = {} # ludo_team (0..3) -> String

var _tile_h: float = 0.22
var _team_colors: Array = []
var _safe_stars: Array = []
var _bonus_on_six: bool = true
var _bonus_on_capture: bool = true
var _max_six_chain: int = 3
var _blockade: bool = false
var _gameplay_mode: String = "classic" # classic | powerup | reverse | meteor | skill_card | king_crown
var _turn_counter: int = 0
var _reverse_dir: int = 1              # +1 normal, -1 terbalik (mode reverse)
var _mode_props_root: Node3D = null
var _powerup_boxes: Dictionary = {}    # g_idx -> Node3D
var _shield_turns: Dictionary = {}     # "t_p" -> int sisa giliran kebal
var _reverse_portals: Array = [4, 17, 30, 43]
var _meteor_targets: Array = []        # Array[int] g_idx yang akan kena meteor giliran depan
var _meteor_markers: Array = []        # Array[Node3D]
var _ulti_charge: Dictionary = {}      # team_idx -> int (0..100)
var _king_crown_idx: int = 10          # g_idx posisi mahkota di papan (-1 jika sedang dibawa pion)
var _king_crown_holder: Array = []     # [team_idx, pawn_idx]
var _king_crown_pts: Dictionary = {}   # team_idx -> int (menang di 15 poin)
var _king_crown_mesh: Node3D = null
var _sfx_owner: Node = null
var _sync = LudoSyncScript.new()   # LM3-LM7: modul sinkronisasi Mabar (pasif 100% saat offline)

var _cam: Camera3D = null
const CAM_PITCH_MIN: float = deg_to_rad(22.0)
const CAM_PITCH_MAX: float = deg_to_rad(82.0)
const CAM_PITCH_DEFAULT: float = deg_to_rad(40.0)
const CAM_PITCH_TOP: float = deg_to_rad(81.0)
const CAM_DIST_MIN: float = 13.0
const CAM_DIST_MAX: float = 24.0
const CAM_DIST_DEFAULT: float = 19.75
const CAM_DIST_TOP: float = 21.75

const CAM_PREFS_PATH: String = "user://ludo_cam_prefs.cfg"

var _cam_top_mode: bool = false
var _auto_camera_enabled: bool = true # Opsi ON/OFF Smart Auto Camera (OFF = Kamera Normal sepenuhnya)
var _cam_manual_pitch_override: bool = false
var _cam_orbit_yaw: float = 0.0
var _cam_orbit_pitch: float = CAM_PITCH_DEFAULT
var _cam_orbit_dist: float = CAM_DIST_DEFAULT
var _cam_drag_active: bool = false
var _cam_drag_touch_id: int = -1
var _cam_drag_last_pos: Vector2 = Vector2.ZERO
var _cam_touches: Dictionary = {}
var _cam_pinch_prev_dist: float = 0.0
var _cam_cine_mode: String = "" # "" | "capture" | "victory"
var _cam_cine_weight: float = 0.0
var _cam_cine_target: Vector3 = Vector3.ZERO
var _cam_cine_dist: float = 11.2
var _cam_cine_pitch: float = deg_to_rad(34.0)
var _cam_cine_yaw_off: float = 0.0
var _cam_shake_amp: float = 0.0
var _cam_cine_tw: Tween = null
var _cam_turn_yaw_tw: Tween = null
var _cam_pose_tw: Tween = null
var _cam_turn_on_arrived: Callable = Callable()
var _turn_seq: int = 0
var _cine_banner: Control = null
var _victory_orbit_active: bool = false
var _victory_vfx_cd: float = 0.0
var _ludo_env: Environment = null
var _backdrop_quad: MeshInstance3D = null
var _backdrop_base_col: Color = Color(1, 1, 1)
var _backdrop_pulse_tw: Tween = null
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
var _team_dice_nodes: Dictionary = {}   # team_idx -> Node3D mesh dadu khusus tiap tim
var _team_dice_ids: Dictionary = {}     # team_idx -> dice_id unik tiap tim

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
var _team_pawn_ids: Dictionary = {} # team_idx -> pawn_id yang dipakai (untuk podium akhir)
var _recorded: bool = false
var _finish_order: Array = []          # urutan tim yang semua pionnya sudah finis (juara 1, 2, 3, ...)
var _human_done_prompted: bool = false # pemain manusia sudah finis & ditawari nonton / main lagi / lobi
var _finish_prompt: Control = null
var _match_ai_teams: Dictionary = {}   # team_idx -> Dictionary akun AI ranked dari RankingClient
var _last_match_reward: Dictionary = {}
var _victory_rew_lbl: Label = null
var _victory_standings_box: VBoxContainer = null

# HUD refs
var _hud_layer: CanvasLayer = null
var _exit_modal: Control = null
var _player_cards: Dictionary = {} # team_idx -> {panel, stars_l, avatar, dice, last_val}
var _res_star_lbl: Label = null
var _res_coin_lbl: Label = null
var _roll_btn: GlassCircleBtn = null
var _cam_btn: GlassCircleBtn = null
var _auto_cam_btn: Button = null
var _dice_val_lbl: Label = null
var _chat_lbl: Label = null
var _retaliate_btn: Button = null
var _retaliate_target: int = -1
var _retaliate_kind: String = "tomato"
var _retaliate_hide_ms: int = 0
var _emote_panel: PanelContainer = null
var _emote_cooldown_until: int = 0
var _emote_grid: GridContainer = null
var _action_grid: GridContainer = null
var _gift_grid: GridContainer = null
var _gift_target_box: VBoxContainer = null
var _gift_target_row: HBoxContainer = null
var _emote_tab_btns: Array = []
var _gift_target: int = -1
var _last_attacker_team: int = -1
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
var _dice_hover_pos: Vector3 = Vector3(0.0, 4.0, 0.0)
var _dice_floor_y: float = 1.44
var _dice_yard_surface_y: float = 0.80
var _dice_target_center: Vector3 = Vector3.ZERO
var _dice_settle_start_pos: Vector3 = Vector3.ZERO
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
		elif icon_kind == "audio" or icon_kind == "audio_muted":
			var spk := PackedVector2Array([
				fc + Vector2(-11.0, -5.0),
				fc + Vector2(-5.0, -5.0),
				fc + Vector2(2.0, -11.0),
				fc + Vector2(2.0, 11.0),
				fc + Vector2(-5.0, 5.0),
				fc + Vector2(-11.0, 5.0),
			])
			draw_colored_polygon(spk, fg)
			if icon_kind == "audio":
				draw_arc(fc + Vector2(2.0, 0.0), 6.5, deg_to_rad(-48.0), deg_to_rad(48.0), 12, fg, 2.4, true)
				draw_arc(fc + Vector2(2.0, 0.0), 11.5, deg_to_rad(-52.0), deg_to_rad(52.0), 14, fg, 2.4, true)
			else:
				var xc := Color(1.0, 0.36, 0.36, 0.96)
				draw_line(fc + Vector2(5.0, -6.0), fc + Vector2(13.0, 6.0), xc, 2.8, true)
				draw_line(fc + Vector2(13.0, -6.0), fc + Vector2(5.0, 6.0), xc, 2.8, true)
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
	var opts: Dictionary = (cfg["options"] as Dictionary) if (cfg.has("options") and cfg["options"] is Dictionary) else cfg
	_difficulty = "normal"
	_player_count = clampi(int(opts.get("player_count", 4)), 2, 4)
	_pawns_per_player = clampi(int(opts.get("pawns_per_player", 4)), 2, 4)
	_board_id = String(opts.get("board_id", String(opts.get("board_theme", LudoCatalog.DEFAULT_BOARD_ID))))
	_gameplay_mode = String(opts.get("gameplay_mode", "classic")).strip_edges().to_lower()
	if not (_gameplay_mode in ["classic", "powerup", "reverse", "meteor", "skill_card", "king_crown"]):
		_gameplay_mode = "classic"
	var prof_dice: String = PlayerProfile.dice_id()
	_dice_id = String(opts.get("dice_id", prof_dice)).strip_edges().to_lower()
	if _dice_id == "" or (_dice_id == "classic" and prof_dice != "" and prof_dice != "classic"):
		_dice_id = prof_dice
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
	var _analytics_mabar: bool = false
	_is_local_pvp = false
	_local_pvp_human_count = 1
	_local_slot_roles.clear()
	_local_slot_names.clear()
	if _sync.setup(mabar_cfg, TEAM_COLOR_TO_LUDO, mabar_node):
		_analytics_mabar = true
		if not _sync.peer_left_team.is_connected(_on_sync_peer_left):
			_sync.peer_left_team.connect(_on_sync_peer_left)
		if not _sync.connection_lost.is_connected(_on_sync_connection_lost):
			_sync.connection_lost.connect(_on_sync_connection_lost)
		if not _sync.peer_skin_received.is_connected(_on_sync_peer_skin):
			_sync.peer_skin_received.connect(_on_sync_peer_skin)
		if not _sync.peer_emote_received.is_connected(_on_sync_peer_emote):
			_sync.peer_emote_received.connect(_on_sync_peer_emote)
		if not _sync.peer_gmode_received.is_connected(_on_sync_peer_gmode):
			_sync.peer_gmode_received.connect(_on_sync_peer_gmode)
		_human_team = _sync.my_team()
		_active_teams = _sync.canonical_active_teams(_player_count)
	else:
		var lpvp_v: Variant = opts.get("local_pvp", {})
		var lpvp: Dictionary = (lpvp_v as Dictionary) if (lpvp_v is Dictionary) else {}
		if bool(lpvp.get("enabled", false)) and (lpvp.get("slots", null) is Dictionary):
			var raw_slots: Dictionary = lpvp["slots"] as Dictionary
			var active_raw: Array = []
			var human_teams: Array = []
			for ci in range(4):
				var ludo_ti: int = int(TEAM_COLOR_TO_LUDO[ci])
				var sd_v: Variant = raw_slots.get(ci, raw_slots.get(str(ci), {}))
				var sd: Dictionary = (sd_v as Dictionary) if (sd_v is Dictionary) else {}
				var role: String = String(sd.get("role", "off")).strip_edges().to_lower()
				if not (role in ["player", "ai", "off"]):
					role = "off"
				_local_slot_roles[ludo_ti] = role
				_local_slot_names[ludo_ti] = String(sd.get("name", "")).strip_edges()
			for lti in range(4):
				var r: String = String(_local_slot_roles.get(lti, "off"))
				if r != "off":
					active_raw.append(lti)
				if r == "player":
					human_teams.append(lti)
			if active_raw.size() >= 2 and not human_teams.is_empty():
				_is_local_pvp = true
				_local_pvp_human_count = human_teams.size()
				var pref_ludo: int = int(TEAM_COLOR_TO_LUDO[pc_idx])
				_human_team = pref_ludo if human_teams.has(pref_ludo) else int(human_teams[0])
				var start_i: int = active_raw.find(_human_team)
				_active_teams = []
				for k in range(active_raw.size()):
					_active_teams.append(int(active_raw[(start_i + k) % active_raw.size()]))
				_player_count = _active_teams.size()
		if not _is_local_pvp:
			_human_team = int(TEAM_COLOR_TO_LUDO[pc_idx])
			if _player_count == 2:
				_active_teams = [_human_team, (_human_team + 2) % 4]
			else:
				_active_teams = [_human_team, (_human_team + 1) % 4, (_human_team + 2) % 4, (_human_team + 3) % 4]
	var _an: Node = get_node_or_null("/root/Analytics")
	if _an == null:
		_an = get_node_or_null("/root/AnalyticsManager")
	if _an != null and _an.has_method("log_event"):
		_an.call("log_event", "match_start", {
			"map_id": _board_id,
			"mode": "mabar" if _analytics_mabar else ("local_pvp" if _is_local_pvp else "solo"),
			"gameplay_mode": _gameplay_mode,
			"player_count": _player_count,
			"map_bonus_rp": LudoCatalog.get_board_rank_bonus(_board_id),
			"dice_id": _dice_id,
			"flag_id": _flag_id,
		})

	_board_def = LudoCatalog.load_board(_board_id)
	# Muat aturan spesifik per papan dari JSON (fallback ke aturan Ludo klasik)
	var brules: Dictionary = _board_def.get("rules", {}) as Dictionary
	_bonus_on_six = bool(brules.get("bonus_on_six", true))
	_bonus_on_capture = bool(brules.get("bonus_on_capture", true))
	_max_six_chain = int(brules.get("max_six_chain", 3))
	_blockade = bool(brules.get("blockade", false))

	# Bendera kustom di markas pemain memakai pilihannya; tiap markas lawan mendapat gaya bendera variatif dari koleksi
	var team_flag_defs: Dictionary = {}
	var all_flags: Array = LudoCatalog.list_flag_ids()
	var opp_flags: Array = []
	for fid_v in all_flags:
		var fid_s: String = String(fid_v)
		if fid_s != _flag_id:
			opp_flags.append(fid_s)
	opp_flags.shuffle()
	var opp_fi: int = 0
	for ti_f in range(4):
		if ti_f == _human_team:
			team_flag_defs[ti_f] = LudoCatalog.load_flag_def(_flag_id)
		else:
			var pick_f: String = String(opp_flags[opp_fi % opp_flags.size()]) if not opp_flags.is_empty() else LudoCatalog.DEFAULT_FLAG_ID
			opp_fi += 1
			team_flag_defs[ti_f] = LudoCatalog.load_flag_def(pick_f)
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

	_load_auto_camera_pref()
	_setup_camera()
	_setup_dice()
	_setup_players_and_pawns()
	_init_gameplay_mode_props()
	_build_hud()

	_match_start_ms = Time.get_ticks_msec()
	_turn_ptr = 0
	_phase = "wait_roll"
	if _auto_camera_enabled:
		var init_cam_team: int = _current_team() if (_is_local_pvp and _local_pvp_human_count >= 2) else _human_team
		_rotate_camera_for_turn(init_cam_team, true)
	else:
		_cam_orbit_yaw = 0.0
		_cam_orbit_pitch = CAM_PITCH_DEFAULT
		_cam_orbit_dist = CAM_DIST_DEFAULT
		_cam_top_mode = false
		_apply_camera_pose()
	var gm_tag: String = "" if _gameplay_mode == "classic" else (" [%s]" % _gameplay_mode.to_upper())
	_set_chat("%s: Ayo main Ludo 3D%s di %s!" % [PlayerProfile.player_name(), gm_tag, String(_board_def.get("title", _board_id))])
	_refresh_hud()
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
	Engine.time_scale = 1.0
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
	var dlc_cfg: Node = get_node_or_null("/root/DlcManager")
	if dlc_cfg != null and dlc_cfg.has_method("get_gameplay_config"):
		var gcfg: Dictionary = dlc_cfg.call("get_gameplay_config") as Dictionary
		if bool(gcfg.get("has_override", false)):
			_cam.fov = clampf(float(gcfg.get("camera_fov", 42.0)), 34.0, 62.0)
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
		if _backdrop_quad != null and _backdrop_quad.material_override is StandardMaterial3D:
			_backdrop_base_col = (_backdrop_quad.material_override as StandardMaterial3D).albedo_color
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

func _pulse_backdrop(accent: Color, strength: float = 0.28) -> void:
	if _backdrop_quad == null or not (_backdrop_quad.material_override is StandardMaterial3D):
		return
	var mat: StandardMaterial3D = _backdrop_quad.material_override as StandardMaterial3D
	if _backdrop_pulse_tw != null and _backdrop_pulse_tw.is_valid():
		_backdrop_pulse_tw.kill()
	var flash: Color = _backdrop_base_col.lerp(accent.lightened(0.25), clampf(strength, 0.08, 0.55))
	_backdrop_pulse_tw = create_tween()
	_backdrop_pulse_tw.tween_property(mat, "albedo_color", flash, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_backdrop_pulse_tw.tween_property(mat, "albedo_color", _backdrop_base_col, 0.52).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _team_front_right_yaw(team_idx: int) -> float:
	# Posisikan basecamp + dadu standby tim aktif tepat di sudut DEPAN-KANAN kamera:
	# 0=Merah (-X,-Z) -> PI | 1=Biru (+X,-Z) -> +PI/2 | 2=Hijau (+X,+Z) -> 0 | 3=Kuning (-X,+Z) -> -PI/2
	match posmod(team_idx, 4):
		0:
			return PI
		1:
			return PI * 0.5
		2:
			return 0.0
		3:
			return -PI * 0.5
	return 0.0

func _cancel_turn_camera_rotate(fire_pending: bool = false) -> void:
	if _cam_turn_yaw_tw != null and _cam_turn_yaw_tw.is_valid():
		_cam_turn_yaw_tw.kill()
	_cam_turn_yaw_tw = null
	var pending_cb: Callable = _cam_turn_on_arrived
	_cam_turn_on_arrived = Callable()
	if fire_pending and pending_cb.is_valid():
		pending_cb.call()

func _rotate_camera_for_turn(team_idx: int, instant: bool = false, on_arrived: Callable = Callable()) -> void:
	_cancel_turn_camera_rotate(false)
	if _cam == null or _victory_orbit_active:
		if on_arrived.is_valid():
			on_arrived.call()
		return
	var target_yaw: float = _team_front_right_yaw(team_idx)
	var start_yaw: float = wrapf(_cam_orbit_yaw, -PI, PI)
	var delta_yaw: float = wrapf(target_yaw - start_yaw, -PI, PI)
	if instant or absf(delta_yaw) < 0.01:
		_cam_orbit_yaw = target_yaw
		_apply_camera_pose()
		if on_arrived.is_valid():
			on_arrived.call()
		return
	var end_yaw: float = start_yaw + delta_yaw
	# Rotasi lambat-halus (cooling): ~0.98s untuk 90°, ~1.50s untuk 180°, kurva SINE EASE_IN_OUT
	var dur: float = clampf(0.45 + (absf(delta_yaw) / PI) * 1.05, 0.55, 1.50)
	_cam_turn_on_arrived = on_arrived
	_cam_turn_yaw_tw = create_tween()
	_cam_turn_yaw_tw.tween_method(func(v: float):
		_cam_orbit_yaw = wrapf(v, -PI, PI)
		_apply_camera_pose()
	, start_yaw, end_yaw, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_cam_turn_yaw_tw.tween_callback(func():
		_cam_turn_yaw_tw = null
		_cam_orbit_yaw = target_yaw
		_apply_camera_pose()
		var cb: Callable = _cam_turn_on_arrived
		_cam_turn_on_arrived = Callable()
		if cb.is_valid():
			cb.call()
	)

func _cancel_camera_pose_tween() -> void:
	if _cam_pose_tw != null and _cam_pose_tw.is_valid():
		_cam_pose_tw.kill()
	_cam_pose_tw = null

func _tween_camera_pitch_dist(target_pitch: float, target_dist: float, dur: float = 0.78) -> void:
	if _cam == null or _victory_orbit_active:
		return
	var tp: float = clampf(target_pitch, CAM_PITCH_MIN, CAM_PITCH_MAX)
	var td: float = clampf(target_dist, CAM_DIST_MIN, CAM_DIST_MAX)
	if absf(tp - _cam_orbit_pitch) < 0.008 and absf(td - _cam_orbit_dist) < 0.08:
		return
	_cancel_camera_pose_tween()
	var sp: float = _cam_orbit_pitch
	var sd: float = _cam_orbit_dist
	_cam_pose_tw = create_tween()
	_cam_pose_tw.tween_method(func(t: float):
		_cam_orbit_pitch = lerpf(sp, tp, t)
		_cam_orbit_dist = lerpf(sd, td, t)
		_cam_top_mode = _cam_orbit_pitch >= deg_to_rad(72.0)
		_apply_camera_pose()
	, 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_cam_pose_tw.tween_callback(func():
		_cam_pose_tw = null
		_cam_orbit_pitch = tp
		_cam_orbit_dist = td
		_cam_top_mode = _cam_orbit_pitch >= deg_to_rad(72.0)
		_apply_camera_pose()
	)

func _load_auto_camera_pref() -> void:
	var cf := ConfigFile.new()
	if cf.load(CAM_PREFS_PATH) == OK:
		_auto_camera_enabled = bool(cf.get_value("camera", "auto_enabled", true))
	else:
		_auto_camera_enabled = true

func _save_auto_camera_pref() -> void:
	var cf := ConfigFile.new()
	cf.set_value("camera", "auto_enabled", _auto_camera_enabled)
	cf.save(CAM_PREFS_PATH)

func _should_auto_rotate_for_team(team_idx: int) -> bool:
	if not _auto_camera_enabled:
		return false
	if _is_local_pvp and _local_pvp_human_count >= 2:
		# Mabar 1 HP: hanya rotate halus antar pemain HUMAN (saat AI jalan kamera stabil)
		return _is_local_turn(team_idx)
	# Solo vs AI / Online 1 Human lokal: tetap stabil di sudut Human (tidak muter saat AI)
	return team_idx == _human_team and not _cam_manual_pitch_override

func _compute_adaptive_pitch_dist(for_choose_pawn: bool = false) -> Vector2:
	var board_out: int = 0
	var cur_out: int = 0
	var cur_t: int = _current_team() if not _active_teams.is_empty() else _human_team
	for ti_k in _pawns.keys():
		var ti: int = int(ti_k)
		var plist: Array = _pawns[ti_k] as Array
		for pw_v in plist:
			var st: int = int((pw_v as Dictionary).get("steps", -1))
			if st >= 0 and st < 56:
				board_out += 1
				if ti == cur_t:
					cur_out += 1
	if for_choose_pawn:
		return Vector2(deg_to_rad(62.0), 21.6)
	if board_out >= 4 or cur_out >= _pawns_per_player:
		return Vector2(deg_to_rad(56.0), 21.2)
	if board_out >= 2 or cur_out >= 2:
		return Vector2(deg_to_rad(48.0), 20.4)
	return Vector2(CAM_PITCH_DEFAULT, CAM_DIST_DEFAULT)

func _update_adaptive_camera(for_choose_pawn: bool = false) -> void:
	if _cam == null or _victory_orbit_active or not _auto_camera_enabled or _cam_top_mode or _cam_manual_pitch_override:
		return
	var pd: Vector2 = _compute_adaptive_pitch_dist(for_choose_pawn)
	_tween_camera_pitch_dist(pd.x, pd.y, 0.72 if for_choose_pawn else 0.88)

func _refresh_cam_mode_ui() -> void:
	if _cam_btn != null:
		_cam_btn.set_accent(GOLD if _cam_top_mode else NEON)
	if _auto_cam_btn != null:
		_auto_cam_btn.text = "AUTO CAM: ON" if _auto_camera_enabled else "AUTO CAM: OFF"
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.42, 0.36, 0.92) if _auto_camera_enabled else Color(0.14, 0.18, 0.28, 0.88)
		sb.border_color = Color(0.24, 0.96, 0.72, 0.95) if _auto_camera_enabled else Color(0.52, 0.60, 0.74, 0.70)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(18)
		sb.content_margin_left = 10; sb.content_margin_right = 10
		sb.content_margin_top = 4; sb.content_margin_bottom = 4
		for st_name in ["normal", "hover", "pressed", "focus"]:
			_auto_cam_btn.add_theme_stylebox_override(st_name, sb)
		var fg: Color = Color(0.92, 1.0, 0.96) if _auto_camera_enabled else Color(0.78, 0.84, 0.92)
		for col_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			_auto_cam_btn.add_theme_color_override(col_name, fg)

func _toggle_top_camera() -> void:
	_cam_top_mode = not _cam_top_mode
	_cam_manual_pitch_override = false
	_cancel_camera_pose_tween()
	var tp: float = CAM_PITCH_TOP if _cam_top_mode else CAM_PITCH_DEFAULT
	var td: float = CAM_DIST_TOP if _cam_top_mode else CAM_DIST_DEFAULT
	_tween_camera_pitch_dist(tp, td, 0.58)
	_refresh_cam_mode_ui()

func _toggle_auto_camera() -> void:
	_auto_camera_enabled = not _auto_camera_enabled
	_save_auto_camera_pref()
	_cam_manual_pitch_override = false
	if not _auto_camera_enabled:
		# Matikan auto-rotate & auto-elevate -> kembali ke kamera normal
		_cancel_turn_camera_rotate(true)
		_cancel_camera_pose_tween()
		var tp: float = CAM_PITCH_TOP if _cam_top_mode else CAM_PITCH_DEFAULT
		var td: float = CAM_DIST_TOP if _cam_top_mode else CAM_DIST_DEFAULT
		_tween_camera_pitch_dist(tp, td, 0.55)
		_set_chat("📷 Auto Kamera: OFF (Kamera Normal — bebas geser & zoom manual)")
	else:
		_cam_top_mode = false
		var focus_t: int = _current_team() if (_is_local_pvp and _local_pvp_human_count >= 2 and _is_local_turn(_current_team())) else _human_team
		_rotate_camera_for_turn(focus_t, false)
		_update_adaptive_camera(_phase == "choose_pawn" and _is_local_turn(_current_team()))
		_set_chat("✨ Auto Kamera: ON (Smart Adaptive aktif)")
	_refresh_cam_mode_ui()

func _apply_camera_pose() -> void:
	if _cam == null:
		return
	var base_pitch: float = clampf(_cam_orbit_pitch, CAM_PITCH_MIN, CAM_PITCH_MAX)
	var base_dist: float = clampf(_cam_orbit_dist, CAM_DIST_MIN, CAM_DIST_MAX)
	var t_top: float = clampf((base_pitch - CAM_PITCH_DEFAULT) / maxf(0.01, CAM_PITCH_TOP - CAM_PITCH_DEFAULT), 0.0, 1.0)
	var w: float = clampf(_cam_cine_weight, 0.0, 1.0)
	var pitch: float = lerpf(base_pitch, _cam_cine_pitch, w)
	var dist: float = lerpf(base_dist, _cam_cine_dist, w)
	var yaw: float = _cam_orbit_yaw + _cam_cine_yaw_off * w
	var fwd_bias: float = lerpf(0.25, 0.0, t_top)
	var base_target := Vector3(sin(yaw) * fwd_bias, lerpf(-0.25, 0.0, t_top), cos(yaw) * fwd_bias)
	var target: Vector3 = base_target.lerp(_cam_cine_target, w)
	var horiz_r: float = cos(pitch) * dist
	var height_y: float = sin(pitch) * dist
	var pos := target + Vector3(
		sin(yaw) * horiz_r,
		height_y,
		cos(yaw) * horiz_r
	)
	if _cam_shake_amp > 0.001:
		pos += Vector3(
			randf_range(-_cam_shake_amp, _cam_shake_amp),
			randf_range(-_cam_shake_amp * 0.7, _cam_shake_amp * 0.7),
			randf_range(-_cam_shake_amp, _cam_shake_amp)
		)
	_cam.position = pos
	_cam.look_at(target, Vector3.UP)
	if _cam_fill_light != null:
		_cam_fill_light.rotation = Vector3(-pitch * 0.8, yaw + deg_to_rad(18.0), 0.0)
	_fit_backdrop()

func _yard_dice_center(team_idx: int) -> Vector3:
	return LudoBoardBuilder.yard_center_world(team_idx, _tile_h, _yard_elev)

func _yard_hover_pos(team_idx: int) -> Vector3:
	var yc: Vector3 = _yard_dice_center(team_idx)
	return Vector3(yc.x, _dice_floor_y + 2.35, yc.z)

func _pick_team_dice_id(team_idx: int, used: Dictionary, all_dice: Array) -> String:
	# Preferensi gaya dadu yang serasi dengan warna benteng (0=Merah, 1=Biru, 2=Hijau, 3=Kuning)
	var prefs: Dictionary = {
		0: ["cyber_samurai", "plasma_vortex", "dragon_crimson", "ruby_emperor", "dadu_lava_emas", "amethyst_king"],
		1: ["quantum_core", "ion_thruster", "holo_prism", "cosmic_void", "cyber_neon", "sapphire_bolt", "crystal_ice", "arctic_nova"],
		2: ["matrix_cipher", "cryo_zero", "toxic_volt", "dadu_zamrud_rimba", "crystal_ice", "cyber_neon"],
		3: ["mecha_titanium", "solar_fusion", "omega_singularity", "royal_gold", "solar_star", "classic"],
	}
	var cands: Array = (prefs.get(team_idx, []) as Array).duplicate()
	cands.shuffle()
	for cid_v in cands:
		var cid: String = String(cid_v)
		if all_dice.has(cid) and not used.has(cid):
			return cid
	var rest: Array = []
	for cid_v in all_dice:
		var cid: String = String(cid_v)
		if not used.has(cid):
			rest.append(cid)
	if not rest.is_empty():
		rest.shuffle()
		return String(rest[0])
	return LudoCatalog.DEFAULT_DICE_ID

func _switch_dice_for_team(team_idx: int) -> void:
	if not _team_dice_nodes.has(team_idx):
		return
	var target: Node3D = _team_dice_nodes[team_idx] as Node3D
	if target == null or target == _dice_node:
		return
	var prev_pos: Vector3 = _dice_node.position if _dice_node != null else _yard_hover_pos(team_idx)
	var prev_quat: Quaternion = _dice_node.quaternion if _dice_node != null else Quaternion.IDENTITY
	for ti_k in _team_dice_nodes.keys():
		var dn: Node3D = _team_dice_nodes[ti_k] as Node3D
		if dn != null:
			dn.visible = (int(ti_k) == team_idx)
	target.position = prev_pos
	target.quaternion = prev_quat
	_dice_node = target

func _setup_dice() -> void:
	_dice_yard_surface_y = _tile_h + _yard_elev + 0.135
	_dice_floor_y = _dice_yard_surface_y + 0.645
	_dice_target_center = _yard_dice_center(0)
	_dice_hover_pos = _yard_hover_pos(0)
	_team_dice_nodes.clear()
	_team_dice_ids.clear()

	var prof_did: String = PlayerProfile.dice_id()
	if prof_did != "" and prof_did != "classic" and (_dice_id == "" or _dice_id == "classic"):
		_dice_id = prof_did
	var all_dice: Array = LudoCatalog.list_dice_ids()
	var used_dice: Dictionary = {_dice_id: true}
	for ti in range(4):
		var did: String = _dice_id if ti == _human_team else _pick_team_dice_id(ti, used_dice, all_dice)
		used_dice[did] = true
		_team_dice_ids[ti] = did
		var d_def: Dictionary = LudoCatalog.load_dice_def(did)
		if ti == _human_team and not d_def.has("texture"):
			var fallback_d: Dictionary = LudoCatalog.load_dice_def("classic")
			if fallback_d.has("texture"):
				d_def["texture"] = fallback_d["texture"]
		var dn: Node3D = LudoBoardBuilder.create_dice_mesh(d_def)
		dn.scale = Vector3(0.86, 0.86, 0.86)
		dn.position = _dice_hover_pos
		dn.visible = false
		add_child(dn)
		_team_dice_nodes[ti] = dn

	var init_t: int = _active_teams[0] if not _active_teams.is_empty() else 0
	_switch_dice_for_team(init_t)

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
	_ai_team_diff.clear()
	var rc_ai: Node = get_node_or_null("/root/RankingClient")
	var online_mabar: bool = _is_online_mabar()
	var ai_slots: Array = []
	for ti in _active_teams:
		var slot_is_ai: bool = (not _sync.is_team_human(int(ti))) if online_mabar else ((String(_local_slot_roles.get(int(ti), "ai")) == "ai") if _is_local_pvp else (int(ti) != _human_team))
		if slot_is_ai:
			ai_slots.append(ti)
	if not ai_slots.is_empty():
		# Selalu ada tepat 1 bot Hard (acak) dan sisanya Normal:
		# 3 bot -> 2 Normal + 1 Hard; 2 bot -> 1 Normal + 1 Hard; 1 bot -> 1 Hard
		var hard_slot: int = int(ai_slots[randi_range(0, ai_slots.size() - 1)])
		for ti in ai_slots:
			_ai_team_diff[int(ti)] = "hard" if int(ti) == hard_slot else "normal"
	if rc_ai != null and rc_ai.has_method("pick_match_ai_opponents") and not ai_slots.is_empty():
		var opps: Array = rc_ai.call("pick_match_ai_opponents", ai_slots.size()) as Array
		for i in range(mini(ai_slots.size(), opps.size())):
			if opps[i] is Dictionary:
				_match_ai_teams[int(ai_slots[i])] = (opps[i] as Dictionary).duplicate(true)

	var ai_i: int = 0
	for ti in _active_teams:
		var is_ai: bool = (not _sync.is_team_human(int(ti))) if online_mabar else ((String(_local_slot_roles.get(int(ti), "ai")) == "ai") if _is_local_pvp else (int(ti) != _human_team))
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
		elif _is_local_pvp:
			var custom_nm: String = String(_local_slot_names.get(int(ti), "")).strip_edges()
			if custom_nm != "":
				pname = custom_nm
			elif int(ti) != _human_team:
				pname = "Pemain %s" % String(TEAM_LABELS[int(ti) % TEAM_LABELS.size()])
			if int(ti) != _human_team:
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
			"deaths": 0,
		}
		var plist: Array = []
		var tc: Color = _team_colors[ti] as Color
		var rc_cos: Node = get_node_or_null("/root/RankingClient")
		var player_ld: Dictionary = rc_cos.get_equipped_cosmetics() if (not is_ai and rc_cos != null and rc_cos.has_method("get_equipped_cosmetics")) else {}
		var my_pawn_id: String = PlayerProfile.pawn_id()
		var team_pawn_id: String = my_pawn_id if (not is_ai) else PawnCatalog.pick_ai_pawn_id(ti + int(Time.get_ticks_msec() / 1000) + ai_i * 3, my_pawn_id)
		_team_pawn_ids[int(ti)] = team_pawn_id
		for pi in range(_pawns_per_player):
			var built_p: Dictionary = LudoBoardBuilder.create_pawn_mesh(tc, player_ld, pi + 1, team_pawn_id)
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
				"idle": built_p.get("idle", null),
				"callout_lbl": built_p["callout_lbl"],
				"callout_arrow": built_p["callout_arrow"],
				"body": sb,
			})
		_pawns[ti] = plist
	if online_mabar:
		_sync.broadcast_my_skin(PlayerProfile.pawn_id(), _dice_id, _flag_id)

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

	# --- KANAN ATAS: Tombol Auto Cam ON/OFF + Kamera Normal/Atas + Kembali ---
	_auto_cam_btn = Button.new()
	_auto_cam_btn.focus_mode = Control.FOCUS_NONE
	_auto_cam_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_auto_cam_btn.offset_left = -624; _auto_cam_btn.offset_right = -504
	_auto_cam_btn.offset_top = 22; _auto_cam_btn.offset_bottom = 60
	_auto_cam_btn.add_theme_font_size_override("font_size", 12)
	_auto_cam_btn.pressed.connect(_toggle_auto_camera)
	root.add_child(_auto_cam_btn)

	_cam_btn = GlassCircleBtn.new(54.0, NEON, "camera")
	_cam_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_cam_btn.offset_left = -132; _cam_btn.offset_right = -78
	_cam_btn.offset_top = 14; _cam_btn.offset_bottom = 68
	_cam_btn.pressed.connect(_toggle_top_camera)
	root.add_child(_cam_btn)
	_refresh_cam_mode_ui()

	var exit_b := GlassCircleBtn.new(54.0, Color(0.32, 0.44, 0.64), "back")
	exit_b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	exit_b.offset_left = -68; exit_b.offset_right = -14
	exit_b.offset_top = 14; exit_b.offset_bottom = 68
	exit_b.pressed.connect(func(): _confirm_exit())
	root.add_child(exit_b)

	# --- KANAN ATAS: Tombol Audio & Modal Pengaturan Suara + Playlist Tengah Layar ---
	var audio_overlay := Control.new()
	audio_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	audio_overlay.z_index = 60
	audio_overlay.visible = false
	audio_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(audio_overlay)

	var audio_dim := ColorRect.new()
	audio_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	audio_dim.color = Color(0.01, 0.03, 0.09, 0.62)
	audio_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	audio_dim.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
			audio_overlay.visible = false
	)
	audio_overlay.add_child(audio_dim)

	var audio_center := CenterContainer.new()
	audio_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	audio_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	audio_overlay.add_child(audio_center)

	var audio_panel := PanelContainer.new()
	audio_panel.custom_minimum_size = Vector2(540, 500)
	audio_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var ap_sb := StyleBoxFlat.new()
	ap_sb.bg_color = Color(0.03, 0.08, 0.21, 0.98)
	ap_sb.border_color = NEON
	ap_sb.set_border_width_all(2)
	ap_sb.set_corner_radius_all(20)
	ap_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	ap_sb.shadow_size = 18
	ap_sb.content_margin_left = 18; ap_sb.content_margin_right = 18
	ap_sb.content_margin_top = 14; ap_sb.content_margin_bottom = 14
	audio_panel.add_theme_stylebox_override("panel", ap_sb)
	audio_center.add_child(audio_panel)

	var ap_vb := VBoxContainer.new()
	ap_vb.add_theme_constant_override("separation", 10)
	audio_panel.add_child(ap_vb)

	# Header Modal: Judul + Tombol Tutup
	var ap_hdr := HBoxContainer.new()
	ap_hdr.add_theme_constant_override("separation", 10)
	ap_vb.add_child(ap_hdr)

	var ap_title := UiTheme.label("AUDIO & MUSIK", 18, GOLD, 3)
	ap_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ap_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	ap_hdr.add_child(ap_title)

	var ap_close_b := Button.new()
	ap_close_b.text = "TUTUP"
	ap_close_b.custom_minimum_size = Vector2(86, 38)
	ap_close_b.focus_mode = Control.FOCUS_NONE
	ap_close_b.add_theme_font_size_override("font_size", 13)
	ap_close_b.pressed.connect(func(): audio_overlay.visible = false)
	ap_hdr.add_child(ap_close_b)

	# Baris Toggle Musik & SFX
	var toggle_row := HBoxContainer.new()
	toggle_row.add_theme_constant_override("separation", 10)
	ap_vb.add_child(toggle_row)

	var bgm_b := Button.new()
	bgm_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bgm_b.custom_minimum_size = Vector2(0, 46)
	bgm_b.focus_mode = Control.FOCUS_NONE
	bgm_b.add_theme_font_size_override("font_size", 15)
	toggle_row.add_child(bgm_b)

	var sfx_b := Button.new()
	sfx_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sfx_b.custom_minimum_size = Vector2(0, 46)
	sfx_b.focus_mode = Control.FOCUS_NONE
	sfx_b.add_theme_font_size_override("font_size", 15)
	toggle_row.add_child(sfx_b)

	# Kartu Volume Musik (ramah sentuh jempol)
	var vol_card := PanelContainer.new()
	vol_card.add_theme_stylebox_override("panel", _panel_sb(Color(0.05, 0.12, 0.28, 0.92), Color(0.22, 0.56, 0.88, 0.55), 14, 10))
	ap_vb.add_child(vol_card)

	var vol_row := HBoxContainer.new()
	vol_row.add_theme_constant_override("separation", 10)
	vol_card.add_child(vol_row)

	var vol_lbl := UiTheme.label("VOL MUSIK", 13, GOLD, 2)
	vol_lbl.custom_minimum_size = Vector2(82, 0)
	vol_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	vol_row.add_child(vol_lbl)

	var vol_minus_b := Button.new()
	vol_minus_b.text = "-"
	vol_minus_b.custom_minimum_size = Vector2(42, 42)
	vol_minus_b.focus_mode = Control.FOCUS_NONE
	vol_minus_b.add_theme_font_size_override("font_size", 18)
	vol_row.add_child(vol_minus_b)

	var vol_slider := HSlider.new()
	vol_slider.min_value = 0.0
	vol_slider.max_value = 100.0
	vol_slider.step = 5.0
	vol_slider.custom_minimum_size = Vector2(0, 34)
	vol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vol_slider.focus_mode = Control.FOCUS_NONE
	var sl_track := StyleBoxFlat.new()
	sl_track.bg_color = Color(0.10, 0.19, 0.38, 1.0)
	sl_track.set_corner_radius_all(6)
	sl_track.content_margin_top = 6; sl_track.content_margin_bottom = 6
	var sl_fill := StyleBoxFlat.new()
	sl_fill.bg_color = NEON
	sl_fill.set_corner_radius_all(6)
	sl_fill.content_margin_top = 6; sl_fill.content_margin_bottom = 6
	vol_slider.add_theme_stylebox_override("slider", sl_track)
	vol_slider.add_theme_stylebox_override("grabber_area", sl_fill)
	vol_slider.add_theme_stylebox_override("grabber_area_highlight", sl_fill)
	vol_row.add_child(vol_slider)

	var vol_plus_b := Button.new()
	vol_plus_b.text = "+"
	vol_plus_b.custom_minimum_size = Vector2(42, 42)
	vol_plus_b.focus_mode = Control.FOCUS_NONE
	vol_plus_b.add_theme_font_size_override("font_size", 18)
	vol_row.add_child(vol_plus_b)

	var vol_pct_lbl := UiTheme.label("45%", 15, Color(0.95, 0.99, 1.0), 2)
	vol_pct_lbl.custom_minimum_size = Vector2(52, 0)
	vol_pct_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vol_row.add_child(vol_pct_lbl)

	# Kartu Sedang Diputar & Kontrol Prev/Next
	var now_card := PanelContainer.new()
	now_card.add_theme_stylebox_override("panel", _panel_sb(Color(0.05, 0.12, 0.28, 0.92), Color(0.24, 0.90, 0.78, 0.45), 14, 10))
	ap_vb.add_child(now_card)

	var now_vb := VBoxContainer.new()
	now_vb.add_theme_constant_override("separation", 8)
	now_card.add_child(now_vb)

	var pl_hdr := HBoxContainer.new()
	pl_hdr.add_theme_constant_override("separation", 8)
	now_vb.add_child(pl_hdr)

	var pl_hdr_lbl := UiTheme.label("PLAYLIST MUSIK", 14, GOLD, 2)
	pl_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pl_hdr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	pl_hdr.add_child(pl_hdr_lbl)

	var pl_mode_b := Button.new()
	pl_mode_b.custom_minimum_size = Vector2(124, 34)
	pl_mode_b.focus_mode = Control.FOCUS_NONE
	pl_mode_b.add_theme_font_size_override("font_size", 12)
	pl_hdr.add_child(pl_mode_b)

	var pl_now_lbl := Label.new()
	pl_now_lbl.text = "Memuat lagu..."
	pl_now_lbl.clip_text = true
	pl_now_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	pl_now_lbl.add_theme_font_size_override("font_size", 15)
	pl_now_lbl.add_theme_color_override("font_color", Color(0.90, 0.98, 1.0))
	now_vb.add_child(pl_now_lbl)

	var pl_ctrl_row := HBoxContainer.new()
	pl_ctrl_row.add_theme_constant_override("separation", 10)
	now_vb.add_child(pl_ctrl_row)

	var prev_b := Button.new()
	prev_b.text = "< PREV"
	prev_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prev_b.custom_minimum_size = Vector2(0, 42)
	prev_b.focus_mode = Control.FOCUS_NONE
	prev_b.add_theme_font_size_override("font_size", 14)
	pl_ctrl_row.add_child(prev_b)

	var next_b := Button.new()
	next_b.text = "NEXT >"
	next_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_b.custom_minimum_size = Vector2(0, 42)
	next_b.focus_mode = Control.FOCUS_NONE
	next_b.add_theme_font_size_override("font_size", 14)
	pl_ctrl_row.add_child(next_b)

	var pl_scroll := ScrollContainer.new()
	pl_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pl_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ap_vb.add_child(pl_scroll)

	var pl_list_vb := VBoxContainer.new()
	pl_list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pl_list_vb.add_theme_constant_override("separation", 6)
	pl_scroll.add_child(pl_list_vb)

	var audio_b := GlassCircleBtn.new(54.0, GOLD, "audio")
	audio_b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	audio_b.offset_left = -196; audio_b.offset_right = -142
	audio_b.offset_top = 14; audio_b.offset_bottom = 68
	root.add_child(audio_b)

	var style_audio_btn := func(b: Button, is_off: bool):
		var sb_a := StyleBoxFlat.new()
		sb_a.bg_color = Color(0.48, 0.14, 0.18, 0.96) if is_off else Color(0.08, 0.46, 0.35, 0.96)
		sb_a.border_color = Color(1.0, 0.48, 0.48, 0.92) if is_off else Color(0.24, 0.96, 0.68, 0.92)
		sb_a.set_border_width_all(2)
		sb_a.set_corner_radius_all(12)
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, sb_a)
		b.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))

	var style_nav_btn := func(b: Button, accent: Color):
		var sb_n := StyleBoxFlat.new()
		sb_n.bg_color = Color(0.08, 0.17, 0.36, 0.96)
		sb_n.border_color = accent
		sb_n.set_border_width_all(2)
		sb_n.set_corner_radius_all(11)
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, sb_n)
		b.add_theme_color_override("font_color", Color(0.96, 0.99, 1.0))

	style_nav_btn.call(prev_b, NEON)
	style_nav_btn.call(next_b, GOLD)
	style_nav_btn.call(vol_minus_b, NEON)
	style_nav_btn.call(vol_plus_b, GOLD)
	style_nav_btn.call(ap_close_b, Color(0.95, 0.46, 0.46, 0.92))

	var syncing_vol: Array = [false]
	var refresh_audio_hud_ref: Array = [Callable()]
	var refresh_audio_hud := func():
		if not is_instance_valid(audio_panel):
			return
		var sfx_n: Node = _get_sfx_node()
		var bo: bool = bool(sfx_n.get("bgm_muted")) if (sfx_n != null and "bgm_muted" in sfx_n) else false
		var so: bool = bool(sfx_n.get("muted")) if (sfx_n != null and "muted" in sfx_n) else false
		bgm_b.text = "MUSIK: OFF" if bo else "MUSIK: ON"
		sfx_b.text = "SFX: OFF" if so else "SFX: ON"
		style_audio_btn.call(bgm_b, bo)
		style_audio_btn.call(sfx_b, so)
		audio_b.icon_kind = "audio_muted" if (bo and so) else "audio"
		audio_b.queue_redraw()

		var cur_vol: float = float(sfx_n.call("get_bgm_volume")) if (sfx_n != null and sfx_n.has_method("get_bgm_volume")) else 0.45
		var vol_pct: int = int(round(cur_vol * 100.0))
		syncing_vol[0] = true
		vol_slider.value = float(vol_pct)
		syncing_vol[0] = false
		vol_pct_lbl.text = "%d%%" % vol_pct

		var cur_mode: String = String(sfx_n.call("get_bgm_mode")) if (sfx_n != null and sfx_n.has_method("get_bgm_mode")) else "map"
		pl_mode_b.text = "MODE: PLAYLIST" if cur_mode == "playlist" else "MODE: MAP BGM"
		style_nav_btn.call(pl_mode_b, Color(0.24, 0.96, 0.68, 0.92) if cur_mode == "playlist" else Color(0.55, 0.76, 0.98, 0.90))

		var cur_title: String = String(sfx_n.call("get_active_bgm_title")) if (sfx_n != null and sfx_n.has_method("get_active_bgm_title")) else "Bawaan"
		var items: Array = (sfx_n.call("get_gameplay_playlist_items") as Array) if (sfx_n != null and sfx_n.has_method("get_gameplay_playlist_items")) else []
		var cur_id: String = String(sfx_n.get("active_bgm_id")) if (sfx_n != null and "active_bgm_id" in sfx_n) else "default"
		var cur_idx: int = -1
		for idx_i in range(items.size()):
			if String((items[idx_i] as Dictionary).get("id", "")) == cur_id:
				cur_idx = idx_i
				break
		var pos_txt: String = " (%d/%d)" % [cur_idx + 1, items.size()] if (cur_idx >= 0 and items.size() > 0) else ""
		pl_now_lbl.text = "Sedang diputar: %s%s" % [cur_title, pos_txt]

		for ch in pl_list_vb.get_children():
			ch.queue_free()
		for it in items:
			if not (it is Dictionary):
				continue
			var d: Dictionary = it as Dictionary
			var tid: String = String(d.get("id", ""))
			var ttitle: String = String(d.get("title", tid))
			var is_cur: bool = (tid == cur_id)
			var tb := Button.new()
			tb.text = ("[AKTIF] " if is_cur else "  ") + ttitle
			tb.alignment = HORIZONTAL_ALIGNMENT_LEFT
			tb.clip_text = true
			tb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			tb.custom_minimum_size = Vector2(0, 42)
			tb.focus_mode = Control.FOCUS_NONE
			tb.add_theme_font_size_override("font_size", 14)
			var sb_t := StyleBoxFlat.new()
			sb_t.bg_color = Color(0.08, 0.34, 0.38, 0.95) if is_cur else Color(0.06, 0.12, 0.25, 0.88)
			sb_t.border_color = Color(0.24, 0.96, 0.78, 0.96) if is_cur else Color(0.20, 0.32, 0.54, 0.72)
			sb_t.set_border_width_all(2 if is_cur else 1)
			sb_t.set_corner_radius_all(10)
			sb_t.content_margin_left = 12; sb_t.content_margin_right = 12
			for st in ["normal", "hover", "pressed"]:
				tb.add_theme_stylebox_override(st, sb_t)
			tb.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0) if is_cur else Color(0.84, 0.90, 0.98))
			tb.pressed.connect(func():
				var sfx2: Node = _get_sfx_node()
				if sfx2 != null and sfx2.has_method("play_playlist_track_by_id"):
					sfx2.call("play_playlist_track_by_id", tid)
				(refresh_audio_hud_ref[0] as Callable).call()
			)
			pl_list_vb.add_child(tb)
	refresh_audio_hud_ref[0] = refresh_audio_hud

	bgm_b.pressed.connect(func():
		var sfx_n: Node = _get_sfx_node()
		if sfx_n != null and sfx_n.has_method("toggle_bgm_mute_auto"):
			sfx_n.call("toggle_bgm_mute_auto")
		refresh_audio_hud.call()
	)
	sfx_b.pressed.connect(func():
		var sfx_n: Node = _get_sfx_node()
		if sfx_n != null and sfx_n.has_method("toggle_sfx_mute"):
			sfx_n.call("toggle_sfx_mute")
		refresh_audio_hud.call()
	)
	vol_slider.value_changed.connect(func(v: float):
		if bool(syncing_vol[0]):
			return
		var sfx_n: Node = _get_sfx_node()
		if sfx_n != null and sfx_n.has_method("set_bgm_volume"):
			sfx_n.call("set_bgm_volume", v / 100.0)
		vol_pct_lbl.text = "%d%%" % int(round(v))
		var bo2: bool = bool(sfx_n.get("bgm_muted")) if (sfx_n != null and "bgm_muted" in sfx_n) else false
		bgm_b.text = "MUSIK: OFF" if bo2 else "MUSIK: ON"
		style_audio_btn.call(bgm_b, bo2)
	)
	vol_minus_b.pressed.connect(func():
		var sfx_n: Node = _get_sfx_node()
		if sfx_n != null and sfx_n.has_method("get_bgm_volume") and sfx_n.has_method("set_bgm_volume"):
			sfx_n.call("set_bgm_volume", float(sfx_n.call("get_bgm_volume")) - 0.10)
		refresh_audio_hud.call()
	)
	vol_plus_b.pressed.connect(func():
		var sfx_n: Node = _get_sfx_node()
		if sfx_n != null and sfx_n.has_method("get_bgm_volume") and sfx_n.has_method("set_bgm_volume"):
			sfx_n.call("set_bgm_volume", float(sfx_n.call("get_bgm_volume")) + 0.10)
		refresh_audio_hud.call()
	)
	pl_mode_b.pressed.connect(func():
		var sfx_n: Node = _get_sfx_node()
		if sfx_n != null and sfx_n.has_method("get_bgm_mode") and sfx_n.has_method("set_bgm_mode"):
			var nm: String = "map" if String(sfx_n.call("get_bgm_mode")) == "playlist" else "playlist"
			sfx_n.call("set_bgm_mode", nm)
			if nm == "map" and sfx_n.has_method("set_ludo_map_bgm"):
				sfx_n.call("set_ludo_map_bgm", _board_id)
		refresh_audio_hud.call()
	)
	prev_b.pressed.connect(func():
		var sfx_n: Node = _get_sfx_node()
		if sfx_n != null and sfx_n.has_method("play_prev_playlist_track"):
			sfx_n.call("play_prev_playlist_track")
		refresh_audio_hud.call()
	)
	next_b.pressed.connect(func():
		var sfx_n: Node = _get_sfx_node()
		if sfx_n != null and sfx_n.has_method("play_next_playlist_track"):
			sfx_n.call("play_next_playlist_track")
		refresh_audio_hud.call()
	)
	audio_b.pressed.connect(func():
		refresh_audio_hud.call()
		audio_overlay.visible = not audio_overlay.visible
	)
	var sfx_sig_n: Node = _get_sfx_node()
	if sfx_sig_n != null and sfx_sig_n.has_signal("bgm_track_changed"):
		sfx_sig_n.connect("bgm_track_changed", func(_id: String, _t: String):
			if is_instance_valid(audio_panel):
				refresh_audio_hud.call()
		)
	refresh_audio_hud.call()

	# --- KANAN ATAS: Pill Bintang (match) & Koin VP (musim) seperti referensi ---
	var res_row := HBoxContainer.new()
	res_row.anchor_left = 1.0; res_row.anchor_right = 1.0
	res_row.offset_left = -494; res_row.offset_right = -208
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
			var h_av_id: String = String(pd.get("avatar_id", PlayerProfile.avatar_id()))
			av_tex = AvatarCatalog.load_avatar(h_av_id)
		if av_tex == null:
			av_tex = UiTheme.get_portraits()[int(ti) % UiTheme.get_portraits().size()] as Texture2D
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
	chat_row.offset_left = 18; chat_row.offset_right = 460
	chat_row.offset_top = -84; chat_row.offset_bottom = -16
	chat_row.add_theme_constant_override("separation", 10)
	chat_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(chat_row)
	var emoji_font: Font = LudoEmoteCatalog.get_emoji_font()
	var emote_btn := Button.new()
	emote_btn.focus_mode = Control.FOCUS_NONE
	emote_btn.custom_minimum_size = Vector2(64, 64)
	var btn_tex: Texture2D = LudoEmoteCatalog.get_emote_texture("grin")
	if btn_tex != null:
		emote_btn.text = ""
		emote_btn.icon = btn_tex
		emote_btn.expand_icon = true
		emote_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		emote_btn.text = "😀"
		emote_btn.add_theme_font_override("font", emoji_font)
		emote_btn.add_theme_font_size_override("font_size", 32)
	emote_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var ebtn_sb := _panel_sb(Color(0.06, 0.24, 0.48, 0.96), Color(NEON.r, NEON.g, NEON.b, 0.95), 32, 4)
	for st in ["normal", "hover", "pressed"]:
		emote_btn.add_theme_stylebox_override(st, ebtn_sb)
	emote_btn.pressed.connect(func():
		if _emote_panel != null:
			_emote_panel.visible = not _emote_panel.visible
	)
	chat_row.add_child(emote_btn)

	# Popover Grid Emote & Objek Lempar 3D (murni ikon emoji besar tanpa teks keterangan)
	_emote_panel = PanelContainer.new()
	_emote_panel.anchor_left = 0.0; _emote_panel.anchor_top = 1.0
	_emote_panel.anchor_right = 0.0; _emote_panel.anchor_bottom = 1.0
	_emote_panel.offset_left = 18; _emote_panel.offset_top = -558
	_emote_panel.offset_right = 546; _emote_panel.offset_bottom = -92
	_emote_panel.z_index = 45
	_emote_panel.visible = false
	var esb := _panel_sb(Color(0.03, 0.08, 0.22, 0.96), Color(NEON.r, NEON.g, NEON.b, 0.85), 20, 10)
	_emote_panel.add_theme_stylebox_override("panel", esb)
	root.add_child(_emote_panel)
	var em_vb := VBoxContainer.new()
	em_vb.add_theme_constant_override("separation", 10)
	_emote_panel.add_child(em_vb)
	# Tiga tab: Emoticon, Tarian (Global GLB Action), dan Gift (objek lempar beranimasi)
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	em_vb.add_child(tab_row)
	_emote_tab_btns = []
	var tab_labels: Array = ["😀 Emoticon", "💃 Tarian", "🎁 Gift"]
	for tab_i in tab_labels.size():
		var tb := Button.new()
		tb.text = String(tab_labels[tab_i])
		tb.focus_mode = Control.FOCUS_NONE
		tb.custom_minimum_size = Vector2(0, 62)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.add_theme_font_size_override("font_size", 20)
		tb.pressed.connect(_show_emote_tab.bind(tab_i))
		tab_row.add_child(tb)
		_emote_tab_btns.append(tb)
	# Pilihan tujuan Gift (basecamp lawan)
	_gift_target_box = VBoxContainer.new()
	_gift_target_box.add_theme_constant_override("separation", 6)
	em_vb.add_child(_gift_target_box)
	_gift_target_box.add_child(UiTheme.label("Kirim ke basecamp:", 18, GOLD, 4))
	_gift_target_row = HBoxContainer.new()
	_gift_target_row.add_theme_constant_override("separation", 8)
	_gift_target_box.add_child(_gift_target_row)
	var em_scroll := ScrollContainer.new()
	em_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	em_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	em_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	em_scroll.scroll_deadzone = 12
	em_vb.add_child(em_scroll)
	var em_grid := GridContainer.new()
	em_grid.columns = 4
	em_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	em_grid.add_theme_constant_override("h_separation", 10)
	em_grid.add_theme_constant_override("v_separation", 10)
	var grids := VBoxContainer.new()
	grids.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	em_scroll.add_child(grids)
	grids.add_child(em_grid)
	_emote_grid = em_grid
	_action_grid = em_grid.duplicate() as GridContainer
	grids.add_child(_action_grid)
	_gift_grid = em_grid.duplicate() as GridContainer
	grids.add_child(_gift_grid)
	for em_v in LudoEmoteCatalog.list_emotes():
		var em: Dictionary = em_v as Dictionary
		var eid: String = String(em.get("id", ""))
		var eic: String = String(em.get("icon", "✨"))
		var ettl: String = String(em.get("title", eid))
		var ecat: String = String(em.get("category", "emote"))
		var eli: Dictionary = LudoEmoteCatalog.get_lock_info(eid)
		var e_unl: bool = bool(eli.get("unlocked", true))
		var eb := Button.new()
		var etex: Texture2D = LudoEmoteCatalog.get_emote_icon_texture(eid)
		var e_is_gif: bool = bool(em.get("is_gif", false)) or bool(LudoEmoteCatalog.get_emote_anim_info(eid).get("is_animated", false))
		if etex != null:
			eb.icon = etex
			eb.expand_icon = true
			eb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			eb.text = "" if e_unl else "🔒"
			if not e_unl:
				eb.modulate = Color(0.65, 0.70, 0.80, 0.78)
			if e_is_gif:
				var gif_tag := Label.new()
				gif_tag.text = "GIF"
				gif_tag.add_theme_font_size_override("font_size", 11)
				gif_tag.add_theme_color_override("font_color", Color(1.0, 0.92, 1.0))
				gif_tag.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
				gif_tag.offset_left = -32
				gif_tag.offset_right = -4
				gif_tag.offset_top = 3
				gif_tag.offset_bottom = 18
				gif_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				eb.add_child(gif_tag)
		else:
			if ecat == "action":
				eb.text = (eic + "\n" + ettl) if e_unl else ("🔒" + eic + "\n" + ettl)
				eb.add_theme_font_override("font", emoji_font)
				eb.add_theme_font_size_override("font_size", 22 if e_unl else 18)
			else:
				eb.text = eic if e_unl else ("🔒" + eic)
				eb.add_theme_font_override("font", emoji_font)
				eb.add_theme_font_size_override("font_size", 56 if e_unl else 38)
		eb.tooltip_text = ettl
		eb.focus_mode = Control.FOCUS_NONE
		eb.mouse_filter = Control.MOUSE_FILTER_PASS
		eb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		eb.custom_minimum_size = Vector2(112, 104)
		var acc_col: Color = GOLD if ecat == "throw" else (Color(1.0, 0.36, 0.84) if ecat == "action" else NEON)
		if not e_unl:
			acc_col = Color(0.45, 0.52, 0.65)
		LobbyKit.style_segment(eb, e_unl, acc_col)
		eb.pressed.connect(func():
			var li_now: Dictionary = LudoEmoteCatalog.get_lock_info(eid)
			if not bool(li_now.get("unlocked", true)):
				var cvp: int = int(li_now.get("cost_vp", 0))
				_set_chat("🔒 Emote %s %s terkunci (%s). Buka di menu SHOP → EMOTE!" % [eic, ettl, ("%d VP" % cvp) if cvp > 0 else "Event/Misi"])
				return
			var now_ms: int = Time.get_ticks_msec()
			if now_ms < _emote_cooldown_until:
				return
			_emote_cooldown_until = now_ms + 2000
			var actor_t: int = _current_team() if (_is_local_pvp and _is_local_turn(_current_team())) else _human_team
			var tgt: int = (_pick_emote_target(actor_t) if (_is_local_pvp and actor_t != _human_team) else _current_gift_target()) if ecat == "throw" else -1
			_execute_rich_emote(actor_t, eid, tgt)
			if _is_online_mabar():
				_sync.broadcast_my_emote("%s:%d" % [eid, tgt] if tgt >= 0 else eid)
			if _emote_panel != null:
				_emote_panel.visible = false
		)
		if ecat == "throw":
			_gift_grid.add_child(eb)
		elif ecat == "action":
			_action_grid.add_child(eb)
		else:
			em_grid.add_child(eb)
	_emote_panel.visibility_changed.connect(func():
		if _emote_panel.visible:
			_refresh_gift_targets()
	)
	_show_emote_tab(0)
	# Bar teks keterangan bawah sengaja ditiadakan agar layar papan tetap bersih dan fokus bermain
	_chat_lbl = null
	# Tombol cepat "BALAS!" muncul 6.5 detik saat pemain terkena lemparan Gift lawan
	_retaliate_btn = Button.new()
	_retaliate_btn.focus_mode = Control.FOCUS_NONE
	_retaliate_btn.visible = false
	_retaliate_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_retaliate_btn.custom_minimum_size = Vector2(180, 52)
	_retaliate_btn.add_theme_font_size_override("font_size", 15)
	_retaliate_btn.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	_retaliate_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var rsb := _panel_sb(Color(0.92, 0.36, 0.08, 0.96), Color(1.0, 0.88, 0.32, 0.95), 24, 8)
	rsb.content_margin_left = 16; rsb.content_margin_right = 16
	var rsb_h := _panel_sb(Color(1.0, 0.46, 0.14, 1.0), Color(1.0, 0.96, 0.56, 1.0), 24, 8)
	rsb_h.content_margin_left = 16; rsb_h.content_margin_right = 16
	_retaliate_btn.add_theme_stylebox_override("normal", rsb)
	_retaliate_btn.add_theme_stylebox_override("hover", rsb_h)
	_retaliate_btn.add_theme_stylebox_override("pressed", rsb_h)
	_retaliate_btn.pressed.connect(_on_retaliate_pressed)
	chat_row.add_child(_retaliate_btn)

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
		if _res_star_lbl != null:
			var star_owner: int = cur_t if (_is_local_pvp and _is_local_turn(cur_t)) else _human_team
			if int(ti) == star_owner:
				_res_star_lbl.text = str(int(pd["stars"]))

	var can_human_roll: bool = (_phase == "wait_roll" and _is_local_turn(cur_t) and not _sync.pending_roll_req)
	_set_dice_collider_enabled(can_human_roll)
	if _roll_btn != null:
		_roll_btn.disabled = not can_human_roll
		_roll_btn.pulse_glow = can_human_roll
		var btn_col_t: int = cur_t if (can_human_roll and _team_colors.size() > cur_t) else _human_team
		if _team_colors.size() > btn_col_t:
			_roll_btn.set_accent((_team_colors[btn_col_t] as Color) if can_human_roll else Color(0.28, 0.40, 0.58))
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
	_on_mode_turn_start(cur_t)
	if _phase == "game_over":
		return
	_turn_seq += 1
	var my_seq: int = _turn_seq
	_lift_dice_to_ready()
	_roll_countdown_active = false
	_refresh_hud()
	if bool(pd["is_ai"]):
		if _roll_btn != null:
			_roll_btn.timer_ratio = -1.0
			_roll_btn.queue_redraw()
		if not _sync.can_run_authority() and _dice_val_lbl != null:
			_dice_val_lbl.text = "%s MELEMPAR..." % String(pd["name"]).to_upper()
	elif _is_local_turn(cur_t):
		_roll_countdown = ROLL_TURN_TIMEOUT
		if _roll_btn != null:
			_roll_btn.timer_ratio = 1.0
			_roll_btn.timer_sec = int(ROLL_TURN_TIMEOUT)
			_roll_btn.queue_redraw()
		if _dice_val_lbl != null:
			if _is_local_pvp and _local_pvp_human_count > 1:
				_dice_val_lbl.text = "GILIRAN %s · 10s" % String(pd["name"]).to_upper()
			else:
				_dice_val_lbl.text = "GILIRANMU · 10s"
		if _is_local_pvp and _local_pvp_human_count > 1:
			_set_chat("🎲 Giliran %s (%s) — kocok dadu!" % [String(pd["name"]), String(TEAM_LABELS[cur_t % TEAM_LABELS.size()])])
	else:
		# Giliran pemain manusia lain (remote peer di Mabar)
		if _roll_btn != null:
			_roll_btn.timer_ratio = -1.0
			_roll_btn.queue_redraw()
		if _dice_val_lbl != null:
			_dice_val_lbl.text = "GILIRAN %s..." % String(pd["name"]).to_upper()

	# Mulai hitungan waktu / aksi AI setelah kamera selesai berotasi on posisi (jika memang perlu rotate)
	var start_turn_timers: Callable = func():
		if not is_inside_tree() or _phase != "wait_roll" or _current_team() != cur_t or _turn_seq != my_seq:
			return
		if bool(pd["is_ai"]):
			if _sync.can_run_authority():
				get_tree().create_timer(0.45).timeout.connect(func():
					if is_inside_tree() and _phase == "wait_roll" and _current_team() == cur_t and _turn_seq == my_seq:
						_do_roll()
				)
		elif _is_local_turn(cur_t):
			_roll_countdown = ROLL_TURN_TIMEOUT
			_roll_countdown_active = true
		elif _sync.is_host():
			_roll_countdown = ROLL_TURN_TIMEOUT
			_roll_countdown_active = true

	_update_adaptive_camera(false)
	if _should_auto_rotate_for_team(cur_t):
		_rotate_camera_for_turn(cur_t, false, start_turn_timers)
	else:
		start_turn_timers.call()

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
	var cur_t: int = _current_team()
	_switch_dice_for_team(cur_t)
	if _dice_node == null:
		return
	_dice_target_center = _yard_dice_center(cur_t)
	_dice_hover_pos = _yard_hover_pos(cur_t)
	if _dice_lift_tween != null and _dice_lift_tween.is_valid():
		_dice_lift_tween.kill()
	_dice_state = "lifting"
	_dice_lift_tween = create_tween()
	_dice_lift_tween.tween_property(_dice_node, "position", _dice_hover_pos, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_dice_lift_tween.tween_callback(func():
		if _dice_state == "lifting":
			_dice_state = "hover"
	)

func _resolve_dice_pawn_collision(team_idx: int) -> void:
	if _dice_node == null:
		return
	if _dice_node.position.y > _dice_yard_surface_y + 1.85:
		return
	var plist: Array = _pawns.get(team_idx, []) as Array
	var min_sep: float = 1.18
	for pw_v in plist:
		var pw: Dictionary = pw_v as Dictionary
		if int(pw.get("steps", -1)) >= 0:
			continue
		var pnode: Node3D = pw.get("node", null) as Node3D
		if pnode == null:
			continue
		var dx: float = _dice_node.position.x - pnode.position.x
		var dz: float = _dice_node.position.z - pnode.position.z
		var d2: float = dx * dx + dz * dz
		if d2 < min_sep * min_sep:
			var dist: float = sqrt(maxf(d2, 0.0001))
			var nx: float = dx / dist
			var nz: float = dz / dist
			if dist < 0.02:
				var to_c := Vector2(_dice_target_center.x - pnode.position.x, _dice_target_center.z - pnode.position.z).normalized()
				nx = to_c.x
				nz = to_c.y
			_dice_node.position.x = pnode.position.x + nx * min_sep
			_dice_node.position.z = pnode.position.z + nz * min_sep
			var vn: float = _dice_vel.x * nx + _dice_vel.z * nz
			if vn < 0.0:
				_dice_vel.x -= 1.45 * vn * nx
				_dice_vel.z -= 1.45 * vn * nz

func _trigger_dice_impact(pos: Vector3) -> void:
	if _dice_impact_ring == null:
		return
	_dice_impact_ring.position = Vector3(pos.x, _dice_yard_surface_y + 0.03, pos.z)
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
	if _phase == "game_over":
		return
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
		# Dadu dilempar tepat ke tengah basecamp (markas) tim yang sedang mendapat giliran
		var yc: Vector3 = _yard_dice_center(cur_t)
		_dice_target_center = yc
		_dice_hover_pos = _yard_hover_pos(cur_t)
		var start_x: float = yc.x + randf_range(-0.68, 0.68)
		var start_z: float = yc.z + randf_range(-0.68, 0.68)
		var target_x: float = yc.x + randf_range(-0.22, 0.22)
		var target_z: float = yc.z + randf_range(-0.22, 0.22)
		_dice_node.position = Vector3(start_x, _dice_floor_y + 5.2, start_z)
		_dice_vel = Vector3((target_x - start_x) * 1.15, -2.8, (target_z - start_z) * 1.15)
		_dice_ang_vel = Vector3(
			randf_range(11.0, 17.0) * (1.0 if randf() > 0.5 else -1.0),
			randf_range(9.0, 15.0) * (1.0 if randf() > 0.5 else -1.0),
			randf_range(10.0, 16.0) * (1.0 if randf() > 0.5 else -1.0)
		)
	_refresh_hud()
	if _dice_val_lbl != null:
		_dice_val_lbl.text = "MELEMPAR..."

func _on_roll_finished() -> void:
	if _phase == "game_over":
		return
	var cur_t: int = _current_team()
	var pd: Dictionary = _players[cur_t]
	if _dice_val_lbl != null:
		_dice_val_lbl.text = "DADU: %d" % _dice_val
	_refresh_hud()
	_set_chat("%s melempar dadu: angka %d!" % [String(pd["name"]), _dice_val])

	if _dice_val == 6:
		_consec_six += 1
		if _bonus_on_six and _max_six_chain >= 3 and _consec_six >= _max_six_chain:
			_consec_six = 0
			_trigger_team_emote(cur_t, "dizzy")
			if _dice_node != null:
				_spawn_shockwave(_dice_node.position, Color(0.98, 0.28, 0.36), 2.2)
			_set_chat("%s dapat angka 6 %dx berturut-turut — giliran hangus!" % [String(pd["name"]), _max_six_chain])
			_advance_turn()
			return
		if _dice_node != null:
			_spawn_shockwave(_dice_node.position, GOLD, 2.4)
			_spawn_vfx_burst(_dice_node.position + Vector3(0.0, 0.35, 0.0), GOLD, 10, 1.3, 1.4)
		_pulse_backdrop(GOLD, 0.22)
		if not bool(pd.get("is_ai", false)) or randf() < 0.45:
			_trigger_team_emote(cur_t, "cheer")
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
			_set_chat("%s sedang memilih pion..." % String(pd["name"]))
	else:
		if _movable_pawns.size() == 1:
			_execute_move(cur_t, int(_movable_pawns[0]), _dice_val)
		elif _is_local_turn(cur_t):
			_phase = "choose_pawn"
			_update_adaptive_camera(true)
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

func _has_enemy_blockade(team_idx: int, g_idx: int) -> bool:
	if not _blockade or _safe_stars.has(g_idx):
		return false
	for other_t in _active_teams:
		if int(other_t) == team_idx:
			continue
		var same_cnt: int = 0
		for pw in (_pawns.get(other_t, []) as Array):
			var ost: int = int((pw as Dictionary)["steps"])
			if ost >= 0 and ost <= 50:
				var og: int = (int(LudoBoardBuilder.START_TRACK_INDEX[int(other_t)]) + ost) % 52
				if og == g_idx:
					same_cnt += 1
					if same_cnt >= 2:
						return true
	return false

func _get_movable_pawns(team_idx: int, roll: int) -> Array:
	var out: Array = []
	var plist: Array = _pawns.get(team_idx, [])
	for pi in range(plist.size()):
		var st: int = int((plist[pi] as Dictionary)["steps"])
		var dst: int = -99
		if st == -1:
			if roll == 6:
				dst = 0
		elif st < 56 and st + roll <= 56:
			dst = st + roll
		if dst == -99:
			continue
		if dst >= 0 and dst <= 50:
			var dst_g: int = (int(LudoBoardBuilder.START_TRACK_INDEX[team_idx]) + dst) % 52
			if _has_enemy_blockade(team_idx, dst_g):
				continue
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
	var team_diff: String = String(_ai_team_diff.get(team_idx, _difficulty))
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
				var cap_base: float = 320.0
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
				var danger_pen: float = 42.0 if team_diff == "hard" else 28.0
				score -= float(dst_threats) * danger_pen
			# Proaktif memburu lawan 1..6 petak di depan
			score += float(_enemy_ahead_within_six(team_idx, dst_g)) * 16.0

		# 5. Kabur dari ancaman saat ini (jika pion sedang diincar dari belakang)
		if st >= 0 and st <= 50:
			var cur_g: int = (int(LudoBoardBuilder.START_TRACK_INDEX[team_idx]) + st) % 52
			var cur_threats: int = _threat_count_behind(team_idx, cur_g)
			if cur_threats > 0:
				var escape_bonus: float = 64.0 if team_diff == "hard" else 48.0
				score += float(cur_threats) * escape_bonus + float(st) * 0.45
			# Jangan tinggalkan petak Bintang kecuali untuk makan/masuk rumah/progres besar
			if _safe_stars.has(cur_g) and nxt <= 50:
				score -= 14.0

		# 6. Membuka pion baru dari markas saat dadu 6
		if st == -1:
			score += 56.0 if active_on_board == 0 else (42.0 if active_on_board == 1 else 28.0)

		# Noise tingkat kesulitan (Hard = murni taktis; Normal = sedikit variasi)
		if team_diff != "hard":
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

	# Touch screen (HP/Tablet): 1 jari geser orbit 360° + atas-bawah (22°-82°), 2 jari pinch-zoom, tap singkat untuk pilih unit/dadu
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_cam_touches[st.index] = st.position
			if _cam_touches.size() == 1:
				_cam_drag_touch_id = st.index
				_cam_drag_last_pos = st.position
				_cam_drag_active = false
				_cam_pinch_prev_dist = 0.0
			elif _cam_touches.size() >= 2:
				_cam_drag_active = true
				var pts: Array = _cam_touches.values()
				_cam_pinch_prev_dist = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
		else:
			_cam_touches.erase(st.index)
			if _cam_touches.size() < 2:
				_cam_pinch_prev_dist = 0.0
			if st.index == _cam_drag_touch_id:
				var was_drag: bool = _cam_drag_active
				_cam_drag_touch_id = -1
				_cam_drag_active = false
				if not was_drag and _cam_touches.is_empty():
					_try_raycast_3d(st.position)
		return

	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_cam_touches[sd.index] = sd.position
		if _cam_touches.size() >= 2:
			var pts2: Array = _cam_touches.values()
			var cur_dist: float = (pts2[0] as Vector2).distance_to(pts2[1] as Vector2)
			if _cam_pinch_prev_dist > 1.0:
				_cancel_camera_pose_tween()
				_cam_manual_pitch_override = true
				var d_pinch: float = cur_dist - _cam_pinch_prev_dist
				_cam_orbit_dist = clampf(_cam_orbit_dist - d_pinch * 0.025, CAM_DIST_MIN, CAM_DIST_MAX)
				_apply_camera_pose()
			_cam_pinch_prev_dist = cur_dist
			_cam_drag_active = true
			return
		if sd.index == _cam_drag_touch_id:
			var delta: Vector2 = sd.position - _cam_drag_last_pos
			if delta.length() > 6.0 or _cam_drag_active:
				_cancel_turn_camera_rotate(true)
				_cancel_camera_pose_tween()
				_cam_manual_pitch_override = true
				_cam_drag_active = true
				_cam_orbit_yaw = wrapf(_cam_orbit_yaw - delta.x * 0.0085, -PI, PI)
				_cam_orbit_pitch = clampf(_cam_orbit_pitch + delta.y * 0.0065, CAM_PITCH_MIN, CAM_PITCH_MAX)
				_cam_top_mode = _cam_orbit_pitch >= deg_to_rad(72.0)
				_apply_camera_pose()
			_cam_drag_last_pos = sd.position
		return

	# Mouse / Emulator: drag kiri untuk orbit 360° + atas-bawah, scroll untuk zoom, klik tanpa geser untuk pilih unit/dadu
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cancel_camera_pose_tween()
			_cam_manual_pitch_override = true
			_cam_orbit_dist = clampf(_cam_orbit_dist - 1.1, CAM_DIST_MIN, CAM_DIST_MAX)
			_apply_camera_pose()
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cancel_camera_pose_tween()
			_cam_manual_pitch_override = true
			_cam_orbit_dist = clampf(_cam_orbit_dist + 1.1, CAM_DIST_MIN, CAM_DIST_MAX)
			_apply_camera_pose()
			return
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
		var delta_m: Vector2 = mm.position - _cam_drag_last_pos
		if delta_m.length() > 6.0 or _cam_drag_active:
			_cancel_turn_camera_rotate(true)
			_cancel_camera_pose_tween()
			_cam_manual_pitch_override = true
			_cam_drag_active = true
			_cam_orbit_yaw = wrapf(_cam_orbit_yaw - delta_m.x * 0.0085, -PI, PI)
			_cam_orbit_pitch = clampf(_cam_orbit_pitch + delta_m.y * 0.0065, CAM_PITCH_MIN, CAM_PITCH_MAX)
			_cam_top_mode = _cam_orbit_pitch >= deg_to_rad(72.0)
			_apply_camera_pose()
		_cam_drag_last_pos = mm.position

func _execute_move(team_idx: int, pawn_idx: int, roll: int) -> void:
	if _phase == "game_over":
		return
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

func _after_move_landed(team_idx: int, pawn_idx: int, final_st: int, roll: int) -> void:
	var pd: Dictionary = _players[team_idx] as Dictionary
	var bonus_turn: bool = (_bonus_on_six and roll == 6 and (_max_six_chain <= 0 or _consec_six < _max_six_chain))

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
							var sh_key: String = "%d_%d" % [int(other_t), opi]
							if int(_shield_turns.get(sh_key, 0)) > 0:
								_set_chat("🛡️ Pion %s dilindungi Perisai Emas!" % String((_players[other_t] as Dictionary)["name"]))
								_spawn_shockwave((opw["node"] as Node3D).position, GOLD, 1.8)
								continue
							opw["steps"] = -1
							var home_p: Vector3 = LudoBoardBuilder.pawn_world_pos(int(other_t), opi, -1, _tile_h, _yard_elev, _lounge_enabled, _home_step_rise)
							var onode: Node3D = opw["node"] as Node3D
							var cap_pos: Vector3 = onode.position
							onode.rotation.x = 0.0
							onode.rotation.z = 0.0
							var arc_mid: Vector3 = cap_pos.lerp(home_p, 0.5) + Vector3(0.0, 3.2, 0.0)
							var rtw := create_tween()
							rtw.tween_property(onode, "position", arc_mid, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
							rtw.parallel().tween_property(onode, "rotation:y", onode.rotation.y + TAU * 1.5, 0.44)
							rtw.tween_property(onode, "position", home_p, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
							rtw.tween_property(onode, "rotation:y", atan2(-home_p.x, -home_p.z), 0.14)
							pd["stars"] = int(pd["stars"]) + 10
							pd["captures"] = int(pd["captures"]) + 1
							var vpd: Dictionary = _players[other_t] as Dictionary
							vpd["deaths"] = int(vpd.get("deaths", 0)) + 1
							_play_sfx("ludo_kill", 2.0)
							var cap_em: String = "taunt" if (bool(pd.get("is_ai", false)) and randf() < 0.45) else "spin"
							_trigger_pawn_emote(team_idx, pawn_idx, cap_em)
							_trigger_pawn_emote(other_t, opi, "dizzy")
							if other_t == _human_team:
								_last_attacker_team = team_idx
							if bool((_players.get(other_t, {}) as Dictionary).get("is_ai", false)) and randf() < 0.55:
								_execute_rich_emote(other_t, "angry" if randf() < 0.6 else "annoyed", team_idx)
							_play_capture_cinematic(cap_pos, _team_colors[team_idx] as Color, String(pd["name"]), String(vpd["name"]))
							_pulse_backdrop(_team_colors[team_idx] as Color, 0.34)
							if _bonus_on_capture:
								bonus_turn = true
							var cap_suffix: String = " & bonus lempar!" if _bonus_on_capture else "!"
							_set_chat("💥 %s memakan pion %s! (+10 ★%s)" % [String(pd["name"]), String((_players[other_t] as Dictionary)["name"]), cap_suffix])
							_on_mode_capture(team_idx, pawn_idx, int(other_t), opi)

	# Cek efek mode gameplay anti-mainstream saat mendarat
	if _on_mode_landed(team_idx, pawn_idx, final_st, roll):
		return

	# Cek pion masuk Mahkota Emas Tengah
	if final_st >= 56:
		pd["finished"] = int(pd["finished"]) + 1
		_pulse_backdrop(GOLD, 0.40)
		_play_sfx("victory", 1.5)
		_trigger_team_emote(team_idx, "dance")
		_spawn_shockwave(Vector3(0.0, _tile_h + 0.65, 0.0), GOLD, 3.2)
		_spawn_vfx_burst(Vector3(0.0, _tile_h + 1.0, 0.0), GOLD, 18, 2.2, 2.4)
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

func _get_sfx_node() -> Node:
	var sfx_root: Node = get_node_or_null("/root/Sfx")
	if sfx_root != null:
		return sfx_root
	if _sfx_owner != null and "_sfx" in _sfx_owner:
		var inner: Node = _sfx_owner.get("_sfx") as Node
		if inner != null:
			return inner
	return _sfx_owner

func _play_sfx(sfx_name: String, vol_db: float = 0.0) -> void:
	var target: Node = _sfx_owner if _sfx_owner != null else _get_sfx_node()
	if target != null:
		if target.has_method("play_sfx"):
			target.call("play_sfx", sfx_name, vol_db)
		elif target.has_method("play"):
			target.call("play", sfx_name, vol_db)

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
	var n_t: int = _active_teams.size()
	for _i in range(n_t):
		_turn_ptr = posmod(_turn_ptr + _reverse_dir, n_t)
		if not _team_done(_current_team()):
			break
	_begin_turn()

# ---------------------------------------------------------------- 5 MODE GAMEPLAY ANTI-MAINSTREAM (Phase 14)
func _track_world_at(g_idx: int, y_off: float = 0.0) -> Vector3:
	var c: Vector2i = LudoBoardBuilder.TRACK_GRID[posmod(g_idx, 52)]
	var te: float = LudoBoardBuilder.track_elev(posmod(g_idx, 52))
	return LudoBoardBuilder.grid_to_world(c, _tile_h + te + y_off)

func _init_gameplay_mode_props() -> void:
	_turn_counter = 0
	_reverse_dir = 1
	_powerup_boxes.clear()
	_shield_turns.clear()
	_meteor_targets.clear()
	_meteor_markers.clear()
	_ulti_charge.clear()
	_king_crown_holder.clear()
	_king_crown_pts.clear()
	_king_crown_mesh = null
	if _mode_props_root != null and is_instance_valid(_mode_props_root):
		_mode_props_root.queue_free()
	_mode_props_root = Node3D.new()
	_mode_props_root.name = "GameplayModeProps"
	add_child(_mode_props_root)

	if _gameplay_mode == "powerup":
		for g in [5, 16, 28, 36, 44]:
			_spawn_powerup_box(int(g))
	elif _gameplay_mode == "reverse":
		for g in _reverse_portals:
			var ring := MeshInstance3D.new()
			var rm := TorusMesh.new()
			rm.inner_radius = 0.30
			rm.outer_radius = 0.42
			ring.mesh = rm
			ring.position = _track_world_at(int(g), 0.05)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.76, 0.36, 1.0)
			mat.emission_enabled = true
			mat.emission = Color(0.76, 0.36, 1.0)
			mat.emission_energy_multiplier = 0.9
			ring.material_override = mat
			_mode_props_root.add_child(ring)
	elif _gameplay_mode == "king_crown":
		_king_crown_idx = 10
		var cm := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.24
		mesh.bottom_radius = 0.16
		mesh.height = 0.22
		mesh.radial_segments = 6
		cm.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.albedo_color = GOLD
		mat.metallic = 0.85
		mat.roughness = 0.18
		mat.emission_enabled = true
		mat.emission = GOLD
		mat.emission_energy_multiplier = 0.65
		cm.material_override = mat
		cm.position = _track_world_at(_king_crown_idx, 0.42)
		_mode_props_root.add_child(cm)
		_king_crown_mesh = cm

func _spawn_powerup_box(g_idx: int) -> void:
	if _mode_props_root == null or _safe_stars.has(g_idx) or _powerup_boxes.has(g_idx):
		return
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.38, 0.38, 0.38)
	box.mesh = bm
	box.position = _track_world_at(g_idx, 0.34)
	box.rotation_degrees = Vector3(25.0, 45.0, 20.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.78, 0.18)
	mat.metallic = 0.45
	mat.roughness = 0.22
	mat.emission_enabled = true
	mat.emission = Color(0.24, 0.90, 1.0)
	mat.emission_energy_multiplier = 0.60
	box.material_override = mat
	_mode_props_root.add_child(box)
	_powerup_boxes[g_idx] = box

func _on_mode_turn_start(cur_t: int) -> void:
	if _gameplay_mode == "classic":
		return
	_turn_counter += 1
	# Kurangi durasi perisai emas milik tim yang sedang giliran
	for pi in range(_pawns_per_player):
		var sk: String = "%d_%d" % [cur_t, pi]
		if int(_shield_turns.get(sk, 0)) > 0:
			_shield_turns[sk] = int(_shield_turns[sk]) - 1

	# Mode Meteor Arena: hanya Host/Offline yang menentukan target acak & hantaman meteor, lalu disinkronkan ke semua Guest
	if _gameplay_mode == "meteor" and _sync.can_run_authority():
		var meteor_changed: bool = false
		var meteor_msg: String = ""
		if not _meteor_targets.is_empty():
			meteor_changed = true
			for mg in _meteor_targets:
				var mpos: Vector3 = _track_world_at(int(mg), 0.10)
				_spawn_shockwave(mpos, Color(1.0, 0.25, 0.14), 2.4)
				_spawn_vfx_burst(mpos + Vector3(0.0, 0.4, 0.0), Color(1.0, 0.48, 0.14), 14, 1.5, 1.8)
				for ot in _active_teams:
					var olist: Array = _pawns[ot] as Array
					for opi in range(olist.size()):
						var opw: Dictionary = olist[opi] as Dictionary
						var ost: int = int(opw["steps"])
						if ost >= 0 and ost <= 50:
							var og: int = (int(LudoBoardBuilder.START_TRACK_INDEX[int(ot)]) + ost) % 52
							if og == int(mg) and not _safe_stars.has(og):
								opw["steps"] = -1
								var hp: Vector3 = LudoBoardBuilder.pawn_world_pos(int(ot), opi, -1, _tile_h, _yard_elev, _lounge_enabled, _home_step_rise)
								(opw["node"] as Node3D).position = hp
								meteor_msg = "☄️ METEOR menghantam pion %s kembali ke markas!" % String((_players[ot] as Dictionary)["name"])
								_set_chat(meteor_msg)
			for mk in _meteor_markers:
				if is_instance_valid(mk):
					(mk as Node3D).queue_free()
			_meteor_markers.clear()
			_meteor_targets.clear()
		if _turn_counter % 4 == 0:
			meteor_changed = true
			var cands: Array = []
			for g in range(52):
				if not _safe_stars.has(g):
					cands.append(g)
			cands.shuffle()
			for k in range(mini(2, cands.size())):
				var tg: int = int(cands[k])
				_meteor_targets.append(tg)
				_spawn_meteor_marker(tg)
			meteor_msg = "☄️ PERINGATAN METEOR! 2 petak merah akan dihantam giliran berikutnya!"
			_set_chat(meteor_msg)
		if meteor_changed:
			_broadcast_gmode_state(meteor_msg, true)

	# Mode Rebut Mahkota: pembawa mahkota mencetak +2 poin tiap awal gilirannya
	if _gameplay_mode == "king_crown" and _king_crown_holder.size() == 2:
		var ht: int = int(_king_crown_holder[0])
		if ht == cur_t:
			var np: int = int(_king_crown_pts.get(ht, 0)) + 2
			_king_crown_pts[ht] = np
			_set_chat("👑 %s memegang Mahkota Emas (%d / 15 poin)!" % [String((_players[ht] as Dictionary)["name"]), np])
			if np >= 15:
				_on_team_finished(ht)
				return

	# Mode Ultimate Dadu: jika bar ULTI tim mencapai 100%, beri info siap lempar Dadu Emas
	if _gameplay_mode == "skill_card" and int(_ulti_charge.get(cur_t, 0)) >= 100:
		_ulti_charge[cur_t] = 0
		_set_chat("🃏 ULTIMATE DADU %s AKTIF! Lemparan Emas 6 otomatis!" % String((_players[cur_t] as Dictionary)["name"]))
		if _sync.can_run_authority():
			get_tree().create_timer(0.35).timeout.connect(func():
				if is_inside_tree() and _phase == "wait_roll" and _current_team() == cur_t:
					_do_roll(6)
			)

func _on_mode_capture(attacker_t: int, attacker_p: int, victim_t: int, victim_p: int) -> void:
	if _gameplay_mode == "skill_card":
		_ulti_charge[attacker_t] = mini(100, int(_ulti_charge.get(attacker_t, 0)) + 50)
	if _gameplay_mode == "king_crown" and _king_crown_holder.size() == 2:
		if int(_king_crown_holder[0]) == victim_t and int(_king_crown_holder[1]) == victim_p:
			_king_crown_holder = [attacker_t, attacker_p]
			_attach_king_crown_to(attacker_t, attacker_p)
			_set_chat("👑 %s MEREBUT Mahkota Emas dari %s!" % [String((_players[attacker_t] as Dictionary)["name"]), String((_players[victim_t] as Dictionary)["name"])])

func _attach_king_crown_to(t_idx: int, p_idx: int) -> void:
	if _king_crown_mesh == null or not is_instance_valid(_king_crown_mesh):
		return
	var pw: Dictionary = (_pawns[t_idx] as Array)[p_idx] as Dictionary
	var pnode: Node3D = pw["node"] as Node3D
	if _king_crown_mesh.get_parent() != pnode:
		_king_crown_mesh.get_parent().remove_child(_king_crown_mesh)
		pnode.add_child(_king_crown_mesh)
	_king_crown_mesh.position = Vector3(0.0, 1.58, 0.0)

func _on_mode_landed(team_idx: int, pawn_idx: int, final_st: int, roll: int) -> bool:
	if _gameplay_mode == "classic":
		return false
	if _gameplay_mode == "skill_card" and roll == 6:
		_ulti_charge[team_idx] = mini(100, int(_ulti_charge.get(team_idx, 0)) + 25)
	if _gameplay_mode == "king_crown" and final_st >= 56 and _king_crown_holder.size() == 2:
		if int(_king_crown_holder[0]) == team_idx and int(_king_crown_holder[1]) == pawn_idx:
			_set_chat("👑 %s FINISH MEMBAWA MAHKOTA EMAS — MENANG INSTAN!" % String((_players[team_idx] as Dictionary)["name"]))
			_on_team_finished(team_idx)
			return true
	if final_st < 0 or final_st > 50:
		return false
	var g_idx: int = (int(LudoBoardBuilder.START_TRACK_INDEX[team_idx]) + final_st) % 52
	var pw: Dictionary = (_pawns[team_idx] as Array)[pawn_idx] as Dictionary
	var pnode: Node3D = pw["node"] as Node3D

	if _gameplay_mode == "powerup" and _powerup_boxes.has(g_idx):
		if not _sync.can_run_authority():
			return false
		var bx: Node3D = _powerup_boxes[g_idx] as Node3D
		if is_instance_valid(bx):
			bx.queue_free()
		_powerup_boxes.erase(g_idx)
		var eff: int = randi() % 4
		var pu_msg: String = ""
		if eff == 0:
			_shield_turns["%d_%d" % [team_idx, pawn_idx]] = 2
			_spawn_shockwave(pnode.position, GOLD, 2.0)
			pu_msg = "🛡️ %s mendapat PERISAI EMAS (kebal 2 giliran)!" % String((_players[team_idx] as Dictionary)["name"])
			_set_chat(pu_msg)
		elif eff == 1:
			var nst: int = mini(50, final_st + 3)
			pw["steps"] = nst
			pnode.position = LudoBoardBuilder.pawn_world_pos(team_idx, pawn_idx, nst, _tile_h, _yard_elev, _lounge_enabled, _home_step_rise)
			_spawn_shockwave(pnode.position, NEON, 2.0)
			pu_msg = "⚡ %s dapat TURBO DASH +3 langkah!" % String((_players[team_idx] as Dictionary)["name"])
			_set_chat(pu_msg)
		elif eff == 2:
			# Swap dengan pion lawan terdepan di jalur luar
			var best_t: int = -1
			var best_p: int = -1
			var best_st: int = -1
			for ot in _active_teams:
				if int(ot) == team_idx:
					continue
				var olist: Array = _pawns[ot] as Array
				for opi in range(olist.size()):
					var ost: int = int((olist[opi] as Dictionary)["steps"])
					if ost >= 0 and ost <= 50 and ost > best_st:
						best_st = ost
						best_t = int(ot)
						best_p = opi
			if best_t >= 0:
				var opw: Dictionary = (_pawns[best_t] as Array)[best_p] as Dictionary
				var my_g: int = g_idx
				var opp_g: int = (int(LudoBoardBuilder.START_TRACK_INDEX[best_t]) + best_st) % 52
				var new_my_st: int = posmod(opp_g - int(LudoBoardBuilder.START_TRACK_INDEX[team_idx]), 52)
				var new_opp_st: int = posmod(my_g - int(LudoBoardBuilder.START_TRACK_INDEX[best_t]), 52)
				pw["steps"] = new_my_st
				opw["steps"] = new_opp_st
				pnode.position = LudoBoardBuilder.pawn_world_pos(team_idx, pawn_idx, new_my_st, _tile_h, _yard_elev, _lounge_enabled, _home_step_rise)
				(opw["node"] as Node3D).position = LudoBoardBuilder.pawn_world_pos(best_t, best_p, new_opp_st, _tile_h, _yard_elev, _lounge_enabled, _home_step_rise)
				_spawn_shockwave(pnode.position, Color(0.86, 0.36, 1.0), 2.2)
				pu_msg = "🔄 SWAP! %s bertukar posisi dengan %s!" % [String((_players[team_idx] as Dictionary)["name"]), String((_players[best_t] as Dictionary)["name"])]
				_set_chat(pu_msg)
		else:
			# Ranjau: pion lawan terdepan mundur 3 langkah
			for ot in _active_teams:
				if int(ot) == team_idx:
					continue
				var olist: Array = _pawns[ot] as Array
				for opi in range(olist.size()):
					var opw: Dictionary = olist[opi] as Dictionary
					var ost: int = int(opw["steps"])
					if ost >= 3 and ost <= 50:
						opw["steps"] = ost - 3
						(opw["node"] as Node3D).position = LudoBoardBuilder.pawn_world_pos(int(ot), opi, ost - 3, _tile_h, _yard_elev, _lounge_enabled, _home_step_rise)
						pu_msg = "💣 RANJAU! Pion %s terpental mundur 3 langkah!" % String((_players[ot] as Dictionary)["name"])
						_set_chat(pu_msg)
						break
				break
		# Respawn kotak di petak baru
		for _try in range(12):
			var rg: int = randi() % 52
			if not _safe_stars.has(rg) and not _powerup_boxes.has(rg):
				_spawn_powerup_box(rg)
				break
		_broadcast_gmode_state(pu_msg, true)

	elif _gameplay_mode == "reverse" and _reverse_portals.has(g_idx):
		_reverse_dir = -_reverse_dir
		_spawn_shockwave(pnode.position, Color(0.76, 0.36, 1.0), 2.4)
		var rev_msg: String = "🌀 PORTAL REVERSE! Arah giliran seluruh papan berbalik!"
		_set_chat(rev_msg)
		if _sync.can_run_authority():
			_broadcast_gmode_state(rev_msg, false)

	elif _gameplay_mode == "king_crown" and _king_crown_idx == g_idx:
		_king_crown_idx = -1
		_king_crown_holder = [team_idx, pawn_idx]
		_attach_king_crown_to(team_idx, pawn_idx)
		_spawn_shockwave(pnode.position, GOLD, 2.4)
		var cr_msg: String = "👑 %s mengambil MAHKOTA EMAS 3D!" % String((_players[team_idx] as Dictionary)["name"])
		_set_chat(cr_msg)
		if _sync.can_run_authority():
			_broadcast_gmode_state(cr_msg, false)
	return false

func _spawn_meteor_marker(tg: int) -> void:
	if _mode_props_root == null:
		return
	var mk := MeshInstance3D.new()
	var mm := TorusMesh.new()
	mm.inner_radius = 0.34
	mm.outer_radius = 0.44
	mk.mesh = mm
	mk.position = _track_world_at(tg, 0.06)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.18, 0.14)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.18, 0.14)
	mat.emission_energy_multiplier = 1.1
	mk.material_override = mat
	_mode_props_root.add_child(mk)
	_meteor_markers.append(mk)

func _broadcast_gmode_state(event_msg: String = "", include_pawns: bool = false) -> void:
	if _sync == null or not _sync.is_host() or _gameplay_mode == "classic":
		return
	var pu_keys: Array = []
	for k in _powerup_boxes.keys():
		pu_keys.append(int(k))
	var st: Dictionary = {
		"mode": _gameplay_mode,
		"rev": _reverse_dir,
		"tc": _turn_counter,
		"pu": pu_keys,
		"met": _meteor_targets.duplicate(),
		"sh": _shield_turns.duplicate(),
		"ul": _ulti_charge.duplicate(),
		"ci": _king_crown_idx,
		"ch": _king_crown_holder.duplicate(),
		"cp": _king_crown_pts.duplicate(),
		"msg": event_msg,
	}
	if include_pawns:
		var ps: Dictionary = {}
		for ti in _active_teams:
			var arr: Array = []
			for pw_v in (_pawns[ti] as Array):
				arr.append(int((pw_v as Dictionary)["steps"]))
			ps[str(int(ti))] = arr
		st["pawns"] = ps
	_sync.broadcast_gmode(st)

func _on_sync_peer_gmode(st: Dictionary) -> void:
	if st.is_empty():
		return
	if st.has("rev"):
		_reverse_dir = -1 if int(st["rev"]) < 0 else 1
	if st.has("tc"):
		_turn_counter = int(st["tc"])
	if st.get("sh") is Dictionary:
		_shield_turns = (st["sh"] as Dictionary).duplicate()
	if st.get("ul") is Dictionary:
		_ulti_charge.clear()
		for k in (st["ul"] as Dictionary).keys():
			_ulti_charge[int(k)] = int((st["ul"] as Dictionary)[k])
	if st.get("cp") is Dictionary:
		_king_crown_pts.clear()
		for k in (st["cp"] as Dictionary).keys():
			_king_crown_pts[int(k)] = int((st["cp"] as Dictionary)[k])

	# Sinkronisasi kotak Power-Up 3D
	if _gameplay_mode == "powerup" and st.get("pu") is Array:
		var want: Dictionary = {}
		for g_v in (st["pu"] as Array):
			want[int(g_v)] = true
		for old_g in _powerup_boxes.keys():
			if not want.has(int(old_g)):
				var bx: Node3D = _powerup_boxes[old_g] as Node3D
				if is_instance_valid(bx):
					bx.queue_free()
				_powerup_boxes.erase(old_g)
		for g_k in want.keys():
			if not _powerup_boxes.has(int(g_k)):
				_spawn_powerup_box(int(g_k))

	# Sinkronisasi zona Meteor 3D + VFX ledakan jika target lama baru saja meledak
	if _gameplay_mode == "meteor" and st.get("met") is Array:
		if not _meteor_targets.is_empty():
			for mg in _meteor_targets:
				var mpos: Vector3 = _track_world_at(int(mg), 0.10)
				_spawn_shockwave(mpos, Color(1.0, 0.25, 0.14), 2.4)
				_spawn_vfx_burst(mpos + Vector3(0.0, 0.4, 0.0), Color(1.0, 0.48, 0.14), 14, 1.5, 1.8)
		for mk in _meteor_markers:
			if is_instance_valid(mk):
				(mk as Node3D).queue_free()
		_meteor_markers.clear()
		_meteor_targets.clear()
		for tg_v in (st["met"] as Array):
			var tg: int = int(tg_v)
			_meteor_targets.append(tg)
			_spawn_meteor_marker(tg)

	# Sinkronisasi Mahkota Emas 3D
	if _gameplay_mode == "king_crown":
		if st.has("ci"):
			_king_crown_idx = int(st["ci"])
		if st.get("ch") is Array:
			_king_crown_holder = (st["ch"] as Array).duplicate()
			if _king_crown_holder.size() == 2:
				_attach_king_crown_to(int(_king_crown_holder[0]), int(_king_crown_holder[1]))

	# Sinkronisasi posisi pion yang berubah akibat Swap / Dash+3 / Ranjau / Meteor
	if st.get("pawns") is Dictionary:
		var ps: Dictionary = st["pawns"] as Dictionary
		for tk in ps.keys():
			var ti: int = int(tk)
			if not _pawns.has(ti) or not (ps[tk] is Array):
				continue
			var s_arr: Array = ps[tk] as Array
			var plist: Array = _pawns[ti] as Array
			for pi in range(mini(plist.size(), s_arr.size())):
				var nst: int = int(s_arr[pi])
				var pw_d: Dictionary = plist[pi] as Dictionary
				if int(pw_d["steps"]) != nst:
					pw_d["steps"] = nst
					(pw_d["node"] as Node3D).position = LudoBoardBuilder.pawn_world_pos(ti, pi, nst, _tile_h, _yard_elev, _lounge_enabled, _home_step_rise)

	var ev_msg: String = String(st.get("msg", "")).strip_edges()
	if ev_msg != "":
		_set_chat(ev_msg)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_confirm_exit()

func _confirm_exit() -> void:
	if _phase == "game_over" or _human_done_prompted:
		_request_exit()
		return
	if _exit_modal != null and is_instance_valid(_exit_modal):
		_exit_modal.visible = not _exit_modal.visible
		return
	if _hud_layer == null:
		_request_exit()
		return

	var ov := Control.new()
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	_hud_layer.add_child(ov)
	_exit_modal = ov

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.03, 0.09, 0.56)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(420, 0)
	card.add_theme_stylebox_override("panel", ToonStyle.with_margins(
		ToonStyle.sbox(ToonStyle.PANEL_BLUE, 26, ToonStyle.GOLD, 5, 7, 12), 26.0, 22.0, 26.0, 24.0))
	center.add_child(card)
	ToonKit.animate_pop_in(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var ttl := UiTheme.label("KELUAR PERMAINAN?", 22, GOLD, 5)
	vb.add_child(ttl)

	var msg := UiTheme.label("Yakin ingin keluar ke lobi utama?", 15, Color(0.86, 0.94, 1.0), 3)
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(msg)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(btn_row)

	var no_btn: Button = ToonKit.btn("TIDAK", "blue", 16, Vector2(160, 48))
	no_btn.pressed.connect(func():
		if _exit_modal != null and is_instance_valid(_exit_modal):
			_exit_modal.visible = false
	)
	btn_row.add_child(no_btn)

	var yes_btn: Button = ToonKit.btn("YA, KELUAR", "red", 16, Vector2(160, 48))
	yes_btn.pressed.connect(func():
		if _exit_modal != null and is_instance_valid(_exit_modal):
			_exit_modal.visible = false
		_request_exit()
	)
	btn_row.add_child(yes_btn)

# Simpan hasil ranking (termasuk peringkat AI) bila belum; aman dipanggil berulang
func _request_exit() -> void:
	if _human_done_prompted:
		_record_ranking_once()
	exit_requested.emit()

# True bila match Mabar sudah selesai sehingga pemain boleh tetap di room untuk rematch
func can_rematch_in_room() -> bool:
	return _phase == "game_over"

func _request_restart() -> void:
	if _human_done_prompted:
		_record_ranking_once()
	restart_requested.emit()

# Satu tim menyelesaikan semua pionnya: permainan terus berlanjut sampai tinggal satu tim tersisa
func _on_team_finished(team_idx: int) -> void:
	if _phase == "game_over":
		return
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
	var other_human_playing: bool = false
	if _is_local_pvp:
		for t in _active_teams:
			var ti_c: int = int(t)
			if ti_c != team_idx and not _team_done(ti_c) and not bool((_players.get(ti_c, {}) as Dictionary).get("is_ai", true)):
				other_human_playing = true
				break
	if not other_human_playing and team_idx == _human_team and not _human_done_prompted:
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
	if _phase == "game_over":
		return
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
	var is_party_pvp: bool = (_is_local_pvp and _local_pvp_human_count >= 2)
	if is_party_pvp:
		human_won = not bool(wpd.get("is_ai", true))
		human_place = 1
	if _finish_prompt != null and is_instance_valid(_finish_prompt):
		_finish_prompt.queue_free()
		_finish_prompt = null

	_refresh_hud()
	_record_ranking_once()

	var show_pd: Dictionary = wpd if is_party_pvp else hpd
	_play_victory_cinematic(winner_t, human_won, String(wpd["name"]), int(show_pd["stars"]), int(show_pd["captures"]), human_place)

func _record_ranking_once() -> void:
	if _recorded:
		return
	_recorded = true
	_last_match_reward = {}
	if _is_local_pvp and _local_pvp_human_count >= 2:
		return
	var placements_map: Dictionary = _compute_ludo_placements()
	var human_place: int = int(placements_map.get(_human_team, _active_teams.size()))
	var human_won: bool = (human_place == 1)
	var hpd: Dictionary = _players[_human_team] as Dictionary
	var pg: Node = get_node_or_null("/root/PlayGamesClient")
	if pg != null:
		pg.call("report_match", human_won, int(hpd.get("captures", 0)))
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
				"deaths": int(apd.get("deaths", 0)),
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
		var room_rep: Dictionary = {}
		if _phase == "game_over" and _sync != null:
			var ordered: Array = _active_teams.duplicate()
			ordered.sort_custom(func(a, b) -> bool: return int(placements_map.get(int(a), 9)) < int(placements_map.get(int(b), 9)))
			if _sync.is_guest() and _sync.remote_end_placements.size() == _active_teams.size():
				ordered = _sync.remote_end_placements.duplicate()
			var caps: Dictionary = {}
			var dths: Dictionary = {}
			for t in _active_teams:
				caps[int(t)] = int((_players.get(t, {}) as Dictionary).get("captures", 0))
				dths[int(t)] = int((_players.get(t, {}) as Dictionary).get("deaths", 0))
			room_rep = _sync.room_report(ordered, caps, dths)
		var res_v: Variant = rc.call("record_match_result", {
			"ludo_room": room_rep if not room_rep.is_empty() else null,
			"match_id": m_id,
			"won": human_won,
			"mode": "ludo",
			"map_id": _board_id,
			"difficulty": _difficulty,
			"kills": int(hpd["captures"]),
			"deaths": int(hpd.get("deaths", 0)),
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
	dim.color = Color(0.01, 0.03, 0.09, 0.56)
	_hud_layer.add_child(dim)
	_victory_panel = dim

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(cc)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 420)
	card.add_theme_stylebox_override("panel", ToonStyle.with_margins(
		ToonStyle.sbox(ToonStyle.PANEL_BLUE, 28, ToonStyle.GOLD if human_won else ToonStyle.PANEL_LIGHT, 5, 7, 14), 22.0, 18.0, 22.0, 20.0))
	cc.add_child(card)
	ToonKit.animate_pop_in(card)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	_play_endgame_celebration(human_won)
	card.custom_minimum_size = Vector2(560, 420)
	var title_row := HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", 10)
	vb.add_child(title_row)
	if human_won and ResourceLoader.exists("res://assets/ui/toon/icon_bp_crown.png"):
		var cr := TextureRect.new()
		cr.texture = load("res://assets/ui/toon/icon_bp_crown.png") as Texture2D
		cr.custom_minimum_size = Vector2(34, 34)
		cr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		title_row.add_child(cr)
	var is_party_pvp: bool = (_is_local_pvp and _local_pvp_human_count >= 2)
	var title_s: String = ("🏆 %s JUARA!" % winner_name.to_upper()) if (is_party_pvp and human_won) else (("🤖 %s MENANG!" % winner_name.to_upper()) if is_party_pvp else ("JUARA LUDO 3D!" if human_won else "KALAH · COBA LAGI!"))
	var title_col: Color = ToonStyle.GOLD if human_won else Color(1.0, 0.62, 0.66)
	title_row.add_child(UiTheme.label(title_s, 26, title_col, 6))
	if human_won:
		ToonKit.spawn_reward_burst(dim, Vector2(640, 320), "res://assets/ui/toon/icon_bp_coins.png", 12)
	var stage_3d: Control = _make_endgame_3d_stage(human_won)
	vb.add_child(stage_3d)
	var stat_line: String = ("Pemenang: %s  ·  Bintang %d  ·  Makan: %d" % [winner_name, stars, caps]) if is_party_pvp else ("Pemenang: %s  ·  Peringkat #%d  ·  Bintang %d  ·  Makan: %d" % [winner_name, placement, stars, caps])
	vb.add_child(UiTheme.label(stat_line, 14, Color(0.90, 0.96, 1.0), 3))

	var rp_d: int = int(_last_match_reward.get("rp_delta", 0))
	var xp_d: int = int(_last_match_reward.get("xp_delta", 0))
	var vp_d: int = int(_last_match_reward.get("vp_delta", 0))
	var tier_s: String = String(_last_match_reward.get("tier", ""))
	var rp_sign: String = "+" if rp_d >= 0 else ""
	var rank_txt: String = "Rank: menyinkronkan PTS..." if (_is_online_mabar() and rp_d == 0) else ("Rank: %s%d PTS" % [rp_sign, rp_d])
	var rew_txt: String = ("Mode Mabar 1 HP (Pass & Play)  ·  %d Pemain" % _active_teams.size()) if is_party_pvp else ("%s  ·  +%d XP  ·  +%d VP%s" % [rank_txt, xp_d, vp_d, ("  ·  " + tier_s) if tier_s != "" else ""])
	_victory_rew_lbl = UiTheme.label(rew_txt, 13, GOLD if (is_party_pvp or rp_d >= 0) else Color(1.0, 0.56, 0.56), 2)
	vb.add_child(_victory_rew_lbl)

	# Tabel ringkas klasemen peserta (Pemain + AI Ludo) & perubahan PTS
	var st_panel := PanelContainer.new()
	st_panel.add_theme_stylebox_override("panel", ToonStyle.with_margins(ToonStyle.sbox(ToonStyle.PANEL_DEEP, 16, ToonStyle.PANEL_LIGHT, 2, 4, 4), 12.0, 8.0, 12.0, 10.0))
	vb.add_child(st_panel)
	_victory_standings_box = VBoxContainer.new()
	_victory_standings_box.add_theme_constant_override("separation", 4)
	st_panel.add_child(_victory_standings_box)
	_populate_victory_standings({})

	# Dengarkan balasan server untuk menampilkan perubahan PTS resmi Pemain & AI Ludo
	var rc: Node = get_node_or_null("/root/RankingClient")
	if rc != null and rc.has_signal("sync_completed"):
		var cb := Callable(self, "_on_victory_sync_completed")
		if not rc.is_connected("sync_completed", cb):
			rc.connect("sync_completed", cb, CONNECT_ONE_SHOT)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	vb.add_child(btn_row)

	var replay_b: Button = ToonKit.btn("MAIN LAGI", "green", 17, Vector2(178, 50))
	replay_b.pressed.connect(func(): _request_restart())
	btn_row.add_child(replay_b)

	var home_b: Button = ToonKit.btn("LOBI UTAMA", "blue", 16, Vector2(178, 50))
	home_b.pressed.connect(func(): _request_exit())
	btn_row.add_child(home_b)

func _populate_victory_standings(server_data: Dictionary) -> void:
	if _victory_standings_box == null or not is_instance_valid(_victory_standings_box):
		return
	for ch in _victory_standings_box.get_children():
		ch.queue_free()

	var local_map: Dictionary = {}
	var local_st: Variant = _last_match_reward.get("match_standings", [])
	if local_st is Array:
		for ls in (local_st as Array):
			if ls is Dictionary:
				var lsd: Dictionary = ls as Dictionary
				if bool(lsd.get("is_human", false)):
					local_map["__me__"] = lsd
				var lpid: String = String(lsd.get("player_id", "")).strip_edges()
				if lpid != "":
					local_map[lpid] = lsd

	var ai_map: Dictionary = {}
	var ai_arr: Variant = server_data.get("ai_updates", [])
	if ai_arr is Array:
		for au in (ai_arr as Array):
			if au is Dictionary:
				ai_map[String((au as Dictionary).get("player_id", ""))] = au as Dictionary

	var is_party_pvp: bool = (_is_local_pvp and _local_pvp_human_count >= 2)
	var placements_map: Dictionary = _compute_ludo_placements()
	var rows: Array = []
	for ti in _active_teams:
		var pd: Dictionary = _players.get(ti, {}) as Dictionary
		var is_me: bool = (int(ti) == _winner_team) if is_party_pvp else (int(ti) == _human_team)
		var is_ai_r: bool = bool(pd.get("is_ai", true))
		var ad: Dictionary = _match_ai_teams.get(ti, {}) as Dictionary
		var pid: String = String(ad.get("player_id", pd.get("player_id", "")))
		var pl: int = int(placements_map.get(ti, _active_teams.size()))
		var nm: String = String(pd.get("name", pid))
		var rp_after: int = -1
		var rp_delta: int = 0
		var has_delta: bool = false
		if not is_party_pvp:
			if is_me:
				if server_data.has("rank_points"):
					rp_after = int(server_data.get("rank_points", 0))
					rp_delta = int(server_data.get("rp_delta", 0))
					has_delta = true
				elif local_map.has("__me__"):
					var me_loc: Dictionary = local_map["__me__"] as Dictionary
					rp_after = int(me_loc.get("rp_after", PlayerProfile.rank_points()))
					rp_delta = int(me_loc.get("rp_delta", 0))
					has_delta = not _is_online_mabar()
				else:
					rp_after = PlayerProfile.rank_points()
			elif ai_map.has(pid):
				var au_d: Dictionary = ai_map[pid] as Dictionary
				rp_after = int(au_d.get("rp_after", int(ad.get("rank_points", 0))))
				rp_delta = int(au_d.get("rp_delta", 0))
				has_delta = true
			elif local_map.has(pid):
				var ai_loc: Dictionary = local_map[pid] as Dictionary
				rp_after = int(ai_loc.get("rp_after", int(ad.get("rank_points", 0))))
				rp_delta = int(ai_loc.get("rp_delta", 0))
				has_delta = not _is_online_mabar()
			elif ad.has("rank_points"):
				rp_after = int(ad.get("rank_points", 0))
		rows.append({
			"place": pl,
			"name": nm,
			"is_me": is_me,
			"is_ai": is_ai_r,
			"finished": int(pd.get("finished", 0)),
			"captures": int(pd.get("captures", 0)),
			"rp_after": rp_after,
			"rp_delta": rp_delta,
			"has_delta": has_delta,
		})

	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["place"]) < int(b["place"]))
	for r in rows:
		var pl_i: int = int(r["place"])
		var tag: String = (" 🤖" if bool(r["is_ai"]) else " 👤") if is_party_pvp else (" ★" if bool(r["is_me"]) else "")
		var pts_s: String = ""
		if is_party_pvp:
			pts_s = "🏁 %d/%d  ⚔ %d" % [int(r["finished"]), _pawns_per_player, int(r["captures"])]
		elif int(r["rp_after"]) >= 0:
			pts_s = "%d PTS" % int(r["rp_after"])
			if bool(r["has_delta"]):
				var d_i: int = int(r["rp_delta"])
				var sg: String = "+" if d_i >= 0 else ""
				pts_s += " (%s%d)" % [sg, d_i]
		var col: Color = GOLD if bool(r["is_me"]) else Color(0.84, 0.93, 1.0)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		_victory_standings_box.add_child(hb)
		var nl := UiTheme.label("#%d  %s%s" % [pl_i, String(r["name"]), tag], 13, col, 2)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(nl)
		var d_col: Color = Color(0.24, 0.94, 0.56) if (bool(r["has_delta"]) and int(r["rp_delta"]) > 0) else (Color(1.0, 0.54, 0.54) if (bool(r["has_delta"]) and int(r["rp_delta"]) < 0) else Color(0.74, 0.88, 1.0))
		var rl := UiTheme.label(pts_s, 13, d_col, 2)
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hb.add_child(rl)

func _on_victory_sync_completed(ok: bool, d: Dictionary) -> void:
	if not ok or not (d is Dictionary) or d.is_empty():
		return
	if _victory_rew_lbl != null and is_instance_valid(_victory_rew_lbl):
		var rp_d: int = int(d.get("rp_delta", _last_match_reward.get("rp_delta", 0)))
		var xp_d: int = int(d.get("xp_delta", _last_match_reward.get("xp_delta", 0)))
		var vp_d: int = int(d.get("vp_delta", _last_match_reward.get("vp_delta", 0)))
		var tier_s: String = String(d.get("tier", _last_match_reward.get("tier", "")))
		var rp_sign: String = "+" if rp_d >= 0 else ""
		var rank_txt: String = "Rank: %s%d PTS" % [rp_sign, rp_d] if rp_d != 0 else "Rank: +0 PTS"
		_victory_rew_lbl.text = "%s  ·  +%d XP  ·  +%d VP%s" % [rank_txt, xp_d, vp_d, ("  ·  " + tier_s) if tier_s != "" else ""]
		_victory_rew_lbl.add_theme_color_override("font_color", GOLD if rp_d >= 0 else Color(1.0, 0.56, 0.56))
	_populate_victory_standings(d)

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
	if not _team_done(team_idx):
		_sync.mark_team_quit(team_idx)
	var pd: Dictionary = _players[team_idx] as Dictionary
	pd["is_ai"] = true
	_ai_team_diff[team_idx] = "hard"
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
	var duel: bool = _active_teams.size() == 2 and _phase != "game_over" and not _team_done(team_idx)
	_apply_team_ai_takeover(team_idx, not duel)
	if duel:
		_finish_by_forfeit()

# Duel: lawan keluar di tengah jalan -> pertandingan selesai, pemain yang bertahan menang
func _finish_by_forfeit() -> void:
	_finish_order = [_human_team]
	_set_chat("🏆 Lawan keluar — kamu menang!")
	_finish_game(_human_team)
	# Host lama sudah pergi: pemain ini yang menutup status match di server Mabar
	if _sync.host_left():
		var mn: Node = get_node_or_null("/root/MabarNet")
		if mn != null and bool(mn.get("is_host")):
			mn.call("send_packet", {"t": "ludo_end", "placements": [_human_team]})

func _on_sync_connection_lost() -> void:
	if _phase == "game_over":
		return
	if _sync.host_left() and _active_teams.size() == 2 and not _team_done(_sync.host_team()):
		_finish_by_forfeit()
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
	if _retaliate_btn != null and _retaliate_btn.visible and Time.get_ticks_msec() >= _retaliate_hide_ms:
		_retaliate_btn.visible = false
	_anim_t += delta
	var cine_dirty: bool = false
	if _cam_shake_amp > 0.001:
		_cam_shake_amp = maxf(0.0, _cam_shake_amp - delta * 1.15)
		cine_dirty = true
	if _victory_orbit_active:
		_cam_orbit_yaw += delta * 0.42
		cine_dirty = true
		_victory_vfx_cd -= delta
		if _victory_vfx_cd <= 0.0:
			_victory_vfx_cd = 2.35
			var wcol: Color = (_team_colors[_winner_team] as Color) if (_winner_team >= 0 and _winner_team < _team_colors.size()) else GOLD
			var ctr_p: Vector3 = LudoBoardBuilder.center_portal_pos(_tile_h, _home_step_rise)
			LudoVfx.spawn_firework(self, ctr_p + Vector3(randf_range(-3.8, 3.8), 0.1, randf_range(-3.8, 3.8)), wcol, randf_range(4.4, 5.8))
			LudoVfx.spawn_confetti_rain(self, ctr_p, 16, 4.2, 5.4)
	if cine_dirty:
		_apply_camera_pose()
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
					rim_m.emission = tc.lightened(0.32)
					rim_m.emission_energy_multiplier = lerpf(0.28, 0.62, neon_pulse)
				else:
					rim_m.emission = Color(0.90, 0.92, 0.96)
					rim_m.emission_energy_multiplier = 0.02
			if flr_m != null:
				if is_turn_yard:
					flr_m.emission = tc.lightened(0.14)
					flr_m.emission_energy_multiplier = lerpf(0.05, 0.16, neon_pulse)
				else:
					flr_m.emission = tc.darkened(0.10)
					flr_m.emission_energy_multiplier = 0.0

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
				if is_local_r and not (_is_local_pvp and _local_pvp_human_count > 1):
					_dice_val_lbl.text = "GILIRANMU · %ds" % sec_left
				else:
					_dice_val_lbl.text = "GILIRAN %s · %ds" % [String(cur_pd.get("name", "")).to_upper(), sec_left]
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
			if is_local_p:
				if _is_local_pvp and _local_pvp_human_count > 1:
					_dice_val_lbl.text = "%s PILIH · %ds" % [String((_players.get(cur_pick_t, {}) as Dictionary).get("name", "")).to_upper(), pick_left]
				else:
					_dice_val_lbl.text = "PILIH PION · %ds" % pick_left
			else:
				_dice_val_lbl.text = "MENUNGGU %s · %ds" % [String((_players.get(cur_pick_t, {}) as Dictionary).get("name", "")).to_upper(), pick_left]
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
			# Gravitasi jatuh ke tengah basecamp tim aktif + anti-tembus pion di sudut markas
			_dice_vel.y -= 36.0 * delta
			_dice_node.position += _dice_vel * delta
			# Jaga dadu tetap di dalam arena tengah basecamp (±1.12 dari pusat markas)
			var dx_lim: float = 1.12
			var clamped_x: float = clampf(_dice_node.position.x, _dice_target_center.x - dx_lim, _dice_target_center.x + dx_lim)
			if clamped_x != _dice_node.position.x:
				_dice_node.position.x = clamped_x
				_dice_vel.x *= -0.45
			var clamped_z: float = clampf(_dice_node.position.z, _dice_target_center.z - dx_lim, _dice_target_center.z + dx_lim)
			if clamped_z != _dice_node.position.z:
				_dice_node.position.z = clamped_z
				_dice_vel.z *= -0.45
			_resolve_dice_pawn_collision(_current_team())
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
					_dice_settle_start_pos = _dice_node.position
					_dice_start_rot = _dice_node.basis.get_rotation_quaternion()
					var target_deg: Vector3 = LudoBoardBuilder.dice_rotation_for_value(_dice_val)
					_dice_target_rot = Basis.from_euler(Vector3(deg_to_rad(target_deg.x), deg_to_rad(target_deg.y), deg_to_rad(target_deg.z))).get_rotation_quaternion()
				else:
					_dice_vel.y = absf(_dice_vel.y) * 0.46
					# Arahkan pantulan perlahan kembali menuju pusat basecamp
					_dice_vel.x = _dice_vel.x * 0.35 + (_dice_target_center.x - _dice_node.position.x) * 2.2
					_dice_vel.z = _dice_vel.z * 0.35 + (_dice_target_center.z - _dice_node.position.z) * 2.2
					_dice_ang_vel *= 0.56
		elif _dice_state == "settling":
			_dice_settle_t += delta / 0.20
			var t_clamped: float = clampf(_dice_settle_t, 0.0, 1.0)
			var ease_out: float = 1.0 - pow(1.0 - t_clamped, 2.0)
			_dice_node.basis = Basis(_dice_start_rot.slerp(_dice_target_rot, ease_out))
			_dice_node.position.x = lerpf(_dice_settle_start_pos.x, _dice_target_center.x, ease_out)
			_dice_node.position.z = lerpf(_dice_settle_start_pos.z, _dice_target_center.z, ease_out)
			_dice_node.position.y = _dice_floor_y + sin(t_clamped * PI) * 0.16
			if t_clamped >= 1.0:
				_dice_node.basis = Basis(_dice_target_rot)
				_dice_node.position = Vector3(_dice_target_center.x, _dice_floor_y, _dice_target_center.z)
				_dice_state = "landed"
				_on_roll_finished()
	elif _dice_state == "hover":
		_dice_node.position.y = _dice_hover_pos.y + sin(_anim_t * 2.8) * 0.18
		_dice_node.rotate_y(delta * 0.65)


func _on_sync_peer_skin(team_idx: int, pawn_id: String, dice_id_remote: String, flag_id_remote: String = "") -> void:
	if team_idx == _human_team or team_idx < 0 or team_idx >= _team_colors.size():
		return
	var tc: Color = _team_colors[team_idx] as Color

	# 1. Sinkronkan pion 3D lawan
	var clean_pid: String = pawn_id.strip_edges()
	if clean_pid != "":
		_team_pawn_ids[team_idx] = clean_pid
	if clean_pid != "" and _pawns.has(team_idx):
		var plist: Array = _pawns[team_idx] as Array
		for pi in range(plist.size()):
			var pinfo: Dictionary = plist[pi] as Dictionary
			var old_node: Node3D = pinfo.get("node", null) as Node3D
			if old_node == null or not is_instance_valid(old_node):
				continue
			var old_pos: Vector3 = old_node.position
			var old_rot: Vector3 = old_node.rotation
			var built_p: Dictionary = LudoBoardBuilder.create_pawn_mesh(tc, {}, pi + 1, clean_pid)
			var new_node: Node3D = built_p["root"] as Node3D
			new_node.position = old_pos
			new_node.rotation = old_rot
			add_child(new_node)
			var sb: StaticBody3D = built_p["body"] as StaticBody3D
			sb.set_meta("team", team_idx)
			sb.set_meta("pawn", pi)
			old_node.queue_free()
			pinfo["node"] = new_node
			pinfo["ring"] = built_p["ring"]
			pinfo["callout"] = built_p["callout"]
			pinfo["idle"] = built_p.get("idle", null)

	# 2. Sinkronkan skin dadu 3D lawan
	var clean_did: String = dice_id_remote.strip_edges().to_lower()
	if clean_did != "" and _team_dice_nodes.has(team_idx):
		var old_dn: Node3D = _team_dice_nodes[team_idx] as Node3D
		var was_active: bool = (old_dn == _dice_node)
		var d_def: Dictionary = LudoCatalog.load_dice_def(clean_did)
		var new_dn: Node3D = LudoBoardBuilder.create_dice_mesh(d_def)
		new_dn.scale = Vector3(0.86, 0.86, 0.86)
		new_dn.position = old_dn.position if old_dn != null else _yard_hover_pos(team_idx)
		new_dn.quaternion = old_dn.quaternion if old_dn != null else Quaternion.IDENTITY
		new_dn.visible = was_active
		add_child(new_dn)
		if old_dn != null and is_instance_valid(old_dn):
			old_dn.queue_free()
		_team_dice_nodes[team_idx] = new_dn
		_team_dice_ids[team_idx] = clean_did
		if was_active:
			_dice_node = new_dn

	# 3. Sinkronkan bendera sudut + emblem esport lantai benteng lawan
	var clean_fid: String = flag_id_remote.strip_edges().to_lower()
	if clean_fid != "":
		var f_def: Dictionary = LudoCatalog.load_flag_def(clean_fid)
		if team_idx < _yard_flags.size() and _yard_flags[team_idx] is Dictionary:
			var cmat: StandardMaterial3D = (_yard_flags[team_idx] as Dictionary).get("cloth_mat", null) as StandardMaterial3D
			if cmat != null:
				var ftex: Texture2D = LudoBoardBuilder._generate_flag_texture(f_def, tc)
				cmat.albedo_texture = ftex
				if cmat.emission_enabled:
					cmat.emission_texture = ftex
		if _yard_neons.has(team_idx) and _yard_neons[team_idx] is Dictionary:
			var emat: StandardMaterial3D = (_yard_neons[team_idx] as Dictionary).get("emb_mat", null) as StandardMaterial3D
			if emat != null:
				var etex: Texture2D = LudoBoardBuilder._generate_emblem_texture(f_def, tc)
				emat.albedo_texture = etex
				if emat.emission_enabled:
					emat.emission_texture = etex

func _trigger_pawn_emote(team_idx: int, pawn_idx: int, kind: String) -> void:
	if not _pawns.has(team_idx):
		return
	var plist: Array = _pawns[team_idx] as Array
	if pawn_idx < 0 or pawn_idx >= plist.size():
		return
	var piv: Node = (plist[pawn_idx] as Dictionary).get("idle", null) as Node
	if piv != null and is_instance_valid(piv) and piv.has_method("play_emote"):
		piv.call("play_emote", kind)

func _trigger_team_emote(team_idx: int, kind: String) -> void:
	if not _pawns.has(team_idx):
		return
	var plist: Array = _pawns[team_idx] as Array
	for i in range(plist.size()):
		_trigger_pawn_emote(team_idx, i, kind)

func _pick_emote_target(from_team: int) -> int:
	if _last_attacker_team >= 0 and _last_attacker_team != from_team and _active_teams.has(_last_attacker_team):
		return _last_attacker_team
	var cur_t: int = _current_team()
	if cur_t != from_team and _active_teams.has(cur_t):
		return cur_t
	for ti in _active_teams:
		if int(ti) != from_team:
			return int(ti)
	return from_team

func _show_emote_tab(tab_i: int) -> void:
	_emote_grid.visible = tab_i == 0
	if _action_grid != null:
		_action_grid.visible = tab_i == 1
	_gift_grid.visible = tab_i == 2
	_gift_target_box.visible = tab_i == 2
	var tab_cols: Array = [NEON, Color(1.0, 0.36, 0.84), GOLD]
	for i in _emote_tab_btns.size():
		var tc_b: Color = tab_cols[i] as Color if i < tab_cols.size() else NEON
		LobbyKit.style_segment(_emote_tab_btns[i] as Button, i == tab_i, tc_b)
	if tab_i == 2:
		_refresh_gift_targets()

func _current_gift_target() -> int:
	if _gift_target >= 0 and _gift_target != _human_team and _active_teams.has(_gift_target):
		return _gift_target
	return _pick_emote_target(_human_team)

func _refresh_gift_targets() -> void:
	if _gift_target_row == null:
		return
	for old in _gift_target_row.get_children():
		_gift_target_row.remove_child(old)
		old.queue_free()
	var sel: int = _current_gift_target()
	for ti_v in _active_teams:
		var ti: int = int(ti_v)
		if ti == _human_team:
			continue
		var b := Button.new()
		b.text = String((_players.get(ti, {}) as Dictionary).get("name", "Lawan"))
		b.clip_text = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 72)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 20)
		LobbyKit.style_segment(b, ti == sel, _team_colors[ti] as Color)
		if ti != sel:
			b.add_theme_color_override("font_color", (_team_colors[ti] as Color).lightened(0.35))
		b.pressed.connect(func():
			_gift_target = ti
			_refresh_gift_targets.call_deferred()
		)
		_gift_target_row.add_child(b)

func _execute_rich_emote(from_team: int, emote_id: String, target_team: int = -1) -> void:
	var em: Dictionary = LudoEmoteCatalog.find_emote(emote_id)
	var p_nm: String = String((_players.get(from_team, {}) as Dictionary).get("name", "Pemain"))
	if em.is_empty():
		_trigger_team_emote(from_team, emote_id)
		_set_chat("✨ %s: %s" % [p_nm, emote_id])
		return
	var icon_s: String = String(em.get("icon", "✨"))
	var title_s: String = String(em.get("title", emote_id))
	var msg_s: String = String(em.get("msg", title_s))
	var cat_s: String = String(em.get("category", "emote"))
	var panim: String = String(em.get("pawn_anim", "cheer"))
	var col: Color = Color(String(em.get("color", "#28dcff")))
	_trigger_team_emote(from_team, panim)

	if cat_s == "throw":
		var tgt: int = target_team if (target_team >= 0 and _active_teams.has(target_team) and target_team != from_team) else _pick_emote_target(from_team)
		var tgt_nm: String = String((_players.get(tgt, {}) as Dictionary).get("name", "Lawan"))
		var formatted: String = (msg_s % tgt_nm) if msg_s.find("%s") >= 0 else ("%s -> %s!" % [msg_s, tgt_nm])
		_set_chat("%s %s: %s" % [icon_s, p_nm, formatted])
		_launch_throwable_3d(from_team, tgt, emote_id, icon_s, col)
	elif cat_s == "action":
		_set_chat("%s %s: %s" % [icon_s, p_nm, msg_s])
		_play_sfx("victory" if panim == "victory" else "dice_hit", -1.5)
		if _pawns.has(from_team):
			var plist_a: Array = _pawns[from_team] as Array
			var spawned_vfx: int = 0
			for pw_v in plist_a:
				var pw: Dictionary = pw_v as Dictionary
				var pnode_a: Node3D = pw.get("node", null) as Node3D
				if pnode_a != null and is_instance_valid(pnode_a) and int(pw.get("steps", -1)) >= 0:
					LudoVfx.spawn_action_vfx(self, pnode_a.position, panim, col)
					spawned_vfx += 1
			if spawned_vfx == 0:
				LudoVfx.spawn_action_vfx(self, _yard_dice_center(from_team), panim, col)
	else:
		_set_chat("%s %s: %s" % [icon_s, p_nm, msg_s])
		_spawn_emote_bubble(from_team, icon_s, title_s, col, emote_id)

func _spawn_emote_bubble(team_idx: int, icon_txt: String, label_txt: String, col: Color, emote_id: String = "") -> void:
	LudoVfx.spawn_emote_bubble(self, _yard_dice_center(team_idx) + Vector3(0.0, 1.85, 0.0), icon_txt, label_txt, col, emote_id)

func _launch_throwable_3d(from_team: int, to_team: int, kind: String, icon_txt: String, col: Color) -> void:
	var start_p: Vector3 = _yard_dice_center(from_team) + Vector3(0.0, 1.4, 0.0)
	var end_p: Vector3 = _yard_dice_center(to_team) + Vector3(0.0, 0.9, 0.0)
	LudoVfx.launch_throwable_3d(self, start_p, end_p, kind, icon_txt, col, func():
		_spawn_emote_bubble(to_team, icon_txt, "BOOM!" if kind == "rocket" else "KENA!", col, "boom" if kind == "rocket" else kind)
		_trigger_team_emote(to_team, "cheer" if (kind == "flower" or kind == "tumpeng") else "dizzy")
		_play_sfx("ludo_kill" if kind == "rocket" or kind == "bolt" else "dice_hit", 1.0)
		if to_team == _human_team and from_team != _human_team:
			_show_retaliate_btn(from_team, kind)
	)

func _show_retaliate_btn(sender_team: int, gift_kind: String) -> void:
	if _retaliate_btn == null or not _active_teams.has(sender_team):
		return
	_retaliate_target = sender_team
	_retaliate_kind = gift_kind
	_retaliate_hide_ms = Time.get_ticks_msec() + 6500
	var s_nm: String = String((_players.get(sender_team, {}) as Dictionary).get("name", "Lawan"))
	if s_nm.length() > 12:
		s_nm = s_nm.substr(0, 11) + "…"
	_retaliate_btn.text = "⚡ BALAS %s!" % s_nm.to_upper()
	_retaliate_btn.visible = true
	_retaliate_btn.scale = Vector2(0.75, 0.75)
	var tw := create_tween()
	tw.tween_property(_retaliate_btn, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _on_retaliate_pressed() -> void:
	if _retaliate_btn != null:
		_retaliate_btn.visible = false
	if _retaliate_target < 0 or not _active_teams.has(_retaliate_target):
		return
	var tgt: int = _retaliate_target
	var reply_id: String = _retaliate_kind
	# Gunakan gift yang sama bila terbuka; jika tidak, pilih gift lempar pertama yang terbuka
	var em: Dictionary = LudoEmoteCatalog.find_emote(reply_id)
	if em.is_empty() or not LudoEmoteCatalog.is_unlocked(reply_id):
		reply_id = ""
		for e_v in LudoEmoteCatalog.all_emotes():
			var ed: Dictionary = e_v as Dictionary
			if String(ed.get("category", "")) == "throw" and LudoEmoteCatalog.is_unlocked(String(ed.get("id", ""))):
				reply_id = String(ed.get("id", ""))
				break
	if reply_id == "":
		return
	_emote_cooldown_until = Time.get_ticks_msec() + 1800
	_execute_rich_emote(_human_team, reply_id, tgt)
	if _is_online_mabar():
		_sync.broadcast_my_emote("%s:%d" % [reply_id, tgt])

func _on_sync_peer_emote(team_idx: int, kind: String) -> void:
	if team_idx == _human_team or kind == "":
		return
	var parts: PackedStringArray = kind.split(":", false, 1)
	var eid: String = parts[0]
	var tgt: int = int(parts[1]) if parts.size() >= 2 else -1
	_execute_rich_emote(team_idx, eid, tgt)

func _spawn_shockwave(pos: Vector3, col: Color, max_scale: float = 2.4) -> void:
	LudoVfx.spawn_shockwave(self, pos, col, max_scale)

func _spawn_vfx_burst(pos: Vector3, col: Color, count: int = 12, spread: float = 1.4, height: float = 1.6) -> void:
	LudoVfx.spawn_vfx_burst(self, pos, col, count, spread, height)

func _show_cinematic_banner(title_txt: String, sub_txt: String, accent: Color, hold_sec: float = 0.95) -> void:
	if _hud_layer == null or not is_inside_tree():
		return
	if _cine_banner != null and is_instance_valid(_cine_banner):
		_cine_banner.queue_free()
		_cine_banner = null
	var host := CenterContainer.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	host.offset_top = 68.0
	host.offset_bottom = 152.0
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(host)
	_cine_banner = host

	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", _panel_sb(Color(0.04, 0.06, 0.14, 0.90), accent, 18, 3))
	host.add_child(pill)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(vb)

	var l1 := UiTheme.label(title_txt, 22, accent.lightened(0.25), 5)
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(l1)
	if sub_txt != "":
		var l2 := UiTheme.label(sub_txt, 13, Color(0.94, 0.96, 1.0), 3)
		l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(l2)

	pill.pivot_offset = Vector2(180, 32)
	pill.scale = Vector2(0.72, 0.72)
	pill.modulate.a = 0.0
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.set_parallel(true)
	tw.tween_property(pill, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(pill, "modulate:a", 1.0, 0.14)
	tw.chain().tween_interval(hold_sec)
	tw.chain().tween_property(pill, "modulate:a", 0.0, 0.24)
	tw.chain().tween_callback(func():
		if is_instance_valid(host):
			host.queue_free()
		if _cine_banner == host:
			_cine_banner = null
	)

func _play_capture_cinematic(impact_pos: Vector3, attacker_col: Color, _attacker_name: String, _victim_name: String) -> void:
	LudoVfx.spawn_capture_impact(self, impact_pos, attacker_col)
	if _phase == "game_over" or _victory_orbit_active:
		return
	# Kamera tetap normal & stabil tanpa popup card tulisan agar layar gameplay bersih
	_cam_shake_amp = 0.06

func _play_victory_cinematic(winner_t: int, human_won: bool, winner_name: String, stars: int, caps: int, placement: int) -> void:
	Engine.time_scale = 1.0
	var wcol: Color = (_team_colors[winner_t] as Color) if (winner_t >= 0 and winner_t < _team_colors.size()) else GOLD
	var ctr_p: Vector3 = LudoBoardBuilder.center_portal_pos(_tile_h, _home_step_rise)

	# 1. Kamera orbit 360° nyaman dengan jarak normal
	_cam_cine_mode = "victory"
	_cam_cine_target = ctr_p + Vector3(0.0, 0.35, 0.0)
	_cam_cine_dist = 18.5
	_cam_cine_pitch = deg_to_rad(38.0)
	_cam_cine_yaw_off = 0.0
	_cancel_turn_camera_rotate(false)
	_cancel_camera_pose_tween()
	_victory_orbit_active = true
	_victory_vfx_cd = 2.2
	if _cam_cine_tw != null and _cam_cine_tw.is_valid():
		_cam_cine_tw.kill()
	_cam_cine_tw = create_tween()
	_cam_cine_tw.set_ignore_time_scale(true)
	_cam_cine_tw.tween_method(func(w: float):
		_cam_cine_weight = w
		_apply_camera_pose()
	, _cam_cine_weight, 1.0, 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	# 2. Selebrasi pion + VFX Gelombang 1, 2, 3 (Pilar Cahaya, Kembang Api 3D, Hujan Confetti)
	_play_sfx("victory", 2.5)
	_pulse_backdrop(GOLD if human_won else wcol, 0.48)
	for ti in _active_teams:
		if int(ti) == winner_t:
			_trigger_team_emote(int(ti), "dance")
		else:
			_trigger_team_emote(int(ti), "dizzy")

	LudoVfx.spawn_capture_impact(self, ctr_p, GOLD if human_won else wcol)
	LudoVfx.spawn_firework(self, ctr_p + Vector3(0.0, 0.1, 0.0), GOLD, 5.4)
	LudoVfx.spawn_confetti_rain(self, ctr_p, 30, 4.8, 6.0)

	get_tree().create_timer(0.62, true, false, true).timeout.connect(func():
		if not is_inside_tree():
			return
		LudoVfx.spawn_firework(self, ctr_p + Vector3(-3.4, 0.0, -2.0), NEON, 5.0)
		LudoVfx.spawn_firework(self, ctr_p + Vector3(3.4, 0.0, 2.0), wcol, 5.2)
	)
	get_tree().create_timer(1.28, true, false, true).timeout.connect(func():
		if not is_inside_tree():
			return
		LudoVfx.spawn_firework(self, ctr_p + Vector3(-2.6, 0.0, 2.8), Color(1.0, 0.38, 0.76), 5.3)
		LudoVfx.spawn_firework(self, ctr_p + Vector3(2.6, 0.0, -2.8), GOLD, 5.5)
		LudoVfx.spawn_confetti_rain(self, ctr_p, 26, 5.2, 6.2)
	)

	# 3. Banner perayaan sinematik 1.9 detik, lalu tampilkan modal hasil di atas panggung yang tetap berputar
	var b_title: String = "JUARA LUDO 3D!" if human_won else "PEMENANG: %s!" % winner_name.to_upper()
	var b_sub: String = "SELAMAT %s · PERINGKAT #%d" % [winner_name.to_upper(), placement]
	_show_cinematic_banner(b_title, b_sub, GOLD if human_won else wcol, 1.85)

	get_tree().create_timer(2.10, true, false, true).timeout.connect(func():
		if is_inside_tree() and _victory_panel == null:
			_show_victory_modal(human_won, winner_name, stars, caps, placement)
	)

func _play_endgame_celebration(human_won: bool) -> void:
	var focus_t: int = _winner_team if (_is_local_pvp and _local_pvp_human_count >= 2 and _winner_team >= 0) else _human_team
	for ti in _active_teams:
		if human_won:
			if int(ti) == focus_t:
				_trigger_team_emote(int(ti), "dance")
			else:
				_trigger_team_emote(int(ti), "dizzy")
		else:
			if int(ti) == focus_t:
				_trigger_team_emote(int(ti), "dizzy")
			else:
				_trigger_team_emote(int(ti), "dance")
	if human_won:
		_spawn_shockwave(Vector3(0.0, _tile_h + 0.6, 0.0), GOLD, 4.2)
		_spawn_vfx_burst(Vector3(0.0, _tile_h + 1.2, 0.0), GOLD, 22, 3.0, 3.0)
		get_tree().create_timer(0.55).timeout.connect(func():
			if is_inside_tree():
				_spawn_vfx_burst(Vector3(-2.4, _tile_h + 1.2, -1.6), NEON, 16, 2.4, 2.6)
				_spawn_vfx_burst(Vector3(2.4, _tile_h + 1.2, 1.6), Color(1.0, 0.38, 0.76), 16, 2.4, 2.6)
		)

func _make_endgame_3d_stage(human_won: bool) -> Control:
	# Podium 3D: semua peserta berdiri menurut peringkat akhir (juara 1 di tengah & paling tinggi)
	var placements_map: Dictionary = _compute_ludo_placements()
	var order: Array = _active_teams.duplicate()
	order.sort_custom(func(a, b) -> bool: return int(placements_map.get(int(a), 9)) < int(placements_map.get(int(b), 9)))
	var cnt: int = clampi(order.size(), 1, 4)
	var arrange: Array = [[1], [2, 1], [2, 1, 3], [2, 1, 3, 4]][cnt - 1] # urutan kiri → kanan menurut peringkat
	var heights: Dictionary = {1: 0.62, 2: 0.42, 3: 0.28, 4: 0.14}
	var block_cols: Dictionary = {1: Color(1.0, 0.78, 0.20), 2: Color(0.80, 0.84, 0.92), 3: Color(0.82, 0.52, 0.26), 4: Color(0.34, 0.40, 0.56)}

	var wrap := PanelContainer.new()
	wrap.custom_minimum_size = Vector2(440, 190)
	wrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var wsb := _panel_sb(Color(0.03, 0.07, 0.18, 0.94), GOLD if human_won else Color(0.98, 0.40, 0.52, 0.80), 14, 4)
	wrap.add_theme_stylebox_override("panel", wsb)

	var svc := SubViewportContainer.new()
	svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	wrap.add_child(svc)

	var svp := SubViewport.new()
	svp.transparent_bg = true
	svp.own_world_3d = true
	svp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(svp)

	var stg := Node3D.new()
	svp.add_child(stg)

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 1.45, 4.5)
	cam.fov = 36.0
	stg.add_child(cam)
	cam.look_at(Vector3(0.0, 0.82, 0.0), Vector3.UP)

	var dl := DirectionalLight3D.new()
	dl.rotation_degrees = Vector3(-36.0, 24.0, 0.0)
	dl.light_color = Color(1.0, 0.95, 0.80) if human_won else Color(0.70, 0.84, 1.0)
	dl.light_energy = 1.65
	stg.add_child(dl)

	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.65, 0.72, 0.88)
	env.ambient_light_energy = 0.95
	var we := WorldEnvironment.new()
	we.environment = env
	stg.add_child(we)

	# Lantai panggung
	var floor_m := MeshInstance3D.new()
	var fbm := BoxMesh.new()
	fbm.size = Vector3(float(cnt) * 1.0 + 0.7, 0.06, 1.3)
	floor_m.mesh = fbm
	floor_m.position = Vector3(0.0, -0.03, 0.0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.12, 0.10, 0.22)
	fmat.metallic = 0.6; fmat.roughness = 0.3
	floor_m.material_override = fmat
	stg.add_child(floor_m)

	var place_to_team: Dictionary = {}
	for k in range(order.size()):
		place_to_team[int(placements_map.get(int(order[k]), k + 1))] = int(order[k])

	var emoters: Array = [] # [{"node": idle, "place": int}]
	for si in range(arrange.size()):
		var place: int = int(arrange[si])
		var team_i: int = int(place_to_team.get(place, -1))
		if team_i < 0 or team_i >= _team_colors.size():
			continue
		var h: float = float(heights[place])
		var x: float = (float(si) - float(arrange.size() - 1) * 0.5) * 1.0

		var blk := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.86, h, 0.86)
		blk.mesh = bm
		blk.position = Vector3(x, h * 0.5, 0.0)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = block_cols[place] as Color
		bmat.metallic = 0.7; bmat.roughness = 0.25
		bmat.emission_enabled = true
		bmat.emission = (block_cols[place] as Color)
		bmat.emission_energy_multiplier = 0.35 if place == 1 else 0.18
		blk.material_override = bmat
		stg.add_child(blk)

		var num := Label3D.new()
		num.text = str(place)
		num.font_size = 96
		num.pixel_size = 0.004
		num.modulate = Color(0.16, 0.10, 0.04) if place <= 3 else Color(0.90, 0.95, 1.0)
		num.outline_size = 6
		num.outline_modulate = Color(1.0, 1.0, 1.0, 0.0)
		num.position = Vector3(x, h * 0.5, 0.44)
		stg.add_child(num)

		var tcol: Color = _team_colors[team_i] as Color
		var pid: String = String(_team_pawn_ids.get(team_i, ""))
		if pid == "" and team_i == _human_team:
			pid = PlayerProfile.pawn_id()
		var built := LudoBoardBuilder.create_pawn_mesh(tcol, {}, 1, pid)
		var pnode: Node3D = built["root"] as Node3D
		pnode.position = Vector3(x, h, 0.0)
		stg.add_child(pnode)
		var piv: Node = built.get("idle", null) as Node
		if piv != null and piv.has_method("play_emote"):
			emoters.append({"node": piv, "place": place})
			if place == 1:
				piv.call("play_emote", "dance")
			elif place == cnt and cnt > 1:
				piv.call("play_emote", "dizzy")

	if not emoters.is_empty():
		# Ulangi perayaan di panggung akhir selama modal terbuka (juara menari, juru kunci pusing)
		var loop_t := Timer.new()
		loop_t.wait_time = 2.1
		loop_t.autostart = true
		loop_t.timeout.connect(func():
			for e in emoters:
				var nd: Node = (e as Dictionary)["node"] as Node
				if not is_instance_valid(nd) or not nd.has_method("play_emote"):
					continue
				var pl: int = int((e as Dictionary)["place"])
				if pl == 1:
					nd.call("play_emote", "spin" if randf() < 0.35 else "dance")
				elif pl == cnt and cnt > 1:
					nd.call("play_emote", "dizzy")
		)
		stg.add_child(loop_t)

	return wrap