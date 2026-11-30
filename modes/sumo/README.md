# Sumo Knockback (`modes/sumo/`)

Mode **Sumo Knockback (Dorong Jatuh — Ring Menyusut)** untuk *The Cup Tip*.

## Mekanisme Gameplay
- Semua 16 unit (4 tim × 4) bertarung di atas **Ring Sumo Neon** di tengah arena yang **menyusut dari 24m hingga 8.5m** dalam 60 detik.
- **Tanpa mati karena HP** — semua serangan (bazooka amunisi tak terbatas & tabrakan jarak dekat) murni menghasilkan **knockback besar** untuk mendorong lawan keluar batas ring!
- Unit yang terdorong melewati garis luar ring langsung **RING OUT** tanpa respawn.
- Tim terakhir yang bertahan di dalam ring (atau terbanyak saat waktu habis) langsung menang + `VictoryShowcase`!

## Struktur File
- `SumoLobby.gd` — Sub-lobi khusus Sumo Knockback.
- `SumoController.gd` — Kontroler `Node3D` mandiri (ring neon menyusut, HP kebal, knockback tabrakan, deteksi RING OUT, HUD sisa petarung 4 tim, `VictoryShowcase`).
- `SumoAiHelper.gd` — Helper AI murni (selalu menjaga posisi aman dekat pusat ring sambil menyeruduk musuh terdekat yang berada di pinggir ring).
