# Battle Tank (`modes/tank/`)

Mode **Battle Tank (Perang 16 Tank · 4v4v4v4)** untuk *The Cup Tip*.

## Mekanisme Gameplay
- Semua 16 unit langsung turun dan respawn di dalam **Mini Tank lapis baja** sejak awal pertandingan.
- **Tank bisa hancur & respawn:** Saat armor tank hancur, tank meledak (skor +1 untuk tim penyerang di mode Duel) dan unit yang gugur akan respawn kembali mengendarai Mini Tank baru!
- **Auto-Reload Meriam:** Amunisi meriam terisi ulang otomatis saat habis (jeda singkat) agar duel meriam tetap lancar.
- **Repair Drop (+120 HP)** jatuh berkala di arena dan **Golden Overdrive Core** muncul di tengah setiap 25 detik (aura emas + isi ulang instan + bonus XP).
- **2 Pilihan Sub-Aturan di Lobi:**
  - `duel` — Adu Hancur Tank (target `20` atau `30` tank hancur, markas kebal, respawn cepat 6 detik).
  - `siege` — Serbu Markas Tank (markas `1500 HP` bisa dihancurkan meriam, respawn 12 detik).

## Struktur File
- `TankLobby.gd` — Sub-lobi premium (`BuddyPortrait` 2×2 + preview map penuh + pilih sub-aturan & level AI).
- `TankController.gd` — Kontroler `Node3D` mandiri (spawn/respawn Mini Tank, pelacakan tank hancur, Repair Drop, Golden Overdrive Core, HUD 4-tim, `VictoryShowcase`).
- `TankAiHelper.gd` — Helper AI taktis jarak tembak meriam (`15–22m` anti-tumpuk, cari Repair saat sekarat, rebut Overdrive Core).
