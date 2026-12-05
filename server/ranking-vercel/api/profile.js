import { ensureActiveSeason, queryTurso, setCors } from "./_turso.js";
import { LUDO_GAME_ID, START_RP, getLudoRank, ludoTier, readGameId } from "./_ludo_rank.js";
import { getVpSummary, VP_DAILY_CAP } from "./_vp.js";
import { contentGame } from "./_game.js";
import { ensureShopCatalog, getPlayerShopState } from "./_shop.js";

function cleanId(val, fallback) {
  const s = String(val || "").trim().replace(/[^a-zA-Z0-9_-]/g, "").slice(0, 24);
  return s || fallback;
}

// GET /api/profile?player_id=<id> — ringkasan profil + avatar/frame + XP/RP/VP/peringkat musim
// POST /api/profile — simpan perubahan nickname, avatar_color, avatar_id, frame_id ke Turso
export default async function handler(req, res) {
  setCors(res);
  if (req.method === "OPTIONS") return res.status(200).end();

  try {
    if (req.method === "POST") {
      const body = typeof req.body === "string" ? JSON.parse(req.body || "{}") : (req.body || {});
      const playerId = String(body.player_id || "").trim().slice(0, 64);
      if (!playerId) return res.status(400).json({ ok: false, error: "player_id wajib diisi" });
      const nickname = String(body.nickname || "Cup Buddy").trim().slice(0, 20) || "Cup Buddy";
      const avatarColor = Math.max(0, Math.min(3, parseInt(body.avatar_color ?? 0, 10) || 0));
      const avatarId = cleanId(body.avatar_id, "av_01");
      const frameId = cleanId(body.frame_id, "cyan");
      const nowIso = new Date().toISOString();

      await queryTurso(
        `INSERT INTO players (player_id, nickname, avatar_color, avatar_id, frame_id, total_xp, lifetime_wins, lifetime_matches, updated_at)
         VALUES (?, ?, ?, ?, ?, 0, 0, 0, ?)
         ON CONFLICT(player_id) DO UPDATE SET
           nickname = excluded.nickname,
           avatar_color = excluded.avatar_color,
           avatar_id = excluded.avatar_id,
           frame_id = excluded.frame_id,
           updated_at = excluded.updated_at`,
        [playerId, nickname, avatarColor, avatarId, frameId, nowIso]
      );

      return res.status(200).json({
        ok: true,
        player: {
          player_id: playerId,
          nickname,
          avatar_color: avatarColor,
          avatar_id: avatarId,
          frame_id: frameId,
          updated_at: nowIso,
        },
      });
    }

    if (req.method !== "GET") return res.status(405).json({ ok: false, error: "Method not allowed" });

    const playerId = String(req.query?.player_id || "").trim().slice(0, 64);
    if (!playerId) return res.status(400).json({ ok: false, error: "player_id wajib diisi" });
    const season = await ensureActiveSeason(contentGame(req));
    const p = await queryTurso(
      `SELECT nickname, avatar_color, COALESCE(avatar_id, 'av_01') AS avatar_id, COALESCE(frame_id, 'cyan') AS frame_id,
              total_xp, lifetime_wins, lifetime_matches
       FROM players WHERE player_id = ? LIMIT 1`,
      [playerId]
    );
    const isLudo = readGameId(req) === LUDO_GAME_ID;
    const ludo = isLudo ? await getLudoRank(season.season_id, playerId) : null;
    const s = isLudo ? (ludo ? [ludo] : []) : await queryTurso(
      `SELECT rank_points, tier, wins, matches_played FROM season_ranks WHERE season_id = ? AND player_id = ? LIMIT 1`,
      [season.season_id, playerId]
    );
    let rank = null;
    if (s[0]) {
      const r = isLudo
        ? await queryTurso(
          `SELECT COUNT(*) AS higher FROM game_ranks WHERE game_id = ? AND season_id = ? AND rank_points > ?`,
          [LUDO_GAME_ID, season.season_id, Number(s[0].rank_points)]
        )
        : await queryTurso(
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
        avatar_id: p[0]?.avatar_id || "av_01",
        frame_id: p[0]?.frame_id || "cyan",
        total_xp: p[0]?.total_xp ?? 0,
        lifetime_wins: p[0]?.lifetime_wins ?? 0,
        lifetime_matches: p[0]?.lifetime_matches ?? 0,
        rank_points: s[0]?.rank_points ?? (isLudo ? START_RP : 100),
        tier: s[0]?.tier || (isLudo ? ludoTier(START_RP) : "Bronze"),
        ...(isLudo ? { unranked: !ludo } : {}),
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
