# King of the Hill (`modes/koth/`)

Mode **King of the Hill (Rebut Tahta)** 4v4v4v4 untuk *The Cup Tip*.

## Mekanisme Gameplay
- Satu zona **Mahkota Emas** besar (radius 13.5m) muncul di arena dan **berpindah lokasi setiap 35 detik**.
- Jika hanya 1 tim berada di dalam zona, tim tersebut menguasai zona dan mengumpulkan skor menuju **100%**.
- Jika 2 tim atau lebih berada bersamaan di dalam zona, status menjadi **CONTESTED** dan progres berhenti sampai lawan diusir.
- Markas kebal tembakan; respawn dipercepat (4.5 detik) agar perebutan zona tetap sengit.
- Tim pertama yang mencapai **100%** (atau skor tertinggi saat waktu 3:30 habis) langsung menang + `VictoryShowcase`.

## Struktur File
- `KothLobby.gd` — Sub-lobi khusus King of the Hill.
- `KothController.gd` — Kontroler `Node3D` mandiri (zona Mahkota 3D berpindah, status CONTESTED, HUD 4-tim `%`, `VictoryShowcase`).
- `KothAiHelper.gd` — Helper AI murni untuk menyerbu & mempertahankan zona Mahkota aktif.
