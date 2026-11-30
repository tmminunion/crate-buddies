# Mode: Bomb Mode (`modes/bomb/`)

Arsitektur **modular & terisolasi** untuk **Bomb Mode (4v4v4v4 — Pasang & Jinakkan Bom 15 Detik)** yang menggunakan fondasi arena 4 markas `scripts/Main.gd` tanpa duplikasi kode.

## Struktur File
- **`BombLobby.gd`** — Sub-lobi khusus Bomb Mode (pilih arena, level AI, warna tim, dan durasi timer bom `15d / 20d`).
- **`BombController.gd`** — State machine 3D Bom C4 (`RESPAWNING` → `GROUND` → `CARRIED` → `PLANTED` → `DETONATED / DEFUSED`), model 3D C4 + pilar cahaya + cincin bahaya, sistem *plant* otomatis di markas musuh, *defuse* 3 detik, ledakan markas, dan HUD status bom.
- **`BombAiHelper.gd`** — Otak AI taktis terpisah (`RefCounted`) untuk keempat tim: berebut bom di tengah, mengawal pembawa bom, pasang bom ke markas musuh terdekat, menjaga bom terpasang, dan pulang cepat untuk *defuse* saat markas sendiri dipasangi bom.

## Kontrak Integrasi dengan `Main.gd` & `Unit.gd`
1. `scripts/ModeRegistry.gd` mendaftarkan `"id": "bomb"` dengan `"lobby_script": "res://modes/bomb/BombLobby.gd"` dan `"game_script": ""` (berjalan di atas `Main.gd`).
2. `scripts/Main.gd` hanya memiliki 3 hook tipis:
   - Memanggil `_bomb_ctrl.setup(self, match_options)` saat `match_mode == "bomb"`.
   - Di `damage_base()`: menolak damage peluru biasa pada markas selama `match_mode == "bomb"`, kecuali ledakan bom (`attacker_team == -99`).
   - Mendelegasikan `get_bomb_ai_target(unit)` ke `_bomb_ctrl.get_ai_target(unit)`.
3. `scripts/Unit.gd` memanggil `main_node.get_bomb_ai_target(self)` untuk mengikuti misi bom saat mode aktif.

## Panduan Pengembangan Lanjutan (untuk AI / Developer Lain)
- Tambah variasi bom / skill defuse cepat → edit hanya `BombController.gd`.
- Tambah strategi AI (mis. *fake plant*, formasi kawal) → edit hanya `BombAiHelper.gd`.
- Tambah opsi aturan (mis. jumlah bom, mode 2 tim) → edit `BombLobby.gd` dan baca dari `opts` di `BombController.setup()`.
