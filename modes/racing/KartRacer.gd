extends Node3D
# Pembalap Kart Arcade ala CTR dengan Suspensi 3D Dinamis:
#   - Model 3D Kart low-poly + karakter buddy.glb + 4 shock absorber + roda depan berbelok
#   - Suspensi pegas-damper: body roll saat belok/drift, pitch squat saat gas/boost, nose-dive saat rem, getaran jalan & pantulan mendarat
#   - Kemudi progresif halus (tidak terlalu sensitif) + Hop & Power Slide Drift 3-tier Mini-Turbo
#   - 6 Item CTR: Turbo Boost, Homing Missile, Triple Missile, Energy Shield, Rear Bomb, Shockwave

const BuddyModel: PackedScene = preload("res://assets/models/buddy.glb")
const TeamColors = preload("res://scripts/TeamColors.gd")

const MAX_SPEED: float = 34.0
const BOOST_BONUS: float = 15.5
const ACCEL: float = 28.0
const BRAKE_DECEL: float = 36.0
const TURN_RATE: float = 1.78
const DRIFT_TURN_BONUS: float = 1.32

# S10: kelas mobil — pengali statistik terhadap konstanta di atas. bars = [kecepatan, akselerasi, kelincahan, ketahanan] (1-5, untuk lobi)
const CLASS_ORDER: Array = ["speedster", "drifter", "heavy", "hover", "buggy", "muscle", "formula", "truck", "retro"]
const CLASSES: Dictionary = {
	"speedster": {"name": "SPEEDSTER", "desc": "Paling kencang, belok berat", "speed": 1.07, "accel": 0.95, "turn": 0.86, "drift": 1.0, "offroad": 0.64, "spin": 1.0, "steer_lerp": 1.0, "bars": [5, 3, 2, 3]},
	"drifter": {"name": "DRIFTER", "desc": "Drift kuat, mini-turbo cepat", "speed": 1.0, "accel": 1.0, "turn": 1.0, "drift": 1.45, "offroad": 0.64, "spin": 1.0, "steer_lerp": 1.0, "bars": [3, 3, 4, 3]},
	"heavy": {"name": "HEAVY", "desc": "Tahan serangan, agak lambat", "speed": 0.95, "accel": 0.88, "turn": 0.95, "drift": 1.0, "offroad": 0.7, "spin": 0.5, "steer_lerp": 1.0, "bars": [2, 2, 3, 5]},
	"hover": {"name": "HOVER", "desc": "Melayang licin, lincah di tikungan", "speed": 1.02, "accel": 1.05, "turn": 1.08, "drift": 1.1, "offroad": 0.9, "spin": 1.0, "steer_lerp": 0.65, "bars": [4, 4, 4, 2]},
	"buggy": {"name": "BUGGY", "desc": "Ringan, tahan off-road", "speed": 0.97, "accel": 1.1, "turn": 1.05, "drift": 1.0, "offroad": 0.95, "spin": 1.0, "steer_lerp": 1.0, "bars": [3, 4, 3, 3]},
	"formula": {"name": "FORMULA", "desc": "Open-wheel super cepat, rapuh", "speed": 1.09, "accel": 1.0, "turn": 0.84, "drift": 0.9, "offroad": 0.55, "spin": 1.5, "steer_lerp": 1.0, "bars": [5, 4, 3, 1]},
	"truck": {"name": "MONSTER", "desc": "Roda raksasa, kebal off-road", "speed": 0.93, "accel": 0.92, "turn": 0.9, "drift": 0.85, "offroad": 1.0, "spin": 0.45, "steer_lerp": 1.0, "bars": [2, 3, 2, 5]},
	"retro": {"name": "HOT ROD", "desc": "Klasik, gesit & drift gampang", "speed": 0.99, "accel": 1.2, "turn": 1.12, "drift": 1.25, "offroad": 0.7, "spin": 1.0, "steer_lerp": 1.0, "bars": [3, 4, 4, 3]},
	"muscle": {"name": "MUSCLE", "desc": "Akselerasi dahsyat", "speed": 1.0, "accel": 1.35, "turn": 0.92, "drift": 1.0, "offroad": 0.64, "spin": 0.9, "steer_lerp": 1.0, "bars": [3, 5, 2, 4]},
}

var racer_index: int = 0
var racer_name: String = "KAMU"
var color_idx: int = 0
var kart_class: String = "speedster"
var kart_accessory: String = "acc_none"
var _cs: Dictionary = {}
var is_player: bool = false
var ai_skill: float = 1.0          # easy: 0.88, normal: 0.98, hard: 1.07

var speed: float = 0.0
var yaw: float = 0.0
var steer_input: float = 0.0
var is_drifting: bool = false
var drift_dir: float = 0.0         # -1 kiri, +1 kanan
var drift_charge: float = 0.0      # 0..3 detik (3 tier mini-turbo)
var boost_timer: float = 0.0
var shield_timer: float = 0.0
var spin_timer: float = 0.0
var slip_timer: float = 0.0   # S9: licin kena oli
var hop_y: float = 0.0
var hop_vy: float = 0.0

var held_item: String = ""
var lap: int = 1
var last_seg: int = 0
var max_seg_seen: int = 0
var race_progress: float = 0.0
var finished: bool = false
var finish_time: float = 0.0

var _kart_root: Node3D
var _body_pivot: Node3D            # Pivot chassis + pembalap terpisah dari roda untuk suspensi!
var _wheels: Array = []
var _front_pivots: Array = []      # Pivot roda depan agar ikut berbelok visual
var _flame_l: MeshInstance3D
var _flame_r: MeshInstance3D
var _spark_mat: StandardMaterial3D
var _pennant: Node3D = null
var _smoke_l: CPUParticles3D = null
var _smoke_r: CPUParticles3D = null
var _sparks_l: CPUParticles3D = null
var _sparks_r: CPUParticles3D = null
var _trail_l: CPUParticles3D = null
var _trail_r: CPUParticles3D = null
var _shield_mesh: MeshInstance3D
var _ai_lane: float = 0.0
var _ai_item_cd: float = 2.0
var _pad_cd: float = 0.0
var _ramp_cd: float = 0.0
const NOS_MAX: float = 100.0
const NOS_DRAIN: float = 30.0         # per detik saat tombol petir ditahan (tangki penuh ≈ 3,3 dtk)
const NOS_REFILL: float = 5.0         # isi ulang pasif per detik
const NOS_DRIFT_REFILL: float = 16.0  # tambahan isi ulang per detik saat drift
const NOS_PAD_GAIN: float = 20.0      # R12: isi NOS sekali lewat boost pad
const NOS_BOX_GAIN: float = 15.0      # R12: isi NOS sekali ambil item box
var nos: float = 60.0                 # R10: tangki NOS 0..100
var nos_held: bool = false            # diisi RaceMode tiap frame (tombol petir / tombol N)
var nos_locked: bool = false          # habis: terkunci sampai terisi >= 25
var item_roulette: float = 0.0   # R3: >0 = slot item sedang berputar (belum bisa dipakai)
var _base_g: Node3D = null          # R11: seluruh bodi dasar kart (disembunyikan oleh kelas dengan bodi sendiri)
var _spoiler_g: Node3D = null
var _hoop_g: Node3D = null
var _kmats: Dictionary = {}
var time_slow: float = 0.0       # R5: >0 = waktu dilambatkan lawan (kecepatan & akselerasi turun)

# State fisika suspensi pegas-damper
var _susp_y: float = 0.0
var _susp_vy: float = 0.0
var _pitch_ang: float = 0.0
var _ground_y: float = 0.0        # tinggi permukaan jalan di bawah kart (trek 3D)
var _ground_init: bool = false
var _slope_now: float = 0.0       # kemiringan jalan (+ = menanjak)
var _roll_ang: float = 0.0
var _road_t: float = 0.0
var _last_throttle: float = 0.0
var _last_braking: bool = false
var _is_offroad: bool = false
var _was_in_air: bool = false

func setup_racer(idx: int, rname: String, cidx: int, player_flag: bool, skill: float, start_info: Dictionary) -> void:
	racer_index = idx
	racer_name = rname
	color_idx = cidx
	is_player = player_flag
	_cs = CLASSES.get(kart_class, CLASSES["speedster"])
	ai_skill = skill
	global_position = start_info["pos"]
	yaw = float(start_info["yaw"])
	rotation.y = yaw
	last_seg = int(start_info.get("seg", 0))
	max_seg_seen = 0
	lap = 1
	race_progress = 0.0
	finished = false
	_ai_lane = randf_range(-4.0, 4.0)
	_build_kart_visual()

func _kbox(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _kcyl(parent: Node3D, top: float, bottom: float, h: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, seg: int = 10) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top
	cm.bottom_radius = bottom
	cm.height = h
	cm.radial_segments = seg
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi

# emitter partikel kecil untuk asap drift / debu / percikan / jejak turbo
func _make_fx(parent: Node3D, pos: Vector3, size: float, life: float, amount: int, grav: Vector3, vmin: float, vmax: float, spread: float, dir_v: Vector3, fade: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.emitting = false
	p.direction = dir_v
	p.spread = spread
	p.gravity = grav
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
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
	if fade:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.85))
		g.set_color(1, Color(1, 1, 1, 0.0))
		p.color_ramp = g
	parent.add_child(p)
	return p

# S10: variasi bodi per kelas (ditambahkan di atas bodi dasar)
func _class_visual(body_mat: Material, trim_mat: Material, dark_mat: Material, rim_mat: Material, chrome_mat: Material) -> void:
	var b: Node3D = _body_pivot
	match kart_class:
		"speedster":
			b.scale = Vector3(0.94, 0.94, 1.12)
			_kbox(b, Vector3(0.46, 0.12, 1.1), Vector3(0, 0.40, 2.25), body_mat, Vector3(4, 0, 0))
			for sx in [-0.5, 0.5]:
				_kbox(b, Vector3(0.05, 0.30, 0.8), Vector3(sx, 0.62, -1.0), rim_mat, Vector3(0, 0, sx * 28.0))
		"drifter":
			b.scale = Vector3(1.08, 0.9, 1.0)
			_spoiler_g.scale = Vector3(1.05, 1.3, 1.0)   # sayap GT lebih tinggi
			for sx in [-1.04, 1.04]:
				_kbox(b, Vector3(0.08, 0.10, 2.6), Vector3(sx, 0.30, 0.0), rim_mat)
				_kbox(b, Vector3(0.20, 0.08, 0.7), Vector3(sx, 0.34, 1.2), trim_mat)
		"heavy":
			b.scale = Vector3(1.14, 1.06, 1.06)
			_spoiler_g.visible = false
			_kbox(b, Vector3(1.95, 0.34, 0.32), Vector3(0, 0.42, 2.05), trim_mat)
			_kbox(b, Vector3(1.95, 0.08, 0.34), Vector3(0, 0.62, 2.05), chrome_mat)
			for sx in [-0.7, 0.7]:
				_kbox(b, Vector3(0.08, 0.08, 1.4), Vector3(sx, 1.58, -0.1), dark_mat)
			_kbox(b, Vector3(1.5, 0.08, 1.4), Vector3(0, 1.64, -0.1), dark_mat)
		"hover":
			_spoiler_g.visible = false
			_hoop_g.visible = false
			_ksph(b, 0.62, Vector3(0, 0.98, -0.05), _kmats["glass"], Vector3(0.95, 0.6, 1.5))   # kanopi gelembung
			for w in _wheels:
				var piv: Node = (w as Node).get_parent()
				if piv is Node3D:
					(piv as Node3D).visible = false
			for sx in [-0.88, 0.88]:
				for sz in [-1.0, 1.0]:
					var pad := MeshInstance3D.new()
					var cm := CylinderMesh.new()
					cm.top_radius = 0.40
					cm.bottom_radius = 0.34
					cm.height = 0.10
					cm.radial_segments = 14
					pad.mesh = cm
					pad.material_override = rim_mat
					pad.position = Vector3(sx, 0.16, sz)
					_kart_root.add_child(pad)
		"buggy":
			_spoiler_g.visible = false
			_hoop_g.visible = false
			for w in _wheels:
				var piv2: Node = (w as Node).get_parent()
				if piv2 is Node3D:
					(piv2 as Node3D).scale = Vector3(1.28, 1.28, 1.28)
			for sx in [-0.62, 0.62]:
				_kbox(b, Vector3(0.07, 0.9, 0.07), Vector3(sx, 1.15, 0.4), chrome_mat, Vector3(-12, 0, 0))
				_kbox(b, Vector3(0.07, 0.9, 0.07), Vector3(sx, 1.15, -0.6), chrome_mat, Vector3(8, 0, 0))
			_kbox(b, Vector3(1.3, 0.07, 1.0), Vector3(0, 1.62, -0.1), chrome_mat)
		"muscle":
			b.scale = Vector3(1.0, 1.0, 1.08)
			_spoiler_g.scale = Vector3(0.9, 0.5, 0.8)   # ducktail rendah
			_spoiler_g.position = Vector3(0, 0.35, -0.15)
			for sx in [-0.2, 0.2]:
				_kbox(b, Vector3(0.14, 0.03, 1.2), Vector3(sx, 0.83, 1.0), trim_mat, Vector3(9, 0, 0))
				_kbox(b, Vector3(0.14, 0.03, 0.8), Vector3(sx, 0.935, -1.0), trim_mat)
			_kbox(b, Vector3(0.7, 0.26, 0.6), Vector3(0, 0.95, 0.85), dark_mat)
		"formula":
			_alt_formula()
		"truck":
			_alt_truck()
		"retro":
			_alt_retro()
	_apply_livery()
	_apply_accessory()

func _apply_accessory() -> void:
	if kart_accessory == "" or kart_accessory == "acc_none" or _body_pivot == null:
		return
	var b: Node3D = _body_pivot
	if kart_accessory == "acc_gt_wing":
		var carbon := StandardMaterial3D.new()
		carbon.albedo_color = Color(0.10, 0.12, 0.16)
		carbon.metallic = 0.55
		carbon.roughness = 0.28
		var accent := StandardMaterial3D.new()
		accent.albedo_color = Color(1.0, 0.78, 0.14)
		accent.emission_enabled = true
		accent.emission = Color(1.0, 0.74, 0.12)
		accent.emission_energy_multiplier = 0.9
		_kbox(b, Vector3(1.85, 0.08, 0.44), Vector3(0, 1.38, -1.28), carbon, Vector3(-12, 0, 0))
		for sx in [-0.44, 0.44]:
			_kbox(b, Vector3(0.08, 0.56, 0.22), Vector3(sx, 1.08, -1.20), carbon)
		for sx in [-0.94, 0.94]:
			_kbox(b, Vector3(0.06, 0.34, 0.54), Vector3(sx, 1.36, -1.28), accent)
	elif kart_accessory == "acc_neon_glow":
		var neon := StandardMaterial3D.new()
		neon.albedo_color = Color(0.16, 0.92, 1.0)
		neon.emission_enabled = true
		neon.emission = Color(0.16, 0.92, 1.0)
		neon.emission_energy_multiplier = 2.4
		for sx in [-0.82, 0.82]:
			_kbox(b, Vector3(0.10, 0.07, 1.85), Vector3(sx, 0.20, 0.0), neon)
		_kbox(b, Vector3(1.55, 0.07, 0.10), Vector3(0, 0.20, 1.02), neon)
		_kbox(b, Vector3(1.55, 0.07, 0.10), Vector3(0, 0.20, -1.02), neon)
	elif kart_accessory == "acc_gold_rims":
		var gold := StandardMaterial3D.new()
		gold.albedo_color = Color(1.0, 0.82, 0.22)
		gold.metallic = 0.92
		gold.roughness = 0.18
		for w in _wheels:
			if w is Node3D:
				_kcyl(w as Node3D, 0.20, 0.20, 0.46, Vector3.ZERO, gold, Vector3(0, 0, 90), 10)
	elif kart_accessory == "acc_twin_turbo":
		var chrome := StandardMaterial3D.new()
		chrome.albedo_color = Color(0.84, 0.88, 0.94)
		chrome.metallic = 0.9
		chrome.roughness = 0.16
		var flame := StandardMaterial3D.new()
		flame.albedo_color = Color(0.24, 0.84, 1.0)
		flame.emission_enabled = true
		flame.emission = Color(0.20, 0.78, 1.0)
		flame.emission_energy_multiplier = 2.6
		for sx in [-0.34, 0.34]:
			_kcyl(b, 0.11, 0.13, 0.72, Vector3(sx, 0.56, -1.36), chrome, Vector3(82, 0, 0), 8)
			_ksph(b, 0.12, Vector3(sx, 0.62, -1.72), flame, Vector3(0.9, 0.9, 1.7))

# ================================================================= R11: model mobil lebih variatif
# bodi lengkap alternatif (base kart disembunyikan): FORMULA (open-wheel), MONSTER (truk raksasa), HOT ROD (klasik)
func _ksph(parent: Node3D, r: float, pos: Vector3, mat: Material, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	mi.position = pos
	mi.scale = scl
	mi.material_override = mat
	parent.add_child(mi)
	return mi

# posisi/ukuran roda per kelas: x & z depan-belakang, skala (x = lebar ban), tinggi pusat roda
func _set_wheels(fx: float, rx: float, fz: float, rz: float, sf: Vector3, sr: Vector3, fy: float, ry: float) -> void:
	var specs: Array = [[-fx, fz, sf, fy], [fx, fz, sf, fy], [-rx, rz, sr, ry], [rx, rz, sr, ry]]
	for i in range(mini(_wheels.size(), 4)):
		var spin: Node3D = _wheels[i]
		var piv: Node3D = spin.get_parent() as Node3D
		if piv == null:
			continue
		var sp: Array = specs[i]
		piv.position = Vector3(float(sp[0]), float(sp[3]), float(sp[1]))
		spin.scale = sp[2]

# nomor start + antena + panji (dibutuhkan bodi alternatif; panji dianimasikan oleh _update_visuals)
func _alt_common(g: Node3D, num_pos: Vector3, ant_pos: Vector3) -> void:
	var chrome: Material = _kmats["chrome"]
	var rim: Material = _kmats["rim"]
	var num := Label3D.new()
	num.text = str(racer_index + 1)
	num.font_size = 46
	num.outline_size = 8
	num.modulate = Color(1, 1, 1)
	num.position = num_pos
	num.rotation_degrees = Vector3(-90, 0, 0)
	num.pixel_size = 0.006
	g.add_child(num)
	_kcyl(g, 0.015, 0.02, 1.2, ant_pos, chrome, Vector3.ZERO, 5)
	_pennant = Node3D.new()
	_pennant.position = ant_pos + Vector3(0, 0.52, 0)
	g.add_child(_pennant)
	_kbox(_pennant, Vector3(0.03, 0.22, 0.60), Vector3(0, 0, -0.30), rim)

func _seat_pos() -> Vector3:
	match kart_class:
		"formula":
			return Vector3(0, 0.50, -0.05)
		"truck":
			return Vector3(0, 1.12, 0.12)
		"retro":
			return Vector3(0, 0.56, -0.32)
	return Vector3(0, 0.56, -0.05)

func _alt_formula() -> void:
	_base_g.visible = false
	var body: Material = _kmats["body"]
	var trim: Material = _kmats["trim"]
	var dark: Material = _kmats["dark"]
	var rim: Material = _kmats["rim"]
	var chrome: Material = _kmats["chrome"]
	var tail: Material = _kmats["tail"]
	var under: Material = _kmats["under"]
	var g := Node3D.new()
	_body_pivot.add_child(g)
	_kbox(g, Vector3(1.1, 0.02, 3.4), Vector3(0, 0.18, 0.2), under)
	# monokok ramping + hidung runcing
	_kbox(g, Vector3(0.62, 0.30, 2.6), Vector3(0, 0.50, 0.0), body)
	_kcyl(g, 0.06, 0.32, 1.5, Vector3(0, 0.46, 1.95), body, Vector3(90, 0, 0), 10)
	_kbox(g, Vector3(0.5, 0.06, 0.9), Vector3(0, 0.67, -0.1), dark)
	# halo pelindung kepala
	for sx in [-0.26, 0.26]:
		_kbox(g, Vector3(0.05, 0.34, 0.05), Vector3(sx, 0.82, 0.28), chrome, Vector3(-30, 0, 0))
	_kbox(g, Vector3(0.6, 0.05, 0.05), Vector3(0, 0.98, 0.45), chrome)
	_kbox(g, Vector3(0.06, 0.36, 0.06), Vector3(0, 0.90, -0.45), chrome)
	# sidepod + inlet
	for sx in [-0.62, 0.62]:
		_kbox(g, Vector3(0.52, 0.30, 1.5), Vector3(sx, 0.46, -0.25), trim)
		_kbox(g, Vector3(0.34, 0.16, 0.06), Vector3(sx, 0.56, 0.52), dark)
	# engine cover + sirip hiu + airbox
	_kbox(g, Vector3(0.46, 0.50, 1.1), Vector3(0, 0.78, -0.95), body)
	_kbox(g, Vector3(0.05, 0.55, 1.0), Vector3(0, 1.12, -1.15), trim)
	_kbox(g, Vector3(0.30, 0.26, 0.12), Vector3(0, 0.98, -0.38), dark)
	# sayap depan 2 elemen + endplate
	_kbox(g, Vector3(2.1, 0.05, 0.55), Vector3(0, 0.30, 2.55), trim)
	_kbox(g, Vector3(2.1, 0.04, 0.30), Vector3(0, 0.38, 2.42), rim)
	for sx in [-1.05, 1.05]:
		_kbox(g, Vector3(0.05, 0.22, 0.7), Vector3(sx, 0.38, 2.5), body)
	# sayap belakang tinggi + pylon + diffuser
	_kbox(g, Vector3(1.6, 0.07, 0.55), Vector3(0, 1.30, -1.55), trim)
	_kbox(g, Vector3(1.6, 0.04, 0.20), Vector3(0, 1.40, -1.48), rim)
	for sx in [-0.8, 0.8]:
		_kbox(g, Vector3(0.05, 0.5, 0.7), Vector3(sx, 1.18, -1.55), body)
	_kbox(g, Vector3(0.12, 0.6, 0.2), Vector3(0, 0.95, -1.45), dark)
	_kbox(g, Vector3(1.1, 0.10, 0.5), Vector3(0, 0.28, -1.55), dark, Vector3(-14, 0, 0))
	_kbox(g, Vector3(0.3, 0.08, 0.05), Vector3(0, 0.62, -1.50), tail)
	_alt_common(g, Vector3(0, 0.66, 1.15), Vector3(0.0, 1.5, -1.2))
	# roda terbuka: jejak lebar, ban lebar
	_set_wheels(1.22, 1.26, 1.15, -0.95, Vector3(1.35, 1.05, 1.05), Vector3(1.5, 1.2, 1.2), 0.42, 0.48)

func _alt_truck() -> void:
	_base_g.visible = false
	var body: Material = _kmats["body"]
	var trim: Material = _kmats["trim"]
	var dark: Material = _kmats["dark"]
	var rim: Material = _kmats["rim"]
	var chrome: Material = _kmats["chrome"]
	var glass: Material = _kmats["glass"]
	var head: Material = _kmats["head"]
	var tail: Material = _kmats["tail"]
	var under: Material = _kmats["under"]
	var g := Node3D.new()
	g.position = Vector3(0, 0.55, 0)   # bodi terangkat di atas roda raksasa
	_body_pivot.add_child(g)
	_kbox(g, Vector3(1.9, 0.02, 3.2), Vector3(0, -0.20, 0.0), under)
	# sasis + as roda
	_kbox(g, Vector3(1.5, 0.22, 3.1), Vector3(0, 0.30, 0.0), dark)
	_kbox(g, Vector3(2.3, 0.10, 0.14), Vector3(0, 0.05, 1.05), chrome)
	_kbox(g, Vector3(2.3, 0.10, 0.14), Vector3(0, 0.05, -0.95), chrome)
	# kap mesin + gril + bull bar + lampu bulat
	_kbox(g, Vector3(1.45, 0.30, 1.0), Vector3(0, 0.62, 1.35), body)
	_kbox(g, Vector3(1.2, 0.24, 0.06), Vector3(0, 0.60, 1.88), chrome)
	_kbox(g, Vector3(1.5, 0.08, 0.10), Vector3(0, 0.46, 1.98), chrome)
	for sx in [-0.6, 0.6]:
		_kbox(g, Vector3(0.07, 0.34, 0.07), Vector3(sx, 0.56, 1.96), chrome)
		_kcyl(g, 0.12, 0.12, 0.06, Vector3(sx * 0.8, 0.70, 1.90), head, Vector3(90, 0, 0), 12)
	# kabin terbuka (buddy terlihat): dashboard, kaca depan rendah, sandaran, roll bar + lampu atap
	_kbox(g, Vector3(1.4, 0.30, 0.5), Vector3(0, 0.74, 0.78), body)
	_kbox(g, Vector3(1.3, 0.32, 0.06), Vector3(0, 0.98, 0.62), glass, Vector3(-22, 0, 0))
	_kbox(g, Vector3(0.9, 0.55, 0.10), Vector3(0, 0.82, -0.36), dark)
	for sx in [-0.62, 0.62]:
		_kbox(g, Vector3(0.07, 0.95, 0.07), Vector3(sx, 1.05, -0.30), chrome)
	_kbox(g, Vector3(1.3, 0.07, 0.07), Vector3(0, 1.52, -0.30), chrome)
	_kbox(g, Vector3(1.0, 0.12, 0.12), Vector3(0, 1.62, -0.30), head)
	# bak terbuka
	_kbox(g, Vector3(1.5, 0.08, 1.2), Vector3(0, 0.50, -1.0), dark)
	for sx in [-0.75, 0.75]:
		_kbox(g, Vector3(0.08, 0.32, 1.2), Vector3(sx, 0.68, -1.0), body)
	_kbox(g, Vector3(1.5, 0.32, 0.08), Vector3(0, 0.68, -1.6), trim)
	_kbox(g, Vector3(1.2, 0.08, 0.06), Vector3(0, 0.62, -1.66), tail)
	# knalpot tegak kembar
	for sx in [-0.55, 0.55]:
		_kcyl(g, 0.07, 0.09, 1.0, Vector3(sx, 1.05, -0.62), chrome, Vector3.ZERO, 8)
	_alt_common(g, Vector3(0, 0.80, 1.35), Vector3(0.7, 1.5, -1.45))
	# roda raksasa
	_set_wheels(1.18, 1.18, 1.12, -1.0, Vector3(1.25, 1.7, 1.7), Vector3(1.25, 1.7, 1.7), 0.68, 0.68)

func _alt_retro() -> void:
	_base_g.visible = false
	var body: Material = _kmats["body"]
	var trim: Material = _kmats["trim"]
	var dark: Material = _kmats["dark"]
	var chrome: Material = _kmats["chrome"]
	var glass: Material = _kmats["glass"]
	var head: Material = _kmats["head"]
	var tail: Material = _kmats["tail"]
	var under: Material = _kmats["under"]
	var g := Node3D.new()
	_body_pivot.add_child(g)
	_kbox(g, Vector3(1.7, 0.02, 3.2), Vector3(0, 0.18, 0.0), under)
	_kbox(g, Vector3(1.3, 0.18, 2.9), Vector3(0, 0.33, 0.0), dark)
	# kap panjang + supercharger + corong udara
	_kbox(g, Vector3(0.95, 0.34, 1.5), Vector3(0, 0.62, 1.05), body)
	_kbox(g, Vector3(0.5, 0.22, 0.5), Vector3(0, 0.90, 1.0), chrome)
	_kcyl(g, 0.12, 0.16, 0.30, Vector3(0, 1.08, 1.0), dark, Vector3.ZERO, 10)
	# knalpot samping krom
	for sx in [-0.64, 0.64]:
		_kcyl(g, 0.07, 0.07, 1.3, Vector3(sx, 0.40, 0.2), chrome, Vector3(90, 0, 0), 8)
	# kokpit roadster: kaca depan kecil, jok, cowl belakang
	_kbox(g, Vector3(1.0, 0.34, 0.05), Vector3(0, 0.98, 0.12), glass, Vector3(-14, 0, 0))
	_kbox(g, Vector3(0.8, 0.35, 0.5), Vector3(0, 0.62, -0.45), trim)
	_kbox(g, Vector3(1.1, 0.40, 0.5), Vector3(0, 0.72, -0.9), body)
	_kbox(g, Vector3(1.1, 0.20, 0.7), Vector3(0, 0.62, -1.25), body)
	# fender bulat ala hot rod
	for sx in [-1.0, 1.0]:
		_kbox(g, Vector3(0.5, 0.08, 1.0), Vector3(sx, 0.88, 0.94), body)
		_kbox(g, Vector3(0.54, 0.08, 1.08), Vector3(sx * 1.05, 0.92, -0.88), body)
	# gril krom berjeruji + lampu bulat
	_kbox(g, Vector3(0.8, 0.5, 0.08), Vector3(0, 0.60, 1.82), chrome)
	for k in range(5):
		_kbox(g, Vector3(0.02, 0.46, 0.04), Vector3(-0.3 + 0.15 * float(k), 0.60, 1.87), dark)
	for sx in [-0.62, 0.62]:
		_kcyl(g, 0.17, 0.17, 0.12, Vector3(sx, 0.80, 1.74), head, Vector3(90, 0, 0), 12)
		_kcyl(g, 0.21, 0.21, 0.06, Vector3(sx, 0.80, 1.69), chrome, Vector3(90, 0, 0), 12)
	# belakang: lampu bulat + bumper krom
	for sx in [-0.4, 0.4]:
		_kcyl(g, 0.08, 0.08, 0.05, Vector3(sx, 0.66, -1.62), tail, Vector3(90, 0, 0), 10)
	_kbox(g, Vector3(1.3, 0.08, 0.10), Vector3(0, 0.40, -1.66), chrome)
	_alt_common(g, Vector3(0, 0.81, 1.25), Vector3(0.6, 1.2, -1.2))
	_set_wheels(0.98, 1.04, 0.98, -0.9, Vector3(1.0, 1.0, 1.0), Vector3(1.1, 1.12, 1.12), 0.40, 0.45)

# corak livery sisi bodi (varian per nomor start) untuk kelas berbasis kart standar
func _apply_livery() -> void:
	if _base_g == null or not _base_g.visible:
		return
	var rim: Material = _kmats["rim"]
	var trim: Material = _kmats["trim"]
	match racer_index % 4:
		1:
			for sx in [-0.77, 0.77]:
				_kbox(_base_g, Vector3(0.02, 0.10, 1.9), Vector3(sx, 0.62, 0.1), rim)
		2:
			for sx in [-0.77, 0.77]:
				_kbox(_base_g, Vector3(0.02, 0.22, 0.45), Vector3(sx, 0.60, 0.55), trim, Vector3(0, 0, 0))
				_kbox(_base_g, Vector3(0.02, 0.22, 0.45), Vector3(sx, 0.60, -0.15), trim)
		3:
			for sx in [-0.77, 0.77]:
				for k in range(3):
					_kbox(_base_g, Vector3(0.02, 0.14, 0.26), Vector3(sx, 0.60, 0.9 - 0.55 * float(k)), rim)

# R11b: dekal atas bodi (6 gaya) + aksesori (5 pilihan) di atas bodi dasar; pita sisi bodi sudah ditangani _apply_livery(); kelas bodi khusus (formula/truk/hot rod) dilewati
func _apply_decals(vrng: RandomNumberGenerator, body_mat: Material, dark_mat: Material, chrome_mat: Material) -> void:
	if _base_g == null or not _base_g.visible:
		return
	var b: Node3D = _base_g
	var palette: Array = [Color(0.97, 0.97, 1.0), Color(0.08, 0.08, 0.10), Color(1.0, 0.82, 0.15), Color(0.20, 0.90, 1.0),
		Color(1.0, 0.35, 0.70), Color(0.55, 1.0, 0.30), Color(1.0, 0.50, 0.10), Color(0.90, 0.15, 0.15)]
	var sc: Color = palette[vrng.randi() % palette.size()]
	var mc: Color = (body_mat as StandardMaterial3D).albedo_color
	if Vector3(sc.r - mc.r, sc.g - mc.g, sc.b - mc.b).length() < 0.5:
		sc = Color(0.97, 0.97, 1.0) if mc.v < 0.6 else Color(0.08, 0.08, 0.10)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = sc
	sm.roughness = 0.3
	sm.metallic = 0.2
	var sm2 := StandardMaterial3D.new()
	sm2.albedo_color = Color(0.08, 0.08, 0.10) if sc.v > 0.5 else Color(0.97, 0.97, 1.0)
	sm2.roughness = 0.3
	match vrng.randi() % 6:
		0:   # garis balap ganda di kap & penutup mesin
			for sx in [-0.42, 0.42]:
				_kbox(b, Vector3(0.12, 0.03, 1.28), Vector3(sx, 0.80, 0.98), sm, Vector3(9, 0, 0))
				_kbox(b, Vector3(0.12, 0.03, 0.88), Vector3(sx, 0.93, -1.0), sm)
		1:   # dua pita melintang di penutup mesin
			for zz in [-0.74, -1.26]:
				_kbox(b, Vector3(1.10, 0.03, 0.12), Vector3(0, 0.935, zz), sm)
			_kbox(b, Vector3(0.14, 0.03, 1.28), Vector3(0, 0.80, 0.98), sm2, Vector3(9, 0, 0))
		2:   # pita kotak-kotak di moncong
			for i in range(8):
				_kbox(b, Vector3(0.16, 0.03, 0.16), Vector3(-0.56 + 0.16 * float(i), 0.82, 1.45), sm if i % 2 == 0 else sm2, Vector3(9, 0, 0))
				_kbox(b, Vector3(0.16, 0.03, 0.16), Vector3(-0.56 + 0.16 * float(i), 0.80, 1.29), sm2 if i % 2 == 0 else sm, Vector3(9, 0, 0))
		3:   # chevron V di kap
			_kbox(b, Vector3(0.62, 0.03, 0.12), Vector3(-0.30, 0.80, 1.18), sm, Vector3(9, 28, 0))
			_kbox(b, Vector3(0.62, 0.03, 0.12), Vector3(0.30, 0.80, 1.18), sm, Vector3(9, -28, 0))
			_kbox(b, Vector3(0.62, 0.03, 0.12), Vector3(-0.30, 0.80, 0.86), sm, Vector3(9, 28, 0))
			_kbox(b, Vector3(0.62, 0.03, 0.12), Vector3(0.30, 0.80, 0.86), sm, Vector3(9, -28, 0))
		4:   # dua petak warna di kap kiri-kanan
			for sx in [-0.46, 0.46]:
				_kbox(b, Vector3(0.34, 0.03, 0.34), Vector3(sx, 0.80, 0.80), sm, Vector3(9, 0, 0))
				_kbox(b, Vector3(0.16, 0.03, 0.16), Vector3(sx, 0.805, 0.80), sm2, Vector3(9, 0, 0))
		5:   # dua warna: penutup mesin + kap depan
			_kbox(b, Vector3(1.0, 0.03, 0.70), Vector3(0, 0.935, -1.0), sm)
			_kbox(b, Vector3(1.12, 0.03, 0.40), Vector3(0, 0.80, 1.40), sm, Vector3(9, 0, 0))
	# aksesori
	var acc: int = vrng.randi() % 5
	if acc == 1 and (kart_class == "hover" or kart_class == "heavy"):
		acc = 3
	match acc:
		1:   # light bar di atap
			var lm := StandardMaterial3D.new()
			lm.albedo_color = Color(1.0, 0.75, 0.15)
			lm.emission_enabled = true
			lm.emission = Color(1.0, 0.7, 0.1)
			lm.emission_energy_multiplier = 2.2
			_kbox(b, Vector3(0.90, 0.08, 0.10), Vector3(0, 1.58, -0.68), dark_mat)
			for k in range(4):
				_kbox(b, Vector3(0.18, 0.07, 0.12), Vector3(-0.36 + 0.24 * float(k), 1.62, -0.68), lm)
		2:   # bull bar di moncong
			_kbox(b, Vector3(1.30, 0.10, 0.08), Vector3(0, 0.56, 2.05), chrome_mat)
			_kbox(b, Vector3(1.30, 0.10, 0.08), Vector3(0, 0.40, 2.05), chrome_mat)
			for sx in [-0.60, 0.60]:
				_kbox(b, Vector3(0.08, 0.30, 0.08), Vector3(sx, 0.48, 2.05), chrome_mat)
		3:   # knalpot samping
			for sx in [-0.96, 0.96]:
				_kcyl(b, 0.07, 0.08, 1.10, Vector3(sx, 0.52, -0.30), chrome_mat, Vector3(90, 0, 0), 8)
				_kcyl(b, 0.09, 0.09, 0.08, Vector3(sx, 0.52, -0.86), dark_mat, Vector3(90, 0, 0), 8)
		4:   # ducktail + sirip kecil
			_kbox(b, Vector3(1.10, 0.06, 0.34), Vector3(0, 1.02, -1.50), body_mat, Vector3(-14, 0, 0))
			for sx in [-0.42, 0.42]:
				_kbox(b, Vector3(0.05, 0.22, 0.30), Vector3(sx, 1.12, -1.48), body_mat)

func _build_kart_visual() -> void:
	_kart_root = Node3D.new()
	add_child(_kart_root)

	_body_pivot = Node3D.new()
	_kart_root.add_child(_body_pivot)

	var pal: Dictionary = TeamColors.palette(color_idx % TeamColors.NAMES.size())
	var main_col: Color = pal["main"]
	# R11: variasi tampilan per pembalap (deterministik): geser warna lawan + pilih livery & aksesori
	var vrng := RandomNumberGenerator.new()
	vrng.seed = hash("kart_%d_%s_%d" % [racer_index, kart_class, color_idx])
	if not is_player:
		main_col = Color.from_hsv(fposmod(main_col.h + vrng.randf_range(-0.06, 0.06), 1.0),
			clampf(main_col.s * vrng.randf_range(0.85, 1.1), 0.0, 1.0), clampf(main_col.v * vrng.randf_range(0.88, 1.05), 0.0, 1.0))
	var glow_col: Color = pal["glow"]
	var plate_col: Color = pal["plate"]

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = main_col
	body_mat.roughness = 0.20
	body_mat.metallic = 0.55

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = plate_col
	trim_mat.roughness = 0.36
	trim_mat.metallic = 0.30

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.08, 0.09, 0.12)
	dark_mat.roughness = 0.70

	var chrome_mat := StandardMaterial3D.new()
	chrome_mat.albedo_color = Color(0.80, 0.86, 0.94)
	chrome_mat.metallic = 0.85
	chrome_mat.roughness = 0.18

	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = glow_col
	rim_mat.emission_enabled = true
	rim_mat.emission = glow_col
	rim_mat.emission_energy_multiplier = 1.4

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.10, 0.20, 0.32, 0.55)
	glass_mat.metallic = 0.6
	glass_mat.roughness = 0.08
	glass_mat.emission_enabled = true
	glass_mat.emission = glow_col
	glass_mat.emission_energy_multiplier = 0.18
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(1.0, 0.96, 0.80)
	head_mat.emission_enabled = true
	head_mat.emission = Color(1.0, 0.95, 0.75)
	head_mat.emission_energy_multiplier = 2.6

	var tail_mat := StandardMaterial3D.new()
	tail_mat.albedo_color = Color(1.0, 0.10, 0.10)
	tail_mat.emission_enabled = true
	tail_mat.emission = Color(1.0, 0.08, 0.08)
	tail_mat.emission_energy_multiplier = 2.4

	var under_mat := StandardMaterial3D.new()
	under_mat.albedo_color = Color(glow_col.r, glow_col.g, glow_col.b, 0.55)
	under_mat.emission_enabled = true
	under_mat.emission = glow_col
	under_mat.emission_energy_multiplier = 2.0
	under_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	under_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_base_g = Node3D.new()
	_body_pivot.add_child(_base_g)
	_spoiler_g = Node3D.new()
	_base_g.add_child(_spoiler_g)
	_hoop_g = Node3D.new()
	_base_g.add_child(_hoop_g)
	var b: Node3D = _base_g
	var sp_g: Node3D = _spoiler_g
	var hoop_g: Node3D = _hoop_g
	# --- lantai + underglow (kart "melayang" bercahaya di jalan)
	_kbox(b, Vector3(1.70, 0.12, 2.90), Vector3(0, 0.30, 0), dark_mat)
	_kbox(b, Vector3(1.90, 0.02, 3.10), Vector3(0, 0.18, 0), under_mat)

	# --- bak utama + rok samping + strip neon
	_kbox(b, Vector3(1.50, 0.40, 2.50), Vector3(0, 0.52, 0), body_mat)
	for sx in [-0.86, 0.86]:
		_kbox(b, Vector3(0.16, 0.24, 2.00), Vector3(sx, 0.40, 0.0), trim_mat)
		_kbox(b, Vector3(0.05, 0.07, 2.30), Vector3(sx * 1.07, 0.54, 0.0), rim_mat)

	# --- kap mesin miring + scoop udara + moncong + splitter
	_kbox(b, Vector3(1.30, 0.22, 1.30), Vector3(0, 0.68, 0.98), body_mat, Vector3(9, 0, 0))
	_kbox(b, Vector3(0.46, 0.14, 0.52), Vector3(0, 0.84, 0.66), dark_mat)
	_kbox(b, Vector3(0.30, 0.04, 0.40), Vector3(0, 0.92, 0.66), rim_mat)
	_kbox(b, Vector3(1.10, 0.26, 0.70), Vector3(0, 0.46, 1.62), trim_mat, Vector3(12, 0, 0))
	_kbox(b, Vector3(1.76, 0.06, 0.52), Vector3(0, 0.27, 1.80), chrome_mat)
	for sx in [-0.42, 0.42]:
		_kbox(b, Vector3(0.30, 0.12, 0.07), Vector3(sx, 0.54, 1.96), head_mat)

	# --- kaca depan + roll hoop di belakang pembalap
	_kbox(hoop_g, Vector3(1.10, 0.46, 0.06), Vector3(0, 1.00, 0.50), glass_mat, Vector3(-36, 0, 0))
	for sx in [-0.44, 0.44]:
		_kbox(hoop_g, Vector3(0.07, 0.95, 0.07), Vector3(sx, 1.02, -0.62), chrome_mat, Vector3(-8, 0, 0))
	_kbox(hoop_g, Vector3(0.95, 0.07, 0.07), Vector3(0, 1.50, -0.68), chrome_mat)

	# --- cover mesin belakang + ventilasi + lampu belakang + diffuser
	_kbox(b, Vector3(1.20, 0.34, 0.90), Vector3(0, 0.74, -1.00), body_mat)
	_kbox(b, Vector3(0.96, 0.05, 0.52), Vector3(0, 0.93, -1.00), dark_mat)
	_kbox(b, Vector3(0.80, 0.03, 0.08), Vector3(0, 0.955, -0.86), rim_mat)
	_kbox(b, Vector3(1.44, 0.10, 0.06), Vector3(0, 0.62, -1.47), tail_mat)
	_kbox(b, Vector3(1.30, 0.10, 0.42), Vector3(0, 0.31, -1.58), dark_mat, Vector3(-12, 0, 0))

	# --- spoiler besar dengan endplate + tiang
	_kbox(sp_g, Vector3(1.86, 0.10, 0.52), Vector3(0, 1.28, -1.32), trim_mat)
	_kbox(sp_g, Vector3(1.86, 0.04, 0.20), Vector3(0, 1.35, -1.24), rim_mat)
	for sx in [-0.93, 0.93]:
		_kbox(sp_g, Vector3(0.07, 0.44, 0.64), Vector3(sx, 1.22, -1.32), trim_mat)
	for sx in [-0.50, 0.50]:
		_kbox(sp_g, Vector3(0.10, 0.56, 0.14), Vector3(sx, 0.98, -1.28), dark_mat)

	# --- knalpot kembar krom
	for sx in [-0.42, 0.42]:
		_kcyl(b, 0.10, 0.12, 0.46, Vector3(sx, 0.50, -1.60), chrome_mat, Vector3(90, 0, 0))

	# --- fender di atas roda
	for sx in [-0.98, 0.98]:
		_kbox(b, Vector3(0.50, 0.07, 1.00), Vector3(sx, 0.86, 0.94), body_mat)
		_kbox(b, Vector3(0.56, 0.07, 1.08), Vector3(sx * 1.03, 0.90, -0.88), body_mat)

	# --- antena + panji berkibar warna tim
	_kcyl(b, 0.015, 0.02, 1.2, Vector3(0.70, 1.40, -1.05), chrome_mat, Vector3.ZERO, 5)
	_pennant = Node3D.new()
	_pennant.position = Vector3(0.70, 1.92, -1.05)
	b.add_child(_pennant)
	_kbox(_pennant, Vector3(0.03, 0.22, 0.60), Vector3(0, 0, -0.30), rim_mat)

	# --- nomor start di kap mesin
	var num := Label3D.new()
	num.text = str(racer_index + 1)
	num.font_size = 46
	num.outline_size = 8
	num.modulate = Color(1, 1, 1)
	num.position = Vector3(0, 0.80, 1.22)
	num.rotation_degrees = Vector3(-90, 0, 0)
	num.pixel_size = 0.006
	b.add_child(num)

	# --- 4 lengan suspensi krom
	var arm_m := CylinderMesh.new()
	arm_m.top_radius = 0.06
	arm_m.bottom_radius = 0.06
	arm_m.height = 0.52
	arm_m.radial_segments = 8
	for sp in [
		Vector3(-0.78, 0.48, 0.92), Vector3(0.78, 0.48, 0.92),
		Vector3(-0.82, 0.50, -0.88), Vector3(0.82, 0.50, -0.88),
	]:
		var arm := MeshInstance3D.new()
		arm.mesh = arm_m
		arm.position = sp
		arm.rotation.z = 0.42 * signf(sp.x)
		arm.material_override = chrome_mat
		b.add_child(arm)

	# --- 4 roda: ban lebar + velg krom + cincin neon + jari-jari menyala (roda belakang lebih besar)
	_wheels.clear()
	_front_pivots.clear()
	var tire_f := CylinderMesh.new()
	tire_f.top_radius = 0.40
	tire_f.bottom_radius = 0.40
	tire_f.height = 0.38
	tire_f.radial_segments = 16
	var rim_m := CylinderMesh.new()
	rim_m.top_radius = 0.27
	rim_m.bottom_radius = 0.27
	rim_m.height = 0.40
	rim_m.radial_segments = 14
	var ring_m := TorusMesh.new()
	ring_m.inner_radius = 0.28
	ring_m.outer_radius = 0.34
	ring_m.rings = 18
	ring_m.ring_segments = 5
	var spoke_m := BoxMesh.new()
	spoke_m.size = Vector3(0.42, 0.52, 0.10)
	var hub_m := CylinderMesh.new()
	hub_m.top_radius = 0.09
	hub_m.bottom_radius = 0.09
	hub_m.height = 0.50
	hub_m.radial_segments = 8
	var w_positions: Array = [
		Vector3(-0.96, 0.40, 0.94), Vector3(0.96, 0.40, 0.94),
		Vector3(-1.02, 0.44, -0.88), Vector3(1.02, 0.44, -0.88),
	]
	for idx_w in range(w_positions.size()):
		var wp: Vector3 = w_positions[idx_w]
		var piv := Node3D.new()
		piv.position = wp
		_kart_root.add_child(piv)
		if idx_w < 2:
			_front_pivots.append(piv)

		var spin_node := Node3D.new()
		if idx_w >= 2:
			spin_node.scale = Vector3(1.08, 1.08, 1.08)
		piv.add_child(spin_node)
		var tire := MeshInstance3D.new()
		tire.mesh = tire_f
		tire.rotation.z = PI * 0.5
		tire.material_override = dark_mat
		spin_node.add_child(tire)
		var rim_mi := MeshInstance3D.new()
		rim_mi.mesh = rim_m
		rim_mi.rotation.z = PI * 0.5
		rim_mi.material_override = chrome_mat
		spin_node.add_child(rim_mi)
		var out_sign: float = signf(wp.x)
		var ring_mi := MeshInstance3D.new()
		ring_mi.mesh = ring_m
		ring_mi.rotation.z = PI * 0.5
		ring_mi.position = Vector3(out_sign * 0.20, 0.0, 0.0)
		ring_mi.material_override = rim_mat
		spin_node.add_child(ring_mi)
		var spk := MeshInstance3D.new()
		spk.mesh = spoke_m
		spk.position = Vector3(out_sign * 0.12, 0.0, 0.0)
		spk.material_override = rim_mat
		spin_node.add_child(spk)
		var spk2 := MeshInstance3D.new()
		spk2.mesh = spoke_m
		spk2.position = Vector3(out_sign * 0.12, 0.0, 0.0)
		spk2.rotation.x = PI * 0.5
		spk2.material_override = rim_mat
		spin_node.add_child(spk2)
		var hub := MeshInstance3D.new()
		hub.mesh = hub_m
		hub.rotation.z = PI * 0.5
		hub.material_override = chrome_mat
		spin_node.add_child(hub)
		_wheels.append(spin_node)

	# --- api turbo / percikan drift di knalpot
	_spark_mat = StandardMaterial3D.new()
	_spark_mat.albedo_color = Color(0.20, 0.92, 1.0)
	_spark_mat.emission_enabled = true
	_spark_mat.emission = Color(0.20, 0.92, 1.0)
	_spark_mat.emission_energy_multiplier = 2.2
	var fl_m := CylinderMesh.new()
	fl_m.top_radius = 0.02
	fl_m.bottom_radius = 0.18
	fl_m.height = 0.85
	_flame_l = MeshInstance3D.new()
	_flame_l.mesh = fl_m
	_flame_l.rotation.x = -PI * 0.5
	_flame_l.position = Vector3(-0.42, 0.52, -1.95)
	_flame_l.material_override = _spark_mat
	_flame_l.visible = false
	_body_pivot.add_child(_flame_l)

	_flame_r = MeshInstance3D.new()
	_flame_r.mesh = fl_m
	_flame_r.rotation.x = -PI * 0.5
	_flame_r.position = Vector3(0.42, 0.52, -1.95)
	_flame_r.material_override = _spark_mat
	_flame_r.visible = false
	_body_pivot.add_child(_flame_r)

	# --- partikel: asap drift / debu offroad, percikan drift, jejak turbo
	_smoke_l = _make_fx(_kart_root, Vector3(-1.0, 0.18, -0.9), 0.26, 0.7, 14, Vector3(0, 0.6, 0), 0.6, 1.8, 40.0, Vector3(0, 1, -0.3), true)
	_smoke_r = _make_fx(_kart_root, Vector3(1.0, 0.18, -0.9), 0.26, 0.7, 14, Vector3(0, 0.6, 0), 0.6, 1.8, 40.0, Vector3(0, 1, -0.3), true)
	_sparks_l = _make_fx(_kart_root, Vector3(-1.0, 0.22, -0.9), 0.06, 0.45, 16, Vector3(0, -9.0, 0), 3.0, 6.5, 55.0, Vector3(0, 1, -0.6), false)
	_sparks_r = _make_fx(_kart_root, Vector3(1.0, 0.22, -0.9), 0.06, 0.45, 16, Vector3(0, -9.0, 0), 3.0, 6.5, 55.0, Vector3(0, 1, -0.6), false)
	_trail_l = _make_fx(_body_pivot, Vector3(-0.42, 0.52, -1.9), 0.17, 0.5, 18, Vector3.ZERO, 0.5, 1.4, 12.0, Vector3(0, 0, -1), true)
	_trail_r = _make_fx(_body_pivot, Vector3(0.42, 0.52, -1.9), 0.17, 0.5, 18, Vector3.ZERO, 0.5, 1.4, 12.0, Vector3(0, 0, -1), true)

	_kmats = {"body": body_mat, "trim": trim_mat, "dark": dark_mat, "rim": rim_mat, "chrome": chrome_mat, "glass": glass_mat, "head": head_mat, "tail": tail_mat, "under": under_mat}
	_class_visual(body_mat, trim_mat, dark_mat, rim_mat, chrome_mat)
	_apply_decals(vrng, body_mat, dark_mat, chrome_mat)

	# --- karakter buddy.glb duduk di kokpit (ikut goyang suspensi)
	if BuddyModel != null:
		var buddy := BuddyModel.instantiate()
		buddy.scale = Vector3(0.76, 0.76, 0.76)
		buddy.position = _seat_pos()
		buddy.rotation.y = PI
		_apply_team_mats(buddy, main_col, plate_col, glow_col)
		_body_pivot.add_child(buddy)

	# --- gelembung perisai energi
	_shield_mesh = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 1.65
	sph.height = 3.3
	sph.radial_segments = 14
	sph.rings = 10
	_shield_mesh.mesh = sph
	_shield_mesh.position = Vector3(0, 1.0, 0)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.22, 0.90, 1.0, 0.30)
	smat.emission_enabled = true
	smat.emission = Color(0.22, 0.90, 1.0)
	smat.emission_energy_multiplier = 1.1
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shield_mesh.material_override = smat
	_shield_mesh.visible = false
	_body_pivot.add_child(_shield_mesh)

	if not is_player:
		var lbl := Label3D.new()
		lbl.text = racer_name
		lbl.position = Vector3(0, 2.38, 0)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 34
		lbl.outline_size = 7
		lbl.modulate = glow_col
		add_child(lbl)

# efek visual tambahan (dipanggil dari _update_visuals)
func _update_fx() -> void:
	if _smoke_l == null:
		return
	var spd: float = absf(speed)
	var drift_smoke: bool = is_drifting and spd > 6.0
	var dust: bool = _is_offroad and spd > 8.0
	var smoke_on: bool = drift_smoke or dust
	_smoke_l.emitting = smoke_on
	_smoke_r.emitting = smoke_on
	if smoke_on:
		var sc: Color = Color(0.74, 0.62, 0.44, 1.0) if dust else Color(0.94, 0.94, 0.98, 1.0)
		_smoke_l.color = sc
		_smoke_r.color = sc
	var spark_on: bool = is_drifting and drift_charge > 0.35
	_sparks_l.emitting = spark_on
	_sparks_r.emitting = spark_on
	if spark_on:
		var pc: Color = Color(0.20, 0.94, 1.0)
		if drift_charge >= 2.1:
			pc = Color(0.95, 0.28, 1.0)
		elif drift_charge >= 1.25:
			pc = Color(1.0, 0.56, 0.12)
		_sparks_l.color = pc
		_sparks_r.color = pc
	var trail_on: bool = boost_timer > 0.0
	_trail_l.emitting = trail_on
	_trail_r.emitting = trail_on
	if trail_on:
		var tc: Color = Color(0.95, 0.28, 1.0)
		_trail_l.color = tc
		_trail_r.color = tc
	if _pennant != null:
		_pennant.rotation.y = sin(_road_t * 2.4) * 0.45

func _apply_team_mats(node: Node, tcol: Color, pcol: Color, gcol: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var m := mi.mesh.surface_get_material(s)
				if m == null:
					continue
				if m.resource_name.contains("TeamColor"):
					var d1 := StandardMaterial3D.new()
					d1.albedo_color = tcol
					mi.set_surface_override_material(s, d1)
				elif m.resource_name.contains("Plate"):
					var d2 := StandardMaterial3D.new()
					d2.albedo_color = pcol
					mi.set_surface_override_material(s, d2)
				elif m.resource_name.contains("Glow"):
					var d3 := StandardMaterial3D.new()
					d3.albedo_color = gcol
					d3.emission_enabled = true
					d3.emission = gcol
					d3.emission_energy_multiplier = 1.4
					mi.set_surface_override_material(s, d3)
	for ch in node.get_children():
		_apply_team_mats(ch, tcol, pcol, gcol)

func trigger_hop() -> void:
	if hop_y <= 0.05:
		hop_vy = 5.6
		_susp_vy += 1.4

func start_drift(steer: float) -> void:
	if is_drifting or speed < 14.0 or spin_timer > 0.0:
		return
	trigger_hop()
	if absf(steer) > 0.12:
		is_drifting = true
		drift_dir = signf(steer)
		drift_charge = 0.0

func release_drift() -> int:
	if not is_drifting:
		return 0
	is_drifting = false
	var tier: int = 0
	if drift_charge >= 2.1:
		tier = 3
		apply_boost(1.75)
	elif drift_charge >= 1.25:
		tier = 2
		apply_boost(1.15)
	elif drift_charge >= 0.55:
		tier = 1
		apply_boost(0.65)
	drift_charge = 0.0
	drift_dir = 0.0
	return tier

func apply_boost(duration: float) -> void:
	boost_timer = maxf(boost_timer, duration)
	_susp_vy -= 2.2   # Kompresi suspensi belakang saat turbo aktif!

func apply_slip(duration: float) -> bool:
	if shield_timer > 0.0:
		return false
	slip_timer = maxf(slip_timer, duration)
	return true

func apply_hit() -> bool:
	if shield_timer > 0.0:
		shield_timer = 0.0
		return false
	if spin_timer > 0.0:
		return false
	spin_timer = 1.15 * float(_cs.get("spin", 1.0))
	speed *= 0.25
	is_drifting = false
	drift_charge = 0.0
	_susp_vy -= 3.2
	return true

func step_racer(delta: float, track: Node3D, race_active: bool, total_laps: int, race_time: float, player_steer: float, player_gas: bool, player_brake: bool, player_drift_held: bool, leader_progress: float, race_mode: Node3D) -> void:
	if _pad_cd > 0.0:
		_pad_cd = maxf(0.0, _pad_cd - delta)
	if _ramp_cd > 0.0:
		_ramp_cd = maxf(0.0, _ramp_cd - delta)
	if item_roulette > 0.0:
		item_roulette = maxf(0.0, item_roulette - delta)
	if time_slow > 0.0:
		time_slow = maxf(0.0, time_slow - delta)
	if boost_timer > 0.0:
		boost_timer = maxf(0.0, boost_timer - delta)
	# R10: NOS — terpakai saat tombol petir ditahan, terisi ulang pelan (lebih cepat saat drift)
	if is_player:
		if nos_held and not nos_locked and nos > 0.0 and speed > 4.0 and not finished:
			nos = maxf(0.0, nos - NOS_DRAIN * delta)
			boost_timer = maxf(boost_timer, 0.14)
			if nos <= 0.0:
				nos_locked = true
		else:
			nos = minf(NOS_MAX, nos + (NOS_REFILL + (NOS_DRIFT_REFILL if is_drifting else 0.0)) * delta)
			if nos_locked and nos >= 25.0:
				nos_locked = false
	if shield_timer > 0.0:
		shield_timer = maxf(0.0, shield_timer - delta)
	if _shield_mesh != null:
		_shield_mesh.visible = shield_timer > 0.0
		if _shield_mesh.visible:
			_shield_mesh.rotation.y += delta * 2.5

	# Animasi hop + hentakan suspensi saat mendarat
	if hop_y > 0.0 or hop_vy > 0.0:
		_was_in_air = true
		hop_vy -= 24.0 * delta
		hop_y = maxf(0.0, hop_y + hop_vy * delta)
		if hop_y <= 0.0:
			hop_vy = 0.0
			if _was_in_air:
				_was_in_air = false
				_susp_vy -= 3.4   # Hentakan pegas saat mendarat dari hop!

	if not race_active:
		_last_throttle = 0.0
		_last_braking = false
		_update_visuals(delta)
		return

	var proj: Dictionary = track.project_position(global_position, last_seg)
	var cur_seg: int = int(proj["seg"])
	var lat: float = float(proj["lateral"])
	var track_n: int = track.points.size()
	_is_offroad = absf(lat) > track.road_half(cur_seg) + 0.6

	if cur_seg > int(track_n * 0.35) and cur_seg < int(track_n * 0.75):
		max_seg_seen = maxi(max_seg_seen, cur_seg)
	if last_seg > int(track_n * 0.80) and cur_seg < int(track_n * 0.20) and max_seg_seen > int(track_n * 0.45):
		lap += 1
		max_seg_seen = 0
		if lap > total_laps and not finished:
			finished = true
			finish_time = race_time
			if race_mode != null and race_mode.has_method("on_racer_finished"):
				race_mode.on_racer_finished(self)
	last_seg = cur_seg
	race_progress = float(lap - 1) + float(cur_seg) / float(track_n)

	if spin_timer > 0.0:
		spin_timer = maxf(0.0, spin_timer - delta)
		speed = maxf(0.0, speed - BRAKE_DECEL * delta)
		_kart_root.rotation.y += delta * 12.0
		global_position += Vector3(sin(yaw), 0.0, cos(yaw)) * speed * delta
		_follow_ground(float(proj["height"]), delta)
		global_position.y = _ground_y + 0.14 + hop_y
		_update_visuals(delta)
		return
	else:
		_kart_root.rotation.y = lerpf(_kart_root.rotation.y, 0.0, 10.0 * delta)

	var throttle: float = 1.0
	var braking: bool = false
	var want_steer: float = 0.0
	if is_player and not finished:
		want_steer = clampf(player_steer, -1.0, 1.0)
		throttle = 1.0 if (player_gas or boost_timer > 0.0) else 0.0
		braking = player_brake
		if player_drift_held:
			if not is_drifting and absf(want_steer) > 0.14 and speed > 12.0:
				start_drift(want_steer)
		elif is_drifting:
			var tier: int = release_drift()
			if tier > 0 and race_mode != null and race_mode.has_method("on_player_drift_boost"):
				race_mode.on_player_drift_boost(tier)
	else:
		var look_ahead: int = maxi(6, int(round(float(track_n) / 55.0)))
		var look_seg: int = (cur_seg + look_ahead) % track_n
		var lane_lim: float = maxf(1.5, float(track.widths[look_seg]) - 2.1) if track.widths.size() > look_seg else 5.5
		var target_pt: Vector3 = track.points[look_seg] + track.rights[look_seg] * clampf(_ai_lane, -lane_lim, lane_lim)
		var to_t: Vector3 = target_pt - global_position
		var desired_yaw: float = atan2(to_t.x, to_t.z)
		var angle_diff: float = wrapf(desired_yaw - yaw, -PI, PI)
		want_steer = clampf(angle_diff * 2.2, -1.0, 1.0)
		if absf(angle_diff) > 0.42 and speed > 18.0:
			if not is_drifting:
				start_drift(signf(angle_diff))
		elif is_drifting and drift_charge > 0.9:
			release_drift()
		if held_item != "":
			_ai_item_cd -= delta
			if _ai_item_cd <= 0.0:
				_ai_item_cd = randf_range(1.6, 3.4)
				if race_mode != null and race_mode.has_method("use_racer_item"):
					race_mode.use_racer_item(self)

	_last_throttle = throttle
	_last_braking = braking
	# Lerp kemudi lebih halus agar belok tidak patah/terlalu sensitif
	steer_input = lerpf(steer_input, want_steer, 6.2 * float(_cs.get("steer_lerp", 1.0)) * delta)

	var slope_mult: float = clampf(1.0 - _slope_now * 0.5, 0.88, 1.08)   # tanjakan sedikit memperlambat
	var target_max: float = MAX_SPEED * float(_cs.get("speed", 1.0)) * slope_mult
	if not is_player:
		var rubber: float = clampf((leader_progress - race_progress) * 0.28, -0.08, 0.10)
		target_max = MAX_SPEED * float(_cs.get("speed", 1.0)) * (ai_skill + rubber) * slope_mult
	if _is_offroad and boost_timer <= 0.0:
		target_max *= float(_cs.get("offroad", 0.64))
	if time_slow > 0.0:
		target_max *= 0.62
	if boost_timer > 0.0:
		target_max += BOOST_BONUS

	var accel_rate: float = ACCEL * float(_cs.get("accel", 1.0)) * (1.8 if boost_timer > 0.0 else 1.0) * (0.7 if time_slow > 0.0 else 1.0)
	if braking:
		if speed > 1.0:
			speed = maxf(0.0, speed - BRAKE_DECEL * 1.35 * delta)
		else:
			speed = maxf(-10.0, speed - 18.0 * delta)
	elif throttle > 0.0:
		if speed < target_max:
			speed = minf(target_max, speed + accel_rate * throttle * delta)
		else:
			speed = maxf(target_max, speed - 18.0 * delta)
	else:
		if speed > 0.0:
			speed = maxf(0.0, speed - 14.0 * delta)
		elif speed < 0.0:
			speed = minf(0.0, speed + 18.0 * delta)

	var spd_factor: float = clampf(absf(speed) / 11.0, 0.18, 1.0)
	var rev_sign: float = -1.0 if speed < -0.5 else 1.0
	if is_drifting and speed > 8.0:
		drift_charge = minf(3.0, drift_charge + delta)
		var drift_steer: float = drift_dir * 0.62 + steer_input * 0.52
		yaw += drift_steer * TURN_RATE * float(_cs.get("turn", 1.0)) * DRIFT_TURN_BONUS * float(_cs.get("drift", 1.0)) * spd_factor * delta
	else:
		if is_drifting and speed <= 8.0:
			is_drifting = false
			drift_charge = 0.0
		yaw += steer_input * TURN_RATE * float(_cs.get("turn", 1.0)) * spd_factor * rev_sign * delta

	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	global_position += fwd * speed * delta

	var new_proj: Dictionary = track.project_position(global_position, cur_seg)
	var new_lat: float = float(new_proj["lateral"])
	var off_lim: float = track.offroad_limit(int(new_proj["seg"]))
	if absf(new_lat) > off_lim:
		var side_s: float = signf(new_lat)
		var clamped_lat: float = side_s * (off_lim - 0.15)
		var rgt: Vector3 = new_proj["right"]
		var ctr: Vector3 = new_proj["center"]
		var tan_d: Vector3 = new_proj["tangent"]
		global_position.x = ctr.x + rgt.x * clamped_lat
		global_position.z = ctr.z + rgt.z * clamped_lat
		# Arahkan kembali sejajar lintasan agar tidak menembus pembatas jalan
		var track_yaw: float = atan2(tan_d.x, tan_d.z)
		yaw = lerp_angle(yaw, track_yaw, 0.35)
		speed *= 0.84
		_susp_vy -= 2.2

	if _pad_cd <= 0.0:
		for bp in track.boost_pads:
			var bpos: Vector3 = bp["pos"]
			if Vector2(global_position.x - bpos.x, global_position.z - bpos.z).length() < float(bp["radius"]):
				apply_boost(1.45)
				_pad_cd = 1.0
				if is_player:
					nos = minf(NOS_MAX, nos + NOS_PAD_GAIN)
				if is_player and race_mode != null and race_mode.has_method("on_player_pad_boost"):
					race_mode.on_player_pad_boost()
				break

	# R6: strip boost magnet — selama di strip: boost menempel + ditarik halus ke garis tengah
	if hop_y <= 0.05 and track.magnet_strips.size() > 0 and absf(new_lat) < 3.2:
		var ms_seg: int = int(new_proj["seg"])
		for ms in track.magnet_strips:
			if ms_seg >= int(ms["a"]) and ms_seg <= int(ms["b"]):
				boost_timer = maxf(boost_timer, 0.3)
				var pull: float = clampf(new_lat * 2.2 * delta, -0.35, 0.35)
				var rgt2: Vector3 = new_proj["right"]
				global_position.x -= rgt2.x * pull
				global_position.z -= rgt2.z * pull
				break

	# S7: ramp lompatan — terlontar ke udara, makin cepat makin tinggi/jauh
	if _ramp_cd <= 0.0 and hop_y <= 0.05:
		for rp in track.jump_ramps:
			var rpos: Vector3 = rp["pos"]
			if Vector2(global_position.x - rpos.x, global_position.z - rpos.z).length() < float(rp["radius"]) and speed > 8.0:
				hop_vy = 8.0 + absf(speed) * 0.14
				_susp_vy += 2.4
				_ramp_cd = 1.6
				if is_player and race_mode != null and race_mode.has_method("on_player_jump"):
					race_mode.on_player_jump()
				break

	if held_item == "":
		for ib in track.item_boxes:
			if float(ib["cooldown"]) > 0.0:
				continue
			var ipos: Vector3 = ib["pos"]
			if Vector2(global_position.x - ipos.x, global_position.z - ipos.z).length() < 2.2:
				ib["cooldown"] = 5.0
				if is_player:
					nos = minf(NOS_MAX, nos + NOS_BOX_GAIN)
				var ib_node: Node3D = ib["node"]
				if ib_node != null and is_instance_valid(ib_node):
					ib_node.visible = false
				var pool: Array = ["turbo", "missile", "triple_missile", "shield", "bomb", "shockwave"]
				held_item = String(pool[randi() % pool.size()])
				if race_mode != null and race_mode.has_method("roll_item"):
					held_item = String(race_mode.roll_item(self))
				if is_player:
					item_roulette = 1.1   # roulette: ikon berputar dulu, baru item terungkap
				if is_player and race_mode != null and race_mode.has_method("on_player_got_item"):
					race_mode.on_player_got_item(held_item)
				break

	if slip_timer > 0.0:
		slip_timer = maxf(0.0, slip_timer - delta)
		yaw += sin(race_time * 17.0) * 1.9 * delta
		speed *= maxf(0.0, 1.0 - 0.18 * delta)
	rotation.y = yaw
	_slope_now = lerpf(_slope_now, float(new_proj["slope"]), minf(1.0, 10.0 * delta))
	_follow_ground(float(new_proj["height"]), delta)
	global_position.y = _ground_y + 0.14 + hop_y
	rotation.x = lerpf(rotation.x, -atan(_slope_now), minf(1.0, 8.0 * delta))   # hidung naik di tanjakan
	_update_visuals(delta)

func _follow_ground(h: float, delta: float) -> void:
	if not _ground_init:
		_ground_y = h
		_ground_init = true
	else:
		_ground_y = lerpf(_ground_y, h, minf(1.0, 22.0 * delta))

func _update_visuals(delta: float) -> void:
	# 1. Putar ke-4 roda + belokkan 2 roda depan sesuai arah kemudi
	for wh in _wheels:
		(wh as Node3D).rotation.x += speed * delta * 1.15
	var wheel_turn: float = clampf(steer_input * 0.42, -0.45, 0.45)
	for fp in _front_pivots:
		(fp as Node3D).rotation.y = lerpf((fp as Node3D).rotation.y, wheel_turn, 12.0 * delta)

	# 2. Fisika Suspensi Pegas-Damper (Body Roll + Pitch Squat/Dive + Road Ripple Bounce)
	var spd_ratio: float = clampf(absf(speed) / MAX_SPEED, 0.0, 1.35)
	_road_t += delta * (4.5 + absf(speed) * 0.55)
	var bump_amp: float = (0.095 if _is_offroad else 0.032) * spd_ratio + 0.010
	var target_y: float = sin(_road_t * 2.1) * bump_amp + cos(_road_t * 3.7) * bump_amp * 0.45
	if boost_timer > 0.0:
		target_y -= 0.04   # Sedikit merendah aerodinamis saat ngebut turbo

	# Persamaan pegas teredam: F = k*(target - y) - c*v
	var spring_acc: float = (target_y - _susp_y) * 95.0 - _susp_vy * 11.5
	_susp_vy += spring_acc * delta
	_susp_y = clampf(_susp_y + _susp_vy * delta, -0.22, 0.22)

	# Pitch: moncong sedikit terangkat saat gas/turbo, menukik saat mengerem
	var target_pitch: float = 0.0
	if _last_braking and speed > 3.0:
		target_pitch = 0.13 * spd_ratio
	elif boost_timer > 0.0:
		target_pitch = -0.14
	elif _last_throttle > 0.0 and speed < MAX_SPEED * 0.92:
		target_pitch = -0.075
	_pitch_ang = lerpf(_pitch_ang, target_pitch, 8.0 * delta)

	# Roll: bodi miring keluar tikungan (body roll nyata) + ekstra miring saat drift!
	var lat_g: float = steer_input * (0.20 if is_drifting else 0.14) * maxf(0.35, spd_ratio)
	_roll_ang = lerpf(_roll_ang, -lat_g, 7.5 * delta)

	if _body_pivot != null:
		_body_pivot.position.y = _susp_y
		_body_pivot.rotation.x = _pitch_ang
		_body_pivot.rotation.z = _roll_ang

	var target_visual_yaw: float = drift_dir * 0.32 if is_drifting else 0.0
	if spin_timer <= 0.0:
		_kart_root.rotation.y = lerpf(_kart_root.rotation.y, target_visual_yaw, 9.0 * delta)

	# 3. Efek Api Knalpot Turbo & Percikan Drift
	var show_fx: bool = (boost_timer > 0.0) or (is_drifting and drift_charge > 0.35)
	_flame_l.visible = show_fx
	_flame_r.visible = show_fx
	if show_fx and _spark_mat != null:
		var fx_col: Color = Color(0.20, 0.94, 1.0)
		if boost_timer > 0.0 or drift_charge >= 2.1:
			fx_col = Color(0.95, 0.28, 1.0)
		elif drift_charge >= 1.25:
			fx_col = Color(1.0, 0.56, 0.12)
		_spark_mat.albedo_color = fx_col
		_spark_mat.emission = fx_col
		var sc: float = 1.35 if boost_timer > 0.0 else (0.7 + drift_charge * 0.3)
		_flame_l.scale = Vector3(1.0, sc, 1.0)
		_flame_r.scale = Vector3(1.0, sc, 1.0)

	_update_fx()
