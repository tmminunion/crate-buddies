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
	var base_lv: int = maxi(1, int(_cfg().get_value("profile", "level", DEFAULT_LEVEL)))
	var main_loop: MainLoop = Engine.get_main_loop()
	if main_loop is SceneTree:
		var root: Window = (main_loop as SceneTree).root
		if root != null:
			var rc: Node = root.get_node_or_null("/root/RankingClient")
			if rc != null and rc.has_method("get_player_level"):
				return maxi(base_lv, int(rc.get_player_level()))
	return base_lv

static func rank_title() -> String:
	var main_loop: MainLoop = Engine.get_main_loop()
	if main_loop is SceneTree:
		var root: Window = (main_loop as SceneTree).root
		if root != null:
			var rc: Node = root.get_node_or_null("/root/RankingClient")
			if rc != null and ("tier" in rc):
				var t_str: String = String(rc.tier).strip_edges()
				if t_str != "":
					return rc.format_tier_badge(t_str) if rc.has_method("format_tier_badge") else t_str
	var lv: int = level()
	if lv < 5:
		return "🌱 Rookie C"
	if lv < 10:
		return "🛡️ Veteran C"
	if lv < 16:
		return "🔥 Elite C"
	if lv < 22:
		return "💎 Pro C"
	if lv < 30:
		return "⚔️ Master C"
	if lv < 40:
		return "🔱 Grand Master C"
	return "👑 Legendary"
