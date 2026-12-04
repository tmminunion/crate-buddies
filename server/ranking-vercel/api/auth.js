import crypto from "node:crypto";
import { queryTurso, setCors } from "./_turso.js";
import {
  authConfigured,
  getWebClientId,
  maskEmail,
  readBearer,
  signSessionToken,
  verifyGoogleIdToken,
  verifySessionToken,
} from "./_auth.js";

// POST /api/auth
//   { action: "google",  id_token, guest_player_id? } -> { ok, player_id, token, expires, name, email_masked, restored }
//   { action: "session" } + header Authorization: Bearer <token>   -> { ok, player_id, name, email_masked }
// Akun Google dikaitkan ke SATU player_id. Pemain tamu yang login pertama kali mempertahankan player_id-nya
// (progres, VP, inventori ikut). Login di HP baru memulihkan player_id yang sudah tertaut.
// Aktif hanya bila env AUTH_SECRET dan GOOGLE_WEB_CLIENT_ID terpasang; selain itu 503 (tidak memengaruhi API lain).

const ACCOUNT_SCHEMA = `CREATE TABLE IF NOT EXISTS accounts (
  google_sub TEXT PRIMARY KEY,
  player_id TEXT NOT NULL UNIQUE,
  email TEXT NOT NULL DEFAULT '',
  name TEXT NOT NULL DEFAULT '',
  created_at TEXT NOT NULL,
  last_login_at TEXT NOT NULL
)`;

let schemaOk = false;
async function ensureAccountSchema() {
  if (schemaOk) return;
  await queryTurso(ACCOUNT_SCHEMA);
  schemaOk = true;
}

function validGuestId(id) {
  return /^cup-[0-9]{6,12}-[0-9]{1,7}$/.test(String(id || ""));
}

function newPlayerId() {
  return `cup-${Math.floor(Date.now() / 1000)}-${crypto.randomInt(0, 1000000)}`;
}

export default async function handler(req, res) {
  setCors(res);
  if (req.method === "OPTIONS") return res.status(200).end();
  const queryGame = String(req.query?.game || req.headers?.["x-game-id"] || "").trim().toLowerCase();
  if (!authConfigured(queryGame)) {
    return res.status(503).json({ ok: false, error: "auth_not_configured" });
  }
  // GET: konfigurasi publik untuk klien (Web Client ID per game, bukan rahasia)
  if (req.method === "GET") {
    return res.status(200).json({ ok: true, game_id: queryGame || "cuptip", web_client_id: getWebClientId(queryGame) });
  }
  if (req.method !== "POST") return res.status(405).json({ ok: false, error: "Method not allowed" });

  try {
    const body = typeof req.body === "string" ? JSON.parse(req.body || "{}") : req.body || {};
    const action = String(body.action || "").trim().toLowerCase();
    await ensureAccountSchema();

    if (action === "session") {
      const payload = verifySessionToken(readBearer(req));
      if (!payload) return res.status(401).json({ ok: false, error: "invalid_token" });
      const rows = await queryTurso(
        "SELECT player_id, email, name FROM accounts WHERE google_sub = ? LIMIT 1",
        [String(payload.sub)]
      );
      if (rows.length === 0 || rows[0].player_id !== payload.pid) {
        return res.status(401).json({ ok: false, error: "account_not_found" });
      }
      return res.status(200).json({
        ok: true,
        player_id: rows[0].player_id,
        name: rows[0].name,
        email_masked: maskEmail(rows[0].email),
      });
    }

    if (action === "google") {
      const idToken = String(body.id_token || "");
      if (idToken.length < 20 || idToken.length > 4096) {
        return res.status(400).json({ ok: false, error: "id_token_missing" });
      }
      const postGame = String(body.game_id || queryGame || "").trim().toLowerCase();
      const g = await verifyGoogleIdToken(idToken, postGame);
      if (!g) return res.status(401).json({ ok: false, error: "invalid_google_token" });

      const nowIso = new Date().toISOString();
      const existing = await queryTurso(
        "SELECT player_id FROM accounts WHERE google_sub = ? LIMIT 1",
        [g.sub]
      );

      let playerId;
      let restored = false;
      if (existing.length > 0) {
        playerId = existing[0].player_id; // login di HP baru: pulihkan data lama
        restored = true;
        await queryTurso(
          "UPDATE accounts SET email = ?, name = ?, last_login_at = ? WHERE google_sub = ?",
          [g.email, g.name, nowIso, g.sub]
        );
      } else {
        // Akun baru: pakai ID tamu bila belum tertaut ke akun lain, jika tidak buat ID baru
        let candidate = validGuestId(body.guest_player_id) ? String(body.guest_player_id) : "";
        if (candidate) {
          const taken = await queryTurso("SELECT 1 AS x FROM accounts WHERE player_id = ? LIMIT 1", [candidate]);
          if (taken.length > 0) candidate = "";
        }
        playerId = candidate || newPlayerId();
        await queryTurso(
          "INSERT INTO accounts (google_sub, player_id, email, name, created_at, last_login_at) VALUES (?, ?, ?, ?, ?, ?)",
          [g.sub, playerId, g.email, g.name, nowIso, nowIso]
        );
      }

      const { token, expires } = signSessionToken(playerId, g.sub);
      return res.status(200).json({
        ok: true,
        player_id: playerId,
        token,
        expires,
        name: g.name,
        email_masked: maskEmail(g.email),
        restored,
      });
    }

    return res.status(400).json({ ok: false, error: "unknown_action" });
  } catch (err) {
    return res.status(500).json({ ok: false, error: String(err?.message || err) });
  }
}
