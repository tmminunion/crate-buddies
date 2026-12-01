extends RefCounted
# PlayerProfile.gd — profil pemain lokal (tanpa login): nama, level, avatar_id & frame_id.
# Disimpan di user://profile.cfg (cukup kirim avatar_id & frame_id pendek ke server Ranking/Mabar).

const PATH: String = "user://profile.cfg"
const DEFAULT_NAME: String = "Cup Buddy"
const DEFAULT_LEVEL: int = 12
const DEFAULT_AVATAR: String = "av_01"
const DEFAULT_FRAME: String = "cyan"
const MAX_NAME: int = 14

static func _cfg() -> ConfigFile:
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
	c.save(PATH)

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

static func level() -> int:
	return maxi(1, int(_cfg().get_value("profile", "level", DEFAULT_LEVEL)))

static func rank_title() -> String:
	var lv: int = level()
	if lv < 20:
		return "Rookie Player"
	if lv < 40:
		return "Veteran"
	return "Legend"
