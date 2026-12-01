// Victory Point (VP) — mata uang prestasi musiman. Server yang menghitung; klien hanya melapor hasil match.
export const VP_DAILY_CAP = 300;

const MODE_BASE = { tdm: 20, br: 30, racing: 15, survival: 20, bomb: 20, flags: 20, kill: 20, koth: 20, tank: 20 };

export function vpForMatch({ mode, won, kills, basesDestroyed, bossKills, mvp, streakAfter }) {
  if (!won) return { raw: 3, parts: { lose: 3 } };
  const base = MODE_BASE[String(mode)] ?? 15;
  const parts = {
    win: base,
    kills: Math.min(kills * 5, 25),
    bases: basesDestroyed * 10,
    boss: bossKills * 10,
    mvp: mvp ? 10 : 0,
    streak: streakAfter === 3 ? 10 : (streakAfter >= 5 && streakAfter % 5 === 0 ? 25 : 0),
  };
  const raw = Object.values(parts).reduce((a, b) => a + b, 0);
  return { raw, parts };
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
  const { raw, parts } = vpForMatch({ ...match, streakAfter });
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
