# TODO — The Cup Tip (Godot 4 Android)

> **Status Terakhir:** `v1.0.22+22` (Build 22, `id.nufat.thecuptip`) — **29 November 2026**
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
- [x] Sistem palet warna tim terpusat (`scripts/TeamColors.gd`) dengan warna biru memakai **Biru Dongker (Navy Blue)**
- [x] Kontrol tombol aksi bulat berikon vektor (tanpa teks) dengan multi-touch asli + ukuran ~22% lebih besar & deteksi tombol terdekat (`scripts/TouchControls.gd`)
- [x] Pencahayaan **Cinematic Diorama** (2-point lighting lembut, soft shadows, kabut atmosfer, palet mata-nyaman) + shader fokus lensa *tilt-shift* (`shaders/cinematic_lens.gdshader`)
- [x] Menu Beranda & Lobi ala CODM bergaya **Vector Cartoon Game** dengan potret PNG anti-aliased hasil render 3D `buddy.glb` + podium neon (`assets/portraits/buddy_0..3.png`) pada Beranda & 4 slot 2v2 (`scripts/LobbyMenu.gd`)
- [x] Radar minimap **lingkaran futuristik** mengikuti pergerakan player (player-centered), lengkap dengan arah mata angin **N/S/W/E**, grid dinamis, *sonar sweep*, dan kerucut arah pandang (`scripts/TouchControls.gd`, `scripts/Main.gd`)

## Phase 5: Gameplay Depth, Multiplayer & Play Store (Next)
- [ ] Uji coba & tuning rasa main (balancing HP/damage, kekuatan blur tilt-shift, respons AI rekan)
- [ ] Mode Multiplayer LAN (Wi-Fi lokal Host/Join memanfaatkan flag `is_ai` pada 4 slot lobi di `LobbyMenu.gd`)
- [ ] Mode permainan tambahan yang saat ini masih terkunci di Beranda (Battle Royale / Ranked / Turnamen)
- [ ] Tambah ekspor `.aab` signed di `.github/workflows/build-apk.yml` untuk publikasi ke Google Play Store
