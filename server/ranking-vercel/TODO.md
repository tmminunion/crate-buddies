# TODO: Pemisahan per Game

Detail ada di `PLAN.md`.

## 0. Persiapan
- [x] Rank user terpisah per game
- [ ] Setujui pembagian: akun/level/VP bersama; misi/shop/event/DLC per game
- [x] Tentukan sistem rank 3D Ludo: rumus RP, tier, RP awal, season
- [x] Rank: penalti keluar pada duel 2 pemain (kode)
- [x] Deploy Mabar worker (2026-12-04, kode room wajib 6 angka)
- [x] Rank: rematch lewat MAIN LAGI di room yang sama perlu ID match baru
- [ ] Uji Mabar nyata di perangkat
- [ ] Rank: wajibkan token akun untuk laporan room
- [ ] Putuskan perilaku untuk klien yang tidak mengirim ID game
- [x] `git pull` (tertinggal commit `e29a6be` saat dicek 2026-12-04)
- [ ] Bereskan file belum di-commit: `dlc/` (aurora, Tokyo Neon), `tools/validate_ludo_boards.py`

## 1. Tutup risiko timpa data
- [x] `index.html`: lengkapi pilihan tipe DLC (`track`, `stadium`, `ludo`, `dice`, `flag`)
- [x] `index.html`: tambah input `target_games` di form DLC dan kirim saat simpan
- [x] `mcp-coding-server/adminpanel-tools.mjs`: tambah `mode_filter` dan `slot_group` di `adminpanel_upsert_mission`
- [x] `api/admin.js`: pertahankan nilai lama bila field tidak dikirim
- [ ] Commit perubahan DLC yang masih lokal di `mcp-coding-server`

- [ ] `api/dlc.js` + `api/admin.js`: commit, push, deploy, lalu restart MCP (perbaikan sudah ada secara lokal)
- [x] Cek pola timpa data yang sama pada event dan season
- [x] Misi 3D Ludo disaring di GET misi, klaim, dan hasil match
- [ ] Restart MCP Termux setelah perubahan `adminpanel-tools.mjs`

## 2. Server
- [ ] `api/_turso.js`: migrasi kolom `target_games` di `mission_templates`, `shop_items`, `live_events`
- [ ] Helper bersama untuk membaca ID game dan memfilter
- [ ] `api/missions.js` + `api/_turso.js`: pool misi harian per game
- [ ] `api/match.js`: progres misi dan pengali event sesuai game
- [ ] `api/shop.js` + `api/_shop.js`: filter daftar dan validasi pembelian
- [ ] `api/bootstrap.js`: teruskan ID game
- [ ] `schema.sql` dan `README.md` diperbarui

## 2b. Rank per game
- [x] `api/_turso.js`: tabel `game_ranks`, penanda game di `match_history` dan `player_rivals`
- [ ] `api/_tier.js`: aturan tier per game
- [x] `api/match.js`: hitung RP sesuai game
- [x] `api/leaderboard.js`, `api/profile.js`, `api/bootstrap.js`: tampilkan rank sesuai game
- [x] `3d-ludo`: tampilan rank dan tier mengikuti sistem baru
- [ ] Cek data lama yang mungkin tercampur
- [ ] Uji: match di satu game tidak mengubah rank game lain

## AI 3D Ludo
- [x] 1. 144 akun AI khusus Ludo + tampil di leaderboard server
- [ ] 2. Matchmaking 3 AI acak sesuai LP pemain
- [ ] 3. LP pemain dan AI berubah di akhir match (pengali level AI)
- [ ] 4. Simulasi AI di belakang layar
- [ ] 5. Game: tampilkan AI Ludo dan perubahan LP
- [ ] 6. Mabar: host memilih AI pengisi slot

## 3. Admin
- [ ] UI: pilihan game di form misi dan event, serta pengelolaan target item shop
- [ ] MCP: parameter `target_games` untuk misi dan event

## 4. Klien
- [x] `3d-ludo`: kirim `ludo3d` di `DlcManager.gd`, `RankingClient.gd`, `WorkshopPage.gd`
- [ ] `crate-buddies`: kirim `cuptip`

## 5. Data & uji
- [ ] Tandai DLC dan konten khusus per game
- [ ] Uji: `ludo3d`, `cuptip`, dan tanpa ID
- [ ] Uji: edit DLC dan misi tidak menghapus field lain
- [ ] Deploy Vercel dan cek endpoint live

> Catatan deploy: Vercel melewati build bila commit terakhir dalam satu push tidak menyentuh server. Push perubahan server sebagai commit terakhir.
