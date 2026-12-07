// Rank 3D Ludo standalone (game_id "ludo3d"). Hanya Mabar; terpisah dari season_ranks The Cup Tip.
import { ensureAppSettingsTable, queryTurso } from "./_turso.js";
import { isAiPlayerId } from "./_ai_accounts.js";

export const LUDO_GAME_ID = "ludo3d";
export const START_RP = 0; // pemula mulai dari 0
const QUIT_RP = -5;
// Skor match (sama untuk pemain & bot): poin urutan finis + 10 per kill - 5 per pion sendiri dimakan.
// RP = skor / 10 (dibulatkan). Poin urutan sengaja agak negatif agar RP tidak membengkak oleh poin kill.
export const DEFAULT_MAP_RANK_BONUS = {
  sky_island: 6,
  kutub_kristal: 5,
  istana_langit: 5,
  kastil_penyihir: 5,
  hutan_naga: 5,
  bromo_lava: 5,
  copper_lab: 4,
  sawah_aurora: 4,
  monas_jakarta: 4,
  taman_sakura: 4,
  hutan_jamur: 4,
  neon_nexus: 3,
  rumah_adat: 3,
  sawah_padi: 3,
  gurun_malam: 3,
  raja_ampat: 3,
  pasar_apung: 2,
  candy_lollipop: 1,
  candi_nusantara: 1,
  royal_gold: 1,
  samudra_karang: 1,
};

export async function getMapRankBonus(mapId) {
  const id = String(mapId || "").trim().toLowerCase();
  if (!id) return 0;
  try {
    const rows = await queryTurso(
      "SELECT COALESCE(meta_json, '{}') AS meta_json FROM dlc_packages WHERE id IN (?, ?) AND active = 1 LIMIT 2",
      [`board_${id}`, id]
    );
    for (const r of rows) {
      try {
        const m = JSON.parse(String(r.meta_json || "{}"));
        if (m && m.rank_bonus_rp !== undefined && m.rank_bonus_rp !== null && m.rank_bonus_rp !== "") {
          const n = Math.round(Number(m.rank_bonus_rp));
          if (Number.isFinite(n)) return Math.max(0, Math.min(20, n));
        }
      } catch {}
    }
  } catch {}
  return DEFAULT_MAP_RANK_BONUS[id] ?? 1;
}

export const PLACE_SCORE = { 2: [20, -10], 3: [25, 5, -15], 4: [25, 10, -5, -15] };
export const KILL_SCORE = 10;
export const DEATH_SCORE = 5;
export const MATCH_RP_MAX = 30;
export const MATCH_RP_MIN = -10;
// Tier: lebar tiap tier dua kali lipat -> batas bawah = top x [1, 3, 7, 15, 31] / 31. Admin cukup mengatur `top`
// (RP minimum tier Raja); sisanya mengikuti. Ideal (simulasi match ~15 mnt + bonus map +1..+6, musim 30 hari): top = 2480
// -> Prajurit 0-79, Ksatria 80, Tumenggung 240, Adipati 560, Patih 1200, Raja 2480.
// pro 5 jam/hari (map +6) Raja di hari ~11-12, aktif 3 jam/hari (map +4) Raja di hari ~28, santai 1.5 jam/hari Adipati-Patih.
export const DEFAULT_RANK_TOP = 2480;
export const MIN_RANK_TOP = 310;
export const MAX_RANK_TOP = 20000;
const TIER_NAMES = ["Prajurit", "Ksatria", "Tumenggung", "Adipati", "Patih", "Raja"];
const TIER_UNITS = [0, 1, 3, 7, 15, 31];
let rankTop = DEFAULT_RANK_TOP;
let rankTopLoadedAt = 0;

export function tierMins(top = rankTop) {
  return TIER_UNITS.map((u) => Math.round((u * top) / 31));
}
export function tierList(top = rankTop) {
  const mins = tierMins(top);
  return TIER_NAMES.map((name, i) => ({ name, min: mins[i] }));
}
export function rankConfig() {
  return { top: rankTop, tiers: tierList() };
}
export function clampRankTop(v) {
  const n = Math.round(Number(v));
  return Number.isFinite(n) ? Math.max(MIN_RANK_TOP, Math.min(MAX_RANK_TOP, n)) : DEFAULT_RANK_TOP;
}
export async function loadRankConfig(force = false) {
  if (!force && Date.now() - rankTopLoadedAt < 60000) return rankConfig();
  rankTopLoadedAt = Date.now();
  try {
    await ensureAppSettingsTable();
    const rows = await queryTurso("SELECT setting_value FROM app_settings WHERE setting_key = ? LIMIT 1", ["ludo_rank_top"]);
    if (rows.length) rankTop = clampRankTop(rows[0].setting_value);
  } catch {
    // pakai nilai terakhir / default
  }
  return rankConfig();
}
export async function setRankTop(v) {
  const top = clampRankTop(v);
  await ensureAppSettingsTable();
  await queryTurso(
    `INSERT INTO app_settings (setting_key, setting_value, updated_at) VALUES (?, ?, ?)
     ON CONFLICT(setting_key) DO UPDATE SET setting_value = excluded.setting_value, updated_at = excluded.updated_at`,
    ["ludo_rank_top", String(top), new Date().toISOString()]
  );
  rankTop = top;
  rankTopLoadedAt = Date.now();
  return rankConfig();
}

export const RANK_REWARDS_DLC_ID = "config_rank_rewards";
export const DEFAULT_RANK_REWARDS = {
  enforce_rank_locks: false,
  tiers: {
    Prajurit:   { avatar: "av_01", pawn: "classic_buddy", flag: "classic",            dice: "classic" },
    Ksatria:    { avatar: "av_12", pawn: "ksatria_merah", flag: "flag_komodo_flame",  dice: "royal_gold" },
    Tumenggung: { avatar: "av_22", pawn: "samurai_api",   flag: "flag_cyber_pulse",   dice: "cyber_neon" },
    Adipati:    { avatar: "av_32", pawn: "pion_mecha",    flag: "flag_quantum_core",  dice: "quantum_core" },
    Patih:      { avatar: "av_42", pawn: "kitsune_cyber", flag: "flag_phoenix_crest", dice: "plasma_vortex" },
    Raja:       { avatar: "av_48", pawn: "raja_dadu",     flag: "royal_crown",        dice: "omega_singularity" },
  },
};

function sanitizeRankRewards(raw) {
  const src = raw && typeof raw === "object" ? raw : {};
  const srcTiers = src.tiers && typeof src.tiers === "object" ? src.tiers : {};
  const tiers = {};
  for (const tName of TIER_NAMES) {
    const defRow = DEFAULT_RANK_REWARDS.tiers[tName];
    const inRow = srcTiers[tName] && typeof srcTiers[tName] === "object" ? srcTiers[tName] : {};
    tiers[tName] = {};
    for (const cat of ["avatar", "pawn", "flag", "dice"]) {
      const clean = String(inRow[cat] ?? "").trim().replace(/[^a-zA-Z0-9_-]/g, "").slice(0, 48);
      tiers[tName][cat] = clean || defRow[cat];
    }
  }
  return {
    enforce_rank_locks: Boolean(src.enforce_rank_locks),
    tiers,
  };
}

export async function loadRankRewards() {
  try {
    const rows = await queryTurso(
      "SELECT COALESCE(meta_json, '{}') AS meta_json FROM dlc_packages WHERE id = ? LIMIT 1",
      [RANK_REWARDS_DLC_ID]
    );
    if (rows.length) {
      const parsed = JSON.parse(String(rows[0].meta_json || "{}"));
      return sanitizeRankRewards(parsed);
    }
  } catch {}
  return sanitizeRankRewards(DEFAULT_RANK_REWARDS);
}

export async function saveRankRewards(payload) {
  const clean = sanitizeRankRewards(payload);
  const nowIso = new Date().toISOString().replace("T", " ").slice(0, 19);
  const metaStr = JSON.stringify(clean);
  const existing = await queryTurso("SELECT version FROM dlc_packages WHERE id = ? LIMIT 1", [RANK_REWARDS_DLC_ID]).catch(() => []);
  const nextVer = existing.length ? Math.max(1, Number(existing[0].version || 1) + 1) : 1;
  await queryTurso(
    `INSERT INTO dlc_packages
      (id, title, description, kind, version, url, thumb_url, sha256, size_bytes, required, min_app_version, active, unlock_type, cost_vp, starts_at, ends_at, unlock_param, target_games, meta_json, updated_at)
     VALUES (?, ?, ?, 'config', ?, ?, '', '', 0, 0, '', 1, 'free', 0, '', '', '', ?, ?, ?)
     ON CONFLICT(id) DO UPDATE SET
       version = excluded.version,
       active = 1,
       target_games = excluded.target_games,
       meta_json = excluded.meta_json,
       updated_at = excluded.updated_at`,
    [
      RANK_REWARDS_DLC_ID,
      "Konfigurasi Hadiah Rank (4 Gift/Tier)",
      "Mapping hadiah Avatar, Pion 3D, Bendera, dan Dadu 3D untuk 6 tier pangkat serta saklar kunci rank live",
      nextVer,
      "https://raw.githubusercontent.com/tmminunion/3d-ludo/main/project.godot",
      LUDO_GAME_ID,
      metaStr,
      nowIso,
    ]
  );
  return clean;
}
export const SCALE_VERSION = "scale_v3";

export function readGameId(req, body = {}) {
  return String(body.game_id || req.query?.game || req.headers?.["x-game-id"] || "").trim().toLowerCase().slice(0, 24);
}

// Misi yang relevan untuk 3D Ludo: mode ludo atau umum, tanpa metrik khas Cup Tip. Dipakai di semua respons.
export function missionsForGame(missions, gameId) {
  if (gameId !== LUDO_GAME_ID) return missions;
  return missions
    .filter((m) => {
      const mode = String(m.mode_filter || "").trim().toLowerCase();
      const metric = String(m.metric || "").trim().toLowerCase();
      if (mode) return mode === "ludo";
      return metric !== "bases" && metric !== "bosses";
    })
    .map((m) => ({ ...m, reward_rp: 0 }));
}

export function ludoTier(rp) {
  const mins = tierMins();
  for (let i = TIER_NAMES.length - 1; i > 0; i--) if (rp >= mins[i]) return TIER_NAMES[i];
  return TIER_NAMES[0];
}

export function matchScore(n, index, captures, deaths) {
  const place = (PLACE_SCORE[n] || PLACE_SCORE[4])[index] ?? 0;
  return place + Math.max(0, captures | 0) * KILL_SCORE - Math.max(0, deaths | 0) * DEATH_SCORE;
}

export function ludoDelta(prevRp, humans, index, captures, quit, deaths = 0) {
  if (quit) return Math.max(-prevRp, QUIT_RP);
  const sc = matchScore(humans, index, captures, deaths);
  const raw = Math.sign(sc) * Math.round(Math.abs(sc) / 10); // pembulatan simetris
  const delta = Math.max(MATCH_RP_MIN, Math.min(MATCH_RP_MAX, raw));
  return Math.max(-prevRp, delta); // RP tidak pernah di bawah 0
}

export function seasonStartRp(lastRp) {
  return Math.max(START_RP, Math.floor(lastRp / 2));
}

// results: urut dari juara 1; AI dibuang; pemain yang keluar ditaruh paling bawah oleh klien
export function parseRoom(raw) {
  const roomMatchId = String(raw?.room_match_id || "").trim().slice(0, 80);
  if (!roomMatchId || !Array.isArray(raw.results)) return null;
  const seen = new Set();
  const results = [];
  for (const r of raw.results.slice(0, 4)) {
    const id = String(r?.player_id || "").trim().slice(0, 64);
    if (!id || isAiPlayerId(id)) continue;
    if (seen.has(id)) return null;
    seen.add(id);
    results.push({ player_id: id, captures: Math.min(48, Math.max(0, Math.round(Number(r.captures) || 0))),
      deaths: Math.min(96, Math.max(0, Math.round(Number(r.deaths) || 0))), quit: !!r.quit });
  }
  return results.length >= 2 ? { roomMatchId, results } : null;
}

// Reset total sekali jalan: semua RP 3D Ludo (pemain & bot, semua musim) kembali ke skala baru (pemula 0).
let scaleChecked = false;
export async function ensureRankScale(seasonId) {
  await loadRankConfig();
  if (scaleChecked) return;
  await queryTurso("CREATE TABLE IF NOT EXISTS ludo_rank_meta (k TEXT PRIMARY KEY, v TEXT NOT NULL)");
  const claimed = await queryTurso(
    "INSERT OR IGNORE INTO ludo_rank_meta (k, v) VALUES (?, ?) RETURNING k",
    [SCALE_VERSION, new Date().toISOString()]
  );
  scaleChecked = true;
  if (!claimed.length) return;
  await queryTurso("DELETE FROM game_ranks WHERE game_id = ?", [LUDO_GAME_ID]);
  await queryTurso("DELETE FROM ludo_room_reports WHERE room_key LIKE ?", [`${LUDO_GAME_ID}:%`]).catch(() => {});
  await queryTurso("DELETE FROM ludo_room_applied WHERE room_key LIKE ?", [`${LUDO_GAME_ID}:%`]).catch(() => {});
  const ai = await import("./_ludo_ai.js");
  ai.forgetSeeded();
  await ai.ensureLudoAi(seasonId);
}

export async function getLudoRank(seasonId, playerId) {
  await ensureRankScale(seasonId);
  const rows = await queryTurso(
    "SELECT rank_points, tier, wins, matches_played FROM game_ranks WHERE game_id = ? AND season_id = ? AND player_id = ? LIMIT 1",
    [LUDO_GAME_ID, seasonId, playerId]
  );
  if (!rows[0]) return null;
  return { ...rows[0], tier: ludoTier(Number(rows[0].rank_points)) };
}

export async function startingRank(seasonId, playerId) {
  await ensureRankScale(seasonId);
  const current = await getLudoRank(seasonId, playerId);
  if (current) return current;
  const last = await queryTurso(
    "SELECT rank_points FROM game_ranks WHERE game_id = ? AND player_id = ? ORDER BY updated_at DESC LIMIT 1",
    [LUDO_GAME_ID, playerId]
  );
  const rp = last.length ? seasonStartRp(Number(last[0].rank_points)) : START_RP;
  return { rank_points: rp, tier: ludoTier(rp), wins: 0, matches_played: 0 };
}

export async function saveRank(seasonId, playerId, rp, wins, matches, nowIso) {
  await queryTurso(
    `INSERT INTO game_ranks (game_id, season_id, player_id, rank_points, tier, wins, matches_played, updated_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?)
     ON CONFLICT(game_id, season_id, player_id) DO UPDATE SET
       rank_points = excluded.rank_points, tier = excluded.tier, wins = excluded.wins,
       matches_played = excluded.matches_played, updated_at = excluded.updated_at`,
    [LUDO_GAME_ID, seasonId, playerId, rp, ludoTier(rp), wins, matches, nowIso]
  );
}

// Duel yang ditinggal lawan hanya punya satu pelapor: tanyakan server Mabar siapa yang benar-benar keluar
async function mabarConfirmsQuit(roomMatchId, quitterId, reporterId) {
  const code = roomMatchId.split("-")[0];
  if (!/^\d{6}$/.test(code)) return false;
  const base = process.env.MABAR_HTTP_URL || "https://mabar.nufat.id";
  try {
    const r = await fetch(`${base}/room/${code}?token=${encodeURIComponent(roomMatchId)}`, { signal: AbortSignal.timeout(4000) });
    const d = await r.json();
    return Array.isArray(d.left) && d.left.includes(quitterId) && !d.left.includes(reporterId) &&
      d.players_at_start.includes(reporterId);
  } catch {
    return false;
  }
}

// Rank baru berubah bila minimal 2 pemain (dan mayoritas yang tidak keluar) melaporkan hasil yang sama.
export async function submitLudoReport(seasonId, reporterId, raw, nowIso, isShort = false, mapId = '') {
  const room = parseRoom(raw);
  if (!room) return { ranked: false, reason: "butuh_minimal_2_manusia" };
  const stayed = room.results.filter((r) => !r.quit).map((r) => r.player_id);
  if (!stayed.includes(reporterId)) return { ranked: false, reason: "pelapor_tidak_sah" };
  const [first, second] = room.results;
  const forfeit = room.results.length === 2 && !first.quit && second.quit && first.player_id === reporterId;
  if (isShort && !forfeit) return { ranked: false, reason: "match_terlalu_singkat" };
  const key = `${LUDO_GAME_ID}:${room.roomMatchId}`;
  const report = JSON.stringify(room.results);
  await queryTurso(
    "INSERT OR IGNORE INTO ludo_room_reports (room_key, player_id, report, created_at) VALUES (?, ?, ?, ?)",
    [key, reporterId, report, nowIso]
  );
  const reports = await queryTurso("SELECT player_id FROM ludo_room_reports WHERE room_key = ? AND report = ?", [key, report]);
  const agree = reports.filter((r) => stayed.includes(String(r.player_id))).length;
  if (forfeit) {
    if (!(await mabarConfirmsQuit(room.roomMatchId, second.player_id, reporterId))) {
      return { ranked: false, reason: "keluar_belum_terverifikasi" };
    }
  } else if (agree < Math.max(2, Math.floor(stayed.length / 2) + 1)) {
    return { ranked: false, reason: "menunggu_laporan_lain" };
  }
  const claimed = await queryTurso(
    "INSERT OR IGNORE INTO ludo_room_applied (room_key, applied_at) VALUES (?, ?) RETURNING room_key",
    [key, nowIso]
  );
  if (!claimed.length) return { ranked: false, reason: "sudah_dihitung" };

  const mapBonus = isShort ? 0 : await getMapRankBonus(mapId);
  const changes = [];
  for (const [i, r] of room.results.entries()) {
    const prev = await startingRank(seasonId, r.player_id);
    const prevRp = Number(prev.rank_points);
    let delta = ludoDelta(prevRp, room.results.length, i, r.captures, r.quit, r.deaths);
    if (!isShort && !r.quit && delta > 0 && mapBonus > 0) delta += mapBonus;
    if (isShort && !r.quit) delta = 0; // keluar cepat tetap dihukum, tetapi tidak memberi poin (cegah farming)
    const nextRp = Math.max(0, prevRp + delta);
    await saveRank(seasonId, r.player_id, nextRp, Number(prev.wins) + (i === 0 && !r.quit && !isShort ? 1 : 0), Number(prev.matches_played) + 1, nowIso);
    changes.push({ player_id: r.player_id, rp_before: prevRp, rp_after: nextRp, rp_delta: nextRp - prevRp, tier: ludoTier(nextRp) });
  }
  return { ranked: true, changes };
}

// Leaderboard terpadu: AI bot dan pemain human dihitung & diurutkan secara identik
// dalam satu query (rank_points DESC, wins DESC, total_xp DESC).
export async function getLudoBoard(seasonId, playerId, limit) {
  await ensureRankScale(seasonId);
  const baseSelect = `SELECT g.player_id, COALESCE(p.nickname, g.player_id) AS nickname, COALESCE(p.avatar_color, 0) AS avatar_color,
      COALESCE(p.avatar_id, 'av_01') AS avatar_id, COALESCE(p.frame_id, 'cyan') AS frame_id,
      g.rank_points, g.tier, g.wins, g.matches_played, COALESCE(p.total_xp, 0) AS total_xp
    FROM game_ranks g LEFT JOIN players p ON p.player_id = g.player_id`;
  const [rows, mine, rivals] = await Promise.all([
    queryTurso(
      `${baseSelect} WHERE g.game_id = ? AND g.season_id = ?
       ORDER BY g.rank_points DESC, g.wins DESC, total_xp DESC LIMIT ?`,
      [LUDO_GAME_ID, seasonId, limit]
    ),
    playerId ? getLudoRank(seasonId, playerId) : Promise.resolve(null),
    playerId
      ? queryTurso(
        `SELECT opponent_id, opponent_name, wins, losses, kills_on_opp, deaths_by_opp, last_match_at
         FROM game_rivals WHERE game_id = ? AND player_id = ? ORDER BY (wins + losses) DESC, last_match_at DESC LIMIT 15`,
        [LUDO_GAME_ID, playerId])
      : Promise.resolve([]),
  ]);
  const leaderboard = rows.map((r, i) => ({
    rank: i + 1,
    is_ai: isAiPlayerId(r.player_id),
    ...r,
    tier: ludoTier(Number(r.rank_points)),
  }));
  return { leaderboard, mine, rivals };
}
