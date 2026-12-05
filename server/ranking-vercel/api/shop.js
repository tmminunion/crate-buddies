import {
  ensureActiveSeason,
  queryTurso,
  setCors,
  verifyOptionalSignature,
} from "./_turso.js";
import { contentGame, gameWhere } from "./_game.js";
import {
  VALID_SLOTS,
  ensureShopCatalog,
  getPlayerShopState,
  listActiveCatalog,
  upsertPlayerLoadoutSlot,
} from "./_shop.js";

// GET  /api/shop?player_id=<id> -> katalog kosmetik + saldo VP + item dimiliki + loadout aktif
// POST /api/shop                -> { action: "buy"|"equip", player_id, item_id, slot? }
export default async function handler(req, res) {
  setCors(res);
  if (req.method === "OPTIONS") return res.status(200).end();

  try {
    let earlyBody = {};
    if (req.method === "POST") {
      try { earlyBody = typeof req.body === "string" ? JSON.parse(req.body || "{}") : (req.body || {}); } catch { earlyBody = {}; }
    }
    const season = await ensureActiveSeason(contentGame(req, earlyBody));
    await ensureShopCatalog(queryTurso);

    if (req.method === "GET") {
      const playerId = String(req.query?.player_id || "").trim().slice(0, 64);
      const catalog = await listActiveCatalog(queryTurso, contentGame(req));
      const state = await getPlayerShopState(queryTurso, season.season_id, playerId);
      return res.status(200).json({
        ok: true,
        season_id: season.season_id,
        catalog,
        ...state,
      });
    }

    if (req.method === "POST") {
      const rawBody = typeof req.body === "string" ? req.body : JSON.stringify(req.body || {});
      if (!verifyOptionalSignature(req, rawBody)) {
        return res.status(401).json({ ok: false, error: "Invalid signature" });
      }

      const body = typeof req.body === "string" ? JSON.parse(rawBody || "{}") : (req.body || {});
      const playerId = String(body.player_id || "").trim().slice(0, 64);
      const action = String(body.action || "buy").trim().toLowerCase();
      if (!playerId) {
        return res.status(400).json({ ok: false, error: "player_id wajib diisi" });
      }

      const nowIso = new Date().toISOString();

      if (action === "buy") {
        const itemId = String(body.item_id || "").trim().slice(0, 64);
        if (!itemId) {
          return res.status(400).json({ ok: false, error: "item_id wajib diisi" });
        }

        const buyGw = gameWhere("target_games", contentGame(req, body));
        let itemRows = await queryTurso(
          `SELECT item_id, slot, title, cost_vp FROM shop_items WHERE item_id = ? AND is_active = 1 AND ${buyGw.sql} LIMIT 1`,
          [itemId, ...buyGw.args]
        );
        if (itemRows.length === 0 && itemId.startsWith("dlc_")) {
          const dlcId = itemId.slice(4);
          try {
            const dlcRows = await queryTurso(
              `SELECT id, title, cost_vp FROM dlc_packages WHERE id = ? AND active = 1 AND unlock_type = 'shop' LIMIT 1`,
              [dlcId]
            );
            if (dlcRows.length > 0) {
              itemRows = [{
                item_id: itemId,
                slot: "dlc",
                title: String(dlcRows[0].title || dlcId),
                cost_vp: Math.max(0, Number(dlcRows[0].cost_vp) || 0),
              }];
            }
          } catch {
            // Tabel dlc_packages belum ada atau kolom belum dimigrasi
          }
        }
        if (itemRows.length === 0) {
          return res.status(404).json({ ok: false, error: "Item Victory Shop tidak ditemukan" });
        }
        const item = itemRows[0];
        const costVp = Math.max(0, Number(item.cost_vp) || 0);
        const autoEquip = body.auto_equip !== false;

        // Idempoten: bila sudah dimiliki atau gratis, tidak memotong VP lagi
        const existingInv = await queryTurso(
          `SELECT 1 AS x FROM player_inventory WHERE player_id = ? AND item_id = ? LIMIT 1`,
          [playerId, itemId]
        );
        if (costVp <= 0 || existingInv.length > 0) {
          if (autoEquip && VALID_SLOTS.includes(String(item.slot))) {
            await upsertPlayerLoadoutSlot(queryTurso, playerId, String(item.slot), itemId, nowIso);
          }
          const state = await getPlayerShopState(queryTurso, season.season_id, playerId);
          return res.status(200).json({
            ok: true,
            already_owned: true,
            bought_item: itemId,
            cost_paid: 0,
            season_id: season.season_id,
            ...state,
          });
        }

        const vpRows = await queryTurso(
          `SELECT vp, vp_spent FROM player_vp WHERE season_id = ? AND player_id = ? LIMIT 1`,
          [season.season_id, playerId]
        );
        const curVp = vpRows[0] ? Number(vpRows[0].vp) || 0 : 0;
        const curSpent = vpRows[0] ? Number(vpRows[0].vp_spent) || 0 : 0;
        const availVp = Math.max(0, curVp - curSpent);
        if (availVp < costVp) {
          return res.status(400).json({
            ok: false,
            error: `Saldo VP belum cukup (punya ${availVp} VP, butuh ${costVp} VP)`,
            vp_total: availVp,
            cost_vp: costVp,
          });
        }

        // Potong VP secara atomik dengan syarat saldo cukup
        await queryTurso(
          `UPDATE player_vp
           SET vp_spent = vp_spent + ?, updated_at = ?
           WHERE season_id = ? AND player_id = ? AND (vp - vp_spent) >= ?`,
          [costVp, nowIso, season.season_id, playerId, costVp]
        );

        const afterRows = await queryTurso(
          `SELECT vp, vp_spent FROM player_vp WHERE season_id = ? AND player_id = ? LIMIT 1`,
          [season.season_id, playerId]
        );
        const newSpent = afterRows[0] ? Number(afterRows[0].vp_spent) || 0 : curSpent;
        if (newSpent < curSpent + costVp) {
          const remVp = Math.max(0, (afterRows[0] ? Number(afterRows[0].vp) || 0 : 0) - newSpent);
          return res.status(400).json({
            ok: false,
            error: "Saldo VP berubah saat transaksi, silakan coba lagi",
            vp_total: remVp,
            cost_vp: costVp,
          });
        }

        await queryTurso(
          `INSERT OR IGNORE INTO player_inventory (player_id, item_id, cost_paid, purchased_at)
           VALUES (?, ?, ?, ?)`,
          [playerId, itemId, costVp, nowIso]
        );

        if (autoEquip && VALID_SLOTS.includes(String(item.slot))) {
          await upsertPlayerLoadoutSlot(queryTurso, playerId, String(item.slot), itemId, nowIso);
        }

        const state = await getPlayerShopState(queryTurso, season.season_id, playerId);
        return res.status(200).json({
          ok: true,
          bought_item: itemId,
          cost_paid: costVp,
          season_id: season.season_id,
          ...state,
        });
      }

      if (action === "equip") {
        const slot = String(body.slot || "").trim().toLowerCase();
        const itemId = String(body.item_id || "").trim().slice(0, 64);
        if (!VALID_SLOTS.includes(slot) || !itemId) {
          return res.status(400).json({ ok: false, error: "slot dan item_id valid wajib diisi" });
        }

        const eqGw = gameWhere("target_games", contentGame(req, body));
        const itemRows = await queryTurso(
          `SELECT item_id, slot, cost_vp FROM shop_items WHERE item_id = ? AND slot = ? AND is_active = 1 AND ${eqGw.sql} LIMIT 1`,
          [itemId, slot, ...eqGw.args]
        );
        if (itemRows.length === 0) {
          return res.status(404).json({ ok: false, error: "Item tidak cocok dengan slot tersebut" });
        }

        const stateBefore = await getPlayerShopState(queryTurso, season.season_id, playerId);
        if (!stateBefore.owned.includes(itemId)) {
          return res.status(403).json({ ok: false, error: "Item belum dimiliki, beli dulu di Victory Shop" });
        }

        await upsertPlayerLoadoutSlot(queryTurso, playerId, slot, itemId, nowIso);
        const stateAfter = await getPlayerShopState(queryTurso, season.season_id, playerId);
        return res.status(200).json({
          ok: true,
          equipped_slot: slot,
          equipped_item: itemId,
          season_id: season.season_id,
          ...stateAfter,
        });
      }

      return res.status(400).json({ ok: false, error: `Action '${action}' tidak dikenal` });
    }

    return res.status(405).json({ ok: false, error: "Method not allowed" });
  } catch (err) {
    return res.status(500).json({ ok: false, error: err.message });
  }
}
