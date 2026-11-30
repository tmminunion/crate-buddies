# Payload Escort (`modes/payload/`)

Mode **Payload Escort (Kawal Kereta Emas — Tug of War 4 Tim)** untuk *The Cup Tip*.

## Mekanisme Gameplay
- Satu **Kereta Peti Emas 3D** muncul di tengah arena.
- Dekati kereta (radius 11.5m) untuk menarik/mengawalnya menuju **markas timmu sendiri** — makin banyak rekan di dekat kereta, makin cepat lajunya!
- Jika ada 2+ tim di dekat kereta secara bersamaan, kereta berhenti (**CONTESTED**) sampai lawan disingkirkan.
- Tim pertama yang membawa Kereta Emas tiba di markasnya (atau paling dekat saat waktu 3 menit habis) langsung menang + `VictoryShowcase`.

## Struktur File
- `PayloadLobby.gd` — Sub-lobi khusus Payload Escort.
- `PayloadController.gd` — Kontroler `Node3D` mandiri (model 3D Kereta Emas + cincin kawal, fisika dorong/tarik 4 arah, HUD progres jarak ke markas, `VictoryShowcase`).
- `PayloadAiHelper.gd` — Helper AI murni agar unit AI selalu berebut & mengawal Kereta Emas.
