-- Skema Database Pusat Ranking The Cup Tip (Turso / libSQL)
-- Jalankan isi file ini di database Turso kamu sebelum/saat deploy ke Vercel.

CREATE TABLE IF NOT EXISTS players (
  player_id TEXT PRIMARY KEY,
  nickname TEXT NOT NULL,
  avatar_color INTEGER NOT NULL DEFAULT 0,
  avatar_id TEXT NOT NULL DEFAULT 'av_01',
  frame_id TEXT NOT NULL DEFAULT 'cyan',
  total_xp INTEGER NOT NULL DEFAULT 0,
  lifetime_wins INTEGER NOT NULL DEFAULT 0,
  lifetime_matches INTEGER NOT NULL DEFAULT 0,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS seasons (
  season_id TEXT PRIMARY KEY,
  title TEXT NOT NULL,
  starts_at TEXT NOT NULL,
  ends_at TEXT NOT NULL,
  is_active INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS season_ranks (
  season_id TEXT NOT NULL,
  player_id TEXT NOT NULL,
  rank_points INTEGER NOT NULL DEFAULT 100,
  tier TEXT NOT NULL DEFAULT 'Bronze',
  wins INTEGER NOT NULL DEFAULT 0,
  matches_played INTEGER NOT NULL DEFAULT 0,
  updated_at TEXT NOT NULL,
  PRIMARY KEY (season_id, player_id)
);

CREATE INDEX IF NOT EXISTS idx_season_ranks_points
  ON season_ranks (season_id, rank_points DESC, wins DESC);

CREATE TABLE IF NOT EXISTS player_rivals (
  player_id TEXT NOT NULL,
  opponent_id TEXT NOT NULL,
  opponent_name TEXT NOT NULL DEFAULT 'Rival',
  wins INTEGER NOT NULL DEFAULT 0,
  losses INTEGER NOT NULL DEFAULT 0,
  kills_on_opp INTEGER NOT NULL DEFAULT 0,
  deaths_by_opp INTEGER NOT NULL DEFAULT 0,
  last_match_at TEXT NOT NULL,
  PRIMARY KEY (player_id, opponent_id)
);

CREATE TABLE IF NOT EXISTS player_daily_missions (
  day_key TEXT NOT NULL,
  player_id TEXT NOT NULL,
  mission_id TEXT NOT NULL,
  title TEXT NOT NULL,
  target INTEGER NOT NULL,
  progress INTEGER NOT NULL DEFAULT 0,
  reward_xp INTEGER NOT NULL DEFAULT 50,
  reward_rp INTEGER NOT NULL DEFAULT 15,
  claimed INTEGER NOT NULL DEFAULT 0,
  updated_at TEXT NOT NULL,
  PRIMARY KEY (day_key, player_id, mission_id)
);

CREATE TABLE IF NOT EXISTS match_history (
  match_id TEXT PRIMARY KEY,
  player_id TEXT NOT NULL,
  season_id TEXT NOT NULL,
  mode TEXT NOT NULL DEFAULT 'tdm',
  map_id TEXT NOT NULL DEFAULT 'island',
  won INTEGER NOT NULL DEFAULT 0,
  xp_delta INTEGER NOT NULL DEFAULT 0,
  rp_delta INTEGER NOT NULL DEFAULT 0,
  kills INTEGER NOT NULL DEFAULT 0,
  bases_destroyed INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL
);

-- Victory Point (VP) per musim: saldo, batas harian, streak menang
CREATE TABLE IF NOT EXISTS player_vp (
  season_id TEXT NOT NULL,
  player_id TEXT NOT NULL,
  vp INTEGER NOT NULL DEFAULT 0,
  vp_spent INTEGER NOT NULL DEFAULT 0,
  vp_today INTEGER NOT NULL DEFAULT 0,
  vp_day TEXT NOT NULL DEFAULT '',
  streak INTEGER NOT NULL DEFAULT 0,
  best_streak INTEGER NOT NULL DEFAULT 0,
  updated_at TEXT NOT NULL,
  PRIMARY KEY (season_id, player_id)
);

-- Victory Shop (V4): katalog kosmetik, inventaris pemain, & loadout aktif
CREATE TABLE IF NOT EXISTS shop_items (
  item_id TEXT PRIMARY KEY,
  slot TEXT NOT NULL,
  title TEXT NOT NULL,
  subtitle TEXT NOT NULL DEFAULT '',
  cost_vp INTEGER NOT NULL DEFAULT 0,
  sort_order INTEGER NOT NULL DEFAULT 0,
  is_active INTEGER NOT NULL DEFAULT 1,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS player_inventory (
  player_id TEXT NOT NULL,
  item_id TEXT NOT NULL,
  cost_paid INTEGER NOT NULL DEFAULT 0,
  purchased_at TEXT NOT NULL,
  PRIMARY KEY (player_id, item_id)
);

CREATE TABLE IF NOT EXISTS player_loadout (
  player_id TEXT PRIMARY KEY,
  finish_id TEXT NOT NULL DEFAULT 'finish_copper',
  hat_id TEXT NOT NULL DEFAULT 'hat_none',
  trail_id TEXT NOT NULL DEFAULT 'trail_none',
  celeb_id TEXT NOT NULL DEFAULT 'celeb_classic',
  updated_at TEXT NOT NULL
);

-- Seed Season aktif awal (ubah/tambah baris saat pergantian musim)
INSERT OR IGNORE INTO seasons (season_id, title, starts_at, ends_at, is_active)
VALUES ('S1-2026', 'Season 1: Cup Tip Awakening', '2026-12-01T00:00:00Z', '2027-01-01T00:00:00Z', 1);

-- Sistem DLC Hybrid (Tahap 1): map JSON, kosmetik, config, & resource pack (.pck)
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
  updated_at TEXT DEFAULT CURRENT_TIMESTAMP
);
