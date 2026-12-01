# Plan — Statistik Pertandingan Akurat untuk Ranking / VP / Hadiah (menyangkut SEMUA gameplay)

Tujuan: RP, XP, Victory Point (VP), misi harian, rival & hadiah musim dihitung dari data pertandingan yang **benar**
di semua mode, bukan angka tetap. Dikerjakan satu langkah = satu commit + push; tandai "belum dites di Godot/HP".

## 1. Kondisi sekarang (hasil audit kode)
- Satu-satunya jalur ke ranking: `Main._finish_match()` → `_record_ranking_match()` → `RankingClient.record_match_result()`.
- `_record_ranking_match` selalu mengirim `kills = 0`, `bases_destroyed = 0`, `boss_kills = 0` → bonus kill/markas/boss VP & RP **belum pernah terhitung**; misi "Hancurkan markas" & "Kalahkan 4 unit" tidak pernah maju.
- Penentuan menang = `winning_team == 0` (tim 0 = pemain). Di Mabar, Tamu dari tim lain/tamu kooperatif tidak punya definisi menang sendiri.
- Atribusi kill hanya per **tim** (`Unit._last_attacker_team`), bukan per **penyerang**; tidak tahu apakah pelakunya manusia atau AI sekutu. `take_damage(amount, impulse, attacker_team)` dipanggil dari `Projectile.gd` (4×), `BossRaidController` (5×), `Unit.gd` (2×), `SumoController`, `ZombieController`, `Crate.gd`, `StormZone.gd`, `MabarSync.gd`.
- Mode yang **memakai `_finish_match`**: TDM (Last Base Standing), Flags, Kill, Fortress, KOTH, Zombie, Payload, Boss Raid, Sumo, Tank.
- Mode yang **punya akhir sendiri / belum terhubung ke ranking**: Battle Royale (`BrMode`), Survival Wave (`SurvivalMode`), Racing (`RaceMode`), Cup Ball (`CupBallMode`), Bomb (`BombController`) — kemenangan di sini belum tercatat sama sekali.
- `modes/ranked/` dan `modes/tournament/` baru README (rencana).
- Tingkat kesulitan AI (`current_difficulty`) tidak ikut dilaporkan → farming lawan Easy sama nilainya dengan Hard.

## 2. Desain
**Pengumpul statistik `MatchStats`** (`scripts/MatchStats.gd`, objek ringan milik `Main`, direset tiap `_start_new_match`):
`mode, map_id, difficulty, started_at/duration_s, kills, deaths, assists, damage_dealt, bases_destroyed, boss_kills, objectives (bendera/zona/payload/gol/bom), score_mvp, placement (BR/Racing/Survival), won`.
API: `begin(mode, map, diff)`, `add(kind, n=1)`, `snapshot()`, `finish(won, extra)`.

**Atribusi penyerang:** tambah argumen opsional `attacker: Node3D = null` pada `Unit.take_damage` (kompatibel mundur). Unit menyimpan `_last_attacker` (WeakRef) + waktu; kill dikreditkan ke penyerang yang melukai ≤6 dtk terakhir; "milik pemain" = `is_player_controlled` (manusia lokal). Assist = pelukai lain ≤6 dtk. Jalur non-unit (ranjau, badai BR, jatuh) tidak mengkredit siapa pun.

**Laporan standar tiap mode:** satu fungsi `Main.report_match_result(extra: Dictionary)` dipanggil di akhir SETIAP mode (menggantikan perhitungan tetap di `_record_ranking_match`), `extra` berisi statistik khas mode (mis. flags ditanam, detik zona, tank dihancurkan, posisi finis).

**Bobot per mode di server** (`_vp.js` / tabel konfigurasi): dasar VP/RP/XP per mode, pengali kesulitan (Easy ×0,5 · Normal ×1 · Hard ×1,25), VP berbasis posisi untuk BR/Racing/Survival (juara 1 = penuh, turun bertahap).

**Validasi server (anti-farm/anti-cheat):** durasi minimum 60 dtk (di bawah itu: 0 VP/RP), batas kill per menit, batas `objectives`, whitelist `mode`, `match_id` unik (sudah), kolom baru di `match_history` (`kills, deaths, duration_s, difficulty`) lewat migrasi `ALTER TABLE` pada bootstrap skema.

**Mabar:** Host adalah sumber statistik untuk semua manusia: Host menghitung kill/mati per peer (lewat atribusi di atas) dan mengirim paket `result` berisi statistik tiap peer + pemenang; tiap klien mencatat hasilnya sendiri sekali (cek `match_id` = kode ruang + ronde). Spektator tidak mencatat.

## 3. Urutan pengerjaan
- [x] **M1 — `MatchStats` + wiring dasar.** Buat kelas, `Main.stats`, `begin()` di `_start_new_match`, `snapshot()` di `_record_ranking_match` (ganti nilai 0 tetap); kirim juga `difficulty`, `duration_s`, `deaths`.
- [ ] **M2 — Atribusi penyerang.** Argumen `attacker` di `Unit.take_damage`; teruskan dari `Projectile.gd`, tembakan langsung, turret, tank, ledakan; `_last_attacker` + jendela 6 dtk; hitung kill/assist/death/damage ke `MatchStats` (hanya unit milik pemain lokal).
- [ ] **M3 — TDM penuh.** Markas yang dihancurkan oleh tim pemain → `bases_destroyed`; kill/death/assist; skor MVP (kill×3 + assist + markas×10 + damage/100 − death×1) dan `mvp` bila tertinggi di tim.
- [ ] **M4 — Mode yang sudah memakai `_finish_match`.** Tambahkan statistik khas: Flags (bendera), Kill (kill/streak), Fortress (benteng), KOTH (detik zona), Zombie (selamat/infeksi), Payload (jarak), Boss Raid (`boss_kills`, damage ke boss), Sumo (knockback/ring-out), Tank (tank hancur).
- [ ] **M5 — Mode dengan akhir sendiri.** Hubungkan BR (posisi akhir, kill), Survival Wave (gelombang tercapai), Racing (posisi finis, lap tercepat), Cup Ball (skor gol, menang/kalah), Bomb (ronde menang, pasang/jinakkan) ke `report_match_result`.
- [ ] **M6 — Server.** Validasi & batas, bobot per mode + pengali kesulitan, VP berbasis posisi, kolom baru `match_history` (migrasi otomatis), respons berisi rincian `vp_parts`; uji lewat curl pada pemain uji.
- [ ] **M7 — Mabar.** Host mengumpulkan statistik per peer, paket `result`, pencatatan satu kali per klien, kasus keluar di tengah match (tidak dihitung menang).
- [ ] **M8 — UI.** Layar hasil menampilkan rincian (kill/mati/assist, markas, MVP badge) di bawah baris hadiah; `RankingPanel` memakai riwayat baru.
- [ ] **M9 — Uji menyeluruh.** Matriks 15 mode × {menang, kalah, keluar di tengah, offline→sinkron} + 2 HP Mabar; bersihkan data uji (`zz_smoketest`, `test`) dari Turso.

## 4. Risiko / catatan
- Menyentuh banyak file gameplay (`Unit.gd`, `Projectile.gd`, semua controller): kerjakan per langkah, parser (`tools/check_gd.py`) tiap commit, jangan ubah logika gameplay — hanya menambah pencatatan.
- Beberapa AI/sesi bekerja pada repo yang sama: cek `git status` sebelum edit, hanya commit file milik langkah ini.
- Klien hanya **melapor**; angka resmi tetap dari server. Perkiraan lokal di `RankingClient` harus mengikuti rumus server (`_vp.js`) — jika bobot berubah, perbarui keduanya (atau ambil bobot dari server saat sinkron).
