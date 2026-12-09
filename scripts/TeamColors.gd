extends RefCounted
# Sumber tunggal warna tim (dipakai Main, Unit, StackingPad, HUD, LobbyMenu).
# Pakai: const TeamColors = preload("res://scripts/TeamColors.gd")

const NAMES: Array = ["Biru", "Merah", "Kuning", "Hijau"]
const SHORT_NAMES: Array = ["Biru", "Merah", "Kuning", "Hijau"]

# main  = warna tim (cincin badan 360°, ikat kepala, bendera, pad)
# plate = varian gelap (sabuk, saku, trim)
# glow  = aksen neon / peluru / ring pinggang
const PALETTES: Array = [
	{"main": Color(0.09, 0.20, 0.50), "plate": Color(0.04, 0.10, 0.28), "glow": Color(0.24, 0.65, 1.0)},
	{"main": Color(0.92, 0.18, 0.20), "plate": Color(0.55, 0.08, 0.10), "glow": Color(1.0, 0.52, 0.22)},
	{"main": Color(0.98, 0.78, 0.10), "plate": Color(0.64, 0.46, 0.04), "glow": Color(1.0, 0.94, 0.40)},
	{"main": Color(0.16, 0.74, 0.30), "plate": Color(0.08, 0.40, 0.14), "glow": Color(0.45, 1.0, 0.52)},
]

static func palette(idx: int) -> Dictionary:
	return PALETTES[clampi(idx, 0, PALETTES.size() - 1)]

static func color_at(idx: int) -> Color:
	return palette(idx)["main"] as Color

static func color_name(idx: int) -> String:
	return NAMES[clampi(idx, 0, NAMES.size() - 1)]

static func short_name(idx: int) -> String:
	return SHORT_NAMES[clampi(idx, 0, SHORT_NAMES.size() - 1)]

# Warna lawan otomatis: yang pertama dari urutan merah, biru, kuning, hijau yang beda dari pemain.
static func enemy_for(player_idx: int) -> int:
	for c in [1, 0, 2, 3]:
		if c != player_idx:
			return c
	return 1
