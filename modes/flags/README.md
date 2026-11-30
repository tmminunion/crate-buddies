# Mode: Flags Battle (`modes/flags/`)

Arsitektur **modular & terisolasi** untuk **Flags Battle (4v4v4v4 — Capture The Flag 4 Tim)** di atas fondasi `scripts/Main.gd`.

## Struktur File
- **`FlagsLobby.gd`** — Sub-lobi khusus Flags Battle (pilih arena, level AI, warna tim, dan target poin `3 / 5 Bendera`).
- **`FlagsController.gd`** — State machine 4 Bendera 3D (`HOME` → `CARRIED` → `DROPPED`), curi bendera di markas musuh, bawa pulang ke markas sendiri (+1 poin), *return* instan jika disentuh pemilik saat jatuh, papan skor 4 tim + timer 3 menit, dan pemicu kemenangan.
- **`FlagsAiHelper.gd`** — Otak AI taktis (`RefCounted`): pembawa bendera lari pulang, rekan setim mengawal, tim yang benderanya dicuri mengejar pencuri / mengembalikan bendera jatuh, dan unit penyerbu mencuri bendera lawan terdekat.

## Kontrak Integrasi dengan `Main.gd` & `Unit.gd`
- `ModeRegistry.gd`: `"id": "flags"`, `"lobby_script": "res://modes/flags/FlagsLobby.gd"`, `"game_script": ""`.
- `Main.gd`: memanggil `_flags_ctrl.setup(self, match_options)` saat `match_mode == "flags"`, menonaktifkan damage peluru ke markas, dan mendelegasikan `get_mode_ai_target(unit)`.
