# CATATAN PENTING — JANGAN KETUKER DUA PROYEK INI

Ada DUA aplikasi Android terpisah yang namanya sama-sama menyinggung "Ludo". Ini BUKAN satu proyek.

## 1. The Cup Tip — repo ini (`crate-buddies`)
- package: `id.nufat.thecuptip`
- Game kumpulan banyak mode: TDM, Battle Royale, Zombie Infection, Battle Tank, Cup Racing, Cup Ball, Survival Wave, **dan satu mode Ludo** (`modes/ludo/`) di dalamnya — Ludo di sini cuma salah satu dari banyak mode, bukan produk utama.
- Server ranking: `server/ranking-vercel` di repo ini (dipakai bareng beberapa game, termasuk `ludo3d` sebagai salah satu `game_id`).

## 2. 3D Ludo — repo terpisah `tmminunion/3d-ludo` (checkout lokal: `~/3d-ludo`)
- package: `id.nufat.ludo3d`
- Aplikasi BERDIRI SENDIRI, khusus Ludo saja. Ini "produk Ludo" yang sebenarnya dimaksud kalau orang bilang "3D Ludo" atau "Ludo Studio".
- Dikelola lewat Studio terpisah: `~/3d-ludo-studio` (Next.js, publish DLC ke repo `tmminunion/3d-ludo`, BUKAN ke `crate-buddies`).
- Punya `project.godot`, `export_presets.cfg`, dan workflow CI sendiri — sepenuhnya independen dari repo ini.

## Aturan sebelum mengerjakan apa pun yang menyebut "Ludo" atau "3D Ludo"
1. **Tanya dulu ke diri sendiri (atau ke user kalau masih ragu): ini soal mode Ludo di The Cup Tip, atau aplikasi 3D Ludo yang berdiri sendiri?**
2. Kalau soal "3D Ludo" sebagai produk/aplikasi (skin, DLC, Analytics, Play Store listing, dsb.) → kerjakan di `~/3d-ludo`, BUKAN di sini.
3. Kalau soal mode Ludo sebagai salah satu mode di The Cup Tip (jarang diminta spesifik) → baru di sini, `modes/ludo/`.
4. Jangan asumsikan `dlc/ludo/*.json` di repo ini adalah sumber data produksi untuk aplikasi 3D Ludo — itu dua manifest DLC yang terpisah.

(Riwayat: pernah salah pasang Firebase Analytics di repo ini padahal yang diminta adalah 3D Ludo. Tidak dihapus karena tidak merugikan, tapi jangan dianggap sebagai Analytics-nya 3D Ludo.)
