# Rencana — Mabar (online) untuk Mode Ludo 3D

Status: **IMPLEMENTASI LM1–LM7 SELESAI (menunggu uji 2–4 HP di LM8)** — hasil audit kode pada commit `HEAD` saat dokumen ini ditulis.

## 1. Audit: apa yang sudah ada
- `modes/ludo/*` (LudoMode 2103 baris, LudoLobby, LudoBoardBuilder, LudoCatalog): Ludo 3D offline, 2–4 pemain, AI, dadu fisika, timer 20 dtk pilih pion, ranking. **Tidak ada kode jaringan sama sekali** (tidak ada MabarNet/peer/host di folder ini).
- Infrastruktur Mabar (dibuat untuk TDM) yang bisa dipakai ulang:
  - `server/mabar-worker/src/index.js` — relay WebSocket Cloudflare Durable Object, `MAX_PLAYERS = 4` (= 4 warna Ludo), host-authoritative, paket dengan `t` selain `room_config/start/match_result/ping/...` diteruskan ke semua peserta dengan field `from = peerId`.
  - `scripts/MabarNet.gd` — klien generik: `connect_room()`, `send_packet()`, sinyal `room_joined`, `roster_updated`, `match_started`, `packet_received`, `fetch_open_rooms()`.
- `MabarSync.gd` khusus TDM (sinkronisasi dunia real-time) — **tidak dipakai**: Ludo berbasis giliran sehingga cukup sinkron keputusan.

## 2. Desain: lockstep keputusan, host sebagai wasit
Ludo deterministik: dengan state sama + urutan (angka dadu, pion yang dipilih) yang sama, `_execute_move`, tangkap, bonus, `_advance_turn` memberi hasil sama di semua klien. Karena itu yang dikirim hanya **keputusan**:

| Paket (`t`) | Arah | Isi | Catatan |
|---|---|---|---|
| `ludo_roll_req` | tamu → host | `team` | tamu menekan ROLL saat gilirannya; host validasi |
| `ludo_roll` | host → semua | `team`, `val` | host menentukan angka (`_roll_dice_for_team`), semua memutar animasi dadu menuju `val` |
| `ludo_pick_req` | tamu → host | `team`, `pawn` | validasi: pawn ∈ `_movable_pawns` |
| `ludo_pick` | host → semua | `team`, `pawn` | juga dipakai untuk pilihan AI & auto-pick timeout |
| `ludo_ai` | host → semua | `team` | pemain keluar → timnya diambil alih AI |
| `ludo_end` | host → semua | `placements` | opsional (hasil sebenarnya juga deterministik) |

Aturan penting:
1. **Hanya host** menjalankan AI, timer auto-roll (10 dtk) dan timer auto-pick (20 dtk); tamu menunggu paket.
2. Urutan giliran harus sama di semua klien: `_active_teams` dihitung dari **tim host** (bukan dari `_human_team` lokal). `_human_team` tetap per-klien (untuk kamera/HUD).
3. Paket yang datang saat animasi lokal belum selesai (`_phase == "rolling"`) **diantrekan** dan diproses ketika `_phase` sesuai (`wait_roll` / `choose_pawn`).
4. Pion tunggal yang bisa jalan tetap auto-move lokal (deterministik, tanpa paket).
5. Bergabung hanya sebelum mulai (tanpa join di tengah main pada tahap awal). Penonton: tahap lanjut.
6. Pemain keluar/terputus → host menandai tim `is_ai = true` dan menyiarkan `ludo_ai`.

## 3. Titik kait di `LudoMode.gd`
- `start_mode(cfg)` — baca `cfg.options.mabar` (peta peer→tim, `turn_start_team`, `net_role`); bentuk `_players[t].owner_peer`.
- `_begin_turn()` — tamu: jangan jadwalkan AI/timer; host: jadwalkan seperti sekarang.
- `_on_roll_pressed()` — tamu: kirim `ludo_roll_req`, jangan `_do_roll()` langsung.
- `_do_roll(forced_val := -1)` — pakai `forced_val` bila ada; host menyiarkan `ludo_roll`.
- `_on_roll_finished()` — pemilihan pion: AI (host) → siarkan `ludo_pick`; manusia lokal → input → (tamu) `ludo_pick_req`; manusia remote → tunggu `ludo_pick`.
- `_execute_move(team, pawn, roll)` — tetap lokal & deterministik.
- Antrean paket + pemroses di `_process`.

## 4. Lobi & room
- **Kode room = 6 angka** (mis. `482915`) untuk Ludo maupun TDM. Mode dibedakan server lewat parameter `?mode=ludo|tdm` (disimpan di meta room & registry `/rooms`), BUKAN awalan kode; klien membaca `MabarNet.room_mode`. Lobi TDM hanya menampilkan `mode=tdm`, lobi Ludo hanya `mode=ludo`; kode yang sudah dipakai mode lain ditolak server (409). Ludo menolak pemain baru bila match sudah berjalan (penonton boleh).
- `LudoLobby.gd`: tombol MABAR (buat room / gabung kode / daftar room terbuka), daftar pemain & warna (tiap peer warna berbeda), slot kosong diisi AI, host menekan MULAI → `MabarNet.send_start(options)`.

## 5. Tugas (satu per satu, tiap langkah = 1 commit + `tools/check_gd.py`)
- [x] LM1 — `scripts/LudoNet.gd`: pembungkus protokol (bentuk/validasi paket, otorisasi pengirim, antrean per fase `pop_for(phase)`, pemetaan peer→tim, kode room `LD*`) di atas `MabarNet`, tanpa mengubah gameplay. RefCounted (bukan autoload); dipasang LudoMode lewat `attach(MabarNet)`. Belum diuji jaringan.
- [x] LM2 — Lobi Ludo: tombol ◈ MABAR → modal `LudoMabar.gd` (buat room `LD*`, gabung kode / daftar room terbuka, daftar pemain + warna tim, keluar room); START jadi START MABAR (host) / MENUNGGU HOST (tamu); host mengirim `start` dengan `options.mabar = {peers: {peerId: tim}, host_peer, host_team}`; semua klien menerima lewat `MabarNet.match_started` dan menambah `net_role`/`my_peer` lokal. Lobi TDM menyaring room `LD*` dan mengabaikan `start` room Ludo. **Catatan:** sampai LM3–LM5 selesai, pertandingan online dimulai di semua klien tetapi BELUM tersinkron (masing-masing masih main offline).
- [x] LM3 — Modul `modes/ludo/LudoSync.gd` (pola modular seperti `MabarSync.gd` TDM) + kait `LudoMode.start_mode`: peran host/tamu, urutan giliran kanonik dari tim host, konversi warna `TeamColors`→tim Ludo.
- [x] LM4 — Sinkron lempar dadu (`ludo_roll_req`/`ludo_roll`), `forced_val` di tamu, antrean paket per fase (`_pump_sync_packets`).
- [x] LM5 — Sinkron pilih pion (`ludo_pick_req`/`ludo_pick`) + timer auto-roll 10 dtk & auto-pick 20 dtk otoritatif di Host.
- [x] LM6 — Deteksi keluar/terputus di Host → AI ambil alih + siarkan `ludo_ai` + notifikasi & update kartu; fallback lokal di Tamu bila koneksi putus.
- [x] LM7 — Siaran `ludo_end` dari Host, giliran tetap berjalan saat pemain finis di Mabar, & pencatatan ranking per klien dengan `match_id = <token>:<player_id>`.
- [ ] LM8 — Uji: 2–4 HP, menang/kalah/keluar di tengah, dadu 6 berturut-turut, tangkap, finish, timeout.

## 6. Risiko
- Tidak bisa diuji jaringan dari Termux; semua uji nyata di HP (≥2 perangkat).
- ~~Divergensi state oleh sumber acak lokal~~ — **AUDIT SELESAI**: `randf/randi` hanya ada di `_roll_dice_for_team` (angka dadu, host saja; tamu memakai `forced_val`), `_do_roll` (arah lempar fisika, visual), dan `_ai_choose_pawn` (noise pilihan AI, host saja). Jalur logika `_execute_move` / `_after_move_landed` / `_advance_turn` **deterministik** → lockstep keputusan valid.
- Waktu animasi dadu berbeda antar klien → antrean paket (aturan 3).
