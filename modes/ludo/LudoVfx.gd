extends RefCounted
const LudoEmoteCatalog = preload("res://modes/ludo/LudoEmoteCatalog.gd")
# LudoVfx.gd — Modul VFX 3D modular untuk 3D Ludo:
# - Shockwave cincin energi
# - Ledakan partikel 3D (confetti / percikan)
# - Balon Emote 3D melayang (Label3D billboard)
# - Objek Lempar 3D parabolik (Roket, Tomat, Petir, Bunga, & DLC baru)

const NEON: Color = Color(0.18, 0.88, 1.0)
const GOLD: Color = Color(1.0, 0.82, 0.20)

static func spawn_shockwave(host: Node3D, pos: Vector3, col: Color, max_scale: float = 2.4) -> void:
	if host == null or not is_instance_valid(host):
		return
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.36
	tm.outer_radius = 0.48
	ring.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.4
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = mat
	ring.position = Vector3(pos.x, pos.y + 0.08, pos.z)
	ring.scale = Vector3(0.3, 0.3, 0.3)
	host.add_child(ring)
	var tw := host.create_tween()
	tw.tween_property(ring, "scale", Vector3(max_scale, 0.35, max_scale), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.45)
	tw.finished.connect(func():
		if is_instance_valid(ring):
			ring.queue_free()
	)

static func spawn_vfx_burst(host: Node3D, pos: Vector3, col: Color, count: int = 12, spread: float = 1.4, height: float = 1.6) -> void:
	if host == null or not is_instance_valid(host):
		return
	var palette: Array = [col, GOLD, NEON, Color(1.0, 0.34, 0.72), Color(0.20, 0.96, 0.62)]
	for i in range(count):
		var shard := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.14, 0.14, 0.14)
		shard.mesh = bm
		var c_use: Color = palette[i % palette.size()] as Color
		var mat := StandardMaterial3D.new()
		mat.albedo_color = c_use
		mat.emission_enabled = true
		mat.emission = c_use
		mat.emission_energy_multiplier = 1.8
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		shard.material_override = mat
		shard.position = pos
		host.add_child(shard)
		var ang: float = (float(i) / float(maxi(1, count))) * TAU + randf_range(-0.25, 0.25)
		var rad: float = randf_range(spread * 0.45, spread)
		var peak := pos + Vector3(cos(ang) * rad * 0.65, randf_range(height * 0.55, height), sin(ang) * rad * 0.65)
		var land := pos + Vector3(cos(ang) * rad, -0.15, sin(ang) * rad)
		var tw := host.create_tween()
		tw.tween_property(shard, "position", peak, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(shard, "rotation", Vector3(randf() * TAU, randf() * TAU, randf() * TAU), 0.72)
		tw.tween_property(shard, "position", land, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.42)
		tw.finished.connect(func():
			if is_instance_valid(shard):
				shard.queue_free()
		)

static func spawn_emote_bubble(host: Node3D, base_pos: Vector3, icon_txt: String, label_txt: String, col: Color, emote_id: String = "") -> void:
	if host == null or not is_instance_valid(host):
		return
	var etex: Texture2D = LudoEmoteCatalog.get_emote_texture(emote_id)
	if etex != null:
		var anim: Dictionary = LudoEmoteCatalog.get_emote_anim_info(emote_id)
		var is_anim: bool = bool(anim.get("is_animated", false))
		var cols: int = maxi(1, int(anim.get("cols", 1)))
		var rows: int = maxi(1, int(anim.get("rows", 1)))
		var frames: int = maxi(1, int(anim.get("frames", 1)))
		var fps: float = clampf(float(anim.get("fps", 10.0)), 1.0, 30.0)
		var frame_w: float = maxf(32.0, float(etex.get_width()) / float(cols))

		var sp := Sprite3D.new()
		sp.texture = etex
		if is_anim:
			sp.hframes = cols
			sp.vframes = rows
			sp.frame = 0
		# Normalisasi ukuran dunia 3D (~1.65 unit) agar GIF 96/128/160px & PNG 128/256px tampil proporsional
		sp.pixel_size = clampf(1.65 / frame_w, 0.005, 0.025)
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.no_depth_test = true
		sp.transparent = true
		sp.modulate = Color(1.0, 1.0, 1.0, 1.0)
		sp.position = base_pos
		sp.scale = Vector3(0.25, 0.25, 0.25)
		host.add_child(sp)

		var dur: float = 2.05 if is_anim else 1.45
		var tws := host.create_tween()
		tws.set_parallel(true)
		tws.tween_property(sp, "scale", Vector3(1.25, 1.25, 1.25), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tws.tween_property(sp, "position:y", base_pos.y + 1.95, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tws.tween_property(sp, "modulate:a", 0.0, 0.45).set_delay(dur - 0.45)
		if is_anim:
			tws.tween_method(func(elapsed: float):
				if is_instance_valid(sp):
					sp.frame = int(floor(elapsed * fps)) % frames
			, 0.0, dur, dur)
		tws.finished.connect(func():
			if is_instance_valid(sp):
				sp.queue_free()
		)
		return
	var lbl := Label3D.new()
	lbl.text = "%s %s" % [icon_txt, label_txt]
	lbl.font = LudoEmoteCatalog.get_emoji_font()
	lbl.font_size = 76
	lbl.pixel_size = 0.011
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1.0, 1.0, 1.0, 1.0)
	lbl.outline_size = 14
	lbl.outline_modulate = col.darkened(0.55)
	lbl.position = base_pos
	lbl.scale = Vector3(0.25, 0.25, 0.25)
	host.add_child(lbl)
	var tw := host.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "scale", Vector3(1.15, 1.15, 1.15), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "position:y", base_pos.y + 1.85, 1.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.45).set_delay(1.05)
	tw.finished.connect(func():
		if is_instance_valid(lbl):
			lbl.queue_free()
	)

static func launch_throwable_3d(host: Node3D, start_p: Vector3, end_p: Vector3, kind: String, icon_txt: String, col: Color, on_impact: Callable = Callable()) -> void:
	if host == null or not is_instance_valid(host):
		return
	var proj := Node3D.new()
	proj.position = start_p
	host.add_child(proj)

	var mat_main := StandardMaterial3D.new()
	mat_main.albedo_color = col
	mat_main.emission_enabled = true
	mat_main.emission = col
	mat_main.emission_energy_multiplier = 1.6
	mat_main.roughness = 0.25

	if kind == "rocket":
		var body := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.20; cm.bottom_radius = 0.24; cm.height = 0.85
		body.mesh = cm
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.95, 0.96, 1.0)
		bmat.metallic = 0.35; bmat.roughness = 0.25
		body.material_override = bmat
		body.rotation_degrees = Vector3(90, 0, 0)
		proj.add_child(body)
		var nose := MeshInstance3D.new()
		var nm := CylinderMesh.new()
		nm.top_radius = 0.02; nm.bottom_radius = 0.21; nm.height = 0.38
		nose.mesh = nm
		nose.material_override = mat_main
		nose.position = Vector3(0.0, 0.0, -0.58)
		nose.rotation_degrees = Vector3(90, 0, 0)
		proj.add_child(nose)
		var flame := MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = 0.19; fm.height = 0.42
		flame.mesh = fm
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = Color(1.0, 0.78, 0.15)
		fmat.emission_enabled = true; fmat.emission = Color(1.0, 0.45, 0.05); fmat.emission_energy_multiplier = 3.2
		flame.material_override = fmat
		flame.position = Vector3(0.0, 0.0, 0.52)
		proj.add_child(flame)
	else:
		var orb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.32; sm.height = 0.64
		orb.mesh = sm
		orb.material_override = mat_main
		proj.add_child(orb)
		var ttex: Texture2D = LudoEmoteCatalog.get_emote_texture(kind)
		if ttex != null:
			var tsp := Sprite3D.new()
			tsp.texture = ttex
			tsp.pixel_size = 0.010
			tsp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tsp.no_depth_test = true
			tsp.transparent = true
			tsp.position = Vector3(0.0, 0.52, 0.0)
			proj.add_child(tsp)
		else:
			var tag := Label3D.new()
			tag.text = icon_txt
			tag.font = LudoEmoteCatalog.get_emoji_font()
			tag.font_size = 68
			tag.pixel_size = 0.012
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.no_depth_test = true
			tag.position = Vector3(0.0, 0.48, 0.0)
			proj.add_child(tag)

	var dur: float = 0.72
	var tw := host.create_tween()
	tw.tween_method(func(t: float):
		if not is_instance_valid(proj):
			return
		var p_now: Vector3 = start_p.lerp(end_p, t)
		p_now.y += sin(t * PI) * 4.2
		var t_next: float = minf(1.0, t + 0.03)
		var p_next: Vector3 = start_p.lerp(end_p, t_next)
		p_next.y += sin(t_next * PI) * 4.2
		proj.position = p_now
		if p_next.distance_to(p_now) > 0.001:
			proj.look_at(p_next, Vector3.UP)
	, 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.finished.connect(func():
		if is_instance_valid(proj):
			proj.queue_free()
		spawn_shockwave(host, end_p, col, 2.8)
		spawn_vfx_burst(host, end_p + Vector3(0.0, 0.4, 0.0), col, 14, 1.8, 2.0)
		if on_impact.is_valid():
			on_impact.call()
	)

static func spawn_capture_impact(host: Node3D, pos: Vector3, attacker_col: Color) -> void:
	if host == null or not is_instance_valid(host):
		return
	# Efek impact bersih di permukaan petak (tanpa pilar cahaya tinggi ke atas agar nyaman dilihat)
	spawn_shockwave(host, pos, Color(1.0, 0.26, 0.20), 2.4)
	spawn_shockwave(host, pos + Vector3(0.0, 0.08, 0.0), attacker_col.lerp(GOLD, 0.35), 1.8)
	spawn_vfx_burst(host, pos + Vector3(0.0, 0.45, 0.0), attacker_col, 14, 1.55, 1.8)

static func spawn_firework(host: Node3D, launch_pos: Vector3, col: Color, burst_height: float = 5.4) -> void:
	if host == null or not is_instance_valid(host):
		return
	var rocket := MeshInstance3D.new()
	var rm := SphereMesh.new()
	rm.radius = 0.14
	rm.height = 0.28
	rocket.mesh = rm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = col.lightened(0.3)
	rmat.emission_enabled = true
	rmat.emission = col
	rmat.emission_energy_multiplier = 3.0
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rocket.material_override = rmat
	rocket.position = launch_pos
	host.add_child(rocket)

	var apex := launch_pos + Vector3(randf_range(-0.55, 0.55), burst_height, randf_range(-0.55, 0.55))
	var rtw := host.create_tween()
	rtw.tween_property(rocket, "position", apex, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	rtw.finished.connect(func():
		if is_instance_valid(rocket):
			rocket.queue_free()
		if not is_instance_valid(host):
			return
		spawn_shockwave(host, apex, col, 2.6)
		var pal: Array = [col, GOLD, Color(1.0, 0.96, 0.80), NEON, Color(1.0, 0.36, 0.78)]
		for i in range(18):
			var sp := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.095
			sm.height = 0.19
			sp.mesh = sm
			var c_use: Color = pal[i % pal.size()] as Color
			var smat := StandardMaterial3D.new()
			smat.albedo_color = c_use
			smat.emission_enabled = true
			smat.emission = c_use
			smat.emission_energy_multiplier = 2.6
			smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			sp.material_override = smat
			sp.position = apex
			host.add_child(sp)

			var yaw: float = (float(i) / 18.0) * TAU + randf_range(-0.18, 0.18)
			var elev: float = randf_range(-0.35, 0.85)
			var rad: float = randf_range(1.6, 2.9)
			var out_p := apex + Vector3(cos(yaw) * cos(elev) * rad, sin(elev) * rad * 0.85, sin(yaw) * cos(elev) * rad)
			var fall_p := out_p + Vector3(0.0, -1.65, 0.0)
			var stw := host.create_tween()
			stw.tween_property(sp, "position", out_p, 0.36).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			stw.tween_property(sp, "position", fall_p, 0.58).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			stw.parallel().tween_property(smat, "albedo_color:a", 0.0, 0.58)
			stw.finished.connect(func():
				if is_instance_valid(sp):
					sp.queue_free()
			)
	)

static func spawn_confetti_rain(host: Node3D, center: Vector3, count: int = 28, radius: float = 4.6, drop_height: float = 5.8) -> void:
	if host == null or not is_instance_valid(host):
		return
	var pal: Array = [GOLD, NEON, Color(1.0, 0.34, 0.52), Color(0.26, 0.96, 0.58), Color(0.76, 0.44, 1.0), Color(1.0, 0.72, 0.20)]
	for i in range(count):
		var cf := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.22, 0.03, 0.13)
		cf.mesh = bm
		var c_use: Color = pal[i % pal.size()] as Color
		var mat := StandardMaterial3D.new()
		mat.albedo_color = c_use
		mat.emission_enabled = true
		mat.emission = c_use
		mat.emission_energy_multiplier = 1.25
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cf.material_override = mat
		var ang: float = randf() * TAU
		var r: float = sqrt(randf()) * radius
		var start_p := center + Vector3(cos(ang) * r, drop_height + randf_range(0.0, 2.2), sin(ang) * r)
		var end_p := center + Vector3(cos(ang) * r + randf_range(-0.9, 0.9), -0.25, sin(ang) * r + randf_range(-0.9, 0.9))
		cf.position = start_p
		cf.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		host.add_child(cf)
		var dur: float = randf_range(1.35, 2.15)
		var tw := host.create_tween()
		tw.set_parallel(true)
		tw.tween_property(cf, "position", end_p, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(cf, "rotation", cf.rotation + Vector3(randf_range(4.0, 8.0), randf_range(4.0, 8.0), randf_range(3.0, 7.0)), dur)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.45).set_delay(dur - 0.45)
		tw.chain().tween_callback(func():
			if is_instance_valid(cf):
				cf.queue_free()
		)

static func spawn_action_vfx(host: Node3D, pos: Vector3, action_kind: String, col: Color) -> void:
	if host == null or not is_instance_valid(host):
		return
	# Cincin lantai panggung mini bercahaya di bawah pion yang sedang beraksi
	spawn_shockwave(host, pos, col, 1.45)
	if action_kind == "disco" or action_kind == "breakdance" or action_kind == "victory":
		spawn_vfx_burst(host, pos + Vector3(0.0, 0.55, 0.0), col, 8, 1.05, 1.25)
	# Simbol melayang ringan (not musik / kilau / bintang) di atas pion
	var sym: String = "🎵"
	match action_kind:
		"disco":      sym = "🎶"
		"backflip":   sym = "⚡"
		"breakdance": sym = "🔥"
		"wave":       sym = "👋"
		"victory":    sym = "👑"
		"taunt":      sym = "😜"
		"spin":       sym = "✨"
		"cheer":      sym = "⭐"
	var lbl := Label3D.new()
	lbl.text = sym
	lbl.font = LudoEmoteCatalog.get_emoji_font()
	lbl.font_size = 56
	lbl.pixel_size = 0.011
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1.0, 1.0, 1.0, 1.0)
	lbl.position = pos + Vector3(randf_range(-0.18, 0.18), 1.05, randf_range(-0.18, 0.18))
	host.add_child(lbl)
	var tw := host.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y + 1.15, 1.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.45).set_delay(0.70)
	tw.chain().tween_callback(func():
		if is_instance_valid(lbl):
			lbl.queue_free()
	)
