// _game.js — pemisahan konten per GAME (The Cup Tip, 3D Ludo, dst.) untuk server ranking bersama.
//
// Setiap baris konten (misi harian, event, item shop; DLC punya logikanya sendiri) punya kolom `target_games`
// berisi daftar id game dipisah koma, mis. "ludo3d" atau "cuptip,ludo3d". Kosong/NULL = berlaku untuk SEMUA game.
// Klien menyebut game-nya lewat header X-Game-Id, ?game= atau body.game_id. Klien lama TANPA id game dianggap
// The Cup Tip (contentGame) sehingga tidak ikut melihat konten khusus game lain.
// Panel admin memakai game "" = lihat semua.

export const KNOWN_GAMES = ["cuptip", "ludo3d"];
export const DEFAULT_GAME = "cuptip";

export function normalizeGame(v) {
  return String(v ?? "").trim().toLowerCase().replace(/[^a-z0-9_-]+/g, "").slice(0, 24);
}

// Game yang disebut klien; "" bila tidak disebut.
export function getGame(req, body = {}) {
  return normalizeGame(req?.query?.game || req?.headers?.["x-game-id"] || body?.game_id || body?.game || "");
}

// Game untuk konten sisi klien: tidak disebut = The Cup Tip.
export function contentGame(req, body = {}) {
  return getGame(req, body) || DEFAULT_GAME;
}

export function normalizeTargetGames(v) {
  const parts = String(v ?? "").split(",").map((s) => normalizeGame(s)).filter(Boolean);
  return Array.from(new Set(parts)).join(",").slice(0, 120);
}

// Apakah baris dengan target_games `rowGames` terlihat oleh `game`? (game kosong = lihat semua)
export function matchesGame(rowGames, game) {
  const g = normalizeGame(game);
  if (!g) return true;
  const list = normalizeTargetGames(rowGames);
  if (!list) return true;
  return list.split(",").includes(g);
}

// Fragmen SQL: kolom `col` cocok untuk `game`. Game kosong -> tanpa filter.
export function gameWhere(col, game) {
  const g = normalizeGame(game);
  if (!g) return { sql: "1=1", args: [] };
  return {
    sql: `(COALESCE(${col}, '') = '' OR instr(',' || replace(lower(${col}), ' ', '') || ',', ',' || ? || ',') > 0)`,
    args: [g],
  };
}

// Fragmen SQL: kolom `col` SECARA EKSPLISIT menyebut game (bukan hanya "semua"). Untuk prioritas urutan.
export function gameExplicit(col, game) {
  const g = normalizeGame(game);
  if (!g) return { sql: "(CASE WHEN 0 THEN 1 ELSE 0 END)", args: [] };
  return {
    sql: `(CASE WHEN instr(',' || replace(lower(COALESCE(${col}, '')), ' ', '') || ',', ',' || ? || ',') > 0 THEN 1 ELSE 0 END)`,
    args: [g],
  };
}

// ALTER TABLE idempoten (tabel yang dibuat ensureSchema). shop_items ditangani di _shop.js.
export const TARGET_GAMES_MIGRATIONS = [
  "ALTER TABLE mission_templates ADD COLUMN target_games TEXT",
  "ALTER TABLE live_events ADD COLUMN target_games TEXT",
  "ALTER TABLE seasons ADD COLUMN target_games TEXT",
];
