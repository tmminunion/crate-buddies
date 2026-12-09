# PLAN — The Cup Tip (Godot 4 Android)

Dokumen ini menjadi panduan konteks & rencana pengembangan agar setiap sesi baru dapat langsung memahami arsitektur proyek dan melanjutkan pekerjaan tanpa mengulang dari awal.

---

## 1. Identitas & Lingkungan Proyek
- **Nama Game:** The Cup Tip
- **Package Name Android:** `id.nufat.thecuptip`
- **Engine:** Godot 4.3-stable (`GL Compatibility` renderer untuk performa stabil di Android)
- **Direktori Lokal Termux:** `~/crate-buddies`
- **Repository GitHub:** `tmminunion/crate-buddies` (branch `main`)
- **Rilis Stabil Terakhir:** `v1.0.34+34` (Build 34)
- **Pipeline Build:** 100% di cloud via GitHub Actions (`.github/workflows/build-apk.yml`), tidak perlu build lokal di Termux. Push ke `main` otomatis menghasilkan APK, GitHub Release, dan notifikasi Telegram. *(Gunakan `[skip ci]` di pesan commit jika hanya mengubah dokumen `.md`.)*

---

## 2. Arsitektur & Peta File Utama

### Core Gameplay (`scripts/`)
| File | Tanggung Jawab |
| :--- | :--- |
| `Main.gd` | Entry point 3D (`scenes/Main.tscn`), manajemen match (timer, base HP, spawn peti/unit), 3 arena (`island`, `canyon`, `factory`), pencahayaan 2-titik cinematic, fog, kamera telefoto (`FOV 44°`), dan pemasangan layer shader lensa (`layer = 1`) di bawah HUD (`layer = 10`). |
| `Unit.gd` | Logika karakter pemain & AI (FSM: `COLLECT_CRATE`, `BUILD`, `ATTACK`), auto-aim assist, pemuatan `buddy.glb` / `bazooka.glb` / `mini_tank.glb`, animasi sendi prosedural (`LegL/R`, `ArmL/R`, `Head`, `Barrel` recoil), serta override material `TeamColor`, `Plate`, dan `Glow`. |
| `Terrain.gd` | Medan berkontur per peta: heightmap (bukit, danau, tepi gunung), mesh low-poly warna vertex, jalan berliku, kueri tinggi/air/lereng, jalur A* AI, sebar prop. Semua ukuran & posisi (arena, markas, air, radius datar) dibaca dari definisi peta, bukan konstanta. |
| `MapLoader.gd` | Memuat `res://maps/<id>.json`: daftar peta otomatis (`list_ids()`), nilai default, validasi, fallback ke `island`, util konversi warna/vektor. |
| `Crate.gd` | Fisika jatuh/lempar peti, pemuatan `crate.glb` & `crate_gold.glb`, efek rotasi + aura Golden Crate (`2× power` di pad + heal `+30 HP`). |
| `StackingPad.gd` | Pad 2×2 di tiap markas dengan sistem rakit berwaktu (*countdown* + 3D progress bar + hologram) & spawn objek 3D nyata di Pad: `1 = Pistol (5s)`, `2 = Bazooka (10s)`, `3 = Heavy Cannon + Buddy (15s)`, `4 = Mini Tank (20s)`. |
| `Projectile.gd` | Proyektil pistol, roket bazooka, dan peluru tank dengan *splash damage*, *shockwave ring*, serpihan *low-poly*, dan *camera shake*. |
| `TeamColors.gd` | Sumber tunggal palet 4 warna tim: **Biru** (`0`), Merah (`1`), Kuning (`2`), Hijau (`3`). Tiap palet punya `main`, `plate`, dan `glow`. |
| `Sfx.gd` | Generator audio prosedural WAV 16-bit tanpa file eksternal (seluruh SFX aksi + BGM retro loop + toggle mute terpisah). |

### UI, Lobi & Visual (`scripts/` & `shaders/`)
| File | Tanggung Jawab |
| :--- | :--- |
| `TouchControls.gd` | Root HUD layar sentuh (`PRESET_FULL_RECT`), multi-touch joystick kiri, 4 tombol aksi bulat berikon vektor (Tembak/Crosshair, Peti, Build/Palu, Ganti/Panah) yang mendukung multi-touch bersamaan dengan joystick, radar minimap lingkaran futuristik player-centered (dengan N/S/W/E, sonar sweep, grid bergerak, & arah pandang player) di kanan atas, serta container menu & layar akhir. |
| `LobbyMenu.gd` | Menu Beranda (pilih mode) & Lobi 2v2 ala CODM bergaya **Vector Cartoon Game** (outline tebal, bevel chunky). Menampilkan potret PNG transparan hasil render 3D `buddy.glb` (`assets/portraits/buddy_0..3.png`) via inner class `BuddyPortrait` (`TextureRect`) agar 100% tampil stabil & ringan di semua GPU Android `GL Compatibility`. Menyimpan array `_slots` ber-flag `is_ai` untuk persiapan multiplayer. |
| `modes/br/BrMode.gd` | Battle Royale mandiri (8 skuad x 4): fase terjun (pesawat → LOMPAT → jatuh bebas → parasut), peti senjata jatuh dari langit, 2 slot senjata, HUD HP skuad, zona badai bertahap dengan pusat berubah tiap fase (`_plan_zones`), peta besar dari `MapLoader.scale_for_br` + vegetasi MultiMesh. |
| `LauncherScreen.gd` | Layar pembuka dengan logo + bar loading serta overlay loading sebelum masuk arena. |
| `shaders/cinematic_lens.gdshader` | Post-processing **Clean Balanced Lens**: *clarity sharpen* ringan di tengah, blur tepi sangat tipis, kontras & saturasi natural tanpa *black crush* (agar warna gelap seperti Biru & peta Canyon tetap bersih nyaman di mata), serta *vignette* tipis. |

### Aset & Generator (`assets/` & `tools/`)
- `tools/make_buddy_glb.py`: Generator Python murni (jalan langsung di Termux tanpa Blender) untuk `assets/models/buddy.glb`.
  - **Kontrak penting dengan `Unit.gd`:** Harus selalu mempertahankan nama node sendi `Head`, `ArmL`, `ArmR`, `LegL`, `LegR` dan nama material `TeamColor` (cincin badan 360° + ikat kepala + sepatu/sarung tangan), `Plate` (sabuk/saku), `Glow` (ring pinggang & aksen neon).
- `tools/generate_blender_assets.py` + `.github/workflows/generate-models.yml`: Generator Blender (`bpy`) untuk `bazooka.glb`, `mini_tank.glb`, `crate.glb`, `crate_gold.glb`.
- `assets/icon_*.png` & `assets/boot_splash.png`: Ikon adaptif Android (menggunakan logo **THE CUP TIP**) dan splash screen.

---

## 2b. Sistem Peta (satu file per peta)
Setiap peta = satu file `maps/<id>.json`. Menambah peta cukup menambah file; kode tidak perlu diubah (lobi membaca daftar via `MapLoader.list_ids()`).

**Field (yang tidak ditulis memakai default di `MapLoader._defaults()`):**
| Kunci | Isi |
| :--- | :--- |
| `id`, `order` | id (sama dengan nama file) dan urutan di menu (kecil = awal) |
| `menu` | `name`, `desc`, `sky`, `ground` (kartu pilih arena) |
| `arena` | `half_x`, `half_z`, `cell` (ukuran & resolusi grid) |
| `water_y` | tinggi permukaan air |
| `bases`, `base_flat_r`, `base_blend_r` | 4 posisi markas `[x, z]`, radius area datar & transisi |
| `center` | `height`, `flat_r`, `blend_r` — dataran tengah (Golden Crate selalu di titik 0,0) |
| `terrain` | `seed`, `amp`, `freq`, `rim`, `land_h`, `flat_h`; opsional `terrace_step`/`terrace_amt` (undakan, amt 0..0.5), `clump` (0..1, pengelompokan prop) |
| `lakes` | `[cx, cz, rx, rz, kedalaman]` |
| `hills` | `[cx, cz, rx, rz, tinggi, kerataan 0..0.95, rotasi]` |
| `roads` | pasangan tim `[a, b]` yang dihubungkan jalan |
| `palette` | 12 warna: `g1 g2 sand rock high bed road roadedge plaza center water outer` |
| `environment` | `sky_top sky_hor sun_col sun_energy amb_col amb_energy fill_col fog_col grade_tint` |
| `props` | daftar jenis prop: `count`, `scale [min,maks]`, `coll [radius,tinggi]`, `height [min,maks]`, `height_ref` (`ground`/`water`), `max_slope`, `parts` (mesh `cyl`/`sph`/`box` + `off`, `colors`, `mat` `base`/`metal`/`beacon`) |

Warna = array `[r, g, b]` atau `[r, g, b, a]` bernilai 0..1.

**Menambah peta:** salin `maps/arctic.json` → `maps/<id_baru>.json`, ubah isinya, jalankan `python3 tools/validate_maps.py`. Selesai.

**Catatan teknis:**
- `export_presets.cfg` memakai `include_filter="maps/*.json"` agar JSON ikut masuk APK (tanpa ini peta hilang di build).
- Urutan `props` mempengaruhi hasil acak (seed = hash id peta); ubah urutan = tata letak prop berubah.
- Peta rusak ditolak `MapLoader.validate()` dan tidak tampil di menu; jika `island.json` sendiri rusak, game tidak bisa memuat arena.
- Tata letak adil: buat fitur untuk tim Utara lalu putar 90° untuk tiga tim lain (pola kincir). Bukit harus landai (kemiringan puncak ≤ ~1.0, selisih tinggi antar-sel < 2.4) agar dataran tinggi tidak terisolasi.
- Batasan yang masih tetap: titik tengah (0,0), 4 tim, dan pola jalan antar-markas berbasis indeks tim 0..3.

---

## 2c. Mode Ludo 3D (`modes/ludo/`)
- `LudoMode.gd` — logika giliran, dadu fisika, AI, kamera, **HUD** (kelas gambar internal: `LudoMinimap`, `GlassCircleBtn`, `LudoDraw`, `LudoAvatarBadge`, `LudoDiceIcon`, `LudoHudIcon`).
- `LudoBoardBuilder.gd` — bangun papan 3D, pion, dadu mesh, backdrop. `LudoCatalog.gd` — katalog papan/dadu + DLC JSON. `LudoLobby.gd` — sub-lobi.
- `boards/*.json` — definisi papan (tema, warna tim, backdrop, aturan).
- Desain HUD mengikuti gambar referensi Aa (kartu pemain avatar bulat + dadu warna tim, pill bintang/koin kanan atas, minimap, chat bubble biru, tombol ROLL bulat kanan bawah). `_refresh_hud()` satu-satunya tempat sinkron status kartu (giliran, bintang, dadu).

## 3. Keputusan Desain yang Sudah Disepakati
1. **Warna Tim Biru = Biru (`Color(0.09, 0.20, 0.50)`):** Jangan gunakan biru langit agar kontras dengan arena & mudah dibedakan.
2. **Identitas Kawan/Lawan 360°:** Karakter memakai cincin warna tim penuh melingkar di badan (`BodyRingMain` + `WaistGlowRing`) agar jelas dari segala sudut kamera.
3. **Kontrol Layar Sentuh:** Tombol aksi kanan bawah wajib **bulat berikon vektor tanpa teks** dan ditangani lewat `InputEventScreenTouch` per `touch_id` (bukan node `Button`) agar multi-touch mulus saat joystick aktif.
4. **Cinematic & Nyaman di Mata:** Hindari pencahayaan over-bright/silau; pertahankan 2-point lighting lembut, bayangan soft, dan shader lensa di layer 1 (di bawah HUD layer 10).
5. **Basecamp Tetap per Warna (Kompas):** Di semua peta (`maps/*.json`), slot markas tetap per warna: `0` Biru = **Utara (N)**, `1` Merah = **Timur (E)**, `2` Kuning = **Selatan (S)**, `3` Hijau = **Barat (W)**. `Main.base_xz(team_id)` memetakan lewat `base_slot(team_id)` = `team_color_idx[team_id]` sehingga pilihan warna pemain langsung menentukan lokasi basecamp-nya.
6. **Pratinjau Lobi:** Gunakan potret PNG pre-rendered dari model 3D asli `buddy.glb` (`tools/make_buddy_glb.py --portraits`) via `TextureRect`, bukan `SubViewport` (rawan kosong di Android GL Compatibility).

---

## 4. Rencana Tahap Berikutnya (Phase 7 & Phase 5 Lanjutan)
1. **Interaksi Lingkungan & Sistem Cover Taktis (Prioritas Utama)**
   - **Tembakan Tidak Tembus Objek (`Projectile.gd`, `Main.gd`, `Terrain.gd`):**
     - Setiap langkah gerak proyektil di `_physics_process` melakukan *physics raycast* (`PhysicsRayQueryParameters3D` dari posisi frame sebelumnya ke posisi baru) terhadap `StaticBody3D` (pohon, batu, kontainer, karung pasir) serta pengecekan tinggi `get_ground_height(x, z)` terhadap bukit.
     - Jika mengenai rintangan, peluru langsung berhenti & memicu `_spawn_hit_fx()` (plus splash damage bila bazooka/tank), sehingga pemain bisa benar-benar berlindung (*ngumpet*) di balik batu atau pohon.
     - Tambahkan *line-of-sight* sederhana di AI & auto-aim agar unit berusaha mengitari batu/pohon jika garis tembak terhalang.
   - **Mekanik Air & Tenggelam (`Unit.gd`, `Terrain.gd`):**
     - Hapus blokade dinding tak terlihat pada tepi danau di `Unit.gd` (`is_walkable` hanya memblokir tepi gunung/prop padat; navigasi A* AI tetap menghindari air agar bot tidak bunuh diri).
     - Saat `is_water_at(x, z)` bernilai `true`: kecepatan unit melambat (~50%), posisi Y badan diturunkan bertahap (efek tenggelam + efek riak/gelembung), dan menerima *drowning damage* berkala (mengurangi HP tiap ~0.6 detik serta penalti XP/skor saat sistem XP diaktifkan).
2. **NPC Arena & Spesialis Tim (Variasi Gameplay)**
   - **NPC Netral (`scripts/NeutralNpc.gd`):**
     - *Cargo Bot (Drone/Truk Kurir)*: berjalan menyusuri jalan utama membawa peti langka; menjatuhkan loot saat dihancurkan.
     - *Boss Bukit Tengah (Mega Welder)*: spawn berkala di `(0, 0)` menjaga Golden Crate; *last hit* berhadiah 2 Golden Crate + Shield tim.
     - *Scrap Thief*: robot kecil pencuri peti nganggur/Pad; menjatuhkan peti curian + Health Crate saat dilumpuhkan.
   - **NPC Spesialis Tim (`Unit.gd` / `StackingPad.gd`):**
     - *Medic Buddy* (heal area rekan), *Engineer Buddy* (repair HP markas & menaikkan bendera kembali), dan *Auto-Turret* statis penjaga markas.
3. **Multiplayer LAN (Wi-Fi Lokal — 2v2 / 1v1)**
   - Aktifkan `permissions/internet=true` di `export_presets.cfg`.
   - Tambahkan `ENetMultiplayerPeer` + UDP LAN broadcast discovery agar HP kedua bisa langsung melihat room di Lobi dan mengisi slot `is_ai = false` pada `LobbyMenu.gd`.
   - Sinkronisasi posisi unit, peti, *stacking pad*, proyektil, dan HP markas (host-authoritative).
4. **Mode Tambahan, Sistem XP & Progresi**
   - Sistem XP / Level pemain (termasuk penalti XP saat tenggelam/kalah) serta membuka mode **Battle Royale**, **Ranked**, dan **Turnamen** di menu Beranda (`LobbyMenu.gd`).
5. **Persiapan Rilis Google Play Store**
   - Tambah job build `.aab` signed di `.github/workflows/build-apk.yml` (menggunakan keystore rilis).
   - Siapkan aset *Store Listing* (feature graphic 1024×500 & screenshot gameplay).

---

## 4b. Kontrak Server Cloud ↔ Klien Game (Mabar & Ranking)
- **Mabar Relay (`server/mabar-worker/src/index.js` ↔ `scripts/MabarNet.gd`, `scripts/MabarSync.gd`, `scripts/Unit.gd`, `scripts/Projectile.gd`, `scripts/Main.gd`, `scripts/TouchControls.gd`):**
  - Endpoint `wss://mabar.nufat.id/room/<code>` menerima query `name`, `color`, `spectator`, `map`, `diff`, `role` (`coop`|`enemy`), dan `uid` (`RankingClient.player_id`).
  - Worker menyertakan `role` dan `uid` pada broadcast `roster`, melayani `ping`→`pong` (echo `ts`) untuk pengukuran RTT, serta mereset `roomMeta.inMatch = false` saat Host mengirim paket `t: "match_result"`.
  - **Pure Host-Authoritative 1:1 (`M9.19`):**
    - Host menjadi otoritas tunggal untuk HP, shield, tank, senjata, amunisi, kematian, respawn, HP markas, `team_alive`, & tembakan AI (`world` snapshot ~16.6 Hz + `ufire` dengan vektor arah `dx/dz`).
    - Guest hanya mengirim pose (`x, y, z, r`) via `state` (tidak pernah menimpa HP/senjata/amunisi di Host dan tidak pernah mengirim paket `died`); `Unit.take_damage()`, melee `action_fire()`, `Projectile.gd`, & `Main.damage_base()` menjadi visual-only di sisi Guest & Spectator.
    - Unit lokal Guest (`_my_nid`) menyinkronkan HP/shield/tank/senjata/amunisi lewat `Unit.apply_authoritative_local_state()`, mati hanya lewat `Unit.force_net_death()` saat Host mengirim `alive=0`, dan melakukan rekonsiliasi posisi bila drift > 6.5m.
    - `MabarNet.gd` menjalankan heartbeat `ping`/`pong` tiap 2 dtk + pelacakan umur snapshot `last_world_rx_ms` (`get_connection_health()`), ditampilkan di HUD atas tengah `TouchControls._net_pill` (`🟢 HOST/SYNC/SPEC · XXms`, `🟡`, `🔴 HOST LAG / KONEKSI TERPUTUS`).
    - **Pro Spectator Suite (`M9.20`, `MabarSync.gd`, `TouchControls.gd`, `Main.gd`):** paket `world` kini membawa `hn` (`host_active_nid`) sehingga Spectator otomatis bisa mengunci **POV Host** (`👑 POV Host`, ikut berganti saat Host *Switch Unit* / respawn), bar Spectator 2-baris aktif otomatis saat masuk sebagai Online Spectator, daftar unit diprioritaskan **HOST → GUEST → BOT** dengan label nama pemain & warna tim (`👑 HOST`, `🎮 <Nama>`, `🤖 BOT`), serta mode **Free-Cam / Overview Arena** (`🗺️ Free-Cam`) dengan pan 1-jari + pinch-to-zoom 2-jari / tombol `−`/`+` yang disinkronkan pula ke pusat radar.
  - Di Host, `MabarSync` melacak kill/death/base milik Host maupun Guest (menggunakan `unit._last_attacker_id`), lalu mengirim paket `match_result` di `_record_ranking_match`. Guest menerima hasil otoritatif lewat `Main.apply_authoritative_mabar_result()`; Spectator tidak pernah mencatat ranking.
- **Ranking Server (`server/ranking-vercel/api/*.js` ↔ `scripts/RankingClient.gd`, `scripts/MatchStats.gd`, `scripts/BuddyCosmetics.gd`, `scripts/WorkshopPage.gd`):**
  - Endpoint `https://thecuptip.nufat.id` (`/api/health`, `/api/bootstrap`, `/api/match`, `/api/leaderboard`, `/api/missions`, `/api/profile`, `/api/shop`, `/api/ads`) terhubung ke Turso.
  - **Onboarding Profil Acak Hibrida (`/api/bootstrap`, `PlayerProfile.gd`, `RankingClient.gd`, `LobbyMenu.gd`, `ProfilePage.gd`):**
    - Saat install pertama (`user://profile.cfg` belum ada), `PlayerProfile.ensure_initialized()` langsung (0 ms) mengacak gamertag lokal (`<=14` karakter), `avatar_id` (`av_01`..`av_50`), dan `frame_id` (6 bingkai neon) dengan flag `auto_generated = true` & `server_bootstrapped = false`.
    - Di background, `RankingClient._ready()` memanggil `POST /api/bootstrap` (`@faker-js/faker/locale/en`) yang mengecek keunikan nama di tabel `players` Turso, mempertahankan avatar/bingkai lokal saat boot pertama (agar tidak berkedip), membuat baris `season_ranks` awal (`100 RP`, `Rookie C`), lalu memancarkan `profile_bootstrapped` agar header `LobbyMenu.gd` & `ProfilePage.gd` langsung segar.
    - Di `ProfilePage.gd`, tombol **`🎲 ACAK`** langsung meroll fallback lokal + memanggil `POST /api/bootstrap` (`reroll: true`) untuk nama unik Faker + avatar & bingkai baru. Penyimpanan manual `set_player_name()` menonaktifkan `auto_generated` agar nama pilihan pemain tidak pernah tertimpa.
  - `match_history.match_id` bersifat `PRIMARY KEY` global; untuk Mabar, setiap klien membentuk `match_id` per pemain (`<mabar_token>:<player_id>`) agar semua pemain tercatat namun tetap idempoten saat retry.
  - `MatchStats.snapshot()` mengekstrak `placement` (`extra["placement"]` atau `extra["wave"]` pada Survival) dan `RankingClient.gd` meneruskannya ke `POST /api/match` bersama semua 16 mode (`VP_MODE_BASE`) serta pengali kesulitan tunggal (`diffMult`) yang selaras dengan `match.js` dan `_vp.js`.
  - **Victory Shop (`V4`):** `GET/POST /api/shop` (`_shop.js` + tabel `shop_items`, `player_inventory`, `player_loadout`) melayani katalog 16 item kosmetik (4 slot: `finish`, `hat`, `trail`, `celeb`), transaksi beli VP atomik & idempoten (`player_vp.vp_spent`), dan simpan loadout. Klien menampilkan Bengkel di `WorkshopPage.gd` (pratinjau vektor 2D aman GL Compatibility via tombol `🛠️ SHOP` di `LobbyMenu.gd`) dan menerapkan kosmetik 3D secara langsung lewat `BuddyCosmetics.gd` di `Unit.gd` serta `VictoryShowcase.gd`.
  - **UI Rank, Battle Pass, Shop & Leaderboard Futuristik (`CyberPageKit.gd`, `SeasonProgressPage.gd`, `MissionsPage.gd`, `RankingPanel.gd`, `WorkshopPage.gd`, `LobbyMenu.gd`):**
    - 7 Emblem Rank transparan 256×256 (`assets/ranks/rank_0.png`..`rank_6.png`, diekstrak bersih via `tools/extract_rank_emblems.py` — flood-fill interior solid + unpremultiplied glow tanpa nameplate/halo; fallback prosedural `tools/gen_rank_emblems.py`, tercakup di `include_filter` `export_presets.cfg`).
    - Seluruh halaman overlay di `LobbyMenu.gd` memakai backdrop stadion siberpunk `assets/submenu_bg.jpg`, header pita heksagon ganda `LobbyKit.ModeBanner` + huruf miring `LobbyKit.slant`, panel kaca semi-transparan ber-glow & siku HUD sudut (`CyberPageKit.CyberGlassPanel`), `CyberPageKit.RankEmblemWidget` bercincin radar berputar, serta `CyberPageKit.cyber_bar`.
  - **Startup Loading Sync & Local Disk Cache (`LauncherScreen.gd`, `RankingClient.gd`, `DlcManager.gd`, `SponsorAds.gd`, `LobbyMenu.gd`, `MissionsPage.gd`):**
    - Saat game dibuka (`LauncherScreen.begin_boot()`), layar loading menjalankan sinkronisasi paralel ke server cloud (`https://thecuptip.nufat.id` + `https://dev.bungtemin.net/api/drive/*`) dan menyimpan seluruh snapshot ke cache disk lokal (`user://ranking_state.json`, `user://dlc/`, & `user://ads_cache/`) sebelum masuk lobi (minimum 1.8 dtk, batas timeout aman 8.0 dtk, HTTP timeout 8 dtk agar startup offline tidak pernah macet):
      1. **Leaderboard, Ranking, Season, Stats & Rivals** (`RankingClient.fetch_leaderboard(25)`): menyimpan `cached_leaderboard`, `active_season`, `active_season_title`, `season_ends_at`, `rank_points`, `tier`, `local_xp` (penggerak level Battle Pass), `local_wins`, `local_matches`, `vp_total`, `streak`, `best_streak`, serta `rivals_local`.
      2. **Battle Pass & Misi Harian** (`RankingClient.fetch_missions()`): menyimpan `daily_missions`, `day_key_wib`, dan masa aktif season.
      3. **Victory Shop & Loadout** (`RankingClient.fetch_shop()`): menyimpan `vp_total`, `shop_catalog`, `owned_cosmetics`, dan `equipped_cosmetics`.
      4. **Sistem DLC Hybrid (`DlcManager.gd`, `server/ranking-vercel/api/dlc.js`, `MapLoader.gd`, `UiTheme.gd`, `SubLobbyWidgets.gd`):**
         - Manifest endpoint `GET/POST /api/dlc` (tabel Turso `dlc_packages` + kartu **Manajemen DLC** di Admin Panel `index.html`).
         - Mendukung 4 tipe (`map`, `cosmetic`, `pck`, `config`) dengan flag `required=1` (otomatis diunduh saat startup loading) dan `required=0` (siap diunduh on-demand via `DlcManager.download_package()`).
         - Setiap unduhan memakai file `.tmp` + verifikasi SHA-256 (opsional) + validasi JSON peta (`MapLoader.validate_json_text`) + rename atomik ke `user://dlc/{maps,cosmetics,pcks,config}/`.
         - Paket `.pck` yang terpasang otomatis di-mount lewat `ProjectSettings.load_resource_pack(..., false)` saat startup offline maupun sesudah diunduh.
         - `MapLoader` memindai `res://maps` dan `user://dlc/maps` (DLC bisa menambah map baru maupun menimpa map lama), `UiTheme._load_map_tex()` memuat thumbnail `user://dlc/maps/<id>.img`, dan `SubLobbyWidgets.MapCarousel` otomatis menyegarkan daftar arena saat `DlcManager.dlc_updated` terpancar.
      5. **Banner Sponsor Ads** (`SponsorAds.gd`): menyimpan manifest (`ads_manifest.json`) + file gambar (`<id>.img`) ke `user://ads_cache/`.
    - `LobbyMenu.gd` & `MissionsPage.gd` terhubung langsung ke sinyal `leaderboard_loaded`, `missions_loaded`, dan `shop_loaded` sehingga badge misi, level Battle Pass, rank, dan lobi langsung ter-refresh begitu sinkronisasi startup selesai (dan langsung menampilkan cache lokal 0 ms saat offline).
  - **Offline-First DLC Unlock, Battle Pass, Cup Racing Catalog & Street Runner (`v1.3.82+`–`R9`):**
    - **Offline-First Progression (`RankingClient.gd`, `DlcManager.gd`):** klaim misi harian, hadiah DLC (`gifted_dlcs`), pembelian Shop VP (`dlc_*` & kosmetik), dan gerbang buka DLC (`free`, `shop`, `timed`, `battlepass`, `mission`) bekerja penuh secara lokal saat offline dengan merge inventaris aman saat kembali online; crash freed-`Node3D` di `MabarSync.gd` diperbaiki (10 titik lookup untyped).
    - **Cup Racing Independent Catalog (`modes/racing/RacingCatalog.gd`, `RacingLobby.gd`, `RaceTrack.gd`, `KartRacer.gd`, `RaceMode.gd`):** sirkuit Racing (`island`, `canyon`, `factory`, `arctic` + `user://dlc/tracks/*.json` dengan `kind: "track"`) terpisah total dari arena TDM `MapLoader` (DLC arena seperti `sakura_shrine` tidak muncul di Racing). Mendukung unlock 9 kelas mobil + 4 aksesori 3D (`acc_gt_wing`, `acc_neon_glow`, `acc_gold_rims`, `acc_twin_turbo`), aurora borealis shader di `arctic` (`R7b-3`), serta AI 3D adaptif (`look_ahead` proporsional `SAMPLES`, clamp jalur ke `track.widths`, & `slope_mult` di tanjakan/turunan).
    - **Mode Street Runner (`modes/racing/StreetRunMode.gd`, `R8`/`R9`):** sub-mode endless 3-jalur (toggle `GP CIRCUIT / STREET RUNNER` di `RacingLobby.gd`), chunk 60 m di-stream + auto-free, pooling shared mesh (`_unit_box`, `_coin_cyl`, `_nitro_cyl`) & 6 shared traffic materials (`_traffic_mats`) untuk stabilitas FPS mobile, rekor lokal `user://street_run.json`, dan progresi VP/XP ke `RankingClient`.
    - **Cup Ball Independent Catalog & DLC Stadium (`modes/cupball/BallCatalog.gd`, `CupBallLobby.gd`, `CupBallMode.gd`, `DlcManager.gd`, `UiTheme.gd`, `RankingClient.gd`, `api/dlc.js`):** stadion Cup Ball (`island`, `canyon`, `factory`, `arctic` + `user://dlc/stadiums/*.json` dengan `kind: "stadium"`) terpisah total dari arena TDM `MapLoader`. Mendukung tekstur lapangan prosedural untuk DLC stadium, 6 tekstur bola 3D (`ball_classic`, `ball_gold`, `ball_cyber`, `ball_magma`, `ball_frost`, `ball_galaxy`), dan 5 selebrasi gol (`celeb_classic`, `celeb_weldstorm`, `celeb_cyberneon`, `celeb_royal`, `celeb_lightning`) yang bisa di-lock/unlock lewat Free, Shop VP (`cb_ball_*`/`cb_celeb_*`), Battle Pass Level, dan Gift Misi Harian secara Offline-First.
    - **Single Source of Truth Level/Rank & Unifikasi Mata Uang VP/RP (`PlayerProfile.gd`, `RankingClient.gd`, `LobbyMenu.gd`, `ProfilePage.gd`, `LobbyKit.gd`):** `PlayerProfile.level()`, `rank_title()`, `vp_total()`, dan `rank_points()` kini langsung membaca dari `RankingClient` sehingga Level & Rank di Lobi Utama, Profil, Sub-Lobi, Battle Pass, Leaderboard, dan Shop selalu 100% identik; Koin/Permata pajangan di header Lobi & Profil diganti menjadi **VP** (hadiah iklan sponsor langsung menambah VP) dan **RP** (langsung membuka Ranking).
    - **Mabar TDM Auto-AI Handover & Live Room Count (`MabarSync.gd`, `MabarNet.gd`, `TdmLobby.gd`):** saat Guest keluar/terputus di tengah match (atau diam tanpa paket pose >8 dtk), Host otomatis mengembalikan unit Guest ke AI (`is_remote_player = false`, `remote_peer_id = 0`) + menampilkan banner peringatan & indikator HUD `HOST · 1P (AI)`; daftar room terbuka di Lobi Mabar auto-refresh tiap 4 dtk & saat roster berubah agar jumlah pemain selalu live.
    - **Sistem 100 Akun AI Ranked (Faker), Server Random 3-AI Matchmaking & Progres Rank Dinamis (`R10`, `server/ranking-vercel/api/_ai_accounts.js`, `leaderboard.js`, `match.js`, `tools/gen_ai_accounts.mjs`, `AiAccountsCatalog.gd`, `RankingClient.gd`, `Main.gd`, `Unit.gd`, `TouchControls.gd`, `RankingPanel.gd`):** **100 akun AI permanen** (`ai-bot-001`..`ai-bot-100`) digenerate deterministik dengan `@faker-js/faker` (`seed 20261202`) memakai gaya gamertag, avatar, & bingkai yang 100% identik dengan pemain asli (`bootstrap.js`), di-seed cepat secara batch (25 baris/query, `INSERT OR IGNORE`) ke Turso dan diekspor identik ke `scripts/AiAccountsCatalog.gd` + `user://ranking_state.json` (offline-first). Endpoint `GET /api/match?player_id=...&count=3` (tanpa menambah jumlah fungsi Vercel — tetap 12 endpoint) memilih 3 lawan AI secara acak dari 100 akun live di Turso (`pickRandomServerAiOpponents`) dan di-prefetch oleh `RankingClient.request_matchmaking_ai(3)` saat startup & tiap selesai match (0ms saat menekan START, fallback lokal bila offline). Setiap selesai match (`POST /api/match` & offline), RP/XP/tier ke-3 AI peserta diperbarui bersamaan dengan simulasi match AI-vs-AI di background (`simulateBackgroundAiMatches`: 3 match = 12 AI di server, 2 match = 8 AI saat offline) plus auto-tick ber-cooldown 3 menit di `GET /api/leaderboard` (`maybeTickDynamicAiRanks`) agar tangga peringkat Top 100 terus bergerak dinamis. Layar akhir menampilkan klasemen & perubahan RP 4 tim (`TouchControls._end_standings_box`), pill HUD atas menampilkan gamertag alami, dan Leaderboard (`RankingPanel.gd`) menampilkan indikator pergerakan peringkat `▲+N` / `▼N`.
    - **Google Sign-In Android UI-Thread + Fallback & Tombol Ikonik Besar (`G2`, `CupTipGoogleSignIn.java`, `GoogleAuth.gd`, `ProfilePage.gd`):** `CredentialManager.getCredentialAsync()` dijalankan di `activity.runOnUiThread()` dengan `CancellationSignal = null`, fallback otomatis 1x ke `GetGoogleIdOption` bila `GetSignInWithGoogleOption` gagal bukan karena batal user (seperti `[16] Account reauth failed`), serta menampilkan pesan error diagnostik sebenarnya tanpa menyembunyikannya di balik `"Login dibatalkan."`; UI Profil memakai `GoogleSignInBtn` lebar penuh tinggi `58px` berlogo vektor **"G" 4-warna resmi Google**.
    - **Sinkronisasi Penuh Mode Ludo dengan 3D Ludo, Optimasi Ukuran APK, & Shop Music DLC BGM (`modes/ludo/*`, `scripts/PawnCatalog.gd`, `ToonKit.gd`, `ToonStyle.gd`, `ToonSkin.gd`, `LudoNet.gd`, `DlcManager.gd`, `Sfx.gd`, `WorkshopPage.gd`, `project.godot`, `export_presets.cfg`):** Mode Ludo di The Cup Tip disamakan dengan `~/3d-ludo` mencakup 21 papan 3D (`modes/ludo/boards/*.json`), seluruh varian gameplay (`classic`, `powerup`, `reverse`, `meteor`, `skill_card`, `king_crown`), local PvP 1 HP, Mabar online (termasuk emote & sinkron skin/mode), pion 3D khusus karakter **Buddy The Cup Tip** (`classic_buddy` beda warna 4 tim; 6 `.glb` pion non-CupTip di `assets/pawns/` dihapus), pemilih papan Ludo langsung di `LudoLobby.gd` (bar `◀ ▶` + Popup Grid semua 21 map bawaan & DLC + sinkron Mabar `ludo_board_lobby`), bendera & dadu (`assets/ludo/flags/`, `assets/ludo/dice/`), serta emote & VFX (`LudoEmoteCatalog.gd`, `LudoVfx.gd`). Integrasi Analytics diarahkan aman ke `/root/Analytics` dan SFX ke `Main._sfx` (`_get_sfx_node()`). Ukuran aset dipangkas **48 MB → 16 MB** lewat kompresi BGM 64 kbps, optimasi PNG/JPG, penghapusan aset duplikat, `[importer_defaults]` Lossy WebP 0.78 di `project.godot`, dan `exclude_filter` di `export_presets.cfg`. Seluruh katalog **DLC Common Ludo** (`kind == "bgm"`, `"dice"`, `"flag"`, `"ludo"` dari `/api/dlc?game=ludo3d`; `pawn` tetap eksklusif The Cup Tip universe) otomatis ditarik oleh `DlcManager.gd` (BGM on-demand di Shop Music DLC; papan `ludo`, `dice`, & `flag` ringan otomatis di-sync ke `user://dlc/` dengan dedup thumbnail), BGM diputar + dikelola playlist-nya oleh `Sfx.gd` & tampil di tab **MUSIK** (`WorkshopPage.gd`) sebagai **Shop Music** The Cup Tip, sedangkan dadu di gameplay `LudoMode.gd` diacak otomatis tiap match dari koleksi dadu yang tersedia.

---

## 5. Aturan Kerja Lintas Sesi
- **Sebelum mulai coding:** Baca `PLAN.md` dan `TODO.md` untuk memastikan konteks & kontrak file terbaru.
- **Setelah selesai tugas:** Selalu perbarui checklist di `TODO.md` dan catat perubahan arsitektur / versi terbaru di `PLAN.md` sebelum commit.
- **Setelah mengubah/menambah peta:** jalankan `python3 tools/validate_maps.py` sebelum commit.
