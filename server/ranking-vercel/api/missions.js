import {
  computeTier,
  ensureActiveSeason,
  ensureDailyMissions,
  getActiveEvent,
  getDayKeyWib,
  queryTurso,
  setCors,
} from "./_turso.js";

import { LUDO_GAME_ID, readGameId } from "./_ludo_rank.js";

export default async function handler(req, res) {
  setCors(res);
  if (req.method === "OPTIONS") return res.status(200).end();

  try {
    const dayKey = getDayKeyWib(new Date());
    const activeEvent = await getActiveEvent();

    if (req.method === "GET") {
      const playerId = String(req.query?.player_id || "").trim();
      if (!playerId) return res.status(400).json({ ok: false, error: "player_id wajib diisi" });
      const season = await ensureActiveSeason();
      const isLudo = readGameId(req) === LUDO_GAME_ID;
      let missions = await ensureDailyMissions(playerId, dayKey);
      if (isLudo) {
        missions = missions.filter((m) => {
          const mf = String(m.mode_filter || "").trim().toLowerCase();
          const met = String(m.metric || "").trim().toLowerCase();
          if (mf && mf !== "ludo") return false;
          if (!mf && (met === "bases" || met === "bosses")) return false;
          return true;
        });
      }
      return res.status(200).json({ ok: true, day_key: dayKey, season, active_event: activeEvent, missions });
    }

    if (req.method === "POST") {
      const body = typeof req.body === "string" ? JSON.parse(req.body || "{}") : (req.body || {});
      const playerId = String(body.player_id || "").trim();
      const missionId = String(body.mission_id || "").trim();
      if (!playerId || !missionId) {
        return res.status(400).json({ ok: false, error: "player_id dan mission_id wajib diisi" });
      }

      await ensureDailyMissions(playerId, dayKey);
      const rows = await queryTurso(
        `SELECT mission_id, target, progress, reward_xp, reward_rp, claimed
         FROM player_daily_missions
         WHERE day_key = ? AND player_id = ? AND mission_id = ? LIMIT 1`,
        [dayKey, playerId, missionId]
      );
      if (rows.length === 0) {
        return res.status(404).json({ ok: false, error: "Misi tidak ditemukan" });
      }
      const m = rows[0];
      if (Number(m.claimed) === 1) {
        return res.status(409).json({ ok: false, error: "Hadiah misi sudah diklaim" });
      }
      if (Number(m.progress) < Number(m.target)) {
        return res.status(400).json({ ok: false, error: "Misi belum selesai" });
      }

      const nowIso = new Date().toISOString();
      await queryTurso(
        `UPDATE player_daily_missions SET claimed = 1, updated_at = ?
         WHERE day_key = ? AND player_id = ? AND mission_id = ?`,
        [nowIso, dayKey, playerId, missionId]
      );

      const rewardXp = Number(m.reward_xp) || 50;
      const isLudo = readGameId(req, req.body && typeof req.body === "object" ? req.body : JSON.parse(req.body || "{}")) === LUDO_GAME_ID;
      const rewardRp = isLudo ? 0 : Number(m.reward_rp) || 15; // rank Ludo hanya dari Mabar
      const season = await ensureActiveSeason();

      await queryTurso(
        `INSERT INTO players (player_id, nickname, avatar_color, total_xp, lifetime_wins, lifetime_matches, updated_at)
         VALUES (?, ?, 0, ?, 0, 0, ?)
         ON CONFLICT(player_id) DO UPDATE SET
           total_xp = players.total_xp + excluded.total_xp,
           updated_at = excluded.updated_at`,
        [playerId, playerId, rewardXp, nowIso]
      );

      const sRows = await queryTurso(
        `SELECT rank_points, wins, matches_played FROM season_ranks
         WHERE season_id = ? AND player_id = ? LIMIT 1`,
        [season.season_id, playerId]
      );
      const nextRp = (sRows.length > 0 ? Number(sRows[0].rank_points) : 100) + rewardRp;
      const nextTier = computeTier(nextRp);
      if (!isLudo) await queryTurso(
        `INSERT INTO season_ranks (season_id, player_id, rank_points, tier, wins, matches_played, updated_at)
         VALUES (?, ?, ?, ?, 0, 0, ?)
         ON CONFLICT(season_id, player_id) DO UPDATE SET
           rank_points = excluded.rank_points,
           tier = excluded.tier,
           updated_at = excluded.updated_at`,
        [season.season_id, playerId, nextRp, nextTier, nowIso]
      );

      // Gift DLC otomatis bila ada paket aktif dengan unlock_type = 'mission'
      const giftedDlcs = [];
      try {
        const dlcGiftRows = await queryTurso(
          `SELECT id, title, unlock_param FROM dlc_packages WHERE active = 1 AND unlock_type = 'mission'`
        );
        for (const d of dlcGiftRows) {
          const param = String(d.unlock_param || "").trim();
          const match = param === "" || param.toLowerCase() === "any_daily" || param === missionId;
          if (!match) continue;
          const invItemId = `dlc_${String(d.id)}`;
          const exists = await queryTurso(
            `SELECT 1 AS x FROM player_inventory WHERE player_id = ? AND item_id = ? LIMIT 1`,
            [playerId, invItemId]
          );
          if (exists.length === 0) {
            await queryTurso(
              `INSERT OR IGNORE INTO player_inventory (player_id, item_id, cost_paid, purchased_at)
               VALUES (?, ?, 0, ?)`,
              [playerId, invItemId, nowIso]
            );
            giftedDlcs.push({ id: String(d.id), title: String(d.title || d.id) });
          }
        }
      } catch {
        // Abaikan bila tabel dlc_packages belum dimigrasi
      }

      const missions = await ensureDailyMissions(playerId, dayKey);
      return res.status(200).json({
        ok: true,
        claimed_mission: missionId,
        reward_xp: rewardXp,
        reward_rp: rewardRp,
        ...(isLudo ? {} : { rank_points: nextRp, tier: nextTier }),
        gifted_dlcs: giftedDlcs,
        season,
        active_event: activeEvent,
        missions,
      });
    }

    return res.status(405).json({ ok: false, error: "Method not allowed" });
  } catch (err) {
    return res.status(500).json({ ok: false, error: err.message });
  }
}
