extends RefCounted
# LudoCatalog.gd — Katalog & loader JSON modular untuk papan Ludo 3D.
# Membaca papan bawaan di res://modes/ludo/boards/*.json dan papan DLC di user://dlc/ludo/*.json.

const BUILTIN_DIR: String = "res://modes/ludo/boards"
const DLC_DIR: String = "user://dlc/ludo"
const BUILTIN_ORDER: Array = ["sky_island", "candi_nusantara", "rumah_adat", "candy_lollipop", "copper_lab", "royal_gold", "neon_nexus"]
const DEFAULT_BOARD_ID: String = "sky_island"

const DLC_DICE_DIR: String = "user://dlc/dice"
const BUILTIN_DICE_ORDER: Array = ["classic", "copper_neon", "gold_24k", "cyber_carbon"]
const DEFAULT_DICE_ID: String = "classic"

const DLC_FLAG_DIR: String = "user://dlc/flags"
const BUILTIN_FLAG_ORDER: Array = ["classic", "royal_crown", "neon_cyber", "flame_star"]
const DEFAULT_FLAG_ID: String = "classic"

const BUILTIN_FLAGS: Dictionary = {
	"classic": {
		"title": "Klasik Tim",
		"pattern": "stripe",
		"pole_color": "#dce6f5",
		"accent_color": "#ffffff",
		"emission_energy": 0.14,
		"tint_with_team": true,
	},
	"royal_crown": {
		"title": "Royal Crown",
		"pattern": "crown",
		"pole_color": "#ffcc29",
		"accent_color": "#ffd84d",
		"emission_energy": 0.22,
		"tint_with_team": true,
	},
	"neon_cyber": {
		"title": "Neon Cyber",
		"pattern": "cyber",
		"pole_color": "#28dcff",
		"accent_color": "#28dcff",
		"emission_energy": 0.36,
		"tint_with_team": true,
	},
	"flame_star": {
		"title": "Bintang Juara",
		"pattern": "star",
		"pole_color": "#f5b014",
		"accent_color": "#fff2a8",
		"emission_energy": 0.24,
		"tint_with_team": true,
	},
}

const BUILTIN_DICE: Dictionary = {
	"classic": {
		"title": "Klasik Putih",
		"base_color": "#f2f5fb",
		"pip_color": "#12329e",
		"metallic": 0.04,
		"roughness": 0.42,
		"emission_energy": 0.0,
		"pip_emission": 0.0,
		"show_pips": true,
	},
	"copper_neon": {
		"title": "Copper Neon",
		"base_color": "#d67236",
		"pip_color": "#26ecff",
		"metallic": 0.72,
		"roughness": 0.22,
		"emission_energy": 0.18,
		"pip_emission": 1.40,
		"show_pips": true,
	},
	"gold_24k": {
		"title": "24K Gold",
		"base_color": "#ffcc29",
		"pip_color": "#1c1204",
		"metallic": 0.88,
		"roughness": 0.16,
		"emission_energy": 0.24,
		"pip_emission": 0.10,
		"show_pips": true,
	},
	"cyber_carbon": {
		"title": "Cyber Carbon",
		"base_color": "#1b2438",
		"pip_color": "#ff38b8",
		"metallic": 0.45,
		"roughness": 0.28,
		"emission_energy": 0.12,
		"pip_emission": 1.65,
		"show_pips": true,
	},
}

static func _get_singleton(node_name: String) -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("/root/" + node_name)
	return null

static func list_board_ids() -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	for bid in BUILTIN_ORDER:
		var s: String = String(bid)
		seen[s] = true
		out.append(s)

	# Pindai JSON tambahan di folder bawaan bila ada
	var da_b := DirAccess.open(BUILTIN_DIR)
	if da_b != null:
		var extra_b: Array = []
		for fn in da_b.get_files():
			var f: String = String(fn)
			if f.ends_with(".json"):
				var mid: String = f.trim_suffix(".json")
				if mid != "" and not seen.has(mid):
					seen[mid] = true
					extra_b.append(mid)
		extra_b.sort()
		for eid in extra_b:
			out.append(eid)

	# Pindai papan DLC dari user://dlc/ludo/*.json
	var da_d := DirAccess.open(DLC_DIR)
	if da_d != null:
		var dlc_ids: Array = []
		for fn in da_d.get_files():
			var f: String = String(fn)
			if f.ends_with(".json"):
				var mid: String = f.trim_suffix(".json")
				if mid != "" and not seen.has(mid):
					seen[mid] = true
					dlc_ids.append(mid)
		dlc_ids.sort()
		for did in dlc_ids:
			out.append(did)

	# Sertakan juga paket DLC kind="ludo" yang terdaftar di manifest DlcManager (meski belum terunduh/terkunci)
	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_packages"):
		var pkgs: Array = dlc.call("get_packages") as Array
		for p_var in pkgs:
			if p_var is Dictionary:
				var pkg: Dictionary = p_var as Dictionary
				if String(pkg.get("kind", "")).strip_edges().to_lower() == "ludo":
					var pid: String = String(pkg.get("id", "")).strip_edges().to_lower()
					if pid != "" and not seen.has(pid):
						seen[pid] = true
						out.append(pid)
	return out

static func _read_json_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var raw: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}

static func is_dlc_board(board_id: String) -> bool:
	var bid: String = board_id.strip_edges().to_lower()
	return not BUILTIN_ORDER.has(bid) and not FileAccess.file_exists("%s/%s.json" % [BUILTIN_DIR, bid])

static func load_board(board_id: String) -> Dictionary:
	var bid: String = board_id.strip_edges().to_lower()
	if bid == "":
		bid = DEFAULT_BOARD_ID
	# Prioritas 1: DLC override di user://dlc/ludo/<id>.json
	var dlc_path: String = "%s/%s.json" % [DLC_DIR, bid]
	var data: Dictionary = _read_json_file(dlc_path)
	if data.is_empty():
		# Prioritas 2: Built-in di res://modes/ludo/boards/<id>.json
		var built_path: String = "%s/%s.json" % [BUILTIN_DIR, bid]
		data = _read_json_file(built_path)
	if data.is_empty() and bid != DEFAULT_BOARD_ID:
		data = _read_json_file("%s/%s.json" % [BUILTIN_DIR, DEFAULT_BOARD_ID])
	if data.is_empty():
		return _fallback_def(bid)
	data["id"] = String(data.get("id", bid))
	return data

static func get_board_title(board_id: String) -> String:
	var d: Dictionary = load_board(board_id)
	var ttl: String = String(d.get("title", "")).strip_edges()
	if ttl != "":
		return ttl
	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_package"):
		var pkg: Dictionary = dlc.call("get_package", board_id) as Dictionary
		var pt: String = String(pkg.get("title", "")).strip_edges()
		if pt != "":
			return pt
	return board_id.replace("_", " ").capitalize()

static func get_board_subtitle(board_id: String) -> String:
	var d: Dictionary = load_board(board_id)
	return String(d.get("subtitle", "Arena papan Ludo 3D modular")).strip_edges()

static func get_thumb_texture(board_id: String) -> Texture2D:
	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_thumb_texture"):
		var tex: Texture2D = dlc.call("get_thumb_texture", board_id) as Texture2D
		if tex != null:
			return tex
	if ResourceLoader.exists("res://assets/modes/poster_ludo.jpg"):
		return load("res://assets/modes/poster_ludo.jpg") as Texture2D
	return null

static func get_lock_info(board_id: String) -> Dictionary:
	var bid: String = board_id.strip_edges().to_lower()
	if not is_dlc_board(bid):
		return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": ""}
	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_lock_info"):
		var info: Dictionary = (dlc.call("get_lock_info", bid) as Dictionary).duplicate()
		info["buy_id"] = "dlc_" + bid
		return info
	return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": ""}

static func _fallback_def(bid: String) -> Dictionary:
	return {
		"id": bid,
		"title": "Cyber Sky Island",
		"subtitle": "Panggung langit futuristik The Cup Tip",
		"version": 1,
		"environment": {
			"sky_top": "#1c6ee8",
			"sky_horizon": "#7ad0ff",
			"ground_bottom": "#19386b",
			"ambient_color": "#b8dcff",
			"ambient_energy": 0.34,
			"sun_color": "#fff8e8",
			"sun_energy": 0.62,
			"fog_color": "#6ec2ff",
			"fog_density": 0.0022,
			"lut_preset": "cinematic_day",
		},
		"board": {
			"frame_color": "#1a2848",
			"trim_color": "#28dcff",
			"tile_color": "#eef4ff",
			"tile_alt_color": "#d5e4fa",
			"star_color": "#ffd84d",
			"center_color": "#1b3466",
			"crown_color": "#ffc824",
			"tile_height": 0.24,
			"glow_intensity": 1.2,
			"tile_style": "futuristic",
			"yard_elevation": 0.42,
			"center_style": "blackhole",
			"lounge_enabled": true,
			"team_colors": ["#e62e3d", "#2478ff", "#24c25e", "#f7be1c"],
		},
		"rules": {
			"bonus_on_six": true,
			"bonus_on_capture": true,
			"safe_stars": [0, 8, 13, 21, 26, 34, 39, 47],
		},
		"props": [],
	}


# ---------------------------------------------------------------- KATALOG SKIN DADU 3D (BAWAAN + DLC TEXTURE)
static func list_dice_ids() -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	for did in BUILTIN_DICE_ORDER:
		var s: String = String(did)
		seen[s] = true
		out.append(s)

	var da := DirAccess.open(DLC_DICE_DIR)
	if da != null:
		var extra: Array = []
		for fn in da.get_files():
			var f: String = String(fn)
			var base: String = f.get_basename().strip_edges().to_lower()
			var ext: String = f.get_extension().to_lower()
			if base != "" and ext in ["img", "png", "jpg", "jpeg", "webp", "json"] and not seen.has(base):
				seen[base] = true
				extra.append(base)
		extra.sort()
		for eid in extra:
			out.append(eid)

	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_packages"):
		var pkgs: Array = dlc.call("get_packages") as Array
		for p_var in pkgs:
			if p_var is Dictionary:
				var pkg: Dictionary = p_var as Dictionary
				if String(pkg.get("kind", "")).strip_edges().to_lower() == "dice":
					var pid: String = String(pkg.get("id", "")).strip_edges().to_lower()
					if pid != "" and not seen.has(pid):
						seen[pid] = true
						out.append(pid)
	return out

static func is_dlc_dice(dice_id: String) -> bool:
	var did: String = dice_id.strip_edges().to_lower()
	return not BUILTIN_DICE.has(did)

static func get_dice_title(dice_id: String) -> String:
	var did: String = dice_id.strip_edges().to_lower()
	if BUILTIN_DICE.has(did):
		return String((BUILTIN_DICE[did] as Dictionary).get("title", did.capitalize()))
	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_package"):
		var pkg: Dictionary = dlc.call("get_package", did) as Dictionary
		var pt: String = String(pkg.get("title", "")).strip_edges()
		if pt != "":
			return pt
	var jd: Dictionary = _read_json_file("%s/%s.json" % [DLC_DICE_DIR, did])
	if jd.is_empty():
		jd = _read_json_file("%s/%s.img" % [DLC_DICE_DIR, did])
	var jt: String = String(jd.get("title", "")).strip_edges()
	if jt != "":
		return jt
	return did.replace("_", " ").capitalize()

static func get_dice_lock_info(dice_id: String) -> Dictionary:
	var did: String = dice_id.strip_edges().to_lower()
	if not is_dlc_dice(did):
		return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": ""}
	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_lock_info"):
		var info: Dictionary = (dlc.call("get_lock_info", did) as Dictionary).duplicate()
		info["buy_id"] = "dlc_" + did
		return info
	return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": ""}

static func load_image_texture_from_file(path: String) -> Texture2D:
	if path == "" or not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var buf: PackedByteArray = f.get_buffer(f.get_length())
	f.close()
	if buf.size() < 8:
		return null
	var img := Image.new()
	var err: int = ERR_FILE_UNRECOGNIZED
	if buf[0] == 0x89 and buf[1] == 0x50 and buf[2] == 0x4E and buf[3] == 0x47:
		err = img.load_png_from_buffer(buf)
	elif buf[0] == 0xFF and buf[1] == 0xD8:
		err = img.load_jpg_from_buffer(buf)
	elif buf.size() >= 12 and buf[0] == 0x52 and buf[1] == 0x49 and buf[2] == 0x46 and buf[3] == 0x46 and buf[8] == 0x57 and buf[9] == 0x45 and buf[10] == 0x42 and buf[11] == 0x50:
		err = img.load_webp_from_buffer(buf)
	if err != OK:
		return null
	return ImageTexture.create_from_image(img)

static func _resolve_dice_texture(tex_val: Variant) -> Texture2D:
	if tex_val is Texture2D:
		return tex_val as Texture2D
	if tex_val is String:
		var tp: String = String(tex_val).strip_edges()
		if tp == "":
			return null
		if tp.begins_with("res://"):
			if ResourceLoader.exists(tp):
				return load(tp) as Texture2D
			return null
		var tex: Texture2D = load_image_texture_from_file(tp)
		if tex != null:
			return tex
		if not tp.begins_with("user://") and not tp.begins_with("/"):
			return load_image_texture_from_file("%s/%s" % [DLC_DICE_DIR, tp])
		return null
	return null

static func load_dice_def(dice_id: String) -> Dictionary:
	var did: String = dice_id.strip_edges().to_lower()
	if did == "":
		did = DEFAULT_DICE_ID
	if BUILTIN_DICE.has(did):
		var cp: Dictionary = (BUILTIN_DICE[did] as Dictionary).duplicate(true)
		cp["id"] = did
		return cp

	# Cek file JSON config di user://dlc/dice/<id>.json (atau fallback <id>.img dari URL proxy)
	var jd: Dictionary = _read_json_file("%s/%s.json" % [DLC_DICE_DIR, did])
	if jd.is_empty():
		jd = _read_json_file("%s/%s.img" % [DLC_DICE_DIR, did])
	if not jd.is_empty():
		jd["id"] = did
		if jd.has("texture"):
			var resolved_tex: Texture2D = _resolve_dice_texture(jd["texture"])
			if resolved_tex != null:
				jd["texture"] = resolved_tex
			else:
				jd.erase("texture")
		if not jd.has("texture"):
			for ext in ["img", "png", "jpg", "jpeg", "webp"]:
				var tp: String = "%s/%s.%s" % [DLC_DICE_DIR, did, ext]
				var tex: Texture2D = load_image_texture_from_file(tp)
				if tex != null:
					jd["texture"] = tex
					break
		return jd

	# Cek file gambar tekstur langsung (hasil unduhan DlcManager kind="dice" ke .img/.png/.jpg/.webp)
	for ext in ["img", "png", "jpg", "jpeg", "webp"]:
		var ip: String = "%s/%s.%s" % [DLC_DICE_DIR, did, ext]
		var tex: Texture2D = load_image_texture_from_file(ip)
		if tex != null:
			return {
				"id": did,
				"title": get_dice_title(did),
				"base_color": "#ffffff",
				"pip_color": "#111b36",
				"metallic": 0.18,
				"roughness": 0.24,
				"emission_energy": 0.08,
				"pip_emission": 0.30,
				"show_pips": true,
				"texture": tex,
			}

	var fb: Dictionary = (BUILTIN_DICE[DEFAULT_DICE_ID] as Dictionary).duplicate(true)
	fb["id"] = DEFAULT_DICE_ID
	return fb


# ---------------------------------------------------------------- KATALOG BENDERA MARKAS 3D (BAWAAN + DLC + BATTLE PASS)
static func list_flag_ids() -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	for fid in BUILTIN_FLAG_ORDER:
		var s: String = String(fid)
		seen[s] = true
		out.append(s)

	var da := DirAccess.open(DLC_FLAG_DIR)
	if da != null:
		var extra: Array = []
		for fn in da.get_files():
			var f: String = String(fn)
			var base: String = f.get_basename().strip_edges().to_lower()
			var ext: String = f.get_extension().to_lower()
			if base != "" and ext in ["img", "png", "jpg", "jpeg", "webp", "json"] and not seen.has(base):
				seen[base] = true
				extra.append(base)
		extra.sort()
		for eid in extra:
			out.append(eid)

	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_packages"):
		var pkgs: Array = dlc.call("get_packages") as Array
		for p_var in pkgs:
			if p_var is Dictionary:
				var pkg: Dictionary = p_var as Dictionary
				if String(pkg.get("kind", "")).strip_edges().to_lower() == "flag":
					var pid: String = String(pkg.get("id", "")).strip_edges().to_lower()
					if pid != "" and not seen.has(pid):
						seen[pid] = true
						out.append(pid)
	return out

static func is_dlc_flag(flag_id: String) -> bool:
	var fid: String = flag_id.strip_edges().to_lower()
	return not BUILTIN_FLAGS.has(fid)

static func get_flag_title(flag_id: String) -> String:
	var fid: String = flag_id.strip_edges().to_lower()
	if BUILTIN_FLAGS.has(fid):
		return String((BUILTIN_FLAGS[fid] as Dictionary).get("title", fid.capitalize()))
	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_package"):
		var pkg: Dictionary = dlc.call("get_package", fid) as Dictionary
		var pt: String = String(pkg.get("title", "")).strip_edges()
		if pt != "":
			return pt
	var jd: Dictionary = _read_json_file("%s/%s.json" % [DLC_FLAG_DIR, fid])
	if jd.is_empty():
		jd = _read_json_file("%s/%s.img" % [DLC_FLAG_DIR, fid])
	var jt: String = String(jd.get("title", "")).strip_edges()
	if jt != "":
		return jt
	return fid.replace("_", " ").capitalize()

static func get_flag_lock_info(flag_id: String) -> Dictionary:
	var fid: String = flag_id.strip_edges().to_lower()
	if not is_dlc_flag(fid):
		return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": ""}
	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_lock_info"):
		var info: Dictionary = (dlc.call("get_lock_info", fid) as Dictionary).duplicate()
		info["buy_id"] = "dlc_" + fid
		return info
	return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": ""}

static func _resolve_flag_texture(tex_val: Variant) -> Texture2D:
	if tex_val is Texture2D:
		return tex_val as Texture2D
	if tex_val is String:
		var tp: String = String(tex_val).strip_edges()
		if tp == "":
			return null
		if tp.begins_with("res://"):
			if ResourceLoader.exists(tp):
				return load(tp) as Texture2D
			return null
		var tex: Texture2D = load_image_texture_from_file(tp)
		if tex != null:
			return tex
		if not tp.begins_with("user://") and not tp.begins_with("/"):
			return load_image_texture_from_file("%s/%s" % [DLC_FLAG_DIR, tp])
		return null
	return null

static func load_flag_def(flag_id: String) -> Dictionary:
	var fid: String = flag_id.strip_edges().to_lower()
	if fid == "":
		fid = DEFAULT_FLAG_ID
	if BUILTIN_FLAGS.has(fid):
		var cp: Dictionary = (BUILTIN_FLAGS[fid] as Dictionary).duplicate(true)
		cp["id"] = fid
		return cp

	var jd: Dictionary = _read_json_file("%s/%s.json" % [DLC_FLAG_DIR, fid])
	if jd.is_empty():
		jd = _read_json_file("%s/%s.img" % [DLC_FLAG_DIR, fid])
	if not jd.is_empty():
		jd["id"] = fid
		if jd.has("texture"):
			var resolved_tex: Texture2D = _resolve_flag_texture(jd["texture"])
			if resolved_tex != null:
				jd["texture"] = resolved_tex
			else:
				jd.erase("texture")
		if not jd.has("texture"):
			for ext in ["img", "png", "jpg", "jpeg", "webp"]:
				var tp: String = "%s/%s.%s" % [DLC_FLAG_DIR, fid, ext]
				var tex: Texture2D = load_image_texture_from_file(tp)
				if tex != null:
					jd["texture"] = tex
					break
		return jd

	for ext in ["img", "png", "jpg", "jpeg", "webp"]:
		var ip: String = "%s/%s.%s" % [DLC_FLAG_DIR, fid, ext]
		var tex: Texture2D = load_image_texture_from_file(ip)
		if tex != null:
			return {
				"id": fid,
				"title": get_flag_title(fid),
				"pattern": "custom",
				"pole_color": "#ffd236",
				"accent_color": "#ffffff",
				"emission_energy": 0.16,
				"tint_with_team": false,
				"texture": tex,
			}

	var fb: Dictionary = (BUILTIN_FLAGS[DEFAULT_FLAG_ID] as Dictionary).duplicate(true)
	fb["id"] = DEFAULT_FLAG_ID
	return fb


# ---------------------------------------------------------------- LOADER BACKGROUND PEMANDANGAN (LOKAL + DLC)
static func get_backdrop_cache_path(board_id: String) -> String:
	var bid: String = board_id.strip_edges().to_lower()
	if bid == "":
		bid = DEFAULT_BOARD_ID
	return "%s/%s_bg.img" % [DLC_DIR, bid]

static func resolve_backdrop_texture(board_id: String, board_def: Dictionary) -> Texture2D:
	var bid: String = board_id.strip_edges().to_lower()
	# 1. Prioritas DLC cache lokal di user://dlc/ludo/<id>_bg.{img,jpg,jpeg,png,webp}
	for ext in ["img", "jpg", "jpeg", "png", "webp"]:
		var cp: String = "%s/%s_bg.%s" % [DLC_DIR, bid, ext]
		var t_dlc: Texture2D = load_image_texture_from_file(cp)
		if t_dlc != null:
			return t_dlc

	# 2. Path tekstur dari JSON (res://... atau user://...)
	var bd: Dictionary = board_def.get("backdrop", {}) as Dictionary
	var tpath: String = String(bd.get("texture", "")).strip_edges()
	if tpath == "":
		tpath = String(board_def.get("backdrop_texture", "")).strip_edges()
	if tpath != "":
		if tpath.begins_with("res://"):
			if ResourceLoader.exists(tpath):
				return load(tpath) as Texture2D
		else:
			var t_usr: Texture2D = load_image_texture_from_file(tpath)
			if t_usr != null:
				return t_usr
	return null
