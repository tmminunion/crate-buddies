extends RefCounted
# Sumber tunggal warna tim (dipakai Main, Unit, StackingPad, HUD).
# Pakai: const TeamColors = preload("res://scripts/TeamColors.gd")

const NAMES: Array = ["Biru", "Merah", "Kuning", "Hijau"]

# main  = warna tim (apron, ikat kepala, bendera, pad)
# plate = varian gelap (tali & saku apron)
# glow  = aksen neon / peluru
const PALETTES: Array = [
	{"main": Color(0.14, 0.54, 1.0), "plate": Color(0.08, 0.30, 0.64), "glow": Color(0.25, 0.95, 1.0)},
	{"main": Color(0.95, 0.20, 0.20), "plate": Color(0.58, 0.10, 0.12), "glow": Color(1.0, 0.5, 0.2)},
	{"main": Color(1.0, 0.82, 0.12), "plate": Color(0.68, 0.50, 0.04), "glow": Color(1.0, 0.95, 0.4)},
	{"main": Color(0.20, 0.80, 0.30), "plate": Color(0.10, 0.45, 0.16), "glow": Color(0.5, 1.0, 0.5)},
]

static func palette(idx: int) -> Dictionary:
	return PALETTES[clampi(idx, 0, PALETTES.size() - 1)]

static func color_name(idx: int) -> String:
	return NAMES[clampi(idx, 0, NAMES.size() - 1)]

# Warna lawan otomatis: yang pertama dari urutan merah, biru, kuning, hijau yang beda dari pemain.
static func enemy_for(player_idx: int) -> int:
	for c in [1, 0, 2, 3]:
		if c != player_idx:
			return c
	return 1
