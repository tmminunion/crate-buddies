extends RefCounted
# PlayerProfile.gd — profil pemain lokal (tanpa login): nama & level. Disimpan di user://profile.cfg.
# Koin/permata ada di PlayerWallet.gd. Login/akun bisa ditambahkan nanti di atas data lokal ini.

const PATH: String = "user://profile.cfg"
const DEFAULT_NAME: String = "Cup Buddy"
const DEFAULT_LEVEL: int = 12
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

static func level() -> int:
	return maxi(1, int(_cfg().get_value("profile", "level", DEFAULT_LEVEL)))

static func rank_title() -> String:
	var lv: int = level()
	if lv < 20:
		return "Rookie Player"
	if lv < 40:
		return "Veteran"
	return "Legend"
