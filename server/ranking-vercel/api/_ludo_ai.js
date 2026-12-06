// 144 akun AI khusus 3D Ludo (12 x 12 nama). Disimpan di game_ranks, terpisah dari AI The Cup Tip.
import { queryTurso, queryTursoBatch } from "./_turso.js";
import { LUDO_GAME_ID, START_RP, getLudoRank, getMapRankBonus, ludoDelta, tierMins, ludoTier, saveRank, startingRank } from "./_ludo_rank.js";

const A = ["Raja", "Ratu", "Naga", "Elang", "Macan", "Singa", "Panda", "Rubah", "Kobra", "Garuda", "Ninja", "Bintang"];
const B = ["Dadu", "Emas", "Neon", "Turbo", "Petir", "Badai", "Api", "Salju", "Sakti", "Jagoan", "Kilat", "Hoki"];
const FRAMES = ["cyan", "gold", "crimson", "emerald", "violet", "blaze"];
// [jumlah, LP minimum, LP maksimum] dari tier tertinggi ke terendah
const SPREAD = [[4, 1550, 1700], [10, 750, 1549], [22, 350, 749], [36, 150, 349], [56, 50, 149], [16, 0, 49]];

export const LUDO_AI = (() => {
  const lp = SPREAD.flatMap(([n, lo, hi]) => Array.from({ length: n }, (_, i) => lo + Math.round(((hi - lo) * i) / n)));
  return lp.map((rp, i) => {
    const k = (i * 53) % 144; // acak tetap: setiap kombinasi nama terpakai tepat sekali
    return {
      player_id: `ai-bot-l${String(i + 1).padStart(3, "0")}`,
      nickname: A[Math.floor(k / 12)] + B[k % 12],
      avatar_id: `av_${String((k % 50) + 1).padStart(2, "0")}`,
      frame_id: FRAMES[k % 6],
      avatar_color: k % 4,
      initial_rp: rp,
    };
  });
})();

const INITIAL = new Map(LUDO_AI.map((a) => [a.player_id, a.initial_rp]));
const AI_KNOWN = new Set(INITIAL.keys());

// ---------------------------------------------------------------- RP AI: rumus SAMA dengan pemain (ludoDelta)
// Hanya ada lantai 0 dan batas atas pengaman. Statistik kill/dimakan AI di simulasi latar belakang dibangkitkan acak.
export const AI_MIN = 0;
export const AI_MAX = 2200;
export function forgetSeeded() { seeded.clear(); }

export function aiDeltaFor(id, rp, n, idx, captures = 0, deaths = 0, mult = 1, mapBonus = 0) {
  let d = ludoDelta(rp, n, idx, captures, false, deaths);
  if (d > 0) {
    if (mult !== 1) d = Math.round(d * mult);
    if (mapBonus > 0) d += mapBonus;
  }
  return Math.max(0, rp + d) - rp;
}

// Kill & dimakan acak untuk match simulasi: total dimakan = total kill; juara cenderung banyak kill
export function simStats(n) {
  const kills = Array.from({ length: n }, (_, i) => Math.max(0, Math.round(2.6 - 0.7 * i + (Math.random() * 2.4 - 1.0))));
  let total = kills.reduce((a, b) => a + b, 0);
  const deaths = Array(n).fill(0);
  for (; total > 0; total--) {
    let r = Math.random() * ((n * (n + 1)) / 2), j = 0;
    for (; j < n - 1; j++) { r -= j + 1; if (r <= 0) break; } // pemain peringkat bawah lebih sering dimakan
    deaths[j]++;
  }
  return kills.map((k, i) => ({ captures: k, deaths: deaths[i] }));
}

// SQL tier — HARUS sinkron dengan ludoTier() di _ludo_rank.js
const tierCase = (e) => {
  const m = tierMins();
  return `CASE WHEN ${e} >= ${m[5]} THEN 'Raja' WHEN ${e} >= ${m[4]} THEN 'Patih' WHEN ${e} >= ${m[3]} THEN 'Adipati' ` +
    `WHEN ${e} >= ${m[2]} THEN 'Tumenggung' WHEN ${e} >= ${m[1]} THEN 'Ksatria' ELSE 'Prajurit' END`;
};
const NEW_RP = "MAX(?1, rank_points + ?3)";
export const updateAiSql = () =>
  `UPDATE game_ranks SET rank_points = ${NEW_RP}, tier = ${tierCase(NEW_RP)}, wins = wins + ?4, ` +
  `matches_played = matches_played + 1, updated_at = ?5 WHERE game_id = ?6 AND season_id = ?7 AND player_id = ?8`;

// Perubahan LP AI bersifat RELATIF (rank_points + delta di SQL), jadi dua instance server yang menyentuh AI yang sama tidak
// saling menimpa. Semua baris dikirim dalam satu permintaan HTTP.
async function applyAiDeltas(seasonId, entries, nowIso) {
  if (!entries.length) return;
  await queryTursoBatch(
    entries.map((e) => ({
      sql: updateAiSql(),
      args: [AI_MIN, AI_MAX, e.delta, e.win ? 1 : 0, nowIso, LUDO_GAME_ID, seasonId, e.id],
    }))
  );
}

async function readAiRanks(seasonId, ids) {
  if (!ids.length) return new Map();
  const rows = await queryTurso(
    `SELECT player_id, rank_points, wins, matches_played FROM game_ranks
     WHERE game_id = ? AND season_id = ? AND player_id IN (${ids.map(() => "?").join(", ")})`,
    [LUDO_GAME_ID, seasonId, ...ids]
  );
  return new Map(rows.map((r) => [String(r.player_id), r]));
}

// ---------------------------------------------------------------- penyemaian akun AI
const seeded = new Set();

export async function ensureLudoAi(seasonId) {
  if (seeded.has(seasonId)) return;
  // Satu query penanda: bila 144 AI sudah ada, selesai (cold start dulu ±12 query berurutan)
  const have = await queryTurso(
    "SELECT COUNT(*) AS n FROM game_ranks WHERE game_id = ? AND season_id = ? AND player_id LIKE 'ai-bot-l%'",
    [LUDO_GAME_ID, seasonId]
  );
  if (Number(have[0]?.n) >= LUDO_AI.length) {
    seeded.add(seasonId);
    return;
  }
  const now = new Date().toISOString();
  await queryTursoBatch([
    {
      sql: `INSERT OR IGNORE INTO players (player_id, nickname, avatar_color, avatar_id, frame_id, total_xp, lifetime_wins, lifetime_matches, updated_at)
            VALUES ${LUDO_AI.map(() => "(?, ?, ?, ?, ?, 0, 0, 0, ?)").join(", ")}`,
      args: LUDO_AI.flatMap((a) => [a.player_id, a.nickname, a.avatar_color, a.avatar_id, a.frame_id, now]),
    },
    {
      sql: `INSERT OR IGNORE INTO game_ranks (game_id, season_id, player_id, rank_points, tier, wins, matches_played, updated_at)
            VALUES ${LUDO_AI.map(() => "(?, ?, ?, ?, ?, 0, 0, ?)").join(", ")}`,
      args: LUDO_AI.flatMap((a) => [LUDO_GAME_ID, seasonId, a.player_id, a.initial_rp, ludoTier(a.initial_rp), now]),
    },
  ]);
  seeded.add(seasonId);
}

const AI_LEASE_SECONDS = 360; // 6 menit cooldown agar user bersamaan tidak kebagian bot yang sama
const INACTIVE_GUEST_HOURS = Math.max(1, Number(process.env.LUDO_GUEST_BOT_INACTIVE_HOURS || 24));
let leaseTableReady = false;

function guestCutoffIso() {
  return new Date(Date.now() - INACTIVE_GUEST_HOURS * 3600 * 1000).toISOString();
}

async function ensureLeaseTable() {
  if (leaseTableReady) return;
  await queryTursoBatch([
    {
      sql: `CREATE TABLE IF NOT EXISTS ludo_ai_leases (
              player_id TEXT PRIMARY KEY,
              leased_until INTEGER NOT NULL
            )`,
      args: [],
    },
    {
      sql: `CREATE TABLE IF NOT EXISTS accounts (
              google_sub TEXT PRIMARY KEY,
              player_id TEXT NOT NULL UNIQUE,
              email TEXT NOT NULL DEFAULT '',
              name TEXT NOT NULL DEFAULT '',
              created_at TEXT NOT NULL,
              last_login_at TEXT NOT NULL
            )`,
      args: [],
    },
  ]);
  leaseTableReady = true;
}

// Validasi lawan AI: boleh bot bawaan (AI_KNOWN) ATAU akun tamu tidak aktif (bukan akun Google di tabel accounts)
async function validateOpponents(seasonId, ids) {
  const unknown = ids.filter((id) => !AI_KNOWN.has(id));
  if (!unknown.length) return true;
  await ensureLeaseTable();
  const rows = await queryTurso(
    `SELECT g.player_id
     FROM game_ranks g
     JOIN players p ON p.player_id = g.player_id
     LEFT JOIN accounts a ON a.player_id = g.player_id
     WHERE g.game_id = ? AND g.season_id = ? AND a.player_id IS NULL
       AND g.player_id IN (${unknown.map(() => "?").join(", ")})`,
    [LUDO_GAME_ID, seasonId, ...unknown]
  );
  const validGuests = new Set(rows.map((r) => String(r.player_id)));
  return unknown.every((id) => validGuests.has(id));
}

// Lawan acak: gabungkan AI bawaan + akun tamu yang tidak aktif (>= 24 jam), utamakan poin rendah & tidak sedang dipakai user lain
export async function pickLudoOpponents(seasonId, playerId, count = 3) {
  await Promise.all([ensureLudoAi(seasonId), ensureLeaseTable()]);
  const nowSec = Math.floor(Date.now() / 1000);
  const cutoff = guestCutoffIso();
  const rows = await queryTurso(
    `SELECT g.player_id, p.nickname, p.avatar_color, p.avatar_id, p.frame_id, g.rank_points, g.tier, g.wins, g.matches_played, p.total_xp,
            COALESCE(l.leased_until, 0) AS leased_until,
            CASE WHEN g.player_id LIKE 'ai-bot-l%' THEN 0 ELSE 1 END AS is_guest_bot
     FROM game_ranks g
     JOIN players p ON p.player_id = g.player_id
     LEFT JOIN ludo_ai_leases l ON l.player_id = g.player_id
     LEFT JOIN accounts a ON a.player_id = g.player_id
     WHERE g.game_id = ? AND g.season_id = ? AND g.player_id != ?
       AND (
         g.player_id LIKE 'ai-bot-l%'
         OR (g.player_id NOT LIKE 'ai-bot-%' AND a.player_id IS NULL AND p.updated_at < ?)
       )`,
    [LUDO_GAME_ID, seasonId, String(playerId || ""), cutoff]
  );
  const picked = rows
    .map((row) => {
      const busyPenalty = Number(row.leased_until || 0) > nowSec ? 100000 : 0;
      const guestMix = Number(row.is_guest_bot || 0) === 1 ? -35 : 0;
      return { row, score: busyPenalty + guestMix + Number(row.rank_points ?? 0) + Math.random() * 180 };
    })
    .sort((a, b) => a.score - b.score)
    .slice(0, count)
    .map(({ row }) => {
      const { leased_until, is_guest_bot, ...clean } = row;
      return { ...clean, is_ai: true };
    });

  if (picked.length > 0) {
    const until = nowSec + AI_LEASE_SECONDS;
    const placeholders = picked.map(() => "(?, ?)").join(", ");
    const args = picked.flatMap((o) => [o.player_id, until]);
    await queryTurso(
      `INSERT INTO ludo_ai_leases (player_id, leased_until) VALUES ${placeholders}
       ON CONFLICT(player_id) DO UPDATE SET leased_until = excluded.leased_until`,
      args
    ).catch(() => {});
  }
  return picked;
}

const LEVEL_MULT = { easy: 0.5, mudah: 0.5, hard: 1.25, sulit: 1.25 };

// Match lawan AI: LP pemain dari urutan finis (rumus pemain + pengali level untuk poin tambah);
// LP AI memakai rumus AI nol-total. Simulasi AI latar belakang jalan PARALEL dengan penulisan ini (bukan setelahnya).
export async function applyLudoSolo(seasonId, playerId, body, nowIso) {
  if (!(Number(body.duration_s) >= 60)) return { ranked: false, reason: "match_terlalu_singkat" };
  const list = Array.isArray(body.ai_participants) ? body.ai_participants.slice(0, 3) : [];
  const seats = [{ player_id: playerId, placement: body.placement, captures: body.kills, deaths: body.deaths },
    ...list.map((a) => ({ player_id: String(a?.player_id || ""), placement: a?.placement, captures: a?.kills, deaths: a?.deaths }))];
  const places = seats.map((s) => Number(s.placement)).sort((a, b) => a - b);
  if (seats.length < 2 ||
      new Set(seats.map((s) => s.player_id)).size !== seats.length || !places.every((p, i) => p === i + 1)) {
    return { ranked: false, reason: "data_lawan_tidak_sah" };
  }
  const oppValid = await validateOpponents(seasonId, seats.slice(1).map((s) => s.player_id));
  if (!oppValid) {
    return { ranked: false, reason: "data_lawan_tidak_sah" };
  }
  // Batas kewajaran: maks 4 kill per menit (dan 48 per match) agar klien palsu tidak bisa farming RP
  const capKill = Math.min(48, Math.max(4, Math.ceil((Number(body.duration_s) / 60) * 4)));
  for (const s of seats) {
    s.captures = Math.min(capKill, Math.max(0, Math.round(Number(s.captures) || 0)));
    s.deaths = Math.min(96, Math.max(0, Math.round(Number(s.deaths) || 0)));
  }
  await ensureLudoAi(seasonId);
  const mult = LEVEL_MULT[String(body.difficulty || "").toLowerCase()] || 1;
  const mapBonus = await getMapRankBonus(body.map_id);
  const n = seats.length;
  const human = seats[0];
  const aiSeats = seats.slice(1);

  const humanTask = (async () => {
    const prev = await startingRank(seasonId, playerId);
    const before = Number(prev.rank_points);
    let delta = ludoDelta(before, n, Number(human.placement) - 1, Math.round(Number(human.captures) || 0), false, Math.round(Number(human.deaths) || 0));
    if (delta > 0) delta = Math.round(delta * mult) + mapBonus;
    const after = Math.max(0, before + delta);
    await saveRank(seasonId, playerId, after, Number(prev.wins) + (Number(human.placement) === 1 ? 1 : 0), Number(prev.matches_played) + 1, nowIso);
    return { player_id: playerId, placement: Number(human.placement), rp_before: before, rp_after: after, rp_delta: after - before, tier: ludoTier(after) };
  })();

  const aiTask = (async () => {
    const ranks = await readAiRanks(seasonId, aiSeats.map((s) => s.player_id));
    const entries = aiSeats.map((s) => {
      const before = Number(ranks.get(s.player_id)?.rank_points ?? INITIAL.get(s.player_id) ?? START_RP);
      const place = Number(s.placement);
      return { id: s.player_id, placement: place, before, delta: aiDeltaFor(s.player_id, before, n, place - 1, s.captures, s.deaths, mult, mapBonus), win: place === 1 };
    });
    await applyAiDeltas(seasonId, entries, nowIso);
    // Lepas lease bot segera setelah match selesai agar langsung tersedia di pool
    const finishedIds = entries.map((e) => e.id);
    if (finishedIds.length > 0) {
      await queryTurso(
        `DELETE FROM ludo_ai_leases WHERE player_id IN (${finishedIds.map(() => "?").join(",")})`,
        finishedIds
      ).catch(() => {});
    }
    return entries.map((e) => ({
      player_id: e.id, placement: e.placement, rp_before: e.before, rp_after: e.before + e.delta, rp_delta: e.delta, tier: ludoTier(e.before + e.delta),
    }));
  })();

  const sim = simulateLudoAi(seasonId, 2, seats.map((s) => s.player_id)).catch(() => {});
  const [humanChange, aiChanges] = await Promise.all([humanTask, aiTask, sim]);
  return { ranked: true, changes: [humanChange, ...aiChanges] };
}

// Match 4 pemain antar AI (2 query: 1 baca + 1 batch tulis). Kekuatan = LP AWAL (tetap), bukan LP sekarang,
// agar yang kaya tidak makin sering menang. Unsur acak kuat agar terjadi salip-menyalip.
export async function simulateLudoAi(seasonId, matches = 2, excludeIds = []) {
  await Promise.all([ensureLudoAi(seasonId), ensureLeaseTable()]);
  const skip = new Set(excludeIds);
  const guestRows = await queryTurso(
    `SELECT g.player_id
     FROM game_ranks g
     JOIN players p ON p.player_id = g.player_id
     LEFT JOIN accounts a ON a.player_id = g.player_id
     WHERE g.game_id = ? AND g.season_id = ? AND g.player_id NOT LIKE 'ai-bot-%'
       AND a.player_id IS NULL AND p.updated_at < ?
     LIMIT 60`,
    [LUDO_GAME_ID, seasonId, guestCutoffIso()]
  ).catch(() => []);
  const pool = [
    ...LUDO_AI.map((a) => a.player_id),
    ...guestRows.map((r) => String(r.player_id)),
  ].filter((id) => !skip.has(id)).sort(() => Math.random() - 0.5);
  const ids = pool.slice(0, matches * 4);
  const ranks = await readAiRanks(seasonId, ids);
  const entries = [];
  for (let m = 0; m < matches; m++) {
    const group = ids.slice(m * 4, m * 4 + 4).map((id) => ({
      id,
      rp: Number(ranks.get(id)?.rank_points ?? INITIAL.get(id) ?? START_RP),
      perf: Number(INITIAL.get(id) ?? START_RP) * 0.15 + Math.random() * 300,
    }));
    if (group.length < 2) continue;
    group.sort((a, b) => b.perf - a.perf);
    const st = simStats(group.length);
    group.forEach((g, i) => entries.push({ id: g.id, delta: aiDeltaFor(g.id, g.rp, group.length, i, st[i].captures, st[i].deaths), win: i === 0 }));
  }
  await applyAiDeltas(seasonId, entries, new Date().toISOString());
}

// Pembatas GLOBAL di database (bukan hanya per instance): satu tick per 10 menit untuk seluruh server.
// Klaim atomik lewat UPSERT bersyarat + RETURNING; instance yang kalah klaim tidak menjalankan apa pun.
const TICK_MS = 600000;
let lastTick = 0; // pencegah cepat tanpa DB
let stateReady = false;
export async function maybeTickLudoAi(seasonId) {
  if (Date.now() - lastTick < TICK_MS) return;
  lastTick = Date.now();
  if (!stateReady) {
    await queryTurso("CREATE TABLE IF NOT EXISTS ludo_ai_state (season_id TEXT PRIMARY KEY, last_tick INTEGER NOT NULL)");
    stateReady = true;
  }
  const now = Date.now();
  const claimed = await queryTurso(
    `INSERT INTO ludo_ai_state (season_id, last_tick) VALUES (?1, ?2)
     ON CONFLICT(season_id) DO UPDATE SET last_tick = ?2 WHERE ludo_ai_state.last_tick < ?3
     RETURNING season_id`,
    [seasonId, now, now - TICK_MS]
  );
  if (!claimed.length) return;
  await simulateLudoAi(seasonId, 2);
}
