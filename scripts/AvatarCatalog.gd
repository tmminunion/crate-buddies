extends RefCounted
# AvatarCatalog.gd — Katalog 50 Avatar Profil (5 Tab × 10 Avatar) & 6 Bingkai Neon.
# Sebagian avatar dikunci sebagai hadiah (GIFT / MISI / RANK / EVENT) untuk dibuka nanti.
# Hybrid: bundel lokal res://assets/avatars/ + fallback cache user://avatar_cache/.

const AVATAR_DIR: String = "res://assets/avatars"
const CACHE_DIR: String = "user://avatar_cache"
const DEFAULT_AVATAR: String = "av_01"
const DEFAULT_FRAME: String = "cyan"

const RARITY_COLORS: Dictionary = {
	"COMMON": Color(0.56, 0.72, 0.90),
	"RARE":   Color(0.20, 0.86, 1.00),
	"EPIC":   Color(0.76, 0.34, 1.00),
	"LEGEND": Color(1.00, 0.80, 0.16),
}

# 5 Tab × 10 Avatar = 50 Avatar (ringan tanpa scroll panjang)
const TABS: Array = [
	{"id": "starter",  "label": "STARTER",  "start": 0,  "count": 10, "col": Color(0.56, 0.78, 0.98)},
	{"id": "tactical", "label": "TACTICAL", "start": 10, "count": 10, "col": Color(0.20, 0.86, 1.00)},
	{"id": "mecha",    "label": "MECHA",    "start": 20, "count": 10, "col": Color(0.18, 0.94, 0.62)},
	{"id": "elite",    "label": "ELITE",    "start": 30, "count": 10, "col": Color(0.78, 0.36, 1.00)},
	{"id": "legend",   "label": "LEGEND",   "start": 40, "count": 10, "col": Color(1.00, 0.80, 0.16)},
]

const FRAMES: Array = [
	{"id": "cyan",    "name": "Cyber Cyan",   "col": Color(0.18, 0.88, 1.00)},
	{"id": "gold",    "name": "Champion",     "col": Color(1.00, 0.80, 0.16)},
	{"id": "crimson", "name": "Crimson",      "col": Color(0.98, 0.24, 0.32)},
	{"id": "emerald", "name": "Neon Pulse",   "col": Color(0.14, 0.94, 0.56)},
	{"id": "violet",  "name": "Void Violet",  "col": Color(0.78, 0.30, 1.00)},
	{"id": "blaze",   "name": "Solar Blaze",  "col": Color(1.00, 0.52, 0.12)},
]

const AVATARS: Array = [
	# TAB 1: STARTER (av_01..av_10) — 10 terbuka gratis
	{"id": "av_01", "name": "Cyber Rookie",     "rarity": "COMMON"},
	{"id": "av_02", "name": "Crimson Striker",  "rarity": "COMMON"},
	{"id": "av_03", "name": "Solar Volt",       "rarity": "COMMON"},
	{"id": "av_04", "name": "Emerald Scout",    "rarity": "COMMON"},
	{"id": "av_05", "name": "Frost Trooper",    "rarity": "COMMON"},
	{"id": "av_06", "name": "Shadow Ops",       "rarity": "COMMON"},
	{"id": "av_07", "name": "Turbo Racer",      "rarity": "COMMON"},
	{"id": "av_08", "name": "Medic Pulse",      "rarity": "COMMON"},
	{"id": "av_09", "name": "Steel Engineer",   "rarity": "COMMON"},
	{"id": "av_10", "name": "Violet Spark",     "rarity": "COMMON"},
	# TAB 2: TACTICAL (av_11..av_20) — 6 terbuka, 4 Gift terkunci
	{"id": "av_11", "name": "Neon Ninja",       "rarity": "RARE"},
	{"id": "av_12", "name": "Blaze Samurai",    "rarity": "RARE"},
	{"id": "av_13", "name": "Arctic Sniper",    "rarity": "RARE"},
	{"id": "av_14", "name": "Toxic Alchemist",  "rarity": "RARE"},
	{"id": "av_15", "name": "Plasma Captain",   "rarity": "RARE"},
	{"id": "av_16", "name": "Cyber Punker",     "rarity": "RARE"},
	{"id": "av_17", "name": "Desert Commando",  "rarity": "RARE",   "locked": true, "gift_tag": "GIFT"},
	{"id": "av_18", "name": "Astro Voyager",    "rarity": "RARE",   "locked": true, "gift_tag": "GIFT"},
	{"id": "av_19", "name": "Pirate Corsair",   "rarity": "RARE",   "locked": true, "gift_tag": "GIFT"},
	{"id": "av_20", "name": "Jungle Hunter",    "rarity": "RARE",   "locked": true, "gift_tag": "GIFT"},
	# TAB 3: MECHA (av_21..av_30) — 5 terbuka, 5 Gift Misi terkunci
	{"id": "av_21", "name": "Mecha Unit-01",    "rarity": "RARE"},
	{"id": "av_22", "name": "Mecha Crimson",    "rarity": "RARE"},
	{"id": "av_23", "name": "DJ Bassdrop",      "rarity": "RARE"},
	{"id": "av_24", "name": "Cup Ball Striker", "rarity": "RARE"},
	{"id": "av_25", "name": "Drift King",       "rarity": "RARE"},
	{"id": "av_26", "name": "Lava Forger",      "rarity": "EPIC",   "locked": true, "gift_tag": "GIFT MISI"},
	{"id": "av_27", "name": "Cyber Kitsune",    "rarity": "EPIC",   "locked": true, "gift_tag": "GIFT MISI"},
	{"id": "av_28", "name": "Frost Valkyrie",   "rarity": "EPIC",   "locked": true, "gift_tag": "GIFT MISI"},
	{"id": "av_29", "name": "Phantom Reaper",   "rarity": "EPIC",   "locked": true, "gift_tag": "GIFT MISI"},
	{"id": "av_30", "name": "Thunder Shogun",   "rarity": "EPIC",   "locked": true, "gift_tag": "GIFT MISI"},
	# TAB 4: ELITE (av_31..av_40) — 3 terbuka, 7 Gift Rank terkunci
	{"id": "av_31", "name": "Neon Wolf",        "rarity": "EPIC"},
	{"id": "av_32", "name": "Golden Knight",    "rarity": "EPIC"},
	{"id": "av_33", "name": "Arcane Mage",      "rarity": "EPIC"},
	{"id": "av_34", "name": "Venom Viper",      "rarity": "EPIC",   "locked": true, "gift_tag": "GIFT RANK"},
	{"id": "av_35", "name": "Starlight Idol",   "rarity": "EPIC",   "locked": true, "gift_tag": "GIFT RANK"},
	{"id": "av_36", "name": "Obsidian Titan",   "rarity": "EPIC",   "locked": true, "gift_tag": "GIFT RANK"},
	{"id": "av_37", "name": "Bio Hazard",       "rarity": "EPIC",   "locked": true, "gift_tag": "GIFT RANK"},
	{"id": "av_38", "name": "Aqua Trident",     "rarity": "EPIC",   "locked": true, "gift_tag": "GIFT RANK"},
	{"id": "av_39", "name": "Steampunk Ace",    "rarity": "EPIC",   "locked": true, "gift_tag": "GIFT RANK"},
	{"id": "av_40", "name": "Cyber Panda",      "rarity": "EPIC",   "locked": true, "gift_tag": "GIFT RANK"},
	# TAB 5: LEGEND (av_41..av_50) — 2 terbuka, 8 Gift Event terkunci
	{"id": "av_41", "name": "Cup Emperor",      "rarity": "LEGEND"},
	{"id": "av_42", "name": "Dread Overlord",   "rarity": "LEGEND"},
	{"id": "av_43", "name": "Cosmic Dragon",    "rarity": "LEGEND", "locked": true, "gift_tag": "GIFT EVENT"},
	{"id": "av_44", "name": "Solar Phoenix",    "rarity": "LEGEND", "locked": true, "gift_tag": "GIFT EVENT"},
	{"id": "av_45", "name": "Zero Glitch",      "rarity": "LEGEND", "locked": true, "gift_tag": "GIFT EVENT"},
	{"id": "av_46", "name": "Diamond Master",   "rarity": "LEGEND", "locked": true, "gift_tag": "GIFT EVENT"},
	{"id": "av_47", "name": "Inferno Mecha",    "rarity": "LEGEND", "locked": true, "gift_tag": "GIFT EVENT"},
	{"id": "av_48", "name": "Celestial Angel",  "rarity": "LEGEND", "locked": true, "gift_tag": "GIFT EVENT"},
	{"id": "av_49", "name": "Void Assassin",    "rarity": "LEGEND", "locked": true, "gift_tag": "GIFT EVENT"},
	{"id": "av_50", "name": "Grand Champion",   "rarity": "LEGEND", "locked": true, "gift_tag": "GIFT EVENT"},
]

static var _tex_cache: Dictionary = {}

static func load_avatar(avatar_id: String) -> Texture2D:
	var aid: String = avatar_id if avatar_id != "" else DEFAULT_AVATAR
	if _tex_cache.has(aid):
		return _tex_cache[aid]
	var res_path: String = "%s/%s.png" % [AVATAR_DIR, aid]
	if ResourceLoader.exists(res_path):
		var t := load(res_path) as Texture2D
		if t != null:
			_tex_cache[aid] = t
			return t
	# Fallback hybrid: cek cache lokal untuk avatar yang diunduh dari server
	var cache_path: String = "%s/%s.png" % [CACHE_DIR, aid]
	if FileAccess.file_exists(cache_path):
		var img := Image.new()
		if img.load(cache_path) == OK:
			var it := ImageTexture.create_from_image(img)
			_tex_cache[aid] = it
			return it
	if aid != DEFAULT_AVATAR:
		return load_avatar(DEFAULT_AVATAR)
	return null

static func get_info(avatar_id: String) -> Dictionary:
	for a in AVATARS:
		if String(a["id"]) == avatar_id:
			return a
	return AVATARS[0]

static func is_default_locked(avatar_id: String) -> bool:
	return bool(get_info(avatar_id).get("locked", false))

static func gift_tag(avatar_id: String) -> String:
	return String(get_info(avatar_id).get("gift_tag", "GIFT"))

static func get_tab_avatars(tab_idx: int) -> Array:
	var idx: int = clampi(tab_idx, 0, TABS.size() - 1)
	var t: Dictionary = TABS[idx]
	var start: int = int(t["start"])
	var end: int = mini(start + int(t["count"]), AVATARS.size())
	var out: Array = []
	for i in range(start, end):
		out.append(AVATARS[i])
	return out

static func find_tab_index(avatar_id: String) -> int:
	for i in range(AVATARS.size()):
		if String(AVATARS[i]["id"]) == avatar_id:
			return clampi(int(i / 10), 0, TABS.size() - 1)
	return 0

static func default_unlocked_ids() -> Array:
	var out: Array = []
	for a in AVATARS:
		if not bool(a.get("locked", false)):
			out.append(String(a["id"]))
	return out

static func rarity_color(rarity: String) -> Color:
	return RARITY_COLORS.get(rarity, RARITY_COLORS["COMMON"])

static func frame_color(frame_id: String) -> Color:
	for f in FRAMES:
		if String(f["id"]) == frame_id:
			return f["col"]
	return FRAMES[0]["col"]
