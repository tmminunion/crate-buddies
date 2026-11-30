# Boss Raid (`modes/bossraid/`)

Mode **Boss Raid (Titan Hunt — Co-op 4v1)** untuk *The Cup Tip*.

## Mekanisme Gameplay
- 4 Skuad kamu (Kamu + 3 AI bersenjata) bekerja sama menumbangkan **1 MEGA TITAN BOSS** raksasa di tengah arena.
- Boss memiliki **3 Fase Serangan** sesuai sisa HP:
  - **Fase 1 (100%–66% HP):** *Shockwave Quake* — gelombang kejut melingkar di sekitar Boss.
  - **Fase 2 (66%–33% HP):** *Laser Sweep* — sinar laser merah berputar menyapu arena.
  - **Fase 3 (<33% HP):** *Meteor Rocket Rain* — hujan roket AoE dengan lingkaran peringatan di tanah.
- Kalahkan Boss sebelum timer 3:00 habis untuk meraih rating **★ / ★★ / ★★★** + `VictoryShowcase`!

## Struktur File
- `BossRaidLobby.gd` — Sub-lobi khusus Boss Raid (pilih map & tier kesulitan Boss).
- `BossRaidController.gd` — Kontroler `Node3D` mandiri (spawn Mega Titan, 3 fase serangan + telegraph 3D, Boss HP Bar + fase, rating bintang, `VictoryShowcase`).
- `BossRaidAiHelper.gd` — Helper AI murni (skuad menjaga jarak tembak optimal sekitar 14–18m mengelilingi Boss; Boss mengejar skuad).
