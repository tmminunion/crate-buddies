# TODO — Crate Buddies 3D (Godot 4 Android)

## Phase 1: MVP Single-Player vs AI (Done)
- [x] Inisialisasi proyek Godot 4.3 (`project.godot`, `export_presets.cfg`, ikon)
- [x] Arena 3D Low-Poly simetris (Tim Biru vs Tim Merah + Base HP + Stacking Pad 2×2)
- [x] Mekanik Drop Peti berkala, Angkat/Taruh/Lempar Peti, dan Konversi Resep Stacking Pad
- [x] Karakter 3D bloky + Senjata (Pistol, Bazooka dengan splash damage, Heavy)
- [x] AI Finite State Machine (Collect Crate, Build, Attack) + Perintah AI Rekan
- [x] Kontrol Layar Sentuh Android (Multi-touch Virtual Joystick + Tombol Aksi)
- [x] GitHub Actions CI/CD (`--headless` Android APK Build + GitHub Release + Telegram Notif)

## Phase 2: Polish, Vehicles, Audio & Maps (Done)
- [x] Kendaraan **Mini Tank** (resep 4 peti 2×2, 260 HP, meriam splash besar + eject buddy saat tank hancur)
- [x] Efek suara prosedural retro (`scripts/Sfx.gd`: tembakan, ledakan, angkat peti, build, menang/kalah + tombol Mute)
- [x] Efek visual ledakan (shockwave ring + debris kubus), screen shake kamera, floating damage numbers & animasi jalan
- [x] Menu pilih 3 arena (**Island**, **Canyon**, **Factory**) & tingkat kesulitan AI (**Easy**, **Normal**, **Hard**)

## Phase 3: Tactical HUD, BGM, Airdrop FX & Blender Pipeline (Done)
- [x] **Tactical Minimap** live di HUD (posisi markas, stacking pad, peti, pasukan Biru/Merah & indikator player)
- [x] **Musik Latar (BGM) Retro Chiptune** prosedural looping otomatis + tombol `BGM ON/OFF`
- [x] **Airdrop Parachute & Drop-Zone Ring** untuk peti jatuh + animasi memantul saat mendarat
- [x] **Hold-to-Fire** pada tombol `TEMBAK` + **Scoreboard** statistik akhir match (Eliminasi, Peti, Tank, HP Markas)
- [x] Dekorasi lingkungan spesifik tiap peta (laut & pohon di Island, batu & kaktus di Canyon, barel neon di Factory)
- [x] Skrip generator aset 3D Blender Python (`tools/generate_blender_assets.py` → `.glb`)

## Phase 4: Multiplayer & Play Store Release (Next)
- [ ] Mode Multiplayer LAN (ENet) / Online Room
- [ ] Signed Release AAB & publikasi ke Google Play Store
