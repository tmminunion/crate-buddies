import crypto from "node:crypto";

const DEFAULT_DAILY_TEMPLATES = [
  {
    mission_id: "win_any",
    title: "Menangkan 1 Pertandingan",
    metric: "wins",
    target: 1,
    reward_xp: 60,
    reward_rp: 20,
    is_active: 1,
  },
  {
    mission_id: "destroy_obj",
    title: "Hancurkan 2 Markas atau 1 Boss Tengah",
    metric: "objectives",
    target: 2,
    reward_xp: 75,
    reward_rp: 25,
    is_active: 1,
  },
  {
    mission_id: "elim_rivals",
    title: "Kalahkan 4 Unit Lawan",
    metric: "kills",
    target: 4,
    reward_xp: 55,
    reward_rp: 18,
    is_active: 1,
  },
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
  `CREATE TABLE IF NOT EXISTS mission_templates (mission_id TEXT PRIMARY KEY, title TEXT NOT NULL, metric TEXT NOT NULL DEFAULT 'wins', target INTEGER NOT NULL DEFAULT 1, reward_xp INTEGER NOT NULL DEFAULT 60, reward_rp INTEGER NOT NULL DEFAULT 20, is_active INTEGER NOT NULL DEFAULT 1, updated_at TEXT NOT NULL)`,
  `CREATE TABLE IF NOT EXISTS player_daily_missions (day_key TEXT NOT NULL, player_id TEXT NOT NULL, mission_id TEXT NOT NULL, title TEXT NOT NULL, target INTEGER NOT NULL, progress INTEGER NOT NULL DEFAULT 0, reward_xp INTEGER NOT NULL DEFAULT 50, reward_rp INTEGER NOT NULL DEFAULT 15, claimed INTEGER NOT NULL DEFAULT 0, updated_at TEXT NOT NULL, PRIMARY KEY (day_key, player_id, mission_id))`,
  `CREATE TABLE IF NOT EXISTS live_events (event_id TEXT PRIMARY KEY, title TEXT NOT NULL, description TEXT NOT NULL DEFAULT '', xp_mult REAL NOT NULL DEFAULT 1.0, rp_mult REAL NOT NULL DEFAULT 1.0, bonus_xp INTEGER NOT NULL DEFAULT 0, bonus_rp INTEGER NOT NULL DEFAULT 0, is_active INTEGER NOT NULL DEFAULT 0, starts_at TEXT NOT NULL, ends_at TEXT NOT NULL, updated_at TEXT NOT NULL)`,
  `CREATE TABLE IF NOT EXISTS match_history (match_id TEXT PRIMARY KEY, player_id TEXT NOT NULL, season_id TEXT NOT NULL, mode TEXT NOT NULL DEFAULT 'tdm', map_id TEXT NOT NULL DEFAULT 'island', won INTEGER NOT NULL DEFAULT 0, xp_delta INTEGER NOT NULL DEFAULT 0, rp_delta INTEGER NOT NULL DEFAULT 0, kills INTEGER NOT NULL DEFAULT 0, bases_destroyed INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL)`,
  `CREATE TABLE IF NOT EXISTS player_vp (season_id TEXT NOT NULL, player_id TEXT NOT NULL, vp INTEGER NOT NULL DEFAULT 0, vp_spent INTEGER NOT NULL DEFAULT 0, vp_today INTEGER NOT NULL DEFAULT 0, vp_day TEXT NOT NULL DEFAULT '', streak INTEGER NOT NULL DEFAULT 0, best_streak INTEGER NOT NULL DEFAULT 0, updated_at TEXT NOT NULL, PRIMARY KEY (season_id, player_id))`,
  `CREATE TABLE IF NOT EXISTS shop_items (item_id TEXT PRIMARY KEY, slot TEXT NOT NULL, title TEXT NOT NULL, subtitle TEXT NOT NULL DEFAULT '', cost_vp INTEGER NOT NULL DEFAULT 0, sort_order INTEGER NOT NULL DEFAULT 0, is_active INTEGER NOT NULL DEFAULT 1, updated_at TEXT NOT NULL)`,
  `CREATE TABLE IF NOT EXISTS player_inventory (player_id TEXT NOT NULL, item_id TEXT NOT NULL, cost_paid INTEGER NOT NULL DEFAULT 0, purchased_at TEXT NOT NULL, PRIMARY KEY (player_id, item_id))`,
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
];

let migrationsApplied = false;
async function ensureMatchHistoryColumns() {
  if (migrationsApplied) return;
  for (const sql of MATCH_HISTORY_MIGRATIONS) {
    try {
      await pipeline([{ type: "execute", stmt: { sql, args: [] } }]);
    } catch {
      // Kolom sudah ada; abaikan error duplicate column
    }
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
  const results = await pipeline([{ type: "execute", stmt: { sql, args: args.map(encodeArg) } }]);
  if (/\b(match_history|players)\b/i.test(sql) && !migrationsApplied) {
    await ensureMatchHistoryColumns();
  }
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

export async function ensureActiveSeason() {
  const rows = await queryTurso(
    "SELECT season_id, title, starts_at, ends_at, is_active FROM seasons WHERE is_active = 1 LIMIT 1"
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

export async function ensureMissionTemplates() {
  const existing = await queryTurso(
    "SELECT mission_id, title, metric, target, reward_xp, reward_rp, is_active, updated_at FROM mission_templates ORDER BY mission_id ASC"
  );
  if (existing.length > 0) return existing;
  const nowIso = new Date().toISOString();
  for (const tpl of DEFAULT_DAILY_TEMPLATES) {
    await queryTurso(
      `INSERT OR IGNORE INTO mission_templates
       (mission_id, title, metric, target, reward_xp, reward_rp, is_active, updated_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
      [tpl.mission_id, tpl.title, tpl.metric, tpl.target, tpl.reward_xp, tpl.reward_rp, tpl.is_active, nowIso]
    );
  }
  return queryTurso(
    "SELECT mission_id, title, metric, target, reward_xp, reward_rp, is_active, updated_at FROM mission_templates ORDER BY mission_id ASC"
  );
}

export async function ensureDailyMissions(playerId, dayKey = getDayKeyWib()) {
  const nowIso = new Date().toISOString();
  const templates = await ensureMissionTemplates();
  const activeTemplates = templates.filter((t) => Number(t.is_active) === 1);
  for (const tpl of activeTemplates) {
    await queryTurso(
      `INSERT OR IGNORE INTO player_daily_missions
       (day_key, player_id, mission_id, title, target, progress, reward_xp, reward_rp, claimed, updated_at)
       VALUES (?, ?, ?, ?, ?, 0, ?, ?, 0, ?)`,
      [
        dayKey,
        playerId,
        String(tpl.mission_id),
        String(tpl.title),
        Number(tpl.target) || 1,
        Number(tpl.reward_xp) || 50,
        Number(tpl.reward_rp) || 15,
        nowIso,
      ]
    );
  }
  return queryTurso(
    `SELECT pdm.day_key, pdm.player_id, pdm.mission_id, pdm.title, pdm.target, pdm.progress,
            pdm.reward_xp, pdm.reward_rp, pdm.claimed, pdm.updated_at,
            COALESCE(mt.metric, 'wins') AS metric
     FROM player_daily_missions pdm
     LEFT JOIN mission_templates mt ON mt.mission_id = pdm.mission_id
     WHERE pdm.day_key = ? AND pdm.player_id = ?
     ORDER BY pdm.mission_id ASC`,
    [dayKey, playerId]
  );
}

export async function getActiveEvent() {
  const rows = await queryTurso(
    `SELECT event_id, title, description, xp_mult, rp_mult, bonus_xp, bonus_rp, is_active, starts_at, ends_at, updated_at
     FROM live_events
     WHERE is_active = 1
     ORDER BY updated_at DESC
     LIMIT 1`
  );
  return rows[0] || null;
}

export async function listEvents(limit = 20) {
  return queryTurso(
    `SELECT event_id, title, description, xp_mult, rp_mult, bonus_xp, bonus_rp, is_active, starts_at, ends_at, updated_at
     FROM live_events
     ORDER BY is_active DESC, updated_at DESC
     LIMIT ?`,
    [Math.max(1, Math.min(50, Number(limit) || 20))]
  );
}

export function isAdminAuthorized(req, body = {}) {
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
