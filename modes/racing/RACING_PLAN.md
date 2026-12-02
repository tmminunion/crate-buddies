# RACING_PLAN — Car Racing Futuristik, Panjang & Variatif

> Dokumen serah-terima untuk AI/dev lain. Kerjakan **satu fitur → tes → commit → push → centang di sini & di `TODO.md` (Phase 11)**, lalu lanjut fitur berikutnya.
> Terakhir diperbarui: 2026-11-30. Status: F1, F3, F4 selesai (dites Godot cloud headless saja); polesan visual/HUD/kart/scenery sudah ada (belum dites di HP, Godot tak ada di Termux). **Kerjakan langkah di bagian 4 BERURUTAN, mulai dari yang pertama belum dicentang.** Jika token habis, AI berikutnya lanjut dari langkah itu.

## 0. Tujuan (permintaan Baim)
1. Trek **lebih panjang & variatif** (naik-turun, hairpin, chicane) untuk semua map.
2. Elemen **futuristik**: **jembatan**, **terowongan**, neon, gerbang holografik, ramp/lompatan.
3. Mode baru **Street Runner** (jalan tak berujung, lalu lintas, skor) — dinamis untuk semua map.
4. Trek **dinamis** di semua map (waktu/cuaca/hazard bergerak).
5. **Senjata lebih keren** (VFX, jenis baru).
6. **Mobil lebih variatif** (kelas, statistik, bodi).

## 1. Peta arsitektur saat ini (fakta kode, jangan ditebak ulang)
| File | Peran | Catatan penting |
|---|---|---|
| `modes/racing/tracks/<map>.json` | Data trek: `name, ground, road, curb_a, curb_b, prop_a, prop_b, pts:[[x,z],...]` | 4 map: `island, canyon, factory, arctic`. Titik kontrol **2D** (x,z). Fallback ke `TRACK_THEMES` di `RaceTrack.gd` |
| `RaceTrack.gd` | Bangun spline tertutup (Catmull-Rom + 4x smoothing), jalan (SurfaceTool), ground, start arch, boost pad, item box, scenery | `SAMPLES` kini **variabel adaptif** (`MIN_SAMPLES` 220, ±2.5 m/sampel); ada `heights[]`, `widths[]`, `section_kind[]`, `offroad_limit(seg)`; `project_position()` mengembalikan juga tinggi & kemiringan dan menolak segmen beda lantai >3.5 m. Jembatan (F3) & terowongan (F4) sudah dibangun dari `sections`, tetapi **belum ada di trek asli** (hanya `tracks/examples/hill_loop.json`, tak bisa dipilih di lobi) |
| `KartRacer.gd` (802 baris) | Fisika arcade + visual kart + drift/boost + AI | kart mengikuti kemiringan jalan (`_follow_ground`, `_slope_now`); bodi di `_build_kart_visual` + efek (`_make_fx/_update_fx`); konstanta `MAX_SPEED 34, ACCEL 28, TURN_RATE 1.78`; batas off-road via `track.OFFROAD_LIMIT` |
| `RaceMode.gd` | Game loop, kamera, HUD (kelas dalam `RaceHud`, `GlassBack`), item (`turbo, missile, triple_missile, shield, bomb, shockwave`), podium | `ITEM_LABELS/ITEM_COLORS`; `use_racer_item()` |
| `TrackScenery.gd` | Dekor MultiMesh (tribun, bendera, lampu, papan, awan, blimp, dekor per tema) | **Belum sadar 3D**: `HALF_W = 8.4` tetap, posisi y=0, tribun start pakai `pts[0]` + offset sampel tetap. Langkah S0 memperbaikinya |
| `RacingLobby.gd` | Lobi: pilih map, lap, kesulitan, warna | Tambah pemilih **mode (GP / Street Runner)** & **kelas mobil** di sini |
| `scripts/ModeRegistry.gd` | Registrasi mode (`lobby_script`, `game_script`) | Street Runner bisa jadi entri baru atau sub-mode racing |
| `modes/README.md` | **Kontrak** lobi/mode (sinyal `exit_requested`, `restart_requested`, `start_mode(cfg)`) | Jangan melanggar; jangan sentuh `Main.gd` kecuali terpaksa |

Aturan kerja bersama: tab (bukan spasi) di GDScript; Godot 4.3 GL Compatibility (mobile) → **hemat draw call** (pakai `MultiMesh`, hindari ratusan `MeshInstance3D`); jaga FPS HP kelas menengah; semua teks UI **Bahasa Indonesia**.

## 2. Alur kerja per fitur (WAJIB)
1. `git pull --rebase` dulu (banyak sesi mengedit paralel; cek `git log -- modes/racing`).
2. Kerjakan **hanya** fitur berikutnya yang belum dicentang. Ubah seminimal mungkin di file di luar `modes/racing/`.
3. Cek sintaks/jalan: jika ada Godot → `godot --headless --path . --import` lalu jalankan skrip tes; jika tidak ada, pastikan CI build (`.github/workflows/build-apk.yml`) hijau setelah push.
4. Commit pesan: `feat(racing): <fitur>` + trailer yang diminta lingkungan. **Satu fitur = satu commit = satu push.**
5. Centang item di bagian 4 dokumen ini **dan** di `TODO.md` (Phase 11); tulis catatan "diuji di: Godot cloud / HP / belum" agar jujur.

## 3. Desain per fitur

### F1 — Fondasi trek 3D (WAJIB paling awal, tanpa ini F3/F4 mustahil)
- Format JSON v2 **kompatibel mundur**: `pts` boleh `[x,z]` (lama) atau `[x,z,y,w]` (`y` tinggi jalan, `w` lebar setengah-jalan, default 8.4). Tambah opsional `"sections": [{"from":12,"to":16,"type":"bridge|tunnel|jump|ramp"}]` (indeks titik kontrol, lingkaran tertutup).
- `RaceTrack.gd`: simpan `heights[]`, `widths[]`, `section_kind[]` per sampel; hapus `pt.y = 0.0`; `SAMPLES` jadi **adaptif** = `ceil(panjang_spline / 2.5 m)` (variabel instance, bukan const; perbarui semua pemakai: `get_start_grid_transform`, `project_position`, `KartRacer`, `RaceMode`, `TrackScenery`).
- `tangents` 3D (ikut kemiringan), `rights` tetap horizontal; mesh jalan pakai `widths[i]`.
- `KartRacer`: `global_position.y = track_height(proj) + 0.14 + hop_y`; pitch badan ikuti kemiringan; saat melompat dari ramp gunakan `hop_vy` fisika sederhana (gravitasi).
- `project_position()` kembalikan juga `height`; tetap hint-window (skala jendela dengan `SAMPLES`).
- `OFFROAD_LIMIT` → fungsi `offroad_limit(seg)` = `widths[seg] + 1.7`.
- Ground: skala PlaneMesh dari bbox trek (+margin) bukan 680 tetap; di bawah jembatan ground/air harus lebih rendah dari deck.
- **Kriteria selesai**: trek lama tampil & main identik; 1 trek uji dengan bukit (y 0→12→0) bisa dilalui kart dan AI tanpa tembus/terbang.

### F2 — Trek lebih panjang & variatif
- Target panjang 1,8–3 km (±60–90 detik/lap di MAX_SPEED 34); 2–3 lap default. Redesign 4 trek (`island, canyon, factory, arctic`) + 4 trek baru bila memungkinkan (mis. `neon_city`, `skyline_loop`).
- Variasi wajib: hairpin, chicane S, tikungan menurun/menanjak, jalan lebar-sempit bergantian, **jalan pintas** (opsional, risiko-hadiah boost pad).
- Tool bantu: `tools/validate_tracks.py` (tulis baru): cek tidak ada titik terlalu rapat, jari-jari tikungan minimum ≥ lebar jalan, trek tertutup, tidak berpotongan di ketinggian sama (kecuali overpass).
- Perbarui thumbnail/preview di `RacingLobby.gd` (data-driven dari `pts`).

### F3 — Jembatan
- Section `bridge`: dek (box/ekstrusi dari spline), pagar kiri-kanan, pilar tiap ~12 m (MultiMesh), lampu di tiang. Di bawahnya: air/jurang (bidang air bergerak pelan) — map island: laut/selat, canyon: jurang, factory: kanal limbah, arctic: celah es.
- Overpass: trek boleh melintang di atas bagian lain (y beda ≥ 6 m); pastikan `project_position` tidak "loncat" ke segmen lain (filter selisih tinggi > 3 m).
- Kriteria: kart tidak jatuh; kamera tidak menembus pagar; AI melewati normal.

### F4 — Terowongan
- Section `tunnel`: cangkang setengah-silinder/arc di atas jalan (SurfaceTool), strip lampu emisif di langit-langit, pintu masuk dengan portal bercahaya.
- Saat kart pemain di dalam: turunkan `ambient/sun` energy (lerp halus lewat `WorldEnvironment`/`DirectionalLight3D` yang sudah ada di mode), efek gema SFX opsional.
- Kamera: jangan menembus atap — turunkan jarak/tinggi kamera di section tunnel.
- Kriteria: tidak ada flicker z-fighting; FPS stabil; kamera tak tembus.

### F5 — Futuristik + dinamis untuk semua map
- Neon: tepi jalan emisif (curb emission), garis tengah berdenyut, gerbang holografik (checkpoint visual), strip magnet **boost**, **ramp/jump**, tabung kaca/loop pendek (opsional).
- Dinamis per map (data di `TRACK_THEMES`/JSON `"dynamic"`):
  - `island`: siklus siang→senja→malam per lap, ombak di bawah jembatan.
  - `canyon`: badai debu (visibilitas turun), batu jatuh terjadwal (hazard terlihat dulu).
  - `factory`: conveyor boost, gerbang/pres berputar, percikan las.
  - `arctic`: aurora malam, petak es (grip turun), hujan salju (partikel hemat).
- Semua efek ringan (CPUParticles3D sedikit, MultiMesh), bisa dimatikan lewat opsi "Efek: Tinggi/Rendah".

### F6 — Mode Street Runner (baru)
- File baru `modes/racing/StreetRunMode.gd` (+ opsi di `RacingLobby.gd`: pilih **GP / STREET RUNNER**). Mengikuti kontrak `modes/README.md`.
- Inti: jalan **tak berujung** dibangun per-chunk (±60 m: lurus, tikungan L/R, jembatan, terowongan, ramp) di-stream di depan dan dibuang di belakang (jaga memori/FPS). Tema visual dari map terpilih (island/canyon/factory/arctic), waktu & cuaca berubah seiring jarak.
- Gameplay: 3 jalur (geser kiri/kanan, boleh drift ringan), lalu lintas (mobil searah lambat + berlawanan), rintangan (barikade, drum), koin & pickup nitro; kecepatan naik bertahap; **nyawa/HP** tabrakan; skor = jarak + near-miss combo + koin; rekor lokal disimpan di `user://street_run.json`.
- Kontrol: `UnifiedTouchPad` — kiri/kanan, tombol NITRO & REM. Pakai visual `KartRacer` (kelas mobil dari F8).
- Kriteria: 5 menit main tanpa kebocoran memori (hitung node), FPS stabil, restart cepat.

### F7 — Senjata lebih keren
- Item baru (tambah ke `ITEM_LABELS/COLORS` + `use_racer_item`): **homing missile** (mengunci pembalap depan, jejak asap), **EMP** (matikan item lawan di radius), **oil slick** (licin), **ranjau magnet**, **laser beam** (garis lurus pendek), **gravity well** (tarik pelan), **time slow bubble**.
- VFX: jejak partikel, ledakan (CPUParticles3D + flash + camera shake), indikator peringatan di HUD saat dikunci, roulette animasi saat ambil item box, "gold box" = versi upgrade.
- Seimbangkan: peluang item berdasar posisi (juara depan dapat item lemah) — fungsi `_roll_item(rank)`.

### F8 — Mobil variatif
- Kelas (statistik = pengali konstanta `MAX_SPEED/ACCEL/TURN_RATE/drift`): **Speedster** (cepat, belok berat), **Drifter** (drift kuat), **Heavy** (tahan serang, lambat), **Hover** (futuristik: licin, tanpa roda, bayangan neon), **Buggy** (ringan, tahan off-road), **Muscle** (akselerasi tinggi).
- Bodi: variasi mesh prosedural di `_build_kart_visual()` per kelas (atau GLB dari `tools/generate_blender_assets.py` — tambah model mobil bila perlu).
- Lobi: kartu pilih kelas + bar statistik + pratinjau; AI memakai kelas acak.
- Terapkan pada GP dan Street Runner.

### F9 — Poles
- Pass performa (draw call, MultiMesh, batas partikel), AI di jalan 3D (kecepatan di tanjakan/jembatan), tes semua 4 map × GP/Street Runner, update `README.md`/`PLAN.md`/`TODO.md`.

## 4. Checklist progres — KERJAKAN BERURUTAN (satu langkah = satu commit = satu push)
Ubah `[ ]` → `[x]` + catatan "diuji di: Godot cloud / HP / belum" setelah selesai. Sinkronkan dengan `TODO.md` Phase 11.

### Sudah selesai
- [x] F1 Fondasi trek 3D (format v2, SAMPLES adaptif, tinggi/lebar per sampel, kart ikut kemiringan)
  - Dites di Godot (cloud, headless) saja: `tracks/examples/hill_loop.json` (345 sampel, tinggi 0..12 m); island tetap 220 sampel & datar.
- [x] F3 Jembatan (+ overpass): dek, pagar, pilar, lampu, air animasi per map; `project_position` menolak segmen beda lantai >3.5 m. Sisi jurang/pagar fisik belum ada. Belum dites di HP.
- [x] F4 Terowongan: cangkang, lampu, portal, redup + OmniLight, kamera turun. Dikembalikan di `_exit_tree`. Strip neon dinding masih tipis. Belum dites di HP.
- [x] Polesan visual (belum dites di HP): `TrackScenery.gd` (bukit, awan, blimp, tribun, bendera, lampu, papan sponsor, dekor per tema, partikel), kart baru + efek, HUD speedometer + tombol kaca 3D tanpa teks, ikon item dinamis, toast perintah AI.

- [x] Pemilih trek di lobi + **variasi trek 3D** `tracks/hill_loop.json` (`"variant": true`, `"maps": [...]`) bisa dimainkan di semua 4 peta (tema/air/dekor/warna tanah mengikuti peta). Lobi: baris **TREK** (KLASIK / HILL LOOP 3D); opsi `track` diteruskan lewat `options` ke `RaceMode.start_mode` -> `RaceTrack.build_track(file, map)`. Lolos parser GDScript; belum dites di Godot/HP. **Cara menambah variasi trek:** taruh JSON baru di `tracks/` dengan `variant:true`, `maps:[...]`, `menu_name`.

### Antrean (urutan wajib)
- [x] **S0 — TrackScenery sadar 3D** (selesai: lolos parser GDScript; belum dites di Godot/HP)
  - Pakai `track.heights[i]` / `widths[i]` untuk posisi y dan jarak samping semua dekor (ganti `HALF_W` tetap dengan `widths[i]`); lewati dekor di sampel `section_kind` bridge/tunnel (jangan tembus dek/atap).
  - Tribun/gerbang start: skala offset sampel dengan `SAMPLES` adaptif (jangan angka tetap), posisi y = `heights[0]`.
  - Uji: `tracks/examples/hill_loop.json` + 4 map lama tampil sama; tak ada dekor melayang/terbenam.
  - Catatan implementasi: `TrackScenery.setup(..., widths, section_kind, ground_y)`; helper `_hw(i)`, `_blocked(i)`, `_m2s(meter)`; dekor tepi jalan (bendera, lampu, papan, pagar, tribun) memakai y jalan + lebar per sampel; prop jauh berpijak di `ground_y`; dekor dilewati di sampel jembatan/terowongan (±3 sampel). Jalan elevated masih pita tanpa tanggul, jadi dekor jarak jauh dari tepi (papan sponsor +7.5 m) bisa tampak menggantung di atas tanah pada bukit tinggi.
- [x] **S1 — F2a: `tools/validate_tracks.py`** (selesai; Python murni, diuji pada 5 trek + 3 trek rusak buatan. Pakai: `python3 tools/validate_tracks.py [id] [--examples] [--strict]`; panjang di luar 1,8–3 km = WARN, jadi GAGAL dengan `--strict`) (Python murni, tanpa Godot): cek titik terlalu rapat, radius tikungan >= lebar jalan, trek tertutup, tidak berpotongan di tinggi sama (kecuali overpass), panjang 1,8–3 km. Jalankan pada semua `tracks/*.json`.
- [x] **S2 — F2b: desain ulang `island`** (selesai: 2,6 km, 32 titik, lolos validator; belum dites di Godot/HP) (1,8–3 km, hairpin, chicane, naik-turun, >=1 jembatan & >=1 terowongan di `sections`). Lolos validator; dites lewat lobi.
- [x] **S3 — F2c: `canyon`** (selesai: 2,5 km; generator tools/gen_track_canyon.py; belum dites di Godot/HP) (aturan sama; fokus tanjakan & jurang).
- [x] **S4 — F2d: `factory`** (selesai: 2,35 km; generator tools/gen_track_factory_arctic.py; belum dites) (aturan sama; fokus terowongan/overpass).
- [x] **S5 — F2e: `arctic`** (selesai: 2,6 km; thumbnail lobi belum dicek; belum dites) (aturan sama; fokus bukit & jembatan es). Lalu perbarui thumbnail lobi bila perlu.
- [x] **S6 — F5a: neon** (selesai: `_build_neon` + `_build_holo_gates` di RaceTrack.gd; belum dites di Godot/HP) — tepi jalan emisif, garis tengah berdenyut, gerbang holografik checkpoint.
- [x] **S7 — F5b: ramp/jump** (selesai sebagian: ramp nyata di `_build_jump_ramps`; strip boost magnet belum; belum dites) nyata (section `ramp`/`jump` saat ini hanya nama; tambah mesh + fisika `hop_vy`), strip boost magnet.
- [x] **S8 — F5c: dinamis per map** (siklus waktu island, badai debu canyon, conveyor/pres factory, aurora/es arctic) + opsi "Efek: Tinggi/Rendah".
- [x] **S9 — F7: senjata baru + VFX** (selesai sebagian: oil, emp, mine, well + roll_item; belum: laser, time slow, roulette, peringatan dikunci, VFX asap misil; belum dites) (homing missile, EMP, oil slick, ranjau magnet, laser, gravity well, time slow; roulette item; peringatan dikunci; `_roll_item(rank)`). Pecah 2–3 senjata per commit bila besar.
- [x] **S10 — F8: mobil variatif** (selesai: `KartRacer.CLASSES`, `_class_visual`, pemilih di RacingLobby; belum dites) (6 kelas pengali statistik, bodi per kelas, kartu pilih + bar statistik di `RacingLobby.gd`, AI kelas acak).
- [x] **S11 — F6: mode Street Runner** (`StreetRunMode.gd`, chunk 60 m di-stream & auto-free, 3 jalur, lalu lintas, rintangan, koin/nitro, near-miss combo, nyawa, skor + rekor `user://street_run.json`, pilihan GP CIRCUIT/STREET RUNNER di `RacingLobby.gd`). Bergantung S10.
- [x] **S12 — F9: poles** — performa HP (`StreetRunMode` mesh/material pooling + `_exit_tree` cleanup), AI di jalan 3D (`KartRacer` lookahead adaptif, clamp jalur ke `track.widths`, & `slope_mult` di tanjakan/turunan), validasi 4 peta (`--strict`) × 2 mode, perbarui `PLAN.md`/`TODO.md` (lolos validator 4 trek + audit performa; belum dites di HP).

### Antrean lanjutan (sesi 1 Des — satu fitur per langkah: implementasi → cek parser → commit → push → lanjut)
- [x] **R1 — Peringatan dikunci misil** (label "DIKUNCI MISIL! N m" berkedip di atas + bip makin cepat saat misil mendekat; `_lock_*` di `RaceMode.gd`; belum dites di Godot/HP)
- [x] **R2 — Misil: jejak asap + ledakan** (`_attach_missile_smoke`, `_vfx_burst` di `RaceMode.gd`; ledakan juga untuk bom/ranjau; belum dites di Godot/HP)
- [x] **R3 — Roulette item** (`KartRacer.item_roulette` 1,1 dtk; ikon tombol item berputar + bip, item belum bisa dipakai sampai selesai, lalu banner hasil; belum dites di Godot/HP)
- [x] **R4 — Senjata laser** (`_fire_laser` di `RaceMode.gd`, ikon `laser` di `UnifiedTouchPad.gd`, masuk pool item; belum dites di Godot/HP)
- [x] **R5 — Senjata time slow** (`_cast_time_slow`, `KartRacer.time_slow` ×0,62 kecepatan 4,5 dtk; ikon jam; perisai menangkal; belum dites di Godot/HP)
- [x] **R6 — Strip boost magnet** (`RaceTrack._build_magnet_strips`: 3 pita ±24 m per lap, hindari jembatan/terowongan/ramp; `KartRacer`: boost menempel + tarikan ke garis tengah; belum dites di Godot/HP)
- [x] **R7 — Cuaca dinamis per peta + opsi EFEK TINGGI/RENDAH** (S8 sebagian: partikel mengikuti pemain — island serbuk sari, canyon badai debu berombak, factory percikan api, arctic salju; tombol EFEK di lobi; `_build_weather` di `RaceMode.gd`; belum dites di Godot/HP). **Sisa S8 → R7b:** siklus waktu island, conveyor/pres factory, aurora arctic.
- [x] **R10 — NOS isi ulang + perbaikan pagar tepi** (tombol petir kuning baru = NOS: tangki 0..100 terpakai 30/dtk saat ditahan, isi ulang 5/dtk pasif +16/dtk saat drift, terkunci sampai ≥25 bila habis; cincin tangki di sekeliling tombol (`UnifiedTouchPad.set_button_fill`); tombol drift kini ikon `skid` biru; keyboard N/Ctrl. Pagar tepi: `Basis.scaled()` → `rot * Basis.from_scale()` agar balok tidak miring/gemuk di tikungan (`TrackScenery._build_barriers`, `RaceTrack` tutup pilar). Belum dites di Godot/HP)
- [x] **R11 — Model mobil lebih variatif** (3 kelas baru dengan bodi lengkap sendiri: FORMULA open-wheel, MONSTER truk roda raksasa, HOT ROD klasik; 6 kelas lama kini beda siluet: sayap GT tinggi/ducktail/tanpa sayap, kanopi gelembung hover, tanpa roll hoop buggy; livery sisi 4 varian per nomor start; roda per kelas via `_set_wheels`; bodi dasar dibungkus `_base_g`; kelas baru masuk lobi (grid 3x3) & AI acak; stat di `KartRacer.CLASSES`; belum dites di Godot/HP)
- [x] **R11 — Model mobil lebih variatif** (6 livery garis/pita + 5 aksesori per pembalap secara deterministik, warna lawan digeser sedikit, 5 lawan memakai kelas berbeda dan bukan kelas pemain; kelas formula/truk/hot rod belum dapat livery; `KartRacer._apply_livery`, `RaceMode._spawn_racers`; belum dites di Godot/HP)
- [x] **R12 — NOS bertambah dari boost pad (+20) dan item box (+15)** (`KartRacer.NOS_PAD_GAIN/NOS_BOX_GAIN`; belum dites di Godot/HP)
- [x] **R7b-1 — Siklus waktu peta island** (siang → senja ±3,5 mnt: warna matahari/ambien/kabut/langit + sudut matahari; `_update_time_of_day` di `RaceMode.gd`, dipulihkan saat keluar mode; belum dites di Godot/HP)
- [x] **R7b-2 — Mesin pres factory** (8 mesin pres [4 bila EFEK RENDAH] di tepi trek: kepala naik-turun lewat Tween berulang + debu saat menghantam; `_build_factory_presses`; hanya dekor, tidak mengganggu jalan; belum dites di Godot/HP)
- [x] **R7b-3 — Aurora arctic** (3 pita cahaya aurora borealis animasi shader di langit `arctic` [1 bila EFEK RENDAH]; `_build_arctic_aurora` di `RaceMode.gd`; belum dites di Godot/HP)
- [x] **R8 — Street Runner** (S11 — `modes/racing/StreetRunMode.gd` + toggle GP/STREET RUNNER di `RacingLobby.gd` + delegasi bersih dari `RaceMode.start_mode`; belum dites di Godot/HP)
- [x] **R9 — Poles performa & tes 4 peta × 2 mode** (S12 — `StreetRunMode` pooling `_unit_box`/`_coin_cyl`/`_nitro_cyl`/`_traffic_mats` + `_exit_tree`; `KartRacer` AI lookahead adaptif + clamp `track.widths` + `slope_mult`; lolos `validate_tracks.py --strict` untuk 4 peta + cek 4 peta × 2 mode; belum dites di HP)

### Utang di luar racing (kecil, boleh disisipkan)
- [x] Joystick TDM defleksi rendah (`Unit.gd`: naikkan lantai `0.12` -> `0.21` agar `move_dir.length_squared() > 0.04` mengaktifkan animasi jalan).
- [x] Kecepatan `NeutralNpc` ×~0.71 (`NeutralNpc.gd`: default `7.0->5.0`, boss `4.6->3.3`, thief `9.4->6.7`, cargo `6.8->4.8`).

## 5. Risiko yang sudah diketahui
- Mengubah `SAMPLES` dari const → variabel memengaruhi **semua** pemakai; cari dengan `grep -rn "SAMPLES" modes/racing`.
- Overpass membuat `project_position` 2D salah-pilih segmen → wajib filter tinggi (F1/F3).
- Terowongan + kamera TPS: tabrakan visual kamera dengan atap.
- Draw call di HP: semua dekor ulang → `MultiMesh`.
- Banyak sesi edit paralel: selalu `git pull --rebase`, jangan menimpa file orang lain; perubahan `Main.gd`/`ModeRegistry.gd` dibuat sekecil mungkin.
