# TODO — The Cup Tip (Godot 4 Android)

## Phase 1: MVP Single-Player vs AI (Done)
- [x] Inisialisasi proyek Godot 4.3 (`project.godot`, `export_presets.cfg`, ikon)
- [x] Arena 3D Low-Poly simetris (Tim Biru vs Tim Merah + Base HP + Stacking Pad 2×2)
- [x] Mekanik Drop Peti berkala, Angkat/Taruh/Lempar Peti, dan Konversi Resep Stacking Pad
- [x] Karakter 3D bloky + Senjata (Pistol, Bazooka dengan splash damage, Heavy)
- [x] AI Finite State Machine (Collect Crate, Build, Attack) + Perintah AI Rekan
- [x] Kontrol Layar Sentuh Android (Multi-touch Virtual Joystick + Tombol Aksi)
- [x] GitHub Actions CI/CD (`--headless` Android APK Build + GitHub Release + Telegram Notif)

## Phase 2: Polish, Audio & Maps (Done)
- [x] Kendaraan Mini Tank (Resep 4 peti) + eject buddy saat tank hancur
- [x] Efek suara SFX retro prosedural (`Sfx.gd`), efek ledakan, shockwave, screen shake & damage popup
- [x] Variasi 3 peta (Island, Canyon, Factory) & tingkat kesulitan AI (Easy, Normal, Hard)

## Phase 3: Tactical HUD, BGM & Gameplay Feel (Done)
- [x] Retro BGM loop prosedural + tombol toggle BGM ON/OFF
- [x] Tactical Minimap Radar real-time (unit, tank, markas, peti biasa & Golden Crate)
- [x] Auto-Aim Assist untuk tombol tembak layar sentuh Android
- [x] Golden Crate (jatuh di tengah arena, heal +30 HP & bernilai 2x peti di Stacking Pad)

## Phase 4: Visual 3D Upgrade & Multiplayer (In Progress)
- [x] Model 3D `.glb` dari Blender (`buddy.glb`, `bazooka.glb`, `mini_tank.glb`, `crate.glb`, `crate_gold.glb`) + animasi sendi & recoil
- [x] Upgrade visual arena (ProceduralSky + ACES glow, tekstur lantai/jalan prosedural, benteng markas + bendera berkibar, properti pohon/batu/kontainer)
- [x] Karakter diganti bentuk Cup Tip (kepala silinder tembaga berkubah, bukan kotak) via `tools/make_buddy_glb.py`
- [x] Menu utama ala CODM: beranda pilih mode (Team Deathmatch aktif; Battle Royale, Ranked, Turnamen terkunci) + lobi 4 slot (2 vs 2), pilih warna tiap tim, arena & level AI (`scripts/LobbyMenu.gd`)
- [ ] Mode Multiplayer LAN / Online (slot lobi sudah punya flag `is_ai` untuk diisi pemain)
