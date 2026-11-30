extends RefCounted
# Registry Modular Mode Game — satu-satunya tempat mendaftarkan mode baru.
# Semua 8 mode kini AKTIF & terisolasi di folder `res://modes/<id>/`:
#   1. tdm      — Team Deathmatch 4v4v4v4 (4 Markas)
#   2. bomb     — Bomb Mode 4v4v4v4 (Rebut Bom & Ledakkan Markas, Timer 15 Detik)
#   3. flags    — Flags Battle 4v4v4v4 (Rebut Bendera Lawan & Bawa ke Markas)
#   4. kill     — Kill Mode 4v4v4v4 (Adu Eliminasi Cepat, Respawn 3 Detik, 2x Hotspot)
#   5. br       — Battle Royale 16-100 Pemain (Zona Badai 3D)
#   6. racing   — Cup Racing CTR Arcade (6 Pembalap, Drift & Item Box)
#   7. survival — Survival Wave Ranked (Co-op 4 Skuad, Boss tiap 3 Wave, Rank Permanen)
#   8. cupball  — Cup Ball 5v5 Turnamen (Sepak Bola Arcade 2 Menit, 3 Babak Piala Emas)

const MODES: Array = [
	{
		"id": "tdm",
		"name": "TEAM\nDEATHMATCH",
		"badge": "4v4v4v4 · 4 MARKAS",
		"sub": "Skuad 4 pemain · Offline lawan AI",
		"open": true,
		"top_col": Color(0.06, 0.22, 0.58),
		"bot_col": Color(0.05, 0.10, 0.28),
		"accent": Color(0.18, 0.86, 1.0),
		"portrait": 0,
		"rival_portrait": 1,
		"theme": "tdm",
		"lobby_script": "res://modes/tdm/TdmLobby.gd",
		"game_script": "",
	},
	{
		"id": "bomb",
		"name": "BOMB\nMODE",
		"badge": "4 TIM · TIMER 15 DTK",
		"sub": "Rebut bom & pasang di markas lawan sebelum meledak",
		"open": true,
		"top_col": Color(0.56, 0.14, 0.06),
		"bot_col": Color(0.18, 0.04, 0.04),
		"accent": Color(1.0, 0.36, 0.14),
		"portrait": 1,
		"rival_portrait": 0,
		"theme": "bomb",
		"lobby_script": "res://modes/bomb/BombLobby.gd",
		"game_script": "",
	},
	{
		"id": "flags",
		"name": "FLAGS\nBATTLE",
		"badge": "4 TIM · REBUT BENDERA",
		"sub": "Curi bendera lawan & bawa pulang ke markasmu",
		"open": true,
		"top_col": Color(0.08, 0.34, 0.62),
		"bot_col": Color(0.04, 0.12, 0.24),
		"accent": Color(1.0, 0.84, 0.18),
		"portrait": 0,
		"rival_portrait": 2,
		"theme": "flags",
		"lobby_script": "res://modes/flags/FlagsLobby.gd",
		"game_script": "",
	},
	{
		"id": "kill",
		"name": "KILL\nMODE",
		"badge": "4 TIM · ADU ELIMINASI",
		"sub": "Respawn 3 detik · Killstreak & 2× Hotspot",
		"open": true,
		"top_col": Color(0.48, 0.06, 0.24),
		"bot_col": Color(0.14, 0.03, 0.10),
		"accent": Color(1.0, 0.22, 0.44),
		"portrait": 2,
		"rival_portrait": 1,
		"theme": "kill",
		"lobby_script": "res://modes/kill/KillLobby.gd",
		"game_script": "",
	},
	{
		"id": "fortress",
		"name": "KUASAI\nBENTENG",
		"badge": "4 TIM · 3 BENDERA TAKLUK",
		"sub": "Tanam 3 benderamu di benteng lawan & jaga benteng sendiri",
		"open": true,
		"top_col": Color(0.54, 0.30, 0.06),
		"bot_col": Color(0.16, 0.08, 0.04),
		"accent": Color(1.0, 0.78, 0.20),
		"portrait": 3,
		"rival_portrait": 1,
		"theme": "fortress",
		"lobby_script": "res://modes/fortress/FortressLobby.gd",
		"game_script": "",
	},
	{
		"id": "br",
		"name": "BATTLE\nROYALE",
		"badge": "16-100 PEMAIN · TANPA MARKAS",
		"sub": "hingga 25 skuad · zona acak · loot langsung",
		"open": true,
		"top_col": Color(0.32, 0.10, 0.54),
		"bot_col": Color(0.14, 0.06, 0.24),
		"accent": Color(1.0, 0.46, 0.18),
		"portrait": 2,
		"rival_portrait": -1,
		"theme": "br",
		"lobby_script": "res://modes/br/BrLobby.gd",
		"game_script": "res://modes/br/BrMode.gd",
	},
	{
		"id": "racing",
		"name": "CUP\nRACING",
		"badge": "6 PEMBALAP · DRIFT CTR",
		"sub": "Balap kart drift + item box ala CTR",
		"open": true,
		"top_col": Color(0.76, 0.24, 0.08),
		"bot_col": Color(0.24, 0.06, 0.08),
		"accent": Color(1.0, 0.84, 0.14),
		"portrait": 0,
		"rival_portrait": -1,
		"theme": "racing",
		"lobby_script": "res://modes/racing/RacingLobby.gd",
		"game_script": "res://modes/racing/RaceMode.gd",
	},
	{
		"id": "survival",
		"name": "SURVIVAL\nWAVE",
		"badge": "RANKED · CO-OP BOSS",
		"sub": "Tahan gelombang robot & naikkan Rank",
		"open": true,
		"top_col": Color(0.46, 0.10, 0.18),
		"bot_col": Color(0.14, 0.05, 0.10),
		"accent": Color(1.0, 0.78, 0.18),
		"portrait": 1,
		"rival_portrait": -1,
		"theme": "ranked",
		"lobby_script": "res://modes/survival/SurvivalLobby.gd",
		"game_script": "res://modes/survival/SurvivalMode.gd",
	},
	{
		"id": "cupball",
		"name": "CUP BALL\n5v5",
		"badge": "TURNAMEN · PIALA",
		"sub": "Futsal 5v5 cerdas · 3 babak piala",
		"open": true,
		"top_col": Color(0.05, 0.36, 0.34),
		"bot_col": Color(0.04, 0.14, 0.18),
		"accent": Color(0.16, 0.94, 0.56),
		"portrait": 3,
		"rival_portrait": -1,
		"theme": "tournament",
		"lobby_script": "res://modes/cupball/CupBallLobby.gd",
		"game_script": "res://modes/cupball/CupBallMode.gd",
	},
]

static func get_mode(mode_id: String) -> Dictionary:
	for m in MODES:
		if String(m["id"]) == mode_id:
			return m
	return {}

static func get_lobby_script(mode_id: String) -> String:
	var m := get_mode(mode_id)
	return String(m.get("lobby_script", ""))

static func get_game_script(mode_id: String) -> String:
	var m := get_mode(mode_id)
	return String(m.get("game_script", ""))
