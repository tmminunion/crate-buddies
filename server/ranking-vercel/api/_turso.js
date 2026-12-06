import crypto from "node:crypto";
import { verifyAdminSession } from "./_admin_session.js";
import { KNOWN_GAMES, TARGET_GAMES_MIGRATIONS, gameExplicit, gameWhere, matchesGame } from "./_game.js";

const DEFAULT_DAILY_TEMPLATES = [
  // ---- CORE (selalu ada setiap hari) ----
  { mission_id: "win_any",      title: "Menangkan 1 Pertandingan di Mode Apa Saja", metric: "wins",       mode_filter: "",         slot_group: "core",      target: 1, reward_xp: 60, reward_rp: 20, is_active: 1 },

  // ---- COMBAT / OBJEKTIF (rotasi 1 per hari) ----
  { mission_id: "destroy_obj",  title: "Hancurkan 2 Markas atau 1 Boss Tengah",     metric: "objectives", mode_filter: "",         slot_group: "combat",    target: 2, reward_xp: 75, reward_rp: 25, is_active: 1 },
  { mission_id: "elim_rivals",  title: "Kalahkan 4 Unit Lawan",                     metric: "kills",      mode_filter: "",         slot_group: "combat",    target: 4, reward_xp: 55, reward_rp: 18, is_active: 1 },
  { mission_id: "play_any_3",   title: "Mainkan 3 Pertandingan di Mode Apa Saja",   metric: "matches",    mode_filter: "",         slot_group: "combat",    target: 3, reward_xp: 70, reward_rp: 22, is_active: 1 },
  { mission_id: "elim_pro",     title: "Kalahkan 8 Unit Lawan Hari Ini",            metric: "kills",      mode_filter: "",         slot_group: "combat",    target: 8, reward_xp: 85, reward_rp: 28, is_active: 1 },

  // ---- MAINKAN MODE (rotasi 2 mode berbeda tiap hari, mencakup semua 15 mode) ----
  { mission_id: "play_tdm",      title: "Mainkan 1x Team Deathmatch",               metric: "matches",    mode_filter: "tdm",      slot_group: "play_mode", target: 1, reward_xp: 45, reward_rp: 15, is_active: 1 },
  { mission_id: "play_bomb",     title: "Mainkan 1x Bomb Mode",                     metric: "matches",    mode_filter: "bomb",     slot_group: "play_mode", target: 1, reward_xp: 45, reward_rp: 15, is_active: 1 },
  { mission_id: "play_flags",    title: "Mainkan 1x Flags Battle",                  metric: "matches",    mode_filter: "flags",    slot_group: "play_mode", target: 1, reward_xp: 45, reward_rp: 15, is_active: 1 },
  { mission_id: "play_kill",     title: "Mainkan 1x Kill Mode",                     metric: "matches",    mode_filter: "kill",     slot_group: "play_mode", target: 1, reward_xp: 45, reward_rp: 15, is_active: 1 },
  { mission_id: "play_fortress", title: "Mainkan 1x Fortress Siege",                metric: "matches",    mode_filter: "fortress", slot_group: "play_mode", target: 1, reward_xp: 50, reward_rp: 16, is_active: 1 },
  { mission_id: "play_koth",     title: "Mainkan 1x King of the Hill",              metric: "matches",    mode_filter: "koth",     slot_group: "play_mode", target: 1, reward_xp: 45, reward_rp: 15, is_active: 1 },
  { mission_id: "play_zombie",   title: "Mainkan 1x Zombie Survival",               metric: "matches",    mode_filter: "zombie",   slot_group: "play_mode", target: 1, reward_xp: 50, reward_rp: 16, is_active: 1 },
  { mission_id: "play_bossraid", title: "Mainkan 1x Boss Raid",                     metric: "matches",    mode_filter: "bossraid", slot_group: "play_mode", target: 1, reward_xp: 55, reward_rp: 18, is_active: 1 },
  { mission_id: "play_tank",     title: "Mainkan 1x Tank War",                      metric: "matches",    mode_filter: "tank",     slot_group: "play_mode", target: 1, reward_xp: 50, reward_rp: 16, is_active: 1 },
  { mission_id: "play_br",       title: "Mainkan 1x Battle Royale",                 metric: "matches",    mode_filter: "br",       slot_group: "play_mode", target: 1, reward_xp: 55, reward_rp: 18, is_active: 1 },
  { mission_id: "play_racing",   title: "Mainkan 1x Cup Racing",                    metric: "matches",    mode_filter: "racing",   slot_group: "play_mode", target: 1, reward_xp: 50, reward_rp: 16, is_active: 1 },
  { mission_id: "play_survival", title: "Mainkan 1x Survival Wave",                 metric: "matches",    mode_filter: "survival", slot_group: "play_mode", target: 1, reward_xp: 55, reward_rp: 18, is_active: 1 },
  { mission_id: "play_cupball",  title: "Mainkan 1x Cup Ball",                      metric: "matches",    mode_filter: "cupball",  slot_group: "play_mode", target: 1, reward_xp: 50, reward_rp: 16, is_active: 1 },
  { mission_id: "play_ludo",     title: "Mainkan 1x Ludo 3D",                       metric: "matches",    mode_filter: "ludo",     slot_group: "play_mode", target: 1, reward_xp: 50, reward_rp: 16, is_active: 1 },

  // ---- MENANGKAN MODE (rotasi 1 mode tiap hari, mencakup semua 15 mode) ----
  { mission_id: "win_tdm",       title: "Menangkan 1x Team Deathmatch",             metric: "wins",       mode_filter: "tdm",      slot_group: "win_mode",  target: 1, reward_xp: 75, reward_rp: 25, is_active: 1 },
  { mission_id: "win_bomb",      title: "Menangkan 1x Bomb Mode",                   metric: "wins",       mode_filter: "bomb",     slot_group: "win_mode",  target: 1, reward_xp: 80, reward_rp: 26, is_active: 1 },
  { mission_id: "win_flags",     title: "Menangkan 1x Flags Battle",                metric: "wins",       mode_filter: "flags",    slot_group: "win_mode",  target: 1, reward_xp: 80, reward_rp: 26, is_active: 1 },
  { mission_id: "win_kill",      title: "Menangkan 1x Kill Mode",                   metric: "wins",       mode_filter: "kill",     slot_group: "win_mode",  target: 1, reward_xp: 75, reward_rp: 25, is_active: 1 },
  { mission_id: "win_fortress",  title: "Menangkan 1x Fortress Siege",              metric: "wins",       mode_filter: "fortress", slot_group: "win_mode",  target: 1, reward_xp: 85, reward_rp: 28, is_active: 1 },
  { mission_id: "win_koth",      title: "Menangkan 1x King of the Hill",            metric: "wins",       mode_filter: "koth",     slot_group: "win_mode",  target: 1, reward_xp: 80, reward_rp: 26, is_active: 1 },
  { mission_id: "win_zombie",    title: "Menangkan 1x Zombie Survival",             metric: "wins",       mode_filter: "zombie",   slot_group: "win_mode",  target: 1, reward_xp: 85, reward_rp: 28, is_active: 1 },
  { mission_id: "win_bossraid",  title: "Menangkan 1x Boss Raid",                   metric: "wins",       mode_filter: "bossraid", slot_group: "win_mode",  target: 1, reward_xp: 90, reward_rp: 30, is_active: 1 },
  { mission_id: "win_tank",      title: "Menangkan 1x Tank War",                    metric: "wins",       mode_filter: "tank",     slot_group: "win_mode",  target: 1, reward_xp: 85, reward_rp: 28, is_active: 1 },
  { mission_id: "win_br",        title: "Menangkan 1x Battle Royale",               metric: "wins",       mode_filter: "br",       slot_group: "win_mode",  target: 1, reward_xp: 95, reward_rp: 32, is_active: 1 },
  { mission_id: "win_racing",    title: "Menangkan 1x Cup Racing (Podium 1)",       metric: "wins",       mode_filter: "racing",   slot_group: "win_mode",  target: 1, reward_xp: 85, reward_rp: 28, is_active: 1 },
  { mission_id: "win_survival",  title: "Menangkan 1x Survival Wave",               metric: "wins",       mode_filter: "survival", slot_group: "win_mode",  target: 1, reward_xp: 90, reward_rp: 30, is_active: 1 },
  { mission_id: "win_cupball",   title: "Menangkan 1x Cup Ball",                    metric: "wins",       mode_filter: "cupball",  slot_group: "win_mode",  target: 1, reward_xp: 85, reward_rp: 28, is_active: 1 },
  { mission_id: "win_ludo",      title: "Menangkan 1x Ludo 3D",                     metric: "wins",       mode_filter: "ludo",     slot_group: "win_mode",  target: 1, reward_xp: 85, reward_rp: 28, is_active: 1 },

  // ---- TANTANGAN SPESIFIK GAMEPLAY (rotasi 2 per hari: cetak gol, podium balap, rebut bendera, hancurkan tank, dll) ----
  { mission_id: "cupball_goals_3",  title: "Cup Ball: Cetak 3 Gol",                         metric: "objectives",  mode_filter: "cupball",  slot_group: "mode_challenge", target: 3, reward_xp: 80,  reward_rp: 26, is_active: 1 },
  { mission_id: "cupball_wins_2",   title: "Cup Ball: Menangkan 2 Pertandingan",            metric: "wins",        mode_filter: "cupball",  slot_group: "mode_challenge", target: 2, reward_xp: 95,  reward_rp: 30, is_active: 1 },
  { mission_id: "racing_podium_2",  title: "Cup Racing: Finis Podium (Top 3) 2x",           metric: "podium_top3", mode_filter: "racing",   slot_group: "mode_challenge", target: 2, reward_xp: 85,  reward_rp: 28, is_active: 1 },
  { mission_id: "racing_wins_2",    title: "Cup Racing: Juara 1 Sebanyak 2x",               metric: "wins",        mode_filter: "racing",   slot_group: "mode_challenge", target: 2, reward_xp: 100, reward_rp: 34, is_active: 1 },
  { mission_id: "br_top3",          title: "Battle Royale: Tembus Top 3",                   metric: "podium_top3", mode_filter: "br",       slot_group: "mode_challenge", target: 1, reward_xp: 80,  reward_rp: 26, is_active: 1 },
  { mission_id: "br_kills_3",       title: "Battle Royale: Eliminasi 3 Lawan",              metric: "kills",       mode_filter: "br",       slot_group: "mode_challenge", target: 3, reward_xp: 85,  reward_rp: 28, is_active: 1 },
  { mission_id: "survival_wave_5",  title: "Survival Wave: Tembus 5 Wave",                  metric: "objectives",  mode_filter: "survival", slot_group: "mode_challenge", target: 5, reward_xp: 85,  reward_rp: 28, is_active: 1 },
  { mission_id: "flags_cap_3",      title: "Flags Battle: Rebut 3 Bendera",                 metric: "objectives",  mode_filter: "flags",    slot_group: "mode_challenge", target: 3, reward_xp: 80,  reward_rp: 26, is_active: 1 },
  { mission_id: "bomb_obj_2",       title: "Bomb Mode: Pasang/Ledakkan 2 Bom",              metric: "objectives",  mode_filter: "bomb",     slot_group: "mode_challenge", target: 2, reward_xp: 80,  reward_rp: 26, is_active: 1 },
  { mission_id: "fortress_ban_3",   title: "Fortress Siege: Kuasai 3 Benteng",              metric: "objectives",  mode_filter: "fortress", slot_group: "mode_challenge", target: 3, reward_xp: 85,  reward_rp: 28, is_active: 1 },
  { mission_id: "tank_destroy_4",   title: "Tank War: Hancurkan 4 Tank Lawan",              metric: "objectives",  mode_filter: "tank",     slot_group: "mode_challenge", target: 4, reward_xp: 85,  reward_rp: 28, is_active: 1 },
  { mission_id: "bossraid_slay_1",  title: "Boss Raid: Tumbangkan 1 Boss Raksasa",          metric: "bosses",      mode_filter: "bossraid", slot_group: "mode_challenge", target: 1, reward_xp: 90,  reward_rp: 30, is_active: 1 },
  { mission_id: "koth_zone_6",      title: "King of the Hill: Kuasai Zona Bukit (60%+)",    metric: "objectives",  mode_filter: "koth",     slot_group: "mode_challenge", target: 6, reward_xp: 80,  reward_rp: 26, is_active: 1 },
  { mission_id: "kill_elim_5",      title: "Kill Mode: Cetak 5 Eliminasi",                  metric: "kills",       mode_filter: "kill",     slot_group: "mode_challenge", target: 5, reward_xp: 80,  reward_rp: 26, is_active: 1 },
  { mission_id: "tdm_bases_2",      title: "Team Deathmatch: Hancurkan 2 Markas Lawan",     metric: "bases",       mode_filter: "tdm",      slot_group: "mode_challenge", target: 2, reward_xp: 85,  reward_rp: 28, is_active: 1 },
  { mission_id: "zombie_kills_5",   title: "Zombie Survival: Kalahkan 5 Zombie / Lawan",    metric: "kills",       mode_filter: "zombie",   slot_group: "mode_challenge", target: 5, reward_xp: 80,  reward_rp: 26, is_active: 1 },
  { mission_id: "ludo_capture_3",   title: "Ludo 3D: Makan 3 Pion Lawan",                   metric: "kills",       mode_filter: "ludo",     slot_group: "mode_challenge", target: 3, reward_xp: 80,  reward_rp: 26, is_active: 1 },
  { mission_id: "ludo_finish_4",    title: "Ludo 3D: Bawa 4 Pion Finish",                   metric: "objectives",  mode_filter: "ludo",     slot_group: "mode_challenge", target: 4, reward_xp: 85,  reward_rp: 28, is_active: 1 },
];

export function getDayKeyWib(date = new Date()) {
  const wib = new Date(date.getTime() + 7 * 60 * 60 * 1000);
  return wib.toISOString().slice(0, 10);
}

export { computeTier, computeLevelFromXp } from "./_tier.js";

function toTursoUrl(rawUrl) {
  if (!rawUrl) return "";
  if (rawUrl.startsWith("libsql://")) {
    return "https://" + rawUrl.slice("libsql://".length);
  }
  return rawUrl.replace(/\/$/, "");
}

function encodeArg(val) {
  if (val === null || val === undefined) {
    return { type: "null", value: null };
  }
  if (typeof val === "number" && Number.isInteger(val)) {
    return { type: "integer", value: String(val) };
  }
  if (typeof val === "number") {
    return { type: "float", value: val };
  }
  return { type: "text", value: String(val) };
}

function decodeRow(cols, row) {
  const obj = {};
  cols.forEach((col, idx) => {
    const cell = row[idx];
    if (!cell || cell.type === "null") {
      obj[col.name] = null;
    } else if (cell.type === "integer") {
      obj[col.name] = Number(cell.value);
    } else if (cell.type === "float") {
      obj[col.name] = Number(cell.value);
    } else {
      obj[col.name] = cell.value;
    }
  });
  return obj;
}

const SCHEMA_STATEMENTS = [
  `CREATE TABLE IF NOT EXISTS players (player_id TEXT PRIMARY KEY, nickname TEXT NOT NULL, avatar_color INTEGER NOT NULL DEFAULT 0, avatar_id TEXT NOT NULL DEFAULT 'av_01', frame_id TEXT NOT NULL DEFAULT 'cyan', total_xp INTEGER NOT NULL DEFAULT 0, lifetime_wins INTEGER NOT NULL DEFAULT 0, lifetime_matches INTEGER NOT NULL DEFAULT 0, updated_at TEXT NOT NULL)`,
  `CREATE TABLE IF NOT EXISTS seasons (season_id TEXT PRIMARY KEY, title TEXT NOT NULL, starts_at TEXT NOT NULL, ends_at TEXT NOT NULL, is_active INTEGER NOT NULL DEFAULT 0)`,
  `CREATE TABLE IF NOT EXISTS season_ranks (season_id TEXT NOT NULL, player_id TEXT NOT NULL, rank_points INTEGER NOT NULL DEFAULT 100, tier TEXT NOT NULL DEFAULT 'Rookie C', wins INTEGER NOT NULL DEFAULT 0, matches_played INTEGER NOT NULL DEFAULT 0, updated_at TEXT NOT NULL, PRIMARY KEY (season_id, player_id))`,
  `CREATE INDEX IF NOT EXISTS idx_season_ranks_points ON season_ranks (season_id, rank_points DESC, wins DESC)`,
  `CREATE TABLE IF NOT EXISTS player_rivals (player_id TEXT NOT NULL, opponent_id TEXT NOT NULL, opponent_name TEXT NOT NULL DEFAULT 'Rival', wins INTEGER NOT NULL DEFAULT 0, losses INTEGER NOT NULL DEFAULT 0, kills_on_opp INTEGER NOT NULL DEFAULT 0, deaths_by_opp INTEGER NOT NULL DEFAULT 0, last_match_at TEXT NOT NULL, PRIMARY KEY (player_id, opponent_id))`,
  `CREATE TABLE IF NOT EXISTS mission_templates (mission_id TEXT PRIMARY KEY, title TEXT NOT NULL, metric TEXT NOT NULL DEFAULT 'wins', mode_filter TEXT NOT NULL DEFAULT '', slot_group TEXT NOT NULL DEFAULT 'general', target INTEGER NOT NULL DEFAULT 1, reward_xp INTEGER NOT NULL DEFAULT 60, reward_rp INTEGER NOT NULL DEFAULT 20, is_active INTEGER NOT NULL DEFAULT 1, updated_at TEXT NOT NULL)`,
  `CREATE TABLE IF NOT EXISTS player_daily_missions (day_key TEXT NOT NULL, player_id TEXT NOT NULL, mission_id TEXT NOT NULL, title TEXT NOT NULL, target INTEGER NOT NULL, progress INTEGER NOT NULL DEFAULT 0, reward_xp INTEGER NOT NULL DEFAULT 50, reward_rp INTEGER NOT NULL DEFAULT 15, claimed INTEGER NOT NULL DEFAULT 0, updated_at TEXT NOT NULL, PRIMARY KEY (day_key, player_id, mission_id))`,
  `CREATE TABLE IF NOT EXISTS live_events (event_id TEXT PRIMARY KEY, title TEXT NOT NULL, description TEXT NOT NULL DEFAULT '', xp_mult REAL NOT NULL DEFAULT 1.0, rp_mult REAL NOT NULL DEFAULT 1.0, bonus_xp INTEGER NOT NULL DEFAULT 0, bonus_rp INTEGER NOT NULL DEFAULT 0, is_active INTEGER NOT NULL DEFAULT 0, starts_at TEXT NOT NULL, ends_at TEXT NOT NULL, updated_at TEXT NOT NULL)`,
  `CREATE TABLE IF NOT EXISTS match_history (match_id TEXT PRIMARY KEY, player_id TEXT NOT NULL, season_id TEXT NOT NULL, mode TEXT NOT NULL DEFAULT 'tdm', map_id TEXT NOT NULL DEFAULT 'island', won INTEGER NOT NULL DEFAULT 0, xp_delta INTEGER NOT NULL DEFAULT 0, rp_delta INTEGER NOT NULL DEFAULT 0, kills INTEGER NOT NULL DEFAULT 0, bases_destroyed INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL)`,
  `CREATE TABLE IF NOT EXISTS player_vp (season_id TEXT NOT NULL, player_id TEXT NOT NULL, vp INTEGER NOT NULL DEFAULT 0, vp_spent INTEGER NOT NULL DEFAULT 0, vp_today INTEGER NOT NULL DEFAULT 0, vp_day TEXT NOT NULL DEFAULT '', streak INTEGER NOT NULL DEFAULT 0, best_streak INTEGER NOT NULL DEFAULT 0, updated_at TEXT NOT NULL, PRIMARY KEY (season_id, player_id))`,
  `CREATE TABLE IF NOT EXISTS shop_items (item_id TEXT PRIMARY KEY, slot TEXT NOT NULL, title TEXT NOT NULL, subtitle TEXT NOT NULL DEFAULT '', cost_vp INTEGER NOT NULL DEFAULT 0, sort_order INTEGER NOT NULL DEFAULT 0, is_active INTEGER NOT NULL DEFAULT 1, updated_at TEXT NOT NULL)`,
  `CREATE TABLE IF NOT EXISTS player_inventory (player_id TEXT NOT NULL, item_id TEXT NOT NULL, cost_paid INTEGER NOT NULL DEFAULT 0, purchased_at TEXT NOT NULL, PRIMARY KEY (player_id, item_id))`,
  `CREATE TABLE IF NOT EXISTS game_ranks (game_id TEXT NOT NULL, season_id TEXT NOT NULL, player_id TEXT NOT NULL, rank_points INTEGER NOT NULL DEFAULT 500, tier TEXT NOT NULL DEFAULT 'Perunggu', wins INTEGER NOT NULL DEFAULT 0, matches_played INTEGER NOT NULL DEFAULT 0, updated_at TEXT NOT NULL, PRIMARY KEY (game_id, season_id, player_id))`,
  `CREATE TABLE IF NOT EXISTS game_rivals (game_id TEXT NOT NULL, player_id TEXT NOT NULL, opponent_id TEXT NOT NULL, opponent_name TEXT NOT NULL DEFAULT 'Rival', wins INTEGER NOT NULL DEFAULT 0, losses INTEGER NOT NULL DEFAULT 0, kills_on_opp INTEGER NOT NULL DEFAULT 0, deaths_by_opp INTEGER NOT NULL DEFAULT 0, last_match_at TEXT NOT NULL, PRIMARY KEY (game_id, player_id, opponent_id))`,
  `CREATE TABLE IF NOT EXISTS ludo_room_reports (room_key TEXT NOT NULL, player_id TEXT NOT NULL, report TEXT NOT NULL, created_at TEXT NOT NULL, PRIMARY KEY (room_key, player_id))`,
  `CREATE TABLE IF NOT EXISTS ludo_room_applied (room_key TEXT PRIMARY KEY, applied_at TEXT NOT NULL)`,
  `CREATE TABLE IF NOT EXISTS player_loadout (player_id TEXT PRIMARY KEY, finish_id TEXT NOT NULL DEFAULT 'finish_copper', hat_id TEXT NOT NULL DEFAULT 'hat_none', trail_id TEXT NOT NULL DEFAULT 'trail_none', celeb_id TEXT NOT NULL DEFAULT 'celeb_classic', updated_at TEXT NOT NULL)`,
  `INSERT OR IGNORE INTO seasons (season_id, title, starts_at, ends_at, is_active) VALUES ('S1-2026', 'Season 1: Cup Tip Awakening', '2026-12-01T00:00:00Z', '2027-01-01T00:00:00Z', 1)`,
];

async function pipeline(requests) {
  const baseUrl = toTursoUrl(process.env.TURSO_DATABASE_URL);
  const authToken = process.env.TURSO_AUTH_TOKEN;
  if (!baseUrl || !authToken) {
    throw new Error("TURSO_DATABASE_URL atau TURSO_AUTH_TOKEN belum dikonfigurasi di Vercel.");
  }
  const res = await fetch(`${baseUrl}/v2/pipeline`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${authToken}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ requests: [...requests, { type: "close" }] }),
  });
  if (!res.ok) {
    const errText = await res.text();
    throw new Error(`Turso HTTP ${res.status}: ${errText}`);
  }
  return (await res.json())?.results || [];
}

const MATCH_HISTORY_MIGRATIONS = [
  "ALTER TABLE match_history ADD COLUMN kills INTEGER NOT NULL DEFAULT 0",
  "ALTER TABLE match_history ADD COLUMN bases_destroyed INTEGER NOT NULL DEFAULT 0",
  "ALTER TABLE match_history ADD COLUMN deaths INTEGER NOT NULL DEFAULT 0",
  "ALTER TABLE match_history ADD COLUMN duration_s INTEGER NOT NULL DEFAULT 0",
  "ALTER TABLE match_history ADD COLUMN difficulty TEXT NOT NULL DEFAULT 'normal'",
  "ALTER TABLE players ADD COLUMN avatar_id TEXT NOT NULL DEFAULT 'av_01'",
  "ALTER TABLE players ADD COLUMN frame_id TEXT NOT NULL DEFAULT 'cyan'",
  "ALTER TABLE mission_templates ADD COLUMN mode_filter TEXT NOT NULL DEFAULT ''",
  "ALTER TABLE mission_templates ADD COLUMN slot_group TEXT NOT NULL DEFAULT 'general'",
  "ALTER TABLE match_history ADD COLUMN game_id TEXT NOT NULL DEFAULT ''",
  ...TARGET_GAMES_MIGRATIONS,
];

let migrationsApplied = false;
async function ensureMatchHistoryColumns() {
  if (migrationsApplied) return;
  try {
    // Satu permintaan untuk semua ALTER (dulu 10 permintaan berurutan = ±1-3 dtk tiap cold start).
    // Galat "duplicate column" dikembalikan per pernyataan di hasil pipeline, jadi aman diabaikan.
    await pipeline(MATCH_HISTORY_MIGRATIONS.map((sql) => ({ type: "execute", stmt: { sql, args: [] } })));
  } catch {
    // gagal jaringan: coba lagi pada permintaan berikutnya
    return;
  }
  migrationsApplied = true;
}

let schemaReady = false;
async function ensureSchema() {
  if (schemaReady) return;
  const results = await pipeline(SCHEMA_STATEMENTS.map((sql) => ({ type: "execute", stmt: { sql, args: [] } })));
  const bad = results.find((r) => r?.type === "error");
  if (bad) throw new Error(`Turso schema error: ${bad.error?.message || "unknown"}`);
  schemaReady = true;
  await ensureMatchHistoryColumns();
}

export async function queryTurso(sql, args = [], retried = false) {
  if (/\b(match_history|players|mission_templates|live_events|seasons)\b/i.test(sql) && !migrationsApplied) {
    await ensureMatchHistoryColumns();
  }
  const results = await pipeline([{ type: "execute", stmt: { sql, args: args.map(encodeArg) } }]);
  const execRes = results[0];
  if (execRes?.type === "error") {
    const msg = execRes.error?.message || "unknown";
    if (!retried && /no such (table|column)/i.test(msg)) {
      await ensureSchema();
      return queryTurso(sql, args, true);
    }
    throw new Error(`Turso SQL error: ${msg}`);
  }

  const cols = execRes?.response?.result?.cols || [];
  const rows = execRes?.response?.result?.rows || [];
  return rows.map((r) => decodeRow(cols, r));
}

// Banyak pernyataan dalam SATU permintaan HTTP (hasil: array of rows per pernyataan, urutan sama dengan input).
export async function queryTursoBatch(statements, retried = false) {
  if (!statements.length) return [];
  if (!migrationsApplied && statements.some((s) => /\b(match_history|players|mission_templates|live_events|seasons)\b/i.test(s.sql))) {
    await ensureMatchHistoryColumns();
  }
  const results = await pipeline(statements.map((s) => ({ type: "execute", stmt: { sql: s.sql, args: (s.args || []).map(encodeArg) } })));
  const out = [];
  for (let i = 0; i < statements.length; i++) {
    const r = results[i];
    if (r?.type === "error") {
      const msg = r.error?.message || "unknown";
      if (!retried && /no such (table|column)/i.test(msg)) {
        await ensureSchema();
        return queryTursoBatch(statements, true);
      }
      throw new Error(`Turso SQL error: ${msg}`);
    }
    const cols = r?.response?.result?.cols || [];
    const rows = r?.response?.result?.rows || [];
    out.push(rows.map((row) => decodeRow(cols, row)));
  }
  return out;
}

// Season aktif untuk `game`. Season yang menyebut game secara eksplisit didahulukan dari season "semua game".
// Tanpa season khusus, semua game memakai season global (perilaku lama).
export async function ensureActiveSeason(game = "") {
  const gw = gameWhere("target_games", game);
  const ex = gameExplicit("target_games", game);
  const rows = await queryTurso(
    `SELECT season_id, title, starts_at, ends_at, is_active, COALESCE(target_games, '') AS target_games
     FROM seasons WHERE is_active = 1 AND ${gw.sql}
     ORDER BY ${ex.sql} DESC, season_id ASC LIMIT 1`,
    [...gw.args, ...ex.args]
  );
  if (rows.length > 0) return rows[0];
  const fallback = {
    season_id: "S1-2026",
    title: "Season 1: Cup Tip Awakening",
    starts_at: "2026-12-01T00:00:00Z",
    ends_at: "2027-01-01T00:00:00Z",
    is_active: 1,
  };
  await queryTurso(
    "INSERT OR IGNORE INTO seasons (season_id, title, starts_at, ends_at, is_active) VALUES (?, ?, ?, ?, 1)",
    [fallback.season_id, fallback.title, fallback.starts_at, fallback.ends_at]
  );
  return fallback;
}

let templatesSeeded = false;
// Game target untuk misi bawaan (sama dengan aturan backfill di bawah): misi mode Ludo berlaku untuk
// Cup Tip + 3D Ludo, misi mode/objektif lain khusus Cup Tip, sisanya (misi umum) untuk semua game.
const CUPTIP_ONLY_DEFAULT_IDS = new Set(["destroy_obj", "elim_rivals", "elim_pro"]);
function defaultTemplateGames(tpl) {
  const mode = String(tpl.mode_filter || "");
  if (mode === "ludo") return "cuptip,ludo3d";
  if (mode !== "" || ["bases", "bosses"].includes(tpl.metric) || CUPTIP_ONLY_DEFAULT_IDS.has(tpl.mission_id)) return "cuptip";
  return null; // NULL = diisi aturan backfill / berlaku untuk semua
}

export async function ensureMissionTemplates() {
  if (!templatesSeeded) {
    await ensureMatchHistoryColumns();
    const nowIso = new Date().toISOString();
    const stmts = DEFAULT_DAILY_TEMPLATES.map((tpl) => ({
      type: "execute",
      stmt: {
        sql: `INSERT OR IGNORE INTO mission_templates
              (mission_id, title, metric, mode_filter, slot_group, target, reward_xp, reward_rp, is_active, updated_at, target_games)
              VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
        args: [
          tpl.mission_id,
          tpl.title,
          tpl.metric,
          tpl.mode_filter || "",
          tpl.slot_group || "general",
          tpl.target,
          tpl.reward_xp,
          tpl.reward_rp,
          tpl.is_active,
          nowIso,
          defaultTemplateGames(tpl),
        ].map(encodeArg),
      },
    }));
    // Pastikan 3 misi lama ikut masuk grup rotasi yang tepat bila sebelumnya masih 'general'
    stmts.push(
      { type: "execute", stmt: { sql: "UPDATE mission_templates SET slot_group = 'core' WHERE mission_id = 'win_any' AND slot_group = 'general'", args: [] } },
      { type: "execute", stmt: { sql: "UPDATE mission_templates SET slot_group = 'combat' WHERE mission_id IN ('destroy_obj', 'elim_rivals') AND slot_group = 'general'", args: [] } },
      // Sinkronkan mode_filter & slot_group untuk misi Ludo 3D bila ditambahkan via Admin Panel sebelum redeploy
      { type: "execute", stmt: { sql: "UPDATE mission_templates SET mode_filter = 'ludo', slot_group = 'play_mode' WHERE mission_id = 'play_ludo' AND (mode_filter IS NULL OR mode_filter = '')", args: [] } },
      { type: "execute", stmt: { sql: "UPDATE mission_templates SET mode_filter = 'ludo', slot_group = 'win_mode' WHERE mission_id = 'win_ludo' AND (mode_filter IS NULL OR mode_filter = '')", args: [] } },
      { type: "execute", stmt: { sql: "UPDATE mission_templates SET mode_filter = 'ludo', slot_group = 'mode_challenge' WHERE mission_id IN ('ludo_capture_3', 'ludo_finish_4') AND (mode_filter IS NULL OR mode_filter = '')", args: [] } }
    );
    // Pemisahan per game: isi target_games hanya untuk baris yang belum pernah diatur (NULL), meniru aturan lama
    stmts.push(
      { type: "execute", stmt: { sql: "UPDATE mission_templates SET target_games = 'cuptip,ludo3d' WHERE target_games IS NULL AND mode_filter = 'ludo'", args: [] } },
      { type: "execute", stmt: { sql: "UPDATE mission_templates SET target_games = 'cuptip' WHERE target_games IS NULL AND ((mode_filter != '' AND mode_filter != 'ludo') OR metric IN ('bases', 'bosses') OR mission_id IN ('destroy_obj', 'elim_rivals', 'elim_pro'))", args: [] } }
    );
    await pipeline(stmts);
    templatesSeeded = true;
  }
  return queryTurso(
    "SELECT mission_id, title, metric, mode_filter, slot_group, COALESCE(target_games, '') AS target_games, target, reward_xp, reward_rp, is_active, updated_at FROM mission_templates ORDER BY slot_group ASC, mission_id ASC"
  );
}

function daySeedHash(dayKey, salt = "") {
  const hex = crypto.createHash("sha256").update(`${dayKey}:${salt}`).digest("hex").slice(0, 8);
  return parseInt(hex, 16) >>> 0;
}

// Pilih 6 misi harian yang seimbang & variatif tiap hari (WIB) mencakup semua 15 mode gameplay:
// 1 Core + 1 Mainkan Mode + 1 Menangkan Mode + 2 Tantangan Spesifik Gameplay (Gol, Podium, Bendera, Tank, dll) + 1 Aksi/Objektif.
function pickDailyTemplates(activeTemplates, dayKey) {
  const pinned = activeTemplates.filter((t) => String(t.slot_group || "") === "pinned");
  const cores = activeTemplates.filter((t) => String(t.slot_group || "") === "core");
  const playModes = activeTemplates.filter((t) => String(t.slot_group || "") === "play_mode");
  const winModes = activeTemplates.filter((t) => String(t.slot_group || "") === "win_mode");
  const challenges = activeTemplates.filter((t) => String(t.slot_group || "") === "mode_challenge");
  const combats = activeTemplates.filter((t) => String(t.slot_group || "") === "combat");

  const picked = [];
  const usedIds = new Set();
  const usedModes = new Set();

  const addTpl = (tpl) => {
    if (!tpl) return false;
    const id = String(tpl.mission_id);
    if (usedIds.has(id)) return false;
    usedIds.add(id);
    const mf = String(tpl.mode_filter || "").trim();
    if (mf) usedModes.add(mf);
    picked.push(tpl);
    return true;
  };

  for (const t of pinned) addTpl(t);
  for (const t of cores) addTpl(t);

  // 1 misi "Mainkan 1x Mode A"
  if (playModes.length > 0) {
    const idx1 = daySeedHash(dayKey, "play1") % playModes.length;
    addTpl(playModes[idx1]);
  }

  // 1 misi "Menangkan 1x Mode B" (mode berbeda)
  if (winModes.length > 0) {
    const nonDupWin = winModes.filter((t) => !usedModes.has(String(t.mode_filter || "").trim()));
    const pool = nonDupWin.length > 0 ? nonDupWin : winModes;
    addTpl(pool[daySeedHash(dayKey, "win1") % pool.length]);
  }

  // 2 misi Tantangan Spesifik Gameplay (mis. Cup Ball Cetak 3 Gol, Cup Racing Podium 2x, Flags Rebut 3 Bendera, dll)
  for (const salt of ["chal1", "chal2"]) {
    if (challenges.length === 0) break;
    const nonDup = challenges.filter((t) => !usedIds.has(String(t.mission_id)) && !usedModes.has(String(t.mode_filter || "").trim()));
    const pool = nonDup.length > 0 ? nonDup : challenges.filter((t) => !usedIds.has(String(t.mission_id)));
    if (pool.length > 0) {
      addTpl(pool[daySeedHash(dayKey, salt) % pool.length]);
    }
  }

  // 1 misi Aksi / Objektif harian umum (markas, kill, atau main 3x)
  if (combats.length > 0) {
    addTpl(combats[daySeedHash(dayKey, "combat1") % combats.length]);
  }

  return picked.length > 0 ? picked : activeTemplates.slice(0, 6);
}

export async function ensureDailyMissions(playerId, dayKey = getDayKeyWib(), game = "") {
  const nowIso = new Date().toISOString();
  const templates = await ensureMissionTemplates();
  const activeTemplates = templates.filter((t) => Number(t.is_active) === 1 && matchesGame(t.target_games, game));
  const dailySelection = pickDailyTemplates(activeTemplates, dayKey);
  const gw = gameWhere("mt.target_games", game);

  // Semua INSERT + SELECT dalam SATU permintaan HTTP (dulu 1 permintaan per misi, berurutan)
  const statements = dailySelection.map((tpl) => ({
    sql: `INSERT OR IGNORE INTO player_daily_missions
          (day_key, player_id, mission_id, title, target, progress, reward_xp, reward_rp, claimed, updated_at)
          VALUES (?, ?, ?, ?, ?, 0, ?, ?, 0, ?)`,
    args: [
      dayKey,
      playerId,
      String(tpl.mission_id),
      String(tpl.title),
      Number(tpl.target) || 1,
      Number(tpl.reward_xp) || 50,
      Number(tpl.reward_rp) || 15,
      nowIso,
    ],
  }));
  statements.push({
    sql: `SELECT pdm.day_key, pdm.player_id, pdm.mission_id, pdm.title, pdm.target, pdm.progress,
            pdm.reward_xp, pdm.reward_rp, pdm.claimed, pdm.updated_at,
            COALESCE(mt.metric, 'wins') AS metric,
            COALESCE(mt.mode_filter, '') AS mode_filter,
            COALESCE(mt.slot_group, 'general') AS slot_group,
            COALESCE(mt.target_games, '') AS target_games
     FROM player_daily_missions pdm
     LEFT JOIN mission_templates mt ON mt.mission_id = pdm.mission_id
     WHERE pdm.day_key = ? AND pdm.player_id = ? AND ${gw.sql}
     ORDER BY CASE COALESCE(mt.slot_group, 'general')
       WHEN 'pinned' THEN 0
       WHEN 'core' THEN 1
       WHEN 'play_mode' THEN 2
       WHEN 'win_mode' THEN 3
       WHEN 'mode_challenge' THEN 4
       WHEN 'combat' THEN 5
       ELSE 5
     END, pdm.mission_id ASC`,
    args: [dayKey, playerId, ...gw.args],
  });
  const results = await queryTursoBatch(statements);
  return results[results.length - 1];
}

const EVENT_COLS =
  "event_id, title, description, xp_mult, rp_mult, bonus_xp, bonus_rp, is_active, starts_at, ends_at, COALESCE(target_games, '') AS target_games, updated_at";

// Event aktif untuk `game` (kosong = apa saja). Event yang menyebut game secara eksplisit didahulukan dari event "semua game".
export async function getActiveEvent(game = "") {
  const gw = gameWhere("target_games", game);
  const ex = gameExplicit("target_games", game);
  const rows = await queryTurso(
    `SELECT ${EVENT_COLS} FROM live_events
     WHERE is_active = 1 AND ${gw.sql}
     ORDER BY ${ex.sql} DESC, updated_at DESC
     LIMIT 1`,
    [...gw.args, ...ex.args]
  );
  return rows[0] || null;
}

export async function listEvents(limit = 20, game = "") {
  const gw = gameWhere("target_games", game);
  return queryTurso(
    `SELECT ${EVENT_COLS} FROM live_events
     WHERE ${gw.sql}
     ORDER BY is_active DESC, updated_at DESC
     LIMIT ?`,
    [...gw.args, Math.max(1, Math.min(50, Number(limit) || 20))]
  );
}

export function isAdminAuthorized(req, body = {}) {
  // Sesi login panel (cookie) — cukup untuk lolos tanpa admin key.
  if (verifyAdminSession(req)) return true;
  const adminKey = String(process.env.RANKING_ADMIN_KEY || "").trim();
  if (!adminKey) {
    // Jika RANKING_ADMIN_KEY belum diset di Vercel, izinkan akses panel admin (disarankan set RANKING_ADMIN_KEY untuk produksi)
    return true;
  }
  const hdrKey = String(req.headers["x-admin-key"] || req.headers["authorization"] || "")
    .replace(/^Bearer\s+/i, "")
    .trim();
  const qKey = String(req.query?.admin_key || "").trim();
  const bKey = String(body?.admin_key || "").trim();
  const provided = hdrKey || qKey || bKey;
  if (!provided) return false;
  try {
    return crypto.timingSafeEqual(Buffer.from(provided), Buffer.from(adminKey));
  } catch {
    return false;
  }
}

export function verifyOptionalSignature(req, rawBody) {
  const secret = process.env.RANKING_SIGNING_SECRET;
  if (!secret) return true;
  const sig = req.headers["x-cuptip-signature"];
  if (!sig || typeof sig !== "string") return false;
  const expected = crypto.createHmac("sha256", secret).update(rawBody).digest("hex");
  try {
    return crypto.timingSafeEqual(Buffer.from(sig, "hex"), Buffer.from(expected, "hex"));
  } catch {
    return false;
  }
}

export function setCors(res) {
  res.setHeader("Access-Control-Allow-Origin", "*");
  res.setHeader("Access-Control-Allow-Methods", "GET, POST, DELETE, OPTIONS");
  res.setHeader("Access-Control-Allow-Headers", "Content-Type, X-CupTip-Signature, X-Admin-Key, Authorization");
}

let _appSettingsTableReady = false;
export async function ensureAppSettingsTable() {
  if (_appSettingsTableReady) return;
  await queryTurso(
    `CREATE TABLE IF NOT EXISTS app_settings (
      setting_key TEXT PRIMARY KEY,
      setting_value TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )`
  );
  _appSettingsTableReady = true;
}

export function normalizeLoginGateMode(raw) {
  const v = String(raw || "").trim().toLowerCase();
  return v === "login" ? "login" : "open";
}

export async function getLoginGateMode(game = "ludo3d") {
  const g = String(game || "ludo3d").trim().toLowerCase() || "ludo3d";
  try {
    await ensureAppSettingsTable();
    const rows = await queryTurso(
      "SELECT setting_value FROM app_settings WHERE setting_key = ? LIMIT 1",
      [`login_gate_mode:${g}`]
    );
    if (rows.length > 0) return normalizeLoginGateMode(rows[0].setting_value);
  } catch {
    // fallback default open agar tidak menghambat startup / review Google
  }
  return "open";
}

export async function setLoginGateMode(game = "ludo3d", mode = "open") {
  const g = String(game || "ludo3d").trim().toLowerCase() || "ludo3d";
  const m = normalizeLoginGateMode(mode);
  await ensureAppSettingsTable();
  const nowIso = new Date().toISOString();
  await queryTurso(
    `INSERT INTO app_settings (setting_key, setting_value, updated_at)
     VALUES (?, ?, ?)
     ON CONFLICT(setting_key) DO UPDATE SET
       setting_value = excluded.setting_value,
       updated_at = excluded.updated_at`,
    [`login_gate_mode:${g}`, m, nowIso]
  );
  return m;
}

export async function getAllLoginGateModes() {
  const entries = await Promise.all(KNOWN_GAMES.map(async (g) => [g, await getLoginGateMode(g)]));
  return Object.fromEntries(entries);
}
