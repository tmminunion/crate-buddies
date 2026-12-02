extends RefCounted
# RacingCatalog.gd — Katalog independen Cup Racing (Sirkuit, Mobil, & Aksesori 3D)
# dengan dukungan DLC (kind="track"), Shop VP, Battle Pass Level, dan Gift Misi Harian.
# Sepenuhnya terpisah dari MapLoader (arena TDM/BR) sehingga map arena tidak nyasar ke balapan.

const DLC_TRACK_DIR: String = "user://dlc/tracks"
const BUILTIN_TRACKS: Array = ["island", "canyon", "factory", "arctic"]
const BUILTIN_TRACK_NAMES: Dictionary = {
	"island": "Mandalika GP",
	"canyon": "Monza Canyon",
	"factory": "Suzuka Factory",
	"arctic": "Spa Arctic",
}

# Mobil gratis starter: speedster, drifter, heavy, buggy.
# Mobil eksklusif bisa dibuka via Battle Pass Level, Gift Misi Harian, atau beli pakai VP (item_id: "rc_car_<id>").
const CAR_LOCKS: Dictionary = {
	"hover": {"unlock_type": "battlepass", "unlock_param": "3", "cost_vp": 0},
	"muscle": {"unlock_type": "shop", "cost_vp": 120},
	"retro": {"unlock_type": "mission", "unlock_param": "any_daily", "cost_vp": 150},
	"truck": {"unlock_type": "shop", "cost_vp": 180},
	"formula": {"unlock_type": "battlepass", "unlock_param": "6", "cost_vp": 250},
}

# Aksesori 3D mobil balap (tampil langsung di KartRacer.gd saat balapan)
const ACC_ORDER: Array = ["acc_none", "acc_gt_wing", "acc_neon_glow", "acc_gold_rims", "acc_twin_turbo"]
const ACCESSORIES: Dictionary = {
	"acc_none": {"name": "STANDAR", "desc": "Tanpa aksesori tambahan", "unlock_type": "free", "cost_vp": 0},
	"acc_gt_wing": {"name": "GT WING", "desc": "Sayap balap karbon lebar", "unlock_type": "shop", "cost_vp": 80},
	"acc_neon_glow": {"name": "NEON GLOW", "desc": "Lampu kolong neon futuristik", "unlock_type": "battlepass", "unlock_param": "2", "cost_vp": 90},
	"acc_gold_rims": {"name": "GOLD RIMS", "desc": "Velg emas metalik 4 roda", "unlock_type": "mission", "unlock_param": "any_daily", "cost_vp": 100},
	"acc_twin_turbo": {"name": "TWIN TURBO", "desc": "Knalpot kembar api biru", "unlock_type": "shop", "cost_vp": 140},
}

static func _get_singleton(node_name: String) -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("/root/" + node_name)
	return null

# ---------------------------------------------------------------- DAFTAR SIRKUIT KHUSUS RACING
static func list_track_ids() -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	for tid in BUILTIN_TRACKS:
		var s: String = String(tid)
		seen[s] = true
		out.append(s)
	var da := DirAccess.open(DLC_TRACK_DIR)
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

static func get_track_title(track_id: String) -> String:
	var tid: String = track_id.strip_edges().to_lower()
	if BUILTIN_TRACK_NAMES.has(tid):
		return String(BUILTIN_TRACK_NAMES[tid])
	var dlc: Node = _get_singleton("DlcManager")
	if dlc != null and dlc.has_method("get_package"):
		var pkg: Dictionary = dlc.call("get_package", tid) as Dictionary
		var ttl: String = String(pkg.get("title", "")).strip_edges()
		if ttl != "":
			return ttl
	return tid.replace("_", " ").capitalize()

# ---------------------------------------------------------------- RESOLVER HARGA & UNLOCK TERPADU
static func get_item_cost_vp(full_item_id: String) -> int:
	if full_item_id.begins_with("rc_car_"):
		var cid: String = full_item_id.substr(7)
		if CAR_LOCKS.has(cid):
			return maxi(0, int((CAR_LOCKS[cid] as Dictionary).get("cost_vp", 0)))
		return 0
	if full_item_id.begins_with("rc_acc_"):
		var aid: String = full_item_id.substr(7)
		if ACCESSORIES.has(aid):
			return maxi(0, int((ACCESSORIES[aid] as Dictionary).get("cost_vp", 0)))
		return 0
	return -1

static func is_unlocked(category: String, item_id: String) -> bool:
	return bool(get_lock_info(category, item_id).get("unlocked", true))

static func get_lock_info(category: String, item_id: String) -> Dictionary:
	var cat: String = category.strip_edges().to_lower()
	var iid: String = item_id.strip_edges().to_lower()

	if cat == "track":
		if BUILTIN_TRACKS.has(iid):
			return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": ""}
		var dlc: Node = _get_singleton("DlcManager")
		if dlc != null and dlc.has_method("get_lock_info"):
			var info: Dictionary = (dlc.call("get_lock_info", iid) as Dictionary).duplicate()
			info["buy_id"] = "dlc_" + iid
			return info
		return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": ""}

	var def: Dictionary = {}
	var buy_id: String = ""
	if cat == "car":
		if not CAR_LOCKS.has(iid):
			return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": ""}
		def = CAR_LOCKS[iid] as Dictionary
		buy_id = "rc_car_" + iid
	elif cat == "acc":
		if not ACCESSORIES.has(iid):
			return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": ""}
		def = ACCESSORIES[iid] as Dictionary
		buy_id = "rc_acc_" + iid
	else:
		return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": ""}

	var utype: String = String(def.get("unlock_type", "free")).strip_edges().to_lower()
	if utype == "" or utype == "free":
		return {"unlocked": true, "unlock_type": "free", "badge": "", "hint": "", "cost_vp": 0, "can_buy": false, "buy_id": buy_id}

	var rc: Node = _get_singleton("RankingClient")
	if rc != null and rc.has_method("is_cosmetic_owned") and bool(rc.call("is_cosmetic_owned", buy_id)):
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

	# Default: shop VP
	return {
		"unlocked": false,
		"unlock_type": "shop",
		"badge": "🔒 %d VP" % cost,
		"hint": "Beli item Racing ini seharga %d VP!" % cost,
		"cost_vp": cost,
		"can_buy": cost > 0,
		"buy_id": buy_id,
	}
