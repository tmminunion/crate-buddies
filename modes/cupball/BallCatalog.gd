extends RefCounted
# BallCatalog.gd — Katalog independen Cup Ball 5v5 (Stadion, Skin Bola, & Selebrasi Gol)
# dengan dukungan DLC (kind="stadium"), Shop VP, Battle Pass Level, dan Gift Misi Harian.
# Sepenuhnya terpisah dari MapLoader (arena TDM/BR) sehingga map arena tidak nyasar ke Cup Ball.

const DLC_STADIUM_DIR: String = "user://dlc/stadiums"
const BUILTIN_STADIUMS: Array = ["island", "canyon", "factory", "arctic"]
const BUILTIN_STADIUM_NAMES: Dictionary = {
	"island": "Tropical Arena",
	"canyon": "Canyon Colosseum",
	"factory": "Cyber Dome",
	"arctic": "Frost Stadium",
}

# Skin bola 3D dengan tekstur prosedural tajam (tampil langsung saat dribble & tendang)
const BALL_ORDER: Array = ["ball_classic", "ball_gold", "ball_cyber", "ball_magma", "ball_frost", "ball_galaxy"]
const BALLS: Dictionary = {
	"ball_classic": {"name": "KLASIK", "desc": "Bola futsal klasik", "unlock_type": "free", "cost_vp": 0},
	"ball_gold": {"name": "EMAS", "desc": "Bola emas metalik berkilau", "unlock_type": "shop", "cost_vp": 100},
	"ball_cyber": {"name": "CYBER", "desc": "Garis sirkuit neon cyan-magenta", "unlock_type": "battlepass", "unlock_param": "2", "cost_vp": 120},
	"ball_magma": {"name": "MAGMA", "desc": "Retakan lava bara berpijar", "unlock_type": "mission", "unlock_param": "any_daily", "cost_vp": 130},
	"ball_frost": {"name": "FROST", "desc": "Kristal es biru mengkilap", "unlock_type": "shop", "cost_vp": 140},
	"ball_galaxy": {"name": "GALAXY", "desc": "Nebula kosmik ungu-emas", "unlock_type": "battlepass", "unlock_param": "5", "cost_vp": 200},
}

# Selebrasi gol 3D stadion (bisa dipilih langsung di Lobi Cup Ball)
const CELEB_ORDER: Array = ["celeb_classic", "celeb_weldstorm", "celeb_cyberneon", "celeb_royal", "celeb_lightning"]
const CELEBS: Dictionary = {
	"celeb_classic": {"name": "KONFETI", "desc": "Semburan konfeti stadion", "unlock_type": "free", "cost_vp": 0},
	"celeb_weldstorm": {"name": "KEMBANG API", "desc": "3 letusan kembang api tim + emas", "unlock_type": "shop", "cost_vp": 110},
	"celeb_cyberneon": {"name": "CYBER RING", "desc": "Gelombang kejut cincin neon", "unlock_type": "battlepass", "unlock_param": "3", "cost_vp": 130},
	"celeb_royal": {"name": "BINTANG", "desc": "Hujan bintang emas dari langit", "unlock_type": "mission", "unlock_param": "any_daily", "cost_vp": 150},
	"celeb_lightning": {"name": "PETIR", "desc": "Pilar kilat plasma + percikan listrik", "unlock_type": "battlepass", "unlock_param": "6", "cost_vp": 220},
}

static func _get_singleton(node_name: String) -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("/root/" + node_name)
	return null

# ---------------------------------------------------------------- DAFTAR STADION KHUSUS CUP BALL
static func list_stadium_ids() -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	for sid in BUILTIN_STADIUMS:
		var s: String = String(sid)
		seen[s] = true
		out.append(s)
	var da := DirAccess.open(DLC_STADIUM_DIR)
	if da != null:
		var dlc_ids: Array = []
		for fn in da.get_files():
			var f: String = String(fn)
			if f.ends_with(".json"):
				var mid: String = f.trim_suffix(".json")
				if mid != "" and not seen.has(mid):
					seen[mid] = true
					dlc_ids.append(mid)
		dlc_ids.sort()
		for did in dlc_ids:
			out.append(did)
	return out

static func load_stadium_def(stadium_id: String) -> Dictionary:
	var sid: String = stadium_id.strip_edges().to_lower()
	if sid == "":
		return {}
	var path: String = "%s/%s.json" % [DLC_STADIUM_DIR, sid]
	if not FileAccess.file_exists(path):
		return {}
	var txt: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}

static func get_stadium_title(stadium_id: String) -> String:
	var sid: String = stadium_id.strip_edges().to_lower()
	if BUILTIN_STADIUM_NAMES.has(sid):
		return String(BUILTIN_STADIUM_NAMES[sid])
	var sdef: Dictionary = load_stadium_def(sid)
	var d_title: String = String(sdef.get("title", "")).strip_edges()
	if d_title != "":
		return d_title
	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_package"):
		var pkg: Dictionary = dlc.call("get_package", sid) as Dictionary
		var ttl: String = String(pkg.get("title", "")).strip_edges()
		if ttl != "":
			return ttl
	return sid.replace("_", " ").capitalize()

# ---------------------------------------------------------------- RESOLVER HARGA & UNLOCK TERPADU
static func get_item_cost_vp(full_item_id: String) -> int:
	if full_item_id.begins_with("cb_ball_"):
		var bid: String = full_item_id.substr(8)
		if BALLS.has(bid):
			return maxi(0, int((BALLS[bid] as Dictionary).get("cost_vp", 0)))
		return 0
	if full_item_id.begins_with("cb_celeb_"):
		var cid: String = full_item_id.substr(9)
		if CELEBS.has(cid):
			return maxi(0, int((CELEBS[cid] as Dictionary).get("cost_vp", 0)))
		return 0
	return -1

static func is_unlocked(category: String, item_id: String) -> bool:
	return bool(get_lock_info(category, item_id).get("unlocked", true))

static func get_lock_info(category: String, item_id: String) -> Dictionary:
	var cat: String = category.strip_edges().to_lower()
	var iid: String = item_id.strip_edges().to_lower()

	if cat == "stadium":
		if BUILTIN_STADIUMS.has(iid):
			return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": ""}
		var dlc: Node = _get_singleton("DlcManager")
		if dlc != null and dlc.has_method("get_lock_info"):
			var info: Dictionary = (dlc.call("get_lock_info", iid) as Dictionary).duplicate()
			info["buy_id"] = "dlc_" + iid
			return info
		return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": ""}

	var def: Dictionary = {}
	var buy_id: String = ""
	if cat == "ball":
		if not BALLS.has(iid):
			return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": ""}
		def = BALLS[iid] as Dictionary
		buy_id = "cb_ball_" + iid
	elif cat == "celeb":
		if not CELEBS.has(iid):
			return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": ""}
		def = CELEBS[iid] as Dictionary
		buy_id = "cb_celeb_" + iid
	else:
		return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": ""}

	var utype: String = String(def.get("unlock_type", "free")).strip_edges().to_lower()
	if utype == "" or utype == "free":
		return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": buy_id}

	var rc: Node = _get_singleton("RankingClient")
	if rc != null and rc.has_method("is_cosmetic_owned"):
		if bool(rc.call("is_cosmetic_owned", buy_id)):
			return {"unlocked": true, "unlock_type": utype, "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": buy_id}
		if cat == "celeb" and bool(rc.call("is_cosmetic_owned", iid)):
			return {"unlocked": true, "unlock_type": utype, "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": buy_id}

	var cost: int = maxi(0, int(def.get("cost_vp", 0)))
	if utype == "battlepass":
		var req_lv: int = maxi(1, int(def.get("unlock_param", "1")))
		var cur_lv: int = int(rc.call("get_player_level")) if (rc != null and rc.has_method("get_player_level")) else 1
		if cur_lv >= req_lv:
			return {"unlocked": true, "unlock_type": "battlepass", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": buy_id}
		var hint_bp: String = "Buka gratis di Battle Pass Lv.%d (sekarang Lv.%d)" % [req_lv, cur_lv]
		if cost > 0:
			hint_bp = "Battle Pass Lv.%d atau beli cepat %d VP" % [req_lv, cost]
		return {
			"unlocked": false,
			"unlock_type": "battlepass",
			"badge": "🔒 Lv.%d" % req_lv,
			"hint": hint_bp,
			"cost_vp": cost,
			"can_buy": cost > 0,
			"buy_id": buy_id,
		}

	if utype == "mission":
		var hint_m: String = "Klaim Misi Harian untuk hadiah gratis" + ((" atau beli %d VP" % cost) if cost > 0 else "!")
		return {
			"unlocked": false,
			"unlock_type": "mission",
			"badge": "🔒 GIFT MISI",
			"hint": hint_m,
			"cost_vp": cost,
			"can_buy": cost > 0,
			"buy_id": buy_id,
		}

	return {
		"unlocked": false,
		"unlock_type": "shop",
		"badge": "🔒 %d VP" % cost,
		"hint": "Beli item Cup Ball ini seharga %d VP!" % cost,
		"cost_vp": cost,
		"can_buy": cost > 0,
		"buy_id": buy_id,
	}
