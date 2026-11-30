# Kuasai Benteng / Fortress Conquest (`modes/fortress/`)

Mode **Kuasai Benteng** (4v4v4v4 Siege & Banner Planting) untuk *The Cup Tip* (`id.nufat.thecuptip`), dibangun secara modular di atas arena 4-markas `scripts/Main.gd`.

## Mekanisme Gameplay
- Setiap tim memiliki **3 Bendera Takluk** di bentengnya sendiri (sesuai 3 benteng lawan di arena).
- Markas/benteng kebal terhadap tembakan senjata; cara menaklukkannya adalah dengan **mengambil bendera dari benteng sendiri** lalu **menanamnya di benteng musuh** (tahan 2.5 detik di zona benteng lawan).
- Jika bentengmu dipasangi bendera lawan, bertahan di benteng sendiri selama **2.5 detik** akan **mencabut balik** bendera lawan dan mengembalikannya ke stok mereka.
- Jika pembawa bendera gugur, bendera jatuh selama **10 detik** (bisa dipungut rekan setim atau otomatis kembali ke benteng sendiri).
- Tim pertama yang menanam **3/3 Bendera Takluk** secara bersamaan di 3 benteng lawan (atau terbanyak saat waktu habis) langsung menang + `VictoryShowcase` 3D!

## Struktur File
- `FortressLobby.gd` — Sub-lobi khusus Kuasai Benteng (warna tim, map, kesulitan AI, durasi `3` / `4` menit).
- `FortressController.gd` — Kontroler `Node3D` mandiri (12 bendera 3D: 3 per tim, progres tanam/cabut, HUD 4-tim, `VictoryShowcase`).
- `FortressAiHelper.gd` — Helper AI murni (`RefCounted`) untuk peran penyerang, pengambil bendera, dan pencabut bendera musuh di benteng sendiri.
