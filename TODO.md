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

## Phase 3: Blender Assets & Multiplayer (Next)
- [ ] Model 3D `.glb` kustom dari Blender (karakter, bazooka, tank mini, lingkungan)
- [ ] Musik latar (BGM) retro chiptune/arcade
- [ ] Mode Multiplayer LAN / Online
