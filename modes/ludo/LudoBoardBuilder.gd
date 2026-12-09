extends RefCounted
# LudoBoardBuilder.gd — Builder 3D modular untuk papan Ludo 15x15, lingkungan langit/props JSON,
# pion Cup Tip 3D, dan dadu 3D ber-pip.

const BuddyModel: PackedScene = preload("res://assets/models/buddy.glb")
const BuddyCosmetics = preload("res://scripts/BuddyCosmetics.gd")
const PawnCatalog = preload("res://scripts/PawnCatalog.gd")

class PawnIdlePivot extends Node3D:
	static var _global_anim_cache: Dictionary = {} # anim_key -> Animation
	static var _global_anim_scanned: bool = false

	static func get_global_pawn_anims() -> Dictionary:
		if _global_anim_scanned:
			return _global_anim_cache
		_global_anim_scanned = true
		for dir_path in ["res://assets/anims", "user://dlc/anims"]:
			var d: DirAccess = DirAccess.open(dir_path)
			if d == null:
				continue
			d.list_dir_begin()
			var fn: String = d.get_next()
			while fn != "":
				if not d.current_is_dir() and fn.to_lower().ends_with(".glb"):
					var full_p: String = dir_path.path_join(fn)
					var slug: String = fn.get_basename().to_lower()
					var doc := GLTFDocument.new()
					var state := GLTFState.new()
					if doc.append_from_file(full_p, state) == OK:
						var sc: Node = doc.generate_scene(state)
						if sc != null:
							var ap: AnimationPlayer = sc.find_child("AnimationPlayer", true, false) as AnimationPlayer
							if ap != null:
								for aname in ap.get_animation_list():
									var anim_res: Animation = ap.get_animation(aname)
									if anim_res != null:
										var akey: String = String(aname).to_lower().strip_edges()
										_global_anim_cache[akey] = anim_res.duplicate(true)
										if not _global_anim_cache.has(slug):
											_global_anim_cache[slug] = anim_res.duplicate(true)
							sc.queue_free()
				fn = d.get_next()
			d.list_dir_end()
		return _global_anim_cache

	var ring_ref: Node3D = null
	var _t: float = 0.0
	var _speed: float = 1.0
	var _anim_player: AnimationPlayer = null
	var _idle_clip: String = ""
	var _using_glb_clip: bool = false
	var _limbs: Dictionary = {}      # "head"|"arm_l"|"arm_r"|"leg_l"|"leg_r" -> Node3D
	var _limb_rest: Dictionary = {}  # key -> Vector3 rotation awal

	func _cache_limbs() -> void:
		var pairs: Array = [
			["head", "Head"],
			["arm_l", "ArmL"],
			["arm_r", "ArmR"],
			["leg_l", "LegL"],
			["leg_r", "LegR"],
		]
		for pair_v in pairs:
			var pair: Array = pair_v as Array
			var n: Node3D = find_child(String(pair[1]), true, false) as Node3D
			if n != null:
				_limbs[String(pair[0])] = n
				_limb_rest[String(pair[0])] = n.rotation

	func _reset_limbs() -> void:
		for k_v in _limbs.keys():
			var n: Node3D = _limbs[k_v] as Node3D
			if n != null and is_instance_valid(n):
				n.rotation = _limb_rest.get(k_v, Vector3.ZERO) as Vector3

	func _animate_limbs(kind: String, t_el: float, p: float) -> void:
		if _limbs.is_empty():
			return
		var env: float = sin(p * PI)
		var head: Node3D = _limbs.get("head", null) as Node3D
		var arm_l: Node3D = _limbs.get("arm_l", null) as Node3D
		var arm_r: Node3D = _limbs.get("arm_r", null) as Node3D
		var leg_l: Node3D = _limbs.get("leg_l", null) as Node3D
		var leg_r: Node3D = _limbs.get("leg_r", null) as Node3D
		var rh: Vector3 = _limb_rest.get("head", Vector3.ZERO) as Vector3
		var ral: Vector3 = _limb_rest.get("arm_l", Vector3.ZERO) as Vector3
		var rar: Vector3 = _limb_rest.get("arm_r", Vector3.ZERO) as Vector3
		var rll: Vector3 = _limb_rest.get("leg_l", Vector3.ZERO) as Vector3
		var rlr: Vector3 = _limb_rest.get("leg_r", Vector3.ZERO) as Vector3
		if kind == "wave":
			if arm_r != null:
				arm_r.rotation = rar + Vector3(-1.35 * env, 0.0, (-0.55 + sin(t_el * 16.0) * 0.45) * env)
			if arm_l != null:
				arm_l.rotation = ral + Vector3(0.18 * env, 0.0, 0.16 * env)
			if head != null:
				head.rotation = rh + Vector3(-0.08 * env, sin(t_el * 7.0) * 0.22 * env, 0.14 * env)
		elif kind == "disco" or kind == "dance":
			var beat: float = t_el * (11.5 if kind == "disco" else 9.5)
			var sw: float = sin(beat)
			if arm_l != null:
				arm_l.rotation = ral + Vector3((-0.75 + sw * 0.65) * env, 0.0, (0.45 + sw * 0.35) * env)
			if arm_r != null:
				arm_r.rotation = rar + Vector3((-0.75 - sw * 0.65) * env, 0.0, (-0.45 + sw * 0.35) * env)
			if leg_l != null:
				leg_l.rotation = rll + Vector3(sw * 0.38 * env, 0.0, 0.0)
			if leg_r != null:
				leg_r.rotation = rlr + Vector3(-sw * 0.38 * env, 0.0, 0.0)
			if head != null:
				head.rotation = rh + Vector3(absf(sw) * 0.18 * env, sin(beat * 0.5) * 0.28 * env, sin(beat * 0.5) * 0.16 * env)
		elif kind == "cheer" or kind == "victory":
			var pump: float = absf(sin(t_el * 10.5))
			if arm_l != null:
				arm_l.rotation = ral + Vector3((-1.65 - pump * 0.28) * env, 0.0, 0.42 * env)
			if arm_r != null:
				arm_r.rotation = rar + Vector3((-1.65 - pump * 0.28) * env, 0.0, -0.42 * env)
			if head != null:
				head.rotation = rh + Vector3(-0.18 * env, sin(t_el * 8.0) * 0.20 * env, 0.0)
		elif kind == "taunt":
			var w_t: float = sin(t_el * 16.0)
			if arm_l != null:
				arm_l.rotation = ral + Vector3(-0.65 * env, 0.0, (0.55 + w_t * 0.35) * env)
			if arm_r != null:
				arm_r.rotation = rar + Vector3(-0.65 * env, 0.0, (-0.55 + w_t * 0.35) * env)
			if head != null:
				head.rotation = rh + Vector3(0.0, w_t * 0.42 * env, -w_t * 0.16 * env)
		elif kind == "dizzy":
			var d_env: float = 1.0 - p
			if head != null:
				head.rotation = rh + Vector3(cos(t_el * 14.0) * 0.26 * d_env, 0.0, sin(t_el * 14.0) * 0.32 * d_env)
			if arm_l != null:
				arm_l.rotation = ral + Vector3(0.0, 0.0, 0.65 * d_env)
			if arm_r != null:
				arm_r.rotation = rar + Vector3(0.0, 0.0, -0.65 * d_env)

	func _ready() -> void:
		_t = randf_range(0.0, TAU)
		_speed = randf_range(0.92, 1.08)
		_cache_limbs()
		# Jika model .glb membawa AnimationPlayer bawaan (mis. clip Idle), langsung putar & inject Global Anim Pack bila ada
		_anim_player = find_child("AnimationPlayer", true, false) as AnimationPlayer
		if _anim_player != null:
			var has_skel: bool = find_child("Skeleton3D", true, false) != null
			if has_skel:
				var g_anims: Dictionary = get_global_pawn_anims()
				if not g_anims.is_empty():
					var lib: AnimationLibrary = _anim_player.get_animation_library("global") if _anim_player.has_animation_library("global") else AnimationLibrary.new()
					var added: int = 0
					for k_v in g_anims.keys():
						var k: String = String(k_v)
						if not lib.has_animation(k):
							lib.add_animation(k, g_anims[k_v] as Animation)
							added += 1
					if added > 0 and not _anim_player.has_animation_library("global"):
						_anim_player.add_animation_library("global", lib)
			for aname in _anim_player.get_animation_list():
				var low: String = String(aname).to_lower()
				if "idle" in low or _anim_player.get_animation_list().size() == 1:
					var anim: Animation = _anim_player.get_animation(aname)
					if anim != null:
						anim.loop_mode = Animation.LOOP_LINEAR
					_idle_clip = String(aname)
					_anim_player.play(_idle_clip)
					break

	func _find_glb_clip(kind: String) -> String:
		if _anim_player == null:
			return ""
		var k: String = kind.strip_edges().to_lower()
		var aliases: Array = [k]
		match k:
			"disco":      aliases.append_array(["dance", "groove", "hiphop"])
			"breakdance": aliases.append_array(["break", "spin", "dance"])
			"backflip":   aliases.append_array(["flip", "jump", "salto"])
			"wave":       aliases.append_array(["hello", "greet", "salute"])
			"victory":    aliases.append_array(["win", "celebrate", "cheer"])
			"cheer":      aliases.append_array(["jump", "happy", "victory"])
			"taunt":      aliases.append_array(["laugh", "mock", "tease"])
		var clips: PackedStringArray = _anim_player.get_animation_list()
		for al_v in aliases:
			var al: String = String(al_v)
			for c in clips:
				var clow: String = String(c).to_lower()
				if clow == al or clow == ("global/" + al) or (al in clow and not ("idle" in clow)):
					return String(c)
		return ""

	var _emote_kind: String = ""
	var _emote_t: float = 0.0
	var _emote_dur: float = 0.0

	func play_emote(kind: String) -> void:
		_emote_kind = kind
		_emote_t = 0.0
		_using_glb_clip = false
		var matched_clip: String = _find_glb_clip(kind)
		if matched_clip != "" and _anim_player != null:
			var ares: Animation = _anim_player.get_animation(matched_clip)
			if ares != null:
				ares.loop_mode = Animation.LOOP_NONE
				_emote_dur = clampf(ares.length, 0.9, 3.2)
				_using_glb_clip = true
				_anim_player.play(matched_clip, 0.14)
				return
		match kind:
			"spin":       _emote_dur = 0.95
			"dance":      _emote_dur = 2.00
			"disco":      _emote_dur = 2.35
			"backflip":   _emote_dur = 1.05
			"breakdance": _emote_dur = 1.85
			"wave":       _emote_dur = 1.55
			"victory":    _emote_dur = 2.15
			"taunt":      _emote_dur = 1.35
			"cheer":      _emote_dur = 1.15
			"dizzy":      _emote_dur = 1.30
			_:            _emote_dur = 0.0; _emote_kind = ""

	func _process(delta: float) -> void:
		_t += delta * _speed
		if _emote_kind != "":
			_emote_t += delta
			var p: float = clampf(_emote_t / maxf(0.01, _emote_dur), 0.0, 1.0)
			if p >= 1.0:
				_emote_kind = ""
				if _using_glb_clip and _anim_player != null and _idle_clip != "":
					_anim_player.play(_idle_clip, 0.18)
				_using_glb_clip = false
				_reset_limbs()
				rotation = Vector3.ZERO
				position.y = 0.0
				scale = Vector3.ONE
			elif not _using_glb_clip:
				_animate_limbs(_emote_kind, _emote_t, p)
				if _emote_kind == "spin":
					var arc: float = sin(p * PI)
					position.y = arc * 0.58
					rotation.y = p * TAU
					rotation.z = sin(p * TAU) * 0.14
					var sy_s: float = 1.0 + arc * 0.14 if p < 0.85 else 0.86 + (p - 0.85) * 0.9
					scale = Vector3(1.0 / sqrt(sy_s), sy_s, 1.0 / sqrt(sy_s))
				elif _emote_kind == "dance":
					var w: float = _emote_t * 9.5
					position.y = absf(sin(w)) * 0.18
					rotation.z = sin(w * 0.5) * 0.24
					rotation.y = sin(w * 0.5) * 0.35
					scale = Vector3(1.0 + sin(w) * 0.06, 1.0 - sin(w) * 0.06, 1.0 + sin(w) * 0.06)
				elif _emote_kind == "disco":
					var beat: float = _emote_t * 11.5
					var env_di: float = sin(p * PI)
					position.y = absf(sin(beat)) * 0.24 * (0.45 + 0.55 * env_di)
					rotation.z = sin(beat * 0.5) * 0.30
					rotation.y = sin(beat * 0.25) * 0.65
					rotation.x = cos(beat * 0.5) * 0.12
					var sq: float = sin(beat) * 0.08
					scale = Vector3(1.0 + sq, 1.0 - sq, 1.0 + sq)
				elif _emote_kind == "backflip":
					var arc_bf: float = sin(p * PI)
					position.y = arc_bf * 1.15
					rotation.x = -p * TAU
					rotation.z = 0.0
					var sy_bf: float = (1.0 + arc_bf * 0.18) if p < 0.82 else lerpf(0.76, 1.0, (p - 0.82) / 0.18)
					scale = Vector3(1.0 / sqrt(maxf(0.65, sy_bf)), sy_bf, 1.0 / sqrt(maxf(0.65, sy_bf)))
				elif _emote_kind == "breakdance":
					if p < 0.18:
						var t1: float = p / 0.18
						position.y = sin(t1 * PI) * 0.32
						rotation.z = lerpf(0.0, PI * 0.82, t1)
					elif p < 0.82:
						var t2: float = (p - 0.18) / 0.64
						position.y = 0.42 + sin(t2 * TAU * 2.0) * 0.06
						rotation.z = PI * 0.82 + sin(t2 * TAU * 3.0) * 0.10
						rotation.y = t2 * TAU * 3.0
					else:
						var t3: float = (p - 0.82) / 0.18
						position.y = sin(t3 * PI) * 0.45
						rotation.z = lerpf(PI * 0.82, 0.0, t3)
						rotation.y = lerpf(TAU * 3.0, TAU * 3.0, t3)
				elif _emote_kind == "wave":
					var env_w: float = sin(p * PI)
					position.y = absf(sin(_emote_t * 7.0)) * 0.10 * env_w
					rotation.x = -0.16 * env_w
					rotation.z = sin(_emote_t * 14.0) * 0.22 * env_w
					rotation.y = sin(_emote_t * 7.0) * 0.26 * env_w
					scale = Vector3(1.0 + 0.05 * env_w, 1.0 + 0.06 * env_w, 1.0 + 0.05 * env_w)
				elif _emote_kind == "victory":
					var hop_v: float = absf(sin(p * PI * 3.0))
					position.y = hop_v * 0.56
					rotation.y = p * TAU * 2.0
					rotation.z = sin(p * PI * 6.0) * 0.18
					var sy_v: float = 1.0 + (hop_v - 0.3) * 0.20
					scale = Vector3(1.0 / sqrt(maxf(0.65, sy_v)), sy_v, 1.0 / sqrt(maxf(0.65, sy_v)))
				elif _emote_kind == "taunt":
					var env: float = sin(p * PI)
					position.y = env * 0.08
					rotation.y = sin(_emote_t * 16.0) * 0.36 * env
					rotation.z = sin(_emote_t * 8.0) * 0.14 * env
					var sc_t: float = 1.0 + env * 0.16
					scale = Vector3(sc_t, sc_t, sc_t)
				elif _emote_kind == "cheer":
					var hop: float = absf(sin(p * TAU))
					position.y = hop * 0.42
					rotation.z = sin(p * TAU * 2.0) * 0.10
					var sy_c: float = 1.0 + (hop - 0.35) * 0.22
					scale = Vector3(1.0 / sqrt(maxf(0.6, sy_c)), sy_c, 1.0 / sqrt(maxf(0.6, sy_c)))
				elif _emote_kind == "dizzy":
					var env_d: float = 1.0 - p
					position.y = 0.04 * env_d
					rotation.z = sin(_emote_t * 14.0) * 0.28 * env_d
					rotation.x = cos(_emote_t * 14.0) * 0.22 * env_d
					scale = Vector3(1.0 + sin(_emote_t * 18.0) * 0.05 * env_d, 0.94, 1.0 + cos(_emote_t * 18.0) * 0.05 * env_d)
			return

		rotation.x = 0.0
		rotation.y = 0.0
		var excited: bool = (ring_ref != null and is_instance_valid(ring_ref) and ring_ref.visible)
		if excited:
			var b: float = absf(sin(_t * 6.4))
			position.y = b * 0.14
			var sy: float = 1.0 + (b - 0.5) * 0.10
			var sxz: float = 1.0 - (b - 0.5) * 0.05
			scale = Vector3(sxz, sy, sxz)
			rotation.z = sin(_t * 6.4) * 0.075
		else:
			var br: float = sin(_t * 2.6)
			position.y = maxf(0.0, br) * 0.022
			scale = Vector3(1.0 - br * 0.018, 1.0 + br * 0.036, 1.0 - br * 0.018)
			rotation.z = sin(_t * 1.45) * 0.042


const TILE_STEP: float = 1.05
const BOARD_ORIGIN_OFFSET: float = 7.0 # grid 0..14 berpusat di 7

# 52 koordinat petak keliling standar Ludo 15x15 (col, row), searah jarum jam
# Team 0 (Merah - Kiri Atas) mulai di index 0 -> (1, 6)
# Team 1 (Biru  - Kanan Atas) mulai di index 13 -> (8, 1)
# Team 2 (Hijau - Kanan Bawah) mulai di index 26 -> (13, 8)
# Team 3 (Kuning - Kiri Bawah) mulai di index 39 -> (6, 13)
const TRACK_GRID: Array = [
	Vector2i(1, 6), Vector2i(2, 6), Vector2i(3, 6), Vector2i(4, 6), Vector2i(5, 6),
	Vector2i(6, 5), Vector2i(6, 4), Vector2i(6, 3), Vector2i(6, 2), Vector2i(6, 1), Vector2i(6, 0),
	Vector2i(7, 0), Vector2i(8, 0),
	Vector2i(8, 1), Vector2i(8, 2), Vector2i(8, 3), Vector2i(8, 4), Vector2i(8, 5),
	Vector2i(9, 6), Vector2i(10, 6), Vector2i(11, 6), Vector2i(12, 6), Vector2i(13, 6), Vector2i(14, 6),
	Vector2i(14, 7), Vector2i(14, 8),
	Vector2i(13, 8), Vector2i(12, 8), Vector2i(11, 8), Vector2i(10, 8), Vector2i(9, 8),
	Vector2i(8, 9), Vector2i(8, 10), Vector2i(8, 11), Vector2i(8, 12), Vector2i(8, 13), Vector2i(8, 14),
	Vector2i(7, 14), Vector2i(6, 14),
	Vector2i(6, 13), Vector2i(6, 12), Vector2i(6, 11), Vector2i(6, 10), Vector2i(6, 9),
	Vector2i(5, 8), Vector2i(4, 8), Vector2i(3, 8), Vector2i(2, 8), Vector2i(1, 8), Vector2i(0, 8),
	Vector2i(0, 7), Vector2i(0, 6),
]

const START_TRACK_INDEX: Array = [0, 13, 26, 39]

# 5 petak jalur pulang per tim menuju Mahkota Tengah (7, 7)
const HOME_LANES: Array = [
	[Vector2i(1, 7), Vector2i(2, 7), Vector2i(3, 7), Vector2i(4, 7), Vector2i(5, 7)],     # 0: Merah
	[Vector2i(7, 1), Vector2i(7, 2), Vector2i(7, 3), Vector2i(7, 4), Vector2i(7, 5)],     # 1: Biru
	[Vector2i(13, 7), Vector2i(12, 7), Vector2i(11, 7), Vector2i(10, 7), Vector2i(9, 7)], # 2: Hijau
	[Vector2i(7, 13), Vector2i(7, 12), Vector2i(7, 11), Vector2i(7, 10), Vector2i(7, 9)], # 3: Kuning
]

# 4 slot markas yard per tim (2x2)
const YARD_SLOTS: Array = [
	[Vector2i(1, 1), Vector2i(4, 1), Vector2i(1, 4), Vector2i(4, 4)],     # 0: Merah (Kiri Atas)
	[Vector2i(10, 1), Vector2i(13, 1), Vector2i(10, 4), Vector2i(13, 4)], # 1: Biru (Kanan Atas)
	[Vector2i(10, 10), Vector2i(13, 10), Vector2i(10, 13), Vector2i(13, 13)], # 2: Hijau (Kanan Bawah)
	[Vector2i(1, 10), Vector2i(4, 10), Vector2i(1, 13), Vector2i(4, 13)], # 3: Kuning (Kiri Bawah)
]

const YARD_ORIGINS: Array = [
	Vector2i(0, 0),
	Vector2i(9, 0),
	Vector2i(9, 9),
	Vector2i(0, 9),
]

# 4 posisi home post di sudut luar markas (±1.82 unit dari pusat markas) agar tengah markas lega untuk arena dadu
const YARD_SLOT_OFFSETS: Array = [
	Vector2(-1.82, -1.82),
	Vector2(1.82, -1.82),
	Vector2(-1.82, 1.82),
	Vector2(1.82, 1.82),
]

static func yard_center_world(team_idx: int, tile_h: float = 0.24, yard_elev: float = 0.42) -> Vector3:
	var ti: int = clampi(team_idx, 0, 3)
	var orig: Vector2i = YARD_ORIGINS[ti]
	var center_cell := Vector2(float(orig.x) + 2.5, float(orig.y) + 2.5)
	return Vector3(
		(center_cell.x - BOARD_ORIGIN_OFFSET) * TILE_STEP,
		tile_h + yard_elev + 0.135,
		(center_cell.y - BOARD_ORIGIN_OFFSET) * TILE_STEP
	)

static func yard_slot_world(team_idx: int, pawn_idx: int, tile_h: float = 0.24, yard_elev: float = 0.42) -> Vector3:
	var yc: Vector3 = yard_center_world(team_idx, tile_h, yard_elev)
	var off: Vector2 = YARD_SLOT_OFFSETS[clampi(pawn_idx, 0, 3)] as Vector2
	return Vector3(yc.x + off.x, tile_h + yard_elev + 0.08, yc.z + off.y)

static func _col(raw: Variant, fallback: Color) -> Color:
	if raw is Color:
		return raw as Color
	if raw is String:
		var s: String = (raw as String).strip_edges()
		if s != "":
			return Color.from_string(s, fallback)
	return fallback

static func _mat(col: Color, rough: float = 0.42, metal: float = 0.15, emit_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit_e
	return m

static func grid_to_world(cell: Vector2i, y: float = 0.24) -> Vector3:
	return Vector3(
		(float(cell.x) - BOARD_ORIGIN_OFFSET) * TILE_STEP,
		y,
		(float(cell.y) - BOARD_ORIGIN_OFFSET) * TILE_STEP
	)

# --- Jalur naik-turun (base_style): hanya mengubah tinggi (Y) petak jalur; urutan petak & aturan tidak berubah ---
# Diatur per map lewat JSON: "board": { "elevation": { "style": "flat|rolling|pyramid", "amp": 0.34 } }
static var elev_style: String = "flat"
static var elev_amp: float = 0.0

# Tinggi tambahan petak jalur ke-idx (0..51). `rolling`: satu bukit per sisi (13 petak), nol di petak pintu masuk kolom home
# (idx 11, 24, 37, 50) agar pion masuk lane home dari ketinggian dasar.
static func track_elev(idx: int) -> float:
	if elev_style == "pyramid" and elev_amp > 0.0:
		var cell: Vector2i = TRACK_GRID[posmod(idx, TRACK_GRID.size())]
		var d: int = maxi(absi(cell.x - 7), absi(cell.y - 7))
		return elev_amp * clampf(float(7 - d) / 5.0, 0.0, 1.0)
	if elev_style == "rolling" and elev_amp > 0.0:
		var s: float = sin(PI * fposmod(float(idx) - 11.0, 13.0) / 13.0)
		return elev_amp * s * s
	return 0.0

static func lounge_seat_pos(team_idx: int, pawn_idx: int, tile_h: float = 0.24) -> Vector3:
	var ti: int = clampi(team_idx, 0, 3)
	var pi: int = clampi(pawn_idx, 0, 3)
	var z_top: Array = [-6.75, -5.40, -4.05, -2.70]
	var z_bot: Array = [2.70, 4.05, 5.40, 6.75]
	var seat_y: float = tile_h + 0.14
	match ti:
		0: return Vector3(-10.15, seat_y, float(z_top[pi]))
		1: return Vector3(10.15, seat_y, float(z_top[pi]))
		2: return Vector3(10.15, seat_y, float(z_bot[pi]))
		3: return Vector3(-10.15, seat_y, float(z_bot[pi]))
	return Vector3(-10.15, seat_y, float(z_top[pi]))

static func lounge_seat_yaw(team_idx: int) -> float:
	var ti: int = clampi(team_idx, 0, 3)
	# Tim 0 & 3 duduk di sisi -X menghadap papan (+X); Tim 1 & 2 di sisi +X menghadap papan (-X)
	return (PI * 0.5) if (ti == 0 or ti == 3) else (-PI * 0.5)

static func center_portal_pos(tile_h: float = 0.24, home_step_rise: float = 0.05) -> Vector3:
	return Vector3(0.0, tile_h + maxf(0.34, home_step_rise * 5.0 + 0.18), 0.0)

static func pawn_world_pos(team_idx: int, pawn_idx: int, steps: int, tile_h: float = 0.24, yard_elev: float = 0.42, lounge_enabled: bool = true, home_step_rise: float = 0.05) -> Vector3:
	var ti: int = clampi(team_idx, 0, 3)
	var pi: int = clampi(pawn_idx, 0, 3)
	if steps < 0:
		return yard_slot_world(ti, pi, tile_h, yard_elev)
	if steps <= 50:
		var g_idx: int = (int(START_TRACK_INDEX[ti]) + steps) % 52
		return grid_to_world(TRACK_GRID[g_idx], tile_h + 0.02 + track_elev(g_idx))
	if steps <= 55:
		var lane: Array = HOME_LANES[ti] as Array
		var step_i: int = steps - 51
		var rise: float = float(step_i + 1) * home_step_rise
		return grid_to_world(lane[step_i], tile_h + 0.03 + rise)
	# Selesai (steps >= 56): santai ngopi di kursi pinggir (lounge) atau melingkar di panggung tengah
	if lounge_enabled:
		return lounge_seat_pos(ti, pi, tile_h)
	var angle: float = (float(ti) * 90.0 + float(pi) * 20.0 - 30.0) * PI / 180.0
	var rad: float = 0.85
	return Vector3(cos(angle) * rad, tile_h + maxf(0.28, home_step_rise * 5.0 + 0.14), sin(angle) * rad)

static func get_team_colors(board_def: Dictionary) -> Array:
	var b: Dictionary = board_def.get("board", {}) as Dictionary
	var raw_arr: Array = b.get("team_colors", []) as Array
	var defaults: Array = [Color(0.91, 0.29, 0.37), Color(0.23, 0.56, 0.95), Color(0.20, 0.77, 0.44), Color(0.96, 0.77, 0.27)]
	var out: Array = []
	for i in range(4):
		if i < raw_arr.size():
			out.append(_col(raw_arr[i], defaults[i]))
		else:
			out.append(defaults[i])
	return out

static func get_safe_stars(board_def: Dictionary) -> Array:
	var r: Dictionary = board_def.get("rules", {}) as Dictionary
	var arr: Array = r.get("safe_stars", [0, 8, 13, 21, 26, 34, 39, 47]) as Array
	var out: Array = []
	for v in arr:
		out.append(int(v))
	return out

# ---------------------------------------------------------------- AESTHETIC FILMIC COLOR GRADING LUT (1D CURVE, AMAN GL COMPATIBILITY)
static func _build_cinematic_lut(env_d: Dictionary) -> Texture2D:
	var preset: String = String(env_d.get("lut_preset", "cinematic_day")).strip_edges().to_lower()
	if preset == "none" or preset == "off":
		return null
	# Kurva fotografis tajam & bersih (gaya jepretan kamera flagship / iPhone Pro Max):
	# - Titik hitam dalam (tanpa lifted-black berkabut) & shadow tegas untuk mikrokontras 3D
	# - Midtone netral jernih, highlight terkendali tanpa silau pucat
	var blk_c := Color(0.008, 0.010, 0.014)
	var sh_c := Color(0.222, 0.228, 0.238)
	var md_c := Color(0.502, 0.504, 0.506)
	var hi_c := Color(0.760, 0.760, 0.756)
	var wht_c := Color(0.992, 0.992, 0.988)
	if preset == "cyber_copper":
		blk_c = Color(0.009, 0.010, 0.014)
		sh_c = Color(0.222, 0.224, 0.234)
		md_c = Color(0.508, 0.500, 0.495)
		hi_c = Color(0.768, 0.758, 0.744)
		wht_c = Color(0.995, 0.988, 0.978)
	elif preset == "royal_velvet":
		blk_c = Color(0.010, 0.008, 0.018)
		sh_c = Color(0.225, 0.220, 0.242)
		md_c = Color(0.504, 0.500, 0.512)
		hi_c = Color(0.764, 0.758, 0.754)
		wht_c = Color(0.992, 0.988, 0.984)
	elif preset == "warm_sunset":
		blk_c = Color(0.012, 0.009, 0.014)
		sh_c = Color(0.230, 0.222, 0.230)
		md_c = Color(0.512, 0.502, 0.494)
		hi_c = Color(0.772, 0.756, 0.738)
		wht_c = Color(0.996, 0.986, 0.972)
	elif preset == "pastel_candy":
		blk_c = Color(0.012, 0.010, 0.018)
		sh_c = Color(0.232, 0.224, 0.244)
		md_c = Color(0.510, 0.502, 0.514)
		hi_c = Color(0.768, 0.758, 0.766)
		wht_c = Color(0.996, 0.990, 0.996)
	elif preset == "neon_cyber":
		blk_c = Color(0.006, 0.008, 0.020)
		sh_c = Color(0.214, 0.222, 0.252)
		md_c = Color(0.496, 0.506, 0.524)
		hi_c = Color(0.756, 0.766, 0.782)
		wht_c = Color(0.988, 0.994, 1.000)
	elif preset == "aqua_reef":
		blk_c = Color(0.006, 0.014, 0.020)
		sh_c = Color(0.210, 0.236, 0.248)
		md_c = Color(0.492, 0.514, 0.518)
		hi_c = Color(0.754, 0.772, 0.770)
		wht_c = Color(0.988, 0.998, 0.996)
	elif preset == "arctic_aurora":
		blk_c = Color(0.008, 0.012, 0.022)
		sh_c = Color(0.216, 0.232, 0.254)
		md_c = Color(0.498, 0.512, 0.526)
		hi_c = Color(0.758, 0.772, 0.782)
		wht_c = Color(0.990, 0.996, 1.000)
	if env_d.has("lut_shadow"):
		sh_c = _col(env_d.get("lut_shadow"), sh_c)
	if env_d.has("lut_mid"):
		md_c = _col(env_d.get("lut_mid"), md_c)
	if env_d.has("lut_highlight"):
		hi_c = _col(env_d.get("lut_highlight"), hi_c)

	var grad := Gradient.new()
	grad.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.50, 0.75, 1.0])
	grad.colors = PackedColorArray([blk_c, sh_c, md_c, hi_c, wht_c])
	var tex := GradientTexture1D.new()
	tex.gradient = grad
	tex.width = 256
	return tex

# ---------------------------------------------------------------- TEKSTUR UBIN PROSEDURAL MODULAR (FUTURISTIC / METALLIC / MARBLE)
static func _generate_tile_texture(style: String, base_col: Color, accent_col: Color) -> Texture2D:
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(base_col)
	var border_c: Color = base_col.darkened(0.18)
	var hi_c: Color = base_col.lightened(0.18)
	var acc_soft: Color = base_col.lerp(accent_col, 0.48)

	# Bevel tepi halus
	for b in range(5):
		var k: float = (1.0 - float(b) / 5.0) * 0.55
		var c_top: Color = _blend_px(base_col, hi_c, k)
		var c_bot: Color = _blend_px(base_col, border_c, k)
		for i in range(b, sz - b):
			img.set_pixel(i, b, c_top)
			img.set_pixel(b, i, c_top)
			img.set_pixel(i, sz - 1 - b, c_bot)
			img.set_pixel(sz - 1 - b, i, c_bot)

	if style == "futuristic":
		# Garis panel teknologi di bagian dalam + aksen sudut neon tipis
		for i in range(14, sz - 14):
			img.set_pixel(i, 14, acc_soft)
			img.set_pixel(i, sz - 15, acc_soft)
			img.set_pixel(14, i, acc_soft)
			img.set_pixel(sz - 15, i, acc_soft)
		for cx in [14, sz - 15]:
			for cy in [14, sz - 15]:
				for dx in range(-2, 3):
					for dy in range(-2, 3):
						img.set_pixel(clampi(cx + dx, 0, sz - 1), clampi(cy + dy, 0, sz - 1), accent_col)
	elif style == "metallic":
		# Brushed metal + 4 paku/baut industri di sudut
		for y in range(6, sz - 6):
			var streak: float = sin(float(y) * 0.85) * 0.035
			var sc: Color = base_col.lightened(streak) if streak > 0.0 else base_col.darkened(-streak)
			for x in range(6, sz - 6):
				img.set_pixel(x, y, sc)
		var rivet_c: Color = base_col.darkened(0.36)
		var rivet_hi: Color = base_col.lightened(0.28)
		for rx in [16, sz - 17]:
			for ry in [16, sz - 17]:
				for dy in range(-4, 5):
					for dx in range(-4, 5):
						var d2: int = dx * dx + dy * dy
						if d2 <= 16:
							img.set_pixel(rx + dx, ry + dy, rivet_hi if (dx + dy < 0) else rivet_c)
	elif style == "marble":
		# Urat marmer lembut + bingkai emas tipis
		var vein_c: Color = base_col.darkened(0.11)
		for y in range(8, sz - 8):
			for x in range(8, sz - 8):
				var v: float = sin(float(x) * 0.09 + sin(float(y) * 0.06) * 2.4)
				if absf(v) < 0.14:
					var a: float = (0.14 - absf(v)) / 0.14 * 0.45
					img.set_pixel(x, y, _blend_px(img.get_pixel(x, y), vein_c, a))
		for i in range(11, sz - 11):
			img.set_pixel(i, 11, acc_soft)
			img.set_pixel(i, sz - 12, acc_soft)
			img.set_pixel(11, i, acc_soft)
			img.set_pixel(sz - 12, i, acc_soft)
	elif style == "stone":
		# Ubin batu pahat candi andesit dengan garis nat & relief sudut
		var mortar: Color = base_col.darkened(0.46)
		var chisel_hi: Color = base_col.lightened(0.18)
		var chisel_lo: Color = base_col.darkened(0.22)
		for y in range(sz):
			for x in range(sz):
				var h_val: int = (x * 73 + y * 151 + (x * y) * 17) % 100
				var grain: float = (float(h_val) - 50.0) * 0.0022
				var c_px: Color = Color(
					clampf(base_col.r + grain, 0.0, 1.0),
					clampf(base_col.g + grain, 0.0, 1.0),
					clampf(base_col.b + grain, 0.0, 1.0)
				)
				if x < 3 or y < 3 or x >= sz - 3 or y >= sz - 3:
					c_px = mortar
				elif x < 6 or y < 6:
					c_px = chisel_hi
				elif x >= sz - 6 or y >= sz - 6:
					c_px = chisel_lo
				elif (x == 12 or x == sz - 13) and y >= 12 and y <= sz - 13:
					c_px = accent_col.lerp(mortar, 0.45)
				elif (y == 12 or y == sz - 13) and x >= 12 and x <= sz - 13:
					c_px = accent_col.lerp(mortar, 0.45)
				elif y == sz / 2 and x > 6 and x < sz - 6:
					c_px = chisel_lo
				img.set_pixel(x, y, c_px)
	elif style == "wood":
		# Ubin papan kayu jati ukir Nusantara dengan serat halus & bingkai emas
		var groove: Color = base_col.darkened(0.42)
		var trim_w: Color = base_col.lerp(accent_col, 0.52)
		for y in range(sz):
			for x in range(sz):
				var wave: float = sin(float(y) * 0.32 + sin(float(x) * 0.08) * 1.4) * 0.05
				var c_px: Color = base_col.lightened(maxf(0.0, wave)).darkened(maxf(0.0, -wave))
				if x < 3 or y < 3 or x >= sz - 3 or y >= sz - 3:
					c_px = groove
				elif x == 6 or y == 6 or x == sz - 7 or y == sz - 7:
					c_px = trim_w
				elif (y == sz / 3 or y == (sz * 2) / 3) and x > 4 and x < sz - 4:
					c_px = groove
				else:
					var dx: int = absi(x - sz / 2)
					var dy: int = absi(y - sz / 2)
					if dx + dy == 14 or dx + dy == 15:
						c_px = trim_w
				img.set_pixel(x, y, c_px)
	elif style == "candy":
		# Ubin permen glossy bergaris diagonal + pinggiran frosting gula putih
		var frost: Color = Color(1.0, 0.97, 0.99)
		var stripe: Color = base_col.lerp(accent_col, 0.38)
		for y in range(sz):
			for x in range(sz):
				var band: int = ((x + y) / 14) % 2
				var c_px: Color = base_col if band == 0 else stripe
				if x < 5 or y < 5 or x >= sz - 5 or y >= sz - 5:
					c_px = frost.lerp(base_col, 0.22)
				elif x < 8 or y < 8:
					c_px = c_px.lightened(0.24)
				elif x >= sz - 8 or y >= sz - 8:
					c_px = c_px.darkened(0.14)
				img.set_pixel(x, y, c_px)
	elif style == "rune":
		# Ubin batu sihir: cincin rune bercahaya + belah ketupat tengah + 4 titik sudut emas
		var glow_c: Color = base_col.lerp(accent_col, 0.78).lightened(0.10)
		var mid: float = float(sz) * 0.5
		for y in range(8, sz - 8):
			for x in range(8, sz - 8):
				var rdx: float = float(x) - mid + 0.5
				var rdy: float = float(y) - mid + 0.5
				var rdist: float = sqrt(rdx * rdx + rdy * rdy)
				var ring_d: float = absf(rdist - 38.0)
				var dia_d: float = absf(absf(rdx) + absf(rdy) - 25.0)
				var ra: float = 0.0
				if ring_d < 1.8:
					ra = maxf(ra, (1.8 - ring_d) / 1.8 * 0.85)
				if dia_d < 1.6:
					ra = maxf(ra, (1.6 - dia_d) / 1.6 * 0.70)
				if rdist < 4.5:
					ra = maxf(ra, 0.95)
				if ra > 0.0:
					img.set_pixel(x, y, _blend_px(img.get_pixel(x, y), glow_c, ra))
		for rcx in [13, sz - 14]:
			for rcy in [13, sz - 14]:
				for rox in range(-2, 3):
					for roy in range(-2, 3):
						img.set_pixel(clampi(rcx + rox, 0, sz - 1), clampi(rcy + roy, 0, sz - 1), accent_col)
	elif style == "root":
		# Ubin akar pohon raksasa: serat kayu bergelombang, lumut di sudut, urat & bintik cahaya hijau
		var moss_c: Color = base_col.lerp(accent_col, 0.55).darkened(0.12)
		var vein_c: Color = base_col.lerp(accent_col, 0.85).lightened(0.12)
		for y in range(6, sz - 6):
			for x in range(6, sz - 6):
				var grain: float = sin(float(y) * 0.34 + sin(float(x) * 0.09) * 2.4)
				var gpx: Color = img.get_pixel(x, y)
				if grain > 0.72:
					gpx = gpx.darkened(0.10)
				elif grain < -0.78:
					gpx = gpx.lightened(0.07)
				var mdx: float = minf(float(x), float(sz - 1 - x))
				var mdy: float = minf(float(y), float(sz - 1 - y))
				var corner_d: float = sqrt(mdx * mdx + mdy * mdy)
				if corner_d < 30.0:
					var mn: float = sin(float(x) * 0.5) * sin(float(y) * 0.45)
					if corner_d < 20.0 + mn * 6.0:
						gpx = _blend_px(gpx, moss_c, 0.80)
				img.set_pixel(x, y, gpx)
		for vi in range(18, sz - 18):
			var vy: int = int(float(sz) * 0.5 + sin(float(vi) * 0.12) * 9.0)
			img.set_pixel(vi, clampi(vy, 0, sz - 1), vein_c)
			img.set_pixel(vi, clampi(vy + 1, 0, sz - 1), vein_c.darkened(0.25))
		for fp in [Vector2i(34, 40), Vector2i(88, 36), Vector2i(60, 92), Vector2i(98, 84)]:
			for fdx in range(-1, 2):
				for fdy in range(-1, 2):
					img.set_pixel(clampi(fp.x + fdx, 0, sz - 1), clampi(fp.y + fdy, 0, sz - 1), accent_col.lightened(0.35))
	elif style == "coral":
		# Ubin mutiara laut dengan riak gelombang caustics pirus & bingkai kerang berkilau
		var pearl_hi: Color = Color(0.98, 1.0, 1.0)
		var caustic_c: Color = base_col.lerp(accent_col, 0.42).lightened(0.16)
		for y in range(6, sz - 6):
			for x in range(6, sz - 6):
				var w1: float = sin(float(x) * 0.11 + sin(float(y) * 0.08) * 1.9)
				var w2: float = cos(float(y) * 0.10 - cos(float(x) * 0.09) * 1.7)
				var net: float = absf(w1 + w2)
				if net < 0.26:
					var ca: float = (0.26 - net) / 0.26 * 0.52
					img.set_pixel(x, y, _blend_px(img.get_pixel(x, y), caustic_c, ca))
		for i in range(12, sz - 12):
			img.set_pixel(i, 12, pearl_hi.lerp(accent_col, 0.35))
			img.set_pixel(i, sz - 13, acc_soft)
			img.set_pixel(12, i, pearl_hi.lerp(accent_col, 0.35))
			img.set_pixel(sz - 13, i, acc_soft)
	elif style == "ice":
		# Ubin kristal es sebening kaca dengan garis faset diagonal & embun beku di tepi
		var frost_rim: Color = Color(0.95, 0.99, 1.0)
		var facet_hi: Color = base_col.lerp(accent_col, 0.36).lightened(0.22)
		var crack_c: Color = accent_col.lightened(0.30)
		for y in range(6, sz - 6):
			for x in range(6, sz - 6):
				var diag: float = float(x - y) * 0.045
				var sheen: float = maxf(0.0, sin(diag) * 0.08)
				var px_c: Color = img.get_pixel(x, y).lightened(sheen)
				var f1: int = absi((x * 2 - y) - sz / 2)
				var f2: int = absi((x + y * 2) - (sz * 3) / 2)
				if f1 == 1 or f2 == 1:
					px_c = _blend_px(px_c, crack_c, 0.38)
				img.set_pixel(x, y, px_c)
		for i in range(10, sz - 10):
			img.set_pixel(i, 10, frost_rim)
			img.set_pixel(10, i, frost_rim)
			img.set_pixel(i, sz - 11, facet_hi)
			img.set_pixel(sz - 11, i, facet_hi)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _create_tile_mat(style: String, base_col: Color, accent_col: Color, rough: float, metal: float, emit_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 1.0, 1.0)
	m.albedo_texture = _generate_tile_texture(style, base_col, accent_col)
	m.roughness = rough
	m.metallic = metal
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = base_col
		m.emission_energy_multiplier = emit_e
	return m

# ---------------------------------------------------------------- CANGKIR KOPI MINI (UNTUK PION FINISH & MEJA LOUNGE)
static func create_coffee_mug(accent_col: Color = Color(0.95, 0.93, 0.88)) -> Node3D:
	var mug := Node3D.new()
	mug.name = "CoffeeMug"

	var cup := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.095
	cm.bottom_radius = 0.082
	cm.height = 0.15
	cm.radial_segments = 12
	cup.mesh = cm
	cup.position = Vector3(0.0, 0.075, 0.0)
	cup.material_override = _mat(accent_col, 0.25, 0.08)
	mug.add_child(cup)

	var coffee := MeshInstance3D.new()
	var cfm := CylinderMesh.new()
	cfm.top_radius = 0.078
	cfm.bottom_radius = 0.078
	cfm.height = 0.02
	cfm.radial_segments = 10
	coffee.mesh = cfm
	coffee.position = Vector3(0.0, 0.142, 0.0)
	coffee.material_override = _mat(Color(0.20, 0.10, 0.04), 0.18, 0.05)
	mug.add_child(coffee)

	var handle := MeshInstance3D.new()
	var hm := TorusMesh.new()
	hm.inner_radius = 0.032
	hm.outer_radius = 0.052
	handle.mesh = hm
	handle.position = Vector3(0.095, 0.08, 0.0)
	handle.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	handle.material_override = _mat(accent_col, 0.25, 0.08)
	mug.add_child(handle)
	return mug

static func _build_lounge_chair(team_col: Color) -> Node3D:
	var ch := Node3D.new()
	var wood_m := _mat(Color(0.58, 0.40, 0.24), 0.54, 0.04)
	var cushion_m := _mat(team_col.lightened(0.10), 0.72, 0.02)

	# Dudukan kursi
	var seat := MeshInstance3D.new()
	var sbm := BoxMesh.new()
	sbm.size = Vector3(0.76, 0.14, 0.78)
	seat.mesh = sbm
	seat.position = Vector3(0.0, 0.22, 0.0)
	seat.material_override = wood_m
	ch.add_child(seat)

	var cush := MeshInstance3D.new()
	var cbm := BoxMesh.new()
	cbm.size = Vector3(0.68, 0.09, 0.70)
	cush.mesh = cbm
	cush.position = Vector3(0.0, 0.32, 0.0)
	cush.material_override = cushion_m
	ch.add_child(cush)

	# Sandaran belakang (di -Z lokal karena kursi menghadap +Z lokal)
	var back := MeshInstance3D.new()
	var bbm := BoxMesh.new()
	bbm.size = Vector3(0.74, 0.62, 0.12)
	back.mesh = bbm
	back.position = Vector3(0.0, 0.56, -0.34)
	back.rotation_degrees = Vector3(-12.0, 0.0, 0.0)
	back.material_override = wood_m
	ch.add_child(back)

	# 2 sandaran tangan kiri-kanan
	for sx in [-0.36, 0.36]:
		var arm := MeshInstance3D.new()
		var abm := BoxMesh.new()
		abm.size = Vector3(0.09, 0.26, 0.72)
		arm.mesh = abm
		arm.position = Vector3(sx, 0.36, -0.02)
		arm.material_override = wood_m
		ch.add_child(arm)

	# 4 kaki kursi
	for lx in [-0.30, 0.30]:
		for lz in [-0.30, 0.30]:
			var leg := MeshInstance3D.new()
			var lbm := BoxMesh.new()
			lbm.size = Vector3(0.08, 0.22, 0.08)
			leg.mesh = lbm
			leg.position = Vector3(lx, 0.11, lz)
			leg.material_override = wood_m
			ch.add_child(leg)
	return ch

static func _build_cafe_table(steam_puffs: Array, accent_col: Color) -> Node3D:
	var tb := Node3D.new()
	var wood_m := _mat(Color(0.42, 0.28, 0.16), 0.45, 0.08)
	var metal_m := _mat(Color(0.22, 0.25, 0.32), 0.32, 0.65)

	var top := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.34
	tm.bottom_radius = 0.32
	tm.height = 0.07
	tm.radial_segments = 14
	top.mesh = tm
	top.position = Vector3(0.0, 0.46, 0.0)
	top.material_override = wood_m
	tb.add_child(top)

	var leg := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 0.05
	lm.bottom_radius = 0.18
	lm.height = 0.44
	lm.radial_segments = 10
	leg.mesh = lm
	leg.position = Vector3(0.0, 0.22, 0.0)
	leg.material_override = metal_m
	tb.add_child(leg)

	var mug := create_coffee_mug(accent_col)
	mug.position = Vector3(0.04, 0.49, -0.04)
	tb.add_child(mug)

	# 2 gumpalan uap kopi transparan (dianimasikan naik pelan di _process)
	for si in range(2):
		var puff := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.055
		sm.height = 0.11
		puff.mesh = sm
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(0.96, 0.98, 1.0, 0.42)
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		puff.material_override = pmat
		puff.position = Vector3(0.04, 0.72 + float(si) * 0.16, -0.04)
		tb.add_child(puff)
		steam_puffs.append({
			"node": puff,
			"base_y": 0.68,
			"phase": float(steam_puffs.size()) * 1.15,
		})
	return tb

# ---------------------------------------------------------------- BENDERA MARKAS 3D MODULAR (BAWAAN + DLC + BATTLE PASS)
static func _generate_flag_texture(flag_def: Dictionary, team_col: Color) -> Texture2D:
	var src_tex: Texture2D = flag_def.get("texture", null) as Texture2D
	if src_tex != null:
		return src_tex
	var w: int = 192
	var h: int = 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var pattern: String = String(flag_def.get("pattern", "stripe")).strip_edges().to_lower()
	var base_c: Color = team_col if bool(flag_def.get("tint_with_team", true)) else _col(flag_def.get("base_color", "#1c2b4a"), team_col)
	var acc_c: Color = _col(flag_def.get("accent_color", "#ffffff"), Color(1.0, 1.0, 1.0))
	var dark_c: Color = base_c.darkened(0.32)
	img.fill(base_c)

	# Bingkai tepi bendera
	for b in range(6):
		var bc: Color = acc_c if b < 4 else dark_c
		for x in range(b, w - b):
			img.set_pixel(x, b, bc)
			img.set_pixel(x, h - 1 - b, bc)
		for y in range(b, h - b):
			img.set_pixel(b, y, bc)
			img.set_pixel(w - 1 - b, y, bc)

	if pattern == "cyber":
		# Latar gelap futuristik + garis diagonal neon & chevron warna tim
		var bg_dark: Color = Color(0.06, 0.11, 0.22)
		for y in range(6, h - 6):
			for x in range(6, w - 6):
				var d_val: int = (x + y) % 24
				img.set_pixel(x, y, base_c if d_val < 6 else bg_dark)
		for y in range(28, h - 28):
			var dy: int = absi(y - h / 2)
			var cx: int = w / 2 - dy + 18
			for dx in range(-8, 9):
				var px: int = clampi(cx + dx, 8, w - 9)
				img.set_pixel(px, y, acc_c)
	elif pattern == "crown":
		# Pita emas bawah + ikon mahkota di tengah
		for y in range(h - 24, h - 8):
			for x in range(8, w - 8):
				img.set_pixel(x, y, acc_c)
		for y in range(36, 92):
			for x in range(56, 136):
				var in_base: bool = (y >= 72)
				var in_l: bool = (x < 82 and (y - 36) >= (x - 56) * 2)
				var in_m: bool = (absi(x - 96) * 2 <= (y - 34))
				var in_r: bool = (x > 110 and (y - 36) >= (136 - x) * 2)
				if in_base or in_l or in_m or in_r:
					img.set_pixel(x, y, acc_c)
	elif pattern == "star":
		# Emblem berlian esport geometris (netral, bukan simbol kenegaraan)
		var cx_f: float = float(w) * 0.5
		var cy_f: float = float(h) * 0.5
		for y in range(16, h - 16):
			for x in range(24, w - 24):
				var adx: float = absf(float(x) - cx_f) / 52.0
				var ady: float = absf(float(y) - cy_f) / 40.0
				var md: float = adx + ady
				if md <= 1.0:
					img.set_pixel(x, y, dark_c if (md >= 0.62 and md <= 0.80) else acc_c)
	else:
		# Klasik: pita putih diagonal bersih + emblem lingkaran tengah
		for y in range(6, h - 6):
			for x in range(6, w - 6):
				if absi(y - int(float(h) * 0.5)) < 11:
					img.set_pixel(x, y, acc_c)
		var cx2: float = float(w) * 0.5
		var cy2: float = float(h) * 0.5
		for y in range(34, h - 34):
			for x in range(66, w - 66):
				var d2: float = (float(x) - cx2) * (float(x) - cx2) + (float(y) - cy2) * (float(y) - cy2)
				if d2 <= 24.0 * 24.0:
					img.set_pixel(x, y, dark_c if d2 >= 18.0 * 18.0 else acc_c)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _generate_emblem_texture(flag_def: Dictionary, team_col: Color) -> Texture2D:
	# Medalion emblem esport bundar (192x192 RGBA) untuk lantai tengah benteng tempat dadu jatuh
	var sz: int = 192
	var half: float = float(sz) * 0.5
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var src_tex: Texture2D = _generate_flag_texture(flag_def, team_col)
	var src_img: Image = src_tex.get_image() if src_tex != null else null
	if src_img != null:
		src_img = src_img.duplicate()
		if src_img.is_compressed():
			src_img.decompress()
		src_img.convert(Image.FORMAT_RGBA8)
		src_img.resize(sz, sz, Image.INTERPOLATE_BILINEAR)

	var acc_c: Color = _col(flag_def.get("accent_color", "#ffd236"), Color(1.0, 0.82, 0.22))
	var ring_c: Color = team_col.lightened(0.32).lerp(acc_c, 0.45)
	var dark_rim := Color(0.06, 0.09, 0.16, 0.92)

	for y in range(sz):
		var dy: float = (float(y) + 0.5 - half) / half
		for x in range(sz):
			var dx: float = (float(x) + 0.5 - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			if r > 0.985:
				continue
			if r >= 0.915:
				# Bingkai luar cincin esport bercahaya
				var a_out: float = clampf((0.985 - r) / 0.025, 0.0, 1.0)
				img.set_pixel(x, y, Color(ring_c.r, ring_c.g, ring_c.b, 0.94 * a_out))
			elif r >= 0.865:
				# Garis kontras gelap pemisah
				img.set_pixel(x, y, dark_rim)
			else:
				var c: Color = src_img.get_pixel(x, y) if src_img != null else team_col.darkened(0.18)
				# Vignette lembut agar tetap elegan & angka dadu tetap tajam
				var vig: float = clampf(1.0 - r * r * 0.22, 0.72, 1.0)
				img.set_pixel(x, y, Color(c.r * vig, c.g * vig, c.b * vig, 0.88))

	return ImageTexture.create_from_image(img)

static func _build_yard_flag(team_col: Color, flag_def: Dictionary, yaw_rad: float) -> Dictionary:
	var holder := Node3D.new()
	holder.rotation.y = yaw_rad

	var pole_c: Color = _col(flag_def.get("pole_color", "#dce6f5"), Color(0.86, 0.90, 0.96))
	var emit_e: float = clampf(maxf(float(flag_def.get("emission_energy", 0.22)), 0.22), 0.0, 0.65)

	# Dudukan pedestal tiang bendera
	var ped := MeshInstance3D.new()
	var ped_m := CylinderMesh.new()
	ped_m.top_radius = 0.18
	ped_m.bottom_radius = 0.27
	ped_m.height = 0.18
	ped_m.radial_segments = 12
	ped.mesh = ped_m
	ped.position = Vector3(0.0, 0.09, 0.0)
	ped.material_override = _mat(pole_c.darkened(0.25), 0.30, 0.55)
	holder.add_child(ped)

	# Tiang bendera (diperbesar agar gagah & motif jelas terbaca dari kamera Ludo)
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.048
	pm.bottom_radius = 0.064
	pm.height = 2.65
	pm.radial_segments = 10
	pole.mesh = pm
	pole.position = Vector3(0.0, 1.38, 0.0)
	pole.material_override = _mat(pole_c, 0.22, 0.68, 0.14)
	holder.add_child(pole)

	# Bola puncak tiang
	var fin := MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.11
	fm.height = 0.22
	fin.mesh = fm
	fin.position = Vector3(0.0, 2.75, 0.0)
	fin.material_override = _mat(pole_c, 0.18, 0.78, 0.28)
	holder.add_child(fin)

	# Pivot kain bendera agar berkibar halus dari poros tiang
	var pivot := Node3D.new()
	pivot.position = Vector3(0.05, 2.18, 0.0)
	holder.add_child(pivot)

	var tex: Texture2D = _generate_flag_texture(flag_def, team_col)
	var cloth := MeshInstance3D.new()
	var cpm := QuadMesh.new()
	cpm.size = Vector2(1.48, 0.92)
	cloth.mesh = cpm
	cloth.position = Vector3(0.74, 0.0, 0.0)
	var cmat := StandardMaterial3D.new()
	cmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cmat.albedo_color = Color(1.0, 1.0, 1.0)
	cmat.albedo_texture = tex
	cmat.roughness = 0.34
	cmat.metallic = 0.06
	if emit_e > 0.0:
		cmat.emission_enabled = true
		cmat.emission_texture = tex
		cmat.emission = Color(1.0, 1.0, 1.0)
		cmat.emission_energy_multiplier = emit_e
	cloth.material_override = cmat
	pivot.add_child(cloth)

	return {"root": holder, "pivot": pivot, "cloth_mat": cmat}

# ---------------------------------------------------------------- PROPS TEMATIK 3D (STUPA, RUMAH ADAT, LOLLIPOP)
static func _build_stupa_3d(stone_col: Color, accent_col: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "Stupa3D"
	var stone_m := _mat(stone_col, 0.78, 0.08, 0.03)
	var dark_m := _mat(stone_col.darkened(0.24), 0.82, 0.08, 0.02)
	var gold_m := _mat(accent_col, 0.26, 0.72, 0.45)

	# Undakan bawah & teras teratai (2 tingkat kotak batu)
	var b1 := MeshInstance3D.new()
	var bm1 := BoxMesh.new()
	bm1.size = Vector3(1.65, 0.24, 1.65)
	b1.mesh = bm1
	b1.position = Vector3(0.0, 0.12, 0.0)
	b1.material_override = dark_m
	n.add_child(b1)

	var b2 := MeshInstance3D.new()
	var bm2 := BoxMesh.new()
	bm2.size = Vector3(1.32, 0.22, 1.32)
	b2.mesh = bm2
	b2.position = Vector3(0.0, 0.35, 0.0)
	b2.material_override = stone_m
	n.add_child(b2)

	# Alas bundar padma
	var padma := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.62
	pm.bottom_radius = 0.72
	pm.height = 0.18
	pm.radial_segments = 16
	padma.mesh = pm
	padma.position = Vector3(0.0, 0.55, 0.0)
	padma.material_override = dark_m
	n.add_child(padma)

	# Kubah lonceng (anda) stupa
	var bell := MeshInstance3D.new()
	var bell_m := CylinderMesh.new()
	bell_m.top_radius = 0.36
	bell_m.bottom_radius = 0.58
	bell_m.height = 0.58
	bell_m.radial_segments = 16
	bell.mesh = bell_m
	bell.position = Vector3(0.0, 0.92, 0.0)
	bell.material_override = stone_m
	n.add_child(bell)

	var dome := MeshInstance3D.new()
	var dm := SphereMesh.new()
	dm.radius = 0.38
	dm.height = 0.46
	dm.radial_segments = 16
	dome.mesh = dm
	dome.position = Vector3(0.0, 1.20, 0.0)
	dome.material_override = stone_m
	n.add_child(dome)

	# Cincin cahaya emas di leher stupa
	var ring := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.34
	rm.outer_radius = 0.44
	ring.mesh = rm
	ring.scale = Vector3(1.0, 0.45, 1.0)
	ring.position = Vector3(0.0, 1.24, 0.0)
	ring.material_override = gold_m
	n.add_child(ring)

	# Harmika (kotak kecil puncak) + Yasti (menara runcing)
	var harm := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.32, 0.20, 0.32)
	harm.mesh = hm
	harm.position = Vector3(0.0, 1.46, 0.0)
	harm.material_override = dark_m
	n.add_child(harm)

	var spire := MeshInstance3D.new()
	var spm := CylinderMesh.new()
	spm.top_radius = 0.04
	spm.bottom_radius = 0.14
	spm.height = 0.56
	spm.radial_segments = 12
	spire.mesh = spm
	spire.position = Vector3(0.0, 1.84, 0.0)
	spire.material_override = stone_m
	n.add_child(spire)

	var tip := MeshInstance3D.new()
	var tm := SphereMesh.new()
	tm.radius = 0.10
	tm.height = 0.20
	tip.mesh = tm
	tip.position = Vector3(0.0, 2.16, 0.0)
	tip.material_override = gold_m
	n.add_child(tip)

	n.scale = Vector3.ONE * scale_f
	return n

# Rumpun padi: helai daun hijau + bulir kuning (satu MultiMesh per warna agar ringan di HP)
static func _add_rice(parent: Node3D, spots: Array, scale_f: float = 1.0) -> void:
	var leaf := CylinderMesh.new()
	leaf.top_radius = 0.004
	leaf.bottom_radius = 0.035
	leaf.height = 0.52
	leaf.radial_segments = 4
	leaf.rings = 0
	var grain := SphereMesh.new()
	grain.radius = 0.035
	grain.height = 0.15
	grain.radial_segments = 6
	grain.rings = 3
	var leaf_x: Array = []
	var grain_x: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 1945
	for s in spots:
		var base: Vector3 = s as Vector3
		for i in range(5):
			var yaw: float = TAU * float(i) / 5.0 + rng.randf_range(-0.4, 0.4)
			var lean: float = rng.randf_range(0.16, 0.44)
			var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, lean)
			var k: float = scale_f * rng.randf_range(0.85, 1.15)
			leaf_x.append(Transform3D(b.scaled(Vector3.ONE * k), base + b.y * 0.26 * k))
			if i % 2 == 0:
				var gb := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, lean + 0.55)
				grain_x.append(Transform3D(gb.scaled(Vector3.ONE * k), base + b.y * 0.52 * k + gb.y * 0.04))
	var sets: Array = [[leaf, leaf_x, Color(0.40, 0.66, 0.18)], [grain, grain_x, Color(0.95, 0.77, 0.24)]]
	for st in sets:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = st[0] as Mesh
		var xs: Array = st[1] as Array
		mm.instance_count = xs.size()
		for n_i in range(xs.size()):
			mm.set_instance_transform(n_i, xs[n_i] as Transform3D)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _mat(st[2] as Color, 0.7, 0.0, 0.06)
		parent.add_child(mi)

static func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

static func _build_padi_clumps_3d(scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "Padi3D"
	_add_box(n, Vector3(0.86, 0.08, 0.86), Vector3(0.0, 0.04, 0.0), _mat(Color(0.38, 0.26, 0.14), 0.85, 0.0))
	var spots: Array = []
	for gx in range(3):
		for gz in range(3):
			spots.append(Vector3(float(gx - 1) * 0.26, 0.08, float(gz - 1) * 0.26))
	_add_rice(n, spots, 0.95)
	n.scale = Vector3.ONE * scale_f
	return n

# Saung bambu beratap rumbia di tengah papan
static func _build_saung_3d(bamboo_col: Color, thatch_col: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "Saung3D"
	var bamboo := _mat(bamboo_col, 0.55, 0.05, 0.04)
	var dark := _mat(bamboo_col.darkened(0.35), 0.7, 0.05)
	_add_box(n, Vector3(1.50, 0.14, 1.30), Vector3(0.0, 0.34, 0.0), bamboo)
	for px in [-0.62, 0.62]:
		for pz in [-0.52, 0.52]:
			_add_box(n, Vector3(0.11, 1.22, 0.11), Vector3(px, 0.61, pz), dark)
		_add_box(n, Vector3(0.07, 0.07, 1.04), Vector3(px, 0.66, 0.0), bamboo)
	_add_box(n, Vector3(1.24, 0.07, 0.07), Vector3(0.0, 0.66, -0.52), bamboo)
	for layer in range(3):
		var roof := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.bottom_radius = 1.30 - 0.36 * float(layer)
		cm.top_radius = maxf(0.03, cm.bottom_radius - 0.50)
		cm.height = 0.26
		cm.radial_segments = 4
		roof.mesh = cm
		roof.rotation_degrees.y = 45.0
		roof.position = Vector3(0.0, 1.30 + 0.23 * float(layer), 0.0)
		roof.material_override = _mat(thatch_col.darkened(0.12 * float(2 - layer)), 0.9, 0.0, 0.03)
		n.add_child(roof)
	_add_rice(n, [Vector3(-0.92, 0.0, 0.92), Vector3(0.92, 0.0, 0.92), Vector3(-0.92, 0.0, -0.92), Vector3(0.92, 0.0, -0.92)], 1.05)
	n.scale = Vector3.ONE * scale_f
	return n

# Petak sawah bertingkat di sisi utara & selatan papan (sisi timur/barat dipakai lounge)
static func _build_sawah_terraces(root: Node3D) -> void:
	var soil := _mat(Color(0.42, 0.29, 0.15), 0.9, 0.0)
	var grass := _mat(Color(0.36, 0.55, 0.20), 0.85, 0.0)
	var water := _mat(Color(0.34, 0.66, 0.68), 0.08, 0.35, 0.08)
	var spots: Array = []
	for side in [-1.0, 1.0]:
		for tier in range(2):
			var y: float = -0.55 - 0.55 * float(tier)
			var z: float = side * (9.9 + 2.7 * float(tier))
			for col in range(3):
				var x: float = float(col - 1) * (5.7 + 0.5 * float(tier))
				var w: float = 5.4 + 0.5 * float(tier)
				_add_box(root, Vector3(w, 0.6, 2.5), Vector3(x, y - 0.32, z), soil)
				_add_box(root, Vector3(w - 0.3, 0.04, 2.2), Vector3(x, y, z), water)
				for edge in [-1.0, 1.0]:
					_add_box(root, Vector3(w, 0.18, 0.16), Vector3(x, y + 0.03, z + edge * 1.17), grass)
					_add_box(root, Vector3(0.16, 0.18, 2.5), Vector3(x + edge * (w * 0.5 - 0.08), y + 0.03, z), grass)
				for ix in range(8):
					for iz in range(3):
						spots.append(Vector3(x - w * 0.5 + 0.55 + float(ix) * (w - 1.1) / 7.0, y, z - 0.65 + float(iz) * 0.65))
	_add_rice(root, spots, 1.0)
	var life := SawahLifeController.new()
	life.name = "SawahLife"
	root.add_child(life)

static func _build_rumah_adat_3d(wood_col: Color, roof_col: Color, accent_col: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "RumahAdat3D"
	var wood_m := _mat(wood_col, 0.62, 0.10, 0.04)
	var dark_w := _mat(wood_col.darkened(0.30), 0.68, 0.10, 0.02)
	var roof_m := _mat(roof_col, 0.56, 0.16, 0.05)
	var gold_m := _mat(accent_col, 0.25, 0.72, 0.55)
	var lantern_m := _mat(Color(1.0, 0.82, 0.38), 0.15, 0.10, 1.85)

	# Panggung pendopo panggung kayu
	var deck := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(1.56, 0.22, 1.36)
	deck.mesh = dm
	deck.position = Vector3(0.0, 0.11, 0.0)
	deck.material_override = dark_w
	n.add_child(deck)

	# 4 Tiang soko guru kayu jati
	var px_list: Array = [-0.54, 0.54, 0.54, -0.54]
	var pz_list: Array = [-0.46, -0.46, 0.46, 0.46]
	for i in range(4):
		var pil := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.08
		pm.bottom_radius = 0.10
		pm.height = 0.76
		pm.radial_segments = 10
		pil.mesh = pm
		pil.position = Vector3(float(px_list[i]), 0.60, float(pz_list[i]))
		pil.material_override = wood_m
		n.add_child(pil)

	# Dinding ukir dalam & lentera hangat
	var wall := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(0.86, 0.52, 0.72)
	wall.mesh = wm
	wall.position = Vector3(0.0, 0.48, 0.0)
	wall.material_override = wood_m
	n.add_child(wall)

	var lamp := MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.16
	lm.height = 0.24
	lamp.mesh = lm
	lamp.position = Vector3(0.0, 0.78, 0.0)
	lamp.material_override = lantern_m
	n.add_child(lamp)

	# Atap Joglo / Rumah Gadang bertingkat + gonjong melengkung ke atas
	var roof1 := MeshInstance3D.new()
	var r1m := CylinderMesh.new()
	r1m.top_radius = 0.58
	r1m.bottom_radius = 1.18
	r1m.height = 0.44
	r1m.radial_segments = 4
	roof1.mesh = r1m
	roof1.rotation_degrees.y = 45.0
	roof1.position = Vector3(0.0, 1.14, 0.0)
	roof1.material_override = roof_m
	n.add_child(roof1)

	var roof2 := MeshInstance3D.new()
	var r2m := CylinderMesh.new()
	r2m.top_radius = 0.06
	r2m.bottom_radius = 0.64
	r2m.height = 0.54
	r2m.radial_segments = 4
	roof2.mesh = r2m
	roof2.rotation_degrees.y = 45.0
	roof2.position = Vector3(0.0, 1.58, 0.0)
	roof2.material_override = roof_m
	n.add_child(roof2)

	# Dua ujung atap gonjong mencuat ke kiri & kanan
	for sgn in [-1.0, 1.0]:
		var horn := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = 0.02
		hm.bottom_radius = 0.22
		hm.height = 0.72
		hm.radial_segments = 6
		horn.mesh = hm
		horn.position = Vector3(float(sgn) * 0.78, 1.56, 0.0)
		horn.rotation_degrees.z = float(sgn) * -28.0
		horn.material_override = roof_m
		n.add_child(horn)

		var fin := MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = 0.07
		fm.height = 0.14
		fin.mesh = fm
		fin.position = Vector3(float(sgn) * 0.94, 1.88, 0.0)
		fin.material_override = gold_m
		n.add_child(fin)

	# Mahkota mustaka emas di puncak atap
	var top_fin := MeshInstance3D.new()
	var tfm := SphereMesh.new()
	tfm.radius = 0.11
	tfm.height = 0.22
	top_fin.mesh = tfm
	top_fin.position = Vector3(0.0, 1.92, 0.0)
	top_fin.material_override = gold_m
	n.add_child(top_fin)

	n.scale = Vector3.ONE * scale_f
	return n

static func _build_lollipop_3d(candy_col: Color, swirl_col: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "Lollipop3D"
	var stick_m := _mat(Color(0.96, 0.95, 0.98), 0.24, 0.05, 0.08)
	var candy_m := _mat(candy_col, 0.16, 0.12, 0.32)
	var swirl_m := _mat(swirl_col, 0.14, 0.14, 0.42)
	var frost_m := _mat(Color(1.0, 0.96, 0.99), 0.18, 0.08, 0.24)

	# Stik permen putih
	var stick := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.09
	sm.bottom_radius = 0.09
	sm.height = 1.05
	sm.radial_segments = 12
	stick.mesh = sm
	stick.position = Vector3(0.0, 0.52, 0.0)
	stick.material_override = stick_m
	n.add_child(stick)

	# Pita kerah manis di pangkal permen
	var collar := MeshInstance3D.new()
	var cm := TorusMesh.new()
	cm.inner_radius = 0.09
	cm.outer_radius = 0.20
	collar.mesh = cm
	collar.position = Vector3(0.0, 0.94, 0.0)
	collar.material_override = swirl_m
	n.add_child(collar)

	# Cakram permen lolipop bundar glossy
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.66
	dm.bottom_radius = 0.66
	dm.height = 0.24
	dm.radial_segments = 24
	disc.mesh = dm
	disc.rotation_degrees.x = 90.0
	disc.position = Vector3(0.0, 1.56, 0.0)
	disc.material_override = candy_m
	n.add_child(disc)

	# Cincin ulir permen luar & dalam di kedua sisi
	var outer_r := MeshInstance3D.new()
	var orm := TorusMesh.new()
	orm.inner_radius = 0.58
	orm.outer_radius = 0.72
	outer_r.mesh = orm
	outer_r.rotation_degrees.x = 90.0
	outer_r.position = Vector3(0.0, 1.56, 0.0)
	outer_r.material_override = frost_m
	n.add_child(outer_r)

	for side in [-1.0, 1.0]:
		var r1 := MeshInstance3D.new()
		var rm1 := TorusMesh.new()
		rm1.inner_radius = 0.34
		rm1.outer_radius = 0.46
		r1.mesh = rm1
		r1.rotation_degrees.x = 90.0
		r1.position = Vector3(0.0, 1.56, float(side) * 0.11)
		r1.material_override = swirl_m
		n.add_child(r1)

		var r2 := MeshInstance3D.new()
		var rm2 := TorusMesh.new()
		rm2.inner_radius = 0.12
		rm2.outer_radius = 0.22
		r2.mesh = rm2
		r2.rotation_degrees.x = 90.0
		r2.position = Vector3(0.0, 1.56, float(side) * 0.12)
		r2.material_override = frost_m
		n.add_child(r2)

	n.scale = Vector3.ONE * scale_f
	return n

static func _build_sky_tower_3d(base_col: Color, glow_col: Color, scale_f: float = 1.0) -> Node3D:
	var root := Node3D.new()
	var body_mat := _mat(base_col, 0.44, 0.16, 0.0)
	var glow_mat := _mat(glow_col, 0.24, 0.52, 0.22)
	var tiers: Array = [
		[0.72, 0.56, 0.34, 0.17],
		[0.50, 0.34, 0.62, 0.65],
		[0.28, 0.12, 0.78, 1.35],
	]
	for t in tiers:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.bottom_radius = float(t[0]) * scale_f
		cm.top_radius = float(t[1]) * scale_f
		cm.height = float(t[2]) * scale_f
		cm.radial_segments = 8
		mi.mesh = cm
		mi.position.y = float(t[3]) * scale_f
		mi.material_override = body_mat
		root.add_child(mi)
	for ry in [0.42, 0.96, 1.48]:
		var rg := MeshInstance3D.new()
		var tm := TorusMesh.new()
		var rr: float = (0.64 - (float(ry) - 0.42) * 0.28) * scale_f
		tm.inner_radius = maxf(0.12 * scale_f, rr - 0.05 * scale_f)
		tm.outer_radius = maxf(0.18 * scale_f, rr + 0.05 * scale_f)
		rg.mesh = tm
		rg.position.y = float(ry) * scale_f
		rg.material_override = glow_mat
		root.add_child(rg)
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.22 * scale_f
	sm.height = 0.44 * scale_f
	orb.mesh = sm
	orb.position.y = 1.94 * scale_f
	orb.material_override = glow_mat
	root.add_child(orb)
	return root


static func _build_monas_3d(marble_col: Color, gold_col: Color, scale_f: float = 1.0) -> Node3D:
	var root := Node3D.new()
	var base_mat := _mat(marble_col.darkened(0.08), 0.34, 0.14, 0.02)
	var marble_mat := _mat(marble_col.lightened(0.10), 0.24, 0.18, 0.05)
	var gold_mat := _mat(gold_col, 0.16, 0.90, 1.45)
	var trim_mat := _mat(gold_col, 0.22, 0.82, 0.35)

	# 1. Pelataran bawah bertingkat (marmer persegi)
	for step_def in [[1.74, 0.14, 0.07, base_mat], [1.42, 0.12, 0.20, marble_mat]]:
		var st := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(float(step_def[0]), float(step_def[1]), float(step_def[0])) * scale_f
		st.mesh = bm
		st.position.y = float(step_def[2]) * scale_f
		st.material_override = step_def[3]
		root.add_child(st)

	# 2. Cawan bawah khas Monas (leher persegi + badan melebar ke atas + bibir emas)
	var neck_b := MeshInstance3D.new()
	var nbm := BoxMesh.new()
	nbm.size = Vector3(0.74, 0.16, 0.74) * scale_f
	neck_b.mesh = nbm
	neck_b.position.y = 0.34 * scale_f
	neck_b.material_override = base_mat
	root.add_child(neck_b)

	var cup := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.bottom_radius = 0.54 * scale_f
	cm.top_radius = 0.90 * scale_f
	cm.height = 0.34 * scale_f
	cm.radial_segments = 4
	cup.mesh = cm
	cup.rotation_degrees.y = 45.0
	cup.position.y = 0.56 * scale_f
	cup.material_override = marble_mat
	root.add_child(cup)

	var lip := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(1.34, 0.07, 1.34) * scale_f
	lip.mesh = lm
	lip.position.y = 0.75 * scale_f
	lip.material_override = marble_mat
	root.add_child(lip)

	var lip_gold := MeshInstance3D.new()
	var lgm := BoxMesh.new()
	lgm.size = Vector3(1.38, 0.025, 1.38) * scale_f
	lip_gold.mesh = lgm
	lip_gold.position.y = 0.72 * scale_f
	lip_gold.material_override = trim_mat
	root.add_child(lip_gold)

	# 3. Batang tugu obelisk putih meruncing ke atas
	var shaft := MeshInstance3D.new()
	var shm := CylinderMesh.new()
	shm.bottom_radius = 0.34 * scale_f
	shm.top_radius = 0.18 * scale_f
	shm.height = 1.56 * scale_f
	shm.radial_segments = 4
	shaft.mesh = shm
	shaft.rotation_degrees.y = 45.0
	shaft.position.y = 1.56 * scale_f
	shaft.material_override = marble_mat
	root.add_child(shaft)

	# 4. Pelataran puncak & balkon pandang
	var top_cup := MeshInstance3D.new()
	var tcm := CylinderMesh.new()
	tcm.bottom_radius = 0.19 * scale_f
	tcm.top_radius = 0.33 * scale_f
	tcm.height = 0.14 * scale_f
	tcm.radial_segments = 4
	top_cup.mesh = tcm
	top_cup.rotation_degrees.y = 45.0
	top_cup.position.y = 2.40 * scale_f
	top_cup.material_override = marble_mat
	root.add_child(top_cup)

	var deck := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(0.49, 0.08, 0.49) * scale_f
	deck.mesh = dm
	deck.position.y = 2.50 * scale_f
	deck.material_override = marble_mat
	root.add_child(deck)

	var deck_gold := MeshInstance3D.new()
	var dgm := BoxMesh.new()
	dgm.size = Vector3(0.52, 0.025, 0.52) * scale_f
	deck_gold.mesh = dgm
	deck_gold.position.y = 2.50 * scale_f
	deck_gold.material_override = trim_mat
	root.add_child(deck_gold)

	var flame_neck := MeshInstance3D.new()
	var fnm := CylinderMesh.new()
	fnm.bottom_radius = 0.08 * scale_f
	fnm.top_radius = 0.065 * scale_f
	fnm.height = 0.14 * scale_f
	fnm.radial_segments = 8
	flame_neck.mesh = fnm
	flame_neck.position.y = 2.61 * scale_f
	flame_neck.material_override = base_mat
	root.add_child(flame_neck)

	# 5. Lidah Api Kemerdekaan (emas metalik berpendar)
	var f_base := MeshInstance3D.new()
	var fbm := SphereMesh.new()
	fbm.radius = 0.14 * scale_f
	fbm.height = 0.24 * scale_f
	f_base.mesh = fbm
	f_base.position.y = 2.75 * scale_f
	f_base.material_override = gold_mat
	root.add_child(f_base)

	var f_tip := MeshInstance3D.new()
	var ftm := CylinderMesh.new()
	ftm.bottom_radius = 0.13 * scale_f
	ftm.top_radius = 0.01 * scale_f
	ftm.height = 0.42 * scale_f
	ftm.radial_segments = 8
	f_tip.mesh = ftm
	f_tip.position.y = 2.98 * scale_f
	f_tip.material_override = gold_mat
	root.add_child(f_tip)

	return root

static func _build_tesla_coil_3d(copper_col: Color, plasma_col: Color, scale_f: float = 1.0) -> Node3D:
	var root := Node3D.new()
	var cop_mat := _mat(copper_col, 0.26, 0.85, 0.12)
	var dark_mat := _mat(copper_col.darkened(0.45), 0.38, 0.65, 0.0)
	var plasma_mat := _mat(plasma_col, 0.10, 0.20, 2.20)
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.bottom_radius = 0.66 * scale_f
	bm.top_radius = 0.52 * scale_f
	bm.height = 0.36 * scale_f
	base.mesh = bm
	base.position.y = 0.18 * scale_f
	base.material_override = dark_mat
	root.add_child(base)
	var core := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.bottom_radius = 0.20 * scale_f
	cm.top_radius = 0.16 * scale_f
	cm.height = 1.28 * scale_f
	core.mesh = cm
	core.position.y = 0.96 * scale_f
	core.material_override = cop_mat
	root.add_child(core)
	for ci in range(4):
		var coil := MeshInstance3D.new()
		var tm := TorusMesh.new()
		var r_out: float = (0.48 - float(ci) * 0.05) * scale_f
		tm.inner_radius = r_out - 0.07 * scale_f
		tm.outer_radius = r_out
		coil.mesh = tm
		coil.position.y = (0.52 + float(ci) * 0.28) * scale_f
		coil.material_override = cop_mat
		root.add_child(coil)
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.30 * scale_f
	sm.height = 0.60 * scale_f
	orb.mesh = sm
	orb.position.y = 1.76 * scale_f
	orb.material_override = plasma_mat
	root.add_child(orb)
	return root

static func _build_royal_pillar_3d(marble_col: Color, gold_col: Color, scale_f: float = 1.0) -> Node3D:
	var root := Node3D.new()
	var marb_mat := _mat(marble_col, 0.24, 0.18, 0.05)
	var gold_mat := _mat(gold_col, 0.18, 0.88, 0.45)
	var ped := MeshInstance3D.new()
	var pbm := BoxMesh.new()
	pbm.size = Vector3(0.95, 0.30, 0.95) * scale_f
	ped.mesh = pbm
	ped.position.y = 0.15 * scale_f
	ped.material_override = gold_mat
	root.add_child(ped)
	var col := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.bottom_radius = 0.34 * scale_f
	cm.top_radius = 0.30 * scale_f
	cm.height = 1.15 * scale_f
	cm.radial_segments = 12
	col.mesh = cm
	col.position.y = 0.85 * scale_f
	col.material_override = marb_mat
	root.add_child(col)
	var cap := MeshInstance3D.new()
	var cbm := BoxMesh.new()
	cbm.size = Vector3(0.86, 0.22, 0.86) * scale_f
	cap.mesh = cbm
	cap.position.y = 1.52 * scale_f
	cap.material_override = gold_mat
	root.add_child(cap)
	var gem := MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 0.22 * scale_f
	gm.height = 0.44 * scale_f
	gem.mesh = gm
	gem.position.y = 1.82 * scale_f
	gem.material_override = gold_mat
	root.add_child(gem)
	return root

static func _build_neon_pylon_3d(body_col: Color, neon_col: Color, scale_f: float = 1.0) -> Node3D:
	var root := Node3D.new()
	var b_mat := _mat(body_col, 0.28, 0.52, 0.08)
	var n_mat := _mat(neon_col, 0.12, 0.25, 2.00)
	var shaft := MeshInstance3D.new()
	var sbm := BoxMesh.new()
	sbm.size = Vector3(0.56, 1.55, 0.56) * scale_f
	shaft.mesh = sbm
	shaft.position.y = 0.78 * scale_f
	shaft.material_override = b_mat
	root.add_child(shaft)
	for sy in [0.45, 0.95, 1.42]:
		var strip := MeshInstance3D.new()
		var st_m := BoxMesh.new()
		st_m.size = Vector3(0.64, 0.10, 0.64) * scale_f
		strip.mesh = st_m
		strip.position.y = float(sy) * scale_f
		strip.material_override = n_mat
		root.add_child(strip)
	return root

# Gugus terumbu karang bercabang & anemon bercahaya untuk map Samudra Karang
static func _build_coral_clump_3d(coral_col: Color, glow_col: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "CoralClump3D"
	var sand_m := _mat(Color(0.86, 0.80, 0.64), 0.78, 0.04)
	var c1_m := _mat(coral_col, 0.34, 0.08, 0.28)
	var c2_m := _mat(coral_col.lerp(Color(1.0, 0.48, 0.68), 0.55), 0.32, 0.08, 0.34)
	var glow_m := _mat(glow_col, 0.16, 0.22, 1.35)
	var bed := MeshInstance3D.new()
	var bed_m := CylinderMesh.new()
	bed_m.top_radius = 0.44
	bed_m.bottom_radius = 0.52
	bed_m.height = 0.10
	bed_m.radial_segments = 10
	bed.mesh = bed_m
	bed.position.y = 0.05
	bed.material_override = sand_m
	n.add_child(bed)
	var branches: Array = [
		[Vector3(0.0, 0.46, 0.0), Vector3(0.0, 0.0, 6.0), 0.11, 0.78, c1_m],
		[Vector3(-0.18, 0.34, 0.12), Vector3(14.0, 20.0, 18.0), 0.09, 0.56, c2_m],
		[Vector3(0.19, 0.36, -0.10), Vector3(-12.0, -25.0, -16.0), 0.09, 0.60, c1_m],
		[Vector3(0.10, 0.28, 0.18), Vector3(18.0, 0.0, -12.0), 0.08, 0.44, c2_m],
		[Vector3(-0.14, 0.26, -0.16), Vector3(-16.0, 15.0, 14.0), 0.08, 0.42, c2_m],
	]
	for b_row in branches:
		var br := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.bottom_radius = float(b_row[2])
		cm.top_radius = float(b_row[2]) * 0.68
		cm.height = float(b_row[3])
		cm.radial_segments = 8
		br.mesh = cm
		br.position = b_row[0] as Vector3
		br.rotation_degrees = b_row[1] as Vector3
		br.material_override = b_row[4] as Material
		n.add_child(br)
		var tip := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = float(b_row[2]) * 0.92
		sm.height = sm.radius * 2.0
		tip.mesh = sm
		tip.position = Vector3(0.0, float(b_row[3]) * 0.5, 0.0)
		tip.material_override = glow_m
		br.add_child(tip)
	n.scale = Vector3.ONE * scale_f
	return n

# Kerang mutiara raksasa terbuka (alas) + mutiara bercahaya melayang (crown berputar)
static func _build_pearl_shell_base_3d(shell_col: Color, accent_col: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "PearlShellBase3D"
	var outer_m := _mat(shell_col.darkened(0.08), 0.36, 0.16, 0.08)
	var inner_m := _mat(Color(0.99, 0.95, 0.96), 0.18, 0.32, 0.22)
	var reef_m := _mat(accent_col, 0.28, 0.18, 0.55)
	var pedestal := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.96
	pm.bottom_radius = 1.12
	pm.height = 0.20
	pm.radial_segments = 12
	pedestal.mesh = pm
	pedestal.position.y = 0.10
	pedestal.material_override = _mat(Color(0.09, 0.42, 0.52), 0.48, 0.16)
	n.add_child(pedestal)
	# Katup kerang bawah
	var bot_valve := MeshInstance3D.new()
	var bvm := CylinderMesh.new()
	bvm.top_radius = 0.92
	bvm.bottom_radius = 0.62
	bvm.height = 0.22
	bvm.radial_segments = 12
	bot_valve.mesh = bvm
	bot_valve.scale = Vector3(1.08, 1.0, 0.92)
	bot_valve.position = Vector3(0.0, 0.26, 0.06)
	bot_valve.material_override = inner_m
	n.add_child(bot_valve)
	# Katup kerang atas terbuka miring dengan sirip kipas
	var top_piv := Node3D.new()
	top_piv.position = Vector3(0.0, 0.34, -0.58)
	top_piv.rotation_degrees.x = -54.0
	n.add_child(top_piv)
	var top_valve := MeshInstance3D.new()
	top_valve.mesh = bvm
	top_valve.scale = Vector3(1.06, 0.85, 0.92)
	top_valve.position = Vector3(0.0, 0.0, 0.56)
	top_valve.material_override = outer_m
	top_piv.add_child(top_valve)
	for rib_i in range(-2, 3):
		var rib := _add_box(top_piv, Vector3(0.11, 0.10, 0.96), Vector3(float(rib_i) * 0.24, 0.08, 0.56), reef_m)
		rib.rotation_degrees.y = float(rib_i) * -7.5
	for cx in [-0.88, 0.88]:
		var mini_c := _build_coral_clump_3d(Color(1.0, 0.46, 0.64), accent_col, 0.52)
		mini_c.position = Vector3(cx, 0.08, 0.42)
		n.add_child(mini_c)
	n.scale = Vector3.ONE * scale_f
	return n

static func _build_pearl_orb_3d(pearl_col: Color, glow_col: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "PearlOrbCrown"
	var pearl_m := _mat(pearl_col.lightened(0.22), 0.08, 0.38, 0.95)
	var ring_m := _mat(glow_col, 0.14, 0.28, 1.55)
	var pink_m := _mat(Color(1.0, 0.52, 0.76), 0.16, 0.24, 1.35)
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.40
	sm.height = 0.80
	orb.mesh = sm
	orb.material_override = pearl_m
	n.add_child(orb)
	for idx_r in range(2):
		var tr := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.54 + float(idx_r) * 0.12
		tm.outer_radius = tm.inner_radius + 0.045
		tr.mesh = tm
		tr.rotation_degrees = Vector3(26.0 if idx_r == 0 else -28.0, float(idx_r) * 45.0, 18.0 if idx_r == 0 else -22.0)
		tr.material_override = ring_m if idx_r == 0 else pink_m
		n.add_child(tr)
	n.scale = Vector3.ONE * scale_f
	return n

static func _build_reef_terraces(root: Node3D) -> void:
	var reef_rock := _mat(Color(0.08, 0.34, 0.46), 0.78, 0.08)
	var sand_rim := _mat(Color(0.84, 0.78, 0.62), 0.80, 0.04)
	var lagoon_water := _mat(Color(0.14, 0.82, 0.88), 0.06, 0.40, 0.32)
	var palette: Array = [
		Color(1.0, 0.44, 0.62),
		Color(1.0, 0.62, 0.28),
		Color(0.26, 0.94, 0.84),
		Color(0.76, 0.46, 1.0),
	]
	for side in [-1.0, 1.0]:
		for tier in range(2):
			var y: float = -0.52 - 0.52 * float(tier)
			var z: float = side * (10.0 + 2.6 * float(tier))
			for col in range(3):
				var x: float = float(col - 1) * (5.6 + 0.45 * float(tier))
				var w: float = 5.3 + 0.45 * float(tier)
				_add_box(root, Vector3(w, 0.56, 2.4), Vector3(x, y - 0.30, z), reef_rock)
				_add_box(root, Vector3(w - 0.26, 0.05, 2.1), Vector3(x, y, z), lagoon_water)
				_add_box(root, Vector3(w, 0.14, 0.16), Vector3(x, y + 0.03, z - side * 1.12), sand_rim)
				for ci in range(3):
					var c_col: Color = palette[(col + ci + tier) % palette.size()] as Color
					var clump := _build_coral_clump_3d(c_col, Color(0.32, 0.98, 0.92), 0.78 - 0.10 * float(tier))
					clump.position = Vector3(x + float(ci - 1) * 1.55, y + 0.02, z + float((ci % 2) * 2 - 1) * 0.42)
					clump.rotation_degrees.y = float((col * 3 + ci) * 47)
					root.add_child(clump)

# Gugus kristal es heksagonal & obelisk aurora untuk map Kutub Kristal
static func _build_ice_cluster_3d(ice_col: Color, aurora_col: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "IceCluster3D"
	var snow_m := _mat(Color(0.90, 0.96, 1.0), 0.65, 0.06)
	var ice_m := _mat(ice_col.lightened(0.18), 0.12, 0.34, 0.55)
	var aur_m := _mat(aurora_col, 0.10, 0.30, 1.45)
	var pad := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.42
	pm.bottom_radius = 0.50
	pm.height = 0.10
	pm.radial_segments = 6
	pad.mesh = pm
	pad.position.y = 0.05
	pad.material_override = snow_m
	n.add_child(pad)
	var shards: Array = [
		[Vector3(0.0, 0.52, 0.0), Vector3(0.0, 15.0, 0.0), 0.16, 0.96, ice_m],
		[Vector3(-0.18, 0.36, 0.10), Vector3(12.0, 40.0, 18.0), 0.12, 0.66, aur_m],
		[Vector3(0.18, 0.38, -0.08), Vector3(-10.0, -30.0, -16.0), 0.12, 0.70, ice_m],
		[Vector3(0.08, 0.28, 0.18), Vector3(18.0, 10.0, -10.0), 0.10, 0.48, aur_m],
		[Vector3(-0.12, 0.26, -0.16), Vector3(-16.0, -20.0, 12.0), 0.10, 0.44, ice_m],
	]
	for s_row in shards:
		var sp := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.bottom_radius = float(s_row[2])
		cm.top_radius = 0.02
		cm.height = float(s_row[3])
		cm.radial_segments = 6
		sp.mesh = cm
		sp.position = s_row[0] as Vector3
		sp.rotation_degrees = s_row[1] as Vector3
		sp.material_override = s_row[4] as Material
		n.add_child(sp)
	n.scale = Vector3.ONE * scale_f
	return n

static func _build_ice_obelisk_base_3d(ice_col: Color, aurora_col: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "IceObeliskBase3D"
	var base_m := _mat(ice_col.darkened(0.12), 0.20, 0.32, 0.22)
	var rim_m := _mat(aurora_col, 0.12, 0.28, 1.25)
	for step_i in range(2):
		var dais := MeshInstance3D.new()
		var dm := CylinderMesh.new()
		dm.top_radius = 0.98 - float(step_i) * 0.24
		dm.bottom_radius = 1.10 - float(step_i) * 0.22
		dm.height = 0.16
		dm.radial_segments = 6
		dais.mesh = dm
		dais.position.y = 0.08 + float(step_i) * 0.15
		dais.material_override = base_m if step_i == 0 else rim_m
		n.add_child(dais)
	for k in range(4):
		var ang: float = float(k) * (PI * 0.5) + PI * 0.25
		var prong := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.bottom_radius = 0.14
		pm.top_radius = 0.02
		pm.height = 0.72
		pm.radial_segments = 6
		prong.mesh = pm
		prong.position = Vector3(cos(ang) * 0.78, 0.42, sin(ang) * 0.78)
		prong.rotation_degrees = Vector3(-sin(ang) * 24.0, 0.0, cos(ang) * 24.0)
		prong.material_override = rim_m
		n.add_child(prong)
	n.scale = Vector3.ONE * scale_f
	return n

static func _build_ice_obelisk_crown_3d(ice_col: Color, aurora_col: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "IceObeliskCrown"
	var core_m := _mat(ice_col.lightened(0.28), 0.06, 0.42, 1.35)
	var aur_m := _mat(aurora_col, 0.10, 0.32, 1.65)
	# Berlian kristal kembar atas-bawah
	for dir_y in [1.0, -1.0]:
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.bottom_radius = 0.34
		cm.top_radius = 0.02
		cm.height = 0.78 if dir_y > 0.0 else 0.46
		cm.radial_segments = 6
		cone.mesh = cm
		cone.position.y = (0.39 if dir_y > 0.0 else -0.23)
		if dir_y < 0.0:
			cone.rotation_degrees.z = 180.0
		cone.material_override = core_m
		n.add_child(cone)
	var halo := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.58
	tm.outer_radius = 0.63
	halo.mesh = tm
	halo.rotation_degrees = Vector3(18.0, 0.0, -18.0)
	halo.material_override = aur_m
	n.add_child(halo)
	for k in range(4):
		var ang: float = float(k) * (PI * 0.5)
		var sat := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.bottom_radius = 0.08
		sm.top_radius = 0.015
		sm.height = 0.34
		sm.radial_segments = 6
		sat.mesh = sm
		sat.position = Vector3(cos(ang) * 0.62, 0.08, sin(ang) * 0.62)
		sat.material_override = aur_m
		n.add_child(sat)
	n.scale = Vector3.ONE * scale_f
	return n

static func _build_glacier_terraces(root: Node3D) -> void:
	var deep_ice := _mat(Color(0.10, 0.26, 0.46), 0.32, 0.24)
	var mirror_ice := _mat(Color(0.56, 0.90, 1.0), 0.05, 0.48, 0.28)
	var snow_edge := _mat(Color(0.92, 0.97, 1.0), 0.72, 0.05)
	for side in [-1.0, 1.0]:
		for tier in range(2):
			var y: float = -0.54 - 0.54 * float(tier)
			var z: float = side * (10.0 + 2.65 * float(tier))
			for col in range(3):
				var x: float = float(col - 1) * (5.6 + 0.48 * float(tier))
				var w: float = 5.3 + 0.48 * float(tier)
				_add_box(root, Vector3(w, 0.58, 2.4), Vector3(x, y - 0.31, z), deep_ice)
				_add_box(root, Vector3(w - 0.24, 0.05, 2.1), Vector3(x, y, z), mirror_ice)
				_add_box(root, Vector3(w, 0.15, 0.18), Vector3(x, y + 0.03, z - side * 1.12), snow_edge)
				for ci in range(2):
					var cl := _build_ice_cluster_3d(Color(0.48, 0.90, 1.0), Color(0.36, 1.0, 0.76), 0.82 - 0.10 * float(tier))
					cl.position = Vector3(x + float(ci * 2 - 1) * 1.35, y + 0.02, z + float(ci * 2 - 1) * 0.32)
					cl.rotation_degrees.y = float((col * 2 + ci) * 55)
					root.add_child(cl)


# Bukit pasir + batu gurun malam untuk map Gurun Malam (base geometry unik)
static func _build_desert_rock_3d(sand_col: Color, rock_col: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "DesertRock3D"
	var rock_m := _mat(rock_col, 0.88, 0.04)
	var sand_m := _mat(sand_col, 0.92, 0.0)
	var sizes: Array = [
		Vector3(0.55, 0.42, 0.48),
		Vector3(0.38, 0.28, 0.34),
		Vector3(0.32, 0.22, 0.30),
	]
	var offsets: Array = [
		Vector3(0.0, 0.18, 0.0),
		Vector3(0.28, 0.10, 0.18),
		Vector3(-0.22, 0.08, -0.16),
	]
	for i in range(sizes.size()):
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = (sizes[i] as Vector3) * scale_f
		mi.mesh = box
		mi.material_override = rock_m if i == 0 else sand_m
		mi.position = (offsets[i] as Vector3) * scale_f
		mi.rotation_degrees = Vector3(float(i * 12), float(i * 37), float(i * 8))
		n.add_child(mi)
	return n

static func _build_desert_dunes(root: Node3D) -> void:
	var deep_sand := _mat(Color(0.42, 0.30, 0.16), 0.94, 0.0)
	var mid_sand := _mat(Color(0.62, 0.48, 0.28), 0.90, 0.0)
	var bright_sand := _mat(Color(0.82, 0.68, 0.42), 0.86, 0.0)
	var rock_col := Color(0.28, 0.22, 0.16)
	var moon_rim := _mat(Color(0.55, 0.68, 0.88), 0.55, 0.08, 0.12)

	for side in [-1.0, 1.0]:
		for tier in range(2):
			var y: float = -0.58 - 0.50 * float(tier)
			var z: float = side * (9.8 + 2.7 * float(tier))
			for col in range(3):
				var x: float = float(col - 1) * (5.5 + 0.5 * float(tier))
				var w: float = 5.2 + 0.5 * float(tier)
				# Badan bukit pasir bertingkat
				_add_box(root, Vector3(w, 0.72, 2.6), Vector3(x, y - 0.28, z), deep_sand)
				_add_box(root, Vector3(w * 0.92, 0.28, 2.1), Vector3(x, y + 0.12, z), mid_sand)
				# Puncak gundukan halus
				_add_box(root, Vector3(w * 0.55, 0.18, 1.2), Vector3(x + side * 0.15, y + 0.32, z), bright_sand)
				# Garis cahaya bulan di sisi luar
				_add_box(root, Vector3(w * 0.98, 0.06, 0.12), Vector3(x, y + 0.22, z - side * 1.22), moon_rim)
				# Batu gurun acak di beberapa petak
				if (col + tier) % 2 == 0:
					var rock := _build_desert_rock_3d(Color(0.72, 0.58, 0.36), rock_col, 0.85 - 0.12 * float(tier))
					rock.position = Vector3(x + float(col - 1) * 0.4, y + 0.38, z + side * 0.25)
					rock.rotation_degrees.y = float((col * 3 + tier) * 41)
					root.add_child(rock)

# ---------------------------------------------------------------- KASTIL PENYIHIR (menara markas + kristal sihir pusat)
static func _build_wizard_tower_3d(stone_col: Color, roof_col: Color, gold_col: Color, glow_col: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "WizardTower3D"
	var stone_m := _mat(stone_col, 0.78, 0.04)
	var roof_m := _mat(roof_col, 0.55, 0.10)
	var gold_m := _mat(gold_col, 0.28, 0.62, 0.30)
	var glow_m := _mat(glow_col, 0.10, 0.10, 2.2)

	var body := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.24
	bm.bottom_radius = 0.30
	bm.height = 0.72
	bm.radial_segments = 8
	body.mesh = bm
	body.position.y = 0.36
	body.material_override = stone_m
	n.add_child(body)

	var band := MeshInstance3D.new()
	var bnd := CylinderMesh.new()
	bnd.top_radius = 0.30
	bnd.bottom_radius = 0.30
	bnd.height = 0.05
	bnd.radial_segments = 8
	band.mesh = bnd
	band.position.y = 0.74
	band.material_override = gold_m
	n.add_child(band)

	var turret := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.19
	tm.bottom_radius = 0.22
	tm.height = 0.30
	tm.radial_segments = 8
	turret.mesh = tm
	turret.position.y = 0.91
	turret.material_override = stone_m
	n.add_child(turret)

	var roof := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.0
	rm.bottom_radius = 0.30
	rm.height = 0.56
	rm.radial_segments = 8
	roof.mesh = rm
	roof.position.y = 1.34
	roof.material_override = roof_m
	n.add_child(roof)

	var orb := MeshInstance3D.new()
	var om := SphereMesh.new()
	om.radius = 0.06
	om.height = 0.12
	orb.mesh = om
	orb.position.y = 1.66
	orb.material_override = glow_m
	n.add_child(orb)

	for wy in [0.34, 0.92]:
		var win := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(0.08, 0.15, 0.03)
		win.mesh = wm
		win.position = Vector3(0.0, float(wy), 0.27 if float(wy) < 0.5 else 0.20)
		win.material_override = glow_m
		n.add_child(win)

	n.scale = Vector3.ONE * scale_f
	return n

static func _build_magic_crystal_base_3d(stone_col: Color, gold_col: Color, glow_col: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "MagicCrystalBase3D"
	var stone_m := _mat(stone_col, 0.62, 0.10)
	var gold_m := _mat(gold_col, 0.26, 0.64, 0.34)
	var glow_m := _mat(glow_col, 0.10, 0.10, 2.0)

	var step_defs: Array = [[0.96, 0.10], [0.72, 0.10]]
	var y_acc: float = 0.0
	for sd in step_defs:
		var st := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = float(sd[0]) * 0.94
		sm.bottom_radius = float(sd[0])
		sm.height = float(sd[1])
		sm.radial_segments = 16
		st.mesh = sm
		st.position.y = y_acc + float(sd[1]) * 0.5
		st.material_override = stone_m
		n.add_child(st)
		y_acc += float(sd[1])

	var ring := MeshInstance3D.new()
	var rim := TorusMesh.new()
	rim.inner_radius = 0.62
	rim.outer_radius = 0.72
	ring.mesh = rim
	ring.scale = Vector3(1.0, 0.45, 1.0)
	ring.position.y = y_acc + 0.02
	ring.material_override = gold_m
	n.add_child(ring)

	for gi in range(4):
		var ga: float = float(gi) * PI * 0.5 + PI * 0.25
		var gem := MeshInstance3D.new()
		var gm := SphereMesh.new()
		gm.radius = 0.055
		gm.height = 0.11
		gem.mesh = gm
		gem.position = Vector3(cos(ga) * 0.82, 0.14, sin(ga) * 0.82)
		gem.material_override = glow_m
		n.add_child(gem)

	n.scale = Vector3.ONE * scale_f
	return n

static func _build_magic_crystal_crown_3d(glow_col: Color, gold_col: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "MagicCrystalCrown3D"
	var crystal_m := _mat(glow_col.lightened(0.10), 0.08, 0.30, 1.7)
	var gold_m := _mat(gold_col, 0.24, 0.66, 0.40)

	for flip in [1.0, -1.0]:
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 0.30
		cm.height = 0.52
		cm.radial_segments = 4
		cone.mesh = cm
		cone.position.y = 0.26 * float(flip)
		if float(flip) < 0.0:
			cone.rotation_degrees.x = 180.0
		cone.rotation_degrees.y = 45.0
		cone.material_override = crystal_m
		n.add_child(cone)

	var halo := MeshInstance3D.new()
	var hm := TorusMesh.new()
	hm.inner_radius = 0.50
	hm.outer_radius = 0.55
	halo.mesh = hm
	halo.rotation_degrees = Vector3(18.0, 0.0, 12.0)
	halo.material_override = gold_m
	n.add_child(halo)

	for oi in range(3):
		var oa: float = float(oi) * TAU / 3.0
		var gem := MeshInstance3D.new()
		var gm := SphereMesh.new()
		gm.radius = 0.04
		gm.height = 0.08
		gem.mesh = gm
		gem.position = Vector3(cos(oa) * 0.58, sin(oa * 2.0) * 0.12, sin(oa) * 0.58)
		gem.material_override = gold_m
		n.add_child(gem)

	n.scale = Vector3.ONE * scale_f
	return n

# ---------------------------------------------------------------- HUTAN NAGA KAYANGAN (lentera peri + naga melingkar)
static func _build_fairy_lantern_3d(wood_col: Color, glow_col: Color, leaf_col: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "FairyLantern3D"
	var wood_m := _mat(wood_col, 0.86, 0.02)
	var leaf_m := _mat(leaf_col, 0.70, 0.02)
	var glow_m := _mat(glow_col, 0.10, 0.05, 2.4)
	var cap_m := _mat(glow_col.lerp(Color(1.0, 0.35, 0.45), 0.55), 0.50, 0.02, 0.35)
	var stem_m := _mat(Color(0.95, 0.92, 0.84), 0.80, 0.0)

	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.035
	pm.bottom_radius = 0.055
	pm.height = 1.0
	pm.radial_segments = 6
	pole.mesh = pm
	pole.position.y = 0.5
	pole.material_override = wood_m
	n.add_child(pole)

	var arm := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(0.34, 0.035, 0.035)
	arm.mesh = am
	arm.position = Vector3(0.15, 0.96, 0.0)
	arm.material_override = wood_m
	n.add_child(arm)

	var lamp := MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.09
	lm.height = 0.20
	lamp.mesh = lm
	lamp.position = Vector3(0.31, 0.82, 0.0)
	lamp.material_override = glow_m
	n.add_child(lamp)

	for li in range(2):
		var leaf := MeshInstance3D.new()
		var lf := SphereMesh.new()
		lf.radius = 0.12
		lf.height = 0.24
		leaf.mesh = lf
		leaf.scale = Vector3(1.0, 0.28, 0.55)
		leaf.position = Vector3(-0.08 + float(li) * 0.16, 0.92 - float(li) * 0.04, 0.02)
		leaf.rotation_degrees = Vector3(0.0, float(li) * 50.0, 18.0 - float(li) * 36.0)
		leaf.material_override = leaf_m
		n.add_child(leaf)

	var stem := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.035
	sm.bottom_radius = 0.045
	sm.height = 0.14
	sm.radial_segments = 6
	stem.mesh = sm
	stem.position = Vector3(-0.18, 0.07, 0.10)
	stem.material_override = stem_m
	n.add_child(stem)
	var cap := MeshInstance3D.new()
	var cm := SphereMesh.new()
	cm.radius = 0.10
	cm.height = 0.20
	cap.mesh = cm
	cap.scale = Vector3(1.0, 0.62, 1.0)
	cap.position = Vector3(-0.18, 0.16, 0.10)
	cap.material_override = cap_m
	n.add_child(cap)

	n.scale = Vector3.ONE * scale_f
	return n

static func _build_dragon_stump_3d(bark_col: Color, moss_col: Color, glow_col: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "DragonStumpBase3D"
	var bark_m := _mat(bark_col, 0.88, 0.02)
	var moss_m := _mat(moss_col, 0.82, 0.0)
	var glow_m := _mat(glow_col, 0.10, 0.05, 2.0)

	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.78
	tm.bottom_radius = 0.98
	tm.height = 0.24
	tm.radial_segments = 14
	trunk.mesh = tm
	trunk.position.y = 0.12
	trunk.material_override = bark_m
	n.add_child(trunk)

	var top := MeshInstance3D.new()
	var tpm := CylinderMesh.new()
	tpm.top_radius = 0.74
	tpm.bottom_radius = 0.78
	tpm.height = 0.06
	tpm.radial_segments = 14
	top.mesh = tpm
	top.position.y = 0.27
	top.material_override = moss_m
	n.add_child(top)

	for ri in range(5):
		var ra: float = float(ri) * TAU / 5.0 + 0.3
		var rt := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 0.07
		rm.bottom_radius = 0.13
		rm.height = 0.50
		rm.radial_segments = 6
		rt.mesh = rm
		rt.position = Vector3(cos(ra) * 0.92, 0.10, sin(ra) * 0.92)
		rt.rotation = Vector3(sin(ra) * 1.05, 0.0, -cos(ra) * 1.05)
		rt.material_override = bark_m
		n.add_child(rt)

	for gi in range(4):
		var ga: float = float(gi) * PI * 0.5 + PI * 0.25
		var gem := MeshInstance3D.new()
		var gm := SphereMesh.new()
		gm.radius = 0.05
		gm.height = 0.10
		gem.mesh = gm
		gem.position = Vector3(cos(ga) * 0.62, 0.33, sin(ga) * 0.62)
		gem.material_override = glow_m
		n.add_child(gem)

	n.scale = Vector3.ONE * scale_f
	return n

static func _build_dragon_coil_3d(body_col: Color, glow_col: Color, gold_col: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = "DragonCoil3D"
	var body_m := _mat(body_col, 0.46, 0.18, 0.12)
	var belly_m := _mat(body_col.lightened(0.34), 0.52, 0.10)
	var gold_m := _mat(gold_col, 0.26, 0.62, 0.35)
	var eye_m := _mat(glow_col, 0.10, 0.05, 2.6)

	# Badan melingkar 2 gulungan (torus bertumpuk)
	for ci in range(2):
		var coil := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.30 - float(ci) * 0.06
		tm.outer_radius = 0.50 - float(ci) * 0.08
		coil.mesh = tm
		coil.position.y = -0.18 + float(ci) * 0.26
		coil.rotation_degrees.y = float(ci) * 40.0
		coil.material_override = body_m if ci == 0 else belly_m
		n.add_child(coil)

	# Duri emas di punggung gulungan bawah
	for si in range(8):
		var sa: float = float(si) * TAU / 8.0
		var spike := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.0
		sm.bottom_radius = 0.045
		sm.height = 0.14
		sm.radial_segments = 4
		spike.mesh = sm
		spike.position = Vector3(cos(sa) * 0.50, -0.02, sin(sa) * 0.50)
		spike.material_override = gold_m
		n.add_child(spike)

	# Leher naik ke atas + kepala
	var neck := MeshInstance3D.new()
	var nm := CylinderMesh.new()
	nm.top_radius = 0.10
	nm.bottom_radius = 0.16
	nm.height = 0.50
	nm.radial_segments = 8
	neck.mesh = nm
	neck.position = Vector3(0.10, 0.28, 0.0)
	neck.rotation_degrees.z = -10.0
	neck.material_override = body_m
	n.add_child(neck)

	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.15
	hm.height = 0.28
	head.mesh = hm
	head.position = Vector3(0.14, 0.58, 0.0)
	head.material_override = body_m
	n.add_child(head)

	var snout := MeshInstance3D.new()
	var snm := CylinderMesh.new()
	snm.top_radius = 0.0
	snm.bottom_radius = 0.09
	snm.height = 0.20
	snm.radial_segments = 6
	snout.mesh = snm
	snout.position = Vector3(0.30, 0.55, 0.0)
	snout.rotation_degrees.z = -90.0
	snout.material_override = belly_m
	n.add_child(snout)

	for side in [-1.0, 1.0]:
		var horn := MeshInstance3D.new()
		var hnm := CylinderMesh.new()
		hnm.top_radius = 0.0
		hnm.bottom_radius = 0.035
		hnm.height = 0.18
		hnm.radial_segments = 4
		horn.mesh = hnm
		horn.position = Vector3(0.08, 0.72, 0.07 * float(side))
		horn.rotation_degrees = Vector3(18.0 * float(side), 0.0, 38.0)
		horn.material_override = gold_m
		n.add_child(horn)
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.028
		em.height = 0.056
		eye.mesh = em
		eye.position = Vector3(0.22, 0.62, 0.095 * float(side))
		eye.material_override = eye_m
		n.add_child(eye)

	n.scale = Vector3.ONE * scale_f
	return n

# --- Phase 13: Builder 3D untuk 5 Map Baru (Bromo Lava, Pasar Apung, Taman Sakura, Raja Ampat, Kota Jamur) ---
static func _build_volcano_3d(rock_c: Color, lava_c: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	var rock_m := _mat(rock_c, 0.78, 0.08, 0.0)
	var lava_m := _mat(lava_c, 0.16, 0.10, 0.95)
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.46
	cm.bottom_radius = 1.18
	cm.height = 1.18
	cm.radial_segments = 10
	cone.mesh = cm
	cone.position = Vector3(0.0, 0.59, 0.0)
	cone.material_override = rock_m
	n.add_child(cone)

	var pool := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.42
	pm.bottom_radius = 0.36
	pm.height = 0.12
	pm.radial_segments = 10
	pool.mesh = pm
	pool.position = Vector3(0.0, 1.16, 0.0)
	pool.material_override = lava_m
	n.add_child(pool)

	for i in range(4):
		var ang: float = float(i) * PI * 0.5 + 0.35
		var vein := MeshInstance3D.new()
		var vm := BoxMesh.new()
		vm.size = Vector3(0.11, 0.85, 0.09)
		vein.mesh = vm
		vein.position = Vector3(cos(ang) * 0.72, 0.56, sin(ang) * 0.72)
		vein.rotation = Vector3(sin(ang) * 0.48, -ang, -cos(ang) * 0.48)
		vein.material_override = lava_m
		n.add_child(vein)
	_add_volcano_life(n, lava_m, lava_c)
	n.scale = Vector3.ONE * scale_f
	return n

# Animasi puncak gunung: asap mengepul, percikan lava/abu menyala, dan kolam lava berdenyut.
static func _add_volcano_life(n: Node3D, lava_m: StandardMaterial3D, lava_c: Color) -> void:
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.vertex_color_use_as_albedo = true
	smoke_mat.albedo_color = Color(1, 1, 1, 1)
	var smoke := CPUParticles3D.new()
	smoke.name = "VolcanoSmoke"
	smoke.position = Vector3(0.0, 1.26, 0.0)
	smoke.amount = 16
	smoke.lifetime = 4.0
	smoke.preprocess = 4.0
	smoke.local_coords = false
	smoke.direction = Vector3(0.0, 1.0, 0.0)
	smoke.spread = 16.0
	smoke.initial_velocity_min = 0.35
	smoke.initial_velocity_max = 0.6
	smoke.gravity = Vector3(0.10, 0.08, 0.0)
	smoke.scale_amount_min = 0.55
	smoke.scale_amount_max = 0.9
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.35))
	sc.add_point(Vector2(1.0, 1.7))
	smoke.scale_amount_curve = sc
	var sg := Gradient.new()
	sg.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	sg.colors = PackedColorArray([Color(0.30, 0.22, 0.20, 0.0), Color(0.34, 0.28, 0.27, 0.62), Color(0.20, 0.18, 0.18, 0.0)])
	smoke.color_ramp = sg
	var smm := SphereMesh.new()
	smm.radius = 0.2
	smm.height = 0.4
	smm.radial_segments = 8
	smm.rings = 4
	smm.material = smoke_mat
	smoke.mesh = smm
	n.add_child(smoke)

	var ember_mat := StandardMaterial3D.new()
	ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember_mat.vertex_color_use_as_albedo = true
	ember_mat.albedo_color = Color(1, 1, 1, 1)
	var ember := CPUParticles3D.new()
	ember.name = "VolcanoEmbers"
	ember.position = Vector3(0.0, 1.24, 0.0)
	ember.amount = 22
	ember.lifetime = 1.7
	ember.preprocess = 1.7
	ember.local_coords = false
	ember.direction = Vector3(0.0, 1.0, 0.0)
	ember.spread = 32.0
	ember.initial_velocity_min = 1.0
	ember.initial_velocity_max = 2.0
	ember.gravity = Vector3(0.0, -2.6, 0.0)
	ember.scale_amount_min = 0.5
	ember.scale_amount_max = 1.0
	var eg := Gradient.new()
	eg.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	eg.colors = PackedColorArray([Color(1.0, 0.85, 0.35, 1.0), lava_c, Color(0.5, 0.1, 0.05, 0.0)])
	ember.color_ramp = eg
	var em := SphereMesh.new()
	em.radius = 0.05
	em.height = 0.1
	em.radial_segments = 6
	em.rings = 3
	em.material = ember_mat
	ember.mesh = em
	n.add_child(ember)

	n.tree_entered.connect(func() -> void:
		var tw := n.create_tween().set_loops()
		tw.tween_property(lava_m, "emission_energy_multiplier", 1.6, 1.1).set_trans(Tween.TRANS_SINE)
		tw.tween_property(lava_m, "emission_energy_multiplier", 0.7, 1.1).set_trans(Tween.TRANS_SINE))

static func _build_lava_spire_3d(rock_c: Color, lava_c: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	var rock_m := _mat(rock_c, 0.75, 0.10, 0.0)
	var lava_m := _mat(lava_c, 0.18, 0.10, 0.85)
	var sp := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.08
	sm.bottom_radius = 0.42
	sm.height = 1.25
	sm.radial_segments = 6
	sp.mesh = sm
	sp.position = Vector3(0.0, 0.62, 0.0)
	sp.material_override = rock_m
	n.add_child(sp)
	var orb := MeshInstance3D.new()
	var om := SphereMesh.new()
	om.radius = 0.16
	orb.mesh = om
	orb.position = Vector3(0.0, 1.32, 0.0)
	orb.material_override = lava_m
	n.add_child(orb)
	n.scale = Vector3.ONE * scale_f
	return n

static func _build_lantern_pavilion_3d(wood_c: Color, gold_c: Color, red_c: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	var wood_m := _mat(wood_c, 0.68, 0.06, 0.0)
	var gold_m := _mat(gold_c, 0.24, 0.72, 0.35)
	var lan_m := _mat(red_c, 0.20, 0.08, 0.78)
	for sx in [-0.52, 0.52]:
		for sz in [-0.52, 0.52]:
			var p := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.065
			pm.bottom_radius = 0.075
			pm.height = 1.05
			p.mesh = pm
			p.position = Vector3(sx, 0.52, sz)
			p.material_override = wood_m
			n.add_child(p)
	var roof := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.12
	rm.bottom_radius = 1.08
	rm.height = 0.48
	rm.radial_segments = 4
	roof.mesh = rm
	roof.position = Vector3(0.0, 1.26, 0.0)
	roof.rotation_degrees = Vector3(0.0, 45.0, 0.0)
	roof.material_override = gold_m
	n.add_child(roof)
	var lan := MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.30
	lm.height = 0.52
	lan.mesh = lm
	lan.position = Vector3(0.0, 0.74, 0.0)
	lan.material_override = lan_m
	n.add_child(lan)
	n.scale = Vector3.ONE * scale_f
	return n

static func _build_jukung_boat_3d(wood_c: Color, team_c: Color, gold_c: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	var wood_m := _mat(wood_c, 0.65, 0.08, 0.0)
	var team_m := _mat(team_c, 0.42, 0.10, 0.05)
	var gold_m := _mat(gold_c, 0.22, 0.55, 0.65)
	var hull := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.46, 0.20, 1.08)
	hull.mesh = hm
	hull.position = Vector3(0.0, 0.12, 0.0)
	hull.material_override = wood_m
	n.add_child(hull)
	var canopy := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.42, 0.22, 0.48)
	canopy.mesh = cm
	canopy.position = Vector3(0.0, 0.30, 0.0)
	canopy.material_override = team_m
	n.add_child(canopy)
	var lamp := MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.11
	lamp.mesh = lm
	lamp.position = Vector3(0.0, 0.46, 0.42)
	lamp.material_override = gold_m
	n.add_child(lamp)
	n.scale = Vector3.ONE * scale_f
	return n

static func _build_pagoda_3d(red_c: Color, gold_c: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	var red_m := _mat(red_c, 0.44, 0.16, 0.06)
	var gold_m := _mat(gold_c, 0.22, 0.78, 0.24)
	var y_cur: float = 0.0
	for tier in range(3):
		var sc: float = 1.0 - float(tier) * 0.24
		var body := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.95 * sc, 0.36, 0.95 * sc)
		body.mesh = bm
		body.position = Vector3(0.0, y_cur + 0.18, 0.0)
		body.material_override = red_m
		n.add_child(body)
		var roof := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 0.32 * sc
		rm.bottom_radius = 0.96 * sc
		rm.height = 0.22
		rm.radial_segments = 4
		roof.mesh = rm
		roof.position = Vector3(0.0, y_cur + 0.44, 0.0)
		roof.rotation_degrees = Vector3(0.0, 45.0, 0.0)
		roof.material_override = gold_m
		n.add_child(roof)
		y_cur += 0.50
	var spire := MeshInstance3D.new()
	var spm := CylinderMesh.new()
	spm.top_radius = 0.02
	spm.bottom_radius = 0.08
	spm.height = 0.46
	spire.mesh = spm
	spire.position = Vector3(0.0, y_cur + 0.20, 0.0)
	spire.material_override = gold_m
	n.add_child(spire)
	n.scale = Vector3.ONE * scale_f
	return n

static func _build_sakura_tree_3d(pink_c: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	var bark_m := _mat(Color(0.32, 0.20, 0.14), 0.80, 0.04, 0.0)
	var pink_m := _mat(pink_c, 0.55, 0.02, 0.08)
	var pink2_m := _mat(pink_c.lightened(0.18), 0.52, 0.02, 0.10)
	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.10
	tm.bottom_radius = 0.16
	tm.height = 0.92
	trunk.mesh = tm
	trunk.position = Vector3(0.0, 0.46, 0.0)
	trunk.material_override = bark_m
	n.add_child(trunk)
	for off in [Vector3(0.0, 1.08, 0.0), Vector3(0.28, 0.96, 0.16), Vector3(-0.26, 0.94, -0.14), Vector3(0.04, 0.98, -0.26)]:
		var puff := MeshInstance3D.new()
		var pm := SphereMesh.new()
		pm.radius = 0.34
		puff.mesh = pm
		puff.position = off as Vector3
		puff.material_override = pink2_m if (off as Vector3).y > 1.0 else pink_m
		n.add_child(puff)
	n.scale = Vector3.ONE * scale_f
	return n

static func _build_karst_tower_3d(green_c: Color, gold_c: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	var rock_m := _mat(Color(0.55, 0.54, 0.46), 0.78, 0.06, 0.0)
	var green_m := _mat(green_c, 0.65, 0.04, 0.02)
	var gold_m := _mat(gold_c, 0.22, 0.78, 0.24)
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.72
	bm.bottom_radius = 1.06
	bm.height = 0.86
	bm.radial_segments = 8
	base.mesh = bm
	base.position = Vector3(0.0, 0.43, 0.0)
	base.material_override = rock_m
	n.add_child(base)
	var cap := MeshInstance3D.new()
	var cm := SphereMesh.new()
	cm.radius = 0.76
	cm.height = 0.62
	cap.mesh = cm
	cap.position = Vector3(0.0, 0.92, 0.0)
	cap.material_override = green_m
	n.add_child(cap)
	var crown := MeshInstance3D.new()
	var crm := CylinderMesh.new()
	crm.top_radius = 0.04
	crm.bottom_radius = 0.26
	crm.height = 0.48
	crm.radial_segments = 6
	crown.mesh = crm
	crown.position = Vector3(0.0, 1.38, 0.0)
	crown.material_override = gold_m
	n.add_child(crown)
	n.scale = Vector3.ONE * scale_f
	return n

static func _build_karst_island_3d(green_c: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	var rock_m := _mat(Color(0.56, 0.54, 0.46), 0.80, 0.05, 0.0)
	var green_m := _mat(green_c, 0.64, 0.04, 0.02)
	var r := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.34
	rm.bottom_radius = 0.48
	rm.height = 0.62
	rm.radial_segments = 7
	r.mesh = rm
	r.position = Vector3(0.0, 0.31, 0.0)
	r.material_override = rock_m
	n.add_child(r)
	var top := MeshInstance3D.new()
	var tm := SphereMesh.new()
	tm.radius = 0.40
	tm.height = 0.46
	top.mesh = tm
	top.position = Vector3(0.0, 0.68, 0.0)
	top.material_override = green_m
	n.add_child(top)
	n.scale = Vector3.ONE * scale_f
	return n

static func _build_giant_mushroom_3d(cap_c: Color, glow_c: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	var stem_m := _mat(Color(0.95, 0.91, 0.82), 0.56, 0.04, 0.04)
	var cap_m := _mat(cap_c, 0.38, 0.10, 0.22)
	var dot_m := _mat(glow_c, 0.16, 0.12, 0.80)
	var stem := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.24
	sm.bottom_radius = 0.36
	sm.height = 0.96
	stem.mesh = sm
	stem.position = Vector3(0.0, 0.48, 0.0)
	stem.material_override = stem_m
	n.add_child(stem)
	var cap := MeshInstance3D.new()
	var cm := SphereMesh.new()
	cm.radius = 0.92
	cm.height = 0.72
	cap.mesh = cm
	cap.position = Vector3(0.0, 1.06, 0.0)
	cap.material_override = cap_m
	n.add_child(cap)
	for i in range(6):
		var a: float = float(i) * TAU / 6.0
		var dot := MeshInstance3D.new()
		var dm := SphereMesh.new()
		dm.radius = 0.12
		dot.mesh = dm
		dot.position = Vector3(cos(a) * 0.64, 1.18, sin(a) * 0.64)
		dot.material_override = dot_m
		n.add_child(dot)
	n.scale = Vector3.ONE * scale_f
	return n

static func _build_glow_mushroom_3d(cap_c: Color, glow_c: Color, scale_f: float = 1.0) -> Node3D:
	var n := Node3D.new()
	var main_m := _build_giant_mushroom_3d(cap_c, glow_c, 0.56)
	n.add_child(main_m)
	var sub_m := _build_giant_mushroom_3d(glow_c.lerp(cap_c, 0.45), glow_c, 0.34)
	sub_m.position = Vector3(0.36, 0.0, 0.24)
	n.add_child(sub_m)
	n.scale = Vector3.ONE * scale_f
	return n

static func _si_add(root: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	mi.material_override = mat
	root.add_child(mi)

static func _si_box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b

static func _si_ball(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 12
	m.rings = 6
	return m

static func _si_cyl(rt: float, rb: float, h: float, seg: int = 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = rt
	c.bottom_radius = rb
	c.height = h
	c.radial_segments = seg
	return c

# Ikon zona aman unik per map (dipilih lewat "safe_icon" di JSON papan): heart, snowflake, sparkle4, cloud, gear,
# crescent, hex, crown, leaf, rune, flame, house, grain, drop, pearl.
static func _build_safe_icon(root: Node3D, icon: String, p: Vector3, col: Color, accent: Color) -> bool:
	if icon == "":
		return false
	var m := _mat(col, 0.22, 0.45, 0.55)
	var a := _mat(accent, 0.26, 0.50, 0.40)
	var ring_m := TorusMesh.new()
	ring_m.inner_radius = 0.37
	ring_m.outer_radius = 0.42
	ring_m.rings = 20
	ring_m.ring_segments = 6
	_si_add(root, ring_m, p + Vector3(0.0, 0.025, 0.0), a)
	var y: float = 0.05
	match icon:
		"heart":
			_si_add(root, _si_ball(0.105), p + Vector3(-0.074, y + 0.03, -0.074), m, Vector3.ZERO, Vector3(1.0, 0.55, 1.0))
			_si_add(root, _si_ball(0.105), p + Vector3(0.074, y + 0.03, -0.074), m, Vector3.ZERO, Vector3(1.0, 0.55, 1.0))
			_si_add(root, _si_box(0.21, 0.07, 0.21), p + Vector3(0.0, y + 0.03, 0.0), m, Vector3(0.0, 45.0, 0.0))
		"snowflake":
			for r in [0.0, 60.0, 120.0]:
				_si_add(root, _si_box(0.56, 0.04, 0.05), p + Vector3(0.0, y, 0.0), m, Vector3(0.0, r, 0.0))
				_si_add(root, _si_box(0.20, 0.035, 0.035), p + Vector3(0.0, y + 0.01, 0.0), a, Vector3(0.0, r + 45.0, 0.0))
			_si_add(root, _si_ball(0.06), p + Vector3(0.0, y + 0.02, 0.0), a)
		"sparkle4":
			_si_add(root, _si_box(0.58, 0.05, 0.07), p + Vector3(0.0, y, 0.0), m)
			_si_add(root, _si_box(0.58, 0.05, 0.07), p + Vector3(0.0, y, 0.0), m, Vector3(0.0, 90.0, 0.0))
			_si_add(root, _si_box(0.34, 0.045, 0.06), p + Vector3(0.0, y + 0.005, 0.0), a, Vector3(0.0, 45.0, 0.0))
			_si_add(root, _si_box(0.34, 0.045, 0.06), p + Vector3(0.0, y + 0.005, 0.0), a, Vector3(0.0, -45.0, 0.0))
			_si_add(root, _si_ball(0.07), p + Vector3(0.0, y + 0.03, 0.0), m)
		"cloud":
			_si_add(root, _si_ball(0.13), p + Vector3(-0.12, y + 0.03, 0.02), m, Vector3.ZERO, Vector3(1.0, 0.6, 1.0))
			_si_add(root, _si_ball(0.17), p + Vector3(0.0, y + 0.05, -0.02), m, Vector3.ZERO, Vector3(1.0, 0.6, 1.0))
			_si_add(root, _si_ball(0.12), p + Vector3(0.13, y + 0.03, 0.03), m, Vector3.ZERO, Vector3(1.0, 0.6, 1.0))
		"gear":
			_si_add(root, _si_cyl(0.19, 0.19, 0.05, 20), p + Vector3(0.0, y, 0.0), m)
			for i in range(8):
				var ang: float = TAU * float(i) / 8.0
				_si_add(root, _si_box(0.09, 0.05, 0.10), p + Vector3(cos(ang) * 0.23, y, sin(ang) * 0.23), m, Vector3(0.0, -rad_to_deg(ang), 0.0))
			_si_add(root, _si_cyl(0.07, 0.07, 0.07, 12), p + Vector3(0.0, y + 0.01, 0.0), a)
		"crescent":
			for i in range(9):
				var t: float = float(i) / 8.0
				var ang2: float = deg_to_rad(lerpf(100.0, 260.0, t))
				var rr: float = 0.05 + 0.07 * sin(t * PI)
				_si_add(root, _si_ball(rr), p + Vector3(cos(ang2) * 0.19 + 0.05, y + 0.02, sin(ang2) * 0.19), m, Vector3.ZERO, Vector3(1.0, 0.6, 1.0))
			_si_add(root, _si_ball(0.04), p + Vector3(0.14, y + 0.03, 0.0), a)
		"hex":
			_si_add(root, _si_cyl(0.25, 0.25, 0.05, 6), p + Vector3(0.0, y, 0.0), m)
			_si_add(root, _si_cyl(0.14, 0.14, 0.07, 6), p + Vector3(0.0, y + 0.01, 0.0), a, Vector3(0.0, 30.0, 0.0))
		"crown":
			_si_add(root, _si_box(0.38, 0.09, 0.14), p + Vector3(0.0, y, 0.0), m)
			for sx in [-0.14, 0.0, 0.14]:
				var h: float = 0.16 if sx == 0.0 else 0.12
				_si_add(root, _si_cyl(0.0, 0.055, h, 4), p + Vector3(sx, y + 0.045 + h * 0.5, 0.0), m, Vector3(0.0, 45.0, 0.0))
				_si_add(root, _si_ball(0.03), p + Vector3(sx, y + 0.06 + h, 0.0), a)
		"leaf":
			_si_add(root, _si_ball(0.12), p + Vector3(-0.07, y + 0.02, 0.0), m, Vector3(0.0, 35.0, 0.0), Vector3(0.55, 0.25, 1.7))
			_si_add(root, _si_ball(0.12), p + Vector3(0.07, y + 0.02, 0.0), m, Vector3(0.0, -35.0, 0.0), Vector3(0.55, 0.25, 1.7))
			_si_add(root, _si_box(0.03, 0.03, 0.34), p + Vector3(0.0, y, 0.05), a)
		"rune":
			var rm := TorusMesh.new()
			rm.inner_radius = 0.21
			rm.outer_radius = 0.26
			rm.rings = 20
			rm.ring_segments = 6
			_si_add(root, rm, p + Vector3(0.0, y, 0.0), m)
			_si_add(root, _si_box(0.20, 0.06, 0.20), p + Vector3(0.0, y + 0.01, 0.0), a, Vector3(0.0, 45.0, 0.0))
		"flame":
			_si_add(root, _si_cyl(0.0, 0.15, 0.32, 10), p + Vector3(0.0, y + 0.16, 0.0), m)
			_si_add(root, _si_cyl(0.0, 0.08, 0.18, 8), p + Vector3(0.0, y + 0.10, 0.0), a)
		"house":
			_si_add(root, _si_box(0.28, 0.13, 0.22), p + Vector3(0.0, y + 0.05, 0.0), a)
			var roof := PrismMesh.new()
			roof.size = Vector3(0.38, 0.15, 0.28)
			_si_add(root, roof, p + Vector3(0.0, y + 0.19, 0.0), m)
		"grain":
			for i in range(5):
				var ang3: float = deg_to_rad(-40.0 + 20.0 * float(i))
				_si_add(root, _si_ball(0.1), p + Vector3(sin(ang3) * 0.12, y + 0.02, -cos(ang3) * 0.12 + 0.04), m, Vector3(0.0, rad_to_deg(ang3), 0.0), Vector3(0.45, 0.3, 1.5))
			_si_add(root, _si_box(0.03, 0.03, 0.14), p + Vector3(0.0, y, 0.15), a)
		"drop":
			_si_add(root, _si_ball(0.13), p + Vector3(0.0, y + 0.07, 0.04), m)
			_si_add(root, _si_cyl(0.0, 0.115, 0.22, 12), p + Vector3(0.0, y + 0.17, 0.0), m)
		"pearl":
			_si_add(root, _si_ball(0.14), p + Vector3(0.0, y + 0.09, 0.0), _mat(Color(0.98, 0.95, 0.98), 0.12, 0.3, 0.35))
			var pr := TorusMesh.new()
			pr.inner_radius = 0.19
			pr.outer_radius = 0.23
			pr.rings = 18
			pr.ring_segments = 6
			_si_add(root, pr, p + Vector3(0.0, y, 0.0), m)
		_:
			return false
	return true

static func _build_themed_safe_zone(root: Node3D, style: String, sz_pos: Vector3, star_col: Color, trim_col: Color) -> bool:
	if style == "volcano":
		var obs_m := _mat(Color(0.18, 0.14, 0.14), 0.74, 0.12, 0.0)
		var fire_m := _mat(Color(1.0, 0.46, 0.10), 0.16, 0.10, 0.92)
		var ring := MeshInstance3D.new()
		var rm := TorusMesh.new()
		rm.inner_radius = 0.34
		rm.outer_radius = 0.41
		rm.rings = 8
		rm.ring_segments = 8
		ring.mesh = rm
		ring.position = sz_pos + Vector3(0.0, 0.025, 0.0)
		ring.material_override = fire_m
		root.add_child(ring)
		for sx in [-0.41, 0.41]:
			for sz in [-0.41, 0.41]:
				var post := MeshInstance3D.new()
				var pm := CylinderMesh.new()
				pm.top_radius = 0.055
				pm.bottom_radius = 0.07
				pm.height = 0.20
				pm.radial_segments = 6
				post.mesh = pm
				post.position = sz_pos + Vector3(sx, 0.10, sz)
				post.material_override = obs_m
				root.add_child(post)
				var flame := MeshInstance3D.new()
				var fm := SphereMesh.new()
				fm.radius = 0.065
				flame.mesh = fm
				flame.position = sz_pos + Vector3(sx, 0.23, sz)
				flame.material_override = fire_m
				root.add_child(flame)
		return true
	elif style == "lantern_pavilion":
		var wood_m := _mat(Color(0.42, 0.24, 0.12), 0.68, 0.06, 0.0)
		var lan_m := _mat(Color(1.0, 0.72, 0.22), 0.18, 0.12, 0.72)
		var ring := MeshInstance3D.new()
		var rm := TorusMesh.new()
		rm.inner_radius = 0.34
		rm.outer_radius = 0.40
		ring.mesh = rm
		ring.position = sz_pos + Vector3(0.0, 0.024, 0.0)
		ring.material_override = lan_m
		root.add_child(ring)
		for sx in [-0.41, 0.41]:
			for sz in [-0.41, 0.41]:
				var post := MeshInstance3D.new()
				var pm := CylinderMesh.new()
				pm.top_radius = 0.04
				pm.bottom_radius = 0.05
				pm.height = 0.22
				post.mesh = pm
				post.position = sz_pos + Vector3(sx, 0.11, sz)
				post.material_override = wood_m
				root.add_child(post)
				var orb := MeshInstance3D.new()
				var om := SphereMesh.new()
				om.radius = 0.065
				orb.mesh = om
				orb.position = sz_pos + Vector3(sx, 0.25, sz)
				orb.material_override = lan_m
				root.add_child(orb)
		return true
	elif style == "pagoda":
		# Gerbang Torii Merah Mini di 2 sisi petak + medali sakura di lantai
		var torii_m := _mat(Color(0.88, 0.18, 0.16), 0.42, 0.12, 0.06)
		var dark_m := _mat(Color(0.14, 0.12, 0.14), 0.60, 0.10, 0.0)
		var sakura_m := _mat(Color(1.0, 0.70, 0.82), 0.30, 0.08, 0.25)
		var medal := MeshInstance3D.new()
		var mm := CylinderMesh.new()
		mm.top_radius = 0.30
		mm.bottom_radius = 0.34
		mm.height = 0.04
		mm.radial_segments = 5
		medal.mesh = mm
		medal.position = sz_pos + Vector3(0.0, 0.02, 0.0)
		medal.material_override = sakura_m
		root.add_child(medal)
		for sx in [-0.40, 0.40]:
			var p := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.042
			pm.bottom_radius = 0.048
			pm.height = 0.44
			p.mesh = pm
			p.position = sz_pos + Vector3(sx, 0.22, -0.38)
			p.material_override = torii_m
			root.add_child(p)
		var beam1 := MeshInstance3D.new()
		var b1m := BoxMesh.new()
		b1m.size = Vector3(1.02, 0.06, 0.08)
		beam1.mesh = b1m
		beam1.position = sz_pos + Vector3(0.0, 0.44, -0.38)
		beam1.material_override = dark_m
		root.add_child(beam1)
		var beam2 := MeshInstance3D.new()
		var b2m := BoxMesh.new()
		b2m.size = Vector3(0.88, 0.045, 0.06)
		beam2.mesh = b2m
		beam2.position = sz_pos + Vector3(0.0, 0.34, -0.38)
		beam2.material_override = torii_m
		root.add_child(beam2)
		return true
	elif style == "karst_tower":
		var gold_m := _mat(star_col, 0.22, 0.78, 0.24)
		var aqua_m := _mat(trim_col, 0.22, 0.20, 0.35)
		var ring := MeshInstance3D.new()
		var rm := TorusMesh.new()
		rm.inner_radius = 0.34
		rm.outer_radius = 0.40
		ring.mesh = rm
		ring.position = sz_pos + Vector3(0.0, 0.024, 0.0)
		ring.material_override = aqua_m
		root.add_child(ring)
		for rot_deg in [0.0, 45.0]:
			var sq := MeshInstance3D.new()
			var sqm := BoxMesh.new()
			sqm.size = Vector3(0.42, 0.04, 0.42)
			sq.mesh = sqm
			sq.position = sz_pos + Vector3(0.0, 0.024, 0.0)
			sq.rotation_degrees = Vector3(0.0, rot_deg, 0.0)
			sq.material_override = gold_m
			root.add_child(sq)
		return true
	elif style == "giant_mushroom":
		var glow_m := _mat(Color(0.36, 0.96, 0.74), 0.18, 0.10, 0.65)
		var cap_m := _mat(Color(0.86, 0.34, 0.96), 0.34, 0.10, 0.35)
		var ring := MeshInstance3D.new()
		var rm := TorusMesh.new()
		rm.inner_radius = 0.34
		rm.outer_radius = 0.40
		ring.mesh = rm
		ring.position = sz_pos + Vector3(0.0, 0.024, 0.0)
		ring.material_override = glow_m
		root.add_child(ring)
		for sx in [-0.40, 0.40]:
			for sz in [-0.40, 0.40]:
				var cap := MeshInstance3D.new()
				var cm := SphereMesh.new()
				cm.radius = 0.085
				cm.height = 0.09
				cap.mesh = cm
				cap.position = sz_pos + Vector3(sx, 0.11, sz)
				cap.material_override = cap_m
				root.add_child(cap)
		return true
	return false

static func build_scene(parent: Node3D, board_def: Dictionary, team_flag_defs: Dictionary = {}) -> Dictionary:
	var root := Node3D.new()
	root.name = "LudoBoardRoot"
	parent.add_child(root)

	var env_d: Dictionary = board_def.get("environment", {}) as Dictionary
	var brd_d: Dictionary = board_def.get("board", {}) as Dictionary
	var team_cols: Array = get_team_colors(board_def)
	var safe_stars: Array = get_safe_stars(board_def)

	var frame_col: Color = _col(brd_d.get("frame_color", "#1a2848"), Color(0.10, 0.16, 0.28))
	var trim_col: Color = _col(brd_d.get("trim_color", "#28dcff"), Color(0.16, 0.86, 1.0))
	var tile_col: Color = _col(brd_d.get("tile_color", "#eef4ff"), Color(0.93, 0.96, 1.0))
	var tile_alt: Color = _col(brd_d.get("tile_alt_color", "#d5e4fa"), Color(0.84, 0.89, 0.98))
	var star_col: Color = _col(brd_d.get("star_color", "#ffd84d"), Color(1.0, 0.85, 0.30))
	var center_col: Color = _col(brd_d.get("center_color", "#1b3466"), Color(0.11, 0.20, 0.40))
	var crown_col: Color = _col(brd_d.get("crown_color", "#ffc824"), Color(1.0, 0.78, 0.14))
	var tile_h: float = float(brd_d.get("tile_height", 0.24))
	var glow_e: float = float(brd_d.get("glow_intensity", 1.2))
	var tile_style: String = String(brd_d.get("tile_style", "futuristic")).strip_edges().to_lower()
	var yard_elev: float = clampf(float(brd_d.get("yard_elevation", 0.42)), 0.0, 0.85)
	var center_style: String = String(brd_d.get("center_style", "blackhole")).strip_edges().to_lower()
	var yard_deco: String = String(brd_d.get("yard_deco", "")).strip_edges().to_lower()
	var safe_icon: String = String(brd_d.get("safe_icon", "")).strip_edges().to_lower()
	var home_step_rise: float = clampf(float(brd_d.get("home_step_rise", 0.05)), 0.02, 0.30)
	var lounge_enabled: bool = bool(brd_d.get("lounge_enabled", true))
	var elev_raw: Variant = brd_d.get("elevation", {})
	var elev_d: Dictionary = elev_raw as Dictionary if elev_raw is Dictionary else {}
	elev_style = String(elev_d.get("style", "flat")).strip_edges().to_lower()
	if elev_style != "rolling" and elev_style != "pyramid":
		elev_style = "flat"
	var max_elev_amp: float = 1.60 if elev_style == "pyramid" else 0.60
	elev_amp = clampf(float(elev_d.get("amp", 0.34)), 0.0, max_elev_amp) if elev_style != "flat" else 0.0

	# 1. Environment (Soft Filmic + Sky IBL + Aesthetic Lifted-Shadow LUT + 360° Studio Lighting)
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	var raw_top: Color = _col(env_d.get("sky_top", "#3a86e8"), Color(0.23, 0.53, 0.91))
	var raw_hor: Color = _col(env_d.get("sky_horizon", "#9ad6ff"), Color(0.60, 0.84, 1.0))
	var raw_gnd: Color = _col(env_d.get("ground_bottom", "#4f6d9e"), Color(0.31, 0.43, 0.62))
	# Kalibrasi luminance Sky IBL ke rentang studio seimbang (tidak silau putih di map terang, tidak hitam pekat di map gelap)
	sky_mat.sky_top_color = raw_top.lerp(Color(0.24, 0.34, 0.50), 0.45)
	sky_mat.sky_horizon_color = raw_hor.lerp(Color(0.42, 0.48, 0.56), 0.52)
	sky_mat.ground_bottom_color = raw_gnd.lerp(Color(0.22, 0.26, 0.34), 0.55)
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color.lerp(sky_mat.ground_bottom_color, 0.40)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# Ambient COLOR terkendali agar warna map terang tidak dicuci putih & map gelap tetap berdimensi jernih
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = _col(env_d.get("ambient_color", "#d8e4f4"), Color(0.85, 0.89, 0.96)).lerp(Color(0.88, 0.90, 0.94), 0.35)
	env.ambient_light_energy = clampf(float(env_d.get("ambient_energy", 0.38)), 0.30, 0.44)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.86
	env.tonemap_white = 4.2 # eksposur bersih anti-silau di gl_compatibility, warna pekat & tajam
	env.glow_enabled = true
	env.glow_intensity = 0.08
	env.glow_strength = 0.55
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 2.0
	env.adjustment_enabled = true
	env.adjustment_brightness = 0.99
	env.adjustment_contrast = clampf(float(env_d.get("contrast", 1.09)), 1.04, 1.14)
	env.adjustment_saturation = clampf(float(env_d.get("saturation", 1.07)), 0.98, 1.14)
	var lut_tex: Texture2D = _build_cinematic_lut(env_d)
	if lut_tex != null:
		env.adjustment_color_correction = lut_tex
	# Matikan fog di papan agar warna tajam & tidak berkabut pucat
	env.fog_enabled = false

	# Crisp Pro Daylight 3-Point Lighting (dikalibrasi khusus gl_compatibility agar zero blowout):
	var sun := DirectionalLight3D.new()
	sun.light_color = _col(env_d.get("sun_color", "#fff4de"), Color(1.0, 0.96, 0.87))
	sun.light_energy = clampf(float(env_d.get("sun_energy", 0.72)), 0.56, 0.82)
	sun.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.52
	sun.shadow_blur = 0.75
	root.add_child(sun)

	var fill_l := DirectionalLight3D.new()
	fill_l.light_color = _col(env_d.get("fill_color", "#b8dcff"), trim_col.lightened(0.38))
	fill_l.light_energy = 0.14
	fill_l.rotation_degrees = Vector3(-32.0, -146.0, 0.0)
	fill_l.shadow_enabled = false
	root.add_child(fill_l)

	# Lampu isian mengikuti orbit kamera 360° — cukup mengangkat detail wajah pion tanpa mencuci warna
	var cam_fill := DirectionalLight3D.new()
	cam_fill.name = "CameraOrbitFill"
	cam_fill.light_color = Color(1.0, 0.98, 0.95)
	cam_fill.light_energy = 0.12
	cam_fill.rotation_degrees = Vector3(-26.0, 0.0, 0.0)
	cam_fill.shadow_enabled = false
	root.add_child(cam_fill)

	# 2. Rangka Panggung Papan Futuristik
	var board_span: float = 15.0 * TILE_STEP + 1.4
	var base_mi := MeshInstance3D.new()
	var base_bm := BoxMesh.new()
	base_bm.size = Vector3(board_span, 0.9, board_span)
	base_mi.mesh = base_bm
	base_mi.position = Vector3(0.0, -0.46, 0.0)
	base_mi.material_override = _mat(frame_col, 0.38, 0.42)
	root.add_child(base_mi)

	# 4 strip trim neon di sisi papan
	var trim_mat := _mat(trim_col, 0.28, 0.22, clampf(glow_e * 0.25, 0.0, 0.28))
	for side_i in range(4):
		var tm := MeshInstance3D.new()
		var tbm := BoxMesh.new()
		if side_i < 2:
			tbm.size = Vector3(board_span + 0.16, 0.14, 0.16)
			tm.position = Vector3(0.0, -0.06, (board_span * 0.5 + 0.04) * (1.0 if side_i == 0 else -1.0))
		else:
			tbm.size = Vector3(0.16, 0.14, board_span + 0.16)
			tm.position = Vector3((board_span * 0.5 + 0.04) * (1.0 if side_i == 2 else -1.0), -0.06, 0.0)
		tm.mesh = tbm
		tm.material_override = trim_mat
		root.add_child(tm)

	# 3. 52 Petak Jalur Keliling Bertekstur Modular
	var tile_rough: float = 0.20 if tile_style == "ice" else (0.28 if tile_style == "coral" else (0.38 if tile_style == "metallic" else (0.34 if tile_style == "marble" else 0.54)))
	var tile_metal: float = 0.28 if tile_style == "ice" else (0.18 if tile_style == "coral" else (0.42 if tile_style == "metallic" else (0.14 if tile_style == "marble" else 0.06)))
	if tile_style == "rune":
		tile_rough = 0.34
		tile_metal = 0.22
	elif tile_style == "root":
		tile_rough = 0.80
		tile_metal = 0.02
	var tile_m_a := _create_tile_mat(tile_style, tile_col, trim_col, tile_rough, tile_metal)
	var tile_m_b := _create_tile_mat(tile_style, tile_alt, trim_col, tile_rough + 0.04, tile_metal)
	var star_m := _mat(star_col, 0.24, 0.58, 0.32)
	var arrow_m := _mat(Color(1.0, 1.0, 1.0), 0.22, 0.15, 0.55)
	var track_tiles: Dictionary = {}

	for idx in range(TRACK_GRID.size()):
		var cell: Vector2i = TRACK_GRID[idx]
		var t_elev: float = track_elev(idx)
		var tmi := MeshInstance3D.new()
		var tbm := BoxMesh.new()
		tbm.size = Vector3(TILE_STEP * 0.88, tile_h + t_elev, TILE_STEP * 0.88)
		tmi.mesh = tbm
		tmi.position = grid_to_world(cell, (tile_h + t_elev) * 0.5)
		var start_team: int = START_TRACK_INDEX.find(idx)
		if start_team >= 0:
			tmi.material_override = _create_tile_mat(tile_style, team_cols[start_team] as Color, Color(1.0, 1.0, 1.0), 0.36, 0.12, 0.08)
		else:
			tmi.material_override = tile_m_a if (idx % 2 == 0) else tile_m_b
		root.add_child(tmi)
		track_tiles[idx] = tmi

		# Panah 3D penunjuk arah di petak START tiap tim
		if start_team >= 0:
			var next_cell: Vector2i = TRACK_GRID[(idx + 1) % TRACK_GRID.size()]
			var dir_v := Vector2(float(next_cell.x - cell.x), float(next_cell.y - cell.y))
			var arr := MeshInstance3D.new()
			var acm := PrismMesh.new()
			acm.size = Vector3(0.36, 0.44, 0.06)
			arr.mesh = acm
			arr.position = grid_to_world(cell, tile_h + 0.035 + t_elev)
			arr.rotation = Vector3(PI * 0.5, atan2(dir_v.x, dir_v.y), 0.0)
			arr.material_override = arrow_m
			root.add_child(arr)

		# Penanda Bintang Aman 3D + bingkai neon lembut
		if safe_stars.has(idx):
			if center_style == "stupa":
				# Zona Aman Khusus Candi: Medali Surya Majapahit 8-sudut + cincin batu-emas + 4 pilar gapura sudut mini
				var sz_pos: Vector3 = grid_to_world(cell, tile_h + t_elev)
				var stone_m := _mat(Color(0.32, 0.28, 0.25), 0.72, 0.08, 0.0)
				var gold_m := _mat(star_col, 0.24, 0.76, 0.22)
				var gem_m := _mat(Color(1.0, 0.88, 0.45), 0.14, 0.30, 0.42)

				# Cincin oktagonal pelindung di dasar petak
				var ring := MeshInstance3D.new()
				var ring_m := TorusMesh.new()
				ring_m.inner_radius = 0.35
				ring_m.outer_radius = 0.41
				ring_m.rings = 8
				ring_m.ring_segments = 8
				ring.mesh = ring_m
				ring.position = sz_pos + Vector3(0.0, 0.025, 0.0)
				ring.material_override = gold_m
				root.add_child(ring)

				# Bintang 8-sudut Surya Majapahit (2 lapis bujur sangkar emas silang 45 derajat)
				for rot_deg in [0.0, 45.0]:
					var sq := MeshInstance3D.new()
					var sqm := BoxMesh.new()
					sqm.size = Vector3(0.44, 0.04, 0.44)
					sq.mesh = sqm
					sq.position = sz_pos + Vector3(0.0, 0.024, 0.0)
					sq.rotation_degrees = Vector3(0.0, rot_deg, 0.0)
					sq.material_override = gold_m
					root.add_child(sq)

				# Kubah mutiara pusat
				var orb := MeshInstance3D.new()
				var orbm := CylinderMesh.new()
				orbm.top_radius = 0.11
				orbm.bottom_radius = 0.16
				orbm.height = 0.055
				orbm.radial_segments = 8
				orb.mesh = orbm
				orb.position = sz_pos + Vector3(0.0, 0.042, 0.0)
				orb.material_override = gem_m
				root.add_child(orb)

				# 4 Pilar Gapura Mini di 4 sudut petak (tidak menghalangi pion di tengah)
				for sx in [-0.41, 0.41]:
					for sz in [-0.41, 0.41]:
						var pil := MeshInstance3D.new()
						var pilm := BoxMesh.new()
						pilm.size = Vector3(0.11, 0.22, 0.11)
						pil.mesh = pilm
						pil.position = sz_pos + Vector3(sx, 0.11, sz)
						pil.material_override = stone_m
						root.add_child(pil)

						var cap := MeshInstance3D.new()
						var capm := CylinderMesh.new()
						capm.top_radius = 0.015
						capm.bottom_radius = 0.075
						capm.height = 0.08
						capm.radial_segments = 4
						cap.mesh = capm
						cap.position = sz_pos + Vector3(sx, 0.25, sz)
						cap.rotation_degrees = Vector3(0.0, 45.0, 0.0)
						cap.material_override = gold_m
						root.add_child(cap)
			elif _build_themed_safe_zone(root, center_style, grid_to_world(cell, tile_h + t_elev), star_col, trim_col):
				pass
			elif _build_safe_icon(root, safe_icon, grid_to_world(cell, tile_h + t_elev), star_col, trim_col):
				pass
			else:
				var st := MeshInstance3D.new()
				var stm := CylinderMesh.new()
				stm.top_radius = 0.28
				stm.bottom_radius = 0.32
				stm.height = 0.07
				stm.radial_segments = 5
				st.mesh = stm
				st.position = grid_to_world(cell, tile_h + 0.035 + t_elev)
				st.material_override = star_m
				root.add_child(st)

	# 4. 4x5 Petak Jalur Pulang Menanjak Bertahap Menuju Tengah + Panah 3D Penunjuk Finish (Semua Map)
	var home_tiles: Dictionary = {}
	for ti in range(4):
		var lane: Array = HOME_LANES[ti] as Array
		var lmat := _create_tile_mat(tile_style, team_cols[ti] as Color, crown_col, 0.34, 0.14, 0.10)
		var l_nodes: Array = []
		for step_i in range(lane.size()):
			var cell: Vector2i = lane[step_i]
			var rise: float = float(step_i + 1) * home_step_rise
			var h_cur: float = tile_h + 0.03 + rise
			var lmi := MeshInstance3D.new()
			var lbm := BoxMesh.new()
			lbm.size = Vector3(TILE_STEP * 0.88, h_cur, TILE_STEP * 0.88)
			lmi.mesh = lbm
			lmi.position = grid_to_world(cell, h_cur * 0.5)
			lmi.material_override = lmat
			root.add_child(lmi)
			l_nodes.append(lmi)

			# Panah 3D penunjuk arah naik menuju pusat Finish (7, 7)
			var next_c: Vector2i = lane[step_i + 1] if (step_i + 1 < lane.size()) else Vector2i(7, 7)
			var hdir := Vector2(float(next_c.x - cell.x), float(next_c.y - cell.y))
			var harr := MeshInstance3D.new()
			var hacm := PrismMesh.new()
			hacm.size = Vector3(0.32, 0.38, 0.05)
			harr.mesh = hacm
			harr.position = grid_to_world(cell, h_cur + 0.026)
			harr.rotation = Vector3(PI * 0.5, atan2(hdir.x, hdir.y), 0.0)
			harr.material_override = arrow_m
			root.add_child(harr)
		home_tiles[ti] = l_nodes

	# 5. 4 Markas Yard Tim Bertingkat (+yard_elev) + Tangga Kecil + Bendera Kustom Tiap Markas
	var yard_flags: Array = []
	var yard_neons: Dictionary = {}
	var flag_corners: Array = [
		[Vector2(-2.52, -2.52), deg_to_rad(-35.0)],
		[Vector2(2.52, -2.52), deg_to_rad(-145.0)],
		[Vector2(2.52, 2.52), deg_to_rad(145.0)],
		[Vector2(-2.52, 2.52), deg_to_rad(35.0)],
	]
	for ti in range(4):
		var orig: Vector2i = YARD_ORIGINS[ti]
		var tc: Color = team_cols[ti] as Color
		var center_cell := Vector2(float(orig.x) + 2.5, float(orig.y) + 2.5)
		var yard_h: float = tile_h + yard_elev + 0.08
		var y_pos := Vector3((center_cell.x - BOARD_ORIGIN_OFFSET) * TILE_STEP, yard_h * 0.5, (center_cell.y - BOARD_ORIGIN_OFFSET) * TILE_STEP)
		var ymi := MeshInstance3D.new()
		var ybm := BoxMesh.new()
		ybm.size = Vector3(TILE_STEP * 5.82, yard_h, TILE_STEP * 5.82)
		ymi.mesh = ybm
		ymi.position = y_pos
		var yard_outer_mat: StandardMaterial3D = _create_tile_mat(tile_style, tc, tc.lightened(0.22), 0.84, 0.0)
		yard_outer_mat.metallic_specular = 0.14
		ymi.material_override = yard_outer_mat
		root.add_child(ymi)

		# Bingkai putih matte lembut di puncak podium markas (berpendar halus saat giliran tim)
		var rim_mat := _mat(Color(0.90, 0.92, 0.96), 0.80, 0.0, 0.02)
		rim_mat.metallic_specular = 0.14
		var rim_mi := MeshInstance3D.new()
		var rim_bm := BoxMesh.new()
		rim_bm.size = Vector3(TILE_STEP * 4.92, 0.05, TILE_STEP * 4.92)
		rim_mi.mesh = rim_bm
		rim_mi.position = Vector3(y_pos.x, yard_h + 0.015, y_pos.z)
		rim_mi.material_override = rim_mat
		root.add_child(rim_mi)

		# Panel dalam podium soft-matte (anti-silau, tetap lembut & kontras dengan pion/dadu)
		var floor_mat := _mat(tc.darkened(0.10), 0.88, 0.0, 0.0)
		floor_mat.metallic_specular = 0.10
		floor_mat.emission_enabled = true
		floor_mat.emission = tc.darkened(0.10)
		floor_mat.emission_energy_multiplier = 0.0
		var imi := MeshInstance3D.new()
		var ibm := BoxMesh.new()
		ibm.size = Vector3(TILE_STEP * 4.56, 0.06, TILE_STEP * 4.56)
		imi.mesh = ibm
		imi.position = Vector3(y_pos.x, yard_h + 0.025, y_pos.z)
		imi.material_override = floor_mat
		root.add_child(imi)
		yard_neons[ti] = {"rim_mat": rim_mat, "floor_mat": floor_mat, "color": tc}

		# 4 soket pion di 4 sudut luar podium agar tengah markas bersih & lega untuk arena jatuh dadu
		var sock_mat := _mat(tc.darkened(0.40), 0.86, 0.0, 0.0)
		sock_mat.metallic_specular = 0.10
		for spi in range(4):
			var smi := MeshInstance3D.new()
			var scm := CylinderMesh.new()
			scm.top_radius = 0.42
			scm.bottom_radius = 0.46
			scm.height = 0.07
			scm.radial_segments = 18
			smi.mesh = scm
			var spos: Vector3 = yard_slot_world(ti, spi, tile_h, yard_elev)
			smi.position = Vector3(spos.x, yard_h + 0.04, spos.z)
			smi.material_override = sock_mat
			root.add_child(smi)

		# Arena jatuh dadu di tengah markas (pad soft-felt matte + cincin tipis lembut)
		var dpad := MeshInstance3D.new()
		var dpcm := CylinderMesh.new()
		dpcm.top_radius = 1.04
		dpcm.bottom_radius = 1.08
		dpcm.height = 0.02
		dpcm.radial_segments = 28
		dpad.mesh = dpcm
		dpad.position = Vector3(y_pos.x, yard_h + 0.056, y_pos.z)
		var dpad_mat := _mat(tc.darkened(0.26), 0.92, 0.0, 0.0)
		dpad_mat.metallic_specular = 0.08
		dpad.material_override = dpad_mat
		root.add_child(dpad)

		var dring := MeshInstance3D.new()
		var drtm := TorusMesh.new()
		drtm.inner_radius = 1.02
		drtm.outer_radius = 1.10
		drtm.rings = 28
		drtm.ring_segments = 8
		dring.mesh = drtm
		dring.position = Vector3(y_pos.x, yard_h + 0.062, y_pos.z)
		var dring_mat := _mat(tc.lightened(0.32), 0.72, 0.04, 0.14)
		dring_mat.metallic_specular = 0.16
		dring.material_override = dring_mat
		root.add_child(dring)

		# Emblem Esport bundar di lantai tengah benteng (tempat dadu jatuh), serasi dengan bendera tim
		var f_def_floor: Dictionary = team_flag_defs.get(ti, {}) as Dictionary
		var emb_tex: Texture2D = _generate_emblem_texture(f_def_floor, tc)
		var emb_mi := MeshInstance3D.new()
		var emb_qm := QuadMesh.new()
		emb_qm.size = Vector2(1.98, 1.98)
		emb_mi.mesh = emb_qm
		emb_mi.rotation.x = -PI * 0.5
		emb_mi.position = Vector3(y_pos.x, yard_h + 0.068, y_pos.z)
		var emb_mat := StandardMaterial3D.new()
		emb_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		emb_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.96)
		emb_mat.albedo_texture = emb_tex
		emb_mat.roughness = 0.78
		emb_mat.metallic = 0.08
		emb_mat.emission_enabled = true
		emb_mat.emission_texture = emb_tex
		emb_mat.emission = Color(1.0, 1.0, 1.0)
		emb_mat.emission_energy_multiplier = 0.14
		emb_mi.material_override = emb_mat
		root.add_child(emb_mi)
		(yard_neons[ti] as Dictionary)["emb_mat"] = emb_mat

		# Tangga 3 anak tangga turun dari podium markas menuju petak START
		if yard_elev > 0.08:
			var st_cell: Vector2i = TRACK_GRID[int(START_TRACK_INDEX[ti])]
			var st_w: Vector3 = grid_to_world(st_cell, 0.0)
			var step_dir: Vector3 = Vector3.ZERO
			match ti:
				0: step_dir = Vector3(0.0, 0.0, -1.0)
				1: step_dir = Vector3(1.0, 0.0, 0.0)
				2: step_dir = Vector3(0.0, 0.0, 1.0)
				3: step_dir = Vector3(-1.0, 0.0, 0.0)
			var stair_mat := _mat(tc.lightened(0.14), 0.82, 0.0)
			stair_mat.metallic_specular = 0.12
			for si in range(3):
				var frac: float = float(si + 1) / 3.0
				var sh: float = tile_h + yard_elev * frac
				var smi2 := MeshInstance3D.new()
				var sbm2 := BoxMesh.new()
				if absf(step_dir.z) > 0.5:
					sbm2.size = Vector3(TILE_STEP * 0.78, sh, 0.22)
				else:
					sbm2.size = Vector3(0.22, sh, TILE_STEP * 0.78)
				smi2.mesh = sbm2
				var off_d: float = 0.42 + float(si) * 0.18
				smi2.position = Vector3(st_w.x + step_dir.x * off_d, sh * 0.5, st_w.z + step_dir.z * off_d)
				smi2.material_override = stair_mat
				root.add_child(smi2)

		# Bendera kustom di sudut luar podium masing-masing markas (DLC / Battle Pass)
		var fc_info: Array = flag_corners[ti] as Array
		var fc_off: Vector2 = fc_info[0] as Vector2
		var fc_yaw: float = float(fc_info[1])
		var f_def: Dictionary = team_flag_defs.get(ti, {}) as Dictionary
		var f_built: Dictionary = _build_yard_flag(tc, f_def, fc_yaw)
		var f_root: Node3D = f_built["root"] as Node3D
		f_root.name = "YardFlag_%d" % ti
		f_root.position = Vector3(y_pos.x + fc_off.x, yard_h, y_pos.z + fc_off.y)
		root.add_child(f_root)
		yard_flags.append({"pivot": f_built["pivot"], "phase": float(ti) * 1.45})

		# Dekorasi sudut markas tematik (stupa kecil, rumah adat mini, atau lolipop mini)
		if yard_deco != "":
			for ci_d in range(4):
				if ci_d == ti:
					continue
				var dc_off: Vector2 = (flag_corners[ci_d] as Array)[0] as Vector2
				var deco_node: Node3D = null
				if yard_deco == "stupa":
					deco_node = _build_stupa_3d(tile_alt.lerp(tc, 0.16), crown_col, 0.34)
				elif yard_deco == "rumah_adat":
					deco_node = _build_rumah_adat_3d(frame_col.lightened(0.18), tc.darkened(0.28), crown_col, 0.32)
				elif yard_deco == "padi":
					deco_node = _build_padi_clumps_3d(0.9)
				elif yard_deco == "lollipop":
					deco_node = _build_lollipop_3d(tc, crown_col, 0.42)
					deco_node.rotation_degrees.y = float(ci_d) * 45.0
				elif yard_deco == "sky_tower":
					deco_node = _build_sky_tower_3d(frame_col, trim_col, 0.42)
				elif yard_deco == "tesla_coil":
					deco_node = _build_tesla_coil_3d(trim_col, star_col, 0.42)
				elif yard_deco == "royal_pillar":
					deco_node = _build_royal_pillar_3d(tile_col, crown_col, 0.44)
				elif yard_deco == "neon_pylon":
					deco_node = _build_neon_pylon_3d(frame_col.lightened(0.12), trim_col.lerp(tc, 0.45), 0.44)
				elif yard_deco == "coral_reef":
					deco_node = _build_coral_clump_3d(tc.lerp(Color(1.0, 0.52, 0.68), 0.38), trim_col, 0.72)
					deco_node.rotation_degrees.y = float(ci_d) * 52.0
				elif yard_deco == "ice_crystal":
					deco_node = _build_ice_cluster_3d(trim_col.lerp(tc, 0.28), star_col, 0.72)
					deco_node.rotation_degrees.y = float(ci_d) * 40.0
				elif yard_deco == "wizard_tower":
					deco_node = _build_wizard_tower_3d(tile_alt.lerp(tc, 0.22), tc.darkened(0.10), trim_col, crown_col, 0.55)
					deco_node.rotation_degrees.y = float(ci_d) * 90.0
				elif yard_deco == "fairy_lantern":
					deco_node = _build_fairy_lantern_3d(frame_col.lightened(0.10), trim_col, tc.lerp(Color(0.30, 0.78, 0.38), 0.55), 0.58)
					deco_node.rotation_degrees.y = float(ci_d) * 70.0
				elif yard_deco == "lava_spire":
					deco_node = _build_lava_spire_3d(frame_col.lightened(0.10), trim_col, 0.58)
					deco_node.rotation_degrees.y = float(ci_d) * 60.0
				elif yard_deco == "jukung_boat":
					deco_node = _build_jukung_boat_3d(frame_col.lightened(0.14), tc, crown_col, 0.68)
					deco_node.rotation_degrees.y = float(ci_d) * 90.0 + 35.0
				elif yard_deco == "sakura_tree":
					deco_node = _build_sakura_tree_3d(Color(1.0, 0.68, 0.80).lerp(tc, 0.14), 0.66)
					deco_node.rotation_degrees.y = float(ci_d) * 75.0
				elif yard_deco == "karst_island":
					deco_node = _build_karst_island_3d(Color(0.20, 0.68, 0.38).lerp(tc, 0.16), 0.72)
					deco_node.rotation_degrees.y = float(ci_d) * 50.0
				elif yard_deco == "glow_mushroom":
					deco_node = _build_glow_mushroom_3d(tc.lerp(Color(0.86, 0.32, 0.96), 0.45), trim_col, 0.76)
					deco_node.rotation_degrees.y = float(ci_d) * 65.0
				if deco_node != null:
					deco_node.position = Vector3(y_pos.x + dc_off.x * 0.95, yard_h, y_pos.z + dc_off.y * 0.95)
					root.add_child(deco_node)

	# 6. Panggung Tengah Bertingkat + Ornamen Tengah (Blackhole / Stupa / Rumah Adat / Lollipop / Mahkota)
	var center_h: float = tile_h + maxf(0.30, home_step_rise * 5.0 + 0.14)
	var cmi := MeshInstance3D.new()
	var cbm := BoxMesh.new()
	cbm.size = Vector3(TILE_STEP * 2.95, center_h, TILE_STEP * 2.95)
	cmi.mesh = cbm
	cmi.position = Vector3(0.0, center_h * 0.5, 0.0)
	cmi.material_override = _create_tile_mat(tile_style, center_col, trim_col, 0.42 if tile_style == "stone" or tile_style == "wood" else 0.28, 0.14 if tile_style == "stone" or tile_style == "wood" else 0.44, 0.14)
	root.add_child(cmi)

	# Undakan batu/teras tambahan jika jalur pulang menanjak tinggi (seperti Candi)
	if home_step_rise >= 0.12:
		var step_base := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(TILE_STEP * 3.35, center_h * 0.56, TILE_STEP * 3.35)
		step_base.mesh = sbm
		step_base.position = Vector3(0.0, center_h * 0.28, 0.0)
		step_base.material_override = _create_tile_mat(tile_style, center_col.darkened(0.18), trim_col, 0.52, 0.12, 0.06)
		root.add_child(step_base)

	var crown_node: Node3D = null
	var blackhole_info: Dictionary = {}

	if center_style == "stupa":
		var stupa_big := _build_stupa_3d(center_col.lightened(0.24), crown_col, 1.08)
		stupa_big.name = "CenterStupa"
		stupa_big.position = Vector3(0.0, center_h, 0.0)
		root.add_child(stupa_big)
	elif center_style == "rumah_adat":
		var rumah_big := _build_rumah_adat_3d(center_col.lightened(0.16), frame_col.lightened(0.08), crown_col, 1.08)
		rumah_big.name = "CenterRumahAdat"
		rumah_big.position = Vector3(0.0, center_h, 0.0)
		root.add_child(rumah_big)
	elif center_style == "saung":
		var saung := _build_saung_3d(Color(0.86, 0.70, 0.34), Color(0.62, 0.43, 0.18), 1.08)
		saung.name = "CenterSaung"
		saung.position = Vector3(0.0, center_h, 0.0)
		root.add_child(saung)
	elif center_style == "lollipop":
		crown_node = _build_lollipop_3d(trim_col, crown_col, 1.12)
		crown_node.name = "CenterLollipop"
		crown_node.position = Vector3(0.0, center_h + 0.06, 0.0)
		root.add_child(crown_node)
	elif center_style == "monas":
		var monas_big := _build_monas_3d(center_col.lightened(0.08), crown_col, 1.05)
		monas_big.name = "CenterMonas"
		monas_big.position = Vector3(0.0, center_h, 0.0)
		root.add_child(monas_big)
	elif center_style == "sky_tower":
		crown_node = _build_sky_tower_3d(center_col, trim_col, 1.10)
		crown_node.name = "CenterSkyTower"
		crown_node.position = Vector3(0.0, center_h + 0.04, 0.0)
		root.add_child(crown_node)
	elif center_style == "tesla_coil":
		crown_node = _build_tesla_coil_3d(trim_col, star_col, 1.12)
		crown_node.name = "CenterTeslaCoil"
		crown_node.position = Vector3(0.0, center_h + 0.04, 0.0)
		root.add_child(crown_node)
	elif center_style == "pearl_shell":
		var shell_base := _build_pearl_shell_base_3d(tile_col, trim_col, 1.06)
		shell_base.position = Vector3(0.0, center_h, 0.0)
		root.add_child(shell_base)
		crown_node = _build_pearl_orb_3d(crown_col, trim_col, 1.05)
		crown_node.position = Vector3(0.0, center_h + 0.86, 0.10)
		root.add_child(crown_node)
	elif center_style == "ice_crystal":
		var ice_base := _build_ice_obelisk_base_3d(center_col.lightened(0.24), trim_col, 1.06)
		ice_base.position = Vector3(0.0, center_h, 0.0)
		root.add_child(ice_base)
		crown_node = _build_ice_obelisk_crown_3d(crown_col, star_col, 1.10)
		crown_node.position = Vector3(0.0, center_h + 1.02, 0.0)
		root.add_child(crown_node)
	elif center_style == "magic_crystal":
		var mc_base := _build_magic_crystal_base_3d(center_col.lightened(0.20), trim_col, crown_col, 1.04)
		mc_base.position = Vector3(0.0, center_h, 0.0)
		root.add_child(mc_base)
		crown_node = _build_magic_crystal_crown_3d(crown_col, trim_col, 1.0)
		crown_node.name = "CenterMagicCrystal"
		crown_node.position = Vector3(0.0, center_h + 0.92, 0.0)
		root.add_child(crown_node)
	elif center_style == "dragon_coil":
		var dr_base := _build_dragon_stump_3d(center_col.lightened(0.10), trim_col.darkened(0.32), trim_col, 1.04)
		dr_base.position = Vector3(0.0, center_h, 0.0)
		root.add_child(dr_base)
		crown_node = _build_dragon_coil_3d(trim_col.darkened(0.30), trim_col, crown_col, 1.0)
		crown_node.name = "CenterDragonCoil"
		crown_node.position = Vector3(0.0, center_h + 0.70, 0.0)
		root.add_child(crown_node)
	elif center_style == "volcano":
		var volc := _build_volcano_3d(center_col.lightened(0.14), trim_col, 1.08)
		volc.name = "CenterVolcano"
		volc.position = Vector3(0.0, center_h, 0.0)
		root.add_child(volc)
	elif center_style == "lantern_pavilion":
		var pav := _build_lantern_pavilion_3d(center_col.lightened(0.16), crown_col, Color(0.96, 0.26, 0.18), 1.08)
		pav.name = "CenterLanternPavilion"
		pav.position = Vector3(0.0, center_h, 0.0)
		root.add_child(pav)
	elif center_style == "pagoda":
		var pag := _build_pagoda_3d(Color(0.86, 0.18, 0.16), crown_col, 1.06)
		pag.name = "CenterPagoda"
		pag.position = Vector3(0.0, center_h, 0.0)
		root.add_child(pag)
	elif center_style == "karst_tower":
		var kt := _build_karst_tower_3d(Color(0.20, 0.68, 0.38), crown_col, 1.08)
		kt.name = "CenterKarstTower"
		kt.position = Vector3(0.0, center_h, 0.0)
		root.add_child(kt)
	elif center_style == "giant_mushroom":
		var gm := _build_giant_mushroom_3d(Color(0.78, 0.26, 0.94), trim_col, 1.08)
		gm.name = "CenterGiantMushroom"
		gm.position = Vector3(0.0, center_h, 0.0)
		root.add_child(gm)
	elif center_style == "blackhole":
		var bh_root := Node3D.new()
		bh_root.name = "CenterBlackhole"
		bh_root.position = Vector3(0.0, center_h + 0.08, 0.0)
		root.add_child(bh_root)

		# Inti lubang hitam pekat
		var core := MeshInstance3D.new()
		var core_m := SphereMesh.new()
		core_m.radius = 0.54
		core_m.height = 0.34
		core.mesh = core_m
		var core_mat := StandardMaterial3D.new()
		core_mat.albedo_color = Color(0.01, 0.01, 0.04)
		core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		core.material_override = core_mat
		bh_root.add_child(core)

		# Cincin akresi dalam (berputar searah jarum jam)
		var ring_in := MeshInstance3D.new()
		var rim_in := TorusMesh.new()
		rim_in.inner_radius = 0.58
		rim_in.outer_radius = 0.84
		ring_in.mesh = rim_in
		ring_in.scale = Vector3(1.0, 0.28, 1.0)
		ring_in.material_override = _mat(trim_col, 0.15, 0.2, 2.2)
		bh_root.add_child(ring_in)

		# Cincin energi luar miring (berputar berlawanan arah)
		var ring_out := MeshInstance3D.new()
		var rim_out := TorusMesh.new()
		rim_out.inner_radius = 0.92
		rim_out.outer_radius = 1.08
		ring_out.mesh = rim_out
		ring_out.scale = Vector3(1.0, 0.32, 1.0)
		ring_out.rotation_degrees = Vector3(14.0, 0.0, -10.0)
		ring_out.material_override = _mat(crown_col, 0.15, 0.3, 1.9)
		bh_root.add_child(ring_out)

		# 6 partikel energi mengorbit portal
		var motes_holder := Node3D.new()
		bh_root.add_child(motes_holder)
		var mote_mat := _mat(trim_col.lightened(0.35), 0.1, 0.1, 2.4)
		for mi in range(6):
			var ang: float = TAU * float(mi) / 6.0
			var mote := MeshInstance3D.new()
			var mm := SphereMesh.new()
			mm.radius = 0.08
			mm.height = 0.16
			mote.mesh = mm
			mote.position = Vector3(cos(ang) * 0.98, 0.14 + float(mi % 2) * 0.16, sin(ang) * 0.98)
			mote.material_override = mote_mat
			motes_holder.add_child(mote)

		blackhole_info = {
			"root": bh_root,
			"ring_in": ring_in,
			"ring_out": ring_out,
			"motes": motes_holder,
		}
	else:
		crown_node = Node3D.new()
		crown_node.name = "CenterCrown"
		crown_node.position = Vector3(0.0, center_h + 0.38, 0.0)
		root.add_child(crown_node)

		var crown_mat := _mat(crown_col, 0.18, 0.85, 0.55)
		var cr_base := MeshInstance3D.new()
		var cr_bm := CylinderMesh.new()
		cr_bm.top_radius = 0.65
		cr_bm.bottom_radius = 0.52
		cr_bm.height = 0.42
		cr_bm.radial_segments = 8
		cr_base.mesh = cr_bm
		cr_base.material_override = crown_mat
		crown_node.add_child(cr_base)

		for ci in range(5):
			var ang: float = TAU * float(ci) / 5.0
			var sp := MeshInstance3D.new()
			var spm := CylinderMesh.new()
			spm.top_radius = 0.03
			spm.bottom_radius = 0.14
			spm.height = 0.42
			spm.radial_segments = 6
			sp.mesh = spm
			sp.position = Vector3(cos(ang) * 0.48, 0.32, sin(ang) * 0.48)
			sp.material_override = crown_mat
			crown_node.add_child(sp)

	var center_life := CenterLifeController.new()
	center_life.name = "CenterLife"
	center_life.setup(center_style, root, crown_node, center_h, trim_col, crown_col, star_col)
	root.add_child(center_life)

	# 7. Area "Ngopi Santai" (Chill Cafe Lounge) di Sisi Luar 4 Markas untuk Pion Finish
	var steam_puffs: Array = []
	if lounge_enabled:
		var deck_col: Color = frame_col.darkened(0.14)
		var deck_mat := _mat(deck_col, 0.32, 0.50)
		var lounge_defs: Array = [
			{"ti": 0, "cx": -9.95, "cz": -4.725, "tx": -9.25, "t_zs": [-6.08, -3.38]},
			{"ti": 1, "cx": 9.95, "cz": -4.725, "tx": 9.25, "t_zs": [-6.08, -3.38]},
			{"ti": 2, "cx": 9.95, "cz": 4.725, "tx": 9.25, "t_zs": [3.38, 6.08]},
			{"ti": 3, "cx": -9.95, "cz": 4.725, "tx": -9.25, "t_zs": [3.38, 6.08]},
		]
		for ld in lounge_defs:
			var lti: int = int(ld["ti"])
			var ltc: Color = team_cols[lti] as Color
			var lcx: float = float(ld["cx"])
			var lcz: float = float(ld["cz"])

			# Balkon teras kafe menempel rapi di rangka papan
			var deck := MeshInstance3D.new()
			var dbm := BoxMesh.new()
			dbm.size = Vector3(2.85, 0.42, 6.20)
			deck.mesh = dbm
			deck.position = Vector3(lcx, -0.21, lcz)
			deck.material_override = deck_mat
			root.add_child(deck)

			var ltrim := MeshInstance3D.new()
			var ltbm := BoxMesh.new()
			ltbm.size = Vector3(2.92, 0.08, 6.26)
			ltrim.mesh = ltbm
			ltrim.position = Vector3(lcx, -0.02, lcz)
			ltrim.material_override = _mat(ltc.darkened(0.24), 0.66, 0.08, 0.0)
			root.add_child(ltrim)

			# 4 kursi santai menghadap papan
			var seat_yaw: float = lounge_seat_yaw(lti)
			for pi in range(4):
				var spos: Vector3 = lounge_seat_pos(lti, pi, tile_h)
				var chair := _build_lounge_chair(ltc)
				chair.position = Vector3(spos.x, 0.0, spos.z)
				chair.rotation.y = seat_yaw
				root.add_child(chair)

			# 2 meja kafe bundar + cangkir kopi + uap hangat
			for tz in (ld["t_zs"] as Array):
				var tbl := _build_cafe_table(steam_puffs, ltc.lightened(0.55))
				tbl.position = Vector3(float(ld["tx"]), 0.0, float(tz))
				root.add_child(tbl)

	if yard_deco == "padi":
		_build_sawah_terraces(root)
	elif yard_deco == "coral_reef":
		_build_reef_terraces(root)
		var amb_reef := BoardAmbientLifeController.new("coral_reef")
		amb_reef.name = "BoardAmbientLife"
		root.add_child(amb_reef)
	elif yard_deco == "ice_crystal":
		_build_glacier_terraces(root)
		var amb_ice := BoardAmbientLifeController.new("ice_crystal")
		amb_ice.name = "BoardAmbientLife"
		root.add_child(amb_ice)
	elif yard_deco == "dunes":
		_build_desert_dunes(root)
		var amb_dunes := BoardAmbientLifeController.new("dunes")
		amb_dunes.name = "BoardAmbientLife"
		root.add_child(amb_dunes)
	elif yard_deco == "wizard_tower":
		var k_life := KastilLifeController.new()
		k_life.name = "KastilLife"
		root.add_child(k_life)
	elif yard_deco == "fairy_lantern":
		var h_life := HutanNagaLifeController.new()
		h_life.name = "HutanNagaLife"
		root.add_child(h_life)
	else:
		var amb_theme: String = yard_deco if yard_deco != "" else center_style
		if amb_theme == "":
			amb_theme = "default"
		var amb_life := BoardAmbientLifeController.new(amb_theme)
		amb_life.name = "BoardAmbientLife"
		root.add_child(amb_life)

	# 8. Props 3D Modular dari JSON (hanya dasar island & ring agar bersih saat orbit 360°)
	var props_arr: Array = board_def.get("props", []) as Array
	for p_var in props_arr:
		if not (p_var is Dictionary):
			continue
		var pd: Dictionary = p_var as Dictionary
		_spawn_prop(root, pd)

	if center_style == "sky_tower" or String(board_def.get("id", "")).to_lower() == "istana_langit":
		var sky_life := SkyPalaceLifeController.new()
		sky_life.name = "SkyPalaceLife"
		root.add_child(sky_life)

	return {
		"root": root,
		"environment": env,
		"crown": crown_node,
		"blackhole": blackhole_info,
		"yard_flags": yard_flags,
		"yard_neons": yard_neons,
		"cam_fill_light": cam_fill,
		"track_tiles": track_tiles,
		"home_tiles": home_tiles,
		"steam_puffs": steam_puffs,
		"tile_height": tile_h,
		"yard_elevation": yard_elev,
		"home_step_rise": home_step_rise,
		"elevation_style": elev_style,
		"elevation_amp": elev_amp,
		"center_style": center_style,
		"lounge_enabled": lounge_enabled,
		"team_colors": team_cols,
		"safe_stars": safe_stars,
	}

static func _vec3(raw: Variant, fallback: Vector3) -> Vector3:
	if raw is Array:
		var a: Array = raw as Array
		if a.size() >= 3:
			return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback

static func _spawn_prop(root: Node3D, pd: Dictionary) -> void:
	var ptype: String = String(pd.get("type", "tower")).strip_edges().to_lower()
	# Hapus tiang/banner/kristal di luar arena agar tetap bersih saat kamera diputar 360°
	if not ["island", "ring", "block", "cylinder", "cone", "sphere"].has(ptype):
		return
	var pos: Vector3 = _vec3(pd.get("pos", []), Vector3.ZERO)
	var scl: Vector3 = _vec3(pd.get("scale", []), Vector3.ONE)
	var rot_y: float = float(pd.get("rot_y", 0.0))
	var col: Color = _col(pd.get("color", "#2a437a"), Color(0.16, 0.26, 0.48))
	var acc: Color = _col(pd.get("accent", "#28dcff"), Color(0.16, 0.86, 1.0))

	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	root.add_child(holder)

	if ptype == "island":
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = scl.x * 0.62
		cm.bottom_radius = scl.x * 0.36
		cm.height = scl.y
		cm.radial_segments = 8
		mi.mesh = cm
		mi.material_override = _mat(col, 0.55, 0.25)
		holder.add_child(mi)
	elif ptype == "ring":
		var mi := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = scl.x * 0.96
		tm.outer_radius = scl.x
		mi.mesh = tm
		mi.material_override = _mat(acc, 0.30, 0.35, 0.22)
		holder.add_child(mi)
	elif ptype == "block":
		var mi := MeshInstance3D.new()
		var bkm := BoxMesh.new()
		bkm.size = scl
		mi.mesh = bkm
		mi.material_override = _mat(col, 0.45, 0.25)
		holder.add_child(mi)
	elif ptype == "cylinder" or ptype == "cone":
		var mi := MeshInstance3D.new()
		var cym := CylinderMesh.new()
		cym.top_radius = 0.02 if ptype == "cone" else scl.x * 0.5
		cym.bottom_radius = scl.x * 0.5
		cym.height = scl.y
		cym.radial_segments = 28
		mi.mesh = cym
		mi.material_override = _mat(col, 0.45, 0.25)
		holder.add_child(mi)
	elif ptype == "sphere":
		var mi := MeshInstance3D.new()
		var spm := SphereMesh.new()
		spm.radius = 0.5
		spm.height = 1.0
		mi.mesh = spm
		mi.scale = scl
		mi.material_override = _mat(col, 0.35, 0.3)
		holder.add_child(mi)
	elif ptype == "crystal":
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = scl.x * 0.55
		cm.height = scl.y
		cm.radial_segments = 6
		mi.mesh = cm
		mi.material_override = _mat(col, 0.15, 0.3, 1.35)
		holder.add_child(mi)
	elif ptype == "banner":
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = scl
		mi.mesh = bm
		mi.material_override = _mat(col, 0.35, 0.15, 0.35)
		holder.add_child(mi)
		var bar := MeshInstance3D.new()
		var bbm := BoxMesh.new()
		bbm.size = Vector3(scl.x * 0.65, scl.y * 0.38, scl.z + 0.08)
		bar.mesh = bbm
		bar.material_override = _mat(acc, 0.3, 0.2)
		holder.add_child(bar)
	else:
		# Default: tower futuristik
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = scl
		mi.mesh = bm
		mi.position = Vector3(0.0, scl.y * 0.5, 0.0)
		mi.material_override = _mat(col, 0.42, 0.35)
		holder.add_child(mi)
		var cap := MeshInstance3D.new()
		var cbm := BoxMesh.new()
		cbm.size = Vector3(scl.x * 1.08, 0.35, scl.z * 1.08)
		cap.mesh = cbm
		cap.position = Vector3(0.0, scl.y + 0.18, 0.0)
		cap.material_override = _mat(acc, 0.2, 0.4, 1.1)
		holder.add_child(cap)

# ---------------------------------------------------------------- BUILDER PION BUDDY 3D (res://assets/models/buddy.glb)
static func _apply_buddy_team_mats(node: Node, tcol: Color, pcol: Color, gcol: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var m := mi.mesh.surface_get_material(s)
				if m == null:
					continue
				var mname: String = m.resource_name
				if mname.contains("TeamColor"):
					var d1 := StandardMaterial3D.new()
					d1.albedo_color = tcol
					d1.roughness = 0.22
					d1.metallic = 0.04
					d1.emission_enabled = true
					d1.emission = tcol
					d1.emission_energy_multiplier = 0.26
					d1.rim_enabled = true
					d1.rim = 0.45
					d1.rim_tint = 0.25
					mi.set_surface_override_material(s, d1)
				elif mname.contains("Plate"):
					var d2 := StandardMaterial3D.new()
					d2.albedo_color = pcol
					d2.roughness = 0.26
					d2.metallic = 0.06
					d2.emission_enabled = true
					d2.emission = pcol
					d2.emission_energy_multiplier = 0.16
					mi.set_surface_override_material(s, d2)
				elif mname.contains("Copper"):
					# Turunkan metallic tembaga di GL Compatibility agar wajah/kepala Buddy cerah & tidak gelap/coklat kusam
					var is_dark_c: bool = mname.contains("Dark")
					var c_col: Color = Color(0.76, 0.46, 0.24) if is_dark_c else Color(0.98, 0.66, 0.36)
					var dc := StandardMaterial3D.new()
					dc.albedo_color = c_col
					dc.roughness = 0.26
					dc.metallic = 0.12
					dc.emission_enabled = true
					dc.emission = c_col
					dc.emission_energy_multiplier = 0.12
					dc.rim_enabled = true
					dc.rim = 0.38
					dc.rim_tint = 0.20
					mi.set_surface_override_material(s, dc)
				elif mname.contains("Glow"):
					var d3 := StandardMaterial3D.new()
					d3.albedo_color = gcol
					d3.emission_enabled = true
					d3.emission = gcol
					d3.emission_energy_multiplier = 1.45
					mi.set_surface_override_material(s, d3)
	for ch in node.get_children():
		_apply_buddy_team_mats(ch, tcol, pcol, gcol)

static func create_pawn_mesh(team_col: Color, cosmetics_loadout: Dictionary = {}, pawn_number: int = 1, pawn_id: String = "") -> Dictionary:
	var root := Node3D.new()

	# Cincin sorotan (menyala saat Buddy bisa dipilih!)
	var ring := MeshInstance3D.new()
	var rtm := TorusMesh.new()
	rtm.inner_radius = 0.42
	rtm.outer_radius = 0.54
	ring.mesh = rtm
	ring.position = Vector3(0.0, 0.05, 0.0)
	ring.material_override = _mat(Color(1.0, 0.90, 0.22), 0.15, 0.2, 2.2)
	ring.visible = false
	root.add_child(ring)

	var idle_piv_ref: PawnIdlePivot = null
	var use_custom: bool = (pawn_id != "" and pawn_id != PawnCatalog.DEFAULT_PAWN_ID)
	var spawned_custom: bool = false
	if use_custom:
		var custom_res: Dictionary = PawnCatalog.instantiate_pawn(pawn_id, team_col)
		var cnode: Node3D = custom_res.get("node", null) as Node3D
		if cnode != null and not bool(custom_res.get("is_buddy", false)):
			var idle_piv := PawnIdlePivot.new()
			idle_piv.ring_ref = ring
			idle_piv_ref = idle_piv
			idle_piv.add_child(cnode)
			root.add_child(idle_piv)
			# Cincin identitas warna tim di dasar pion agar warna tim selalu jelas terbaca
			var team_base := MeshInstance3D.new()
			var tbm := TorusMesh.new()
			tbm.inner_radius = 0.34
			tbm.outer_radius = 0.42
			team_base.mesh = tbm
			team_base.position = Vector3(0.0, 0.03, 0.0)
			team_base.material_override = _mat(team_col.lightened(0.18), 0.25, 0.25, 0.85)
			root.add_child(team_base)
			spawned_custom = true

	# Model 3D Buddy resmi (res://assets/models/buddy.glb) sebagai default atau fallback
	if not spawned_custom and BuddyModel != null:
		var buddy_inst: Node3D = BuddyModel.instantiate() as Node3D
		buddy_inst.scale = Vector3(0.50, 0.50, 0.50)
		buddy_inst.rotation.y = PI
		# Angkat warna pion ber-luminance rendah (terutama biru) jadi Royal/Sky Blue cerah, bukan biru dongker gelap
		var pawn_tcol: Color = team_col.lightened(0.28) if team_col.get_luminance() < 0.30 else team_col.lightened(0.10)
		var pawn_pcol: Color = pawn_tcol.darkened(0.06)
		var pawn_gcol: Color = pawn_tcol.lightened(0.45)
		_apply_buddy_team_mats(buddy_inst, pawn_tcol, pawn_pcol, pawn_gcol)
		if not cosmetics_loadout.is_empty():
			# Warna kulit (finish) SAMA untuk semua pion & semua tim; hanya topi kosmetik yang tetap dipakai
			var head_n: Node3D = buddy_inst.find_child("Head", true, false) as Node3D
			var ld_pawn: Dictionary = BuddyCosmetics.sanitize_loadout(cosmetics_loadout)
			if head_n != null:
				BuddyCosmetics.apply_hat(head_n, String(ld_pawn["hat"]))
		var b_idle := PawnIdlePivot.new()
		b_idle.ring_ref = ring
		idle_piv_ref = b_idle
		b_idle.add_child(buddy_inst)
		root.add_child(b_idle)

	# Collider klik/tap 3D
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shp := CylinderShape3D.new()
	shp.radius = 0.50
	shp.height = 1.35
	cs.shape = shp
	cs.position = Vector3(0.0, 0.68, 0.0)
	sb.add_child(cs)
	root.add_child(sb)

	# Callout nomor unit melayang di atas kepala Buddy (muncul saat fase pilih pion)
	var callout := Node3D.new()
	callout.name = "PawnCallout"
	callout.position = Vector3(0.0, 1.88, 0.0)
	callout.visible = false
	root.add_child(callout)

	# Panah kerucut penunjuk ke kepala Buddy
	var arrow := MeshInstance3D.new()
	var acm := CylinderMesh.new()
	acm.top_radius = 0.16
	acm.bottom_radius = 0.01
	acm.height = 0.24
	acm.radial_segments = 8
	arrow.mesh = acm
	arrow.position = Vector3(0.0, -0.26, 0.0)
	arrow.material_override = _mat(Color(1.0, 0.86, 0.18), 0.15, 0.2, 1.8)
	callout.add_child(arrow)

	# Angka callout billboard 1 / 2 / 3 / 4 selalu menghadap kamera & tembus pandang
	var lbl := Label3D.new()
	lbl.name = "CalloutLabel"
	lbl.text = str(pawn_number)
	lbl.font_size = 112
	lbl.outline_size = 24
	lbl.pixel_size = 0.0068
	lbl.modulate = Color(1.0, 0.96, 0.55)
	lbl.outline_modulate = Color(0.04, 0.08, 0.20, 1.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.render_priority = 24
	lbl.position = Vector3(0.0, 0.14, 0.0)
	callout.add_child(lbl)

	return {"root": root, "ring": ring, "callout": callout, "callout_lbl": lbl, "callout_arrow": arrow, "body": sb, "idle": idle_piv_ref}

# ---------------------------------------------------------------- MESH DADU 3D SUDUT MEMBULAT HALUS + UV ATLAS 3x2
static func _build_rounded_dice_mesh(box_size: float = 1.5, radius: float = 0.24) -> ArrayMesh:
	var half: float = box_size * 0.5
	var r: float = clampf(radius, 0.04, half * 0.45)
	var c: float = half - r

	# Koordinat grid 1D rapat di area bevel agar pinggiran & sudut mulus
	var coords: Array = [
		-half,
		-c - r * 0.86,
		-c - r * 0.62,
		-c - r * 0.32,
		-c,
		0.0,
		c,
		c + r * 0.32,
		c + r * 0.62,
		c + r * 0.86,
		half,
	]
	var n: int = coords.size()

	# 6 sisi kubus dengan [nilai_dadu, normal, u_axis, v_axis] (u_axis x v_axis = normal)
	# +Y=1, -Y=6, +Z=2, -Z=5, +X=3, -X=4 (sinkron dengan dice_rotation_for_value)
	var face_defs: Array = [
		[1, Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)],
		[6, Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[2, Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[5, Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
		[3, Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)],
		[4, Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
	]

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var uv_pad: float = 0.006

	for fd in face_defs:
		var face_val: int = int(fd[0])
		var fn: Vector3 = fd[1]
		var u_ax: Vector3 = fd[2]
		var v_ax: Vector3 = fd[3]

		# Petakan sisi 1..6 ke sel atlas 3 kolom x 2 baris (baris 0: 1,2,3 | baris 1: 4,5,6)
		var cell_idx: int = clampi(face_val - 1, 0, 5)
		var col_i: int = cell_idx % 3
		var row_i: int = int(cell_idx / 3)

		var pts: Array = []
		var norms: Array = []
		var uvs: Array = []
		pts.resize(n * n)
		norms.resize(n * n)
		uvs.resize(n * n)

		for iy in range(n):
			var v_val: float = float(coords[iy])
			var lv: float = clampf(1.0 - (v_val + half) / box_size, uv_pad, 1.0 - uv_pad)
			var av: float = (float(row_i) + lv) / 2.0
			for ix in range(n):
				var u_val: float = float(coords[ix])
				var lu: float = clampf((u_val + half) / box_size, uv_pad, 1.0 - uv_pad)
				var au: float = (float(col_i) + lu) / 3.0

				var raw_p: Vector3 = fn * half + u_ax * u_val + v_ax * v_val
				var clamped: Vector3 = Vector3(
					clampf(raw_p.x, -c, c),
					clampf(raw_p.y, -c, c),
					clampf(raw_p.z, -c, c)
				)
				var delta: Vector3 = raw_p - clamped
				var vn: Vector3 = delta.normalized() if delta.length_squared() > 0.000001 else fn
				var vp: Vector3 = clamped + vn * r
				var idx: int = iy * n + ix
				pts[idx] = vp
				norms[idx] = vn
				uvs[idx] = Vector2(au, av)

		for iy in range(n - 1):
			for ix in range(n - 1):
				var i00: int = iy * n + ix
				var i10: int = iy * n + (ix + 1)
				var i11: int = (iy + 1) * n + (ix + 1)
				var i01: int = (iy + 1) * n + ix
				for tri_i in [i00, i01, i11, i00, i11, i10]:
					st.set_normal(norms[tri_i] as Vector3)
					st.set_uv(uvs[tri_i] as Vector2)
					st.add_vertex(pts[tri_i] as Vector3)

	return st.commit()

# ---------------------------------------------------------------- GENERATOR TEXTURE ATLAS DADU 3x2 (SERAGAM & SIAP DLC)
static func _blend_px(dst: Color, src: Color, a: float) -> Color:
	var k: float = clampf(a, 0.0, 1.0)
	return Color(
		lerpf(dst.r, src.r, k),
		lerpf(dst.g, src.g, k),
		lerpf(dst.b, src.b, k),
		1.0
	)

static func _paint_uniform_pip(img: Image, cx: float, cy: float, radius: float, pip_c: Color, rim_c: Color) -> void:
	var r_outer: float = radius + 2.2
	var x0: int = maxi(0, int(floor(cx - r_outer - 1.0)))
	var x1: int = mini(img.get_width() - 1, int(ceil(cx + r_outer + 1.0)))
	var y0: int = maxi(0, int(floor(cy - r_outer - 1.0)))
	var y1: int = mini(img.get_height() - 1, int(ceil(cy + r_outer + 1.0)))
	var pip_dark: Color = pip_c.darkened(0.26)
	var pip_hi: Color = pip_c.lightened(0.24)

	for py in range(y0, y1 + 1):
		var dy: float = float(py) - cy
		for px in range(x0, x1 + 1):
			var dx: float = float(px) - cx
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist > r_outer:
				continue
			var bg: Color = img.get_pixel(px, py)
			if dist <= radius + 0.8:
				# Efek lekukan pip halus (gelap di atas-kiri, kilau lembut di bawah-kanan)
				var grad_t: float = clampf(0.5 + (dx + dy) / (radius * 2.8), 0.0, 1.0)
				var fill_c: Color = pip_dark.lerp(pip_hi, grad_t)
				var edge_a: float = clampf((radius + 0.8 - dist) / 1.5, 0.0, 1.0)
				img.set_pixel(px, py, _blend_px(bg, fill_c, edge_a))
			else:
				# Cincin bevel cekung tipis di sekeliling pip
				var rim_a: float = clampf((r_outer - dist) / 1.6, 0.0, 1.0) * 0.32
				img.set_pixel(px, py, _blend_px(bg, rim_c, rim_a))

static func _generate_dice_atlas_texture(dice_def: Dictionary, base_c: Color, pip_c: Color, show_pips: bool, src_tex: Texture2D) -> Texture2D:
	# 1. Jika DLC sudah berupa atlas 3x2 (rasio ~1.5:1 atau flag atlas=true), pakai langsung tanpa ditimpa!
	if src_tex != null:
		var tsz: Vector2 = src_tex.get_size()
		var is_atlas: bool = bool(dice_def.get("atlas", false)) or (tsz.y > 1.0 and (tsz.x / tsz.y) >= 1.32)
		if is_atlas:
			return src_tex

	# 2. Buat atlas 3x2 seragam (384x256 -> 128x128 per sisi) dengan pip tergambar tajam
	var cell: int = 128
	var atlas_w: int = cell * 3
	var atlas_h: int = cell * 2
	var img := Image.create(atlas_w, atlas_h, false, Image.FORMAT_RGBA8)

	if src_tex != null:
		var src_img: Image = src_tex.get_image()
		if src_img != null:
			var tile_img: Image = src_img.duplicate() as Image
			if tile_img.is_compressed():
				tile_img.decompress()
			tile_img.convert(Image.FORMAT_RGBA8)
			tile_img.resize(cell, cell, Image.INTERPOLATE_BILINEAR)
			var src_rect := Rect2i(0, 0, cell, cell)
			for r_i in range(2):
				for c_i in range(3):
					img.blit_rect(tile_img, src_rect, Vector2i(c_i * cell, r_i * cell))
		else:
			img.fill(base_c)
	else:
		img.fill(base_c)
		# Bingkai bevel tipis di pinggir tiap sel agar permukaan dadu terasa halus & premium
		var shade_c: Color = base_c.darkened(0.08)
		for r_i in range(2):
			for c_i in range(3):
				var ox: int = c_i * cell
				var oy: int = r_i * cell
				for b in range(6):
					var k: float = (1.0 - float(b) / 6.0) * 0.45
					var bc: Color = _blend_px(base_c, shade_c, k)
					for x in range(ox + b, ox + cell - b):
						img.set_pixel(x, oy + b, bc)
						img.set_pixel(x, oy + cell - 1 - b, bc)
					for y in range(oy + b, oy + cell - b):
						img.set_pixel(ox + b, y, bc)
						img.set_pixel(ox + cell - 1 - b, y, bc)

	if show_pips:
		# Semua pip memakai ukuran & jarak identik 100% seragam di seluruh 6 sisi
		var pip_r: float = 11.2
		var d: float = 27.5
		var mid: float = float(cell) * 0.5
		var rim_c: Color = Color(1.0, 1.0, 1.0) if base_c.get_luminance() < 0.45 else base_c.darkened(0.32)
		var layouts: Dictionary = {
			1: [Vector2(0, 0)],
			2: [Vector2(-d, -d), Vector2(d, d)],
			3: [Vector2(-d, -d), Vector2(0, 0), Vector2(d, d)],
			4: [Vector2(-d, -d), Vector2(d, -d), Vector2(-d, d), Vector2(d, d)],
			5: [Vector2(-d, -d), Vector2(d, -d), Vector2(0, 0), Vector2(-d, d), Vector2(d, d)],
			6: [Vector2(-d, -d), Vector2(d, -d), Vector2(-d, 0), Vector2(d, 0), Vector2(-d, d), Vector2(d, d)],
		}
		for val in range(1, 7):
			var c_idx: int = val - 1
			var ox: float = float(c_idx % 3) * float(cell) + mid
			var oy: float = float(int(c_idx / 3)) * float(cell) + mid
			for p2 in (layouts[val] as Array):
				var v2: Vector2 = p2 as Vector2
				_paint_uniform_pip(img, ox + v2.x, oy + v2.y, pip_r, pip_c, rim_c)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _generate_dice_emission_texture(base_c: Color, pip_c: Color, show_pips: bool, emit_e: float, pip_emit: float, max_e: float) -> Texture2D:
	var cell: int = 128
	var img := Image.create(cell * 3, cell * 2, false, Image.FORMAT_RGBA8)
	var body_ratio: float = clampf(emit_e / max_e, 0.0, 1.0)
	var body_col := Color(base_c.r * body_ratio, base_c.g * body_ratio, base_c.b * body_ratio, 1.0)
	img.fill(body_col)

	if show_pips and pip_emit > 0.0:
		var pip_ratio: float = clampf(pip_emit / max_e, 0.0, 1.0)
		var glow_pip := Color(pip_c.r * pip_ratio, pip_c.g * pip_ratio, pip_c.b * pip_ratio, 1.0)
		var glow_rim := Color(glow_pip.r * 0.45, glow_pip.g * 0.45, glow_pip.b * 0.45, 1.0)
		var pip_r: float = 11.2
		var d: float = 27.5
		var mid: float = float(cell) * 0.5
		var layouts: Dictionary = {
			1: [Vector2(0, 0)],
			2: [Vector2(-d, -d), Vector2(d, d)],
			3: [Vector2(-d, -d), Vector2(0, 0), Vector2(d, d)],
			4: [Vector2(-d, -d), Vector2(d, -d), Vector2(-d, d), Vector2(d, d)],
			5: [Vector2(-d, -d), Vector2(d, -d), Vector2(0, 0), Vector2(-d, d), Vector2(d, d)],
			6: [Vector2(-d, -d), Vector2(d, -d), Vector2(-d, 0), Vector2(d, 0), Vector2(-d, d), Vector2(d, d)],
		}
		for val in range(1, 7):
			var c_idx: int = val - 1
			var ox: float = float(c_idx % 3) * float(cell) + mid
			var oy: float = float(int(c_idx / 3)) * float(cell) + mid
			for p2 in (layouts[val] as Array):
				var v2: Vector2 = p2 as Vector2
				_paint_uniform_pip(img, ox + v2.x, oy + v2.y, pip_r, glow_pip, glow_rim)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# ---------------------------------------------------------------- BUILDER DADU 3D BER-TEXTURE ATLAS (1..6) + DLC
static func create_dice_mesh(dice_def: Dictionary = {}) -> Node3D:
	var root := Node3D.new()
	var base_c: Color = _col(dice_def.get("base_color", "#f2f5fb"), Color(0.95, 0.96, 0.98))
	var pip_c: Color = _col(dice_def.get("pip_color", "#12329e"), Color(0.07, 0.20, 0.62))
	var rough: float = float(dice_def.get("roughness", 0.34))
	var metal: float = float(dice_def.get("metallic", 0.06))
	var emit_e: float = float(dice_def.get("emission_energy", 0.0))
	var pip_emit: float = float(dice_def.get("pip_emission", 0.0))
	var show_pips: bool = bool(dice_def.get("show_pips", true))
	var src_tex: Texture2D = dice_def.get("texture", null) as Texture2D

	var is_src_atlas: bool = false
	if src_tex != null:
		var tsz: Vector2 = src_tex.get_size()
		is_src_atlas = bool(dice_def.get("atlas", false)) or (tsz.y > 1.0 and (tsz.x / tsz.y) >= 1.32)

	var atlas_tex: Texture2D = _generate_dice_atlas_texture(dice_def, base_c, pip_c, show_pips, src_tex)

	var cube := MeshInstance3D.new()
	cube.mesh = _build_rounded_dice_mesh(1.5, 0.24)
	var cmat: StandardMaterial3D = _mat(Color(1.0, 1.0, 1.0), rough, metal, 0.0)
	cmat.albedo_texture = atlas_tex
	var max_e: float = maxf(emit_e, pip_emit if show_pips else 0.0)
	if max_e > 0.0:
		cmat.emission_enabled = true
		# Pakai Color(0,0,0) + EMISSION_OP_ADD agar hanya emission_texture yang memancar (tidak memutihkan seluruh kubus di GLES3/Mobile)
		cmat.emission = Color(0.0, 0.0, 0.0)
		cmat.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
		if show_pips and pip_emit > 0.0:
			cmat.emission_texture = _generate_dice_emission_texture(base_c, pip_c, show_pips, emit_e, pip_emit, max_e)
			cmat.emission_energy_multiplier = max_e
		elif emit_e > 0.0:
			cmat.emission_texture = atlas_tex
			cmat.emission_energy_multiplier = emit_e
	cube.material_override = cmat
	root.add_child(cube)

	# Collider interaktif agar dadu 3D bisa langsung diketuk/diklik di layar
	var sb := StaticBody3D.new()
	sb.name = "DiceCollider"
	sb.set_meta("dice", true)
	var cs := CollisionShape3D.new()
	cs.name = "DiceCollision"
	var shp := BoxShape3D.new()
	shp.size = Vector3(2.35, 2.35, 2.35)
	cs.shape = shp
	sb.add_child(cs)
	root.add_child(sb)

	return root

static func dice_rotation_for_value(val: int) -> Vector3:
	# Mengarahkan wajah nilai (1..6) menghadap ke atas (+Y)
	match val:
		1: return Vector3(0.0, 0.0, 0.0)
		6: return Vector3(180.0, 0.0, 0.0)
		2: return Vector3(-90.0, 0.0, 0.0)
		5: return Vector3(90.0, 0.0, 0.0)
		3: return Vector3(0.0, 0.0, 90.0)
		4: return Vector3(0.0, 0.0, -90.0)
	return Vector3.ZERO


# ---------------------------------------------------------------- BACKDROP PEMANDANGAN 2D/PANORAMA (TANPA HDRI)
static func apply_panorama_to_env(env: Environment, tex: Texture2D) -> void:
	if env == null or tex == null:
		return
	var pmat := PanoramaSkyMaterial.new()
	pmat.panorama = tex
	var sky := Sky.new()
	sky.sky_material = pmat
	env.background_mode = Environment.BG_SKY
	env.sky = sky

static func create_camera_backdrop(cam: Camera3D, tex: Texture2D, tint: Color = Color(1, 1, 1), brightness: float = 0.96) -> MeshInstance3D:
	if cam == null:
		return null
	var quad := MeshInstance3D.new()
	quad.name = "LudoScenicBackdrop"
	var qm := QuadMesh.new()
	qm.size = Vector2(160.0, 90.0)
	quad.mesh = qm
	quad.position = Vector3(0.0, 0.0, -95.0)
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.disable_fog = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.render_priority = -100
	mat.albedo_color = Color(tint.r * brightness, tint.g * brightness, tint.b * brightness, 1.0)
	if tex != null:
		mat.albedo_texture = tex
	quad.material_override = mat
	quad.visible = (tex != null)
	cam.add_child(quad)
	return quad

static func fit_camera_backdrop(quad: MeshInstance3D, cam: Camera3D, vp_size: Vector2) -> void:
	if quad == null or cam == null or vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return
	var dist: float = absf(quad.position.z)
	var vis_h: float = 2.0 * dist * tan(deg_to_rad(cam.fov * 0.5)) * 1.06
	var vp_aspect: float = vp_size.x / vp_size.y
	var vis_w: float = vis_h * vp_aspect

	var img_aspect: float = 16.0 / 9.0
	var mat: StandardMaterial3D = quad.material_override as StandardMaterial3D
	if mat != null and mat.albedo_texture != null:
		var ts: Vector2 = mat.albedo_texture.get_size()
		if ts.x > 1.0 and ts.y > 1.0:
			img_aspect = ts.x / ts.y

	var qw: float = vis_w
	var qh: float = qw / img_aspect
	if qh < vis_h:
		qh = vis_h
		qw = qh * img_aspect

	var qm: QuadMesh = quad.mesh as QuadMesh
	if qm != null:
		qm.size = Vector2(qw, qh)


# ---------------------------------------------------------------- SAWAH HIDUP (Burung Pipit, Orang-orangan Sawah, Kincir Bambu, Ambiens)
class SawahLifeController extends Node3D:
	var _t: float = 0.0
	var _wheels: Array = []
	var _scarecrows: Array = []
	var _birds: Array = [] # {node, lw, rw, r, spd, ang, y0, phase}
	var _amb_player: AudioStreamPlayer = null
	var _amb_pb: AudioStreamGeneratorPlayback = null
	var _amb_phase: float = 0.0
	var _water_lp: float = 0.0

	func _ready() -> void:
		_build_scarecrows()
		_build_waterwheels()
		_build_birds()
		_setup_ambience()

	static func _m(col: Color, rough: float = 0.75, metal: float = 0.0) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic = metal
		return m

	func _build_scarecrows() -> void:
		var bamboo_m := _m(Color(0.68, 0.56, 0.28), 0.72)
		var straw_m := _m(Color(0.88, 0.76, 0.36), 0.82)
		var shirt_cols: Array = [Color(0.84, 0.26, 0.22), Color(0.18, 0.52, 0.84)]
		var positions: Array = [Vector3(-5.2, -0.55, -9.8), Vector3(5.2, -0.55, 9.8)]
		for i in range(positions.size()):
			var piv := Node3D.new()
			piv.position = positions[i]
			piv.rotation.y = 0.35 if i == 0 else (PI - 0.35)
			add_child(piv)
			# Tiang bambu vertikal
			var pole := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.05; pm.bottom_radius = 0.06; pm.height = 1.65; pm.radial_segments = 8
			pole.mesh = pm; pole.position = Vector3(0.0, 0.82, 0.0); pole.material_override = bamboo_m
			piv.add_child(pole)
			# Palang lengan bambu
			var arm := MeshInstance3D.new()
			var am := CylinderMesh.new()
			am.top_radius = 0.04; am.bottom_radius = 0.04; am.height = 1.25; am.radial_segments = 8
			arm.mesh = am; arm.position = Vector3(0.0, 1.18, 0.0); arm.rotation_degrees.z = 90.0; arm.material_override = bamboo_m
			piv.add_child(arm)
			# Baju orang-orangan sawah
			var tunic := MeshInstance3D.new()
			var tm := BoxMesh.new()
			tm.size = Vector3(0.56, 0.62, 0.28)
			tunic.mesh = tm; tunic.position = Vector3(0.0, 1.06, 0.0); tunic.material_override = _m(shirt_cols[i], 0.8)
			piv.add_child(tunic)
			# Kepala jerami + topi caping kerucut
			var head := MeshInstance3D.new()
			var hm := SphereMesh.new()
			hm.radius = 0.20; hm.height = 0.38; hm.radial_segments = 10; hm.rings = 6
			head.mesh = hm; head.position = Vector3(0.0, 1.54, 0.0); head.material_override = straw_m
			piv.add_child(head)
			var hat := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.02; cm.bottom_radius = 0.44; cm.height = 0.28; cm.radial_segments = 12
			hat.mesh = cm; hat.position = Vector3(0.0, 1.78, 0.0); hat.material_override = bamboo_m
			piv.add_child(hat)
			_scarecrows.append({"node": piv, "phase": float(i) * 2.1})

	func _build_waterwheels() -> void:
		var bamboo_m := _m(Color(0.62, 0.48, 0.22), 0.68)
		var dark_m := _m(Color(0.38, 0.26, 0.12), 0.78)
		var positions: Array = [Vector3(5.6, -0.52, -10.8), Vector3(-5.6, -0.52, 10.8)]
		for i in range(positions.size()):
			var base := Node3D.new()
			base.position = positions[i]
			add_child(base)
			# Penyangga kayu kiri-kanan
			for sz in [-0.34, 0.34]:
				var post := MeshInstance3D.new()
				var pm := CylinderMesh.new()
				pm.top_radius = 0.06; pm.bottom_radius = 0.08; pm.height = 1.25; pm.radial_segments = 8
				post.mesh = pm; post.position = Vector3(0.0, 0.52, sz); post.material_override = dark_m
				base.add_child(post)
			# Roda kincir berputar
			var wheel := Node3D.new()
			wheel.position = Vector3(0.0, 0.96, 0.0)
			base.add_child(wheel)
			var hub := MeshInstance3D.new()
			var hbm := CylinderMesh.new()
			hbm.top_radius = 0.12; hbm.bottom_radius = 0.12; hbm.height = 0.78; hbm.radial_segments = 10
			hub.mesh = hbm; hub.rotation_degrees.x = 90.0; hub.material_override = dark_m
			wheel.add_child(hub)
			for s in range(8):
				var ang: float = float(s) * TAU / 8.0
				var spoke := MeshInstance3D.new()
				var sm := BoxMesh.new()
				sm.size = Vector3(0.07, 1.56, 0.07)
				spoke.mesh = sm; spoke.rotation.z = ang; spoke.material_override = bamboo_m
				wheel.add_child(spoke)
				var scoop := MeshInstance3D.new()
				var scm := BoxMesh.new()
				scm.size = Vector3(0.24, 0.14, 0.44)
				scoop.mesh = scm
				scoop.position = Vector3(cos(ang) * 0.78, sin(ang) * 0.78, 0.0)
				scoop.rotation.z = ang
				scoop.material_override = bamboo_m
				wheel.add_child(scoop)
			_wheels.append({"node": wheel, "dir": 1.0 if i == 0 else -1.0})

	func _build_birds() -> void:
		var body_m := _m(Color(0.46, 0.30, 0.18), 0.7)
		var wing_m := _m(Color(0.32, 0.20, 0.12), 0.72)
		var beak_m := _m(Color(0.96, 0.74, 0.20), 0.5)
		for i in range(6):
			var b := Node3D.new()
			add_child(b)
			var body := MeshInstance3D.new()
			var bm := SphereMesh.new()
			bm.radius = 0.11; bm.height = 0.18; bm.radial_segments = 8; bm.rings = 5
			body.mesh = bm; body.scale = Vector3(0.85, 0.85, 1.45); body.material_override = body_m
			b.add_child(body)
			var beak := MeshInstance3D.new()
			var bkm := CylinderMesh.new()
			bkm.top_radius = 0.0; bkm.bottom_radius = 0.035; bkm.height = 0.10; bkm.radial_segments = 6
			beak.mesh = bkm; beak.rotation_degrees.x = 90.0; beak.position = Vector3(0.0, 0.0, 0.19); beak.material_override = beak_m
			b.add_child(beak)
			var lw := Node3D.new(); lw.position = Vector3(-0.07, 0.02, 0.0); b.add_child(lw)
			var rw := Node3D.new(); rw.position = Vector3(0.07, 0.02, 0.0); b.add_child(rw)
			var wm := BoxMesh.new(); wm.size = Vector3(0.26, 0.025, 0.12)
			var lmi := MeshInstance3D.new(); lmi.mesh = wm; lmi.position = Vector3(-0.13, 0.0, 0.0); lmi.material_override = wing_m; lw.add_child(lmi)
			var rmi := MeshInstance3D.new(); rmi.mesh = wm; rmi.position = Vector3(0.13, 0.0, 0.0); rmi.material_override = wing_m; rw.add_child(rmi)
			_birds.append({
				"node": b, "lw": lw, "rw": rw,
				"r": 7.8 + float(i % 3) * 1.9,
				"spd": 0.42 + float(i % 4) * 0.08,
				"ang": float(i) * TAU / 6.0,
				"y0": 2.2 + float(i % 3) * 0.65,
				"phase": float(i) * 1.37,
			})

	func _setup_ambience() -> void:
		var gen := AudioStreamGenerator.new()
		gen.mix_rate = 16000.0
		gen.buffer_length = 0.25
		_amb_player = AudioStreamPlayer.new()
		_amb_player.stream = gen
		_amb_player.volume_db = -24.0
		add_child(_amb_player)
		_amb_player.play()
		_amb_pb = _amb_player.get_stream_playback() as AudioStreamGeneratorPlayback

	func _process(delta: float) -> void:
		_t += delta
		for w in _wheels:
			((w as Dictionary)["node"] as Node3D).rotation.z += delta * 1.15 * float((w as Dictionary)["dir"])
		for sc in _scarecrows:
			var sd: Dictionary = sc as Dictionary
			(sd["node"] as Node3D).rotation.z = sin(_t * 1.6 + float(sd["phase"])) * 0.08
		for b_v in _birds:
			var b: Dictionary = b_v as Dictionary
			var ang: float = float(b["ang"]) + _t * float(b["spd"])
			var r: float = float(b["r"])
			var x: float = cos(ang) * r
			var z: float = sin(ang) * (r * 0.92)
			var y: float = float(b["y0"]) + sin(_t * 2.4 + float(b["phase"])) * 0.35
			var n: Node3D = b["node"] as Node3D
			n.position = Vector3(x, y, z)
			var tx: float = -sin(ang) * r
			var tz: float = cos(ang) * (r * 0.92)
			n.rotation.y = atan2(tx, tz)
			var flap: float = sin(_t * 14.0 + float(b["phase"])) * 0.65
			(b["lw"] as Node3D).rotation.z = flap
			(b["rw"] as Node3D).rotation.z = -flap
		# Isi buffer suara gemericik air & jangkrik lembut bila SFX aktif
		if _amb_pb != null:
			var sfx_node: Node = get_node_or_null("/root/Sfx")
			var muted: bool = sfx_node != null and "muted" in sfx_node and bool(sfx_node.get("muted"))
			var frames: int = mini(_amb_pb.get_frames_available(), 256)
			for _k in range(frames):
				if muted:
					_amb_pb.push_frame(Vector2.ZERO)
					continue
				_amb_phase += 1.0 / 16000.0
				# Gemericik air halus (low-passed soft noise)
				var rnd: float = randf_range(-1.0, 1.0)
				_water_lp = _water_lp * 0.92 + rnd * 0.08
				var stream_s: float = _water_lp * (0.28 + 0.12 * sin(_amb_phase * 2.3))
				# Kerik jangkrik lembut berkala setiap ~3.2 detik
				var cyc: float = fmod(_amb_phase, 3.2)
				var chirp: float = 0.0
				if cyc < 0.24:
					var env: float = sin(cyc / 0.24 * PI) * maxf(0.0, sin(cyc * 95.0))
					chirp = sin(_amb_phase * TAU * 4200.0) * env * 0.14
				var out_v: float = clampf(stream_s + chirp, -0.5, 0.5)
				_amb_pb.push_frame(Vector2(out_v, out_v))


# ---------------------------------------------------------------- KASTIL PENYIHIR HIDUP (Kelelawar Terbang, Buku Sihir Melayang, Kuali Ramuan & Lilin)
class KastilLifeController extends Node3D:
	var _t: float = 0.0
	var _bats: Array = []      # {node, lw, rw, r, spd, ang, y0, phase}
	var _grimoires: Array = [] # {node, y0, phase}
	var _bubbles: Array = []   # {node, base_pos, phase, spd}
	var _candles: Array = []   # {node, y0, phase}

	func _ready() -> void:
		_build_bats()
		_build_grimoires()
		_build_cauldrons_and_candles()

	static func _m(col: Color, rough: float = 0.70, metal: float = 0.0, emit: float = 0.0) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic = metal
		if emit > 0.0:
			m.emission_enabled = true
			m.emission = col
			m.emission_energy_multiplier = emit
		return m

	func _build_bats() -> void:
		var body_m := _m(Color(0.14, 0.10, 0.22), 0.72)
		var wing_m := _m(Color(0.22, 0.14, 0.34), 0.78)
		var eye_m := _m(Color(1.0, 0.84, 0.24), 0.35, 0.0, 1.35)
		for i in range(7):
			var bat := Node3D.new()
			add_child(bat)
			# Badan kelelawar
			var body := MeshInstance3D.new()
			var bm := SphereMesh.new()
			bm.radius = 0.11; bm.height = 0.20; bm.radial_segments = 8; bm.rings = 5
			body.mesh = bm; body.scale = Vector3(0.90, 0.85, 1.35); body.material_override = body_m
			bat.add_child(body)
			# Telinga lancip kiri-kanan
			var ear_m := CylinderMesh.new()
			ear_m.top_radius = 0.0; ear_m.bottom_radius = 0.032; ear_m.height = 0.11; ear_m.radial_segments = 5
			for sx in [-0.055, 0.055]:
				var ear := MeshInstance3D.new()
				ear.mesh = ear_m
				ear.position = Vector3(sx, 0.11, 0.06)
				ear.rotation_degrees.z = -18.0 if sx > 0.0 else 18.0
				ear.material_override = body_m
				bat.add_child(ear)
			# Sepasang mata kuning menyala
			var em := SphereMesh.new()
			em.radius = 0.022; em.height = 0.044; em.radial_segments = 6; em.rings = 4
			for sx in [-0.042, 0.042]:
				var eye := MeshInstance3D.new()
				eye.mesh = em
				eye.position = Vector3(sx, 0.03, 0.13)
				eye.material_override = eye_m
				bat.add_child(eye)
			# Sayap kelelawar 2-segmen (lebar & tajam)
			var lw := Node3D.new(); lw.position = Vector3(-0.08, 0.02, 0.0); bat.add_child(lw)
			var rw := Node3D.new(); rw.position = Vector3(0.08, 0.02, 0.0); bat.add_child(rw)
			var w_in := BoxMesh.new(); w_in.size = Vector3(0.24, 0.02, 0.18)
			var w_tip := BoxMesh.new(); w_tip.size = Vector3(0.20, 0.018, 0.12)
			var l1 := MeshInstance3D.new(); l1.mesh = w_in; l1.position = Vector3(-0.12, 0.0, -0.01); l1.material_override = wing_m; lw.add_child(l1)
			var l2 := MeshInstance3D.new(); l2.mesh = w_tip; l2.position = Vector3(-0.31, -0.01, -0.05); l2.rotation_degrees.y = 18.0; l2.material_override = wing_m; lw.add_child(l2)
			var r1 := MeshInstance3D.new(); r1.mesh = w_in; r1.position = Vector3(0.12, 0.0, -0.01); r1.material_override = wing_m; rw.add_child(r1)
			var r2 := MeshInstance3D.new(); r2.mesh = w_tip; r2.position = Vector3(0.31, -0.01, -0.05); r2.rotation_degrees.y = -18.0; r2.material_override = wing_m; rw.add_child(r2)
			_bats.append({
				"node": bat, "lw": lw, "rw": rw,
				"r": 7.6 + float(i % 3) * 1.85,
				"spd": (0.52 + float(i % 4) * 0.09) * (1.0 if i % 2 == 0 else -1.0),
				"ang": float(i) * TAU / 7.0,
				"y0": 2.3 + float(i % 3) * 0.72,
				"phase": float(i) * 1.41,
			})

	func _build_grimoires() -> void:
		var cover_m := _m(Color(0.34, 0.14, 0.62), 0.55, 0.15)
		var page_m := _m(Color(0.96, 0.92, 0.78), 0.80, 0.0, 0.18)
		var gold_m := _m(Color(1.0, 0.82, 0.28), 0.35, 0.65, 0.35)
		var rune_m := _m(Color(0.56, 0.88, 1.0), 0.35, 0.0, 1.1)
		var positions: Array = [Vector3(-5.8, 1.15, -9.8), Vector3(5.8, 1.15, 9.8)]
		for i in range(positions.size()):
			var base_pos: Vector3 = positions[i] as Vector3
			# Cincin rune di bawah buku
			var ring := MeshInstance3D.new()
			var rm := TorusMesh.new()
			rm.inner_radius = 0.52; rm.outer_radius = 0.60; rm.rings = 16; rm.ring_segments = 8
			ring.mesh = rm; ring.position = Vector3(base_pos.x, -0.25, base_pos.z); ring.material_override = rune_m
			add_child(ring)
			# Buku sihir terbuka melayang
			var book := Node3D.new()
			book.position = base_pos
			add_child(book)
			var spine := MeshInstance3D.new()
			var spm := BoxMesh.new(); spm.size = Vector3(0.10, 0.08, 0.62)
			spine.mesh = spm; spine.material_override = gold_m; book.add_child(spine)
			var cov_m := BoxMesh.new(); cov_m.size = Vector3(0.46, 0.045, 0.60)
			var pg_m := BoxMesh.new(); pg_m.size = Vector3(0.42, 0.055, 0.54)
			for sx in [-1.0, 1.0]:
				var cov := MeshInstance3D.new(); cov.mesh = cov_m
				cov.position = Vector3(sx * 0.24, 0.03, 0.0); cov.rotation_degrees.z = sx * 22.0; cov.material_override = cover_m; book.add_child(cov)
				var pg := MeshInstance3D.new(); pg.mesh = pg_m
				pg.position = Vector3(sx * 0.22, 0.075, 0.0); pg.rotation_degrees.z = sx * 20.0; pg.material_override = page_m; book.add_child(pg)
			_grimoires.append({"node": book, "y0": base_pos.y, "phase": float(i) * 2.4})

	func _build_cauldrons_and_candles() -> void:
		var iron_m := _m(Color(0.18, 0.18, 0.24), 0.50, 0.55)
		var brew_m := _m(Color(0.32, 0.96, 0.62), 0.30, 0.0, 0.95)
		var wax_m := _m(Color(0.96, 0.92, 0.82), 0.78)
		var flame_m := _m(Color(1.0, 0.76, 0.22), 0.25, 0.0, 1.45)
		var positions: Array = [Vector3(5.8, -0.45, -10.0), Vector3(-5.8, -0.45, 10.0)]
		for i in range(positions.size()):
			var bp: Vector3 = positions[i] as Vector3
			var pot := MeshInstance3D.new()
			var pm := SphereMesh.new(); pm.radius = 0.56; pm.height = 0.92; pm.radial_segments = 12; pm.rings = 7
			pot.mesh = pm; pot.position = bp + Vector3(0.0, 0.45, 0.0); pot.material_override = iron_m; add_child(pot)
			var rim := MeshInstance3D.new()
			var rm := TorusMesh.new(); rm.inner_radius = 0.36; rm.outer_radius = 0.48; rm.rings = 12; rm.ring_segments = 6
			rim.mesh = rm; rim.position = bp + Vector3(0.0, 0.84, 0.0); rim.material_override = iron_m; add_child(rim)
			var liq := MeshInstance3D.new()
			var lm := CylinderMesh.new(); lm.top_radius = 0.38; lm.bottom_radius = 0.36; lm.height = 0.06; lm.radial_segments = 12
			liq.mesh = lm; liq.position = bp + Vector3(0.0, 0.83, 0.0); liq.material_override = brew_m; add_child(liq)
			# 3 gelembung ramuan naik dari kuali
			var bub_mesh := SphereMesh.new(); bub_mesh.radius = 0.075; bub_mesh.height = 0.15; bub_mesh.radial_segments = 6; bub_mesh.rings = 4
			for k in range(3):
				var bub := MeshInstance3D.new(); bub.mesh = bub_mesh; bub.material_override = brew_m
				var off := Vector3(cos(float(k) * 2.1) * 0.18, 0.92, sin(float(k) * 2.1) * 0.18)
				bub.position = bp + off
				add_child(bub)
				_bubbles.append({"node": bub, "base_pos": bp + off, "phase": float(i * 3 + k) * 0.9, "spd": 0.9 + float(k) * 0.25})
			# 2 lilin sihir melayang di dekat kuali
			var c_mesh := CylinderMesh.new(); c_mesh.top_radius = 0.06; c_mesh.bottom_radius = 0.065; c_mesh.height = 0.42; c_mesh.radial_segments = 8
			var f_mesh := SphereMesh.new(); f_mesh.radius = 0.055; f_mesh.height = 0.14; f_mesh.radial_segments = 6; f_mesh.rings = 4
			for ci in range(2):
				var cn := Node3D.new()
				var cpos := bp + Vector3((-0.95 if ci == 0 else 0.95), 1.45 + float(ci) * 0.35, (0.45 if ci == 0 else -0.45))
				cn.position = cpos
				add_child(cn)
				var wax := MeshInstance3D.new(); wax.mesh = c_mesh; wax.material_override = wax_m; cn.add_child(wax)
				var flm := MeshInstance3D.new(); flm.mesh = f_mesh; flm.position = Vector3(0.0, 0.28, 0.0); flm.material_override = flame_m; cn.add_child(flm)
				_candles.append({"node": cn, "y0": cpos.y, "phase": float(i * 2 + ci) * 1.7})

	func _process(delta: float) -> void:
		_t += delta
		for b_v in _bats:
			var b: Dictionary = b_v as Dictionary
			var ang: float = float(b["ang"]) + _t * float(b["spd"])
			var r: float = float(b["r"])
			var x: float = cos(ang) * r
			var z: float = sin(ang) * (r * 0.90)
			var y: float = float(b["y0"]) + sin(_t * 3.1 + float(b["phase"])) * 0.42
			var n: Node3D = b["node"] as Node3D
			n.position = Vector3(x, y, z)
			var dir_s: float = 1.0 if float(b["spd"]) >= 0.0 else -1.0
			var tx: float = -sin(ang) * r * dir_s
			var tz: float = cos(ang) * (r * 0.90) * dir_s
			n.rotation.y = atan2(tx, tz)
			var flap: float = sin(_t * 17.0 + float(b["phase"])) * 0.72
			(b["lw"] as Node3D).rotation.z = flap
			(b["rw"] as Node3D).rotation.z = -flap
		for g_v in _grimoires:
			var g: Dictionary = g_v as Dictionary
			var gn: Node3D = g["node"] as Node3D
			gn.position.y = float(g["y0"]) + sin(_t * 2.0 + float(g["phase"])) * 0.22
			gn.rotation.y = _t * 0.55 + float(g["phase"])
		for bu_v in _bubbles:
			var bu: Dictionary = bu_v as Dictionary
			var prog: float = fmod(_t * float(bu["spd"]) + float(bu["phase"]), 1.0)
			var bn: Node3D = bu["node"] as Node3D
			var bp: Vector3 = bu["base_pos"] as Vector3
			bn.position = bp + Vector3(sin(_t * 3.0 + float(bu["phase"])) * 0.06, prog * 0.95, 0.0)
			var sc: float = 0.65 + sin(prog * PI) * 0.60
			bn.scale = Vector3(sc, sc, sc)
		for c_v in _candles:
			var c: Dictionary = c_v as Dictionary
			(c["node"] as Node3D).position.y = float(c["y0"]) + sin(_t * 2.2 + float(c["phase"])) * 0.16


# ---------------------------------------------------------------- HUTAN NAGA HIDUP (Naga Kecil Terbang, Kunang-Kunang Peri, Altar Kristal Zamrud)
class HutanNagaLifeController extends Node3D:
	var _t: float = 0.0
	var _drakes: Array = []    # {node, lw, rw, r, spd, ang, y0, phase}
	var _fireflies: Array = [] # {node, r, spd, ang, y0, phase}
	var _relics: Array = []    # {node, y0, phase}

	func _ready() -> void:
		_build_drakes()
		_build_fireflies()
		_build_emerald_relics()

	static func _m(col: Color, rough: float = 0.65, metal: float = 0.0, emit: float = 0.0) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic = metal
		if emit > 0.0:
			m.emission_enabled = true
			m.emission = col
			m.emission_energy_multiplier = emit
		return m

	func _build_drakes() -> void:
		var scale_m := _m(Color(0.14, 0.68, 0.36), 0.50, 0.15)
		var wing_m := _m(Color(0.28, 0.88, 0.54), 0.55, 0.10, 0.25)
		var gold_m := _m(Color(1.0, 0.82, 0.26), 0.35, 0.55, 0.35)
		for i in range(3):
			var d := Node3D.new()
			add_child(d)
			var body := MeshInstance3D.new()
			var bm := SphereMesh.new(); bm.radius = 0.16; bm.height = 0.30; bm.radial_segments = 8; bm.rings = 5
			body.mesh = bm; body.scale = Vector3(0.85, 0.80, 1.85); body.material_override = scale_m; d.add_child(body)
			var head := MeshInstance3D.new()
			var hm := SphereMesh.new(); hm.radius = 0.12; hm.height = 0.22; hm.radial_segments = 8; hm.rings = 5
			head.mesh = hm; head.position = Vector3(0.0, 0.08, 0.32); head.material_override = scale_m; d.add_child(head)
			var tail := MeshInstance3D.new()
			var tm := CylinderMesh.new(); tm.top_radius = 0.015; tm.bottom_radius = 0.08; tm.height = 0.48; tm.radial_segments = 6
			tail.mesh = tm; tail.rotation_degrees.x = -90.0; tail.position = Vector3(0.0, -0.02, -0.44); tail.material_override = gold_m; d.add_child(tail)
			var lw := Node3D.new(); lw.position = Vector3(-0.12, 0.04, 0.04); d.add_child(lw)
			var rw := Node3D.new(); rw.position = Vector3(0.12, 0.04, 0.04); d.add_child(rw)
			var wm := BoxMesh.new(); wm.size = Vector3(0.46, 0.025, 0.24)
			var lmi := MeshInstance3D.new(); lmi.mesh = wm; lmi.position = Vector3(-0.23, 0.0, 0.0); lmi.material_override = wing_m; lw.add_child(lmi)
			var rmi := MeshInstance3D.new(); rmi.mesh = wm; rmi.position = Vector3(0.23, 0.0, 0.0); rmi.material_override = wing_m; rw.add_child(rmi)
			_drakes.append({
				"node": d, "lw": lw, "rw": rw,
				"r": 8.4 + float(i) * 1.4,
				"spd": 0.42 + float(i) * 0.07,
				"ang": float(i) * TAU / 3.0,
				"y0": 2.9 + float(i) * 0.60,
				"phase": float(i) * 1.9,
			})

	func _build_fireflies() -> void:
		var ff_m := _m(Color(0.68, 1.0, 0.56), 0.25, 0.0, 1.4)
		var fm := SphereMesh.new(); fm.radius = 0.055; fm.height = 0.11; fm.radial_segments = 6; fm.rings = 4
		for i in range(14):
			var f := MeshInstance3D.new()
			f.mesh = fm; f.material_override = ff_m
			add_child(f)
			_fireflies.append({
				"node": f,
				"r": 6.8 + float(i % 5) * 1.15,
				"spd": (0.20 + float(i % 4) * 0.06) * (1.0 if i % 2 == 0 else -1.0),
				"ang": float(i) * TAU / 14.0,
				"y0": 0.8 + float(i % 4) * 0.55,
				"phase": float(i) * 1.23,
			})

	func _build_emerald_relics() -> void:
		var stone_m := _m(Color(0.32, 0.36, 0.30), 0.82)
		var gem_m := _m(Color(0.24, 0.96, 0.58), 0.22, 0.15, 0.90)
		var positions: Array = [Vector3(-5.8, -0.45, -10.0), Vector3(5.8, -0.45, -10.0), Vector3(-5.8, -0.45, 10.0), Vector3(5.8, -0.45, 10.0)]
		for i in range(positions.size()):
			var bp: Vector3 = positions[i] as Vector3
			var ped := MeshInstance3D.new()
			var pm := CylinderMesh.new(); pm.top_radius = 0.34; pm.bottom_radius = 0.46; pm.height = 0.88; pm.radial_segments = 6
			ped.mesh = pm; ped.position = bp + Vector3(0.0, 0.44, 0.0); ped.material_override = stone_m; add_child(ped)
			var gem := MeshInstance3D.new()
			var gm := PrismMesh.new(); gm.size = Vector3(0.36, 0.56, 0.36)
			gem.mesh = gm; gem.position = bp + Vector3(0.0, 1.32, 0.0); gem.material_override = gem_m; add_child(gem)
			_relics.append({"node": gem, "y0": bp.y + 1.32, "phase": float(i) * 1.55})

	func _process(delta: float) -> void:
		_t += delta
		for d_v in _drakes:
			var d: Dictionary = d_v as Dictionary
			var ang: float = float(d["ang"]) + _t * float(d["spd"])
			var r: float = float(d["r"])
			var x: float = cos(ang) * r
			var z: float = sin(ang) * (r * 0.92)
			var y: float = float(d["y0"]) + sin(_t * 2.1 + float(d["phase"])) * 0.40
			var n: Node3D = d["node"] as Node3D
			n.position = Vector3(x, y, z)
			n.rotation.y = atan2(-sin(ang) * r, cos(ang) * (r * 0.92))
			var flap: float = sin(_t * 10.5 + float(d["phase"])) * 0.58
			(d["lw"] as Node3D).rotation.z = flap
			(d["rw"] as Node3D).rotation.z = -flap
		for f_v in _fireflies:
			var f: Dictionary = f_v as Dictionary
			var ang: float = float(f["ang"]) + _t * float(f["spd"])
			var r: float = float(f["r"]) + sin(_t * 1.4 + float(f["phase"])) * 0.35
			var fn: Node3D = f["node"] as Node3D
			fn.position = Vector3(cos(ang) * r, float(f["y0"]) + sin(_t * 2.8 + float(f["phase"])) * 0.32, sin(ang) * r)
		for r_v in _relics:
			var rl: Dictionary = r_v as Dictionary
			var rn: Node3D = rl["node"] as Node3D
			rn.position.y = float(rl["y0"]) + sin(_t * 2.2 + float(rl["phase"])) * 0.16
			rn.rotation.y = _t * 0.85 + float(rl["phase"])


# ---------------------------------------------------------------- AKSESORIS & PARTIKEL HIDUP UNIVERSAL SEMUA TEMA PAPAN 3D LUDO
class BoardAmbientLifeController extends Node3D:
	var _theme: String = "default"
	var _t: float = 0.0
	var _flyers: Array = []    # {node, lw, rw, r, spd, ang, y0, phase, flap_spd, flap_amp}
	var _swimmers: Array = []  # {node, tail, r, spd, ang, y0, phase}
	var _spinners: Array = []  # {node, axis, spd, y0, bob_amp, phase}
	var _particles: Array = [] # {node, mode, base_pos, r, spd, ang, y0, phase, range_y}
	var _flames: Array = []    # {node, phase}

	func _init(theme_key: String = "default") -> void:
		_theme = theme_key.strip_edges().to_lower()

	func _ready() -> void:
		match _theme:
			"coral_reef":
				_build_fish_flock(6)
				_build_rising_particles(14, Color(0.72, 0.96, 1.0), 0.065, 2.8)
				_build_corner_totems(Color(0.95, 0.62, 0.72), Color(0.86, 1.0, 1.0), "pearl")
			"ice_crystal":
				_build_falling_particles(18, Color(0.90, 0.97, 1.0), 0.055)
				_build_corner_totems(Color(0.45, 0.82, 1.0), Color(0.72, 0.96, 1.0), "crystal")
				_build_orbit_orbs(6, Color(0.50, 0.96, 1.0), 0.11, 2.8)
			"dunes":
				_build_winged_flock(4, Color(0.32, 0.24, 0.18), Color(0.48, 0.36, 0.24), Color(1.0, 0.82, 0.30), 11.0, 0.60)
				_build_corner_totems(Color(0.82, 0.62, 0.24), Color(1.0, 0.78, 0.28), "lantern")
				_build_orbit_orbs(12, Color(1.0, 0.86, 0.44), 0.055, 1.5)
			"stupa":
				_build_winged_flock(6, Color(0.96, 0.96, 0.98), Color(0.86, 0.90, 0.96), Color(0.96, 0.72, 0.22), 13.5, 0.65)
				_build_corner_totems(Color(0.42, 0.40, 0.38), Color(1.0, 0.78, 0.30), "incense")
				_build_rising_particles(12, Color(0.92, 0.90, 0.86), 0.08, 2.4)
			"rumah_adat":
				_build_winged_flock(6, Color(0.38, 0.24, 0.16), Color(0.28, 0.18, 0.12), Color(0.96, 0.72, 0.22), 14.0, 0.62)
				_build_corner_totems(Color(0.56, 0.38, 0.18), Color(1.0, 0.66, 0.16), "torch")
				_build_orbit_orbs(10, Color(1.0, 0.88, 0.42), 0.05, 1.3)
			"monas":
				_build_winged_flock(6, Color(0.94, 0.95, 0.98), Color(0.82, 0.86, 0.92), Color(0.96, 0.74, 0.22), 13.0, 0.62)
				_build_corner_totems(Color(0.84, 0.86, 0.90), Color(0.36, 0.82, 1.0), "fountain")
				_build_rising_particles(12, Color(0.68, 0.92, 1.0), 0.06, 2.2)
			"lollipop":
				_build_butterflies(6)
				_build_corner_totems(Color(1.0, 0.48, 0.74), Color(1.0, 0.90, 0.36), "candy")
				_build_rising_particles(12, Color(1.0, 0.74, 0.92), 0.07, 2.6)
			"tesla_coil":
				_build_steampunk_gears(4)
				_build_drones(5, Color(0.76, 0.46, 0.22), Color(0.32, 0.92, 1.0))
				_build_orbit_orbs(12, Color(0.45, 0.94, 1.0), 0.06, 1.8)
			"neon_pylon":
				_build_drones(6, Color(0.14, 0.18, 0.32), Color(0.18, 0.92, 1.0))
				_build_data_cubes(14)
			"royal_pillar":
				_build_winged_flock(4, Color(1.0, 0.86, 0.34), Color(1.0, 0.94, 0.62), Color(1.0, 0.76, 0.18), 12.0, 0.60)
				_build_corner_totems(Color(0.96, 0.78, 0.20), Color(1.0, 0.92, 0.48), "crystal")
				_build_rising_particles(14, Color(1.0, 0.88, 0.38), 0.06, 2.8)
			"sky_tower":
				_build_winged_flock(6, Color(0.94, 0.98, 1.0), Color(0.72, 0.90, 1.0), Color(1.0, 0.80, 0.24), 12.0, 0.58)
				_build_clouds(4)
				_build_orbit_orbs(12, Color(0.76, 0.94, 1.0), 0.06, 2.0)
			"lava_spire":
				_build_winged_flock(4, Color(0.98, 0.36, 0.12), Color(1.0, 0.68, 0.16), Color(1.0, 0.88, 0.32), 13.0, 0.65)
				_build_corner_totems(Color(0.24, 0.18, 0.18), Color(1.0, 0.44, 0.10), "torch")
				_build_rising_particles(18, Color(1.0, 0.52, 0.14), 0.06, 3.2)
			"glow_mushroom":
				_build_butterflies(5)
				_build_corner_totems(Color(0.36, 0.18, 0.58), Color(0.32, 0.96, 0.86), "crystal")
				_build_orbit_orbs(16, Color(1.0, 0.86, 0.34), 0.055, 1.35)
			"jukung_boat":
				_build_fish_flock(6)
				_build_corner_totems(Color(0.54, 0.34, 0.16), Color(1.0, 0.62, 0.18), "lantern")
				_build_rising_particles(12, Color(1.0, 0.82, 0.36), 0.055, 2.5)
			"karst_island":
				_build_winged_flock(6, Color(0.96, 0.98, 1.0), Color(0.84, 0.92, 0.98), Color(1.0, 0.72, 0.18), 12.5, 0.62)
				_build_fish_flock(6)
				_build_rising_particles(12, Color(0.56, 0.96, 1.0), 0.06, 2.4)
			"sakura_tree":
				_build_falling_particles(20, Color(1.0, 0.72, 0.86), 0.06)
				_build_corner_totems(Color(0.58, 0.56, 0.62), Color(1.0, 0.80, 0.42), "lantern")
				_build_fish_flock(6)
			_:
				_build_orbit_orbs(10, Color(0.78, 0.92, 1.0), 0.06, 1.8)

	static func _m(col: Color, rough: float = 0.65, metal: float = 0.0, emit: float = 0.0) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic = metal
		if emit > 0.0:
			m.emission_enabled = true
			m.emission = col
			m.emission_energy_multiplier = emit
		return m

	func _build_winged_flock(cnt: int, body_c: Color, wing_c: Color, beak_c: Color, flap_spd: float, flap_amp: float) -> void:
		var body_m := _m(body_c, 0.68)
		var wing_m := _m(wing_c, 0.70)
		var beak_m := _m(beak_c, 0.45)
		for i in range(cnt):
			var b := Node3D.new()
			add_child(b)
			var body := MeshInstance3D.new()
			var bm := SphereMesh.new(); bm.radius = 0.11; bm.height = 0.18; bm.radial_segments = 8; bm.rings = 5
			body.mesh = bm; body.scale = Vector3(0.85, 0.85, 1.45); body.material_override = body_m; b.add_child(body)
			var beak := MeshInstance3D.new()
			var bkm := CylinderMesh.new(); bkm.top_radius = 0.0; bkm.bottom_radius = 0.035; bkm.height = 0.10; bkm.radial_segments = 6
			beak.mesh = bkm; beak.rotation_degrees.x = 90.0; beak.position = Vector3(0.0, 0.0, 0.19); beak.material_override = beak_m; b.add_child(beak)
			var lw := Node3D.new(); lw.position = Vector3(-0.07, 0.02, 0.0); b.add_child(lw)
			var rw := Node3D.new(); rw.position = Vector3(0.07, 0.02, 0.0); b.add_child(rw)
			var wm := BoxMesh.new(); wm.size = Vector3(0.28, 0.024, 0.13)
			var lmi := MeshInstance3D.new(); lmi.mesh = wm; lmi.position = Vector3(-0.14, 0.0, 0.0); lmi.material_override = wing_m; lw.add_child(lmi)
			var rmi := MeshInstance3D.new(); rmi.mesh = wm; rmi.position = Vector3(0.14, 0.0, 0.0); rmi.material_override = wing_m; rw.add_child(rmi)
			_flyers.append({
				"node": b, "lw": lw, "rw": rw,
				"r": 7.8 + float(i % 3) * 1.7,
				"spd": 0.44 + float(i % 4) * 0.08,
				"ang": float(i) * TAU / float(maxi(1, cnt)),
				"y0": 2.35 + float(i % 3) * 0.65,
				"phase": float(i) * 1.37,
				"flap_spd": flap_spd, "flap_amp": flap_amp,
			})

	func _build_butterflies(cnt: int) -> void:
		var cols: Array = [Color(1.0, 0.42, 0.78), Color(0.30, 0.90, 1.0), Color(1.0, 0.86, 0.26), Color(0.68, 0.46, 1.0)]
		var body_m := _m(Color(0.28, 0.14, 0.32), 0.65)
		for i in range(cnt):
			var wm := _m(cols[i % cols.size()] as Color, 0.45, 0.0, 0.35)
			var b := Node3D.new()
			add_child(b)
			var body := MeshInstance3D.new()
			var bm := CylinderMesh.new(); bm.top_radius = 0.025; bm.bottom_radius = 0.025; bm.height = 0.20; bm.radial_segments = 6
			body.mesh = bm; body.rotation_degrees.x = 90.0; body.material_override = body_m; b.add_child(body)
			var lw := Node3D.new(); lw.position = Vector3(-0.02, 0.0, 0.0); b.add_child(lw)
			var rw := Node3D.new(); rw.position = Vector3(0.02, 0.0, 0.0); b.add_child(rw)
			var wmesh := BoxMesh.new(); wmesh.size = Vector3(0.22, 0.016, 0.24)
			var lmi := MeshInstance3D.new(); lmi.mesh = wmesh; lmi.position = Vector3(-0.12, 0.0, 0.0); lmi.material_override = wm; lw.add_child(lmi)
			var rmi := MeshInstance3D.new(); rmi.mesh = wmesh; rmi.position = Vector3(0.12, 0.0, 0.0); rmi.material_override = wm; rw.add_child(rmi)
			_flyers.append({
				"node": b, "lw": lw, "rw": rw,
				"r": 7.2 + float(i % 3) * 1.45,
				"spd": (0.48 + float(i % 3) * 0.09) * (1.0 if i % 2 == 0 else -1.0),
				"ang": float(i) * TAU / float(maxi(1, cnt)),
				"y0": 1.65 + float(i % 3) * 0.55,
				"phase": float(i) * 1.61,
				"flap_spd": 16.0, "flap_amp": 0.82,
			})

	func _build_fish_flock(cnt: int) -> void:
		var cols: Array = [Color(1.0, 0.54, 0.14), Color(0.18, 0.80, 1.0), Color(1.0, 0.86, 0.22), Color(1.0, 0.36, 0.56)]
		for i in range(cnt):
			var fm := _m(cols[i % cols.size()] as Color, 0.38, 0.05, 0.22)
			var f := Node3D.new()
			add_child(f)
			var body := MeshInstance3D.new()
			var bm := SphereMesh.new(); bm.radius = 0.15; bm.height = 0.26; bm.radial_segments = 8; bm.rings = 5
			body.mesh = bm; body.scale = Vector3(0.55, 0.95, 1.75); body.material_override = fm; f.add_child(body)
			var tail := Node3D.new(); tail.position = Vector3(0.0, 0.0, -0.24); f.add_child(tail)
			var tmi := MeshInstance3D.new()
			var tm := BoxMesh.new(); tm.size = Vector3(0.03, 0.22, 0.16)
			tmi.mesh = tm; tmi.position = Vector3(0.0, 0.0, -0.08); tmi.material_override = fm; tail.add_child(tmi)
			_swimmers.append({
				"node": f, "tail": tail,
				"r": 7.6 + float(i % 3) * 1.5,
				"spd": (0.40 + float(i % 3) * 0.08) * (1.0 if i % 2 == 0 else -1.0),
				"ang": float(i) * TAU / float(maxi(1, cnt)),
				"y0": -0.35 + float(i % 3) * 0.38,
				"phase": float(i) * 1.45,
			})

	func _build_drones(cnt: int, hull_c: Color, glow_c: Color) -> void:
		var hm := _m(hull_c, 0.35, 0.65)
		var gm := _m(glow_c, 0.25, 0.0, 1.35)
		for i in range(cnt):
			var d := Node3D.new()
			add_child(d)
			var core := MeshInstance3D.new()
			var sm := SphereMesh.new(); sm.radius = 0.16; sm.height = 0.32; sm.radial_segments = 10; sm.rings = 6
			core.mesh = sm; core.material_override = hm; d.add_child(core)
			var ring := MeshInstance3D.new()
			var rm := TorusMesh.new(); rm.inner_radius = 0.19; rm.outer_radius = 0.24; rm.rings = 12; rm.ring_segments = 6
			ring.mesh = rm; ring.material_override = gm; d.add_child(ring)
			_swimmers.append({
				"node": d, "tail": ring,
				"r": 8.0 + float(i % 3) * 1.4,
				"spd": (0.48 + float(i % 3) * 0.08) * (1.0 if i % 2 == 0 else -1.0),
				"ang": float(i) * TAU / float(maxi(1, cnt)),
				"y0": 2.1 + float(i % 3) * 0.55,
				"phase": float(i) * 1.33,
			})

	func _build_steampunk_gears(cnt: int) -> void:
		var brass_m := _m(Color(0.84, 0.54, 0.22), 0.34, 0.78)
		var dark_m := _m(Color(0.32, 0.20, 0.12), 0.55, 0.50)
		var positions: Array = [Vector3(-5.8, 0.25, -10.2), Vector3(5.8, 0.25, -10.2), Vector3(-5.8, 0.25, 10.2), Vector3(5.8, 0.25, 10.2)]
		for i in range(mini(cnt, positions.size())):
			var g := Node3D.new()
			g.position = positions[i] as Vector3
			add_child(g)
			var rim := MeshInstance3D.new()
			var rm := TorusMesh.new(); rm.inner_radius = 0.44; rm.outer_radius = 0.62; rm.rings = 14; rm.ring_segments = 6
			rim.mesh = rm; rim.rotation_degrees.x = 90.0; rim.material_override = brass_m; g.add_child(rim)
			var hub := MeshInstance3D.new()
			var hm := CylinderMesh.new(); hm.top_radius = 0.16; hm.bottom_radius = 0.16; hm.height = 0.18; hm.radial_segments = 8
			hub.mesh = hm; hub.rotation_degrees.x = 90.0; hub.material_override = dark_m; g.add_child(hub)
			for t in range(6):
				var ang: float = float(t) * TAU / 6.0
				var tooth := MeshInstance3D.new()
				var tm := BoxMesh.new(); tm.size = Vector3(0.16, 0.18, 0.14)
				tooth.mesh = tm; tooth.position = Vector3(cos(ang) * 0.66, sin(ang) * 0.66, 0.0); tooth.rotation.z = ang; tooth.material_override = brass_m; g.add_child(tooth)
			_spinners.append({"node": g, "axis": "z", "spd": 1.1 if i % 2 == 0 else -1.1, "y0": (positions[i] as Vector3).y, "bob_amp": 0.0, "phase": float(i)})

	func _build_clouds(cnt: int) -> void:
		var cm := _m(Color(0.96, 0.98, 1.0), 0.92, 0.0, 0.08)
		for i in range(cnt):
			var cl := Node3D.new()
			add_child(cl)
			for k in range(3):
				var p := MeshInstance3D.new()
				var sm := SphereMesh.new(); sm.radius = 0.58 if k == 1 else 0.42; sm.height = (0.58 if k == 1 else 0.42) * 1.4; sm.radial_segments = 10; sm.rings = 6
				p.mesh = sm; p.position = Vector3((float(k) - 1.0) * 0.52, 0.08 if k == 1 else 0.0, 0.0); p.material_override = cm; cl.add_child(p)
			_particles.append({
				"node": cl, "mode": "orbit", "base_pos": Vector3.ZERO,
				"r": 9.8 + float(i % 2) * 1.6, "spd": 0.14 + float(i % 3) * 0.04,
				"ang": float(i) * TAU / float(maxi(1, cnt)), "y0": -0.75 + float(i % 2) * 0.85,
				"phase": float(i) * 1.7, "range_y": 0.25,
			})

	func _build_data_cubes(cnt: int) -> void:
		var cols: Array = [Color(0.18, 0.92, 1.0), Color(0.88, 0.32, 1.0), Color(0.24, 1.0, 0.68)]
		var bm := BoxMesh.new(); bm.size = Vector3(0.18, 0.18, 0.18)
		for i in range(cnt):
			var c := MeshInstance3D.new()
			c.mesh = bm; c.material_override = _m(cols[i % cols.size()] as Color, 0.28, 0.2, 1.2)
			add_child(c)
			var ang: float = float(i) * TAU / float(maxi(1, cnt))
			var r: float = 7.2 + float(i % 4) * 1.15
			var bp := Vector3(cos(ang) * r, -0.3, sin(ang) * r)
			_particles.append({
				"node": c, "mode": "rise", "base_pos": bp,
				"r": r, "spd": 0.28 + float(i % 4) * 0.08, "ang": ang, "y0": bp.y,
				"phase": float(i) * 0.47, "range_y": 3.0,
			})

	func _build_corner_totems(base_c: Color, accent_c: Color, kind: String) -> void:
		var bm := _m(base_c, 0.65, 0.15)
		var am := _m(accent_c, 0.25, 0.15, 1.15)
		var positions: Array = [Vector3(-5.8, -0.45, -10.0), Vector3(5.8, -0.45, -10.0), Vector3(-5.8, -0.45, 10.0), Vector3(5.8, -0.45, 10.0)]
		for i in range(positions.size()):
			var bp: Vector3 = positions[i] as Vector3
			var ped := MeshInstance3D.new()
			var pm := CylinderMesh.new(); pm.top_radius = 0.28; pm.bottom_radius = 0.38; pm.height = 0.72; pm.radial_segments = 8
			ped.mesh = pm; ped.position = bp + Vector3(0.0, 0.36, 0.0); ped.material_override = bm; add_child(ped)
			var top := MeshInstance3D.new()
			if kind == "crystal":
				var gm := PrismMesh.new(); gm.size = Vector3(0.32, 0.52, 0.32); top.mesh = gm
			elif kind == "candy":
				var tm := TorusMesh.new(); tm.inner_radius = 0.14; tm.outer_radius = 0.28; tm.rings = 12; tm.ring_segments = 8; top.mesh = tm
			else:
				var sm := SphereMesh.new(); sm.radius = 0.22; sm.height = 0.44; sm.radial_segments = 10; sm.rings = 6; top.mesh = sm
			top.position = bp + Vector3(0.0, 1.15, 0.0)
			top.material_override = am
			add_child(top)
			if kind == "torch" or kind == "lantern" or kind == "incense":
				_flames.append({"node": top, "phase": float(i) * 1.4})
			else:
				_spinners.append({"node": top, "axis": "y", "spd": 0.95, "y0": bp.y + 1.15, "bob_amp": 0.15, "phase": float(i) * 1.5})

	func _build_orbit_orbs(cnt: int, col: Color, rad: float, y_base: float) -> void:
		var om := _m(col, 0.25, 0.0, 1.35)
		var sm := SphereMesh.new(); sm.radius = rad; sm.height = rad * 2.0; sm.radial_segments = 6; sm.rings = 4
		for i in range(cnt):
			var o := MeshInstance3D.new()
			o.mesh = sm; o.material_override = om
			add_child(o)
			_particles.append({
				"node": o, "mode": "orbit", "base_pos": Vector3.ZERO,
				"r": 6.8 + float(i % 5) * 1.1,
				"spd": (0.22 + float(i % 4) * 0.06) * (1.0 if i % 2 == 0 else -1.0),
				"ang": float(i) * TAU / float(maxi(1, cnt)),
				"y0": y_base + float(i % 4) * 0.42, "phase": float(i) * 1.17, "range_y": 0.34,
			})

	func _build_rising_particles(cnt: int, col: Color, rad: float, range_y: float) -> void:
		var pm := _m(col, 0.25, 0.0, 1.20)
		var sm := SphereMesh.new(); sm.radius = rad; sm.height = rad * 2.0; sm.radial_segments = 6; sm.rings = 4
		for i in range(cnt):
			var o := MeshInstance3D.new()
			o.mesh = sm; o.material_override = pm
			add_child(o)
			var ang: float = float(i) * TAU / float(maxi(1, cnt))
			var r: float = 6.9 + float(i % 4) * 1.25
			var bp := Vector3(cos(ang) * r, -0.35, sin(ang) * r)
			_particles.append({
				"node": o, "mode": "rise", "base_pos": bp,
				"r": r, "spd": 0.24 + float(i % 4) * 0.07, "ang": ang, "y0": bp.y,
				"phase": float(i) * 0.39, "range_y": range_y,
			})

	func _build_falling_particles(cnt: int, col: Color, rad: float) -> void:
		var pm := _m(col, 0.30, 0.0, 0.95)
		var sm := SphereMesh.new(); sm.radius = rad; sm.height = rad * 2.0; sm.radial_segments = 6; sm.rings = 4
		for i in range(cnt):
			var o := MeshInstance3D.new()
			o.mesh = sm; o.material_override = pm
			add_child(o)
			var ang: float = float(i) * TAU / float(maxi(1, cnt))
			var r: float = 5.5 + float(i % 5) * 1.35
			var bp := Vector3(cos(ang) * r, 3.8, sin(ang) * r)
			_particles.append({
				"node": o, "mode": "fall", "base_pos": bp,
				"r": r, "spd": 0.22 + float(i % 4) * 0.06, "ang": ang, "y0": bp.y,
				"phase": float(i) * 0.31, "range_y": 4.2,
			})

	func _process(delta: float) -> void:
		_t += delta
		for f_v in _flyers:
			var f: Dictionary = f_v as Dictionary
			var ang: float = float(f["ang"]) + _t * float(f["spd"])
			var r: float = float(f["r"])
			var n: Node3D = f["node"] as Node3D
			n.position = Vector3(cos(ang) * r, float(f["y0"]) + sin(_t * 2.5 + float(f["phase"])) * 0.36, sin(ang) * (r * 0.92))
			var dir_s: float = 1.0 if float(f["spd"]) >= 0.0 else -1.0
			n.rotation.y = atan2(-sin(ang) * r * dir_s, cos(ang) * (r * 0.92) * dir_s)
			var flap: float = sin(_t * float(f["flap_spd"]) + float(f["phase"])) * float(f["flap_amp"])
			(f["lw"] as Node3D).rotation.z = flap
			(f["rw"] as Node3D).rotation.z = -flap
		for sw_v in _swimmers:
			var sw: Dictionary = sw_v as Dictionary
			var ang: float = float(sw["ang"]) + _t * float(sw["spd"])
			var r: float = float(sw["r"])
			var n: Node3D = sw["node"] as Node3D
			n.position = Vector3(cos(ang) * r, float(sw["y0"]) + sin(_t * 2.1 + float(sw["phase"])) * 0.22, sin(ang) * (r * 0.92))
			var dir_s: float = 1.0 if float(sw["spd"]) >= 0.0 else -1.0
			n.rotation.y = atan2(-sin(ang) * r * dir_s, cos(ang) * (r * 0.92) * dir_s)
			(sw["tail"] as Node3D).rotation.y = sin(_t * 9.5 + float(sw["phase"])) * 0.45
		for sp_v in _spinners:
			var sp: Dictionary = sp_v as Dictionary
			var sn: Node3D = sp["node"] as Node3D
			if String(sp["axis"]) == "z":
				sn.rotation.z += delta * float(sp["spd"])
			else:
				sn.rotation.y += delta * float(sp["spd"])
			if float(sp["bob_amp"]) > 0.0:
				sn.position.y = float(sp["y0"]) + sin(_t * 2.2 + float(sp["phase"])) * float(sp["bob_amp"])
		for fl_v in _flames:
			var fl: Dictionary = fl_v as Dictionary
			var sc: float = 0.88 + sin(_t * 9.0 + float(fl["phase"])) * 0.16
			(fl["node"] as Node3D).scale = Vector3(sc, 1.0 + (sc - 0.88) * 1.4, sc)
		for p_v in _particles:
			var p: Dictionary = p_v as Dictionary
			var pn: Node3D = p["node"] as Node3D
			var mode: String = String(p["mode"])
			if mode == "orbit":
				var ang: float = float(p["ang"]) + _t * float(p["spd"])
				var r: float = float(p["r"])
				pn.position = Vector3(cos(ang) * r, float(p["y0"]) + sin(_t * 2.4 + float(p["phase"])) * float(p["range_y"]), sin(ang) * r)
			elif mode == "rise":
				var prog: float = fmod(_t * float(p["spd"]) + float(p["phase"]), 1.0)
				var bp: Vector3 = p["base_pos"] as Vector3
				pn.position = bp + Vector3(sin(_t * 2.6 + float(p["phase"])) * 0.25, prog * float(p["range_y"]), cos(_t * 2.2 + float(p["phase"])) * 0.25)
				var sc: float = 0.55 + sin(prog * PI) * 0.65
				pn.scale = Vector3(sc, sc, sc)
				pn.rotation.y = _t * 1.4
			elif mode == "fall":
				var prog: float = fmod(_t * float(p["spd"]) + float(p["phase"]), 1.0)
				var bp: Vector3 = p["base_pos"] as Vector3
				pn.position = bp + Vector3(sin(_t * 1.8 + float(p["phase"])) * 0.45, -prog * float(p["range_y"]), cos(_t * 1.5 + float(p["phase"])) * 0.45)

# ---------------------------------------------------------------- ISTANA LANGIT HIDUP (Burung Merpati, Awan Melayang, Partikel Emas)
class SkyPalaceLifeController extends Node3D:
	var _t: float = 0.0
	var _birds: Array = []   # [{root, wl, wr, rad, spd, ang, y_base, bob_amp, flap_spd, phase}]
	var _clouds: Array = []  # [{node, rad, spd, ang, y_base, phase}]
	var _motes: Array = []   # [{node, x, z, y_min, y_max, spd, drift, phase}]

	func _ready() -> void:
		_spawn_clouds()
		_spawn_birds()
		_spawn_motes()

	func _pbr(c: Color, rough: float = 0.42, metal: float = 0.08) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.metallic = metal
		return m

	func _spawn_clouds() -> void:
		var c_mat := _pbr(Color(0.98, 0.99, 1.0), 0.72, 0.0)
		var puff_mesh := SphereMesh.new()
		puff_mesh.radius = 1.0
		puff_mesh.height = 1.35
		puff_mesh.radial_segments = 12
		puff_mesh.rings = 6
		for i in range(8):
			var c_root := Node3D.new()
			add_child(c_root)
			var offsets: Array = [
				[Vector3(0.0, 0.0, 0.0), Vector3(1.55, 0.78, 1.25)],
				[Vector3(-1.15, -0.10, 0.25), Vector3(1.15, 0.64, 1.00)],
				[Vector3(1.20, -0.12, -0.18), Vector3(1.10, 0.62, 0.95)],
				[Vector3(0.15, 0.28, -0.20), Vector3(1.00, 0.58, 0.90)],
			]
			for ov in offsets:
				var p := MeshInstance3D.new()
				p.mesh = puff_mesh
				p.material_override = c_mat
				p.position = (ov as Array)[0] as Vector3
				p.scale = (ov as Array)[1] as Vector3
				c_root.add_child(p)
			var sc: float = 0.85 + float(i % 3) * 0.28
			c_root.scale = Vector3(sc, sc, sc)
			_clouds.append({
				"node": c_root,
				"rad": 11.8 + float(i % 4) * 2.4,
				"spd": 0.035 + float(i % 3) * 0.012,
				"ang": TAU * float(i) / 8.0,
				"y_base": -2.3 + float(i % 3) * 0.65,
				"phase": float(i) * 1.1,
			})

	func _spawn_birds() -> void:
		var white_m := _pbr(Color(0.98, 0.98, 1.0), 0.36, 0.06)
		var gold_m := _pbr(Color(0.96, 0.80, 0.30), 0.28, 0.68)
		var body_mesh := CapsuleMesh.new()
		body_mesh.radius = 0.11
		body_mesh.height = 0.42
		var wing_mesh := BoxMesh.new()
		wing_mesh.size = Vector3(0.46, 0.035, 0.18)

		for i in range(8):
			var b_root := Node3D.new()
			add_child(b_root)
			var is_gold: bool = (i % 3 == 0)
			var bm := gold_m if is_gold else white_m

			var body := MeshInstance3D.new()
			body.mesh = body_mesh
			body.material_override = bm
			body.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			b_root.add_child(body)

			var wl_piv := Node3D.new()
			wl_piv.position = Vector3(-0.08, 0.02, 0.0)
			b_root.add_child(wl_piv)
			var wl := MeshInstance3D.new()
			wl.mesh = wing_mesh
			wl.material_override = bm
			wl.position = Vector3(-0.22, 0.0, 0.0)
			wl_piv.add_child(wl)

			var wr_piv := Node3D.new()
			wr_piv.position = Vector3(0.08, 0.02, 0.0)
			b_root.add_child(wr_piv)
			var wr := MeshInstance3D.new()
			wr.mesh = wing_mesh
			wr.material_override = bm
			wr.position = Vector3(0.22, 0.0, 0.0)
			wr_piv.add_child(wr)

			var sc: float = 0.85 + float(i % 3) * 0.15
			b_root.scale = Vector3(sc, sc, sc)
			var is_low: bool = (i % 2 == 0)
			_birds.append({
				"root": b_root,
				"wl": wl_piv,
				"wr": wr_piv,
				"rad": (10.5 + float(i % 3) * 2.0) if is_low else (6.5 + float(i % 3) * 1.8),
				"spd": (0.28 + float(i % 4) * 0.06) * (1.0 if (i % 2 == 0) else -1.0),
				"ang": TAU * float(i) / 8.0,
				"y_base": (-0.55 + float(i % 3) * 0.55) if is_low else (2.4 + float(i % 3) * 0.75),
				"bob_amp": 0.32 + float(i % 3) * 0.10,
				"flap_spd": 7.5 + float(i % 4) * 1.1,
				"phase": float(i) * 0.9,
			})

	func _spawn_motes() -> void:
		var gold_m := _pbr(Color(0.98, 0.84, 0.34), 0.24, 0.72)
		var pearl_m := _pbr(Color(0.76, 0.93, 1.0), 0.22, 0.20)
		var mote_mesh := SphereMesh.new()
		mote_mesh.radius = 0.085
		mote_mesh.height = 0.17
		mote_mesh.radial_segments = 8
		mote_mesh.rings = 4

		for i in range(24):
			var mi := MeshInstance3D.new()
			mi.mesh = mote_mesh
			mi.material_override = gold_m if (i % 2 == 0) else pearl_m
			var ang: float = TAU * float(i) / 24.0 + float(i % 5) * 0.23
			var rad: float = 2.8 + float(i % 6) * 1.85
			var px: float = cos(ang) * rad
			var pz: float = sin(ang) * rad
			var y_min: float = -1.2
			var y_max: float = 4.2
			var py: float = lerpf(y_min, y_max, fmod(float(i) * 0.37, 1.0))
			mi.position = Vector3(px, py, pz)
			add_child(mi)
			_motes.append({
				"node": mi,
				"x": px,
				"z": pz,
				"y_min": y_min,
				"y_max": y_max,
				"spd": 0.38 + float(i % 5) * 0.10,
				"drift": 0.28 + float(i % 3) * 0.12,
				"phase": float(i) * 0.7,
			})

	func _process(delta: float) -> void:
		_t += delta
		for cv in _clouds:
			var cd: Dictionary = cv as Dictionary
			var a: float = float(cd["ang"]) + _t * float(cd["spd"])
			var r: float = float(cd["rad"])
			var n: Node3D = cd["node"] as Node3D
			n.position = Vector3(cos(a) * r, float(cd["y_base"]) + sin(_t * 0.6 + float(cd["phase"])) * 0.18, sin(a) * r)
			n.rotation.y = -a

		for bv in _birds:
			var bd: Dictionary = bv as Dictionary
			var spd: float = float(bd["spd"])
			var a: float = float(bd["ang"]) + _t * spd
			var r: float = float(bd["rad"])
			var ph: float = float(bd["phase"])
			var n: Node3D = bd["root"] as Node3D
			var nx: float = cos(a) * r
			var nz: float = sin(a) * r
			var ny: float = float(bd["y_base"]) + sin(_t * 1.8 + ph) * float(bd["bob_amp"])
			n.position = Vector3(nx, ny, nz)
			# Arahkan kepala burung sesuai arah terbang tangensial
			var tx: float = -sin(a) * (1.0 if spd >= 0.0 else -1.0)
			var tz: float = cos(a) * (1.0 if spd >= 0.0 else -1.0)
			n.rotation.y = atan2(tx, tz)
			var flap: float = sin(_t * float(bd["flap_spd"]) + ph) * 0.62
			(bd["wl"] as Node3D).rotation.z = flap
			(bd["wr"] as Node3D).rotation.z = -flap

		for mv in _motes:
			var md: Dictionary = mv as Dictionary
			var n: Node3D = md["node"] as Node3D
			var y_min: float = float(md["y_min"])
			var y_max: float = float(md["y_max"])
			var ny: float = n.position.y + delta * float(md["spd"])
			if ny > y_max:
				ny = y_min
			var ph: float = float(md["phase"])
			var dr: float = float(md["drift"])
			n.position = Vector3(
				float(md["x"]) + sin(_t * 1.1 + ph) * dr,
				ny,
				float(md["z"]) + cos(_t * 0.9 + ph) * dr
			)
			var pulse: float = 0.72 + 0.35 * sin(_t * 2.4 + ph)
			n.scale = Vector3(pulse, pulse, pulse)


# ---------------------------------------------------------------- ANIMASI OBJEK PUSAT (semua map)
class CenterLifeController extends Node3D:
	var _t: float = 0.0
	var _anims: Array = []   # {kind, node, ...}
	var _style: String = ""
	var _root: Node3D = null
	var _crown: Node3D = null
	var _ch: float = 0.0
	var _c1: Color = Color.WHITE
	var _c2: Color = Color.WHITE
	var _c3: Color = Color.WHITE

	func setup(style: String, root: Node3D, crown: Node3D, center_h: float, c_trim: Color, c_crown: Color, c_star: Color) -> void:
		_style = style
		_root = root
		_crown = crown
		_ch = center_h
		_c1 = c_trim
		_c2 = c_crown
		_c3 = c_star

	static func _max_y(n: Node3D, xf: Transform3D) -> float:
		var best: float = -1000.0
		for ch in n.get_children():
			if not (ch is Node3D):
				continue
			var c3 := ch as Node3D
			var cx: Transform3D = xf * c3.transform
			if c3 is MeshInstance3D and (c3 as MeshInstance3D).mesh != null:
				var bb: AABB = cx * (c3 as MeshInstance3D).mesh.get_aabb()
				best = maxf(best, bb.end.y)
			best = maxf(best, _max_y(c3, cx))
		return best

	func _top_of(n: Node3D) -> Vector3:
		if n == null:
			return Vector3(0.0, _ch + 1.2, 0.0)
		var y: float = _max_y(n, n.transform)
		if y < -999.0:
			y = n.position.y + 1.0
		return Vector3(n.position.x, y, n.position.z)

	func _ramp(cols: Array, offs: Array) -> Gradient:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array(offs)
		g.colors = PackedColorArray(cols)
		return g

	func _emit(pos: Vector3, amount: int, life: float, vel: Vector2, spread: float, grav: Vector3, size: Vector2, cols: Array, offs: Array, grow: float = 1.0, glow: bool = false, shape_r: float = 0.0, mesh_kind: String = "sphere") -> CPUParticles3D:
		var pt := CPUParticles3D.new()
		pt.position = pos
		pt.amount = amount
		pt.lifetime = life
		pt.preprocess = life
		pt.local_coords = false
		pt.direction = Vector3(0.0, 1.0, 0.0)
		pt.spread = spread
		pt.initial_velocity_min = vel.x
		pt.initial_velocity_max = vel.y
		pt.gravity = grav
		pt.scale_amount_min = size.x
		pt.scale_amount_max = size.y
		if shape_r > 0.0:
			pt.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			pt.emission_sphere_radius = shape_r
		if absf(grow - 1.0) > 0.01:
			var cv := Curve.new()
			cv.add_point(Vector2(0.0, 1.0 if grow > 1.0 else 1.0))
			cv.add_point(Vector2(1.0, grow))
			pt.scale_amount_curve = cv
		pt.color_ramp = _ramp(cols, offs)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.albedo_color = Color(1, 1, 1, 1)
		if not glow:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		else:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		if mesh_kind == "quad":
			var qm := QuadMesh.new()
			qm.size = Vector2(0.14, 0.14)
			qm.material = mat
			mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			pt.mesh = qm
		else:
			var sm := SphereMesh.new()
			sm.radius = 0.1
			sm.height = 0.2
			sm.radial_segments = 6
			sm.rings = 3
			sm.material = mat
			pt.mesh = sm
		add_child(pt)
		return pt

	func _smoke(pos: Vector3, col: Color, amount: int = 12, size: float = 0.8) -> void:
		_emit(pos, amount, 3.8, Vector2(0.28, 0.5), 14.0, Vector3(0.08, 0.06, 0.0), Vector2(size * 0.7, size), [Color(col.r, col.g, col.b, 0.0), Color(col.r, col.g, col.b, 0.5), Color(col.r, col.g, col.b, 0.0)], [0.0, 0.25, 1.0], 2.2)

	func _sparkle(pos: Vector3, col: Color, amount: int = 16, radius: float = 1.0, up: float = 0.3, size: float = 0.5) -> void:
		_emit(pos, amount, 2.2, Vector2(up * 0.5, up), 60.0, Vector3(0.0, 0.0, 0.0), Vector2(size * 0.6, size), [Color(col.r, col.g, col.b, 0.0), Color(col.r, col.g, col.b, 1.0), Color(col.r, col.g, col.b, 0.0)], [0.0, 0.4, 1.0], 0.4, true, radius)

	func _fall(pos: Vector3, cols: Array, amount: int, radius: float, size: float = 0.6) -> void:
		var p := _emit(pos, amount, 3.4, Vector2(0.05, 0.2), 180.0, Vector3(0.12, -0.45, 0.05), Vector2(size * 0.7, size), cols, [0.0, 0.2, 0.85, 1.0].slice(0, cols.size()), 1.0, false, radius)
		p.direction = Vector3(0.0, -1.0, 0.0)

	func _ripples(y: float, col: Color, count: int, r0: float, r1: float) -> void:
		for i in range(count):
			var tr := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.96
			tm.outer_radius = 1.0
			tm.rings = 24
			tm.ring_segments = 6
			tr.mesh = tm
			tr.position = Vector3(0.0, y, 0.0)
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(col.r, col.g, col.b, 0.5)
			tr.material_override = m
			add_child(tr)
			_anims.append({"k": "ripple", "n": tr, "m": m, "col": col, "ph": float(i) / float(count), "r0": r0, "r1": r1, "per": 3.0})

	func _ready() -> void:
		var top := Vector3(0.0, _ch + 1.2, 0.0)
		var node: Node3D = null
		match _style:
			"stupa":
				node = _root.get_node_or_null("CenterStupa") as Node3D
				top = _top_of(node)
				_smoke(top, Color(0.9, 0.88, 0.84), 10, 0.55)
				_sparkle(top + Vector3(0, -0.4, 0), Color(1.0, 0.82, 0.34), 12, 0.9, 0.25, 0.35)
			"rumah_adat":
				node = _root.get_node_or_null("CenterRumahAdat") as Node3D
				top = _top_of(node)
				_smoke(top + Vector3(0.25, -0.15, 0.0), Color(0.82, 0.78, 0.74), 9, 0.5)
				_sparkle(Vector3(0, _ch + 0.9, 0), Color(1.0, 0.86, 0.42), 12, 1.1, 0.15, 0.3)
			"saung":
				node = _root.get_node_or_null("CenterSaung") as Node3D
				top = _top_of(node)
				_anims.append({"k": "sway", "n": node, "amp": 1.3, "spd": 1.1, "ph": 0.0})
				_fall(top + Vector3(0, 0.6, 0), [Color(1.0, 0.9, 0.4, 0.0), Color(1.0, 0.88, 0.36, 0.9), Color(1.0, 0.8, 0.3, 0.6), Color(1.0, 0.8, 0.3, 0.0)], 12, 1.6, 0.4)
			"monas":
				node = _root.get_node_or_null("CenterMonas") as Node3D
				top = _top_of(node)
				_emit(top + Vector3(0, -0.05, 0), 14, 0.9, Vector2(0.35, 0.7), 14.0, Vector3(0, 0.2, 0), Vector2(0.6, 1.0), [Color(1.0, 0.95, 0.5, 0.0), Color(1.0, 0.72, 0.2, 0.95), Color(1.0, 0.3, 0.05, 0.0)], [0.0, 0.3, 1.0], 0.3, true)
				_sparkle(top, Color(1.0, 0.9, 0.5), 8, 0.4, 0.4, 0.3)
			"lantern_pavilion":
				node = _root.get_node_or_null("CenterLanternPavilion") as Node3D
				_anims.append({"k": "bob", "n": node, "amp": 0.035, "spd": 1.5, "ph": 0.0})
				_anims.append({"k": "sway", "n": node, "amp": 1.4, "spd": 1.2, "ph": 0.6})
				_ripples(_ch + 0.04, Color(0.8, 0.95, 1.0), 3, 1.1, 3.0)
			"pagoda":
				node = _root.get_node_or_null("CenterPagoda") as Node3D
				top = _top_of(node)
				_anims.append({"k": "sway", "n": node, "amp": 0.7, "spd": 0.8, "ph": 0.0})
				_fall(top + Vector3(0, 0.3, 0), [Color(1.0, 0.72, 0.86, 0.0), Color(1.0, 0.72, 0.86, 1.0), Color(1.0, 0.8, 0.9, 0.8), Color(1.0, 0.8, 0.9, 0.0)], 16, 1.5, 0.5)
			"karst_tower":
				node = _root.get_node_or_null("CenterKarstTower") as Node3D
				top = _top_of(node)
				_emit(Vector3(0, _ch + 0.35, 0), 12, 4.5, Vector2(0.12, 0.25), 90.0, Vector3(0.05, 0.02, 0.0), Vector2(1.0, 1.5), [Color(1, 1, 1, 0.0), Color(0.96, 1.0, 1.0, 0.32), Color(1, 1, 1, 0.0)], [0.0, 0.35, 1.0], 1.8, false, 1.2)
				_ripples(_ch + 0.04, Color(0.7, 1.0, 0.95), 2, 1.3, 3.2)
			"giant_mushroom":
				node = _root.get_node_or_null("CenterGiantMushroom") as Node3D
				top = _top_of(node)
				_anims.append({"k": "breath", "n": node, "amp": 0.025, "spd": 1.6, "ph": 0.0})
				_sparkle(top, Color(0.45, 1.0, 0.9), 18, 0.9, 0.45, 0.4)
			"crown":
				top = _top_of(_crown)
				_sparkle(top + Vector3(0, 0.1, 0), _c2, 22, 1.0, 0.35, 0.45)
				_fall(top + Vector3(0, 1.1, 0), [Color(1.0, 0.86, 0.3, 0.0), Color(1.0, 0.86, 0.3, 1.0), Color(1.0, 0.76, 0.2, 0.8), Color(1.0, 0.76, 0.2, 0.0)], 10, 1.0, 0.35)
			"ice_crystal":
				top = _top_of(_crown)
				_sparkle(top, Color(0.8, 0.97, 1.0), 20, 1.0, 0.3, 0.45)
				_sparkle(Vector3(0, _ch + 0.6, 0), Color(0.6, 0.9, 1.0), 12, 1.3, 0.15, 0.3)
			"magic_crystal":
				top = _top_of(_crown)
				_sparkle(top, Color(0.8, 0.5, 1.0), 20, 0.9, 0.5, 0.4)
				var rune := MeshInstance3D.new()
				var rt := TorusMesh.new()
				rt.inner_radius = 0.82
				rt.outer_radius = 0.88
				rune.mesh = rt
				rune.position = Vector3(0.0, _ch + 0.92, 0.0)
				var rm := StandardMaterial3D.new()
				rm.albedo_color = Color(0.8, 0.5, 1.0)
				rm.emission_enabled = true
				rm.emission = Color(0.8, 0.5, 1.0)
				rm.emission_energy_multiplier = 1.6
				rune.material_override = rm
				add_child(rune)
				_anims.append({"k": "spin", "n": rune, "spd": 1.4, "tilt": 0.35})
			"dragon_coil":
				top = _top_of(_crown)
				_anims.append({"k": "breath", "n": _crown, "amp": 0.03, "spd": 1.9, "ph": 0.0})
				_emit(top, 12, 1.1, Vector2(0.5, 0.9), 12.0, Vector3(0, 0.3, 0), Vector2(0.5, 0.9), [Color(1.0, 0.9, 0.4, 0.0), Color(1.0, 0.55, 0.12, 0.9), Color(0.5, 0.1, 0.05, 0.0)], [0.0, 0.3, 1.0], 0.3, true)
			"pearl_shell":
				top = _top_of(_crown)
				_emit(Vector3(0, _ch + 0.9, 0), 14, 3.0, Vector2(0.35, 0.6), 22.0, Vector3(0, 0.05, 0), Vector2(0.4, 0.8), [Color(0.8, 0.96, 1.0, 0.0), Color(0.85, 0.97, 1.0, 0.7), Color(0.9, 1.0, 1.0, 0.0)], [0.0, 0.3, 1.0], 0.6, false, 0.5)
				_sparkle(top, Color(1.0, 0.92, 0.96), 10, 0.5, 0.2, 0.3)
			"tesla_coil":
				top = _top_of(_crown)
				for i in range(5):
					var arc := MeshInstance3D.new()
					var bm := BoxMesh.new()
					bm.size = Vector3(0.035, 1.1, 0.035)
					arc.mesh = bm
					var am := StandardMaterial3D.new()
					am.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					am.albedo_color = Color(0.7, 0.98, 1.0)
					arc.material_override = am
					var ang: float = TAU * float(i) / 5.0
					arc.position = top + Vector3(cos(ang) * 0.45, -0.25, sin(ang) * 0.45)
					arc.rotation = Vector3(sin(ang) * 0.9, 0.0, -cos(ang) * 0.9)
					arc.visible = false
					add_child(arc)
					_anims.append({"k": "arc", "n": arc, "next": randf() * 1.5, "on": false})
				_sparkle(top, Color(0.6, 0.97, 1.0), 14, 0.5, 0.4, 0.3)
				_smoke(Vector3(0.9, _ch + 0.4, 0.0), Color(0.9, 0.92, 0.95), 8, 0.4)
			"blackhole":
				var pr := _emit(Vector3(0, _ch + 0.3, 0), 36, 2.4, Vector2(0.0, 0.0), 180.0, Vector3.ZERO, Vector2(0.4, 0.7), [Color(_c1.r, _c1.g, _c1.b, 0.0), Color(_c1.r, _c1.g, _c1.b, 1.0), Color(_c2.r, _c2.g, _c2.b, 0.0)], [0.0, 0.4, 1.0], 0.2, true, 2.4)
				pr.radial_accel_min = -1.0
				pr.radial_accel_max = -1.6
				pr.tangential_accel_min = 1.0
				pr.tangential_accel_max = 1.8
			"lollipop":
				top = _top_of(_crown)
				_fall(top + Vector3(0, 0.9, 0), [Color(1.0, 0.5, 0.8, 0.0), Color(1.0, 0.55, 0.85, 1.0), Color(1.0, 0.9, 0.4, 0.9), Color(0.5, 0.9, 1.0, 0.0)], 18, 1.4, 0.5)
				_sparkle(top, Color(1.0, 0.95, 0.6), 10, 0.6, 0.3, 0.35)
			"sky_tower":
				top = _top_of(_crown)
				_sparkle(top, Color(1.0, 0.92, 0.6), 14, 0.7, 0.3, 0.35)
		set_process(not _anims.is_empty())

	func _process(delta: float) -> void:
		_t += delta
		for a in _anims:
			var n: Node3D = a.get("n", null) as Node3D
			if n == null or not is_instance_valid(n):
				continue
			match String(a["k"]):
				"sway":
					n.rotation.z = deg_to_rad(float(a["amp"]) * sin(_t * float(a["spd"]) + float(a["ph"])))
					n.rotation.x = deg_to_rad(float(a["amp"]) * 0.6 * cos(_t * float(a["spd"]) * 0.8 + float(a["ph"])))
				"bob":
					if not a.has("y0"):
						a["y0"] = n.position.y
					n.position.y = float(a["y0"]) + float(a["amp"]) * sin(_t * float(a["spd"]) + float(a["ph"]))
				"breath":
					n.scale = Vector3.ONE * (1.0 + float(a["amp"]) * sin(_t * float(a["spd"]) + float(a["ph"])))
				"spin":
					n.rotation.y += delta * float(a["spd"])
					n.rotation.x = float(a["tilt"])
				"ripple":
					var k: float = fposmod(_t / float(a["per"]) + float(a["ph"]), 1.0)
					var r: float = lerpf(float(a["r0"]), float(a["r1"]), k)
					n.scale = Vector3(r, 1.0, r)
					var col: Color = a["col"] as Color
					(a["m"] as StandardMaterial3D).albedo_color = Color(col.r, col.g, col.b, 0.5 * (1.0 - k))
				"arc":
					if _t >= float(a["next"]):
						var on: bool = not bool(a["on"])
						a["on"] = on
						n.visible = on
						a["next"] = _t + (randf_range(0.04, 0.12) if on else randf_range(0.25, 1.1))
