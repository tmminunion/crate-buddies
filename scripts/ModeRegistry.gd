extends RefCounted
# Registry Modular Mode Game — satu-satunya tempat mendaftarkan mode baru.
# Setiap mode dikerjakan terisolasi di folder `res://modes/<id>/` oleh agent AI masing-masing:
#   - `lobby_script` : Control (VBoxContainer) dengan sinyal `back_requested`, `state_changed(state)`, `start_mode_requested(mode_id, opts)`
#   - `game_script`  : Node3D mandiri (opsional) dengan metode `start_mode(cfg: Dictionary)` & sinyal `exit_requested`, `restart_requested`
#                      Jika kosong (""), Main.gd menjalankan mesin arena 4-markas bawaan.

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
		"id": "br",
		"name": "BATTLE\nROYALE",
		"badge": "16 PEMAIN · ZONA",
		"sub": "Zona menyempit · tim terakhir menang",
		"open": true,
		"top_col": Color(0.32, 0.10, 0.54),
		"bot_col": Color(0.14, 0.06, 0.24),
		"accent": Color(1.0, 0.46, 0.18),
		"portrait": 2,
		"rival_portrait": -1,
		"theme": "br",
		"lobby_script": "res://modes/br/BrLobby.gd",
		"game_script": "",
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
		"id": "ranked",
		"name": "RANKED\nARENA",
		"badge": "KOMPETITIF",
		"sub": "Peringkat musim · segera hadir",
		"open": false,
		"top_col": Color(0.42, 0.10, 0.18),
		"bot_col": Color(0.14, 0.05, 0.10),
		"accent": Color(1.0, 0.78, 0.18),
		"portrait": 1,
		"rival_portrait": -1,
		"theme": "ranked",
		"lobby_script": "",
		"game_script": "",
	},
	{
		"id": "tournament",
		"name": "TURNAMEN\nCUP",
		"badge": "PIALA SKUAD",
		"sub": "Kejuaraan 4 markas · segera hadir",
		"open": false,
		"top_col": Color(0.05, 0.34, 0.38),
		"bot_col": Color(0.04, 0.14, 0.18),
		"accent": Color(0.16, 0.92, 0.62),
		"portrait": 3,
		"rival_portrait": -1,
		"theme": "tournament",
		"lobby_script": "",
		"game_script": "",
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
