# Roadmap Todo Multi-Bahasa (`locales/I18N_TODO.md`)

Arsitektur lokalisasi modular untuk *The Cup Tip* (`id.nufat.thecuptip`) berbasis **`scripts/Loc.gd`** + file JSON terpisah di **`res://locales/<kode>.json`**.

## Bahasa Aktif (Tahap 1)
- `id` — Bahasa Indonesia
- `en` — English
- `ms` — Bahasa Melayu
- `es` — Español
- `pt` — Português

## Checklist Pengerjaan Bertahap
- [x] **Tahap 1 — Fondasi i18n + 5 Bahasa + UI Utama**
  - `scripts/Loc.gd`: deteksi otomatis bahasa perangkat (`OS.get_locale_language()`), simpan permanen di `user://settings.cfg`, fallback otomatis `en → id`.
  - `locales/{id,en,ms,es,pt}.json`: kamus 5 bahasa (Loading, Beranda, 15 Kartu Mode, HUD, Victory, Settings, label umum lobi).
  - Tombol switcher bahasa **`🌐 ID / EN / MS / ES / PT`** di Header Beranda (`LobbyMenu.gd`) dengan refresh kartu instan.
  - Terjemahan `LauncherScreen.gd`, `LobbyMenu.gd`, dan `TouchControls.gd` (HUD, Settings, layar Victory).
- [ ] **Tahap 2 — Sub-Lobi 15 Mode (`modes/*/*Lobby.gd`)**
  - Sambungkan tombol `Kembali`, `Pilih Warna`, `Level AI`, `Mulai`, dan aturan mode di seluruh 15 sub-lobi ke `Loc.t(...)`.
- [ ] **Tahap 3 — Banner & Status In-Game (`Main.gd` & `modes/*/*Controller.gd`)**
  - Sambungkan notifikasi bawah-tengah, label skor HUD, dan judul hasil pertandingan ke `Loc.f(...)`.
- [ ] **Tahap 4 — Bahasa Tambahan Global**
  - Tambah `ja.json`, `ko.json`, `zh.json`, dll (cukup tambah file JSON baru & daftarkan di `Loc.SUPPORTED`).
