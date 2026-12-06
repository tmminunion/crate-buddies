import { MAX_RANK_TOP, MIN_RANK_TOP, loadRankConfig, loadRankRewards, saveRankRewards, setRankTop } from "./_ludo_rank.js";
import {
  ensureActiveSeason,
  ensureMissionTemplates,
  getAllLoginGateModes,
  getDayKeyWib,
  setLoginGateMode,
  isAdminAuthorized,
  listEvents,
  queryTurso,
  setCors,
} from "./_turso.js";
import { ensureShopCatalog } from "./_shop.js";
import { KNOWN_GAMES, matchesGame, normalizeGame, normalizeTargetGames } from "./_game.js";
import { handleAdminLogin } from "./_admin_login.js";

function clampNum(val, min, max, fallback) {
  const n = Number(val);
  if (!Number.isFinite(n)) return fallback;
  return Math.max(min, Math.min(max, n));
}

function clampInt(val, min, max, fallback) {
  const n = Number(val);
  if (!Number.isFinite(n)) return fallback;
  return Math.max(min, Math.min(max, Math.round(n)));
}
export default async function handler(req, res) {
  setCors(res);
  if (req.method === "OPTIONS") return res.status(200).end();
  if (String(req.query?.auth || "") === "1") return handleAdminLogin(req, res);

  const body = req.method === "GET"
    ? {}
    : (typeof req.body === "string" ? JSON.parse(req.body || "{}") : (req.body || {}));

  if (!isAdminAuthorized(req, body)) {
    return res.status(401).json({ ok: false, error: "Akses admin ditolak: kirim X-Admin-Key yang valid." });
  }

  try {
    if (req.method === "GET") {
      const season = await ensureActiveSeason("cuptip");
      const game = normalizeGame(req.query?.game || "");
      const allMissions = await ensureMissionTemplates();
      const missions = game ? allMissions.filter((m) => matchesGame(m.target_games, game)) : allMissions;
      const events = await listEvents(20, game);
      await ensureShopCatalog(queryTurso);
      const shop_items = await queryTurso(
        "SELECT item_id, slot, title, subtitle, cost_vp, sort_order, is_active, COALESCE(target_games, '') AS target_games FROM shop_items ORDER BY sort_order ASC, item_id ASC"
      ).catch(() => []);
      return res.status(200).json({
        ok: true,
        day_key_wib: getDayKeyWib(new Date()),
        season,
        games: KNOWN_GAMES,
        seasons: await queryTurso("SELECT season_id, title, starts_at, ends_at, is_active, COALESCE(target_games, '') AS target_games FROM seasons ORDER BY is_active DESC, starts_at DESC LIMIT 30"),
        missions,
        events,
        shop_items,
        login_gate_modes: await getAllLoginGateModes(),
        rank_config: await loadRankConfig(true),
        rank_rewards: await loadRankRewards(),
      });
    }

    if (req.method === "POST") {
      const action = String(body.action || "").trim();
      const nowIso = new Date().toISOString();

      if (action === "upsert_mission") {
        const missionId = String(body.mission_id || "")
          .trim()
          .toLowerCase()
          .replace(/[^a-z0-9_-]+/g, "_")
          .slice(0, 40);
        // Update parsial: field yang tidak dikirim mempertahankan nilai lama
        const [old] = await queryTurso(`SELECT * FROM mission_templates WHERE mission_id = ?`, [missionId]);
        if (old) {
          for (const [k, v] of Object.entries(old)) {
            if (k !== "mission_id" && body[k] === undefined) body[k] = v;
          }
        }
        const title = String(body.title || "").trim().slice(0, 120);
        const metric = String(body.metric || "wins").trim().slice(0, 24);
        const modeFilter = String(body.mode_filter || "").trim().toLowerCase().replace(/[^a-z0-9_-]+/g, "").slice(0, 20);
        const slotGroup = String(body.slot_group || "pinned").trim().toLowerCase().slice(0, 20) || "pinned";
        const target = clampInt(body.target, 1, 1000, 1);
        const rewardXp = clampInt(body.reward_xp, 0, 5000, 60);
        const rewardRp = clampInt(body.reward_rp, 0, 2000, 20);
        const isActive = body.is_active === false || Number(body.is_active) === 0 ? 0 : 1;
        const syncToday = body.sync_today !== false;
        const targetGames = normalizeTargetGames(body.target_games ?? body.games ?? "");

        if (!missionId || !title) {
          return res.status(400).json({ ok: false, error: "mission_id dan title wajib diisi." });
        }

        await queryTurso(
          `INSERT INTO mission_templates (mission_id, title, metric, mode_filter, slot_group, target, reward_xp, reward_rp, is_active, updated_at, target_games)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
           ON CONFLICT(mission_id) DO UPDATE SET
             title = excluded.title,
             metric = excluded.metric,
             mode_filter = excluded.mode_filter,
             slot_group = excluded.slot_group,
             target = excluded.target,
             reward_xp = excluded.reward_xp,
             reward_rp = excluded.reward_rp,
             is_active = excluded.is_active,
             updated_at = excluded.updated_at,
             target_games = excluded.target_games`,
          [missionId, title, metric, modeFilter, slotGroup, target, rewardXp, rewardRp, isActive, nowIso, targetGames]
        );

        if (syncToday) {
          const dayKey = getDayKeyWib(new Date());
          await queryTurso(
            `UPDATE player_daily_missions
             SET title = ?, target = ?, reward_xp = ?, reward_rp = ?, updated_at = ?
             WHERE day_key = ? AND mission_id = ? AND claimed = 0`,
            [title, target, rewardXp, rewardRp, nowIso, dayKey, missionId]
          );
        }

        const missions = await ensureMissionTemplates();
        return res.status(200).json({ ok: true, message: "Misi harian tersimpan.", missions });
      }

      if (action === "delete_mission") {
        const missionId = String(body.mission_id || "").trim();
        if (!missionId) {
          return res.status(400).json({ ok: false, error: "mission_id wajib diisi." });
        }
        await queryTurso("DELETE FROM mission_templates WHERE mission_id = ?", [missionId]);
        const missions = await ensureMissionTemplates();
        return res.status(200).json({ ok: true, message: "Misi dihapus.", missions });
      }

      if (action === "upsert_event") {
        const eventId = String(body.event_id || `EVT-${Date.now().toString(36).toUpperCase()}`)
          .trim()
          .replace(/[^A-Za-z0-9_-]+/g, "_")
          .slice(0, 40);
        // Update parsial: field yang tidak dikirim mempertahankan nilai lama
        const [old] = await queryTurso(`SELECT * FROM live_events WHERE event_id = ?`, [eventId]);
        if (old) {
          for (const [k, v] of Object.entries(old)) {
            if (k !== "event_id" && body[k] === undefined) body[k] = v;
          }
        }
        const title = String(body.title || "").trim().slice(0, 100);
        const description = String(body.description || "").trim().slice(0, 240);
        const xpMult = clampNum(body.xp_mult, 0.5, 5.0, 1.5);
        const rpMult = clampNum(body.rp_mult, 0.5, 5.0, 1.5);
        const bonusXp = clampInt(body.bonus_xp, 0, 500, 25);
        const bonusRp = clampInt(body.bonus_rp, 0, 200, 10);
        const isActive = body.is_active === true || Number(body.is_active) === 1 ? 1 : 0;
        const startsAt = String(body.starts_at || nowIso).slice(0, 40);
        const endsAt = String(body.ends_at || "").slice(0, 40);
        const targetGames = normalizeTargetGames(body.target_games ?? body.games ?? "");

        if (!title) {
          return res.status(400).json({ ok: false, error: "Judul event wajib diisi." });
        }

        // Hanya satu event aktif PER cakupan game: menyalakan event Ludo tidak mematikan event The Cup Tip
        if (isActive === 1) {
          await queryTurso(
            "UPDATE live_events SET is_active = 0, updated_at = ? WHERE COALESCE(target_games, '') = ? AND event_id != ?",
            [nowIso, targetGames, eventId]
          );
        }

        await queryTurso(
          `INSERT INTO live_events
           (event_id, title, description, xp_mult, rp_mult, bonus_xp, bonus_rp, is_active, starts_at, ends_at, updated_at, target_games)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
           ON CONFLICT(event_id) DO UPDATE SET
             title = excluded.title,
             description = excluded.description,
             xp_mult = excluded.xp_mult,
             rp_mult = excluded.rp_mult,
             bonus_xp = excluded.bonus_xp,
             bonus_rp = excluded.bonus_rp,
             is_active = excluded.is_active,
             starts_at = excluded.starts_at,
             ends_at = excluded.ends_at,
             updated_at = excluded.updated_at,
             target_games = excluded.target_games`,
          [eventId, title, description, xpMult, rpMult, bonusXp, bonusRp, isActive, startsAt, endsAt, nowIso, targetGames]
        );

        const events = await listEvents(20);
        return res.status(200).json({ ok: true, message: "Event & hadiah tersimpan.", events });
      }

      if (action === "set_event_active") {
        const eventId = String(body.event_id || "").trim();
        const activate = body.is_active === true || Number(body.is_active) === 1 ? 1 : 0;
        if (!eventId) {
          return res.status(400).json({ ok: false, error: "event_id wajib diisi." });
        }
        if (activate === 1) {
          const [ev] = await queryTurso("SELECT COALESCE(target_games, '') AS tg FROM live_events WHERE event_id = ?", [eventId]);
          await queryTurso(
            "UPDATE live_events SET is_active = 0, updated_at = ? WHERE COALESCE(target_games, '') = ? AND event_id != ?",
            [nowIso, ev?.tg || "", eventId]
          );
        }
        await queryTurso("UPDATE live_events SET is_active = ?, updated_at = ? WHERE event_id = ?", [activate, nowIso, eventId]);
        const events = await listEvents(20);
        return res.status(200).json({ ok: true, message: "Status event diperbarui.", events });
      }

      if (action === "delete_event") {
        const eventId = String(body.event_id || "").trim();
        if (!eventId) {
          return res.status(400).json({ ok: false, error: "event_id wajib diisi." });
        }
        await queryTurso("DELETE FROM live_events WHERE event_id = ?", [eventId]);
        const events = await listEvents(20);
        return res.status(200).json({ ok: true, message: "Event dihapus.", events });
      }

      if (action === "upsert_shop_item") {
        await ensureShopCatalog(queryTurso);
        const itemId = String(body.item_id || "").trim().replace(/[^A-Za-z0-9_-]+/g, "_").slice(0, 64);
        const [old] = await queryTurso("SELECT * FROM shop_items WHERE item_id = ?", [itemId]);
        if (old) {
          for (const [k, v] of Object.entries(old)) {
            if (k !== "item_id" && body[k] === undefined) body[k] = v;
          }
        }
        const slot = String(body.slot || "").trim().toLowerCase();
        const title = String(body.title || "").trim().slice(0, 80);
        if (!itemId || !title || !["finish", "hat", "trail", "celeb"].includes(slot)) {
          return res.status(400).json({ ok: false, error: "item_id, title, dan slot (finish|hat|trail|celeb) wajib diisi." });
        }
        await queryTurso(
          `INSERT INTO shop_items (item_id, slot, title, subtitle, cost_vp, sort_order, is_active, updated_at, target_games)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
           ON CONFLICT(item_id) DO UPDATE SET
             slot = excluded.slot, title = excluded.title, subtitle = excluded.subtitle, cost_vp = excluded.cost_vp,
             sort_order = excluded.sort_order, is_active = excluded.is_active, updated_at = excluded.updated_at,
             target_games = excluded.target_games`,
          [
            itemId, slot, title, String(body.subtitle || "").trim().slice(0, 120),
            clampInt(body.cost_vp, 0, 100000, 0), clampInt(body.sort_order, 0, 9999, 500),
            body.is_active === false || Number(body.is_active) === 0 ? 0 : 1, nowIso,
            normalizeTargetGames(body.target_games ?? body.games ?? ""),
          ]
        );
        return res.status(200).json({ ok: true, message: "Item shop tersimpan." });
      }

      if (action === "delete_shop_item") {
        await ensureShopCatalog(queryTurso);
        const itemId = String(body.item_id || "").trim();
        if (!itemId) return res.status(400).json({ ok: false, error: "item_id wajib diisi." });
        await queryTurso("UPDATE shop_items SET is_active = 0, updated_at = ? WHERE item_id = ?", [nowIso, itemId]);
        return res.status(200).json({ ok: true, message: "Item shop dinonaktifkan." });
      }

      if (action === "upsert_season") {
        const seasonId = String(body.season_id || "").trim().slice(0, 32);
        const [old] = await queryTurso(`SELECT * FROM seasons WHERE season_id = ?`, [seasonId]);
        if (old) {
          for (const [k, v] of Object.entries(old)) {
            if (k !== "season_id" && body[k] === undefined) body[k] = v;
          }
        }
        const title = String(body.title || "").trim().slice(0, 100);
        const startsAt = String(body.starts_at || nowIso).slice(0, 40);
        const endsAt = String(body.ends_at || "").slice(0, 40);
        const setActive = body.is_active === true || Number(body.is_active) === 1 ? 1 : 0;
        const targetGames = normalizeTargetGames(body.target_games ?? body.games ?? "");

        if (!seasonId || !title) {
          return res.status(400).json({ ok: false, error: "season_id dan title wajib diisi." });
        }

        if (setActive === 1) {
          // Satu season aktif PER cakupan game (season Ludo tidak mematikan season The Cup Tip)
          await queryTurso("UPDATE seasons SET is_active = 0 WHERE COALESCE(target_games, '') = ? AND season_id != ?", [targetGames, seasonId]);
        }
        await queryTurso(
          `INSERT INTO seasons (season_id, title, starts_at, ends_at, is_active, target_games)
           VALUES (?, ?, ?, ?, ?, ?)
           ON CONFLICT(season_id) DO UPDATE SET
             title = excluded.title,
             starts_at = excluded.starts_at,
             ends_at = excluded.ends_at,
             is_active = excluded.is_active,
             target_games = excluded.target_games`,
          [seasonId, title, startsAt, endsAt, setActive, targetGames]
        );
        const season = await ensureActiveSeason(targetGames.split(",")[0] || "cuptip");
        return res.status(200).json({ ok: true, message: "Season diperbarui.", season });
      }

      // Daftar semua pemain human (bukan ai-bot-*) + status tertaut Google untuk audit akun dummy/duplikat
      if (action === "list_players") {
        const season = await ensureActiveSeason("cuptip");
        let linked = new Set();
        try {
          const acc = await queryTurso("SELECT player_id FROM accounts");
          linked = new Set(acc.map((a) => String(a.player_id)));
        } catch {
          // tabel accounts belum ada
        }
        const rows = await queryTurso(
          `SELECT p.player_id, p.nickname, p.lifetime_matches, p.total_xp, p.updated_at,
                  COALESCE(sr.rank_points, 0) AS rank_points, COALESCE(sr.matches_played, 0) AS season_matches
           FROM players p
           LEFT JOIN season_ranks sr ON sr.player_id = p.player_id AND sr.season_id = ?
           WHERE p.player_id NOT LIKE 'ai-bot-%'
           ORDER BY p.updated_at DESC`,
          [season.season_id]
        );
        return res.status(200).json({
          ok: true,
          count: rows.length,
          players: rows.map((r) => ({ ...r, google_linked: linked.has(String(r.player_id)) })),
        });
      }

      // Hapus pemain beserta seluruh datanya. Akun AI (ai-bot-*) & akun tertaut Google selalu dilindungi.
      if (action === "delete_players") {
        const ids = Array.isArray(body.player_ids) ? body.player_ids : [];
        let linked = new Set();
        try {
          const acc = await queryTurso("SELECT player_id FROM accounts");
          linked = new Set(acc.map((a) => String(a.player_id)));
        } catch {
          // tabel accounts belum ada
        }
        const targets = [...new Set(ids.map((x) => String(x || "").trim()).filter(Boolean))]
          .filter((id) => !id.startsWith("ai-bot-") && !linked.has(id))
          .slice(0, 300);
        const tables = [
          ["season_ranks", "player_id"],
          ["match_history", "player_id"],
          ["player_rivals", "player_id"],
          ["player_rivals", "opponent_id"],
          ["player_daily_missions", "player_id"],
          ["player_vp", "player_id"],
          ["player_inventory", "player_id"],
          ["player_loadout", "player_id"],
          ["players", "player_id"],
        ];
        for (const pid of targets) {
          for (const [tbl, col] of tables) {
            try {
              await queryTurso(`DELETE FROM ${tbl} WHERE ${col} = ?`, [pid]);
            } catch {
              // tabel opsional belum ada
            }
          }
        }
        return res.status(200).json({
          ok: true,
          deleted: targets,
          skipped: ids.filter((x) => !targets.includes(String(x || "").trim())),
        });
      }

      if (action === "set_rank_config") {
        const top = Number(body.top);
        if (!Number.isFinite(top) || top < MIN_RANK_TOP || top > MAX_RANK_TOP) {
          return res.status(400).json({ ok: false, error: `RP minimum Raja harus ${MIN_RANK_TOP}-${MAX_RANK_TOP}.` });
        }
        const rank_config = await setRankTop(top);
        return res.status(200).json({ ok: true, message: `Rank 3D Ludo diubah: Raja mulai ${rank_config.top} RP, tier lain mengikuti.`, rank_config });
      }

      if (action === "set_rank_rewards") {
        const rank_rewards = await saveRankRewards({
          enforce_rank_locks: Boolean(body.enforce_rank_locks),
          tiers: body.tiers || {},
        });
        const modeTxt = rank_rewards.enforce_rank_locks ? "KUNCI RANK AKTIF" : "MODE BEBAS (OPEN)";
        return res.status(200).json({
          ok: true,
          message: `Hadiah Rank 3D Ludo tersimpan (${modeTxt}).`,
          rank_rewards,
        });
      }

      if (action === "set_login_gate_mode") {
        const gameId = String(body.game_id || "ludo3d").trim().toLowerCase();
        if (!KNOWN_GAMES.includes(gameId)) {
          return res.status(400).json({ ok: false, error: `game_id harus salah satu dari: ${KNOWN_GAMES.join(", ")}.` });
        }
        const savedMode = await setLoginGateMode(gameId, body.mode);
        const login_gate_modes = await getAllLoginGateModes();
        return res.status(200).json({
          ok: true,
          message: `Halaman login awal ${gameId} diubah ke ${savedMode.toUpperCase()}.`,
          game_id: gameId,
          mode: savedMode,
          login_gate_modes,
        });
      }

      return res.status(400).json({ ok: false, error: "Action admin tidak dikenal." });
    }

    return res.status(405).json({ ok: false, error: "Method not allowed" });
  } catch (err) {
    return res.status(500).json({ ok: false, error: err.message });
  }
}
