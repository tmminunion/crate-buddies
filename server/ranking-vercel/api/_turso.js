import crypto from "node:crypto";

const DAILY_TEMPLATES = [
  {
    mission_id: "win_any",
    title: "Menangkan 1 Pertandingan",
    target: 1,
    reward_xp: 60,
    reward_rp: 20,
  },
  {
    mission_id: "destroy_obj",
    title: "Hancurkan 2 Markas atau 1 Boss Tengah",
    target: 2,
    reward_xp: 75,
    reward_rp: 25,
  },
  {
    mission_id: "elim_rivals",
    title: "Kalahkan 4 Unit Lawan",
    target: 4,
    reward_xp: 55,
    reward_rp: 18,
  },
];

export function getDayKeyWib(date = new Date()) {
  // UTC+7 (WIB) untuk reset harian seragam
  const wib = new Date(date.getTime() + 7 * 60 * 60 * 1000);
  return wib.toISOString().slice(0, 10);
}

export function computeTier(rp) {
  const pts = Number(rp) || 0;
  if (pts >= 1200) return "Master";
  if (pts >= 850) return "Diamond";
  if (pts >= 550) return "Platinum";
  if (pts >= 300) return "Gold";
  if (pts >= 150) return "Silver";
  return "Bronze";
}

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

// Skema otomatis (identik dengan schema.sql) — dibuat sekali bila Turso masih kosong ("no such table")
const SCHEMA_STATEMENTS = [
  `CREATE TABLE IF NOT EXISTS players (player_id TEXT PRIMARY KEY, nickname TEXT NOT NULL, avatar_color INTEGER NOT NULL DEFAULT 0, total_xp INTEGER NOT NULL DEFAULT 0, lifetime_wins INTEGER NOT NULL DEFAULT 0, lifetime_matches INTEGER NOT NULL DEFAULT 0, updated_at TEXT NOT NULL)`,
  `CREATE TABLE IF NOT EXISTS seasons (season_id TEXT PRIMARY KEY, title TEXT NOT NULL, starts_at TEXT NOT NULL, ends_at TEXT NOT NULL, is_active INTEGER NOT NULL DEFAULT 0)`,
  `CREATE TABLE IF NOT EXISTS season_ranks (season_id TEXT NOT NULL, player_id TEXT NOT NULL, rank_points INTEGER NOT NULL DEFAULT 100, tier TEXT NOT NULL DEFAULT 'Bronze', wins INTEGER NOT NULL DEFAULT 0, matches_played INTEGER NOT NULL DEFAULT 0, updated_at TEXT NOT NULL, PRIMARY KEY (season_id, player_id))`,
  `CREATE INDEX IF NOT EXISTS idx_season_ranks_points ON season_ranks (season_id, rank_points DESC, wins DESC)`,
  `CREATE TABLE IF NOT EXISTS player_rivals (player_id TEXT NOT NULL, opponent_id TEXT NOT NULL, opponent_name TEXT NOT NULL DEFAULT 'Rival', wins INTEGER NOT NULL DEFAULT 0, losses INTEGER NOT NULL DEFAULT 0, kills_on_opp INTEGER NOT NULL DEFAULT 0, deaths_by_opp INTEGER NOT NULL DEFAULT 0, last_match_at TEXT NOT NULL, PRIMARY KEY (player_id, opponent_id))`,
  `CREATE TABLE IF NOT EXISTS player_daily_missions (day_key TEXT NOT NULL, player_id TEXT NOT NULL, mission_id TEXT NOT NULL, title TEXT NOT NULL, target INTEGER NOT NULL, progress INTEGER NOT NULL DEFAULT 0, reward_xp INTEGER NOT NULL DEFAULT 50, reward_rp INTEGER NOT NULL DEFAULT 15, claimed INTEGER NOT NULL DEFAULT 0, updated_at TEXT NOT NULL, PRIMARY KEY (day_key, player_id, mission_id))`,
  `CREATE TABLE IF NOT EXISTS match_history (match_id TEXT PRIMARY KEY, player_id TEXT NOT NULL, season_id TEXT NOT NULL, mode TEXT NOT NULL DEFAULT 'tdm', map_id TEXT NOT NULL DEFAULT 'island', won INTEGER NOT NULL DEFAULT 0, xp_delta INTEGER NOT NULL DEFAULT 0, rp_delta INTEGER NOT NULL DEFAULT 0, kills INTEGER NOT NULL DEFAULT 0, bases_destroyed INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL)`,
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

let schemaReady = false;
async function ensureSchema() {
  if (schemaReady) return;
  const results = await pipeline(SCHEMA_STATEMENTS.map((sql) => ({ type: "execute", stmt: { sql, args: [] } })));
  const bad = results.find((r) => r?.type === "error");
  if (bad) throw new Error(`Turso schema error: ${bad.error?.message || "unknown"}`);
  schemaReady = true;
}

export async function queryTurso(sql, args = [], retried = false) {
  const results = await pipeline([{ type: "execute", stmt: { sql, args: args.map(encodeArg) } }]);
  const execRes = results[0];
  if (execRes?.type === "error") {
    const msg = execRes.error?.message || "unknown";
    if (!retried && /no such table/i.test(msg)) {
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

export async function ensureDailyMissions(playerId, dayKey = getDayKeyWib()) {
  const nowIso = new Date().toISOString();
  for (const tpl of DAILY_TEMPLATES) {
    await queryTurso(
      `INSERT OR IGNORE INTO player_daily_missions
       (day_key, player_id, mission_id, title, target, progress, reward_xp, reward_rp, claimed, updated_at)
       VALUES (?, ?, ?, ?, ?, 0, ?, ?, 0, ?)`,
      [dayKey, playerId, tpl.mission_id, tpl.title, tpl.target, tpl.reward_xp, tpl.reward_rp, nowIso]
    );
  }
  return queryTurso(
    `SELECT day_key, player_id, mission_id, title, target, progress, reward_xp, reward_rp, claimed, updated_at
     FROM player_daily_missions
     WHERE day_key = ? AND player_id = ?
     ORDER BY mission_id ASC`,
    [dayKey, playerId]
  );
}

export function verifyOptionalSignature(req, rawBody) {
  const secret = process.env.RANKING_SIGNING_SECRET;
  if (!secret) return true; // Aktifkan otomatis jika env RANKING_SIGNING_SECRET diset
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
  res.setHeader("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
  res.setHeader("Access-Control-Allow-Headers", "Content-Type, X-CupTip-Signature");
}
