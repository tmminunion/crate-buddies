# PLAN: Pemisahan per Game (The Cup Tip & 3D Ludo standalone)

Disusun 2026-12-04 dari pembacaan kode. Belum ada perubahan kode.

## Tujuan
Satu backend (`thecuptip.nufat.id`, Vercel + Turso) melayani dua game, dengan konten yang bisa ditargetkan per game.

| Game | Repo | ID game |
|---|---|---|
| The Cup Tip | `crate-buddies` | `cuptip` (usulan) |
| 3D Ludo standalone | `3d-ludo` | `ludo3d` (sudah ada di `GAME_ID`) |

`ludo` tetap dipakai sebagai **mode** (`mode_filter`), bukan ID game.

## Keputusan
| Bagian | Usulan | Status |
|---|---|---|
| Rank (RP, tier, leaderboard) | Terpisah per game, sistemnya akan berbeda | Diputuskan |
| Akun, level (XP), VP, season VP | Bersama | Menunggu persetujuan |
| Misi, shop, event, DLC | Bisa dipisah per game | Menunggu persetujuan |
| Inventory & loadout | Bersama, tampilan mengikuti shop per game | Menunggu persetujuan |

## Kondisi sekarang
- DLC: server sudah punya `target_games` + filter `?game=` / `x-game-id`.
- 3D Ludo: `GAME_ID = "ludo3d"` ada, tetapi permintaan `/api/dlc` belum mengirimnya.
- Misi: hanya `mode_filter` dan `slot_group`; satu pool harian.
- Shop dan event: belum ada kolom game.
- UI admin: form DLC hanya `map`, `cosmetic`, `pck`, `config`, tanpa `target_games`.

## Risiko yang harus ditutup dulu
1. Simpan DLC lewat UI admin bisa mengubah tipe (`ludo`, `dice`, `flag`, dll.) dan mengosongkan `target_games`.
2. `adminpanel_upsert_mission` (MCP) tidak mengirim `mode_filter` / `slot_group`, sehingga update mengosongkan mode dan mengubah slot jadi `pinned`.

## Desain
- Kolom `target_games TEXT NOT NULL DEFAULT ''` di `mission_templates`, `shop_items`, `live_events`. Kosong = semua game, jadi data lama aman.
- ID game dibaca dari `?game=` atau header `X-Game-Id`, dengan aturan filter sama seperti `api/dlc.js`.
- Klien lama yang tidak mengirim ID: perlu diputuskan apakah melihat semua konten (perilaku DLC sekarang) atau hanya konten tanpa target. Selama The Cup Tip belum mengirim ID, konten khusus `ludo3d` bisa ikut tampil di sana.
- Misi harian: `player_daily_missions` berkunci (hari, pemain, misi). Pool per game perlu disaring saat dibuat **dan** saat dibaca, serta saat progres dihitung di `api/match.js`.
- Event: pengali XP/RP di `api/match.js` hanya berlaku bila event menargetkan game pengirim match.
- Shop: daftar dan pembelian sama-sama memeriksa target game.

## Rank per game
- Tabel baru `game_ranks` dengan kunci (`game_id`, `season_id`, `player_id`), agar `player_vp` tidak ikut terpisah. `season_ranks` tetap untuk The Cup Tip.
- Aturan RP dan tier dipilih berdasarkan ID game, bukan mode. Match `ludo` dari The Cup Tip tetap masuk rank The Cup Tip.
- `api/match.js`, `api/leaderboard.js`, `api/profile.js`, dan `api/bootstrap.js` membaca rank sesuai game.
- `match_history` dan `player_rivals` perlu penanda game agar riwayat dan rivalitas tidak tercampur.
- Sistem 3D Ludo (disetujui 2026-12-04): rank hanya dari Mabar, AI tidak dihitung, minimal 2 manusia.
  - Diubah 2026-12-04 sore: match lawan AI juga dihitung (144 AI Ludo). Poin tambah: Mudah x0,5, Normal x1, Sulit x1,25; minimal 60 detik.
  - RP per juara: 4 pemain +30/+12/-8/-18; 3 pemain +24/+4/-16; 2 pemain +20/-14. Makan pion +1 (maks +4). Keluar -25.
  - RP awal 500, minimal 0. Di bawah 300 pengurangan hanya separuh.
  - Tier: Pemula 0, Perunggu 300, Perak 700, Emas 1000, Berlian 1400, Raja Ludo 1900.
  - Season sama dengan The Cup Tip. Season baru: di atas 500 jadi 500 + separuh kelebihan, selain itu 500.
- Implementasi: `api/_ludo_rank.js`. Klien mengirim `game_id` dan `ludo_room {room_match_id, results:[{player_id, captures, quit}]}` ke `/api/match`.
- Duel yang ditinggal lawan: pemain bertahan langsung menang; server memverifikasi lewat Mabar worker (`/room/<kode>?token=`). Perlu worker versi baru di-deploy. Keluar di bawah 60 detik: yang keluar dihukum, pemenang tidak dapat poin.
- Keterbatasan: bila aplikasi lawan mati tanpa menutup koneksi, penalti menunggu server Mabar mendeteksinya. Identitas pelapor belum diverifikasi token.
- Data lama: RP yang sudah ada tetap di The Cup Tip. Perlu dicek apakah ada match dari 3D Ludo yang sudah tercampur.

## Urutan
1. Perbaiki dua risiko timpa data.
2. Migrasi kolom dan filter di server.
3. UI admin dan MCP.
4. Klien mengirim ID game (`3d-ludo`, lalu `crate-buddies`).
5. Tandai data, uji, deploy.
