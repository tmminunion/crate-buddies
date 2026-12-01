import { ensureActiveSeason, queryTurso, setCors } from "./_turso.js";
import { getVpSummary, VP_DAILY_CAP } from "./_vp.js";
import { ensureShopCatalog, getPlayerShopState } from "./_shop.js";

// GET /api/profile?player_id=<id> — ringkasan: XP, RP/tier, VP, streak, peringkat musim
export default async function handler(req, res) {
  setCors(res);
  if (req.method === "OPTIONS") return res.status(200).end();
  if (req.method !== "GET") return res.status(405).json({ ok: false, error: "Method not allowed" });
  try {
    const playerId = String(req.query?.player_id || "").trim().slice(0, 64);
    if (!playerId) return res.status(400).json({ ok: false, error: "player_id wajib diisi" });
    const season = await ensureActiveSeason();
    const p = await queryTurso(
      `SELECT nickname, avatar_color, total_xp, lifetime_wins, lifetime_matches FROM players WHERE player_id = ? LIMIT 1`,
      [playerId]
    );
    const s = await queryTurso(
      `SELECT rank_points, tier, wins, matches_played FROM season_ranks WHERE season_id = ? AND player_id = ? LIMIT 1`,
      [season.season_id, playerId]
    );
    let rank = null;
    if (s[0]) {
      const r = await queryTurso(
        `SELECT COUNT(*) AS higher FROM season_ranks WHERE season_id = ? AND rank_points > ?`,
        [season.season_id, Number(s[0].rank_points)]
      );
      rank = Number(r[0]?.higher || 0) + 1;
    }
    const vp = await getVpSummary(queryTurso, season.season_id, playerId);
    await ensureShopCatalog(queryTurso);
    const shopState = await getPlayerShopState(queryTurso, season.season_id, playerId);
    return res.status(200).json({
      ok: true,
      season,
      vp_daily_cap: VP_DAILY_CAP,
      player: {
        player_id: playerId,
        nickname: p[0]?.nickname || playerId,
        avatar_color: p[0]?.avatar_color ?? 0,
        total_xp: p[0]?.total_xp ?? 0,
        lifetime_wins: p[0]?.lifetime_wins ?? 0,
        lifetime_matches: p[0]?.lifetime_matches ?? 0,
        rank_points: s[0]?.rank_points ?? 100,
        tier: s[0]?.tier || "Bronze",
        season_wins: s[0]?.wins ?? 0,
        season_matches: s[0]?.matches_played ?? 0,
        season_rank: rank,
        loadout: shopState.loadout,
        ...vp,
      },
    });
  } catch (err) {
    return res.status(500).json({ ok: false, error: err.message });
  }
}
