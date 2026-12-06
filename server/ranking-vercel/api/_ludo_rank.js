// Rank 3D Ludo standalone (game_id "ludo3d"). Hanya Mabar; terpisah dari season_ranks The Cup Tip.
import { queryTurso } from "./_turso.js";
import { isAiPlayerId } from "./_ai_accounts.js";

export const LUDO_GAME_ID = "ludo3d";
export const START_RP = 500;
const QUIT_RP = -25;
// Poin duel per match: tiap kill (makan pion lawan) +10, tiap pion sendiri dimakan -5.
export const KILL_RP = 10;
export const DEATH_RP = 5;
export const MATCH_RP_MAX = 300; // batas atas perubahan RP satu match
export const MATCH_RP_MIN = -100;
export function duelRp(captures, deaths) {
  return Math.max(0, captures | 0) * KILL_RP - Math.max(0, deaths | 0) * DEATH_RP;
}
const PLACE_RP = { 2: [20, -14], 3: [24, 4, -16], 4: [30, 12, -8, -18] };

export function readGameId(req, body = {}) {
  return String(body.game_id || req.query?.game || req.headers?.["x-game-id"] || "").trim().toLowerCase().slice(0, 24);
}

// Misi yang relevan untuk 3D Ludo: mode ludo atau umum, tanpa metrik khas Cup Tip. Dipakai di semua respons.
export function missionsForGame(missions, gameId) {
  if (gameId !== LUDO_GAME_ID) return missions;
  return missions.filter((m) => {
    const mode = String(m.mode_filter || "").trim().toLowerCase();
    const metric = String(m.metric || "").trim().toLowerCase();
    if (mode) return mode === "ludo";
    return metric !== "bases" && metric !== "bosses";
  });
}

export function ludoTier(rp) {
  if (rp >= 2400) return "Raja";
  if (rp >= 1900) return "Patih";
  if (rp >= 1400) return "Adipati";
  if (rp >= 1000) return "Tumenggung";
  if (rp >= 700) return "Ksatria";
  return "Prajurit";
}

export function ludoDelta(prevRp, humans, index, captures, quit, deaths = 0) {
  let delta = quit ? QUIT_RP : PLACE_RP[humans][index] + duelRp(captures, deaths);
  if (!quit) delta = Math.max(MATCH_RP_MIN, Math.min(MATCH_RP_MAX, delta));
  if (delta < 0 && prevRp < 700) delta = Math.ceil(delta / 2);
  return delta;
}

export function seasonStartRp(lastRp) {
  return lastRp > START_RP ? START_RP + Math.floor((lastRp - START_RP) / 2) : START_RP;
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

export async function getLudoRank(seasonId, playerId) {
  const rows = await queryTurso(
    "SELECT rank_points, tier, wins, matches_played FROM game_ranks WHERE game_id = ? AND season_id = ? AND player_id = ? LIMIT 1",
    [LUDO_GAME_ID, seasonId, playerId]
  );
  if (!rows[0]) return null;
  return { ...rows[0], tier: ludoTier(Number(rows[0].rank_points)) };
}

export async function startingRank(seasonId, playerId) {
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
export async function submitLudoReport(seasonId, reporterId, raw, nowIso, isShort = false) {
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

  const changes = [];
  for (const [i, r] of room.results.entries()) {
    const prev = await startingRank(seasonId, r.player_id);
    const prevRp = Number(prev.rank_points);
    let delta = ludoDelta(prevRp, room.results.length, i, r.captures, r.quit, r.deaths);
    if (isShort && !r.quit) delta = 0; // keluar cepat tetap dihukum, tetapi tidak memberi poin (cegah farming)
    const nextRp = Math.max(0, prevRp + delta);
    await saveRank(seasonId, r.player_id, nextRp, Number(prev.wins) + (i === 0 && !r.quit && !isShort ? 1 : 0), Number(prev.matches_played) + 1, nowIso);
    changes.push({ player_id: r.player_id, rp_before: prevRp, rp_after: nextRp, rp_delta: nextRp - prevRp, tier: ludoTier(nextRp) });
  }
  return { ranked: true, changes };
}

// Auto-shrink AI di Leaderboard: selalu utamakan pemain asli, lalu isi sisa kuota (limit - jumlah pemain asli)
// dengan bot AI. Saat pemain asli >= limit (mis. 100+), Top 100 otomatis 100% pemain asli tanpa bot.
export async function getLudoBoard(seasonId, playerId, limit) {
  const baseSelect = `SELECT g.player_id, COALESCE(p.nickname, g.player_id) AS nickname, COALESCE(p.avatar_color, 0) AS avatar_color,
      COALESCE(p.avatar_id, 'av_01') AS avatar_id, COALESCE(p.frame_id, 'cyan') AS frame_id,
      g.rank_points, g.tier, g.wins, g.matches_played, COALESCE(p.total_xp, 0) AS total_xp
    FROM game_ranks g LEFT JOIN players p ON p.player_id = g.player_id`;
  const [humanRows, mine, rivals] = await Promise.all([
    queryTurso(
      `${baseSelect} WHERE g.game_id = ? AND g.season_id = ? AND g.player_id NOT LIKE 'ai-bot-%'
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
  const aiQuota = Math.max(0, limit - humanRows.length);
  const aiRows = aiQuota > 0
    ? await queryTurso(
      `${baseSelect} WHERE g.game_id = ? AND g.season_id = ? AND g.player_id LIKE 'ai-bot-%'
       ORDER BY g.rank_points DESC, g.wins DESC, total_xp DESC LIMIT ?`,
      [LUDO_GAME_ID, seasonId, aiQuota]
    )
    : [];
  const combined = [...humanRows, ...aiRows].sort((a, b) => {
    const dp = Number(b.rank_points ?? 0) - Number(a.rank_points ?? 0);
    if (dp !== 0) return dp;
    const dw = Number(b.wins ?? 0) - Number(a.wins ?? 0);
    if (dw !== 0) return dw;
    return Number(b.total_xp ?? 0) - Number(a.total_xp ?? 0);
  }).slice(0, limit);
  const leaderboard = combined.map((r, i) => ({
    rank: i + 1,
    is_ai: isAiPlayerId(r.player_id),
    ...r,
    tier: ludoTier(Number(r.rank_points)),
  }));
  return { leaderboard, mine, rivals };
}
