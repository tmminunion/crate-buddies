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
import {
  ALLOWED_MODES,
  MIN_VALID_DURATION_S,
  MODE_BASE,
  applyVp,
  difficultyMultiplier,
  getVpSummary,
  normalizeDifficulty,
  placementBonusVp,
} from "./_vp.js";
import {
  computeAiMatchDelta,
  ensureAiAccounts,
  findAiAccount,
  isAiPlayerId,
  pickRandomServerAiOpponents,
  simulateBackgroundAiMatches,
} from "./_ai_accounts.js";

import { applyLudoSolo, pickLudoOpponents } from "./_ludo_ai.js";
import { contentGame } from "./_game.js";
import { LUDO_GAME_ID, START_RP, missionsForGame, getLudoRank, ludoTier, rankConfig, readGameId, submitLudoReport } from "./_ludo_rank.js";

function clampInt(val, min, max, fallback = 0) {
  const n = Number(val);
  if (!Number.isFinite(n)) return fallback;
  return Math.max(min, Math.min(max, Math.round(n)));
}

export default async function handler(req, res) {
  setCors(res);
  if (req.method === "OPTIONS") return res.status(200).end();

  // GET /api/match?player_id=...&count=3 — Matchmaking server: pilih 3 akun AI acak live dari 100 akun AI
  if (req.method === "GET") {
    try {
      const season = await ensureActiveSeason(contentGame(req));
      const playerId = String(req.query?.player_id || "").trim().slice(0, 64);
      const count = clampInt(req.query?.count, 1, 6, 3);
      if (readGameId(req) === LUDO_GAME_ID) {
        const opponents = await pickLudoOpponents(season.season_id, playerId, count);
        return res.status(200).json({ ok: true, season: season.season_id, game_id: LUDO_GAME_ID, opponents });
      }
      let playerRp = 100;
      if (playerId) {
        const sr = await queryTurso(
          "SELECT rank_points FROM season_ranks WHERE season_id = ? AND player_id = ? LIMIT 1",
          [season.season_id, playerId]
        );
        if (sr.length > 0) {
          playerRp = Number(sr[0].rank_points ?? 100);
        }
      }
      const opponents = await pickRandomServerAiOpponents(season.season_id, playerRp, count);
      return res.status(200).json({
        ok: true,
        season: season.season_id,
        opponents,
      });
    } catch (err) {
      return res.status(500).json({ ok: false, error: err.message });
    }
  }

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
    const rawMode = String(body.mode || "tdm").trim().toLowerCase().slice(0, 20);
    const mode = ALLOWED_MODES.has(rawMode) ? rawMode : "tdm";
    const mapId = String(body.map_id || "island").trim().slice(0, 24) || "island";
    const won = body.won ? 1 : 0;

    const difficulty = normalizeDifficulty(body.difficulty || "normal");
    const diffMult = difficultyMultiplier(difficulty);
    const durationS = clampInt(body.duration_s, 0, 7200, 0);
    const placement = clampInt(body.placement, 0, 100, 0);
    const assists = clampInt(body.assists, 0, 100, 0);
    const deaths = clampInt(body.deaths, 0, 100, 0);

    // Batas kill per menit (maks 12 kill/menit, minimal 60s saat menghitung rate) & batas objektif
    const effectiveMinutes = Math.max(1.0, durationS / 60.0);
    const maxKillsByRate = Math.max(4, Math.ceil(effectiveMinutes * 12));
    const kills = clampInt(body.kills, 0, Math.min(100, maxKillsByRate), 0);
    const basesDestroyed = clampInt(body.bases_destroyed, 0, 10, 0);
    const bossKills = clampInt(body.boss_kills, 0, 10, 0);
    const objectives = clampInt(body.objectives, 0, 50, basesDestroyed + bossKills);
    const effectiveObj = Math.min(50, Math.max(objectives, basesDestroyed + bossKills));

    const isShortMatch = durationS > 0 && durationS < MIN_VALID_DURATION_S;
    const rawXpDelta = clampInt(body.xp_delta, -250, 1000, won ? 60 : 15);
    const matchId = String(body.match_id || `${playerId}-${Date.now()}-${Math.random().toString(36).slice(2, 7)}`).slice(0, 80);

    const isLudo = readGameId(req, body) === LUDO_GAME_ID;
    const game0 = contentGame(req, body);
    const season = await ensureActiveSeason(game0);
    await ensureAiAccounts(season.season_id);
    const game = contentGame(req, body);
    const activeEvent = await getActiveEvent(game);
    const xpMult = activeEvent ? Math.max(0.5, Math.min(5.0, Number(activeEvent.xp_mult) || 1.0)) : 1.0;
    const rpMult = activeEvent ? Math.max(0.5, Math.min(5.0, Number(activeEvent.rp_mult) || 1.0)) : 1.0;
    const bonusXp = activeEvent ? clampInt(activeEvent.bonus_xp, 0, 500, 0) : 0;
    const bonusRp = activeEvent ? clampInt(activeEvent.bonus_rp, 0, 200, 0) : 0;

    const scaledXp = Math.round(rawXpDelta * diffMult);
    const finalXpDelta = isShortMatch
      ? 0
      : Math.round(scaledXp * xpMult) + (won ? bonusXp : Math.floor(bonusXp * 0.25));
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
      if (isLudo) {
        const mine = await getLudoRank(season.season_id, playerId);
        return res.status(200).json({
          ok: true, duplicate: true, match_id: matchId, season: season.season_id, ...vpSum,
          rank_points: mine?.rank_points ?? START_RP, tier: mine?.tier || ludoTier(START_RP), unranked: !mine, vp_delta: 0,
        });
      }
      return res.status(200).json({
        ok: true, duplicate: true, match_id: matchId, season: season.season_id,
        rank_points: sr[0]?.rank_points ?? 100, tier: sr[0]?.tier || "Bronze", vp_delta: 0, ...vpSum,
      });
    }

    // 1. Upsert profil pemain & akumulasi XP/win
    const avatarId = String(body.avatar_id || "").trim().replace(/[^a-zA-Z0-9_-]/g, "").slice(0, 24) || "av_01";
    const frameId = String(body.frame_id || "").trim().replace(/[^a-zA-Z0-9_-]/g, "").slice(0, 24) || "cyan";
    await queryTurso(
      `INSERT INTO players (player_id, nickname, avatar_color, avatar_id, frame_id, total_xp, lifetime_wins, lifetime_matches, updated_at)
       VALUES (?, ?, ?, ?, ?, MAX(0, ?), ?, 1, ?)
       ON CONFLICT(player_id) DO UPDATE SET
         nickname = excluded.nickname,
         avatar_color = excluded.avatar_color,
         avatar_id = CASE WHEN ? != '' THEN excluded.avatar_id ELSE players.avatar_id END,
         frame_id = CASE WHEN ? != '' THEN excluded.frame_id ELSE players.frame_id END,
         total_xp = MAX(0, players.total_xp + excluded.total_xp),
         lifetime_wins = players.lifetime_wins + excluded.lifetime_wins,
         lifetime_matches = players.lifetime_matches + 1,
         updated_at = excluded.updated_at`,
      [playerId, nickname, avatarColor, avatarId, frameId, finalXpDelta, won, nowIso, String(body.avatar_id || "").trim(), String(body.frame_id || "").trim()]
    );

    // 2. Hitung perubahan Rank Points (RP) dengan bobot mode, posisi, kesulitan AI & event
    const modeBaseRp = (MODE_BASE[mode] ?? 20) + 5;
    const posVp = placementBonusVp(mode, placement);
    const posRp = posVp > 0 ? Math.round(posVp * 0.75) : 0;
    const baseRpGain = isShortMatch
      ? 0
      : (won
        ? Math.round((modeBaseRp + kills * 3 + assists * 1 + basesDestroyed * 10 + bossKills * 12 + posRp) * diffMult)
        : Math.max(-15, Math.round((-10 + kills * 2 + assists * 1 + basesDestroyed * 5 + posRp) * diffMult)));
    const rpGain = isShortMatch ? 0 : Math.round(baseRpGain * rpMult) + (won ? bonusRp : 0);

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

    if (!isLudo) await queryTurso(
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

    // 3. Simpan riwayat pertandingan (idempotent via match_id, termasuk kolom statistik tambahan)
    await queryTurso(
      `INSERT OR IGNORE INTO match_history
       (match_id, player_id, season_id, mode, map_id, won, xp_delta, rp_delta, kills, bases_destroyed, deaths, duration_s, difficulty, created_at, game_id)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [matchId, playerId, season.season_id, mode, mapId, won, finalXpDelta, isLudo ? 0 : rpGain, kills, basesDestroyed, deaths, durationS, difficulty, nowIso, isLudo ? LUDO_GAME_ID : ""]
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

      const table = isLudo ? "game_rivals" : "player_rivals";
      await queryTurso(
        `INSERT INTO ${table}
         (${isLudo ? "game_id, " : ""}player_id, opponent_id, opponent_name, wins, losses, kills_on_opp, deaths_by_opp, last_match_at)
         VALUES (${isLudo ? "?, " : ""}?, ?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT(${isLudo ? "game_id, " : ""}player_id, opponent_id) DO UPDATE SET
           opponent_name = excluded.opponent_name,
           wins = ${table}.wins + excluded.wins,
           losses = ${table}.losses + excluded.losses,
           kills_on_opp = ${table}.kills_on_opp + excluded.kills_on_opp,
           deaths_by_opp = ${table}.deaths_by_opp + excluded.deaths_by_opp,
           last_match_at = excluded.last_match_at`,
        [...(isLudo ? [LUDO_GAME_ID] : []), playerId, oppId, oppName, rWin, rLoss, kOnOpp, dByOpp, nowIso]
      );
    }

    // 5. Update progres misi harian berdasarkan template aktif (cek mode_filter agar misi per-mode akurat)
    const missionsList = await ensureDailyMissions(playerId, dayKey, game);
    const validForMission = durationS === 0 || durationS >= 15;
    if (validForMission) {
      const objDelta = effectiveObj;
      for (const m of missionsList) {
        const modeFilter = String(m.mode_filter || "").trim().toLowerCase();
        if (modeFilter && modeFilter !== mode) continue;
        const metric = String(m.metric || "wins");
        let inc = 0;
        if (metric === "wins" && won) inc = 1;
        else if (metric === "matches") inc = 1;
        else if (metric === "podium_top3" && placement >= 1 && placement <= 3) inc = 1;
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
    }

    const vpRes = await applyVp(queryTurso, {
      seasonId: season.season_id,
      playerId,
      dayKey,
      nowIso,
      match: {
        mode,
        won: !!won,
        kills,
        basesDestroyed,
        bossKills,
        mvp: !!body.mvp,
        durationS,
        difficulty,
        placement,
      },
    });

    // 6. Update RP/XP akun AI yang ikut bertanding pada match 4-tim (1 Human + 3 AI)
    const aiUpdates = [];
    const rawAiList = !isLudo && Array.isArray(body.ai_participants) ? body.ai_participants.slice(0, 6) : [];
    const seenAiIds = new Set();
    for (const aiItem of rawAiList) {
      if (!aiItem || typeof aiItem !== "object") continue;
      const aiId = String(aiItem.player_id || "").trim().slice(0, 64);
      if (!isAiPlayerId(aiId) || seenAiIds.has(aiId)) continue;
      seenAiIds.add(aiId);

      const preset = findAiAccount(aiId);
      const aiNick = String(aiItem.nickname || preset?.nickname || aiId).trim().slice(0, 24) || aiId;
      const aiTeam = clampInt(aiItem.team, 1, 3, 1);
      const aiKills = clampInt(aiItem.kills, 0, 50, 0);
      const aiBases = clampInt(aiItem.bases_destroyed, 0, 4, 0);
      const aiPlacement = clampInt(aiItem.placement, 1, 4, aiItem.won ? 1 : 4);
      const aiWon = (aiItem.won || aiPlacement === 1) ? 1 : 0;

      const { rpDelta: baseAiRp, xpDelta: baseAiXp } = computeAiMatchDelta({
        mode,
        won: !!aiWon,
        placement: aiPlacement,
        kills: aiKills,
        basesDestroyed: aiBases,
        diffMult,
        isShortMatch,
        modeBase: MODE_BASE[mode] ?? 20,
      });
      const aiRpDelta = isShortMatch ? 0 : Math.round(baseAiRp * rpMult) + (aiWon ? bonusRp : 0);
      const aiXpDelta = isShortMatch ? 0 : Math.round(baseAiXp * xpMult) + (aiWon ? bonusXp : Math.floor(bonusXp * 0.25));

      const aiSeasonRows = await queryTurso(
        `SELECT rank_points, wins, matches_played FROM season_ranks
         WHERE season_id = ? AND player_id = ? LIMIT 1`,
        [season.season_id, aiId]
      );
      const aiPrevRp = aiSeasonRows.length > 0
        ? Number(aiSeasonRows[0].rank_points)
        : (preset ? preset.initial_rp : 100);
      const aiNextRp = Math.max(0, aiPrevRp + aiRpDelta);
      const aiNextTier = computeTier(aiNextRp);
      const aiNextWins = (aiSeasonRows.length > 0 ? Number(aiSeasonRows[0].wins) : 0) + aiWon;
      const aiNextMatches = (aiSeasonRows.length > 0 ? Number(aiSeasonRows[0].matches_played) : 0) + 1;

      await queryTurso(
        `INSERT INTO players (player_id, nickname, avatar_color, avatar_id, frame_id, total_xp, lifetime_wins, lifetime_matches, updated_at)
         VALUES (?, ?, ?, ?, ?, MAX(0, ?), ?, 1, ?)
         ON CONFLICT(player_id) DO UPDATE SET
           total_xp = MAX(0, players.total_xp + excluded.total_xp),
           lifetime_wins = players.lifetime_wins + excluded.lifetime_wins,
           lifetime_matches = players.lifetime_matches + 1,
           updated_at = excluded.updated_at`,
        [
          aiId,
          aiNick,
          preset?.avatar_color ?? 1,
          preset?.avatar_id || "av_03",
          preset?.frame_id || "cyan",
          aiXpDelta,
          aiWon,
          nowIso,
        ]
      );

      await queryTurso(
        `INSERT INTO season_ranks (season_id, player_id, rank_points, tier, wins, matches_played, updated_at)
         VALUES (?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT(season_id, player_id) DO UPDATE SET
           rank_points = excluded.rank_points,
           tier = excluded.tier,
           wins = excluded.wins,
           matches_played = excluded.matches_played,
           updated_at = excluded.updated_at`,
        [season.season_id, aiId, aiNextRp, aiNextTier, aiNextWins, aiNextMatches, nowIso]
      );

      aiUpdates.push({
        player_id: aiId,
        nickname: aiNick,
        team: aiTeam,
        placement: aiPlacement,
        won: !!aiWon,
        rp_before: aiPrevRp,
        rp_after: aiNextRp,
        rp_delta: aiRpDelta,
        tier: aiNextTier,
      });
    }

    // 7. Simulasikan 3 match AI-vs-AI di background (12 akun AI lain) agar progres rank Top 100 dinamis
    const aiBgUpdates = isShortMatch || isLudo
      ? []
      : await simulateBackgroundAiMatches(season.season_id, Array.from(seenAiIds), 3);

    // Rank 3D Ludo: hanya dari laporan Mabar yang cocok; match solo/AI tidak mengubah rank
    let ludoRank = {};
    if (isLudo) {
      const outcome = body.ludo_room
        ? await submitLudoReport(season.season_id, playerId, body.ludo_room, nowIso, isShortMatch, mapId)
        : await applyLudoSolo(season.season_id, playerId, body, nowIso);
      const mine = await getLudoRank(season.season_id, playerId);
      const change = outcome.changes?.find((c) => c.player_id === playerId);
      const ludoRpDelta = change?.rp_delta ?? 0;
      if (ludoRpDelta !== 0) {
        await queryTurso(
          "UPDATE match_history SET rp_delta = ? WHERE match_id = ? AND player_id = ?",
          [ludoRpDelta, matchId, playerId]
        ).catch(() => {});
      }
      ludoRank = {
        game_id: LUDO_GAME_ID,
        rank_points: mine?.rank_points ?? START_RP,
        tier: mine?.tier || ludoTier(START_RP),
        unranked: !mine,
        rank_config: rankConfig(),
        rp_delta: ludoRpDelta,
        ludo_rank: outcome,
        ai_updates: outcome.changes?.filter((c) => c.player_id !== playerId) || [],
      };
    }

    const missions = await ensureDailyMissions(playerId, dayKey, game);
    return res.status(200).json({
      ...vpRes,
      ok: true,
      match_id: matchId,
      season: season.season_id,
      active_event: activeEvent,
      difficulty,
      diff_mult: diffMult,
      duration_s: durationS,
      placement,
      xp_delta: finalXpDelta,
      rank_points: nextRp,
      rp_delta: rpGain,
      tier: nextTier,
      ai_updates: aiUpdates,
      ai_bg_updates: aiBgUpdates,
      missions: missionsForGame(missions, isLudo ? LUDO_GAME_ID : ""),
      ...ludoRank,
    });
  } catch (err) {
    return res.status(500).json({ ok: false, error: err.message });
  }
}
