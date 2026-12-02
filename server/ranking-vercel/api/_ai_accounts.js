import { Faker, en } from "@faker-js/faker";
import { computeTier, queryTurso } from "./_turso.js";

export const AI_ID_PREFIX = "ai-bot-";
export const AI_ACCOUNT_COUNT = 100;

const MAX_NAME_LEN = 14;
const VALID_FRAMES = ["cyan", "gold", "crimson", "emerald", "violet", "blaze"];
const FALLBACK_ADJ = [
  "Cyber", "Neon", "Turbo", "Blaze", "Frost", "Apex", "Nova", "Volt", "Hyper", "Shadow",
];
const FALLBACK_NOUN = [
  "Viper", "Wolf", "Falcon", "Titan", "Mecha", "Striker", "Ronin", "Spark", "Ace", "Knight",
];

function cleanWord(raw) {
  const only = String(raw || "").replace(/[^a-zA-Z0-9]/g, "");
  if (!only) return "";
  return only.charAt(0).toUpperCase() + only.slice(1).toLowerCase();
}

// Gaya gamertag 100% identik dengan bootstrap.js (pemain human)
function rollSeededGamertag(f) {
  const style = f.number.int({ min: 0, max: 3 });
  let p1 = "";
  let p2 = "";

  try {
    if (style === 0) {
      p1 = cleanWord(f.word.adjective({ length: { min: 3, max: 6 } }));
      p2 = cleanWord(f.animal.type());
    } else if (style === 1) {
      p1 = cleanWord(f.word.adjective({ length: { min: 3, max: 6 } }));
      p2 = cleanWord(f.hacker.noun());
    } else if (style === 2) {
      p1 = cleanWord(f.person.firstName());
      p2 = cleanWord(f.animal.type());
    } else {
      p1 = cleanWord(f.word.adjective({ length: { min: 3, max: 5 } }));
      p2 = cleanWord(f.person.firstName());
    }
  } catch {
    // fallback di bawah
  }

  if (p1.length < 3) p1 = FALLBACK_ADJ[f.number.int({ min: 0, max: FALLBACK_ADJ.length - 1 })];
  if (p2.length < 3) p2 = FALLBACK_NOUN[f.number.int({ min: 0, max: FALLBACK_NOUN.length - 1 })];

  let base = `${p1.slice(0, 7)}${p2.slice(0, 7)}`;
  if (base.length > MAX_NAME_LEN) {
    base = base.slice(0, MAX_NAME_LEN);
  }
  if (base.length <= MAX_NAME_LEN - 2 && f.datatype.boolean()) {
    const num = f.number.int({ min: 10, max: 99 });
    base = `${base}${num}`;
  }
  if (base.length < 4) {
    base = `Cup${f.number.int({ min: 100, max: 999 })}`;
  }
  return base.slice(0, MAX_NAME_LEN);
}

function buildSeededAiAccounts(count = AI_ACCOUNT_COUNT) {
  // Instance Faker terisolasi dengan seed tetap agar 100 akun AI konsisten lintas deploy & tidak mengganggu faker global
  const f = new Faker({ locale: [en] });
  f.seed(20261202);

  const usedNames = new Set();
  const list = [];

  for (let i = 1; i <= count; i++) {
    const playerId = `${AI_ID_PREFIX}${String(i).padStart(3, "0")}`;

    let nickname = rollSeededGamertag(f);
    let tries = 0;
    while (usedNames.has(nickname.toLowerCase()) && tries < 10) {
      nickname = rollSeededGamertag(f);
      tries += 1;
    }
    if (usedNames.has(nickname.toLowerCase())) {
      const suf = String(100 + i);
      nickname = `${nickname.slice(0, MAX_NAME_LEN - suf.length)}${suf}`;
    }
    usedNames.add(nickname.toLowerCase());

    const avNum = f.number.int({ min: 1, max: 50 });
    const avatarId = `av_${String(avNum).padStart(2, "0")}`;
    const frameId = VALID_FRAMES[f.number.int({ min: 0, max: VALID_FRAMES.length - 1 })];
    const avatarColor = f.number.int({ min: 0, max: 3 });

    // Sebaran RP alami: mayoritas di 80..260 RP (sekitar pemain baru), sebagian merangkak ke Veteran/Elite (hingga ~620 RP)
    let initialRp;
    if (i <= 8) {
      initialRp = f.number.int({ min: 420, max: 620 });
    } else if (i <= 25) {
      initialRp = f.number.int({ min: 240, max: 419 });
    } else if (i <= 75) {
      initialRp = f.number.int({ min: 90, max: 239 });
    } else {
      initialRp = f.number.int({ min: 45, max: 95 });
    }

    list.push({
      player_id: playerId,
      nickname,
      avatar_id: avatarId,
      frame_id: frameId,
      avatar_color: avatarColor,
      initial_rp: initialRp,
    });
  }

  return list;
}

export const AI_ACCOUNTS = buildSeededAiAccounts(AI_ACCOUNT_COUNT);
const AI_BY_ID = new Map(AI_ACCOUNTS.map((a) => [a.player_id, a]));
const seededSeasons = new Set();

export function isAiPlayerId(id) {
  return String(id || "").trim().startsWith(AI_ID_PREFIX);
}

export function findAiAccount(id) {
  return AI_BY_ID.get(String(id || "").trim()) || null;
}

export async function ensureAiAccounts(seasonId) {
  const sid = String(seasonId || "").trim();
  if (!sid || seededSeasons.has(sid)) return;

  const cntRows = await queryTurso(
    `SELECT COUNT(*) AS cnt FROM season_ranks WHERE season_id = ? AND player_id LIKE 'ai-bot-%'`,
    [sid]
  );
  const existingCount = Number(cntRows[0]?.cnt || 0);
  if (existingCount >= AI_ACCOUNT_COUNT) {
    seededSeasons.add(sid);
    return;
  }

  const nowIso = new Date().toISOString();
  const CHUNK_SIZE = 25;
  for (let start = 0; start < AI_ACCOUNTS.length; start += CHUNK_SIZE) {
    const chunk = AI_ACCOUNTS.slice(start, start + CHUNK_SIZE);

    const pPlaceholders = chunk.map(() => "(?, ?, ?, ?, ?, 0, 0, 0, ?)").join(", ");
    const pArgs = [];
    for (const acc of chunk) {
      pArgs.push(acc.player_id, acc.nickname, acc.avatar_color, acc.avatar_id, acc.frame_id, nowIso);
    }
    await queryTurso(
      `INSERT OR IGNORE INTO players
       (player_id, nickname, avatar_color, avatar_id, frame_id, total_xp, lifetime_wins, lifetime_matches, updated_at)
       VALUES ${pPlaceholders}`,
      pArgs
    );

    const sPlaceholders = chunk.map(() => "(?, ?, ?, ?, 0, 0, ?)").join(", ");
    const sArgs = [];
    for (const acc of chunk) {
      sArgs.push(sid, acc.player_id, acc.initial_rp, computeTier(acc.initial_rp), nowIso);
    }
    await queryTurso(
      `INSERT OR IGNORE INTO season_ranks
       (season_id, player_id, rank_points, tier, wins, matches_played, updated_at)
       VALUES ${sPlaceholders}`,
      sArgs
    );
  }

  seededSeasons.add(sid);
}

export function computeAiMatchDelta({
  won = false,
  placement = 4,
  kills = 0,
  basesDestroyed = 0,
  diffMult = 1.0,
  isShortMatch = false,
  modeBase = 20,
} = {}) {
  if (isShortMatch) {
    return { rpDelta: 0, xpDelta: 0 };
  }
  const k = Math.max(0, Math.min(50, Math.round(Number(kills) || 0)));
  const b = Math.max(0, Math.min(4, Math.round(Number(basesDestroyed) || 0)));
  const mult = Number.isFinite(Number(diffMult)) ? Number(diffMult) : 1.0;
  const pos = Math.max(1, Math.min(4, Math.round(Number(placement) || (won ? 1 : 4))));
  const isWin = !!won || pos === 1;

  if (isWin) {
    const modeBaseRp = (Number(modeBase) || 20) + 5;
    const rpDelta = Math.round((modeBaseRp + k * 3 + b * 10) * mult);
    const xpDelta = Math.round((65 + k * 12 + b * 25) * mult);
    return { rpDelta, xpDelta };
  }

  const placeBase = pos === 2 ? 6 : pos === 3 ? -4 : -10;
  const rpDelta = Math.max(-15, Math.round((placeBase + k * 2 + b * 5) * mult));
  const xpDelta = Math.round((20 + k * 8 + b * 15) * mult);
  return { rpDelta, xpDelta };
}

function shuffleInPlace(arr) {
  for (let i = arr.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    const tmp = arr[i];
    arr[i] = arr[j];
    arr[j] = tmp;
  }
  return arr;
}

function randInt(min, max) {
  return Math.floor(Math.random() * (max - min + 1)) + min;
}

// Pilih N (default 3) lawan AI secara acak dari 100 akun AI live di server (soft-matchmaking + random luas)
export async function pickRandomServerAiOpponents(seasonId, playerRp = 100, count = 3) {
  const sid = String(seasonId || "").trim();
  const want = Math.max(1, Math.min(6, Math.round(Number(count) || 3)));
  await ensureAiAccounts(sid);

  const rows = await queryTurso(
    `SELECT
       sr.player_id,
       COALESCE(p.nickname, sr.player_id) AS nickname,
       COALESCE(p.avatar_color, 0) AS avatar_color,
       COALESCE(p.avatar_id, 'av_01') AS avatar_id,
       COALESCE(p.frame_id, 'cyan') AS frame_id,
       sr.rank_points,
       sr.tier,
       sr.wins,
       sr.matches_played,
       COALESCE(p.total_xp, 0) AS total_xp
     FROM season_ranks sr
     LEFT JOIN players p ON p.player_id = sr.player_id
     WHERE sr.season_id = ? AND sr.player_id LIKE 'ai-bot-%'`,
    [sid]
  );

  const targetRp = Number.isFinite(Number(playerRp)) ? Number(playerRp) : 100;
  const scored = rows.map((r) => ({
    score: Math.abs(Number(r.rank_points || 100) - targetRp) * 0.45 + Math.random() * 450,
    row: r,
  }));
  scored.sort((a, b) => a.score - b.score);

  return scored.slice(0, want).map(({ row }) => ({
    player_id: row.player_id,
    nickname: row.nickname,
    avatar_color: Number(row.avatar_color ?? 0),
    avatar_id: row.avatar_id || "av_01",
    frame_id: row.frame_id || "cyan",
    rank_points: Number(row.rank_points ?? 100),
    tier: row.tier || computeTier(Number(row.rank_points ?? 100)),
    wins: Number(row.wins ?? 0),
    matches_played: Number(row.matches_played ?? 0),
    total_xp: Number(row.total_xp ?? 0),
    is_ai: true,
  }));
}

// Simulasikan beberapa pertandingan 4-tim antar AI lain di background agar progres rank Top 100 selalu dinamis
export async function simulateBackgroundAiMatches(seasonId, excludeIds = [], matchCount = 2) {
  const sid = String(seasonId || "").trim();
  const numMatches = Math.max(0, Math.min(5, Math.round(Number(matchCount) || 0)));
  if (!sid || numMatches <= 0) return [];
  await ensureAiAccounts(sid);

  const excl = new Set((Array.isArray(excludeIds) ? excludeIds : []).map((x) => String(x || "").trim()));
  const rows = await queryTurso(
    `SELECT sr.player_id, sr.rank_points, sr.wins, sr.matches_played
     FROM season_ranks sr
     WHERE sr.season_id = ? AND sr.player_id LIKE 'ai-bot-%'`,
    [sid]
  );

  const pool = rows.filter((r) => !excl.has(String(r.player_id || "").trim()));
  shuffleInPlace(pool);

  const nowIso = new Date().toISOString();
  const updates = [];
  const totalNeeded = Math.min(pool.length, numMatches * 4);
  const actualMatches = Math.floor(totalNeeded / 4);

  for (let m = 0; m < actualMatches; m++) {
    const group = pool.slice(m * 4, m * 4 + 4);
    // Urutkan peringkat #1..#4 dengan bobot RP ringan + unsur acak kuat agar terjadi upset & salip-menyalip alami
    const ranked = group
      .map((g) => ({
        g,
        perf: Number(g.rank_points || 100) * 0.25 + Math.random() * 240,
      }))
      .sort((a, b) => b.perf - a.perf);

    for (let idx = 0; idx < ranked.length; idx++) {
      const placement = idx + 1;
      const g = ranked[idx].g;
      const aiId = String(g.player_id);
      const won = placement === 1;
      const kills =
        placement === 1 ? randInt(3, 7)
        : placement === 2 ? randInt(1, 5)
        : placement === 3 ? randInt(0, 3)
        : randInt(0, 2);
      const basesDestroyed = placement === 1 ? randInt(1, 2) : placement === 2 ? randInt(0, 1) : 0;

      const { rpDelta, xpDelta } = computeAiMatchDelta({
        won,
        placement,
        kills,
        basesDestroyed,
        diffMult: 1.0,
        isShortMatch: false,
        modeBase: 20,
      });

      const prevRp = Number(g.rank_points ?? 100);
      const nextRp = Math.max(0, prevRp + rpDelta);
      const nextTier = computeTier(nextRp);
      const nextWins = Number(g.wins ?? 0) + (won ? 1 : 0);
      const nextMatches = Number(g.matches_played ?? 0) + 1;

      await queryTurso(
        `UPDATE season_ranks
         SET rank_points = ?, tier = ?, wins = ?, matches_played = ?, updated_at = ?
         WHERE season_id = ? AND player_id = ?`,
        [nextRp, nextTier, nextWins, nextMatches, nowIso, sid, aiId]
      );
      await queryTurso(
        `UPDATE players
         SET total_xp = MAX(0, total_xp + ?),
             lifetime_wins = lifetime_wins + ?,
             lifetime_matches = lifetime_matches + 1,
             updated_at = ?
         WHERE player_id = ?`,
        [xpDelta, won ? 1 : 0, nowIso, aiId]
      );

      updates.push({
        player_id: aiId,
        placement,
        rp_before: prevRp,
        rp_after: nextRp,
        rp_delta: rpDelta,
        tier: nextTier,
      });
    }
  }

  return updates;
}

const lastBgTickBySeason = new Map();

// Cooldown ringan (default 3 menit) untuk simulasi AI otomatis saat user membuka Leaderboard
export async function maybeTickDynamicAiRanks(seasonId, minIntervalMs = 180000) {
  const sid = String(seasonId || "").trim();
  if (!sid) return [];
  const now = Date.now();
  const prev = lastBgTickBySeason.get(sid) || 0;
  if (now - prev < minIntervalMs) {
    return [];
  }
  lastBgTickBySeason.set(sid, now);
  return simulateBackgroundAiMatches(sid, [], 2);
}
