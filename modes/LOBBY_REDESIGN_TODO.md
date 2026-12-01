# TODO — Redesain sub-menu (lobi mode) satu gaya dengan lobi utama (neon-siber)

Acuan: menu utama `scripts/LobbyMenu.gd` + mockup Bomb Mode (pita judul heksagon, tombol KEMBALI, panel neon berpendar,
segmen & swatch neon, tombol aksi besar berwarna aksen mode).

Alat: `scripts/LobbyKit.gd` (komponen bersama) · `tools/neonize_lobby.py` (konversi gaya) · `tools/check_gd.py` (cek sintaks sebelum push).

Alur tiap sub-menu: **konversi → check_gd → commit → push → cek build CI → lanjut ke berikutnya**.
Hanya GAYA yang diubah; logika lobi (signal, state, opsi) tidak disentuh.

| # | Mode | File | Status |
|---|------|------|--------|
| 1 | Team Deathmatch | modes/tdm/TdmLobby.gd | [x] |
| 2 | Bomb Mode | modes/bomb/BombLobby.gd | [x] |
| 3 | Flags Battle | modes/flags/FlagsLobby.gd | [x] |
| 4 | Kill Mode | modes/kill/KillLobby.gd | [x] |
| 5 | Battle Royale | modes/br/BrLobby.gd | [x] |
| 6 | Racing | modes/racing/RacingLobby.gd | [x] |
| 7 | Survival | modes/survival/SurvivalLobby.gd | [x] |
| 8 | Cup Ball | modes/cupball/CupBallLobby.gd | [x] |
| 9 | Fortress | modes/fortress/FortressLobby.gd | [x] |
| 10 | King of the Hill | modes/koth/KothLobby.gd | [x] |
| 11 | Zombie | modes/zombie/ZombieLobby.gd | [x] |
| 12 | Payload Escort | modes/payload/PayloadLobby.gd | [x] |
| 13 | Boss Raid | modes/bossraid/BossRaidLobby.gd | [x] |
| 14 | Sumo Knockback | modes/sumo/SumoLobby.gd | [x] |
| 15 | Battle Tank | modes/tank/TankLobby.gd | [x] |

## Catatan
- Semua 15 lobi sudah memakai `LobbyKit` (header, CTA, segmen, swatch); parse 75/75 lolos (`tools/check_gd.py`). Belum dites di Godot/HP.
- Sapuan mekanis selesai: semua `UiTheme.comic_box` di lobi sudah jadi `LobbyKit.box` (neon). Sisa 0.
- Pembaruan terbaru: swatch warna 72px & teks tengah (potong `region_rect`), START x1.3, kartu peta tinggi 330.
