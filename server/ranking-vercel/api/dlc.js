import { isAdminAuthorized, queryTurso, setCors } from "./_turso.js";

const VALID_KINDS = ["map", "track", "stadium", "ludo", "dice", "flag", "bgm", "pawn", "cosmetic", "pck", "config"];
const VALID_UNLOCK_TYPES = ["free", "shop", "timed", "battlepass", "mission", "rank"];
let dlcTableReady = false;

const DLC_COLUMN_MIGRATIONS = [
  "ALTER TABLE dlc_packages ADD COLUMN unlock_type TEXT NOT NULL DEFAULT 'free'",
  "ALTER TABLE dlc_packages ADD COLUMN cost_vp INTEGER NOT NULL DEFAULT 0",
  "ALTER TABLE dlc_packages ADD COLUMN starts_at TEXT DEFAULT ''",
  "ALTER TABLE dlc_packages ADD COLUMN ends_at TEXT DEFAULT ''",
  "ALTER TABLE dlc_packages ADD COLUMN unlock_param TEXT DEFAULT ''",
  "ALTER TABLE dlc_packages ADD COLUMN target_games TEXT DEFAULT ''",
  "ALTER TABLE dlc_packages ADD COLUMN meta_json TEXT NOT NULL DEFAULT '{}'",
];

function parseMetaJson(raw) {
  if (!raw) return {};
  if (typeof raw === "object" && !Array.isArray(raw)) return raw;
  try {
    const parsed = JSON.parse(String(raw));
    return parsed && typeof parsed === "object" && !Array.isArray(parsed) ? parsed : {};
  } catch {
    return {};
  }
}

function normalizeMetaJson(rawMeta, rawMetaJson) {
  const obj = rawMeta !== undefined ? parseMetaJson(rawMeta) : parseMetaJson(rawMetaJson);
  const str = JSON.stringify(obj);
  if (str.length > 16384) {
    throw new Error("meta_json terlalu besar (maksimal 16 KB)");
  }
  return str;
}

async function ensureDlcTable() {
  if (dlcTableReady) return;
  await queryTurso(`
    CREATE TABLE IF NOT EXISTS dlc_packages (
      id TEXT PRIMARY KEY,
      title TEXT NOT NULL,
      description TEXT DEFAULT '',
      kind TEXT NOT NULL DEFAULT 'map',
      version INTEGER NOT NULL DEFAULT 1,
      url TEXT NOT NULL,
      thumb_url TEXT DEFAULT '',
      sha256 TEXT DEFAULT '',
      size_bytes INTEGER DEFAULT 0,
      required INTEGER NOT NULL DEFAULT 1,
      min_app_version TEXT DEFAULT '',
      active INTEGER NOT NULL DEFAULT 1,
      downloads INTEGER NOT NULL DEFAULT 0,
      unlock_type TEXT NOT NULL DEFAULT 'free',
      cost_vp INTEGER NOT NULL DEFAULT 0,
      starts_at TEXT DEFAULT '',
      ends_at TEXT DEFAULT '',
      unlock_param TEXT DEFAULT '',
      target_games TEXT DEFAULT '',
      meta_json TEXT NOT NULL DEFAULT '{}',
      updated_at TEXT DEFAULT CURRENT_TIMESTAMP
    )
  `);
  for (const sql of DLC_COLUMN_MIGRATIONS) {
    try {
      await queryTurso(sql);
    } catch {
      // Kolom sudah ada
    }
  }
  dlcTableReady = true;
}

function sanitizeId(raw) {
  return String(raw || "")
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9_-]/g, "_")
    .replace(/_+/g, "_")
    .replace(/^_+|_+$/g, "")
    .slice(0, 48);
}

export default async function handler(req, res) {
  setCors(res);
  if (req.method === "OPTIONS") return res.status(200).end();

  try {
    await ensureDlcTable();

    if (req.method === "GET") {
      const includeAll = String(req.query?.all || "") === "1" && isAdminAuthorized(req, {});
      const kind = String(req.query?.kind || "").trim().toLowerCase();
      const gameParam = String(req.query?.game || req.headers?.["x-game-id"] || "").trim().toLowerCase();
      let sql = `SELECT id, title, description, kind, version, url, thumb_url, sha256, size_bytes, required, min_app_version, active, downloads, unlock_type, cost_vp, starts_at, ends_at, unlock_param, target_games, COALESCE(meta_json, '{}') AS meta_json, updated_at FROM dlc_packages`;
      const where = [];
      const args = [];
      if (!includeAll) {
        where.push(`active = 1`);
      }
      if (kind && VALID_KINDS.includes(kind)) {
        where.push(`kind = ?`);
        args.push(kind);
      }
      if (gameParam) {
        where.push(`(COALESCE(target_games, '') = '' OR instr(',' || replace(lower(target_games), ' ', '') || ',', ',' || ? || ',') > 0)`);
        args.push(gameParam);
      }
      if (where.length > 0) {
        sql += ` WHERE ${where.join(" AND ")}`;
      }
      sql += ` ORDER BY required DESC, updated_at DESC LIMIT 300`;
      const rows = await queryTurso(sql, args);
      const packages = (Array.isArray(rows) ? rows : []).map((r) => ({
        ...r,
        meta: parseMetaJson(r.meta_json),
      }));
      if (includeAll) {
        res.setHeader("Cache-Control", "no-store");
      } else {
        res.setHeader("Cache-Control", "public, s-maxage=30, stale-while-revalidate=300");
      }
      return res.status(200).json({
        ok: true,
        server_unix: Math.floor(Date.now() / 1000),
        packages,
      });
    }

    if (req.method === "POST") {
      const body = typeof req.body === "string" ? JSON.parse(req.body || "{}") : (req.body || {});
      const action = String(body.action || "track").toLowerCase();

      // 1. Tracking unduhan publik
      if (action === "track") {
        const id = sanitizeId(body.id || body.pkg_id || "");
        if (!id) return res.status(400).json({ ok: false, error: "id wajib diisi" });
        await queryTurso(`UPDATE dlc_packages SET downloads = downloads + 1 WHERE id = ?`, [id]);
        return res.status(200).json({ ok: true, tracked: id });
      }

      // 2. Manajemen paket DLC oleh Admin (upsert / delete)
      if (!isAdminAuthorized(req, body)) {
        return res.status(401).json({ ok: false, error: "Akses admin ditolak: kirim X-Admin-Key yang valid." });
      }

      if (action === "upsert") {
        const id = sanitizeId(body.id);
        if (!id) return res.status(400).json({ ok: false, error: "id paket DLC wajib diisi (huruf/angka/_/-)" });
        const url = String(body.url || "").trim().slice(0, 600);
        if (!/^https?:\/\//i.test(url)) {
          return res.status(400).json({ ok: false, error: "url DLC wajib diawali http:// atau https://" });
        }
        // Update parsial: field yang tidak dikirim mempertahankan nilai lama
        const [old] = await queryTurso(`SELECT * FROM dlc_packages WHERE id = ?`, [id]);
        const oldMetaStr = old ? normalizeMetaJson(undefined, old.meta_json) : "{}";
        const explicitVersion = body.version !== undefined;
        if (old) {
          if (body.target_games === undefined && body.games !== undefined) body.target_games = body.games;
          const keep = String(body.url || "").trim() === old.url ? old : { ...old, sha256: "", size_bytes: 0 };
          for (const [k, v] of Object.entries(keep)) {
            if (body[k] === undefined) body[k] = v;
          }
        }
        const title = String(body.title || id).trim().slice(0, 80) || id;
        const description = String(body.description || "").trim().slice(0, 240);
        const kindRaw = String(body.kind || "map").trim().toLowerCase();
        const kind = VALID_KINDS.includes(kindRaw) ? kindRaw : "map";
        const metaJson = normalizeMetaJson(body.meta, body.meta_json);
        let version = Math.max(1, parseInt(body.version ?? 1, 10) || 1);
        if (old && !explicitVersion && metaJson !== oldMetaStr) {
          version = Math.max(1, parseInt(old.version ?? 1, 10) || 1) + 1;
        }
        const thumbUrl = String(body.thumb_url || "").trim().slice(0, 600);
        const sha256 = String(body.sha256 || "").trim().toLowerCase().replace(/[^a-f0-9]/g, "").slice(0, 64);
        const sizeBytes = Math.max(0, parseInt(body.size_bytes ?? 0, 10) || 0);
        const required = body.required === false || body.required === 0 || String(body.required) === "0" ? 0 : 1;
        const minAppVersion = String(body.min_app_version || "").trim().slice(0, 24);
        const active = body.active === false || body.active === 0 || String(body.active) === "0" ? 0 : 1;
        const unlockRaw = String(body.unlock_type || "free").trim().toLowerCase();
        const unlockType = VALID_UNLOCK_TYPES.includes(unlockRaw) ? unlockRaw : "free";
        const costVp = Math.max(0, parseInt(body.cost_vp ?? 0, 10) || 0);
        const startsAt = String(body.starts_at || "").trim().slice(0, 40);
        const endsAt = String(body.ends_at || "").trim().slice(0, 40);
        const unlockParam = String(body.unlock_param || "").trim().slice(0, 64);
        const targetGames = String(body.target_games || body.games || "").trim().toLowerCase().slice(0, 120);

        await queryTurso(
          `INSERT INTO dlc_packages (id, title, description, kind, version, url, thumb_url, sha256, size_bytes, required, min_app_version, active, unlock_type, cost_vp, starts_at, ends_at, unlock_param, target_games, meta_json, updated_at)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, CURRENT_TIMESTAMP)
           ON CONFLICT(id) DO UPDATE SET
             title = excluded.title,
             description = excluded.description,
             kind = excluded.kind,
             version = excluded.version,
             url = excluded.url,
             thumb_url = excluded.thumb_url,
             sha256 = excluded.sha256,
             size_bytes = excluded.size_bytes,
             required = excluded.required,
             min_app_version = excluded.min_app_version,
             active = excluded.active,
             unlock_type = excluded.unlock_type,
             cost_vp = excluded.cost_vp,
             starts_at = excluded.starts_at,
             ends_at = excluded.ends_at,
             unlock_param = excluded.unlock_param,
             target_games = excluded.target_games,
             meta_json = excluded.meta_json,
             updated_at = CURRENT_TIMESTAMP`,
          [id, title, description, kind, version, url, thumbUrl, sha256, sizeBytes, required, minAppVersion, active, unlockType, costVp, startsAt, endsAt, unlockParam, targetGames, metaJson]
        );
        return res.status(200).json({
          ok: true,
          id,
          saved: true,
          version,
          unlock_type: unlockType,
          cost_vp: costVp,
          meta: parseMetaJson(metaJson),
        });
      }

      if (action === "delete") {
        const id = sanitizeId(body.id);
        if (!id) return res.status(400).json({ ok: false, error: "id wajib diisi" });
        await queryTurso(`DELETE FROM dlc_packages WHERE id = ?`, [id]);
        return res.status(200).json({ ok: true, deleted: id });
      }

      return res.status(400).json({ ok: false, error: "Action tidak dikenal" });
    }

    return res.status(405).json({ ok: false, error: "Method not allowed" });
  } catch (err) {
    return res.status(500).json({ ok: false, error: String(err?.message || err) });
  }
}
