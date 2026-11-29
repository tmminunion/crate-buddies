# Arsitektur Modular Mode Game (`modes/`)

Setiap mode game dikerjakan di folder sendiri agar beberapa agent AI dapat mengembangkan mode berbeda secara paralel tanpa bentrok (*merge conflict*) di `Main.gd` atau `LobbyMenu.gd`.

## Pembagian Folder
- `modes/tdm/` — **Team Deathmatch (4v4v4v4)**: `TdmLobby.gd` (+ opsional `TdmMode.gd` ke depan)
- `modes/br/` — **Battle Royale (16 Pemain)**: `BrLobby.gd` (+ opsional `BrMode.gd` / `StormZone.gd`)
- `modes/racing/` — **Cup Racing (CTR Arcade)**: `RacingLobby.gd`, `RaceMode.gd`, `RaceTrack.gd`, `KartRacer.gd`
- `modes/ranked/` — **Ranked Arena** (siap diisi agent Ranked)
- `modes/tournament/` — **Turnamen Cup** (siap diisi agent Turnamen)

## Kontrak Interface
1. **Lobby Script (`*Lobby.gd` extends `VBoxContainer`)**:
   - Sinyal wajib:
     - `signal back_requested`
     - `signal state_changed(state: Dictionary)` — berisi `{map, diff, pc, ec}` saat user mengubah pilihan
     - `signal start_mode_requested(mode_id: String, options: Dictionary)`
   - Metode wajib:
     - `func sync_state(state: Dictionary) -> void` — menyinkronkan `{map, diff, pc, ec}`
2. **Game Script (`*Mode.gd` extends `Node3D`, opsional)**:
   - Sinyal wajib:
     - `signal exit_requested`
     - `signal restart_requested`
   - Metode wajib:
     - `func start_mode(cfg: Dictionary) -> void` — menerima `{map, difficulty, player_color, enemy_color, options, sfx_owner}`
3. **Registrasi**:
   - Daftarkan atau aktifkan 1 baris pada `scripts/ModeRegistry.gd` (`open: true`, `lobby_script`, `game_script`).
