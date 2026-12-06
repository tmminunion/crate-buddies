import { ensureActiveSeason, getLoginGateMode, queryTurso, setCors } from "./_turso.js";
import { getVpSummary } from "./_vp.js";
import { ensureAiAccounts, isAiPlayerId, maybeTickDynamicAiRanks } from "./_ai_accounts.js";

import { ensureLudoAi, maybeTickLudoAi } from "./_ludo_ai.js";
import { contentGame } from "./_game.js";
import { LUDO_GAME_ID, START_RP, getLudoBoard, ludoTier, rankConfig, readGameId } from "./_ludo_rank.js";

export default async function handler(req, res) {
  setCors(res);
  if (req.method === "OPTIONS") return res.status(200).end();
  if (req.method !== "GET") return res.status(405).json({ ok: false, error: "Method not allowed" });

  try {
    const season = await ensureActiveSeason(contentGame(req));
    const isLudo = readGameId(req) === LUDO_GAME_ID;
    if (!isLudo) {
      // AI The Cup Tip hanya relevan untuk game ini; permintaan Ludo tidak boleh menunggunya
      await ensureAiAccounts(season.season_id);
      await maybeTickDynamicAiRanks(season.season_id);
    }
    const limit = Math.max(1, Math.min(100, parseInt(req.query?.limit || "25", 10) || 25));
    const playerId = String(req.query?.player_id || "").trim();

    if (isLudo) {
      await ensureLudoAi(season.season_id); // 0 query pada instance yang sudah hangat
      // simulasi AI jalan PARALEL dengan pembacaan papan (bukan sebelum/sesudahnya); gagal simulasi tidak menggagalkan respons
      const [board, loginGateMode] = await Promise.all([
        getLudoBoard(season.season_id, playerId, limit),
        getLoginGateMode(LUDO_GAME_ID),
        maybeTickLudoAi(season.season_id).catch(() => {}),
      ]);
      const { leaderboard, mine, rivals } = board;
      let player = null;
      if (playerId) {
        const p = (await queryTurso(
          `SELECT player_id, nickname, avatar_color, avatar_id, frame_id, total_xp, lifetime_wins, lifetime_matches
           FROM players WHERE player_id = ? LIMIT 1`, [playerId]))[0];
        player = {
          ...(p || { player_id: playerId, nickname: playerId }),
          rank_points: mine?.rank_points ?? START_RP,
          tier: mine?.tier || ludoTier(START_RP),
          unranked: !mine,
          season_wins: mine?.wins ?? 0,
          season_matches: mine?.matches_played ?? 0,
          ...(await getVpSummary(queryTurso, season.season_id, playerId)),
        };
      }
      return res.status(200).json({ ok: true, season, game_id: LUDO_GAME_ID, app_config: { login_gate_mode: loginGateMode, ludo_rank: rankConfig() }, leaderboard, player, rivals });
    }

    const rows = await queryTurso(
      `SELECT
         sr.player_id,
         COALESCE(p.nickname, sr.player_id) AS nickname,
         COALESCE(p.avatar_color, 0) AS avatar_color,
         COALESCE(p.avatar_id, 'av_01') AS avatar_id,
         COALESCE(p.frame_id, 'cyan') AS frame_id,
         sr.rank_points,
         sr.tier,
         sr.wins,
         sr.matches_played,
         COALESCE(p.total_xp, 0) AS total_xp
       FROM season_ranks sr
       LEFT JOIN players p ON p.player_id = sr.player_id
       WHERE sr.season_id = ?
       ORDER BY sr.rank_points DESC, sr.wins DESC, total_xp DESC
       LIMIT ?`,
      [season.season_id, limit]
    );

    const leaderboard = rows.map((r, index) => ({
      rank: index + 1,
      is_ai: isAiPlayerId(r.player_id),
      ...r,
    }));

    let playerSummary = null;
    let rivals = [];
    if (playerId) {
      const pRows = await queryTurso(
        `SELECT player_id, nickname, avatar_color, avatar_id, frame_id, total_xp, lifetime_wins, lifetime_matches
         FROM players WHERE player_id = ? LIMIT 1`,
        [playerId]
      );
      const sRows = await queryTurso(
        `SELECT rank_points, tier, wins, matches_played
         FROM season_ranks WHERE season_id = ? AND player_id = ? LIMIT 1`,
        [season.season_id, playerId]
      );
      const rRows = await queryTurso(
        `SELECT opponent_id, opponent_name, wins, losses, kills_on_opp, deaths_by_opp, last_match_at
         FROM player_rivals
         WHERE player_id = ?
         ORDER BY (wins + losses) DESC, last_match_at DESC
         LIMIT 15`,
        [playerId]
      );
      rivals = rRows;
      if (pRows.length > 0 || sRows.length > 0) {
        playerSummary = {
          player_id: playerId,
          nickname: pRows[0]?.nickname || playerId,
          avatar_color: pRows[0]?.avatar_color ?? 0,
          avatar_id: pRows[0]?.avatar_id || 'av_01',
          frame_id: pRows[0]?.frame_id || 'cyan',
          total_xp: pRows[0]?.total_xp ?? 0,
          lifetime_wins: pRows[0]?.lifetime_wins ?? 0,
          lifetime_matches: pRows[0]?.lifetime_matches ?? 0,
          rank_points: sRows[0]?.rank_points ?? 100,
          tier: sRows[0]?.tier || "Bronze",
          season_wins: sRows[0]?.wins ?? 0,
          season_matches: sRows[0]?.matches_played ?? 0,
          ...(await getVpSummary(queryTurso, season.season_id, playerId)),
        };
      }
    }

    const loginGateMode = await getLoginGateMode("cuptip");
    return res.status(200).json({
      ok: true,
      season,
      app_config: { login_gate_mode: loginGateMode },
      leaderboard,
      player: playerSummary,
      rivals,
    });
  } catch (err) {
    return res.status(500).json({ ok: false, error: err.message });
  }
}
