import {
  computeTier,
  ensureActiveSeason,
  ensureDailyMissions,
  getActiveEvent,
  getDayKeyWib,
  queryTurso,
  setCors,
  verifyOptionalSignature,
} from "./_turso.js";
import { applyVp, getVpSummary } from "./_vp.js";

function clampInt(val, min, max, fallback = 0) {
  const n = Number(val);
  if (!Number.isFinite(n)) return fallback;
  return Math.max(min, Math.min(max, Math.round(n)));
}

export default async function handler(req, res) {
  setCors(res);
  if (req.method === "OPTIONS") return res.status(200).end();
  if (req.method !== "POST") return res.status(405).json({ ok: false, error: "Method not allowed" });

  try {
    const rawBody = typeof req.body === "string" ? req.body : JSON.stringify(req.body || {});
    if (!verifyOptionalSignature(req, rawBody)) {
      return res.status(401).json({ ok: false, error: "Invalid signature" });
    }

    const body = typeof req.body === "string" ? JSON.parse(rawBody || "{}") : (req.body || {});
    const playerId = String(body.player_id || "").trim().slice(0, 64);
    if (!playerId) {
      return res.status(400).json({ ok: false, error: "player_id wajib diisi" });
    }

    const nickname = String(body.nickname || playerId).trim().slice(0, 24) || playerId;
    const avatarColor = clampInt(body.avatar_color, 0, 3, 0);
    const mode = String(body.mode || "tdm").trim().slice(0, 20);
    const mapId = String(body.map_id || "island").trim().slice(0, 24);
    const won = body.won ? 1 : 0;

    const rawXpDelta = clampInt(body.xp_delta, -250, 1000, won ? 60 : 15);
    const kills = clampInt(body.kills, 0, 100, 0);
    const basesDestroyed = clampInt(body.bases_destroyed, 0, 10, 0);
    const bossKills = clampInt(body.boss_kills, 0, 10, 0);
    const matchId = String(body.match_id || `${playerId}-${Date.now()}-${Math.random().toString(36).slice(2, 7)}`).slice(0, 80);

    const season = await ensureActiveSeason();
    const activeEvent = await getActiveEvent();
    const xpMult = activeEvent ? Math.max(0.5, Math.min(5.0, Number(activeEvent.xp_mult) || 1.0)) : 1.0;
    const rpMult = activeEvent ? Math.max(0.5, Math.min(5.0, Number(activeEvent.rp_mult) || 1.0)) : 1.0;
    const bonusXp = activeEvent ? clampInt(activeEvent.bonus_xp, 0, 500, 0) : 0;
    const bonusRp = activeEvent ? clampInt(activeEvent.bonus_rp, 0, 200, 0) : 0;

    const finalXpDelta = Math.round(rawXpDelta * xpMult) + (won ? bonusXp : Math.floor(bonusXp * 0.25));
    const nowIso = new Date().toISOString();
    const dayKey = getDayKeyWib(new Date());

    // Idempoten: match_id yang sama tidak boleh dihitung dua kali (RP/XP/VP/misi)
    const dup = await queryTurso("SELECT 1 AS x FROM match_history WHERE match_id = ? LIMIT 1", [matchId]);
    if (dup.length > 0) {
      const sr = await queryTurso(
        "SELECT rank_points, tier FROM season_ranks WHERE season_id = ? AND player_id = ? LIMIT 1",
        [season.season_id, playerId]
      );
      const vpSum = await getVpSummary(queryTurso, season.season_id, playerId);
      return res.status(200).json({
        ok: true, duplicate: true, match_id: matchId, season: season.season_id,
        rank_points: sr[0]?.rank_points ?? 100, tier: sr[0]?.tier || "Bronze", vp_delta: 0, ...vpSum,
      });
    }

    // 1. Upsert profil pemain & akumulasi XP/win
    await queryTurso(
      `INSERT INTO players (player_id, nickname, avatar_color, total_xp, lifetime_wins, lifetime_matches, updated_at)
       VALUES (?, ?, ?, MAX(0, ?), ?, 1, ?)
       ON CONFLICT(player_id) DO UPDATE SET
         nickname = excluded.nickname,
         avatar_color = excluded.avatar_color,
         total_xp = MAX(0, players.total_xp + excluded.total_xp),
         lifetime_wins = players.lifetime_wins + excluded.lifetime_wins,
         lifetime_matches = players.lifetime_matches + 1,
         updated_at = excluded.updated_at`,
      [playerId, nickname, avatarColor, finalXpDelta, won, nowIso]
    );

    // 2. Hitung perubahan Rank Points (RP) musim aktif + event multiplier/bonus
    const baseRpGain = won
      ? 25 + kills * 3 + basesDestroyed * 10 + bossKills * 12
      : Math.max(-15, -10 + kills * 2 + basesDestroyed * 5);
    const rpGain = Math.round(baseRpGain * rpMult) + (won ? bonusRp : 0);

    const existingSeason = await queryTurso(
      `SELECT rank_points, wins, matches_played FROM season_ranks
       WHERE season_id = ? AND player_id = ? LIMIT 1`,
      [season.season_id, playerId]
    );
    const prevRp = existingSeason.length > 0 ? Number(existingSeason[0].rank_points) : 100;
    const nextRp = Math.max(0, prevRp + rpGain);
    const nextTier = computeTier(nextRp);
    const nextWins = (existingSeason.length > 0 ? Number(existingSeason[0].wins) : 0) + won;
    const nextMatches = (existingSeason.length > 0 ? Number(existingSeason[0].matches_played) : 0) + 1;

    await queryTurso(
      `INSERT INTO season_ranks (season_id, player_id, rank_points, tier, wins, matches_played, updated_at)
       VALUES (?, ?, ?, ?, ?, ?, ?)
       ON CONFLICT(season_id, player_id) DO UPDATE SET
         rank_points = excluded.rank_points,
         tier = excluded.tier,
         wins = excluded.wins,
         matches_played = excluded.matches_played,
         updated_at = excluded.updated_at`,
      [season.season_id, playerId, nextRp, nextTier, nextWins, nextMatches, nowIso]
    );

    // 3. Simpan riwayat pertandingan (idempotent via match_id)
    await queryTurso(
      `INSERT OR IGNORE INTO match_history
       (match_id, player_id, season_id, mode, map_id, won, xp_delta, rp_delta, kills, bases_destroyed, created_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [matchId, playerId, season.season_id, mode, mapId, won, finalXpDelta, rpGain, kills, basesDestroyed, nowIso]
    );

    // 4. Update rekam jejak Head-to-Head terhadap rival player lain (jika ada)
    const rivals = Array.isArray(body.rivals) ? body.rivals : [];
    for (const rv of rivals) {
      if (!rv || typeof rv !== "object") continue;
      const oppId = String(rv.opponent_id || "").trim().slice(0, 64);
      if (!oppId || oppId === playerId) continue;
      const oppName = String(rv.opponent_name || oppId).trim().slice(0, 24) || oppId;
      const rWin = rv.won ? 1 : 0;
      const rLoss = rv.won ? 0 : 1;
      const kOnOpp = clampInt(rv.kills_on_opp, 0, 50, 0);
      const dByOpp = clampInt(rv.deaths_by_opp, 0, 50, 0);

      await queryTurso(
        `INSERT INTO player_rivals
         (player_id, opponent_id, opponent_name, wins, losses, kills_on_opp, deaths_by_opp, last_match_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT(player_id, opponent_id) DO UPDATE SET
           opponent_name = excluded.opponent_name,
           wins = player_rivals.wins + excluded.wins,
           losses = player_rivals.losses + excluded.losses,
           kills_on_opp = player_rivals.kills_on_opp + excluded.kills_on_opp,
           deaths_by_opp = player_rivals.deaths_by_opp + excluded.deaths_by_opp,
           last_match_at = excluded.last_match_at`,
        [playerId, oppId, oppName, rWin, rLoss, kOnOpp, dByOpp, nowIso]
      );
    }

    // 5. Update progres misi harian berdasarkan template aktif
    const missionsList = await ensureDailyMissions(playerId, dayKey);
    const objDelta = basesDestroyed + bossKills;
    for (const m of missionsList) {
      const metric = String(m.metric || "wins");
      let inc = 0;
      if (metric === "wins" && won) inc = 1;
      else if (metric === "matches") inc = 1;
      else if (metric === "objectives" && objDelta > 0) inc = objDelta;
      else if (metric === "kills" && kills > 0) inc = kills;
      else if (metric === "bases" && basesDestroyed > 0) inc = basesDestroyed;
      else if (metric === "bosses" && bossKills > 0) inc = bossKills;
      else if (String(m.mission_id) === "win_any" && won) inc = 1;
      else if (String(m.mission_id) === "destroy_obj" && objDelta > 0) inc = objDelta;
      else if (String(m.mission_id) === "elim_rivals" && kills > 0) inc = kills;

      if (inc > 0) {
        await queryTurso(
          `UPDATE player_daily_missions
           SET progress = MIN(target, progress + ?), updated_at = ?
           WHERE day_key = ? AND player_id = ? AND mission_id = ?`,
          [inc, nowIso, dayKey, playerId, String(m.mission_id)]
        );
      }
    }

    const vpRes = await applyVp(queryTurso, {
      seasonId: season.season_id, playerId, dayKey, nowIso,
      match: { mode, won: !!won, kills, basesDestroyed, bossKills, mvp: !!body.mvp },
    });

    const missions = await ensureDailyMissions(playerId, dayKey);
    return res.status(200).json({
      ...vpRes,
      ok: true,
      match_id: matchId,
      season: season.season_id,
      active_event: activeEvent,
      xp_delta: finalXpDelta,
      rank_points: nextRp,
      rp_delta: rpGain,
      tier: nextTier,
      missions,
    });
  } catch (err) {
    return res.status(500).json({ ok: false, error: err.message });
  }
}
