// Victory Point (VP) — mata uang prestasi musiman. Server yang menghitung; klien hanya melapor hasil match.
export const VP_DAILY_CAP = 300;
export const MIN_VALID_DURATION_S = 60;

export const ALLOWED_MODES = new Set([
  "tdm",
  "br",
  "racing",
  "survival",
  "bomb",
  "flags",
  "kill",
  "fortress",
  "koth",
  "zombie",
  "payload",
  "bossraid",
  "sumo",
  "tank",
  "cupball",
  "ranked",
  "tournament",
]);

export const MODE_BASE = {
  tdm: 20,
  br: 30,
  racing: 15,
  survival: 20,
  bomb: 20,
  flags: 20,
  kill: 20,
  fortress: 22,
  koth: 20,
  zombie: 20,
  payload: 20,
  bossraid: 25,
  sumo: 18,
  tank: 20,
  cupball: 20,
  ranked: 25,
  tournament: 30,
};

export function normalizeDifficulty(diff) {
  const d = String(diff || "normal").trim().toLowerCase();
  if (d === "easy" || d === "mudah") return "easy";
  if (d === "hard" || d === "sulit") return "hard";
  return "normal";
}

export function difficultyMultiplier(diff) {
  const norm = normalizeDifficulty(diff);
  if (norm === "easy") return 0.5;
  if (norm === "hard") return 1.25;
  return 1.0;
}

export function placementBonusVp(mode, placement) {
  const p = Number(placement) || 0;
  if (p <= 0) return 0;
  const m = String(mode || "");
  if (m === "br") {
    if (p === 1) return 20;
    if (p <= 3) return 12;
    if (p <= 8) return 6;
    return 0;
  }
  if (m === "racing") {
    if (p === 1) return 15;
    if (p === 2) return 10;
    if (p === 3) return 6;
    return 0;
  }
  if (m === "survival") {
    if (p >= 10) return 15;
    if (p >= 6) return 10;
    if (p >= 3) return 5;
    return 0;
  }
  return 0;
}

export function vpForMatch({
  mode,
  won,
  kills = 0,
  basesDestroyed = 0,
  bossKills = 0,
  mvp = false,
  streakAfter = 0,
  durationS = 0,
  difficulty = "normal",
  placement = 0,
}) {
  if (Number(durationS) > 0 && Number(durationS) < MIN_VALID_DURATION_S) {
    return {
      raw: 0,
      parts: { short_match: 0 },
      diff_mult: difficultyMultiplier(difficulty),
      qualified: false,
    };
  }

  const diffMult = difficultyMultiplier(difficulty);
  const posVp = placementBonusVp(mode, placement);

  if (!won) {
    const baseLoss = posVp > 0 ? Math.round((3 + posVp * 0.5) * diffMult) : Math.round(3 * diffMult);
    return {
      raw: Math.max(1, baseLoss),
      parts: { lose: Math.max(1, baseLoss), ...(posVp > 0 ? { placement: posVp } : {}) },
      diff_mult: diffMult,
      qualified: true,
    };
  }

  const base = MODE_BASE[String(mode)] ?? 15;
  const streakBonus = streakAfter === 3 ? 10 : (streakAfter >= 5 && streakAfter % 5 === 0 ? 25 : 0);
  const parts = {
    win: Math.round(base * diffMult),
    kills: Math.round(Math.min(Number(kills) * 5, 25) * diffMult),
    bases: Math.round(Number(basesDestroyed) * 10 * diffMult),
    boss: Math.round(Number(bossKills) * 10 * diffMult),
    placement: posVp,
    mvp: mvp ? 10 : 0,
    streak: streakBonus,
  };
  const raw = Object.values(parts).reduce((a, b) => a + b, 0);
  return { raw, parts, diff_mult: diffMult, qualified: true };
}

// Terapkan VP ke database (idempoten harus dijamin pemanggil lewat pengecekan match_id).
export async function applyVp(queryTurso, { seasonId, playerId, dayKey, nowIso, match }) {
  const rows = await queryTurso(
    `SELECT vp, vp_spent, vp_today, vp_day, streak, best_streak FROM player_vp
     WHERE season_id = ? AND player_id = ? LIMIT 1`,
    [seasonId, playerId]
  );
  const cur = rows[0] || { vp: 0, vp_spent: 0, vp_today: 0, vp_day: dayKey, streak: 0, best_streak: 0 };
  const streakAfter = match.won ? Number(cur.streak) + 1 : 0;
  const { raw, parts, diff_mult, qualified } = vpForMatch({ ...match, streakAfter });
  const usedToday = cur.vp_day === dayKey ? Number(cur.vp_today) : 0;
  const granted = Math.max(0, Math.min(raw, VP_DAILY_CAP - usedToday));
  const next = {
    vp: Number(cur.vp) + granted,
    vp_spent: Number(cur.vp_spent),
    vp_today: usedToday + granted,
    streak: streakAfter,
    best_streak: Math.max(Number(cur.best_streak), streakAfter),
  };
  await queryTurso(
    `INSERT INTO player_vp (season_id, player_id, vp, vp_spent, vp_today, vp_day, streak, best_streak, updated_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
     ON CONFLICT(season_id, player_id) DO UPDATE SET
       vp = excluded.vp, vp_today = excluded.vp_today, vp_day = excluded.vp_day,
       streak = excluded.streak, best_streak = excluded.best_streak, updated_at = excluded.updated_at`,
    [seasonId, playerId, next.vp, next.vp_spent, next.vp_today, dayKey, next.streak, next.best_streak, nowIso]
  );
  return {
    vp_delta: granted,
    vp_raw: raw,
    vp_capped: granted < raw,
    vp_parts: parts,
    diff_mult,
    qualified,
    vp_total: next.vp - next.vp_spent,
    streak: next.streak,
    best_streak: next.best_streak,
  };
}

export async function getVpSummary(queryTurso, seasonId, playerId) {
  const rows = await queryTurso(
    `SELECT vp, vp_spent, vp_today, vp_day, streak, best_streak FROM player_vp
     WHERE season_id = ? AND player_id = ? LIMIT 1`,
    [seasonId, playerId]
  );
  const r = rows[0];
  if (!r) return { vp_total: 0, vp_today: 0, streak: 0, best_streak: 0 };
  return {
    vp_total: Number(r.vp) - Number(r.vp_spent),
    vp_today: Number(r.vp_today),
    vp_day: r.vp_day,
    streak: Number(r.streak),
    best_streak: Number(r.best_streak),
  };
}
