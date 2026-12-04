import { getVpSummary } from "./_vp.js";

import { gameWhere } from "./_game.js";
export const VALID_SLOTS = ["finish", "hat", "trail", "celeb"];

export const SLOT_COLUMN = {
  finish: "finish_id",
  hat: "hat_id",
  trail: "trail_id",
  celeb: "celeb_id",
};

export const DEFAULT_LOADOUT = {
  finish: "finish_copper",
  hat: "hat_none",
  trail: "trail_none",
  celeb: "celeb_classic",
};

export const DEFAULT_SHOP_ITEMS = [
  // Finishing Kepala & Lengan Cup Tip
  {
    item_id: "finish_copper",
    slot: "finish",
    title: "Tembaga Klasik",
    subtitle: "Kilau elektroda las tembaga asli",
    cost_vp: 0,
    sort_order: 1,
  },
  {
    item_id: "finish_chrome",
    slot: "finish",
    title: "Chrome Titanium",
    subtitle: "Lapisan krom perak cermin industrial",
    cost_vp: 60,
    sort_order: 2,
  },
  {
    item_id: "finish_gold",
    slot: "finish",
    title: "24K Gold Tip",
    subtitle: "Ujung tembaga berlapis emas murni 24K",
    cost_vp: 120,
    sort_order: 3,
  },
  {
    item_id: "finish_plasma",
    slot: "finish",
    title: "Plasma Cyber",
    subtitle: "Anodize neon cyan-ungu bercahaya",
    cost_vp: 180,
    sort_order: 4,
  },

  // Aksesori Kepala Buddy
  {
    item_id: "hat_none",
    slot: "hat",
    title: "Ikat Kepala Standar",
    subtitle: "Tampilan ikat kepala tempur klasik",
    cost_vp: 0,
    sort_order: 10,
  },
  {
    item_id: "hat_visor",
    slot: "hat",
    title: "Topeng Las Neon",
    subtitle: "Visor pelindung las gelap berkaca cyan menyala",
    cost_vp: 75,
    sort_order: 11,
  },
  {
    item_id: "hat_hardhat",
    slot: "hat",
    title: "Helm Proyek Safety",
    subtitle: "Helm kuning pabrik dengan lampu senter dahi",
    cost_vp: 90,
    sort_order: 12,
  },
  {
    item_id: "hat_crown",
    slot: "hat",
    title: "Mahkota Juara Season",
    subtitle: "Mahkota emas 5 pucuk berpermata cyan",
    cost_vp: 160,
    sort_order: 13,
  },

  // Jejak Langkah Lari
  {
    item_id: "trail_none",
    slot: "trail",
    title: "Tanpa Jejak",
    subtitle: "Langkah taktis tanpa jejak cahaya",
    cost_vp: 0,
    sort_order: 20,
  },
  {
    item_id: "trail_sparks",
    slot: "trail",
    title: "Percikan Api Las",
    subtitle: "Bunga api las tembaga memercik tiap langkah",
    cost_vp: 70,
    sort_order: 21,
  },
  {
    item_id: "trail_holo",
    slot: "trail",
    title: "Cincin Hologram",
    subtitle: "Gelombang cincin neon cyan di pijakan kaki",
    cost_vp: 110,
    sort_order: 22,
  },
  {
    item_id: "trail_solar",
    slot: "trail",
    title: "Jejak Solar Emas",
    subtitle: "Serpihan cahaya emas berkilau saat berlari",
    cost_vp: 150,
    sort_order: 23,
  },

  // Efek Panggung Selebrasi
  {
    item_id: "celeb_classic",
    slot: "celeb",
    title: "Panggung Klasik",
    subtitle: "Sorot emas-cyan & konfeti juara standar",
    cost_vp: 0,
    sort_order: 30,
  },
  {
    item_id: "celeb_weldstorm",
    slot: "celeb",
    title: "Badai Las Tembaga",
    subtitle: "Pancuran bunga api las oranye & kilat biru",
    cost_vp: 85,
    sort_order: 31,
  },
  {
    item_id: "celeb_cyberneon",
    slot: "celeb",
    title: "Cyber Matrix Neon",
    subtitle: "Pilar magenta-cyan & gelombang cincin hologram",
    cost_vp: 130,
    sort_order: 32,
  },
  {
    item_id: "celeb_royal",
    slot: "celeb",
    title: "Royal Golden Finale",
    subtitle: "Hujan bintang emas 24K & putaran juara 360°",
    cost_vp: 200,
    sort_order: 33,
  },
];

let shopBootstrapped = false;

export async function ensureShopCatalog(queryTurso) {
  if (shopBootstrapped) return;
  await queryTurso(
    `CREATE TABLE IF NOT EXISTS shop_items (
      item_id TEXT PRIMARY KEY,
      slot TEXT NOT NULL,
      title TEXT NOT NULL,
      subtitle TEXT NOT NULL DEFAULT '',
      cost_vp INTEGER NOT NULL DEFAULT 0,
      sort_order INTEGER NOT NULL DEFAULT 0,
      is_active INTEGER NOT NULL DEFAULT 1,
      updated_at TEXT NOT NULL
    )`
  );
  await queryTurso(
    `CREATE TABLE IF NOT EXISTS player_inventory (
      player_id TEXT NOT NULL,
      item_id TEXT NOT NULL,
      cost_paid INTEGER NOT NULL DEFAULT 0,
      purchased_at TEXT NOT NULL,
      PRIMARY KEY (player_id, item_id)
    )`
  );
  await queryTurso(
    `CREATE TABLE IF NOT EXISTS player_loadout (
      player_id TEXT PRIMARY KEY,
      finish_id TEXT NOT NULL DEFAULT 'finish_copper',
      hat_id TEXT NOT NULL DEFAULT 'hat_none',
      trail_id TEXT NOT NULL DEFAULT 'trail_none',
      celeb_id TEXT NOT NULL DEFAULT 'celeb_classic',
      updated_at TEXT NOT NULL
    )`
  );

  try {
    await queryTurso("ALTER TABLE shop_items ADD COLUMN target_games TEXT");
  } catch {
    // kolom sudah ada
  }

  const nowIso = new Date().toISOString();
  for (const it of DEFAULT_SHOP_ITEMS) {
    await queryTurso(
      `INSERT OR IGNORE INTO shop_items (item_id, slot, title, subtitle, cost_vp, sort_order, is_active, updated_at)
       VALUES (?, ?, ?, ?, ?, ?, 1, ?)`,
      [it.item_id, it.slot, it.title, it.subtitle, it.cost_vp, it.sort_order, nowIso]
    );
  }
  shopBootstrapped = true;
}

export async function listActiveCatalog(queryTurso, game = "") {
  const gw = gameWhere("target_games", game);
  return queryTurso(
    `SELECT item_id, slot, title, subtitle, cost_vp, sort_order, COALESCE(target_games, '') AS target_games
     FROM shop_items
     WHERE is_active = 1 AND ${gw.sql}
     ORDER BY sort_order ASC, item_id ASC`,
    gw.args
  );
}

export async function getPlayerShopState(queryTurso, seasonId, playerId) {
  const freeIds = DEFAULT_SHOP_ITEMS.filter((it) => it.cost_vp <= 0).map((it) => it.item_id);
  if (!playerId) {
    return {
      vp_total: 0,
      owned: freeIds,
      loadout: { ...DEFAULT_LOADOUT },
    };
  }

  const vp = await getVpSummary(queryTurso, seasonId, playerId);
  const invRows = await queryTurso(
    `SELECT item_id FROM player_inventory WHERE player_id = ?`,
    [playerId]
  );
  const ownedSet = new Set(freeIds);
  for (const r of invRows) {
    if (r?.item_id) ownedSet.add(String(r.item_id));
  }

  const ldRows = await queryTurso(
    `SELECT finish_id, hat_id, trail_id, celeb_id FROM player_loadout WHERE player_id = ? LIMIT 1`,
    [playerId]
  );
  const row = ldRows[0];
  const loadout = {
    finish: row?.finish_id && ownedSet.has(row.finish_id) ? row.finish_id : DEFAULT_LOADOUT.finish,
    hat: row?.hat_id && ownedSet.has(row.hat_id) ? row.hat_id : DEFAULT_LOADOUT.hat,
    trail: row?.trail_id && ownedSet.has(row.trail_id) ? row.trail_id : DEFAULT_LOADOUT.trail,
    celeb: row?.celeb_id && ownedSet.has(row.celeb_id) ? row.celeb_id : DEFAULT_LOADOUT.celeb,
  };

  return {
    vp_total: Math.max(0, Number(vp.vp_total) || 0),
    owned: Array.from(ownedSet),
    loadout,
  };
}

export async function upsertPlayerLoadoutSlot(queryTurso, playerId, slot, itemId, nowIso) {
  const col = SLOT_COLUMN[slot];
  if (!col) return;
  const base = { ...DEFAULT_LOADOUT, [slot]: itemId };
  await queryTurso(
    `INSERT INTO player_loadout (player_id, finish_id, hat_id, trail_id, celeb_id, updated_at)
     VALUES (?, ?, ?, ?, ?, ?)
     ON CONFLICT(player_id) DO UPDATE SET
       ${col} = excluded.${col},
       updated_at = excluded.updated_at`,
    [playerId, base.finish, base.hat, base.trail, base.celeb, nowIso]
  );
}
