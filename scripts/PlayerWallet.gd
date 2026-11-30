extends RefCounted
# PlayerWallet.gd — saldo koin & permata pemain (tampilan lobi utama). Disimpan di user://wallet.cfg.
# Nilai awal 125.000 koin & 2.500 permata; belum ada toko, jadi tombol "+" di lobi masih "segera hadir".

const PATH: String = "user://wallet.cfg"
const DEFAULT_COINS: int = 125000
const DEFAULT_GEMS: int = 2500

static func _cfg() -> ConfigFile:
	var c := ConfigFile.new()
	c.load(PATH)   # bila belum ada file, nilai bawaan dipakai
	return c

static func coins() -> int:
	return int(_cfg().get_value("wallet", "coins", DEFAULT_COINS))

static func gems() -> int:
	return int(_cfg().get_value("wallet", "gems", DEFAULT_GEMS))

static func add_coins(n: int) -> void:
	var c := _cfg()
	c.set_value("wallet", "coins", maxi(0, coins() + n))
	c.set_value("wallet", "gems", gems())
	c.save(PATH)

static func add_gems(n: int) -> void:
	var c := _cfg()
	c.set_value("wallet", "gems", maxi(0, gems() + n))
	c.set_value("wallet", "coins", coins())
	c.save(PATH)

# 125000 -> "125.000"
static func fmt(n: int) -> String:
	var s: String = str(absi(n))
	var out: String = ""
	var cnt: int = 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		cnt += 1
		if cnt % 3 == 0 and i > 0:
			out = "." + out
	return ("-" if n < 0 else "") + out
