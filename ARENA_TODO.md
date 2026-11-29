# ARENA MODULAR TODO & PANDUAN PENAMBAHAN ARENA

Struktur arena **The Cup Tip** kini **100% modular berbasis data (JSON + PNG)** sehingga penambahan arena baru tidak memerlukan perubahan kode GDScript.

---

## Cara Menambah Arena Baru (Tanpa Edit Kode)
Cukup tambahkan **2 file wajib** (+ 1 file opsional untuk layout sirkuit Racing):

1. **`maps/<id>.json`** *(Wajib)*
   - Definisi terrain 3D (ukuran, bukit, danau, jalan, palet warna, pencahayaan, dan props).
   - Otomatis terbaca oleh `scripts/MapLoader.gd` → langsung muncul di semua lobi mode, **Team Deathmatch**, **Battle Royale** (otomatis diperluas 1,35× + bukit tambahan), **Survival Wave**, dan **Cup Ball 5v5**.
2. **`assets/maps/<id>.png`** *(Wajib — ukuran disarankan `512×320`)*
   - Foto/ilustrasi thumbnail arena di lobi.
   - Otomatis dimuat dinamis oleh `scripts/UiTheme.gd`.
3. **`modes/racing/tracks/<id>.json`** *(Opsional)*
   - Titik spline `[x, z]` dan warna sirkuit khusus **Cup Racing**.
   - Jika belum dibuat, `RaceTrack.gd` otomatis memakai layout default dengan warna tanah dari `maps/<id>.json`.

> Catatan export Android: `export_presets.cfg` sudah mencakup `maps/*.json, modes/racing/tracks/*.json` dan semua aset `assets/maps/*.png`.

---

## Status Refactor Modularisasi Arena
- [x] `scripts/MapLoader.gd`: auto-discovery & validasi `maps/*.json` + `scale_for_br()`
- [x] `scripts/UiTheme.gd`: auto-load thumbnail dinamis `assets/maps/<id>.png` tanpa hardcode
- [x] `modes/racing/tracks/*.json` + `RaceTrack.gd`: pisahkan 4 sirkuit GP internasional (`island`, `canyon`, `factory`, `arctic`) ke JSON per sirkuit
- [x] `modes/survival/SurvivalMode.gd`: warna lantai & cincin arena otomatis dari `MapLoader`
- [x] `modes/cupball/CupBallMode.gd`: warna tema luar stadion otomatis dari `MapLoader`
- [x] `export_presets.cfg`: daftarkan `modes/racing/tracks/*.json` di `include_filter`

---

## TODO — Rencana Penambahan Arena Baru
- [ ] **`volcano`** (*Gunung Api Obsidian*): tanah abu gelap vulkanik + aliran lava oranye + sirkuit *Interlagos*
- [ ] **`neon_city`** (*Kota Cyber Malam Terang*): jalan aspal neon cyan/magenta + gedung futuristik + sirkuit *Singapore Street GP*
- [ ] **`jungle_temple`** (*Kuil Hutan Kuno*): batu lumut hijau-abu + sungai jernih + sirkuit *Silverstone*
- [ ] **`moon_base`** (*Pangkalan Bulan*): kawah abu terang + kubah kaca + sirkuit *Red Bull Ring*
