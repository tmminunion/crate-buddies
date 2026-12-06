# Aturan Resmi Sistem Rank & Leaderboard — 3D Ludo (`ludo3d`)

> **Dokumen Sumber Kebenaran (Single Source of Truth)** untuk semua AI dan developer yang mengerjakan game **`3d-ludo`**, backend **`crate-buddies/server/ranking-vercel`**, dan **`3d-ludo-studio`**.  
> **Wajib menjaga sinkronisasi** antara server dan client setiap kali aturan di dokumen ini diubah.

---

## 1. Prinsip Utama
1. **AI Bot dan Pemain Human 100% Setara**:
   - Rumus perubahan RP (`ludoDelta`), pengali level kesulitan, bonus map (`+PTS`), lantai RP (`0`), dan batas atas (tidak ada cap khusus AI) **identik** untuk pemain human maupun AI bot.
   - Leaderboard global (`getLudoBoard`) memakai **1 query tunggal** pada tabel `game_ranks` yang mengurutkan human dan AI bot bersama-sama berdasarkan `rank_points DESC, wins DESC, total_xp DESC` (tanpa pemisahan kuota human vs AI).
2. **Terpisah dari The Cup Tip**:
   - Semua data rank 3D Ludo disimpan di `game_ranks` dengan `game_id = "ludo3d"` (tidak mencampuri `season_ranks` milik The Cup Tip).
3. **Pemula Mulai dari `0 PTS` (`Prajurit`)** dan **RP tidak pernah turun di bawah `0`**.
4. **Semua Map Memberi Bonus Rank (`>= +1 PTS`)**:
   - Tidak ada map yang bernilai bonus `+0`. Map dengan aturan lebih ketat (mis. `6×0` tanpa lemparan bonus angka 6) memberi bonus `+PTS` lebih besar.

---

## 2. Rumus Perhitungan RP per Match (`scale_v3`)

### A. Skor Match
```
skor = poin_urutan + (10 × tendang_lawan) - (5 × pion_sendiri_dimakan)
```
Tabel `poin_urutan` (`PLACE_SCORE`) berdasarkan jumlah peserta:
| Jumlah Peserta | Juara 1 | Juara 2 | Juara 3 | Juara 4 |
|---|---:|---:|---:|---:|
| **2 pemain** | `+20` | `-10` | — | — |
| **3 pemain** | `+25` | `+5` | `-15` | — |
| **4 pemain** | `+25` | `+10` | `-5` | `-15` |

### B. Konversi ke Delta RP
1. **Delta Dasar**:
   ```
   raw = sign(skor) * round(|skor| / 10)
   delta = clamp(raw, -10, +30)
   ```
2. **Pengali Level Kesulitan (hanya saat `delta > 0`)**:
   - `easy` / `mudah`: `× 0.5`
   - `normal`: `× 1.0`
   - `hard` / `sulit`: `× 1.25`
3. **Bonus Rank per Map (hanya saat `delta > 0`, berlaku sama untuk Human & AI)**:
   ```
   if delta > 0:
       delta = round(delta * diff_mult) + map_rank_bonus
   ```
4. **Lantai RP**:
   ```
   rp_baru = max(0, rp_lama + delta)
   ```

### C. Aturan Khusus (Quit, Match Singkat & Anti-Farming)
- **Keluar duluan (`quit`)**: penalti tetap **`-5 PTS`** (minimal `0 PTS`).
- **Match terlalu singkat (`duration_s < 60`)**: tidak memberi poin positif (`delta = 0`), namun pemain yang keluar duluan tetap dihukum.
- **Batas kewajaran Solo vs AI**: `kills` dibatasi maks `4 kill/menit` (dan maks `48/match`) agar client palsu tidak bisa farming RP.
- **Validasi Mabar (≥2 manusia)**: rank baru diterapkan di server bila minimal **2 pemain manusia** (mayoritas yang tidak keluar) melaporkan hasil yang sama; kasus duel *forfeit* diverifikasi ke server Mabar (`mabar.nufat.id`).
- **Misi Harian 3D Ludo**: hadiah `reward_rp` diset `0` agar rank murni mencerminkan performa pertandingan.

---

## 3. Bonus Rank per Map (`+PTS`)

### Prioritas Pembacaan (Live-Tunable Tanpa Rebuild APK)
1. **Override Live Server** (`dlc_packages.meta_json` → `rank_bonus_rp`, rentang `0..20`) pada paket `board_<map_id>` atau `<map_id>` yang diatur dari **3D Ludo Studio → Tuning Live**.
2. **JSON Papan** (`rules.rank_bonus_rp` pada `modes/ludo/boards/<map_id>.json`).
3. **Default Map (`DEFAULT_MAP_RANK_BONUS`)**, dengan fallback minimal **`+1 PTS`** untuk map baru/DLC:

| Map ID | Nama Papan | Ciri Aturan | Default Bonus Rank |
|---|---|---|---:|
| `sky_island` | Cyber Sky Island | `6×0` (angka 6 tanpa lemparan tambahan) | **`+6 PTS`** |
| `kutub_kristal` | Gletser Aurora Kristal | `+0` capture + blokade es (`x2`) | **`+5 PTS`** |
| `istana_langit` | Istana Langit | Jalur piramida bertingkat | **`+5 PTS`** |
| `kastil_penyihir` | Kastil Penyihir | Jalur bergelombang sihir | **`+5 PTS`** |
| `hutan_naga` | Hutan Naga Kayangan | Jalur akar naga bergelombang | **`+5 PTS`** |
| `copper_lab` | Copper Lab Arena | `6×2` (bonus 6 hanya 1×) | **`+4 PTS`** |
| `sawah_aurora` | Sawah Aurora | Variasi aturan menantang | **`+4 PTS`** |
| `monas_jakarta` | Monas Jakarta | Variasi aturan Nusantara | **`+4 PTS`** |
| `neon_nexus` | Neon Nexus | Blokade (`x2`) | **`+3 PTS`** |
| `rumah_adat` | Rumah Adat Nusantara | Klasik (`+0` capture) | **`+3 PTS`** |
| `sawah_padi` | Sawah Padi Nusantara | Klasik (`+0` capture) | **`+3 PTS`** |
| `gurun_malam` | Gurun Malam | Klasik gurun | **`+3 PTS`** |
| `candy_lollipop` | Candy Lollipop | Standar (`6×3`, `+1` capture) | **`+1 PTS`** |
| `candi_nusantara` | Candi Nusantara | Standar (`6×3`, `+1` capture) | **`+1 PTS`** |
| `royal_gold` | Royal Gold Palace | Standar (`6×3`, `+1` capture) | **`+1 PTS`** |
| `samudra_karang` | Laguna Karang Mutiara | Standar (`6×3`, `+1` capture) | **`+1 PTS`** |
| *(Map DLC lainnya)* | — | Fallback default | **`+1 PTS`** |

- Setiap kartu map di **Lobi Utama** (`LudoMainLobby.gd`) wajib menampilkan badge emas **`+X PTS`** di baris chip aturan.

---

## 4. Batas 6 Tier Dinamis (`ludo_rank_top`)

Batas bawah tiap tier mengikuti deret eksponensial (lebar tiap tier 2× lipat):
```
min_tier[i] = round(top * TIER_UNITS[i] / 31)
TIER_UNITS  = [0, 1, 3, 7, 15, 31]
```
Dengan default **`top = 2480`** (dapat diubah live di Admin Panel lewat `app_settings["ludo_rank_top"]`, rentang `310..20000`, dan dikirim ke game lewat `app_config.ludo_rank` saat startup):

| # | Tier | Batas Minimal (`top = 2480`) | Rentang PTS |
|---:|---|---:|---|
| 1 | **Prajurit** 🌱 | `0` | `0 – 79` |
| 2 | **Ksatria** 🥉 | `80` | `80 – 239` |
| 3 | **Tumenggung** 🥈 | `240` | `240 – 559` |
| 4 | **Adipati** 🥇 | `560` | `560 – 1199` |
| 5 | **Patih** 💎 | `1200` | `1200 – 2479` |
| 6 | **Raja** 👑 | `2480` | `≥ 2480` |

- **Reset Antar-Musim**: pemain memulai musim baru dengan `max(0, floor(rp_musim_lalu / 2))`.

---

## 5. Peta File Terkait (Wajib Sinkron)
- **Server (`crate-buddies/server/ranking-vercel/`)**:
  - `api/_ludo_rank.js` — `PLACE_SCORE`, `ludoDelta`, `DEFAULT_MAP_RANK_BONUS`, `getMapRankBonus`, `tierMins`, `ludoTier`, `submitLudoReport`, `getLudoBoard`.
  - `api/_ludo_ai.js` — `aiDeltaFor`, `applyLudoSolo`, `simulateLudoAi`, `updateAiSql`.
  - `api/match.js` — pemanggilan `submitLudoReport(..., mapId)` dan `applyLudoSolo(...)`.
  - `api/leaderboard.js` — mengirim `app_config.ludo_rank` & hasil `getLudoBoard`.
- **Game Client (`3d-ludo/`)**:
  - `scripts/RankTiers.gd` — batas tier lokal yang disinkronkan oleh `RankingClient._apply_rank_config()`.
  - `scripts/RankingClient.gd` — perhitungan lokal `record_match_result()` & sinkronisasi server.
  - `modes/ludo/LudoCatalog.gd` — `DEFAULT_MAP_RANK_BONUS` & `get_board_rank_bonus()`.
  - `scripts/LudoMainLobby.gd` — badge emas `+X PTS` pada kartu map.
- **Studio (`3d-ludo-studio/`)**:
  - `src/components/dlc/LiveMetaEditor.tsx` — input **`Bonus Rank (+PTS)`** (`meta_json.rank_bonus_rp`) pada tab Map Core & DLC.
