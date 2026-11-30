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

export async function queryTurso(sql, args = []) {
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
    body: JSON.stringify({
      requests: [
        {
          type: "execute",
          stmt: {
            sql,
            args: args.map(encodeArg),
          },
        },
        { type: "close" },
      ],
    }),
  });

  if (!res.ok) {
    const errText = await res.text();
    throw new Error(`Turso HTTP ${res.status}: ${errText}`);
  }

  const data = await res.json();
  const execRes = data?.results?.[0];
  if (execRes?.type === "error") {
    throw new Error(`Turso SQL error: ${execRes.error?.message || "unknown"}`);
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
