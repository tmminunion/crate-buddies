// 144 akun AI khusus 3D Ludo (12 x 12 nama). Disimpan di game_ranks, terpisah dari AI The Cup Tip.
import { queryTurso } from "./_turso.js";
import { LUDO_GAME_ID, START_RP, getLudoRank, ludoDelta, ludoTier, saveRank, startingRank } from "./_ludo_rank.js";

const A = ["Raja", "Ratu", "Naga", "Elang", "Macan", "Singa", "Panda", "Rubah", "Kobra", "Garuda", "Ninja", "Bintang"];
const B = ["Dadu", "Emas", "Neon", "Turbo", "Petir", "Badai", "Api", "Salju", "Sakti", "Jagoan", "Kilat", "Hoki"];
const FRAMES = ["cyan", "gold", "crimson", "emerald", "violet", "blaze"];
// [jumlah, LP minimum, LP maksimum] dari tier tertinggi ke terendah
const SPREAD = [[4, 1900, 2150], [10, 1400, 1899], [22, 1000, 1399], [36, 700, 999], [56, 300, 699], [16, 150, 299]];

export const LUDO_AI = (() => {
  const lp = SPREAD.flatMap(([n, lo, hi]) => Array.from({ length: n }, (_, i) => lo + Math.round(((hi - lo) * i) / n)));
  return lp.map((rp, i) => {
    const k = (i * 53) % 144; // acak tetap: setiap kombinasi nama terpakai tepat sekali
    return {
      player_id: `ai-bot-l${String(i + 1).padStart(3, "0")}`,
      nickname: A[Math.floor(k / 12)] + B[k % 12],
      avatar_id: `av_${String((k % 50) + 1).padStart(2, "0")}`,
      frame_id: FRAMES[k % 6],
      avatar_color: k % 4,
      initial_rp: rp,
    };
  });
})();

const seeded = new Set();

export async function ensureLudoAi(seasonId) {
  if (seeded.has(seasonId)) return;
  const now = new Date().toISOString();
  for (let s = 0; s < LUDO_AI.length; s += 24) {
    const part = LUDO_AI.slice(s, s + 24);
    await queryTurso(
      `INSERT OR IGNORE INTO players (player_id, nickname, avatar_color, avatar_id, frame_id, total_xp, lifetime_wins, lifetime_matches, updated_at)
       VALUES ${part.map(() => "(?, ?, ?, ?, ?, 0, 0, 0, ?)").join(", ")}`,
      part.flatMap((a) => [a.player_id, a.nickname, a.avatar_color, a.avatar_id, a.frame_id, now])
    );
    await queryTurso(
      `INSERT OR IGNORE INTO game_ranks (game_id, season_id, player_id, rank_points, tier, wins, matches_played, updated_at)
       VALUES ${part.map(() => "(?, ?, ?, ?, ?, 0, 0, ?)").join(", ")}`,
      part.flatMap((a) => [LUDO_GAME_ID, seasonId, a.player_id, a.initial_rp, ludoTier(a.initial_rp), now])
    );
  }
  seeded.add(seasonId);
}

// Lawan acak, condong ke AI yang LP-nya dekat dengan pemain
export async function pickLudoOpponents(seasonId, playerId, count = 3) {
  await ensureLudoAi(seasonId);
  const mine = playerId ? await getLudoRank(seasonId, playerId) : null;
  const target = Number(mine?.rank_points ?? START_RP);
  const rows = await queryTurso(
    `SELECT g.player_id, p.nickname, p.avatar_color, p.avatar_id, p.frame_id, g.rank_points, g.tier, g.wins, g.matches_played, p.total_xp
     FROM game_ranks g JOIN players p ON p.player_id = g.player_id
     WHERE g.game_id = ? AND g.season_id = ? AND g.player_id LIKE 'ai-bot-l%'`,
    [LUDO_GAME_ID, seasonId]
  );
  return rows
    .map((row) => ({ row, score: Math.abs(Number(row.rank_points) - target) + Math.random() * 300 }))
    .sort((a, b) => a.score - b.score)
    .slice(0, count)
    .map(({ row }) => ({ ...row, is_ai: true }));
}

const LEVEL_MULT = { easy: 0.5, mudah: 0.5, hard: 1.25, sulit: 1.25 };

// Match lawan AI: LP pemain dan AI berubah dari urutan finis. Pengali level hanya untuk poin tambah.
export async function applyLudoSolo(seasonId, playerId, body, nowIso) {
  if (!(Number(body.duration_s) >= 60)) return { ranked: false, reason: "match_terlalu_singkat" };
  const list = Array.isArray(body.ai_participants) ? body.ai_participants.slice(0, 3) : [];
  const seats = [{ player_id: playerId, placement: body.placement, captures: body.kills },
    ...list.map((a) => ({ player_id: String(a?.player_id || ""), placement: a?.placement, captures: a?.kills }))];
  const known = new Set(LUDO_AI.map((a) => a.player_id));
  const places = seats.map((s) => Number(s.placement)).sort((a, b) => a - b);
  if (seats.length < 2 || !seats.slice(1).every((s) => known.has(s.player_id)) ||
      new Set(seats.map((s) => s.player_id)).size !== seats.length || !places.every((p, i) => p === i + 1)) {
    return { ranked: false, reason: "data_lawan_tidak_sah" };
  }
  await ensureLudoAi(seasonId);
  const mult = LEVEL_MULT[String(body.difficulty || "").toLowerCase()] || 1;
  const changes = [];
  for (const s of seats) {
    const prev = await startingRank(seasonId, s.player_id);
    const before = Number(prev.rank_points);
    let delta = ludoDelta(before, seats.length, Number(s.placement) - 1, Math.round(Number(s.captures) || 0), false);
    if (delta > 0) delta = Math.round(delta * mult);
    const after = Math.max(0, before + delta);
    await saveRank(seasonId, s.player_id, after, Number(prev.wins) + (Number(s.placement) === 1 ? 1 : 0), Number(prev.matches_played) + 1, nowIso);
    changes.push({ player_id: s.player_id, placement: Number(s.placement), rp_before: before, rp_after: after, rp_delta: after - before, tier: ludoTier(after) });
  }
  await simulateLudoAi(seasonId, 2, seats.map((s) => s.player_id));
  return { ranked: true, changes };
}

// Match 4 pemain antar AI. LP sedikit memengaruhi hasil; unsur acak kuat agar terjadi salip-menyalip.
export async function simulateLudoAi(seasonId, matches = 2, excludeIds = []) {
  await ensureLudoAi(seasonId);
  const skip = new Set(excludeIds);
  const pool = LUDO_AI.map((a) => a.player_id).filter((id) => !skip.has(id)).sort(() => Math.random() - 0.5);
  const now = new Date().toISOString();
  for (let m = 0; m < matches; m++) {
    const group = [];
    for (const id of pool.slice(m * 4, m * 4 + 4)) {
      const prev = await startingRank(seasonId, id);
      group.push({ id, prev, perf: Number(prev.rank_points) * 0.15 + Math.random() * 300 });
    }
    group.sort((a, b) => b.perf - a.perf);
    for (const [i, g] of group.entries()) {
      const before = Number(g.prev.rank_points);
      const captures = Math.floor(Math.random() * (4 - i));
      const after = Math.max(0, before + ludoDelta(before, group.length, i, captures, false));
      await saveRank(seasonId, g.id, after, Number(g.prev.wins) + (i === 0 ? 1 : 0), Number(g.prev.matches_played) + 1, now);
    }
  }
}

// Dipicu saat leaderboard dibuka, paling sering sekali per 3 menit per instance server
let lastTick = 0;
export async function maybeTickLudoAi(seasonId) {
  if (Date.now() - lastTick < 180000) return;
  lastTick = Date.now();
  await simulateLudoAi(seasonId, 2);
}
