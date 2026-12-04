// 144 akun AI khusus 3D Ludo (12 x 12 nama). Disimpan di game_ranks, terpisah dari AI The Cup Tip.
import { queryTurso } from "./_turso.js";
import { LUDO_GAME_ID, ludoTier } from "./_ludo_rank.js";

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
