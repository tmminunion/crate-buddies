# Zombie Infection (`modes/zombie/`)

Mode **Zombie Infection (Wabah Cup)** — 15 Survivor vs 1 Alpha Zombie untuk *The Cup Tip*.

## Mekanisme Gameplay
- Mulai dari **15 Survivor** (tim pemain + 14 rekan AI bersenjata) melawan **1 Alpha Zombie** bercahaya hijau beracun.
- Setiap Survivor yang gugur langsung **terinfeksi dan bangkit jadi Zombie** di lokasi gugurnya.
- Zombie tidak memakai senjata api, tetapi memiliki HP tebal, kecepatan buru tinggi, dan cakaran jarak dekat yang mematikan.
- Zombie yang ditembak mati akan bangkit lagi di pinggir arena setelah 2.5 detik — kawanan terus bertambah!
- **Survivor menang** jika minimal 1 Survivor bertahan hidup hingga waktu habis (`2:00` / `2:30`); **Zombie menang** jika semua Survivor terinfeksi.

## Struktur File
- `ZombieLobby.gd` — Sub-lobi khusus Zombie Infection.
- `ZombieController.gd` — Kontroler `Node3D` mandiri (konversi 15v1, aura hijau Zombie, infeksi saat gugur, respawn Zombie, HUD jumlah Survivor vs Zombie, `VictoryShowcase`).
- `ZombieAiHelper.gd` — Helper AI murni (Zombie memburu Survivor terdekat; Survivor menjaga jarak & kabur dari kerumunan Zombie).
