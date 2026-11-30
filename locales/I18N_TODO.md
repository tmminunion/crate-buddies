# Roadmap Todo Multi-Bahasa (`locales/I18N_TODO.md`) — SELESAI (4/4)

Arsitektur lokalisasi modular *The Cup Tip* (`id.nufat.thecuptip`) berbasis **`scripts/Loc.gd`** + 8 file kamus JSON di **`res://locales/<kode>.json`**.

## 8 Bahasa Global Aktif (Live Switcher `🌐` di Beranda)
- `id` — Bahasa Indonesia
- `en` — English
- `ms` — Bahasa Melayu
- `es` — Español
- `pt` — Português
- `fr` — Français
- `de` — Deutsch
- `vi` — Tiếng Việt

## Checklist Pengerjaan (4/4 Selesai)
- [x] **Tahap 1 — Fondasi i18n + UI Utama:** `scripts/Loc.gd` (auto-deteksi `OS.get_locale_language()`, simpan permanen `user://settings.cfg`, fallback `en → id`), tombol live switcher **`🌐`** di Beranda (`LobbyMenu.gd`), serta lokalisasi `LauncherScreen.gd` & `TouchControls.gd`.
- [x] **Tahap 2 — Sub-Lobi 15 Mode (`modes/*/*Lobby.gd`):** Seluruh 15 sub-lobi terhubung secara live & reversibel melalui `Loc.translate_tree()` + kamus `_phrases`/`_tokens` saat tombol bahasa ditekan atau sub-lobi dibuka.
- [x] **Tahap 3 — Banner, Settings & Hasil Pertandingan In-Game:** `TouchControls.show_banner()`, `show_match_result()`, menu Settings, dan HUD status terhubung ke `Loc.tr_text()` / `Loc.t()`.
- [x] **Tahap 4 — Ekspansi Bahasa Global:** 8 file JSON lengkap (`id`, `en`, `ms`, `es`, `pt`, `fr`, `de`, `vi`) siap untuk pasar global Play Store.
