extends RefCounted
# PlayerProfile.gd — profil pemain lokal (tanpa login): nama, level, avatar_id, frame_id & avatar gift unlock.
# Disimpan di user://profile.cfg. Pada install pertama, langsung mengacak gamertag lokal,
# avatar terbuka, dan bingkai neon (0 ms tanpa jeda) lalu disinkronkan ke /api/bootstrap.

const AvatarCatalog = preload("res://scripts/AvatarCatalog.gd")

const PATH: String = "user://profile.cfg"
const DEFAULT_NAME: String = "Cup Buddy"
const DEFAULT_LEVEL: int = 1
const DEFAULT_AVATAR: String = "av_01"
const DEFAULT_FRAME: String = "cyan"
const MAX_NAME: int = 14

const LOCAL_PREFIXES: Array = [
	"Cyber", "Neon", "Turbo", "Blaze", "Frost", "Apex",
	"Nova", "Vortex", "Hyper", "Omega", "Shadow", "Volt",
]
const LOCAL_CORES: Array = [
	"Striker", "Viper", "Wolf", "Falcon", "Mecha", "Titan",
	"Kitsune", "Rider", "Ace", "Spark", "Ronin", "Knight",
]

static var _init_checked: bool = false

static func roll_local_nickname() -> String:
	var p: String = String(LOCAL_PREFIXES[randi() % LOCAL_PREFIXES.size()])
	var c: String = String(LOCAL_CORES[randi() % LOCAL_CORES.size()])
	var base: String = (p + c).substr(0, MAX_NAME)
	if base.length() <= MAX_NAME - 2 and (randi() % 2) == 0:
		base += str(10 + (randi() % 90))
	return base.substr(0, MAX_NAME)

static func roll_random_avatar_id() -> String:
	var pool: Array = AvatarCatalog.default_unlocked_ids()
	if pool.is_empty():
		return DEFAULT_AVATAR
	return String(pool[randi() % pool.size()])

static func roll_random_frame_id() -> String:
	if AvatarCatalog.FRAMES.is_empty():
		return DEFAULT_FRAME
	var f: Dictionary = AvatarCatalog.FRAMES[randi() % AvatarCatalog.FRAMES.size()]
	return String(f.get("id", DEFAULT_FRAME))

static func ensure_initialized() -> void:
	if _init_checked:
		return
	_init_checked = true
	if FileAccess.file_exists(PATH):
		return
	randomize()
	var c := ConfigFile.new()
	c.set_value("profile", "name", roll_local_nickname())
	c.set_value("profile", "level", DEFAULT_LEVEL)
	c.set_value("profile", "avatar_id", roll_random_avatar_id())
	c.set_value("profile", "frame_id", roll_random_frame_id())
	c.set_value("profile", "auto_generated", true)
	c.set_value("profile", "server_bootstrapped", false)
	c.save(PATH)

static func _cfg() -> ConfigFile:
	ensure_initialized()
	var c := ConfigFile.new()
	c.load(PATH)
	return c

static func player_name() -> String:
	var n: String = String(_cfg().get_value("profile", "name", DEFAULT_NAME)).strip_edges()
	return n if n != "" else DEFAULT_NAME

static func set_player_name(n: String) -> void:
	var clean: String = n.strip_edges().substr(0, MAX_NAME)
	if clean == "":
		clean = DEFAULT_NAME
	var c := _cfg()
	c.set_value("profile", "name", clean)
	c.set_value("profile", "level", level())
	c.set_value("profile", "auto_generated", false)
	c.set_value("profile", "server_bootstrapped", true)
	c.save(PATH)

static func is_auto_generated() -> bool:
	return bool(_cfg().get_value("profile", "auto_generated", false))

static func needs_server_bootstrap() -> bool:
	var c := _cfg()
	return bool(c.get_value("profile", "auto_generated", false)) and not bool(c.get_value("profile", "server_bootstrapped", false))

static func apply_bootstrapped_profile(n: String, aid: String, fid: String, server_done: bool = true) -> void:
	var c := _cfg()
	var clean_n: String = n.strip_edges().substr(0, MAX_NAME)
	if clean_n != "":
		c.set_value("profile", "name", clean_n)
	var clean_a: String = aid.strip_edges()
	if clean_a != "":
		if AvatarCatalog.is_default_locked(clean_a):
			var cur_u: Array = Array(c.get_value("unlocks", "avatars", []))
			if not cur_u.has(clean_a):
				cur_u.append(clean_a)
				c.set_value("unlocks", "avatars", cur_u)
		c.set_value("profile", "avatar_id", clean_a)
	var clean_f: String = fid.strip_edges()
	if clean_f != "":
		c.set_value("profile", "frame_id", clean_f)
	c.set_value("profile", "level", maxi(1, int(c.get_value("profile", "level", DEFAULT_LEVEL))))
	c.set_value("profile", "auto_generated", true)
	c.set_value("profile", "server_bootstrapped", server_done)
	c.save(PATH)

static func unlocked_gift_avatars() -> Array:
	var raw = _cfg().get_value("unlocks", "avatars", [])
	return Array(raw) if raw is Array or raw is PackedStringArray else []

static func is_avatar_unlocked(aid: String) -> bool:
	var clean: String = aid.strip_edges()
	if clean == "":
		return true
	if not AvatarCatalog.is_default_locked(clean):
		return true
	if clean == avatar_id():
		return true
	return unlocked_gift_avatars().has(clean)

static func unlock_avatar(aid: String) -> void:
	var clean: String = aid.strip_edges()
	if clean == "":
		return
	var c := _cfg()
	var raw = c.get_value("unlocks", "avatars", [])
	var arr: Array = Array(raw) if raw is Array or raw is PackedStringArray else []
	if not arr.has(clean):
		arr.append(clean)
		c.set_value("unlocks", "avatars", arr)
		c.save(PATH)

static func unlocked_avatar_count() -> int:
	var cnt: int = 0
	for av in AvatarCatalog.AVATARS:
		if is_avatar_unlocked(String(av["id"])):
			cnt += 1
	return cnt

static func avatar_id() -> String:
	var a: String = String(_cfg().get_value("profile", "avatar_id", DEFAULT_AVATAR)).strip_edges()
	return a if a != "" else DEFAULT_AVATAR

static func set_avatar_id(aid: String) -> void:
	var clean: String = aid.strip_edges()
	if clean == "":
		clean = DEFAULT_AVATAR
	var c := _cfg()
	c.set_value("profile", "avatar_id", clean)
	c.save(PATH)

static func frame_id() -> String:
	var f: String = String(_cfg().get_value("profile", "frame_id", DEFAULT_FRAME)).strip_edges()
	return f if f != "" else DEFAULT_FRAME

static func set_frame_id(fid: String) -> void:
	var clean: String = fid.strip_edges()
	if clean == "":
		clean = DEFAULT_FRAME
	var c := _cfg()
	c.set_value("profile", "frame_id", clean)
	c.save(PATH)

static func _get_ranking() -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("/root/RankingClient")
	return null

static func level() -> int:
	var rc: Node = _get_ranking()
	if rc != null and rc.has_method("get_player_level"):
		return maxi(1, int(rc.call("get_player_level")))
	return maxi(1, int(_cfg().get_value("profile", "level", DEFAULT_LEVEL)))

static func rank_title() -> String:
	var rc: Node = _get_ranking()
	if rc != null and "tier" in rc:
		var t: String = String(rc.get("tier")).strip_edges()
		if t != "":
			return t
	return "Bronze"

static func vp_total() -> int:
	var rc: Node = _get_ranking()
	if rc != null and "vp_total" in rc:
		return maxi(0, int(rc.get("vp_total")))
	return 0

static func rank_points() -> int:
	var rc: Node = _get_ranking()
	if rc != null and "rank_points" in rc:
		return maxi(0, int(rc.get("rank_points")))
	return 0
