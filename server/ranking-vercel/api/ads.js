import { isAdminAuthorized, queryTurso, setCors } from "./_turso.js";

async function ensureAdsTable() {
  await queryTurso(`
    CREATE TABLE IF NOT EXISTS sponsor_ads (
      id TEXT PRIMARY KEY,
      title TEXT NOT NULL,
      subtitle TEXT DEFAULT '',
      placement TEXT DEFAULT 'all',
      image_url TEXT DEFAULT '',
      click_url TEXT DEFAULT '',
      reward_coins INTEGER DEFAULT 250,
      active INTEGER DEFAULT 1,
      impressions INTEGER DEFAULT 0,
      clicks INTEGER DEFAULT 0,
      rewards INTEGER DEFAULT 0,
      updated_at TEXT DEFAULT CURRENT_TIMESTAMP
    )
  `);
  const cnt = await queryTurso(`SELECT COUNT(*) AS c FROM sponsor_ads`);
  const total = Number(cnt?.rows?.[0]?.c || 0);
  if (total === 0) {
    await queryTurso(
      `INSERT OR IGNORE INTO sponsor_ads (id, title, subtitle, placement, image_url, click_url, reward_coins, active)
       VALUES (?, ?, ?, ?, ?, ?, ?, 1)`,
      [
        "nufat_house_01",
        "THE CUP TIP · OFFICIAL PORTAL",
        "Kunjungi nufat.id/thecuptip untuk info turnamen, update season, & pasang iklan sponsor!",
        "all",
        "",
        "https://nufat.id/thecuptip",
        250,
      ]
    );
  }
}

export default async function handler(req, res) {
  setCors(res);
  if (req.method === "OPTIONS") return res.status(200).end();

  try {
    await ensureAdsTable();

    if (req.method === "GET") {
      const placement = String(req.query?.placement || "all").toLowerCase();
      const includeAll = String(req.query?.all || "") === "1" && isAdminAuthorized(req, {});
      let sql = `SELECT id, title, subtitle, placement, image_url, click_url, reward_coins, active, impressions, clicks, rewards, updated_at FROM sponsor_ads`;
      const args = [];
      if (!includeAll) {
        if (placement !== "all") {
          sql += ` WHERE active = 1 AND (placement = 'all' OR placement = ?)`;
          args.push(placement);
        } else {
          sql += ` WHERE active = 1`;
        }
      }
      sql += ` ORDER BY updated_at DESC LIMIT 20`;
      const result = await queryTurso(sql, args);
      return res.status(200).json({ ok: true, ads: result?.rows || [] });
    }

    if (req.method === "POST") {
      const body = typeof req.body === "string" ? JSON.parse(req.body || "{}") : (req.body || {});
      const action = String(body.action || "track").toLowerCase();

      // 1. Tracking publik (impression, click, reward)
      if (action === "track") {
        const adId = String(body.ad_id || "").trim();
        const ev = String(body.event || "impression").toLowerCase();
        if (!adId) return res.status(400).json({ ok: false, error: "ad_id wajib diisi" });
        if (ev === "click") {
          await queryTurso(`UPDATE sponsor_ads SET clicks = clicks + 1 WHERE id = ?`, [adId]);
        } else if (ev === "reward") {
          await queryTurso(`UPDATE sponsor_ads SET rewards = rewards + 1 WHERE id = ?`, [adId]);
        } else {
          await queryTurso(`UPDATE sponsor_ads SET impressions = impressions + 1 WHERE id = ?`, [adId]);
        }
        return res.status(200).json({ ok: true, tracked: ev, ad_id: adId });
      }

      // 2. Manajemen iklan oleh Admin (upsert / delete)
      if (!isAdminAuthorized(req, body)) {
        return res.status(401).json({ ok: false, error: "Akses admin ditolak: kirim X-Admin-Key yang valid." });
      }

      if (action === "upsert") {
        const id = String(body.id || "").trim() || `ad_${Date.now()}`;
        const title = String(body.title || "Sponsor The Cup Tip").slice(0, 80);
        const subtitle = String(body.subtitle || "").slice(0, 220);
        const placement = ["all", "lobby", "billboard"].includes(String(body.placement || "all"))
          ? String(body.placement || "all")
          : "all";
        const imageUrl = String(body.image_url || "").slice(0, 500);
        const clickUrl = String(body.click_url || "").slice(0, 500);
        const rewardCoins = Math.max(0, Math.min(5000, parseInt(body.reward_coins ?? 250, 10) || 250));
        const active = body.active === false || body.active === 0 ? 0 : 1;

        await queryTurso(
          `INSERT INTO sponsor_ads (id, title, subtitle, placement, image_url, click_url, reward_coins, active, updated_at)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, CURRENT_TIMESTAMP)
           ON CONFLICT(id) DO UPDATE SET
             title = excluded.title,
             subtitle = excluded.subtitle,
             placement = excluded.placement,
             image_url = excluded.image_url,
             click_url = excluded.click_url,
             reward_coins = excluded.reward_coins,
             active = excluded.active,
             updated_at = CURRENT_TIMESTAMP`,
          [id, title, subtitle, placement, imageUrl, clickUrl, rewardCoins, active]
        );
        return res.status(200).json({ ok: true, id, saved: true });
      }

      if (action === "delete") {
        const id = String(body.id || "").trim();
        if (!id) return res.status(400).json({ ok: false, error: "id wajib diisi" });
        await queryTurso(`DELETE FROM sponsor_ads WHERE id = ?`, [id]);
        return res.status(200).json({ ok: true, deleted: id });
      }

      return res.status(400).json({ ok: false, error: "Action tidak dikenal" });
    }

    return res.status(405).json({ ok: false, error: "Method not allowed" });
  } catch (err) {
    return res.status(500).json({ ok: false, error: String(err?.message || err) });
  }
}
