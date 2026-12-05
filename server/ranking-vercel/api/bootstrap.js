import { faker } from "@faker-js/faker/locale/en";
import { ensureActiveSeason, queryTurso, setCors } from "./_turso.js";

import { contentGame } from "./_game.js";
import { LUDO_GAME_ID, readGameId } from "./_ludo_rank.js";

const MAX_NAME_LEN = 14;
const VALID_AVATARS = new Set(
  Array.from({ length: 50 }, (_, i) => `av_${String(i + 1).padStart(2, "0")}`)
);
const VALID_FRAMES = ["cyan", "gold", "crimson", "emerald", "violet", "blaze"];
const VALID_FRAMES_SET = new Set(VALID_FRAMES);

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

function randomAvatarId() {
  const n = faker.number.int({ min: 1, max: 50 });
  return `av_${String(n).padStart(2, "0")}`;
}

function randomFrameId() {
  return VALID_FRAMES[faker.number.int({ min: 0, max: VALID_FRAMES.length - 1 })];
}

export function rollFakerGamertag() {
  const style = faker.number.int({ min: 0, max: 3 });
  let p1 = "";
  let p2 = "";

  try {
    if (style === 0) {
      p1 = cleanWord(faker.word.adjective({ length: { min: 3, max: 6 } }));
      p2 = cleanWord(faker.animal.type());
    } else if (style === 1) {
      p1 = cleanWord(faker.word.adjective({ length: { min: 3, max: 6 } }));
      p2 = cleanWord(faker.hacker.noun());
    } else if (style === 2) {
      p1 = cleanWord(faker.person.firstName());
      p2 = cleanWord(faker.animal.type());
    } else {
      p1 = cleanWord(faker.word.adjective({ length: { min: 3, max: 5 } }));
      p2 = cleanWord(faker.person.firstName());
    }
  } catch {
    // fallback di bawah
  }

  if (p1.length < 3) p1 = FALLBACK_ADJ[faker.number.int({ min: 0, max: FALLBACK_ADJ.length - 1 })];
  if (p2.length < 3) p2 = FALLBACK_NOUN[faker.number.int({ min: 0, max: FALLBACK_NOUN.length - 1 })];

  // Jaga agar kombinasi tetap tajam & <= 14 karakter
  let base = `${p1.slice(0, 7)}${p2.slice(0, 7)}`;
  if (base.length > MAX_NAME_LEN) {
    base = base.slice(0, MAX_NAME_LEN);
  }
  // Tambahkan akhiran 2 angka jika masih muat dan memberi nuansa esports
  if (base.length <= MAX_NAME_LEN - 2 && faker.datatype.boolean()) {
    const num = faker.number.int({ min: 10, max: 99 });
    base = `${base}${num}`;
  }
  if (base.length < 4) {
    base = `Cup${faker.number.int({ min: 100, max: 999 })}`;
  }
  return base.slice(0, MAX_NAME_LEN);
}

async function pickUniqueNickname(playerId) {
  let candidate = rollFakerGamertag();
  for (let attempt = 0; attempt < 6; attempt++) {
    candidate = rollFakerGamertag();
    const dup = await queryTurso(
      "SELECT 1 AS x FROM players WHERE LOWER(nickname) = LOWER(?) AND player_id != ? LIMIT 1",
      [candidate, playerId]
    );
    if (dup.length === 0) {
      return candidate;
    }
  }
  const suffix = String(faker.number.int({ min: 100, max: 999 }));
  return `${candidate.slice(0, MAX_NAME_LEN - 3)}${suffix}`;
}

function sanitizeAvatar(val) {
  const s = String(val || "").trim();
  return VALID_AVATARS.has(s) ? s : "";
}

function sanitizeFrame(val) {
  const s = String(val || "").trim();
  return VALID_FRAMES_SET.has(s) ? s : "";
}

// GET /api/bootstrap — preview acak (tanpa menulis DB) untuk tes & health check
// POST /api/bootstrap — inisialisasi pemain baru (idempoten) atau reroll nama unik Faker + avatar & bingkai
export default async function handler(req, res) {
  setCors(res);
  if (req.method === "OPTIONS") return res.status(200).end();

  try {
    if (req.method === "GET") {
      return res.status(200).json({
        ok: true,
        preview: {
          nickname: rollFakerGamertag(),
          avatar_id: randomAvatarId(),
          frame_id: randomFrameId(),
        },
      });
    }

    if (req.method !== "POST") {
      return res.status(405).json({ ok: false, error: "Method not allowed" });
    }

    const body = typeof req.body === "string" ? JSON.parse(req.body || "{}") : (req.body || {});
    const playerId = String(body.player_id || "").trim().slice(0, 64);
    if (!playerId) {
      return res.status(400).json({ ok: false, error: "player_id wajib diisi" });
    }

    const reroll = Boolean(body.reroll);
    const avatarColor = Math.max(0, Math.min(3, parseInt(body.avatar_color ?? 0, 10) || 0));
    const clientAvatar = sanitizeAvatar(body.avatar_id);
    const clientFrame = sanitizeFrame(body.frame_id);
    const nowIso = new Date().toISOString();

    const season = await ensureActiveSeason(contentGame(req, body));
    const isLudo = readGameId(req, body) === LUDO_GAME_ID; // pemain 3D Ludo tidak masuk rank Cup Tip
    const existing = await queryTurso(
      `SELECT nickname, avatar_color, COALESCE(avatar_id, 'av_01') AS avatar_id, COALESCE(frame_id, 'cyan') AS frame_id
       FROM players WHERE player_id = ? LIMIT 1`,
      [playerId]
    );

    if (existing.length > 0 && !reroll) {
      if (!isLudo) await queryTurso(
        `INSERT OR IGNORE INTO season_ranks (season_id, player_id, rank_points, tier, wins, matches_played, updated_at)
         VALUES (?, ?, 100, 'Rookie C', 0, 0, ?)`,
        [season.season_id, playerId, nowIso]
      );
      const row = existing[0];
      return res.status(200).json({
        ok: true,
        created: false,
        rerolled: false,
        player: {
          player_id: playerId,
          nickname: String(row.nickname || "").slice(0, MAX_NAME_LEN) || rollFakerGamertag(),
          avatar_color: Number(row.avatar_color ?? avatarColor),
          avatar_id: sanitizeAvatar(row.avatar_id) || "av_01",
          frame_id: sanitizeFrame(row.frame_id) || "cyan",
        },
      });
    }

    const nickname = await pickUniqueNickname(playerId);
    const avatarId = reroll ? randomAvatarId() : (clientAvatar || randomAvatarId());
    const frameId = reroll ? randomFrameId() : (clientFrame || randomFrameId());

    await queryTurso(
      `INSERT INTO players (player_id, nickname, avatar_color, avatar_id, frame_id, total_xp, lifetime_wins, lifetime_matches, updated_at)
       VALUES (?, ?, ?, ?, ?, 0, 0, 0, ?)
       ON CONFLICT(player_id) DO UPDATE SET
         nickname = excluded.nickname,
         avatar_color = excluded.avatar_color,
         avatar_id = excluded.avatar_id,
         frame_id = excluded.frame_id,
         updated_at = excluded.updated_at`,
      [playerId, nickname, avatarColor, avatarId, frameId, nowIso]
    );

    if (!isLudo) await queryTurso(
      `INSERT OR IGNORE INTO season_ranks (season_id, player_id, rank_points, tier, wins, matches_played, updated_at)
       VALUES (?, ?, 100, 'Rookie C', 0, 0, ?)`,
      [season.season_id, playerId, nowIso]
    );

    return res.status(200).json({
      ok: true,
      created: existing.length === 0,
      rerolled: reroll,
      player: {
        player_id: playerId,
        nickname,
        avatar_color: avatarColor,
        avatar_id: avatarId,
        frame_id: frameId,
        updated_at: nowIso,
      },
    });
  } catch (err) {
    return res.status(500).json({ ok: false, error: err.message });
  }
}
