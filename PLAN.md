# PLAN — The Cup Tip (Godot 4 Android)

Dokumen ini menjadi panduan konteks & rencana pengembangan agar setiap sesi baru dapat langsung memahami arsitektur proyek dan melanjutkan pekerjaan tanpa mengulang dari awal.

---

## 1. Identitas & Lingkungan Proyek
- **Nama Game:** The Cup Tip
- **Package Name Android:** `id.nufat.thecuptip`
- **Engine:** Godot 4.3-stable (`GL Compatibility` renderer untuk performa stabil di Android)
- **Direktori Lokal Termux:** `~/crate-buddies`
- **Repository GitHub:** `tmminunion/crate-buddies` (branch `main`)
- **Rilis Stabil Terakhir:** `v1.0.22+22` (Build 22)
- **Pipeline Build:** 100% di cloud via GitHub Actions (`.github/workflows/build-apk.yml`), tidak perlu build lokal di Termux. Push ke `main` otomatis menghasilkan APK, GitHub Release, dan notifikasi Telegram. *(Gunakan `[skip ci]` di pesan commit jika hanya mengubah dokumen `.md`.)*

---

## 2. Arsitektur & Peta File Utama

### Core Gameplay (`scripts/`)
| File | Tanggung Jawab |
| :--- | :--- |
| `Main.gd` | Entry point 3D (`scenes/Main.tscn`), manajemen match (timer, base HP, spawn peti/unit), 3 arena (`island`, `canyon`, `factory`), pencahayaan 2-titik cinematic, fog, kamera telefoto (`FOV 44°`), dan pemasangan layer shader lensa (`layer = 1`) di bawah HUD (`layer = 10`). |
| `Unit.gd` | Logika karakter pemain & AI (FSM: `COLLECT_CRATE`, `BUILD`, `ATTACK`), auto-aim assist, pemuatan `buddy.glb` / `bazooka.glb` / `mini_tank.glb`, animasi sendi prosedural (`LegL/R`, `ArmL/R`, `Head`, `Barrel` recoil), serta override material `TeamColor`, `Plate`, dan `Glow`. |
| `Crate.gd` | Fisika jatuh/lempar peti, pemuatan `crate.glb` & `crate_gold.glb`, efek rotasi + aura Golden Crate (`2× power` di pad + heal `+30 HP`). |
| `StackingPad.gd` | Pad 2×2 di tiap markas untuk menumpuk peti dan merakit: `1 = Pistol`, `2 = Buddy/Bazooka`, `3 = Heavy + Buddy`, `4 = Mini Tank`. |
| `Projectile.gd` | Proyektil pistol, roket bazooka, dan peluru tank dengan *splash damage*, *shockwave ring*, serpihan *low-poly*, dan *camera shake*. |
| `TeamColors.gd` | Sumber tunggal palet 4 warna tim: **Biru Dongker** (`0`), Merah (`1`), Kuning (`2`), Hijau (`3`). Tiap palet punya `main`, `plate`, dan `glow`. |
| `Sfx.gd` | Generator audio prosedural WAV 16-bit tanpa file eksternal (seluruh SFX aksi + BGM retro loop + toggle mute terpisah). |

### UI, Lobi & Visual (`scripts/` & `shaders/`)
| File | Tanggung Jawab |
| :--- | :--- |
| `TouchControls.gd` | Root HUD layar sentuh (`PRESET_FULL_RECT`), multi-touch joystick kiri, 4 tombol aksi bulat berikon vektor (Tembak/Crosshair, Peti, Build/Palu, Ganti/Panah) yang mendukung multi-touch bersamaan dengan joystick, radar minimap lingkaran futuristik player-centered (dengan N/S/W/E, sonar sweep, grid bergerak, & arah pandang player) di kanan atas, serta container menu & layar akhir. |
| `LobbyMenu.gd` | Menu Beranda (pilih mode) & Lobi 2v2 ala CODM bergaya **Vector Cartoon Game** (outline tebal, bevel chunky). Menampilkan potret PNG transparan hasil render 3D `buddy.glb` (`assets/portraits/buddy_0..3.png`) via inner class `BuddyPortrait` (`TextureRect`) agar 100% tampil stabil & ringan di semua GPU Android `GL Compatibility`. Menyimpan array `_slots` ber-flag `is_ai` untuk persiapan multiplayer. |
| `LauncherScreen.gd` | Layar pembuka dengan logo + bar loading serta overlay loading sebelum masuk arena. |
| `shaders/cinematic_lens.gdshader` | Post-processing *tilt-shift* (fokus tajam di pita tengah arena, blur lembut atas/bawah), *filmic highlight roll-off*, *color grading tint* per arena, dan *vignette* halus. |

### Aset & Generator (`assets/` & `tools/`)
- `tools/make_buddy_glb.py`: Generator Python murni (jalan langsung di Termux tanpa Blender) untuk `assets/models/buddy.glb`.
  - **Kontrak penting dengan `Unit.gd`:** Harus selalu mempertahankan nama node sendi `Head`, `ArmL`, `ArmR`, `LegL`, `LegR` dan nama material `TeamColor` (cincin badan 360° + ikat kepala + sepatu/sarung tangan), `Plate` (sabuk/saku), `Glow` (ring pinggang & aksen neon).
- `tools/generate_blender_assets.py` + `.github/workflows/generate-models.yml`: Generator Blender (`bpy`) untuk `bazooka.glb`, `mini_tank.glb`, `crate.glb`, `crate_gold.glb`.
- `assets/icon_*.png` & `assets/boot_splash.png`: Ikon adaptif Android (menggunakan logo **THE CUP TIP**) dan splash screen.

---

## 3. Keputusan Desain yang Sudah Disepakati
1. **Warna Tim Biru = Biru Dongker (`Color(0.09, 0.20, 0.50)`):** Jangan gunakan biru langit agar kontras dengan arena & mudah dibedakan.
2. **Identitas Kawan/Lawan 360°:** Karakter memakai cincin warna tim penuh melingkar di badan (`BodyRingMain` + `WaistGlowRing`) agar jelas dari segala sudut kamera.
3. **Kontrol Layar Sentuh:** Tombol aksi kanan bawah wajib **bulat berikon vektor tanpa teks** dan ditangani lewat `InputEventScreenTouch` per `touch_id` (bukan node `Button`) agar multi-touch mulus saat joystick aktif.
4. **Cinematic & Nyaman di Mata:** Hindari pencahayaan over-bright/silau; pertahankan 2-point lighting lembut, bayangan soft, dan shader lensa di layer 1 (di bawah HUD layer 10).
5. **Pratinjau Lobi:** Gunakan potret PNG pre-rendered dari model 3D asli `buddy.glb` (`tools/make_buddy_glb.py --portraits`) via `TextureRect`, bukan `SubViewport` (rawan kosong di Android GL Compatibility).

---

## 4. Rencana Tahap Berikutnya (Phase 5)
1. **Tuning & Polish Gameplay (Prioritas Berikutnya)**
   - Evaluasi hasil uji coba `v1.0.20+20` di HP (cek posisi/skala `Buddy3DView` di lobi, intensitas blur *tilt-shift*, dan respons tombol aksi).
   - Penyempurnaan AI rekan agar lebih aktif membantu kumpul peti atau mengawal Mini Tank.
2. **Multiplayer LAN (Wi-Fi Lokal — 2v2 / 1v1)**
   - Aktifkan `permissions/internet=true` di `export_presets.cfg`.
   - Tambahkan `ENetMultiplayerPeer` + UDP LAN broadcast discovery agar HP kedua bisa langsung melihat room di Lobi dan mengisi slot `is_ai = false` pada `LobbyMenu.gd`.
   - Sinkronisasi posisi unit, peti, *stacking pad*, proyektil, dan HP markas (host-authoritative).
3. **Mode Tambahan & Progresi**
   - Membuka mode **Battle Royale** atau **Ranked** di menu Beranda (`LobbyMenu.gd`).
4. **Persiapan Rilis Google Play Store**
   - Tambah job build `.aab` signed di `.github/workflows/build-apk.yml` (menggunakan keystore rilis).
   - Siapkan aset *Store Listing* (feature graphic 1024×500 & screenshot gameplay).

---

## 5. Aturan Kerja Lintas Sesi
- **Sebelum mulai coding:** Baca `PLAN.md` dan `TODO.md` untuk memastikan konteks & kontrak file terbaru.
- **Setelah selesai tugas:** Selalu perbarui checklist di `TODO.md` dan catat perubahan arsitektur / versi terbaru di `PLAN.md` sebelum commit.
