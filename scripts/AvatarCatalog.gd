extends RefCounted
# AvatarCatalog.gd — Katalog 50 Avatar Profil & 6 Bingkai Neon (Hybrid: bundel lokal + cache server).
# Untuk ekspansi masa depan: jika avatar_id belum ada di res://assets/avatars/, otomatis cek user://avatar_cache/.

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

const FRAMES: Array = [
	{"id": "cyan",    "name": "Cyber Cyan",   "col": Color(0.18, 0.88, 1.00)},
	{"id": "gold",    "name": "Champion",     "col": Color(1.00, 0.80, 0.16)},
	{"id": "crimson", "name": "Crimson",      "col": Color(0.98, 0.24, 0.32)},
	{"id": "emerald", "name": "Neon Pulse",   "col": Color(0.14, 0.94, 0.56)},
	{"id": "violet",  "name": "Void Violet",  "col": Color(0.78, 0.30, 1.00)},
	{"id": "blaze",   "name": "Solar Blaze",  "col": Color(1.00, 0.52, 0.12)},
]

const AVATARS: Array = [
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
	{"id": "av_11", "name": "Neon Ninja",       "rarity": "RARE"},
	{"id": "av_12", "name": "Blaze Samurai",    "rarity": "RARE"},
	{"id": "av_13", "name": "Arctic Sniper",    "rarity": "RARE"},
	{"id": "av_14", "name": "Toxic Alchemist",  "rarity": "RARE"},
	{"id": "av_15", "name": "Plasma Captain",   "rarity": "RARE"},
	{"id": "av_16", "name": "Cyber Punker",     "rarity": "RARE"},
	{"id": "av_17", "name": "Desert Commando",  "rarity": "RARE"},
	{"id": "av_18", "name": "Astro Voyager",    "rarity": "RARE"},
	{"id": "av_19", "name": "Pirate Corsair",   "rarity": "RARE"},
	{"id": "av_20", "name": "Jungle Hunter",    "rarity": "RARE"},
	{"id": "av_21", "name": "Mecha Unit-01",    "rarity": "RARE"},
	{"id": "av_22", "name": "Mecha Crimson",    "rarity": "RARE"},
	{"id": "av_23", "name": "DJ Bassdrop",      "rarity": "RARE"},
	{"id": "av_24", "name": "Cup Ball Striker", "rarity": "RARE"},
	{"id": "av_25", "name": "Drift King",       "rarity": "RARE"},
	{"id": "av_26", "name": "Lava Forger",      "rarity": "EPIC"},
	{"id": "av_27", "name": "Cyber Kitsune",    "rarity": "EPIC"},
	{"id": "av_28", "name": "Frost Valkyrie",   "rarity": "EPIC"},
	{"id": "av_29", "name": "Phantom Reaper",   "rarity": "EPIC"},
	{"id": "av_30", "name": "Thunder Shogun",   "rarity": "EPIC"},
	{"id": "av_31", "name": "Neon Wolf",        "rarity": "EPIC"},
	{"id": "av_32", "name": "Golden Knight",    "rarity": "EPIC"},
	{"id": "av_33", "name": "Arcane Mage",      "rarity": "EPIC"},
	{"id": "av_34", "name": "Venom Viper",      "rarity": "EPIC"},
	{"id": "av_35", "name": "Starlight Idol",   "rarity": "EPIC"},
	{"id": "av_36", "name": "Obsidian Titan",   "rarity": "EPIC"},
	{"id": "av_37", "name": "Bio Hazard",       "rarity": "EPIC"},
	{"id": "av_38", "name": "Aqua Trident",     "rarity": "EPIC"},
	{"id": "av_39", "name": "Steampunk Ace",    "rarity": "EPIC"},
	{"id": "av_40", "name": "Cyber Panda",      "rarity": "EPIC"},
	{"id": "av_41", "name": "Cup Emperor",      "rarity": "LEGEND"},
	{"id": "av_42", "name": "Dread Overlord",   "rarity": "LEGEND"},
	{"id": "av_43", "name": "Cosmic Dragon",    "rarity": "LEGEND"},
	{"id": "av_44", "name": "Solar Phoenix",    "rarity": "LEGEND"},
	{"id": "av_45", "name": "Zero Glitch",      "rarity": "LEGEND"},
	{"id": "av_46", "name": "Diamond Master",   "rarity": "LEGEND"},
	{"id": "av_47", "name": "Inferno Mecha",    "rarity": "LEGEND"},
	{"id": "av_48", "name": "Celestial Angel",  "rarity": "LEGEND"},
	{"id": "av_49", "name": "Void Assassin",    "rarity": "LEGEND"},
	{"id": "av_50", "name": "Grand Champion",   "rarity": "LEGEND"},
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

static func rarity_color(rarity: String) -> Color:
	return RARITY_COLORS.get(rarity, RARITY_COLORS["COMMON"])

static func frame_color(frame_id: String) -> Color:
	for f in FRAMES:
		if String(f["id"]) == frame_id:
			return f["col"]
	return FRAMES[0]["col"]
