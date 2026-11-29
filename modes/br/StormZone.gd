extends Node3D
# Pengelola Zona Badai Battle Royale (modular di modes/br/):
#   - Pagar hologram rendah (tinggi 2.4m, tipis transparan) + cincin tanah merah & cyan:
#     100% jelas terlihat tanpa menghalangi pandangan kamera dari atas!
#   - Pusat zona aman ACAK (tidak selalu di tengah peta), bergeser mulus tiap fase
#   - Damage badai aktif (take_damage dengan Vector3.ZERO) + sinkron penuh dengan Minimap Radar

const PHASE_COUNTS: Dictionary = {"slow": 5, "normal": 4, "fast": 3}
const WAIT_TIMES: Dictionary = {"slow": 26.0, "normal": 18.0, "fast": 12.0}
const SHRINK_TIMES: Dictionary = {"slow": 18.0, "normal": 13.0, "fast": 9.0}

var total_phases: int = 4
var current_phase: int = 1
var is_shrinking: bool = false
var phase_timer: float = 18.0
var wait_duration: float = 18.0
var shrink_duration: float = 13.0

var initial_radius: float = 86.0
var final_radius: float = 12.0
var current_radius: float = 86.0
var target_radius: float = 64.0
var _shrink_start_r: float = 86.0

# Pusat zona acak (bergeser dari (0,0) menuju final_center secara bertahap)
var final_center: Vector2 = Vector2.ZERO
var current_center: Vector2 = Vector2.ZERO
var target_center: Vector2 = Vector2.ZERO
var _shrink_start_c: Vector2 = Vector2.ZERO

var _dmg_tick: float = 0.0
var _wall_mesh: MeshInstance3D
var _ring_mesh: MeshInstance3D
var _safe_ring_mesh: MeshInstance3D
var _canvas: CanvasLayer
var _zone_lbl: Label
var _alive_lbl: Label
var _danger_rect: ColorRect
var _anim_t: float = 0.0
var _main_node: Node = null

func setup(main_ref: Node, opts: Dictionary) -> void:
	_main_node = main_ref
	var arena_half: Vector2 = main_ref.get_arena_half() if (main_ref != null and main_ref.has_method("get_arena_half")) else Vector2(84.0, 84.0)
	var z_key: String = String(opts.get("zone", "normal"))
	total_phases = int(PHASE_COUNTS.get(z_key, 4))
	wait_duration = float(WAIT_TIMES.get(z_key, 18.0))
	shrink_duration = float(SHRINK_TIMES.get(z_key, 13.0))

	# Pilih pusat zona akhir secara ACAK di daratan (tidak selalu di tengah (0,0)!)
	final_center = _pick_random_zone_center(arena_half)
	current_center = Vector2.ZERO
	_shrink_start_c = Vector2.ZERO

	initial_radius = maxf(arena_half.x, arena_half.y) * 1.08
	final_radius = minf(arena_half.x, arena_half.y) * 0.14
	current_radius = initial_radius
	current_phase = 1
	is_shrinking = false
	target_radius = _radius_for_phase(1)
	target_center = _center_for_phase(1)
	phase_timer = wait_duration

	_build_3d_zone()
	_build_br_hud()
	_sync_visual_radii()

func _pick_random_zone_center(arena_half: Vector2) -> Vector2:
	var rx: float = arena_half.x * 0.44
	var rz: float = arena_half.y * 0.44
	for _attempt in range(25):
		var cand := Vector2(randf_range(-rx, rx), randf_range(-rz, rz))
		# Hindari tepat di tengah agar terasa benar-benar acak
		if cand.length() < minf(rx, rz) * 0.35:
			continue
		if _main_node != null and _main_node.has_method("is_walkable"):
			if not _main_node.is_walkable(cand.x, cand.y):
				continue
		return cand
	return Vector2(randf_range(-rx * 0.6, rx * 0.6), randf_range(-rz * 0.6, rz * 0.6))

func _radius_for_phase(ph: int) -> float:
	var f: float = clampf(float(ph) / float(maxi(total_phases, 1)), 0.0, 1.0)
	return lerpf(initial_radius, final_radius, f)

func _center_for_phase(ph: int) -> Vector2:
	var f: float = clampf(float(ph) / float(maxi(total_phases, 1)), 0.0, 1.0)
	return Vector2.ZERO.lerp(final_center, f)

func _build_3d_zone() -> void:
	# Pagar hologram RENDAH (2.4m) & sangat tipis agar pandangan kamera dari atas 100% bersih!
	_wall_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 2.4
	cyl.radial_segments = 64
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	_wall_mesh.mesh = cyl
	_wall_mesh.position = Vector3(0.0, 1.2, 0.0)
	_wall_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(1.0, 0.22, 0.32, 0.14)
	wmat.emission_enabled = true
	wmat.emission = Color(1.0, 0.24, 0.34)
	wmat.emission_energy_multiplier = 0.85
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_wall_mesh.material_override = wmat
	add_child(_wall_mesh)

	# Cincin tanah merah-oranye tajam sebagai penanda batas badai aktif
	_ring_mesh = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.986
	tor.outer_radius = 1.014
	tor.rings = 64
	tor.ring_segments = 8
	_ring_mesh.mesh = tor
	_ring_mesh.position = Vector3(0.0, 0.45, 0.0)
	_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 0.26, 0.22, 0.95)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.28, 0.20)
	rmat.emission_energy_multiplier = 1.6
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mesh.material_override = rmat
	add_child(_ring_mesh)

	# Cincin pratinjau zona aman berikutnya (putih-cyan tipis di tanah)
	_safe_ring_mesh = MeshInstance3D.new()
	var stor := TorusMesh.new()
	stor.inner_radius = 0.992
	stor.outer_radius = 1.008
	stor.rings = 64
	stor.ring_segments = 6
	_safe_ring_mesh.mesh = stor
	_safe_ring_mesh.position = Vector3(0.0, 0.35, 0.0)
	_safe_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.24, 0.94, 1.0, 0.72)
	smat.emission_enabled = true
	smat.emission = Color(0.24, 0.94, 1.0)
	smat.emission_energy_multiplier = 1.15
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_safe_ring_mesh.material_override = smat
	add_child(_safe_ring_mesh)

func _build_br_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 12
	add_child(_canvas)

	_danger_rect = ColorRect.new()
	_danger_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_danger_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_danger_rect.color = Color(0.95, 0.10, 0.16, 0.0)
	_canvas.add_child(_danger_rect)

	var box := PanelContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	box.offset_left = -225
	box.offset_right = 225
	box.offset_top = 12
	box.offset_bottom = 52
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.10, 0.20, 0.88)
	sb.set_corner_radius_all(18)
	sb.border_color = Color(1.0, 0.34, 0.28, 0.95)
	sb.set_border_width_all(3)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	box.add_theme_stylebox_override("panel", sb)
	_canvas.add_child(box)

	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 16)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(h)

	_zone_lbl = Label.new()
	_zone_lbl.text = "ZONA 1/4 · 18d"
	_zone_lbl.add_theme_font_size_override("font_size", 16)
	_zone_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.22))
	_zone_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.12))
	_zone_lbl.add_theme_constant_override("outline_size", 5)
	h.add_child(_zone_lbl)

	_alive_lbl = Label.new()
	_alive_lbl.text = "HIDUP: 16"
	_alive_lbl.add_theme_font_size_override("font_size", 16)
	_alive_lbl.add_theme_color_override("font_color", Color(0.24, 0.94, 1.0))
	_alive_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.12))
	_alive_lbl.add_theme_constant_override("outline_size", 5)
	h.add_child(_alive_lbl)

func _sync_visual_radii() -> void:
	if _wall_mesh != null:
		_wall_mesh.position = Vector3(current_center.x, 1.2, current_center.y)
		_wall_mesh.scale = Vector3(current_radius, 1.0, current_radius)
	if _ring_mesh != null:
		_ring_mesh.position = Vector3(current_center.x, 0.45, current_center.y)
		_ring_mesh.scale = Vector3(current_radius, 1.0, current_radius)
	if _safe_ring_mesh != null:
		_safe_ring_mesh.position = Vector3(target_center.x, 0.35, target_center.y)
		_safe_ring_mesh.scale = Vector3(target_radius, 1.0, target_radius)
		_safe_ring_mesh.visible = (current_phase <= total_phases and current_radius > target_radius + 0.5)
	if _main_node != null and "_hud" in _main_node and _main_node._hud != null and _main_node._hud.has_method("set_storm"):
		var nr: float = target_radius if (current_phase <= total_phases and current_radius > target_radius + 0.5) else -1.0
		_main_node._hud.set_storm(current_center, current_radius, target_center, nr)

func is_outside_safe(pos: Vector3) -> bool:
	return Vector2(pos.x - target_center.x, pos.z - target_center.y).length() > maxf(4.0, target_radius - 1.5)

func ai_outside(pos: Vector3, margin: float = 0.0) -> bool:
	return Vector2(pos.x - target_center.x, pos.z - target_center.y).length() > maxf(4.0, target_radius - margin)

func ai_center() -> Vector2:
	return target_center

func is_in_storm(pos: Vector3) -> bool:
	return Vector2(pos.x - current_center.x, pos.z - current_center.y).length() > current_radius

func _process(delta: float) -> void:
	_anim_t += delta
	if _main_node == null or not _main_node.has_method("is_match_active") or not _main_node.is_match_active():
		if _danger_rect != null:
			_danger_rect.color.a = 0.0
		return

	# 1. Update fase penyempitan & pergeseran pusat zona
	if current_phase <= total_phases:
		phase_timer -= delta
		if not is_shrinking:
			if phase_timer <= 0.0:
				is_shrinking = true
				_shrink_start_r = current_radius
				_shrink_start_c = current_center
				phase_timer = shrink_duration
				if _main_node.has_method("show_banner"):
					_main_node.show_banner("ZONA BADAI FASE %d/%d MENYEMPIT! CEK RADAR!" % [current_phase, total_phases])
				if _main_node.has_method("play_sfx"):
					_main_node.play_sfx("switch", 1.0)
		else:
			var t: float = clampf(1.0 - (phase_timer / maxf(shrink_duration, 0.01)), 0.0, 1.0)
			current_radius = lerpf(_shrink_start_r, target_radius, t)
			current_center = _shrink_start_c.lerp(target_center, t)
			if phase_timer <= 0.0:
				current_radius = target_radius
				current_center = target_center
				is_shrinking = false
				current_phase += 1
				if current_phase <= total_phases:
					target_radius = _radius_for_phase(current_phase)
					target_center = _center_for_phase(current_phase)
					phase_timer = wait_duration
				else:
					target_radius = final_radius
					target_center = final_center
					if _main_node.has_method("show_banner"):
						_main_node.show_banner("ZONA AKHIR AKTIF! BERTAHAN DI DALAM CINCIN!")
		_sync_visual_radii()

	# 2. Damage berkala di luar zona badai (tiap 0.8 detik, argumen Vector3.ZERO wajib benar!)
	_dmg_tick -= delta
	var player_in_storm: bool = false
	var alive_units: int = 0
	var dmg_per_tick: float = 8.0 + float(mini(current_phase, total_phases)) * 4.5
	for u in get_tree().get_nodes_in_group("units"):
		if not is_instance_valid(u) or u.is_dead:
			continue
		alive_units += 1
		var in_badai: bool = is_in_storm(u.global_position)
		if in_badai and u.is_player_controlled:
			player_in_storm = true
		if in_badai and _dmg_tick <= 0.0:
			if u.has_method("take_damage"):
				u.take_damage(dmg_per_tick, Vector3.ZERO, -1)
	if _dmg_tick <= 0.0:
		_dmg_tick = 0.80

	# 3. Update HUD BR
	if _zone_lbl != null:
		if current_phase > total_phases:
			_zone_lbl.text = "ZONA AKHIR · R=%dm" % int(roundf(current_radius))
			_zone_lbl.add_theme_color_override("font_color", Color(1.0, 0.34, 0.28))
		elif is_shrinking:
			_zone_lbl.text = "BADAI %d/%d · %.0fd" % [current_phase, total_phases, ceilf(maxf(0.0, phase_timer))]
			_zone_lbl.add_theme_color_override("font_color", Color(1.0, 0.34, 0.28))
		else:
			_zone_lbl.text = "ZONA %d/%d · %.0fd" % [current_phase, total_phases, ceilf(maxf(0.0, phase_timer))]
			_zone_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.22))
	if _alive_lbl != null:
		_alive_lbl.text = "HIDUP: %d" % alive_units
	if _danger_rect != null:
		var target_a: float = (0.14 + 0.06 * sin(_anim_t * 6.0)) if player_in_storm else 0.0
		_danger_rect.color.a = lerpf(_danger_rect.color.a, target_a, 8.0 * delta)
