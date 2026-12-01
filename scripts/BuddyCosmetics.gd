extends RefCounted
# BuddyCosmetics.gd — Katalog kosmetik Victory Shop (V4) & builder visual 3D/FX untuk Cup Tip Buddy.
# Murni kosmetik (tidak memengaruhi stat/damage); aman offline & ringan di GL Compatibility Android.

const SLOT_ORDER: Array = ["finish", "hat", "trail", "celeb"]

const SLOT_META: Dictionary = {
	"finish": {"label": "✨ FINISHING", "short": "Finishing"},
	"hat": {"label": "🪖 KEPALA", "short": "Kepala"},
	"trail": {"label": "⚡ JEJAK LARI", "short": "Jejak Lari"},
	"celeb": {"label": "🎆 SELEBRASI", "short": "Selebrasi"},
}

const DEFAULT_LOADOUT: Dictionary = {
	"finish": "finish_copper",
	"hat": "hat_none",
	"trail": "trail_none",
	"celeb": "celeb_classic",
}

const CATALOG: Array = [
	# 1. Finishing Kepala & Lengan Cup Tip (override material "Copper")
	{
		"item_id": "finish_copper",
		"slot": "finish",
		"title": "Tembaga Klasik",
		"subtitle": "Kilau elektroda las tembaga asli",
		"cost_vp": 0,
		"icon": "🟠",
		"color": Color(0.83, 0.45, 0.21),
		"accent": Color(1.0, 0.74, 0.45),
	},
	{
		"item_id": "finish_chrome",
		"slot": "finish",
		"title": "Chrome Titanium",
		"subtitle": "Lapisan krom perak cermin industrial",
		"cost_vp": 60,
		"icon": "⚪",
		"color": Color(0.84, 0.89, 0.96),
		"accent": Color(0.62, 0.88, 1.0),
	},
	{
		"item_id": "finish_gold",
		"slot": "finish",
		"title": "24K Gold Tip",
		"subtitle": "Ujung tembaga berlapis emas murni 24K",
		"cost_vp": 120,
		"icon": "🟡",
		"color": Color(1.0, 0.80, 0.18),
		"accent": Color(1.0, 0.94, 0.56),
	},
	{
		"item_id": "finish_plasma",
		"slot": "finish",
		"title": "Plasma Cyber",
		"subtitle": "Anodize neon cyan-ungu bercahaya",
		"cost_vp": 180,
		"icon": "🟣",
		"color": Color(0.24, 0.86, 1.0),
		"accent": Color(0.66, 0.28, 1.0),
	},

	# 2. Aksesori Kepala Buddy (menempel presisi pada node Head)
	{
		"item_id": "hat_none",
		"slot": "hat",
		"title": "Ikat Kepala Standar",
		"subtitle": "Tampilan ikat kepala tempur klasik",
		"cost_vp": 0,
		"icon": "🎀",
		"color": Color(0.22, 0.42, 0.78),
		"accent": Color(0.55, 0.78, 1.0),
	},
	{
		"item_id": "hat_visor",
		"slot": "hat",
		"title": "Topeng Las Neon",
		"subtitle": "Visor pelindung las gelap berkaca cyan menyala",
		"cost_vp": 75,
		"icon": "🥽",
		"color": Color(0.14, 0.19, 0.28),
		"accent": Color(0.14, 0.94, 1.0),
	},
	{
		"item_id": "hat_hardhat",
		"slot": "hat",
		"title": "Helm Proyek Safety",
		"subtitle": "Helm kuning pabrik dengan lampu senter dahi",
		"cost_vp": 90,
		"icon": "⛑️",
		"color": Color(1.0, 0.78, 0.10),
		"accent": Color(1.0, 0.96, 0.72),
	},
	{
		"item_id": "hat_crown",
		"slot": "hat",
		"title": "Mahkota Juara Season",
		"subtitle": "Mahkota emas 5 pucuk berpermata cyan",
		"cost_vp": 160,
		"icon": "👑",
		"color": Color(1.0, 0.82, 0.16),
		"accent": Color(0.20, 0.95, 1.0),
	},

	# 3. Jejak Langkah Lari (partikel ringan di Unit.gd)
	{
		"item_id": "trail_none",
		"slot": "trail",
		"title": "Tanpa Jejak",
		"subtitle": "Langkah taktis tanpa jejak cahaya",
		"cost_vp": 0,
		"icon": "👣",
		"color": Color(0.36, 0.44, 0.56),
		"accent": Color(0.58, 0.66, 0.78),
	},
	{
		"item_id": "trail_sparks",
		"slot": "trail",
		"title": "Percikan Api Las",
		"subtitle": "Bunga api las tembaga memercik tiap langkah",
		"cost_vp": 70,
		"icon": "🔥",
		"color": Color(1.0, 0.52, 0.14),
		"accent": Color(1.0, 0.86, 0.30),
	},
	{
		"item_id": "trail_holo",
		"slot": "trail",
		"title": "Cincin Hologram",
		"subtitle": "Gelombang cincin neon cyan di pijakan kaki",
		"cost_vp": 110,
		"icon": "💠",
		"color": Color(0.14, 0.92, 1.0),
		"accent": Color(0.45, 0.98, 1.0),
	},
	{
		"item_id": "trail_solar",
		"slot": "trail",
		"title": "Jejak Solar Emas",
		"subtitle": "Serpihan cahaya emas berkilau saat berlari",
		"cost_vp": 150,
		"icon": "✨",
		"color": Color(1.0, 0.84, 0.18),
		"accent": Color(1.0, 0.95, 0.64),
	},

	# 4. Efek Panggung Selebrasi (VictoryShowcase.gd)
	{
		"item_id": "celeb_classic",
		"slot": "celeb",
		"title": "Panggung Klasik",
		"subtitle": "Sorot emas-cyan & konfeti juara standar",
		"cost_vp": 0,
		"icon": "🎉",
		"color": Color(0.20, 0.76, 1.0),
		"accent": Color(1.0, 0.84, 0.18),
	},
	{
		"item_id": "celeb_weldstorm",
		"slot": "celeb",
		"title": "Badai Las Tembaga",
		"subtitle": "Pancuran bunga api las oranye & kilat biru",
		"cost_vp": 85,
		"icon": "⚡",
		"color": Color(1.0, 0.48, 0.12),
		"accent": Color(0.24, 0.88, 1.0),
	},
	{
		"item_id": "celeb_cyberneon",
		"slot": "celeb",
		"title": "Cyber Matrix Neon",
		"subtitle": "Pilar magenta-cyan & gelombang cincin hologram",
		"cost_vp": 130,
		"icon": "🌌",
		"color": Color(0.92, 0.24, 0.88),
		"accent": Color(0.14, 0.96, 1.0),
	},
	{
		"item_id": "celeb_royal",
		"slot": "celeb",
		"title": "Royal Golden Finale",
		"subtitle": "Hujan bintang emas 24K & putaran juara 360°",
		"cost_vp": 200,
		"icon": "🏆",
		"color": Color(1.0, 0.82, 0.16),
		"accent": Color(1.0, 0.96, 0.66),
	},
]

static func default_owned() -> Array:
	var out: Array = []
	for it in CATALOG:
		if int(it.get("cost_vp", 0)) <= 0:
			out.append(String(it["item_id"]))
	return out

static func get_item(item_id: String) -> Dictionary:
	for it in CATALOG:
		if String(it["item_id"]) == item_id:
			return it
	return {}

static func items_for_slot(slot: String, server_catalog: Array = []) -> Array:
	var price_override: Dictionary = {}
	var title_override: Dictionary = {}
	var sub_override: Dictionary = {}
	for sc in server_catalog:
		if sc is Dictionary:
			var sid: String = String(sc.get("item_id", ""))
			if sid != "":
				price_override[sid] = int(sc.get("cost_vp", 0))
				if String(sc.get("title", "")) != "":
					title_override[sid] = String(sc["title"])
				if String(sc.get("subtitle", "")) != "":
					sub_override[sid] = String(sc["subtitle"])
	var out: Array = []
	for it in CATALOG:
		if String(it["slot"]) == slot:
			var cp: Dictionary = (it as Dictionary).duplicate(true)
			var iid: String = String(cp["item_id"])
			if price_override.has(iid):
				cp["cost_vp"] = int(price_override[iid])
			if title_override.has(iid):
				cp["title"] = String(title_override[iid])
			if sub_override.has(iid):
				cp["subtitle"] = String(sub_override[iid])
			out.append(cp)
	return out

static func sanitize_loadout(raw: Variant) -> Dictionary:
	var out: Dictionary = DEFAULT_LOADOUT.duplicate(true)
	if raw is Dictionary:
		var d: Dictionary = raw as Dictionary
		for slot in SLOT_ORDER:
			var val: String = String(d.get(slot, out[slot])).strip_edges()
			var info: Dictionary = get_item(val)
			if not info.is_empty() and String(info["slot"]) == slot:
				out[slot] = val
	return out

static func finish_material(finish_id: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	match finish_id:
		"finish_chrome":
			mat.albedo_color = Color(0.88, 0.92, 0.98)
			mat.metallic = 0.94
			mat.roughness = 0.12
		"finish_gold":
			mat.albedo_color = Color(1.0, 0.80, 0.18)
			mat.metallic = 0.92
			mat.roughness = 0.16
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.72, 0.10)
			mat.emission_energy_multiplier = 0.35
		"finish_plasma":
			mat.albedo_color = Color(0.20, 0.86, 1.0)
			mat.metallic = 0.82
			mat.roughness = 0.18
			mat.emission_enabled = true
			mat.emission = Color(0.46, 0.22, 1.0)
			mat.emission_energy_multiplier = 0.85
		_:
			mat.albedo_color = Color(0.83, 0.45, 0.21)
			mat.metallic = 0.78
			mat.roughness = 0.26
	return mat

static func apply_finish(root: Node, finish_id: String) -> void:
	if root == null:
		return
	var mat: StandardMaterial3D = finish_material(finish_id)
	_apply_finish_recursive(root, mat)

static func _apply_finish_recursive(node: Node, mat: StandardMaterial3D) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var base_m: Material = mi.mesh.surface_get_material(s)
				if base_m != null and base_m.resource_name.contains("Copper"):
					mi.set_surface_override_material(s, mat)
	for ch in node.get_children():
		_apply_finish_recursive(ch, mat)

static func apply_hat(head_node: Node3D, hat_id: String) -> void:
	if head_node == null or not is_instance_valid(head_node):
		return
	var old: Node = head_node.get_node_or_null("BuddyHatCosmetic")
	if old != null:
		old.queue_free()
	if hat_id == "" or hat_id == "hat_none":
		return

	var holder := Node3D.new()
	holder.name = "BuddyHatCosmetic"
	head_node.add_child(holder)

	match hat_id:
		"hat_visor":
			# Topeng Las Neon: pelindung gelap melengkung + kaca visor cyan menyala di atas alis
			var frame_mat := StandardMaterial3D.new()
			frame_mat.albedo_color = Color(0.11, 0.14, 0.20)
			frame_mat.metallic = 0.75
			frame_mat.roughness = 0.28

			var glass_mat := StandardMaterial3D.new()
			glass_mat.albedo_color = Color(0.12, 0.94, 1.0)
			glass_mat.emission_enabled = true
			glass_mat.emission = Color(0.12, 0.94, 1.0)
			glass_mat.emission_energy_multiplier = 1.9
			glass_mat.roughness = 0.12

			var shield := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(0.94, 0.34, 0.22)
			shield.mesh = sm
			shield.position = Vector3(0.0, 0.62, -0.58)
			shield.rotation.x = -0.22
			shield.material_override = frame_mat
			holder.add_child(shield)

			var lens := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(0.76, 0.17, 0.08)
			lens.mesh = lm
			lens.position = Vector3(0.0, 0.61, -0.68)
			lens.rotation.x = -0.22
			lens.material_override = glass_mat
			holder.add_child(lens)

			var strap := MeshInstance3D.new()
			var st := TorusMesh.new()
			st.inner_radius = 0.56
			st.outer_radius = 0.67
			st.rings = 24
			strap.mesh = st
			strap.position = Vector3(0.0, 0.66, 0.0)
			strap.material_override = frame_mat
			holder.add_child(strap)

		"hat_hardhat":
			# Helm Proyek Safety kuning pabrik + brim depan + lampu dahi LED
			var yellow_mat := StandardMaterial3D.new()
			yellow_mat.albedo_color = Color(1.0, 0.78, 0.08)
			yellow_mat.metallic = 0.25
			yellow_mat.roughness = 0.24

			var dark_mat := StandardMaterial3D.new()
			dark_mat.albedo_color = Color(0.14, 0.16, 0.20)
			dark_mat.metallic = 0.55

			var lamp_mat := StandardMaterial3D.new()
			lamp_mat.albedo_color = Color(0.95, 1.0, 0.88)
			lamp_mat.emission_enabled = true
			lamp_mat.emission = Color(0.92, 0.98, 1.0)
			lamp_mat.emission_energy_multiplier = 2.4

			var dome := MeshInstance3D.new()
			var dm := SphereMesh.new()
			dm.radius = 0.64
			dm.height = 0.72
			dm.radial_segments = 24
			dm.rings = 12
			dome.mesh = dm
			dome.position = Vector3(0.0, 0.96, 0.0)
			dome.material_override = yellow_mat
			holder.add_child(dome)

			var ridge := MeshInstance3D.new()
			var rm := BoxMesh.new()
			rm.size = Vector3(0.16, 0.18, 0.96)
			ridge.mesh = rm
			ridge.position = Vector3(0.0, 1.24, 0.0)
			ridge.material_override = yellow_mat
			holder.add_child(ridge)

			var brim := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.74
			bm.bottom_radius = 0.78
			bm.height = 0.07
			bm.radial_segments = 24
			brim.mesh = bm
			brim.position = Vector3(0.0, 0.90, -0.10)
			brim.material_override = yellow_mat
			holder.add_child(brim)

			var lamp_box := MeshInstance3D.new()
			var lbm := BoxMesh.new()
			lbm.size = Vector3(0.24, 0.16, 0.14)
			lamp_box.mesh = lbm
			lamp_box.position = Vector3(0.0, 1.06, -0.60)
			lamp_box.material_override = dark_mat
			holder.add_child(lamp_box)

			var lamp_glow := MeshInstance3D.new()
			var lgm := CylinderMesh.new()
			lgm.top_radius = 0.075
			lgm.bottom_radius = 0.075
			lgm.height = 0.04
			lamp_glow.mesh = lgm
			lamp_glow.position = Vector3(0.0, 1.06, -0.67)
			lamp_glow.rotation.x = PI * 0.5
			lamp_glow.material_override = lamp_mat
			holder.add_child(lamp_glow)

		"hat_crown":
			# Mahkota Juara Season: cincin emas + 5 pucuk runcing + permata neon cyan
			var gold_mat := StandardMaterial3D.new()
			gold_mat.albedo_color = Color(1.0, 0.82, 0.16)
			gold_mat.metallic = 0.92
			gold_mat.roughness = 0.16
			gold_mat.emission_enabled = true
			gold_mat.emission = Color(1.0, 0.74, 0.12)
			gold_mat.emission_energy_multiplier = 0.45

			var gem_mat := StandardMaterial3D.new()
			gem_mat.albedo_color = Color(0.18, 0.96, 1.0)
			gem_mat.emission_enabled = true
			gem_mat.emission = Color(0.18, 0.96, 1.0)
			gem_mat.emission_energy_multiplier = 2.2

			var band := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.42
			bm.bottom_radius = 0.39
			bm.height = 0.16
			bm.radial_segments = 20
			band.mesh = bm
			band.position = Vector3(0.0, 1.14, 0.0)
			band.material_override = gold_mat
			holder.add_child(band)

			for i in range(5):
				var ang: float = -PI * 0.5 + TAU * float(i) / 5.0
				var spike := MeshInstance3D.new()
				var spm := CylinderMesh.new()
				spm.top_radius = 0.015
				spm.bottom_radius = 0.11
				spm.height = 0.28 if i == 0 else 0.22
				spm.radial_segments = 6
				spike.mesh = spm
				spike.position = Vector3(cos(ang) * 0.36, 1.31 if i == 0 else 1.28, sin(ang) * 0.36)
				spike.material_override = gold_mat
				holder.add_child(spike)

			var gem := MeshInstance3D.new()
			var gm := BoxMesh.new()
			gm.size = Vector3(0.12, 0.12, 0.08)
			gem.mesh = gm
			gem.position = Vector3(0.0, 1.15, -0.41)
			gem.rotation.z = PI * 0.25
			gem.material_override = gem_mat
			holder.add_child(gem)

static func apply_to_buddy(buddy_root: Node3D, head_node: Node3D, loadout: Dictionary) -> void:
	var ld: Dictionary = sanitize_loadout(loadout)
	if buddy_root != null and is_instance_valid(buddy_root):
		apply_finish(buddy_root, String(ld["finish"]))
	if head_node != null and is_instance_valid(head_node):
		apply_hat(head_node, String(ld["hat"]))

static func spawn_trail_step(scene_root: Node, world_pos: Vector3, trail_id: String) -> void:
	if scene_root == null or not is_instance_valid(scene_root) or trail_id == "" or trail_id == "trail_none":
		return
	if trail_id == "trail_holo":
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.26
		tm.outer_radius = 0.34
		tm.rings = 14
		tm.ring_segments = 6
		ring.mesh = tm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.14, 0.94, 1.0, 0.78)
		mat.emission_enabled = true
		mat.emission = Color(0.14, 0.94, 1.0)
		mat.emission_energy_multiplier = 2.0
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring.material_override = mat
		scene_root.add_child(ring)
		ring.global_position = world_pos + Vector3(0.0, 0.08, 0.0)
		var tw := ring.create_tween()
		tw.tween_property(ring, "scale", Vector3(2.1, 1.0, 2.1), 0.36).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.36)
		tw.tween_callback(ring.queue_free)
		return

	var is_solar: bool = (trail_id == "trail_solar")
	var col: Color = Color(1.0, 0.86, 0.22) if is_solar else Color(1.0, 0.56, 0.16)
	for _i in range(2):
		var sp := MeshInstance3D.new()
		var bm := BoxMesh.new()
		var sz: float = 0.12 if is_solar else 0.09
		bm.size = Vector3(sz, sz, sz)
		sp.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 2.2
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sp.material_override = mat
		scene_root.add_child(sp)
		var off := Vector3(randf_range(-0.35, 0.35), 0.14, randf_range(-0.35, 0.35))
		sp.global_position = world_pos + off
		sp.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		var end_pos: Vector3 = sp.global_position + Vector3(randf_range(-0.45, 0.45), randf_range(0.45, 0.95), randf_range(-0.45, 0.45))
		var tw := sp.create_tween()
		tw.tween_property(sp, "global_position", end_pos, 0.32).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(sp, "scale", Vector3(0.15, 0.15, 0.15), 0.32)
		tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.32)
		tw.tween_callback(sp.queue_free)

static func celeb_theme(celeb_id: String) -> Dictionary:
	match celeb_id:
		"celeb_weldstorm":
			return {
				"accent": Color(1.0, 0.52, 0.14),
				"rim": Color(0.18, 0.88, 1.0),
				"firework_cols": [
					Color(1.0, 0.56, 0.14), Color(1.0, 0.84, 0.24),
					Color(0.20, 0.92, 1.0), Color(1.0, 0.36, 0.12),
				],
				"spin_boost": false,
				"pulse_rings": true,
			}
		"celeb_cyberneon":
			return {
				"accent": Color(0.94, 0.24, 0.90),
				"rim": Color(0.14, 0.96, 1.0),
				"firework_cols": [
					Color(0.94, 0.24, 0.90), Color(0.14, 0.96, 1.0),
					Color(0.56, 0.32, 1.0), Color(0.24, 1.0, 0.72),
				],
				"spin_boost": false,
				"pulse_rings": true,
			}
		"celeb_royal":
			return {
				"accent": Color(1.0, 0.84, 0.18),
				"rim": Color(1.0, 0.92, 0.52),
				"firework_cols": [
					Color(1.0, 0.86, 0.18), Color(1.0, 0.96, 0.60),
					Color(1.0, 0.68, 0.12), Color(0.96, 0.98, 1.0),
				],
				"spin_boost": true,
				"pulse_rings": true,
			}
		_:
			return {
				"accent": Color(1.0, 0.84, 0.18),
				"rim": Color(0.24, 0.90, 1.0),
				"firework_cols": [
					Color(1.0, 0.84, 0.16), Color(0.20, 0.94, 1.0),
					Color(1.0, 0.32, 0.58), Color(0.24, 0.96, 0.48), Color(1.0, 0.56, 0.14),
				],
				"spin_boost": false,
				"pulse_rings": false,
			}
