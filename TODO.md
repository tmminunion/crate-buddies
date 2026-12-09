# TODO — The Cup Tip (Godot 4 Android)

> **Status Terakhir:** `v1.3.85+385` → R9/S12 (Build berikutnya, `id.nufat.thecuptip`) — **2 Desember 2026**
> Lihat [`PLAN.md`](./PLAN.md) untuk arsitektur lengkap, kontrak antar-script, dan panduan melanjutkan di sesi berikutnya.

## Phase 1: MVP Single-Player vs AI (Done)
- [x] Inisialisasi proyek Godot 4.3 (`project.godot`, `export_presets.cfg`, ikon)
- [x] Arena 3D Low-Poly simetris (Tim Pemain vs Tim Lawan + Base HP + Stacking Pad 2×2)
- [x] Mekanik Drop Peti berkala, Angkat/Taruh/Lempar Peti, dan Konversi Resep Stacking Pad
- [x] Karakter 3D + Senjata (Pistol, Bazooka dengan splash damage, Heavy)
- [x] AI Finite State Machine (Collect Crate, Build, Attack) + Perintah AI Rekan
- [x] Kontrol Layar Sentuh Android (Multi-touch Virtual Joystick + Tombol Aksi)
- [x] GitHub Actions CI/CD (`--headless` Android APK Build + GitHub Release + Telegram Notif)

## Phase 2: Polish, Audio & Maps (Done)
- [x] Kendaraan Mini Tank (Resep 4 peti) + eject buddy saat tank hancur
- [x] Efek suara SFX retro prosedural (`Sfx.gd`), efek ledakan, shockwave, screen shake & damage popup
- [x] Variasi 3 peta (Island, Canyon, Factory) & tingkat kesulitan AI (Easy, Normal, Hard)

## Phase 3: Tactical HUD, BGM & Branding (Done)
- [x] Retro BGM loop prosedural + tombol toggle BGM ON/OFF
- [x] Tactical Minimap Radar real-time (unit, tank, markas, peti biasa & Golden Crate)
- [x] Auto-Aim Assist untuk tombol tembak layar sentuh Android
- [x] Golden Crate (jatuh di tengah arena, heal +30 HP & bernilai 2x peti di Stacking Pad)
- [x] Rebranding penuh ke **The Cup Tip** (`id.nufat.thecuptip`), ikon adaptif Android, dan boot splash screen bersih
- [x] Layar Launcher dengan logo + bar loading & layar transisi sebelum pertandingan (`scripts/LauncherScreen.gd`)

## Phase 4: Visual 3D, Cinematic & Lobby UI (Done)
- [x] Model 3D `.glb` (`bazooka.glb`, `mini_tank.glb`, `crate.glb`, `crate_gold.glb`) via `tools/generate_blender_assets.py` & workflow `generate-models.yml`
- [x] Karakter kustom **Cup Tip Buddy** (`assets/models/buddy.glb`) via generator Python murni `tools/make_buddy_glb.py` (kepala silinder tembaga berkubah + cincin warna tim full 360° di badan + sendi `Head`, `ArmL`, `ArmR`, `LegL`, `LegR`)
- [x] Sistem palet warna tim terpusat (`scripts/TeamColors.gd`) dengan warna biru memakai **Biru (Navy Blue)**
- [x] Kontrol tombol aksi bulat berikon vektor (tanpa teks) dengan multi-touch asli + ukuran ~22% lebih besar & deteksi tombol terdekat (`scripts/TouchControls.gd`)
- [x] Pencahayaan **Cinematic Diorama** (2-point lighting lembut, soft shadows, kabut atmosfer, palet mata-nyaman) + shader fokus lensa *tilt-shift* (`shaders/cinematic_lens.gdshader`)
- [x] Menu Beranda & Lobi ala CODM bergaya **Vector Cartoon Game** dengan potret PNG anti-aliased hasil render 3D `buddy.glb` + podium neon (`assets/portraits/buddy_0..3.png`) pada Beranda & 4 slot 2v2 (`scripts/LobbyMenu.gd`)
- [x] Radar minimap **lingkaran futuristik** mengikuti pergerakan player (player-centered), lengkap dengan arah mata angin **N/S/W/E**, grid dinamis, *sonar sweep*, dan kerucut arah pandang (`scripts/TouchControls.gd`, `scripts/Main.gd`)
- [x] HUD Clean: **4 Status Tim (2×2)** berkumpul di kiri atas, **Timer** di tengah atas, **Senjata + Ikon Gerigi Pengaturan** (dropdown kaca SFX/BGM/Lobi) di kanan atas, + tombol bulat **Komando AI** di kanan bawah dekat kontrol (`scripts/TouchControls.gd`)
- [x] **Terrain Smooth Shading**: normal & warna per-vertex halus, blending jalan *smoothstep*, mesh terindeks, dan tekstur detail organik tanpa garis grid/segitiga (`scripts/Terrain.gd`, `scripts/Main.gd`)
- [x] **Clean Balanced Cinematic Lens**: penajaman halus (*clarity sharpen*), kontras & saturasi natural (bebas *over-saturation* & *black crush*), bayangan terbaca (`shadow_opacity = 0.56`), & vignette tipis (`shaders/cinematic_lens.gdshader`, `scripts/Main.gd`)

## Phase 6: Sistem Peta Dinamis — satu file per peta (Kode selesai, BELUM diuji di Godot/HP)
> Tujuan: tiap peta = satu file `maps/<id>.json` yang berisi semua atribut (bentuk medan, ukuran arena, posisi markas, air, palet, cahaya/langit, prop, info menu). Menambah peta cukup menambah file, tanpa mengubah kode. Dikerjakan berurutan; centang tiap langkah setelah selesai.
- [x] 6.1 Skema JSON peta + loader `scripts/MapLoader.gd` (daftar peta otomatis, nilai default, validasi, fallback ke `island`)
- [x] 6.2 Ekstrak 3 peta lama ke `maps/island.json`, `maps/canyon.json`, `maps/factory.json` (hasil identik dengan sekarang)
- [x] 6.3 `Terrain.gd` membaca definisi peta: ukuran arena, posisi 4 markas, level air, radius area datar markas & tengah, pasangan jalan — tidak lagi konstanta global
- [x] 6.4 `Main.gd` membaca lingkungan (langit/cahaya/kabut) dan prop dari definisi; hapus blok `if map_key == ...`; posisi markas lewat helper dari definisi
- [x] 6.5 Menu (`LobbyMenu.gd`, `TouchControls.gd`) mengambil daftar peta, nama, deskripsi, warna dari `MapLoader`
- [x] 6.6 `export_presets.cfg`: `include_filter="maps/*.json"` + `tools/validate_maps.py` (cek skema semua peta) + dokumentasi `PLAN.md`
- [x] 6.7 Peta ke-4 `maps/arctic.json` (arena lebih kecil 128×92, markas & air berbeda) sebagai bukti: hanya tambah 1 file JSON
- [x] 6.9 Peta Deathmatch lebih alami & tidak kaku: tata letak "kincir" (rotasi 90° per tim → adil, tapi tidak simetris cermin), mesa/dataran tinggi, punggung bukit, danau berbeda tiap peta; prop berkelompok (rimbun/lapang per jenis); tebing berwarna batu; undakan teras opsional (`terrace_step/terrace_amt`) di Canyon & Factory. Diverifikasi model Python: semua markas terhubung ke tengah, tidak ada petak peti terisolasi, fitur tiap markas identik.
- [ ] 6.8 Uji build CI: pastikan 4 peta muncul di lobi, kontur/prop/cahaya sama seperti sebelumnya, `maps/*.json` ikut terekspor di APK

## Phase 5: Gameplay Depth, Multiplayer & Play Store (In Progress)
- [x] **Bendera Markas = Indikator HP + Efek Hancur Berantai**: bendera turun proporsional saat markas ditembak; saat menyentuh dasar, memicu ledakan berantai, shockwave, puing, asap, & runtuhnya benteng (`scripts/Main.gd`)
- [x] **Varian Peti & Skill (`Crate.gd`, `Unit.gd`)**: Health Crate (+95 HP), Shield Crate (+100 perisai energi 3D), Turbo Crate (speed + rapid fire), & Prank Bomb Crate (berkedip merah & meledak 1.85 dtk — bisa dilempar ke musuh!)
- [x] **Sistem Rakit Berwaktu (Stacking Pad) & Senjata 3D Jelas**: 1 Peti = Pistol (5 dtk), 2 Peti = Bazooka (10 dtk), 3 Peti = Heavy Cannon + Pasukan (15 dtk), 4 Peti = Mini Tank (20 dtk) dengan *progress bar 3D*, cincin hologram, dan objek 3D nyata muncul di Pad + model senjata di tangan diperbesar agar terlihat jelas (`scripts/StackingPad.gd`, `scripts/Unit.gd`)
- [x] **Sistem Diplomasi AI (Dendam, Random Rival & Anti-Keroyokan 1v3)**: matriks dendam 4×4 antar-tim, rotasi target acak agar sesama AI saling serang markas, peluruhan dendam berkala, dan *anti-dogpile guard* (`scripts/Main.gd`, `scripts/Unit.gd`, `scripts/Projectile.gd`)
- [x] **Mode Bebas Waktu (Last Base Standing) + Mode Spectator**: timer dihapus, pertandingan berlangsung sampai tersisa 1 markas; bila markas player hancur muncul pilihan **Tonton Game (Spectator)** dengan bar ganti kamera `◀/▶`, **Main Lagi**, atau **Kembali ke Lobi** (`scripts/Main.gd`, `scripts/TouchControls.gd`)
- [x] **Basecamp Tetap per Warna (Utara/Timur/Selatan/Barat)**: Biru selalu di **Utara (N)**, Merah di **Timur (E)**, Kuning di **Selatan (S)**, Hijau di **Barat (W)** di semua peta; lokasi spawn & markas player otomatis mengikuti warna tim yang dipilih (`maps/*.json`, `scripts/Main.gd`, `scripts/TouchControls.gd`)
- [x] **Balancing HP Player & Unit**: HP dasar dinaikkan ke 200 HP (Heavy 260, Tank 380) agar pertempuran lebih seru & pemain sempat memakai Health/Shield Crate
- [x] **Menu Battle Royale (persiapan)**: kartu mode terbuka di Beranda + lobi BR di `scripts/LobbyMenu.gd` — pratinjau peta & fase zona digambar langsung dari `maps/*.json` (ukuran arena, danau, 4 markas, cincin zona + badai animasi), pilih peta, aturan main (zona Lambat/Normal/Cepat, jumlah peti, eliminasi/respawn, level AI). Pilihan dikirim ke `Main.match_mode` & `Main.match_options` (`{zone, loot, respawn}`) lewat sinyal `match_options_changed`; tombol Mulai saat ini menjalankan pertandingan uji coba biasa
- [x] **Gameplay Battle Royale**: zona menyempit (fase = 5/4/3 sesuai `zone`) + damage di luar zona + HUD timer zona, jumlah peti awal/drop sesuai `loot`, eliminasi tanpa respawn bila `respawn == off`, pemenang = tim terakhir (`scripts/Main.gd`, baca `match_options`)
- [ ] Uji coba & tuning rasa main (balancing HP/damage, kekuatan blur tilt-shift, respons AI rekan)
- [ ] Mode Multiplayer LAN (Wi-Fi lokal Host/Join memanfaatkan flag `is_ai` pada 4 slot lobi di `LobbyMenu.gd`)
- [ ] Mode permainan tambahan yang saat ini masih terkunci di Beranda (Battle Royale / Ranked / Turnamen)
- [ ] Tambah ekspor `.aab` signed di `.github/workflows/build-apk.yml` untuk publikasi ke Google Play Store

## Phase 7: Interaksi Lingkungan, Sistem Cover & NPC Arena (Done)
- [x] **Mekanik Air & Tenggelam (`Unit.gd`, `Terrain.gd`)**:
  - Izinkan player/unit masuk ke danau/air (ganti blokade keras air menjadi zona air dangkal/dalam).
  - Saat berada di air: gerak melambat, badan turun (efek tenggelam + percikan/riple air), dan **mengurangi HP (serta penalti XP saat sistem progresi aktif)** secara berkala sampai tenggelam jika tidak segera naik ke daratan.
- [x] **Sistem Cover — Benda Tidak Tembus Tembakan (`Projectile.gd`, `Main.gd`, `Terrain.gd`)**:
  - Proyektil (pistol, bazooka, tank shell) mengecek tumbukan (*raycast* / *collision*) terhadap **pohon, batu, kontainer, blok penutup markas, dan kontur bukit**.
  - Peluru berhenti & meledak/memercik saat mengenai rintangan sehingga pemain & AI bisa benar-benar **berlindung (ngumpet)** di balik batu atau pohon.
  - Tambah *line-of-sight check* pada auto-aim & AI agar tidak menembak membabi-buta ke tembok/batu.
- [x] **NPC Netral Arena (Objektif Rebutan 4 Tim)**:
  - **Drone / Truk Kurir Peti (Cargo Bot)**: melintas di jalan utama membawa peti langka (*Health, Shield, Turbo*); bila ditembak jatuh, muatan tumpah jadi rebutan.
  - **Boss Penjaga Bukit Tengah (Mega Welder / Golem)**: muncul berkala menjaga *Golden Crate*; tim yang memberi *last hit* mendapat bonus 2 Golden Crate + Shield.
  - **Scrap Thief (Bot Pencuri Peti)**: bot kecil lincah yang mencuri peti nganggur / di Pad; bila dilumpuhkan menjatuhkan peti curian + Health Crate.
- [x] **NPC Spesialis Tim (Variasi Peran Pasukan)**:
  - **Medic Buddy**: mengikuti rekan satu tim & memulihkan HP kawan di sekitar secara berkala.
  - **Engineer Buddy**: memperbaiki HP markas sendiri sehingga bendera markas yang sudah turun bisa naik lagi perlahan.
  - **Auto-Turret Markas**: meriam otomatis statis di depan markas (hasil rakitan Pad) untuk menahan serbuan mendadak.

- [x] **Supply Drop (peti senjata dari langit)**: tiap 32–42 dtk (pertama ~12 dtk setelah mulai) 4 peti senjata turun dengan parasut + sinar oranye ke langit, satu per kuadran di antara dua markas, isi sama untuk semua tim (drop pertama Bazooka; lalu Pistol 30%, Bazooka 50%, Heavy Cannon 20%). Ikon radar oranye berdenyut, AI yang tanpa senjata memprioritaskannya. Senjata diganti bila lebih baik/peluru habis, kalau tidak +8 amunisi (`Crate.gd`, `Unit.gd`, `Main.gd`, `TouchControls.gd`)
- [x] **Balancing Tank**: armor 30% (damage diterima x0,7) dan peluru 12 -> 20 (sebelumnya ~8,6 dtk tembak lalu kembali jadi prajurit)
- [ ] Uji rasa main Supply Drop (interval, isi peti, posisi jatuh) dan armor tank di HP

## Phase 8: Survival Wave Lebih Hidup (Kode selesai, BELUM diuji di Godot/HP)
- [x] `modes/survival/ArenaEvents.gd`: lingkaran arena dinamis (luas / menyempit / inti / berdenyut per wave)
- [x] Lingkaran bahaya (meledak, bisa dipakai menjebak musuh), lingkaran heal, lingkaran rapid-fire
- [x] Portal musuh berputar & berkilat, inti piala berdenyut + cincin orbit + lampu, partikel cahaya
- [x] Efek ledakan/serpihan/bekas hangus, angka damage melayang, camera shake, combo kill
- [x] Modifikator wave: Geruduk Stalker / Brute Berlapis Baja / Pasukan Phantom; musuh tidak bertumpuk
- [ ] Uji di Godot/HP: performa partikel & efek, keseimbangan damage lingkaran

## Phase 9: Car Racing Lebih Hidup (Kode selesai, BELUM diuji di Godot/HP)
- [x] Mobil baru (`KartRacer.gd`): bodi mengkilap, kap miring + scoop, kaca depan, roll hoop, spoiler + endplate, lampu depan/belakang menyala, knalpot krom, fender, underglow, nomor start, panji berkibar, ban lebar + velg neon
- [x] Partikel mobil: asap drift / debu offroad, percikan drift (warna sesuai tier), jejak turbo
- [x] `TrackScenery.gd`: tribun + penonton melompat, bendera berkibar, lampu jalan, papan sponsor THE CUP TIP, pagar tikungan, bukit jauh, awan, blimp, dekor per tema (palem / kaktus & batu / kontainer & cerobong berasap / pinus & kristal es), partikel atmosfer
- [ ] Uji di Godot/HP: jumlah draw call & FPS (6 mobil), tampilan tiap tema

## Phase 10: Battle Royale Mode Mandiri (`modes/br/BrMode.gd`) — Kode selesai, BELUM diuji penuh di HP
- [x] Medan BR tidak datar: perbaiki skala peta (parameter kedalaman danau hilang → `Terrain.gd` error → semua tinggi 0), `MapLoader.scale_for_br`, bukit tambahan, vegetasi (pohon/pinus/semak/batu) mengikuti kontur
- [x] Gerakan karakter lebih lambat & halus (`Unit.gd`: kecepatan 5.8, akselerasi/pengereman, joystick analog; `Main.gd`: kamera lembut)
- [x] Terjun ala CODM: naik pesawat melintasi pulau, tombol **LOMPAT**, jatuh bebas lalu parasut (kendali joystick), AI lompat di waktu/titik berbeda dan mendarat tersebar, rekan skuad ikut terjun, zona badai ditahan selama pesawat terbang
- [x] Loadout senjata jatuh dari langit: peti berparasut + sinar oranye dari ketinggian ±90 m, AI sebagian mendarat dekat peti
- [x] **2 slot senjata** (aktif + cadangan) + HUD slot + peluru per senjata
- [x] **HUD HP skuad** (4 anggota) di layar BR
- [x] **Peta BR diperluas** (1000x1000) dengan batas gambar/terrain aman untuk mobile
- [x] **Zona menyempit bertahap**: tiap fase tahan (tunggu) lalu menyempit perlahan, **pusat lingkaran baru berubah tiap fase** dan selalu di dalam lingkaran lama (`_plan_zones`)
- [ ] Uji di HP: rasa terbang/terjun (`PLANE_ALT`, kecepatan jatuh 17 & parasut 5,8 m/s), FPS di peta 1000x1000
- [x] Sesuaikan durasi zona bila ingin 1 menit tahan + 1 menit menyempit per fase (sekarang normal = 60 dtk tunggu + 60 dtk menyempit; slow 90/90, fast 40/30)
- [ ] Model 3D pesawat & parasut dari Blender (saat ini bentuk dasar sederhana)
- [ ] Opsional: per-arena mood pencahayaan (golden hour / sunset / malam)

## Phase 11: Car Racing Futuristik, Panjang & Variatif (KODE SELESAI, siap uji HP)
Detail desain, kriteria & alur kerja: **`modes/racing/RACING_PLAN.md`** (bagian 4 = antrean resmi). Aturan: kerjakan **berurutan**, satu langkah = satu commit = satu push, lalu centang di sini & di plan. AI baru: mulai dari item `[ ]` paling atas.
- [x] Pemilih trek di lobi Racing + variasi trek `hill_loop` (jembatan+terowongan+bukit) bisa dimainkan di 4 peta (belum dites di HP)
- [x] S0 TrackScenery sadar 3D (y & lebar jalan per sampel, lewati jembatan/terowongan) — belum dites di HP
- [x] S1 `tools/validate_tracks.py` (cek titik rapat, radius tikungan, kemiringan, perpotongan/overpass, seksi, panjang 1,8–3 km)
- [x] F1 Fondasi trek 3D (JSON v2, SAMPLES adaptif) — dites Godot cloud
- [x] F3 Jembatan + overpass — dites Godot cloud
- [x] F4 Terowongan + pencahayaan + kamera — dites Godot cloud
- [x] Polesan: scenery, kart baru + efek, HUD speedometer + tombol kaca 3D tanpa teks, toast perintah AI (belum dites di HP)
- [x] S2 Redesain trek `island` (2,6 km, hairpin + chicane S, jembatan + terowongan, naik-turun 0..8 m; lolos validate_tracks; belum dites di Godot/HP)
- [x] S3 Redesain `canyon` (2,5 km, tanjakan 0..12 m, jembatan, terowongan, hairpin, chicane; lolos validator; belum dites di Godot/HP)
- [x] S4 Redesain `factory` (2,35 km, 2 terowongan + jembatan, hairpin, chicane; lolos validator; belum dites di Godot/HP)
- [x] S5 Redesain `arctic` (2,6 km, bukit 0..10 m, jembatan es panjang, terowongan; lolos validator; thumbnail lobi belum dicek; belum dites di Godot/HP)
- [x] S6 Neon: strip tepi + garis tengah bergelombang (shader), gerbang holografik ±tiap 420 m, lewati jembatan/terowongan (`RaceTrack._build_neon`; lolos parser, belum dites di Godot/HP)
- [x] S7 Ramp lompatan nyata (4 ramp otomatis di bagian lurus-datar; kart terlontar via hop_vy; AI ikut). Strip boost magnet belum (boost pad lama tetap) — lolos parser, belum dites di Godot/HP
- [x] S8 Dinamis per map (waktu island, badai debu canyon, mesin pres factory, aurora arctic) + opsi efek Tinggi/Rendah (lolos parser; belum dites di HP)
- [x] S9 Senjata baru + VFX: oli licin, EMP, ranjau magnet, sumur gravitasi, laser, time slow, roulette item, peringatan dikunci misil, jejak asap & ledakan + `roll_item` berdasar posisi (lolos parser; belum dites di HP)
- [x] S10 Mobil variatif: 9 kelas mobil + aksesori 3D (`RacingCatalog.gd`, `KartRacer.gd`, `RacingLobby.gd`) dengan sistem unlock offline-first VP/BP/Gift/DLC; AI kelas acak (lolos parser; belum dites di HP)
- [x] S11 Mode Street Runner (F6 — `modes/racing/StreetRunMode.gd`: 3 jalur, chunk 60 m streaming + auto-free, lalu lintas, koin/nitro, near-miss combo, rekor `user://street_run.json`, toggle GP/STREET RUNNER di `RacingLobby.gd`)
- [x] S12 Poles & performa & dokumentasi (F9 — pooling mesh/material `StreetRunMode`, AI lookahead/lane-clamp/slope 3D di `KartRacer`, lolos `validate_tracks.py --strict` 4 peta × 2 mode, sinkron `RACING_PLAN.md`/`TODO.md`/`PLAN.md`; belum dites di HP)
- [x] (kecil) Joystick TDM defleksi rendah (`Unit.gd` lantai `0.12->0.21`) & kecepatan `NeutralNpc` ×~0.71 (`NeutralNpc.gd`)
- [x] **Cup Ball Independent Catalog & DLC (`modes/cupball/BallCatalog.gd`, `CupBallLobby.gd`, `CupBallMode.gd`, `DlcManager.gd`)**: isolasi stadion Cup Ball dari TDM `MapLoader`, dukungan DLC `kind: "stadium"` (`user://dlc/stadiums/*.json` + tekstur lapangan prosedural), 6 skin bola 3D (`ball_classic/gold/cyber/magma/frost/galaxy`), & 5 selebrasi gol (`celeb_classic/weldstorm/cyberneon/royal/lightning`) dengan sistem kunci Free / Shop VP / Battle Pass / Gift Misi (Offline-First).
- [x] **Unifikasi Level, Rank & Mata Uang VP/RP (`PlayerProfile.gd`, `RankingClient.gd`, `LobbyMenu.gd`, `ProfilePage.gd`, `LobbyKit.gd`)**: Single Source of Truth Level (`get_player_level()`) & Rank (`tier`) dari `RankingClient` (hapus dummy `LV.12`); pil header Lobi, Profil & Sub-Lobi HUD kini menampilkan **VP** (terhubung ke Shop/Racing/CupBall/DLC + hadiah Sponsor Ad) dan **RP** (terhubung ke Ranking), menggantikan Koin/Permata pajangan; panel Login Google ditambahkan langsung di `ProfilePage.gd`.
- [x] **Mabar TDM Auto-AI Handover & Live Room Count (`MabarSync.gd`, `MabarNet.gd`, `TdmLobby.gd`)**: unit Guest yang tiba-tiba keluar atau sinyal putus >8 dtk otomatis diambil alih AI (tidak diam membeku) + banner peringatan & pil HUD Host (`🟢 HOST · 2P` → `🟡 HOST · 1P (AI)`); daftar room terbuka di Lobi Mabar kini auto-refresh saat roster berubah + tiap 4 dtk sehingga angka pemain selalu akurat (tidak nyangkut di `1/4`).

## Phase 12: Poles Estetika Submenu (lobi mode) — satu gaya dengan lobi utama (SEDANG BERJALAN)
Acuan: lobi utama `scripts/LobbyMenu.gd` (skor estetika ±9/10) vs submenu TDM (±7/10). Perbaikan dilakukan di komponen bersama
(`scripts/LobbyKit.gd`, `scripts/SubLobbyWidgets.gd`, `scripts/UiTheme.gd`) agar ke-15 lobi mode ikut membaik. Satu butir = satu commit.
Semua belum dites di Godot/HP (Godot tidak ada di Termux; verifikasi lewat `tools/check_gd.py` + build CI + tangkapan layar).
- [ ] 1. Tombol BACK & MABAR: samakan dengan pelat neon START/warna tim (pelat berpinggul, ikon, tinggi seragam); hapus pil "4v4v4v4" yang dobel dengan judul
- [ ] 2. Teks pada pelat warna tim ("BIRU", MERAH, KUNING, HIJAU): pusatkan secara vertikal/horizontal, beri outline, jangan bertabrakan dengan garis bawah
- [ ] 3. Baris "★ KAMU / BOT AI": jadikan label nama di bawah tiap karakter (sejajar), kontras lebih tinggi, mahkota untuk pemain
- [ ] 4. Judul panel ("SQUAD KAMU · 4 PEMAIN", "PILIH ARENA PERTEMPURAN"): font tebal miring seperti lobi utama, kontras lebih tinggi
- [ ] 5. Warna aksen per mode: bingkai, START, dan panah mengikuti warna aksen mode (TDM = cyan lobi utama)
- [ ] 6. Panah carousel: samakan dengan panah lobi utama (bulat gelap bercahaya)
- [ ] 7. Karakter skuad ikut warna tim yang dipilih (bukan selalu biru)
- [ ] (opsional) HUD profil mini/koin di header submenu agar tidak terasa lepas dari lobi utama

## Phase 13: Perbaikan & Sinkronisasi TDM Mabar & Ranking Cloud (Done)
- [x] **Klien Ranking Lokal + Antrean Offline + Sinkronisasi Vercel/Turso (`scripts/RankingClient.gd`, `project.godot`)**
- [x] **Panel UI Leaderboard, Misi Harian & Rivalitas di Lobi (`scripts/RankingPanel.gd`, `scripts/LobbyMenu.gd`)**
- [x] **Sinkronisasi Slot & Warna Tim Peer (`MabarSync.gd`, `TdmLobby.gd`)**:
  - Pemetaan slot & warna tim antar-peer (`pc` / `ec` / `slot`) konsisten saat bergabung di lobi maupun saat masuk tengah pertandingan (*mid-match*), tanpa bentrok indeks `peer_id - 1`.
- [x] **Identitas Unit pada Aksi Peer (`MabarSync.gd`, `Main.gd`)**:
  - Sertakan `nid` unit pengirim pada paket aksi (`crate` / `build` / ganti unit) agar aksi dari peer manusia lain diterapkan ke unit yang tepat.
- [x] **Sinkronisasi Dunia Lengkap Host → Guest (`MabarSync.gd`, `Main.gd`)**:
  - Sertakan status *Stacking Pad* (jumlah/jenis peti, progres rakitan, `ready_item`) dan kondisi markas/bendera hancur agar tampilan Guest/Spectator selaras dengan Host.
- [x] **Opsi Peran Co-op vs Musuh di Mabar TDM (`TdmLobby.gd`, `MabarNet.gd`, `MabarSync.gd`, `Main.gd`)**: pilih masuk satu tim (`CO-OP`) atau beda tim/rival (`MUSUH`) saat buat/gabung room Mabar
- [x] **Alur Mulai & Tombol Mabar Tanpa Race Condition (`TdmLobby.gd`, `LobbyMenu.gd`, `Main.gd`)**:
  - Pastikan transisi mulai pertandingan di Host, Guest, dan Spectator berjalan bersih serta modal Mabar tertutup otomatis saat masuk arena.

## Phase 14: Ranking Lanjutan — Victory Point (VP), Gift & Hadiah Musim (RENCANA, belum dikerjakan)
Dasar yang sudah ada: Vercel + Turso (`server/ranking-vercel`, tabel players/season_ranks/player_rivals/player_daily_missions/match_history), `RankingClient.gd`, `RankingPanel.gd`, `PlayerWallet.gd` (koin & permata lokal).
Aturan umum: server yang menentukan angka (klien hanya melapor), semua klaim idempoten (`match_id` / `gift_id`), batas harian anti-farming, tiap fitur = satu commit + push, tandai "belum dites di Godot/HP".

**Konsep**
- **Victory Point (VP)** = mata uang prestasi *musiman*, terpisah dari RP (rank points naik-turun) dan koin. Didapat dari menang, MVP, streak, misi. Dipakai di *Victory Shop* dan menentukan hadiah akhir musim. Reset/dikonversi tiap musim.
- **Gift** = (a) *hadiah sistem*: login harian, peti kemenangan, naik tier, akhir musim; (b) *gift antar pemain*: kirim "Cup Gift" kecil ke rival/teman setelah match sebagai sportivitas.

**Urutan pengerjaan (satu per satu)**
- [x] **V1 — Rumus & skema VP.** (selesai, diuji lewat curl di server produksi) VP menang = dasar per mode (TDM 20, BR 30, Racing 15 …) + 5/kill (maks 25) + 10/markas + bonus MVP 10 + streak (3 menang: +10, 5: +25). Kalah = 3 VP (agar tetap terasa). Batas 300 VP/hari. Tabel baru: `player_vp(season_id, player_id, vp, vp_spent)` + kolom `vp_delta` di `match_history`.
- [x] **V2 — API.** (selesai: `/api/match` memberi vp_delta/vp_total/streak, `/api/profile` baru, match_id ganda tidak dihitung ulang) `/api/match` mengembalikan `vp_delta`, `vp_total`, `streak`; `GET /api/profile?player_id=` ringkas (RP, tier, VP, streak, peringkat).
- [x] **V3 — Tampilan selebrasi.** (kode selesai, belum dites di Godot/HP: baris +XP·RP·VP·streak·naik tier di layar hasil, angka resmi server menggantikan perkiraan; pil VP di profil HUD) Layar menang/kalah menampilkan +RP, +VP, +XP, progres misi, naik tier (animasi). Pil VP di profil HUD & `RankingPanel`.
- [x] **V4 — Victory Shop.** (kode selesai, endpoint `/api/shop` teruji live; sisi Godot belum dites di HP) Bengkel Kustomisasi Buddy & Victory Shop 16 item murni kosmetik di 4 slot (`finish`: Copper/Chrome/24K Gold/Plasma Cyber; `hat`: Topeng Las Neon/Helm Proyek Safety/Mahkota Season; `trail`: Percikan Api Las/Cincin Hologram/Jejak Solar Emas; `celeb`: Badai Las/Cyber Matrix/Royal Golden Finale). Tabel Turso `shop_items`, `player_inventory`, `player_loadout` + API `/api/shop` (`GET` & `POST buy/equip` atomik memotong `vp_spent`) + klien `BuddyCosmetics.gd`, `WorkshopPage.gd`, tombol `🛠️ SHOP` di `LobbyMenu.gd`, & penerapan 3D langsung di `Unit.gd` serta `VictoryShowcase.gd`.
- [ ] **V5 — Hadiah akhir musim.** Cron/endpoint penutupan musim: hadiah menurut tier akhir + posisi 1–100 (koin, permata, lencana musim); musim baru: RP di-"soft reset" (mis. RP = 100 + 0,25 × RP lama), VP sisa dikonversi ke koin.
- [ ] **G1 — Login harian 7 hari.** Streak login; hari ke-7 peti besar. Tabel `login_streak`; klaim idempoten per `day_key` WIB.
- [ ] **G2 — Peti kemenangan.** Setiap 3 menang = 1 peti (isi acak: koin/permata/VP/item kosmetik); tampil di lobi, dibuka dengan animasi.
- [ ] **G3 — Hadiah naik tier.** Sekali per tier (Silver … Master): koin + lencana; riwayat di `RankingPanel`.
- [ ] **G4 — Gift antar pemain.** Setelah match, tombol "Kirim Gift" ke rival/rekan online (isi kecil: 50 koin atau emote). Batas 3 gift/hari, tidak bisa ke diri sendiri/akun baru <1 hari. Tabel `gifts(gift_id, from_id, to_id, kind, amount, created_at, claimed)`; asal koin dari sistem (bukan memindah saldo) agar tidak bisa diperjualbelikan.
- [ ] **G5 — Kotak masuk (inbox).** Daftar gift & hadiah belum diklaim, tombol "Klaim semua", notifikasi titik merah di menu utama.
- [ ] **K1 — Anti-curang.** Aktifkan `RANKING_SIGNING_SECRET` (HMAC) + validasi durasi match minimal, batas kill/menit, `match_id` unik; log pola mencurigakan.
- [ ] **K2 — Papan peringkat lebih kaya.** Filter per mode, "teman/rival", hari ini/musim/seumur hidup, posisi sendiri selalu terlihat.
- [ ] **K3 — Sinkron dompet.** Pindahkan saldo koin/permata penting ke server (atau cermin) agar tidak hilang saat ganti HP; migrasi dari `PlayerWallet.gd` lokal.
- [ ] **K4 — Tes & polesan.** Uji dua HP (menang/kalah/offline lalu sinkron), antrean offline `RankingClient`, hapus data uji (`zz_smoketest`, `test`) dari Turso.

**Ide tambahan (opsional, nilai belakangan)**
- Misi mingguan + misi khusus mode; "Rival of the Week" (hadiah bila mengalahkan rival terkuat).
- Lencana pencapaian (100 kill, 10 menang beruntun, juara musim) tampil di profil.
- Peringkat klan/skuad (jumlah VP gabungan) — butuh sistem tim persisten, jadi terakhir.

## Phase 15: Statistik Pertandingan Akurat untuk Ranking/VP di Semua Mode (RENCANA — detail di `modes/RANKING_STATS_PLAN.md`)
Masalah: `_record_ranking_match` mengirim kills/markas/boss = 0 dan 5 mode (BR, Survival, Racing, Cup Ball, Bomb) belum tercatat ke ranking; atribusi kill hanya per tim; kesulitan AI tidak dilaporkan.
- [x] M1 — `MatchStats` + wiring dasar (kode selesai, belum dites di Godot/HP: `Main.stats`, markas/boss/deaths/team_kills nyata, kirim difficulty+duration_s; `kills` pribadi menunggu M2)
- [x] M2 — Atribusi penyerang (kode selesai, belum dites di Godot/HP: `Unit.take_damage(..., attacker)`, `Projectile.shooter_id`, kill/assist/damage pemain lokal, jendela 6 dtk; turret/NPC/hazard tidak mengkredit)
- [x] M3 — TDM penuh (kode selesai, belum dites di Godot/HP: skor MVP per unit tim, `mvp` dikirim ke server + +10 VP, lencana ⭐ MVP di layar hasil)
- [x] M4 — 9 mode berbasis `_finish_match` (kode selesai, belum dites di Godot/HP: `stats.mode_result(objektif, extra)` di Flags, Fortress, Kill, KOTH, Zombie, Payload, Boss Raid, Sumo, Tank; boss_kills di Boss Raid)
- [x] M5 — BR, Survival, Racing, Cup Ball terhubung ke ranking lewat `MatchStats.report` / `Main.report_mode_finish`; Bomb sudah lewat `_finish_match` (+ markas/defuse tercatat) (kode selesai, belum dites di Godot/HP)
- [x] M6 — Server: validasi, bobot per mode, pengali kesulitan, VP berbasis posisi, kolom baru
- [x] M7 — Mabar: statistik per peer dari Host, pencatatan sekali per klien
- [x] M8 — UI rincian hasil + riwayat di RankingPanel
- [x] M9 — Uji 15 mode × skenario + 2 HP; bersihkan data uji Turso
- [x] M9.1 — Audit & perbaikan sinkronisasi Game ↔ Server (`Main.gd`, `MabarSync.gd`, `MabarNet.gd`, `MatchStats.gd`, `RankingClient.gd`, `server/mabar-worker/src/index.js`, `server/ranking-vercel/api/match.js`): pindahkan blok Host M7 ke `_record_ranking_match`, `match_id` unik per pemain (`<token>:<player_id>`), atribusi `attacker_team` & kill/death Host, sinkronisasi `role`/`uid` & reset `inMatch` di Mabar Worker, kirim `placement` (BR/Racing/Survival) & selaraskan 16 mode + single `diffMult` di server ranking.
- [x] M9.2 — Perbaikan UI Halaman Rank (`SeasonProgressPage.gd`), Battle Pass & Misi Harian (`MissionsPage.gd`), dan `RankingPanel.gd` (kode selesai, belum dites di HP): layout 2-kolom esports dengan Hero Card + `BuddyPortrait` + statistik 2×2 + tangga 7 rank interaktif + 3 kartu divisi C/B/A berdampingan; Battle Pass track dinamis 8 kartu tier per blok level + hitung mundur reset harian WIB + kartu misi harian berikon & tombol `KLAIM SEMUA`; header `RankingPanel` dipadatkan & tab aktif disorot tegas.
- [x] M9.3 — Emblem Rank Kustom 1★–7★ & Upgrade Futuristik Cyberpunk 100% Satu DNA Main Menu (`tools/gen_rank_emblems.py`, `assets/ranks/rank_0..6.png`, `scripts/CyberPageKit.gd`, `LobbyMenu.gd`, `SeasonProgressPage.gd`, `MissionsPage.gd`, `RankingPanel.gd`, `WorkshopPage.gd`, `export_presets.cfg`): 7 emblem PNG transparan HD 4x supersampled (1★ Rookie hingga 7★ Legendary bermahkota & sayap mecha 5-bilah), latar stadion `submenu_bg.jpg` untuk semua halaman overlay, header pita heksagon `ModeBanner` + font miring `LobbyKit.slant`, panel kaca neon bersiku HUD (`CyberGlassPanel`), `RankEmblemWidget` cincin radar berputar, dan ikon emblem pada setiap baris Leaderboard.
- [x] M9.4 — Onboarding Profil Acak Hibrida (`@faker-js/faker` + 50 Avatar/6 Bingkai) & 7 Emblem Rank Bersih Transparan (`tools/extract_rank_emblems.py`, `assets/ranks/rank_0..6.png`, `server/ranking-vercel/api/bootstrap.js`, `scripts/PlayerProfile.gd`, `scripts/RankingClient.gd`, `scripts/LobbyMenu.gd`, `scripts/ProfilePage.gd`): ekstrak 7 emblem baru tanpa nameplate/halo/lubang bintang (flood-fill interior solid + unpremultiplied glow), inisialisasi 0 ms nama/avatar/bingkai acak saat install pertama, sinkronisasi background unik ke `POST /api/bootstrap` Turso (`<=14` karakter), serta tombol `🎲 ACAK` di Halaman Profil (sisi server teruji live, sisi Godot menunggu uji APK di HP).
- [x] M9.5 — Redesain Tombol Panah Carousel Lobi Utama (`scripts/LobbyMenu.gd` — `CyberArrowBtn`): sayap frosted cyber-glass translusen dengan lekukan cekung (concave wing), aksen tick HUD emas, multi-layer neon rim glow bebas terpotong, double-chevron holografik bercahaya (`«` / `»`) dengan animasi denyut & spring hover/press halus, serta redup otomatis di ujung kartu pertama/terakhir (kode selesai, menunggu uji APK di HP).
- [x] M9.6 — Redesain Menu Rank "ROAD TO LEGENDARY" (`scripts/SeasonProgressPage.gd`): header bermahkota dua warna (`ROAD TO` putih + `LEGENDARY` emas) dengan tombol `KEMBALI` emas & pil `S1-2026 / VP / SYNC`, kartu hero kiri `PANGKAT AKTIF` ber-armor sudut emas + progress bar emas + 4 tile statistik berikon vektor (`Kemenangan`, `Match`, `Winrate`, `Win Streak`), barisan seragam 7 kartu chamfered `JALUR TEMBUSAN RANK >>>` dengan glow cyan/emas, serta 3 kartu `STAGE I/II/III` di `DESKRIPSI RANK ///` lengkap dengan cincin radar, sinar emas diagonal, armor sudut emas, dan pita status heksagonal berbintang (kode selesai, menunggu uji APK di HP).
- [x] M9.7 — Redesain Halaman Battle Pass & Misi Harian (`scripts/MissionsPage.gd`): header trapezoid `BATTLE PASS & MISI` bermahkota emas 3D dengan tombol `KEMBALI` / `REFRESH` berikon vektor & pil timer kaca neon, track `SEASON BATTLE PASS` berbingkai cyan-ke-magenta + panah scroll halus `< >` + kartu hero level emas ber-armor sudut + bar XP neon + 8 kartu tier chamfered berlencana oktagon berpendar & pil status vektor (`KLAIM` emas / `AKTIF` biru / gembok `Lv.X`), serta panel `MISI HARIAN AKTIF` berbingkai HUD cyan-ke-magenta dengan tab sudut atas, baris misi berikon neon, progress bar aqua bercahaya, chip koin bintang emas 3D (`+XP/+RP`), dan tombol `KLAIM` cyber (kode selesai, menunggu uji APK di HP).
- [x] M9.8 — Penyeragaman Leaderboard (`scripts/RankingPanel.gd`) & Victory Shop (`scripts/WorkshopPage.gd`) dengan Hexagon HUD Cyber-Esports: banner trapezoid bermahkota emas dua warna (`LEADERBOARD & RIVAL`, `VICTORY SHOP`), tombol aksi cyber berikon vektor (`KEMBALI`, `SYNC`/`SINKRON`, `KLAIM`, `PASANG`, `BELI`), tab switcher heksagonal (`HexTabBtn`), bingkai HUD cyan-ke-magenta beraksen vent tech, medali peringkat heksagon (#1 emas bermahkota / #2 perak / #3 perunggu), progress bar neon di ringkasan season, showcase Buddy ber-armor sudut emas + cincin radar heksagonal berputar, pil saldo VP emas chamfered, serta kartu katalog item dengan lencana swatch heksagonal (`HexSwatchBadge`) (kode selesai, menunggu uji APK di HP).
- [x] M9.9 — Redesain Halaman Profil & Avatar Pemain (`scripts/ProfilePage.gd`) bergaya AAA Hexagon HUD Cyber-Esports: banner trapezoid dua warna (`PROFIL & AVATAR PEMAIN` · `CUSTOMIZE YOUR IDENTITY`) dengan tombol `KEMBALI` cyan & pil status Rank/Koin di kanan atas, bingkai HUD cyan-ke-magenta ber-armor sudut emas, preview avatar cincin radar neon + lencana status Rarity/Terbuka, panel ubah nama berikon vektor (`ACAK` ungu + `SIMPAN` hijau), 4 kartu statistik HUD sejajar (`KOIN`, `PERMATA`, `WAVE`, `PIALA`), 4 pelat warna tim bersayap, CTA emas `SELESAI & KEMBALI »`, serta galeri kanan dengan 5 tab kategori heksagonal, 6 chip `BINGKAI` neon, dan grid 5×2 kartu avatar berbintang lengkap dengan centang emas terpilih & overlay gembok Gift (kode selesai, menunggu uji APK di HP).
- [x] M9.10 — Redesain Lobi Cup Racing (`modes/racing/RacingLobby.gd`) bergaya AAA Cyber-Esports Hexagon HUD: banner trapezoid dua warna (`CUP RACING` · `6 RACERS · DRIFT & ITEM CIRCUIT`) dengan tombol `KEMBALI` cyan & pil `6 PEMBALAP`/`DRIFT + ITEM`, bingkai HUD ber-armor sudut emas, panggung hologram kart (`KartShowcaseStage`) ber-radar & scanline halus, 4 bar telemetri segmen miring live (`SPEED`, `ACCEL`, `DRIFT/TURN`, `ARMOR`), 4 pelat livery warna kart bersayap, chip chamfered untuk Lap/Trek/Efek/AI Level/9 Kelas Kendaraan, serta CTA emas-oranye `START CUP RACING »` (kode selesai, menunggu uji APK di HP).
- [x] M9.11 — Refactoring Anti-Kapsul Global & Popup TDM Mabar (`scripts/LobbyKit.gd`, `modes/tdm/TdmLobby.gd`, `modes/br/BrLobby.gd`, `modes/tank/TankLobby.gd`, `scripts/SubLobbyWidgets.gd`): `LobbyKit.btn()`/`plate()`/`cta()` kini langsung memakai `HexButton` heksagonal lancip futuristik (termasuk mode CTA berkilau metalik + state disabled redup), `LobbyKit.neon_box()` + `KartPortrait` + `ProfileHud` + box sub-lobi memakai `corner_detail = 1` (chamfered octagon 45° bebas sudut kapsul), dan penambahan `LobbyKit.style_input()` untuk `LineEdit` nama & kode room di popup TDM Mabar (kode selesai, menunggu uji APK di HP).
- [x] M9.12 — Overhaul Gameplay Sepak Bola Cup Ball 5v5 (`modes/cupball/CupBallMode.gd`): perbaikan bug manual change player agar selalu memilih pemain terdekat ke prediksi bola (atau terdekat ke-2 bila sudah paling dekat), auto-switch responsif ke penerima operan & pemain terdekat dengan hysteresis anti-kedip, hapus bug raycast mouse touchscreen pada `_aim_dir`, dribble magnetis halus di kaki + gocek/skill-burst smooth anti-teleport dengan jendela evasion & body lean, smart pass/shoot assist + defensive tackle lunge, serta peningkatan kecerdasan AI 5v5 (cek jalur operan bebas intersepsi, evasive dribble, AI gocek, tembakan sudut jauh menjauhi kiper, goal-side contain, spacing anti-gerombol, dan prediksi tembakan kiper) + HUD chamfered (kode selesai, menunggu uji APK di HP).
- [x] M9.13 — Papan Skor Hexagon HUD, Waktu Diperpanjang & Sistem 2 Babak Tukar Sisi/Kiper Cup Ball (`modes/cupball/CupBallMode.gd`, `modes/cupball/CupBallLobby.gd`): `HexScoreboardHud` trapezoid-heksagon cyber di atas lapangan (warna tim kiri/kanan, pod skor heksagonal, inti tengah emas `BABAK 1/2` + timer + ronde) + tombol `◀ LOBI` heksagonal, waktu diperpanjang menjadi 2 babak × 2:30 (total 5 menit), serta transisi jeda paruh waktu yang otomatis menukar sisi lapangan, posisi kiper kiri↔kanan, warna neon tiang gawang, arah serang/AI/aim-assist, dan deteksi gol secara penuh (kode selesai, menunggu uji APK di HP).
- [x] M9.14 — Refactoring Jarak Pohon & Prop Peta Anti-Dempet (`scripts/Terrain.gd`, `scripts/Main.gd`, `modes/br/BrScenery.gd`, `modes/racing/TrackScenery.gd`, `maps/island.json`, `maps/arctic.json`, `maps/canyon.json`, `maps/factory.json`): ganti pengecekan sel 3.2m menjadi Poisson-disk spatial hash Euclidean nyata (`_occ_pts` + `min_spacing`) agar pohon tidak pernah berdempetan lintas batas sel, atur `min_spacing` 6.8–7.8m + turunkan `clump` & jumlah pohon di 4 peta JSON, naikkan spasi pohon Battle Royale menjadi 8.8m (340 pohon), dan tambahkan cek jarak `min_gap = 6.8m` antar prop di sirkuit Cup Racing (kode selesai, menunggu uji APK di HP).
- [x] M9.15 — Animasi Kaki/Tangan Prosedural & Auto-Aim 3D Battle Royale (`modes/br/BrMode.gd`): binding bone GLB (`LegL`, `LegR`, `ArmL`, `ArmR`, `Head`) untuk semua unit detail (spawn awal maupun on-demand LOD), animasi jalan/lari (ayunan kaki-tangan sinkron kecepatan, bob & sway badan, pose membidik senjata + recoil hentakan saat menembak, napas idle halus), serta Auto-Aim 3D cerdas (`_find_auto_aim_target`) yang mengunci musuh maupun NPC netral (Boss/Raider/Cargo) lengkap dengan elevasi bukit-lembah, strafe lock-on smooth, dan cincin neon merah-emas `_aim_lock_ring` di kaki target (kode selesai, menunggu uji APK di HP).
- [x] M9.16 — Perbaikan Tembus Pagar Pembatas Cup Racing (`modes/racing/RaceTrack.gd`, `modes/racing/TrackScenery.gd`): rapatkan `OFFROAD_LIMIT` (`10.1 → 8.65`, selisih `+0.25m` dari `ROAD_HALF_WIDTH`) dan geser pagar pembatas ke `_hw(i) + 1.85` (sisi dalam `_hw + 1.64`) agar bodi & roda mobil (~1.3m) tertahan pas di sisi dalam pagar sirkuit, pagar jembatan, dan dinding terowongan tanpa menembus (kode selesai, menunggu uji APK di HP).
- [x] M9.17 — Startup Loading Sync & Persistent Local Disk Cache Menyeluruh (`scripts/RankingClient.gd`, `scripts/LauncherScreen.gd`, `scripts/SponsorAds.gd`, `scripts/LobbyMenu.gd`, `scripts/MissionsPage.gd`): saat game dibuka (`begin_boot`), bar loading kini menyinkronkan & menyimpan ke cache disk lokal (`user://ranking_state.json` & `user://ads_cache/`) seluruh data server: **Leaderboard + Ranking/Season/Rivals**, **Battle Pass (XP/Level & Misi Harian)**, **Victory Shop/VP/Cosmetics**, dan **Banner Sponsor Ads (`dev.bungtemin.net`)**, lengkap dengan timeout aman offline (HTTP 8 dtk, max boot 6.5 dtk) serta auto-refresh UI lobi & track Battle Pass (kode selesai, menunggu uji APK di HP).
- [x] M9.18 — Sistem DLC Hybrid Tahap 1 (`server/ranking-vercel/api/dlc.js`, `schema.sql`, `index.html`, `scripts/DlcManager.gd`, `project.godot`, `scripts/MapLoader.gd`, `scripts/UiTheme.gd`, `scripts/SubLobbyWidgets.gd`, `scripts/LauncherScreen.gd`): API manifest `/api/dlc` + tabel Turso `dlc_packages` + Admin Panel Manajemen DLC, autoload `DlcManager` dengan download `.tmp` + verifikasi SHA-256 + validasi JSON map + rename atomik + auto-mount `.pck` (`load_resource_pack`), dukungan map & thumbnail DLC di `MapLoader`/`UiTheme`/`MapCarousel`, serta integrasi progress bar startup di `LauncherScreen` (sisi server diverifikasi live, sisi Godot menunggu uji APK di HP).
- [x] M9.19 — Overhaul Mabar Online TDM Pure Host-Authoritative 1:1 & Live Ping/Connection HUD (`scripts/MabarNet.gd`, `scripts/MabarSync.gd`, `scripts/Unit.gd`, `scripts/Projectile.gd`, `scripts/Main.gd`, `scripts/TouchControls.gd`): hilangkan split-brain HP/kematian (Guest hanya kirim pose `x/y/z/r`, Host tidak lagi tertimpa HP/senjata/amunisi Guest & hapus paket `died`), kunci `take_damage`/`Projectile`/`damage_base` visual-only di Guest & Spectator, naikkan snapshot `world` ke ~16.6 Hz lengkap dengan `shield_hp`/`is_tank`/`team_alive` + sinkronisasi balik ke unit lokal Guest (`apply_authoritative_local_state` & `force_net_death`) + respawn ulang bersih saat role berubah, broadcast tembakan AI & Host (`ufire` + vektor `dx/dz`), perbaiki atribusi kill Host (`_last_attacker_id`) & guard switch unit, serta tambahkan heartbeat `ping`/`pong` RTT 2 dtk + indikator pill HUD live (`🟢 SYNC/HOST/SPEC · XXms`, `🟡`, `🔴 HOST LAG / KONEKSI TERPUTUS`) (kode terverifikasi `gdtoolkit`, menunggu uji 2 HP di APK).
- [x] M9.20 — Pro Spectator Suite: Prioritas & Label Player vs Bot, Kunci POV Host & Free-Cam Overview Arena (`scripts/MabarSync.gd`, `scripts/TouchControls.gd`, `scripts/Main.gd`): tambahkan broadcast `hn` (`host_active_nid`) di snapshot `world` + `get_host_active_unit()` & `get_unit_owner_info()`, perbaiki auto-aktivasi HUD bar Spectator saat masuk sebagai Online Spectator, urutkan target Spectator **HOST → GUEST → BOT** dengan label nama asli (`👑 HOST`, `🎮 <Nama>`, `🤖 BOT`) & filter ghost mati, tambahkan tombol `👑 POV Host` (kunci kamera mengikuti unit aktif Host otomatis termasuk saat Switch Unit) serta `🗺️ Free-Cam` dengan geser 1 jari + pinch-to-zoom 2 jari & tombol `−`/`+` (zoom hingga OVERVIEW seluruh arena) + pusat radar mengikuti Free-Cam (kode terverifikasi `gdtoolkit`, menunggu uji APK di HP).
- [x] R10 — Sistem 100 Akun AI Ranked (Faker), Server Random 3-AI Matchmaking & Progres Rank Dinamis (`server/ranking-vercel/api/_ai_accounts.js`, `leaderboard.js`, `match.js`, `tools/gen_ai_accounts.mjs`, `scripts/AiAccountsCatalog.gd`, `scripts/RankingClient.gd`, `scripts/Main.gd`, `scripts/Unit.gd`, `scripts/TouchControls.gd`, `scripts/RankingPanel.gd`): generate **100 akun AI permanen** (`ai-bot-001`..`ai-bot-100`) menggunakan `@faker-js/faker` seeded dengan gaya gamertag, avatar, & bingkai yang 100% identik dengan pemain human (`bootstrap.js`), RP awal tersebar alami (`45..596 RP`), batch-insert cepat ke Turso & sinkron identik ke katalog lokal `AiAccountsCatalog.gd` (offline-first); endpoint `GET /api/match` (tetap 12 endpoint Vercel) merandom 3 lawan AI live dari server (prefetch 0ms di `RankingClient.request_matchmaking_ai` + fallback lokal bila offline); setiap match selesai (`POST /api/match` & lokal offline) RP/XP/tier ke-3 AI peserta diperbarui PLUS simulasi match AI-vs-AI background (12 AI di server / 8 AI offline) dan auto-tick cooldown 3 menit di `GET /api/leaderboard` agar peringkat Top 100 bergerak dinamis dengan indikator `▲+N`/`▼N` di Leaderboard (terverifikasi `gdparse`, `node --check`, batas 12 fungsi Vercel, & unit test).
- [x] G2 — Fix Google Sign-In `"Login dibatalkan."` & Tombol Besar Ikonik Google (`android_plugin/src/main/java/id/nufat/thecuptip/gsignin/CupTipGoogleSignIn.java`, `scripts/GoogleAuth.gd`, `scripts/ProfilePage.gd`): jalankan `CredentialManager.getCredentialAsync()` di Android UI Thread (`activity.runOnUiThread`) dengan `CancellationSignal = null`, bedakan batal asli oleh user vs error Play Services (`[16] Account reauth failed` / `28444` / `NoCredentialException`) + fallback otomatis 1x ke `GetGoogleIdOption(filterByAuthorizedAccounts=false)` & tampilkan detail error jujur; ubah tombol login Google di `ProfilePage.gd` menjadi `GoogleSignInBtn` lebar penuh tinggi `58px` berlatar putih dengan logo vektor **"G" 4-warna resmi Google** (`#EA4335`, `#FBBC05`, `#34A853`, `#4285F4`) serta perbaikan label status saat `is_busy()`.

## Phase 16: Mode Ludo 3D (`modes/ludo/`) — HUD sesuai gambar referensi (KODE SELESAI, menunggu uji APK)
- [x] L1 — Logika Ludo 3D, dadu fisika, kamera orbit 360°, backdrop scenic, pion `buddy.glb` (commit sebelumnya s/d `dd3a551`).
- [x] L2 — HUD Ludo dibuat ulang sesuai gambar referensi Aa (`telegram_inbox/tg_5333.jpg`) di `modes/ludo/LudoMode.gd`:
  - Kartu pemain kiri: avatar bulat bertekstur (`AvatarCatalog`, AI = `AI_AVATARS`) + cincin warna tim + lencana mahkota (pemain) / bintang (AI), nama, pill `★ bintang  selesai/total`, ikon dadu 3D mini warna tim (memantul saat giliran, berputar acak saat melempar, menampilkan angka terakhir).
  - Kanan atas: pill ★ bintang match (pemain) & koin VP musim (`PlayerProfile.vp_total()`), di samping tombol kamera & kembali.
  - Minimap: papan mini lengkap (jalur salib putih, jalur pulang & markas warna tim, segitiga finish 4 warna) + titik pion live.
  - Kiri bawah: ikon chat bulat biru + gelembung pesan.
  - Lolos `tools/check_gd.py` (parse). Belum diuji visual di HP.
- [ ] L3 — Uji APK di HP: cek tata letak kartu/pill di layar sempit, tekstur avatar bulat, animasi dadu kartu.
- [ ] L4 — (Opsional) Logo wordmark "THE CUPTIP" di kiri atas seperti referensi (butuh aset `assets/sub/logo_ludo.png`).

## Phase 17: Mabar (Online) untuk Mode Ludo (`modes/ludo/LUDO_MABAR_PLAN.md`) — LM1–LM7 SELESAI, menunggu uji 2–4 HP
- Audit: Ludo belum punya kode jaringan; relay `server/mabar-worker` (maks 4 pemain) + `MabarNet.gd` bisa dipakai ulang. Logika gerak deterministik (acak hanya di angka dadu/visual/AI = host saja) → cukup sinkron KEPUTUSAN (lempar & pilih pion), host sebagai wasit.
- [x] LM1 `scripts/LudoNet.gd` pembungkus protokol + antrean paket (belum diuji jaringan)
- [x] LM2 Lobi Ludo: modal MABAR (room `LD*`, daftar pemain & warna, START host/tamu); saring room TDM/Ludo (belum diuji jaringan; online belum tersinkron sampai LM3–LM5)
- [x] LM3 Modul `modes/ludo/LudoSync.gd` + `LudoMode`: peran host/tamu, urutan giliran kanonik dari tim host
- [x] LM4 Sinkron lempar dadu (`ludo_roll_req`/`ludo_roll`) + antrean paket
- [x] LM5 Sinkron pilih pion (`ludo_pick_req`/`ludo_pick`) + timer otoritatif Host
- [x] LM6 Keluar/terputus → AI ambil alih (`ludo_ai`) + fallback koneksi putus
- [x] LM7 Layar hasil (`ludo_end`) & ranking per klien (`<token>:<player_id>`)
- [ ] LM8 Uji 2–4 HP

## Phase 18: Sinkronisasi Penuh Mode Ludo dengan 3D Ludo (`~/3d-ludo`) — 9 Desember 2026
- [x] Port seluruh gameplay, mode varian (`classic`, `powerup`, `reverse`, `meteor`, `skill_card`, `king_crown`), local PvP 1 HP, emote, & VFX dari `3d-ludo/modes/ludo/` (`LudoMode.gd`, `LudoBoardBuilder.gd`, `LudoCatalog.gd`, `LudoEmoteCatalog.gd`, `LudoVfx.gd`, `LudoLobby.gd`, `LudoMabar.gd`, `LudoSync.gd`).
- [x] Sinkronkan seluruh 21 papan Ludo 3D (`modes/ludo/boards/*.json`) beserta seluruh aset visual (`assets/ludo/`, `assets/pawns/`, `assets/emotes/`, `assets/ui/toon/`, `assets/dice_presets/`).
- [x] Port helper scripts (`PawnCatalog.gd`, `ToonKit.gd`, `ToonStyle.gd`, `ToonSkin.gd`, `LudoNet.gd`) & tambah kompatibilitas di `PlayerProfile.gd`, `TeamColors.gd`, `UiTheme.gd`, `Sfx.gd`, serta integrasi `/root/Analytics` di `LudoMode.gd`.
- [x] Perbarui `export_presets.cfg` agar seluruh aset Ludo 3D (`.glb` pion, dadu, bendera, emote, UI toon) ikut terekspor ke APK/AAB.
- [x] Validasi 21 JSON papan + 17 file GDScript via `gdtoolkit` parser (0 error) & cek 0 missing preloads.
- [x] Optimasi ukuran APK (`assets/` 48 MB → 16 MB, hemat 67%): re-encode BGM MP3 ke 64 kbps, kompresi/resize tekstur Ludo/UI/Racing/Sub, hapus aset duplikat (`poster_*.jpg`, `ludo_lobby_pack.zip`, `bg_login.jpg`, `ludo_buddy.glb`), pangkas pion bundle ke `buddy_classic` + 6 pion 3D inti (`PawnCatalog.all_pawns()` otomatis filter pion yang file `.glb`-nya tersedia + tetap mendukung DLC), aktifkan `[importer_defaults]` Lossy WebP 0.78 di `project.godot`, & tambah `exclude_filter` di `export_presets.cfg`.
- [x] Integrasi **DLC Common Ludo (`bgm`, `dice`, `flag`, `ludo`) → The Cup Tip**: `DlcManager.gd` otomatis menarik & menggabungkan seluruh paket `kind == "bgm"`, `"dice"`, `"flag"`, dan `"ludo"` dari `/api/dlc?game=ludo3d` (BGM tetap on-demand di Shop Music DLC, sedangkan papan `ludo`, `dice`, & `flag` ringan otomatis di-sync ke `user://dlc/` + skip duplicate thumb; `pawn` tetap eksklusif The Cup Tip universe), `Sfx.gd` mendukung pemutar DLC BGM runtime + Playlist + Map BGM Ludo (`user://audio_settings.cfg`), `WorkshopPage.gd` menambah tab **MUSIK** lengkap dengan kontrol mode `BAWAAN/PLAYLIST`, `NEXT ▶`, beli/unduh/putar, & tombol `+ PLAYLIST`, dan `LudoMode.gd` mengacak dadu dari seluruh koleksi dadu tersedia di setiap match.
- [x] **LudoLobby Pemilih Map + Pion Eksklusif The Cup Tip**: tambah bar pemilih papan (`◀ [Thumb + Nama + 1/N + SEMUA ▦] ▶`) + Popup Grid 4 kolom di `LudoLobby.gd` (termasuk sinkron `ludo_board_lobby` saat Mabar online), hapus 6 file `.glb` pion non-CupTip (`assets/pawns/*.glb`, hemat ~1 MB lagi), & kunci `PawnCatalog.gd` khusus `classic_buddy` (karakter Buddy The Cup Tip beda warna tim).
- [ ] Uji langsung di APK build CI (cek gameplay mode baru, 21 map 3D, pion, dadu, bendera, emote, & Shop Music DLC BGM).

