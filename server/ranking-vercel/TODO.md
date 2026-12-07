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
- [x] Commit perubahan DLC yang masih lokal di `mcp-coding-server`

- [x] `api/dlc.js` + `api/admin.js`: commit, push, deploy, lalu restart MCP (perbaikan sudah ada secara lokal)
- [x] Cek pola timpa data yang sama pada event dan season
- [x] Misi 3D Ludo disaring di GET misi, klaim, dan hasil match
- [x] Restart MCP Termux setelah perubahan `adminpanel-tools.mjs`

## 2. Server
- [x] `api/_turso.js`: migrasi kolom `target_games` di `mission_templates`, `shop_items`, `live_events`
- [x] Helper bersama untuk membaca ID game dan memfilter (`api/_game.js`)
- [x] `api/missions.js` + `api/_turso.js`: pool misi harian per game
- [x] `api/match.js`: progres misi dan pengali event sesuai game
- [x] `api/shop.js` + `api/_shop.js`: filter daftar dan validasi pembelian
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
- [x] 2. Matchmaking 3 AI acak sesuai LP pemain
- [x] 3. LP pemain dan AI berubah di akhir match (pengali level AI)
- [x] 4. Simulasi AI di belakang layar
  - **Temuan pemeriksaan langkah 4 (04/12) — bereskan SEBELUM langkah 5.** Ukuran live: `GET /api/leaderboard?game=ludo3d&limit=100` permintaan pertama **9,7 dtk** (batas klien 8 dtk), berikutnya 1,1 dtk.
  - [x] 4a. Latensi: jalankan tick/simulasi SETELAH respons terkirim (`waitUntil` dari `@vercel/functions`) atau lewat Vercel Cron; jangan `await` di jalur GET leaderboard maupun POST `/api/match`. Penyebab dari kode: (1) GET leaderboard menjalankan `ensureAiAccounts` + `maybeTickDynamicAiRanks` (TDM) lalu `maybeTickLudoAi` berurutan walau `game=ludo3d`; (2) cold start `ensureLudoAi` ±12 query berurutan; (3) `simulateLudoAi` 1 SELECT + 1 UPSERT per pemain, berurutan (±16 query per 2 match); (4) `applyLudoSolo` menunggu `simulateLudoAi` di dalam POST `/api/match`.
  - [x] 4b. Gabungkan query: satu `SELECT ... IN (...)` untuk seluruh pool + satu batch UPSERT.
  - [x] 4c. Pembatas global: simpan `last_tick` di DB (`UPDATE ... WHERE last_tick < ?`, cek baris terpengaruh). `lastTick` di memori hanya per instance, sehingga tiap cold start menjalankan simulasi lagi; baca-ubah-tulis tanpa transaksi juga bisa menimpa LP AI yang sama dari dua instance.
  - [x] 4d. **LP AI membengkak (paling penting).** `PLACE_RP[4] = [30, 12, -8, -18]` berjumlah +16/match + bonus tangkap (+3 rata-rata di simulasi) = +4,75 LP/pemain/match; `perf = rp*0.15 + rand*300` membuat yang kaya makin menang; lantai di 0. Simulasi `tools/sim_ludo_ai.mjs` (960 match/hari = batas atas): hari 7 rata-rata 1.974, maks 17.663 (46 Raja Ludo, 58 Pemula); hari 30 maks 71.174 (68 Raja, 71 Pemula, tier tengah kosong). Perbaikan: delta AI-vs-AI berjumlah nol (tanpa bonus tangkap), batas atas LP (mis. 2.400), tarikan lemah ke `initial_rp`, bobot LP di `perf` lebih kecil. Uji ulang dengan skrip sampai sebaran tier stabil.
  - [x] 4e. Ukur latensi `POST /api/match` memakai pemain uji `zz_smoketest` (belum diukur).
- [x] 5. Game: tampilkan AI Ludo dan perubahan LP
- [ ] 6. Mabar: host memilih AI pengisi slot

## 3. Admin
- [ ] UI: pilihan game di form misi dan event, serta pengelolaan target item shop
- [x] MCP: parameter `target_games` untuk misi dan event

## 4. Klien
- [x] `3d-ludo`: kirim `ludo3d` di `DlcManager.gd`, `RankingClient.gd`, `WorkshopPage.gd`
- [ ] `crate-buddies`: kirim `cuptip`

## 5. Data & uji
- [x] Tandai DLC dan konten khusus per game
- [ ] Uji: `ludo3d`, `cuptip`, dan tanpa ID
- [ ] Uji: edit DLC dan misi tidak menghapus field lain
- [x] Deploy Vercel dan cek endpoint live

> Catatan deploy: Vercel melewati build bila commit terakhir dalam satu push tidak menyentuh server. Push perubahan server sebagai commit terakhir.


## 6. Sistem QA DLC (`draft` → `review` → `published`) — Fase Q1 (Done)
- [x] **Q1.1 Migrasi `dlc_packages` (`api/dlc.js`):** Tambah kolom `qa_status` (default `'published'` untuk paket lama aktif), `qa_notes`, dan `qa_updated_at`.
- [x] **Q1.2 Filter Channel di `GET /api/dlc`:** Publik hanya mendapat `qa_status = 'published'`; `?channel=review` + `qa_key` valid mendapat `('published', 'review')` dengan `Cache-Control: no-store`.
- [x] **Q1.3 Endpoint `set_qa_status` & `verify_qa_voucher` di `POST /api/dlc`:** Transisi status cepat (`draft → review → published → archived`) + validasi Kode Voucher QA Preview dari Shop.
