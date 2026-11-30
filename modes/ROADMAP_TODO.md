# Roadmap Todo — Ekspansi Mode Game Modular *The Cup Tip*

Semua mode baru dibangun terisolasi di bawah `res://modes/<id>/` (`README.md`, `<Mode>Lobby.gd`, `<Mode>Controller.gd`, `<Mode>AiHelper.gd` atau `<Mode>Mode.gd`) agar mudah dikerjakan bertahap satu per satu.

## Daftar Todo Mode Baru
- [x] **Mode 1 — Kuasai Benteng (`modes/fortress/`)**: 4 Tim, tiap benteng punya 3 Bendera Takluk untuk ditanam di 3 benteng lawan (tahan 2.5 dtk), musuh bisa mencabut balik, menang saat 3/3 bendera tertanam bersamaan.
- [ ] **Mode 2 — King of the Hill (`modes/koth/`)**: Zona Mahkota Emas besar berpindah tiap 35 detik, status CONTESTED saat 2+ tim di dalam zona, target 100%.
- [ ] **Mode 3 — Zombie Infection (`modes/zombie/`)**: 15 Survivor vs 1 Alpha Zombie cepat; Survivor yang gugur langsung berubah jadi Zombie; bertahan 2 menit untuk menang.
- [ ] **Mode 4 — Payload Escort (`modes/payload/`)**: Kawal / tarik Kereta Emas di tengah arena menuju markas sendiri (Tug of War 4 tim).
- [ ] **Mode 5 — Boss Raid (`modes/bossraid/`)**: Co-op 4 Skuad vs 1 Mega Boss Raksasa dengan 3 fase serangan (laser, roket, lompatan gempa) + rating bintang.
- [ ] **Mode 6 — Sumo Knockback (`modes/sumo/`)**: Arena pulau melingkar yang menyusut; tanpa HP, semua serangan menghasilkan knockback besar untuk menjatuhkan lawan keluar arena.
