# Kill Mode (`modes/kill/`)

Mode **Kill Mode** (4v4v4v4 Elimination Race) untuk *The Cup Tip* (`id.nufat.thecuptip`), dibangun secara modular di atas arena 4-markas `scripts/Main.gd`.

## Struktur File
- `KillLobby.gd` — Sub-lobi khusus Kill Mode (pilih warna tim, map, kesulitan AI, dan target kill `25` / `40` / `60`).
- `KillController.gd` — Kontroler `Node3D` mandiri yang mengelola skor eliminasi 4 tim, senjata awal saat spawn, Killstreak Aura (`3` / `5` / `8`), bonus **Shutdown (+2)**, zona **2× Kill Hotspot** berkala, HUD skor real-time, serta kondisi menang + `VictoryShowcase`.
- `KillAiHelper.gd` — Helper AI murni (`RefCounted`) untuk mengarahkan unit AI ke zona 2× Hotspot, memburu target streak tinggi (bounty), atau menyerang lawan terdekat.

## Kontrak Integrasi dengan `Main.gd` & `Unit.gd`
1. `ModeRegistry.gd` mendaftarkan `"kill"` dengan `"open": true`, `"lobby_script": "res://modes/kill/KillLobby.gd"`, `"game_script": ""`.
2. `Main.gd`:
   - `match_mode == "kill"` memanggil `_setup_kill_mode()` yang men-spawn `KillController` dan memanggil `setup(self, match_options)`.
   - `damage_base()` kebal terhadap tembakan saat `match_mode == "kill"`.
   - `_respawn_delay()` mengembalikan `3.0` detik saat `match_mode == "kill"`.
   - `spawn_unit()` memanggil `_kill_ctrl.on_unit_spawned(unit)` agar setiap unit langsung bersenjata.
   - `on_unit_died(unit)` memanggil `_kill_ctrl.on_unit_died(unit)`.
   - `get_mode_ai_target(unit)` mendelegasikan ke `_kill_ctrl.get_ai_target(unit)`.
3. `Unit.gd`:
   - Cukup memanggil `main_node.get_mode_ai_target(self)` (1 hook generik untuk Bomb, Flags, dan Kill).

## Opsi `match_options`
- `target_kills: int` — `25`, `40` (default), atau `60`.
