# Pusat Data Ranking — The Cup Tip (Vercel + Turso)

Layanan API & dashboard web ranking di **Vercel** yang terhubung ke database **Turso (`libSQL`)** agar data tetap *always-on* tanpa *database sleep*.

## 1. Siapkan Database Turso
1. Buat database baru di dashboard Turso, lalu salin:
   - `TURSO_DATABASE_URL` (`libsql://...` atau `https://...`)
   - `TURSO_AUTH_TOKEN`
2. Jalankan isi `schema.sql` pada database tersebut agar tabel `players`, `seasons`, `season_ranks`, `player_rivals`, `player_daily_missions`, dan `match_history` terbentuk.

## 2. Deploy ke Vercel
1. Arahkan *Root Directory* proyek Vercel ke `server/ranking-vercel`.
2. Tambahkan *Environment Variables* di Vercel:
   - `TURSO_DATABASE_URL`
   - `TURSO_AUTH_TOKEN`
   - `RANKING_SIGNING_SECRET` *(opsional; jika diisi, header `X-CupTip-Signature` HMAC-SHA256 wajib dikirim klien)*
3. Deploy proyek di Vercel.

## 3. Endpoint API
- `GET /api/health` — Cek status server & *season* aktif.
- `GET /api/leaderboard?limit=25&player_id=<id>` — Ambil peringkat *season* aktif, ringkasan profil pemain, dan riwayat rival (*head-to-head*).
- `POST /api/match` — Kirim hasil pertandingan (`player_id`, `nickname`, `avatar_color`, `mode`, `map_id`, `won`, `xp_delta`, `kills`, `bases_destroyed`, `boss_kills`, `rivals[]`) untuk memperbarui XP, RP/Tier *season*, rekam jejak lawan, dan progres misi harian.
- `GET /api/missions?player_id=<id>` — Ambil daftar misi harian aktif (reset harian WIB).
- `POST /api/missions` — Klaim hadiah misi harian (`player_id`, `mission_id`) yang sudah memenuhi target.


## Struktur panel admin (index.html)

- `index.html` — kerangka: header + pemilih game (Semua / The Cup Tip / 3D Ludo), menu samping, dan kartu per halaman (`data-page`, `data-games`).
- `panel/panel.css` — gaya.
- `panel/js/*.js` — skrip per fitur (core, leaderboard, admin-load, missions-events, rank-login, season, ads, dlc, players, shop). `scope.js` mengatur pilihan game + halaman (disimpan di localStorage), `init.js` titik masuk.
- Filter game: data dengan `target_games` kosong tampil di semua game; pilihan game juga mengisi otomatis isian "Game" di form.
- Halaman baru: tambahkan `data-page`/`data-games` pada kartu dan satu tombol di `#sideNav`.

## Login panel admin

Panel meminta login (cookie sesi HttpOnly 30 hari, ditandatangani dari `AUTH_SECRET`).

- Env Vercel: `ADMIN_PASSWORD` (wajib agar login username aktif), `ADMIN_USERNAME` (opsional, default `admin`).
- Cadangan: tab "Masuk dengan Admin Key" menukar `RANKING_ADMIN_KEY` menjadi sesi.
- Endpoint: `/api/admin?auth=1` (GET status, POST login/logout) — sengaja di dalam `admin.js` agar jumlah fungsi Vercel tidak bertambah.
- Alat otomatis/MCP tetap memakai header `X-Admin-Key` seperti sebelumnya.

<!-- redeploy: ADMIN_PASSWORD aktif -->
