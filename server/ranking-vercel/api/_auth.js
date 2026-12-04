import crypto from "node:crypto";

// Token sesi sederhana (HMAC-SHA256) — format: base64url(payload).base64url(signature)
// payload = { pid: player_id, sub: google_sub, exp: unix_detik }
const TOKEN_TTL_SEC = 60 * 60 * 24 * 60; // 60 hari

function b64url(buf) {
  return Buffer.from(buf).toString("base64url");
}

// Public OAuth Web Client ID khusus proyek Google Cloud d-ludo-516710 (bukan rahasia; tetap bisa dioverride via env GOOGLE_WEB_CLIENT_ID_LUDO3D)
const DEFAULT_LUDO3D_WEB_CLIENT_ID = "1093497964575-3nqfb02hsgr5nta390ialgndo5vr02gg.apps.googleusercontent.com";

export function getWebClientId(gameId = "") {
  const g = String(gameId || "").trim().toLowerCase();
  if (g === "ludo3d") {
    return String(process.env.GOOGLE_WEB_CLIENT_ID_LUDO3D || DEFAULT_LUDO3D_WEB_CLIENT_ID).trim();
  }
  return String(process.env.GOOGLE_WEB_CLIENT_ID || "").trim();
}

export function authConfigured(gameId = "") {
  return Boolean(process.env.AUTH_SECRET) && Boolean(getWebClientId(gameId));
}

export function signSessionToken(playerId, googleSub) {
  const secret = process.env.AUTH_SECRET;
  if (!secret) throw new Error("AUTH_SECRET belum dikonfigurasi");
  const payload = { pid: playerId, sub: googleSub, exp: Math.floor(Date.now() / 1000) + TOKEN_TTL_SEC };
  const p = b64url(JSON.stringify(payload));
  const sig = crypto.createHmac("sha256", secret).update(p).digest("base64url");
  return { token: `${p}.${sig}`, expires: payload.exp };
}

export function verifySessionToken(token) {
  const secret = process.env.AUTH_SECRET;
  if (!secret || typeof token !== "string") return null;
  const parts = token.split(".");
  if (parts.length !== 2) return null;
  const expected = crypto.createHmac("sha256", secret).update(parts[0]).digest("base64url");
  const a = Buffer.from(parts[1]);
  const b = Buffer.from(expected);
  if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) return null;
  try {
    const payload = JSON.parse(Buffer.from(parts[0], "base64url").toString("utf8"));
    if (!payload?.pid || !payload?.exp || payload.exp < Math.floor(Date.now() / 1000)) return null;
    return payload;
  } catch {
    return null;
  }
}

// Ambil token dari header "Authorization: Bearer <token>"
export function readBearer(req) {
  const h = req.headers?.authorization || "";
  const m = /^Bearer\s+(.+)$/i.exec(h);
  return m ? m[1].trim() : "";
}

// Dipakai endpoint lain (shop, misi, dll) bila ingin mewajibkan akun:
//   { ok, player_id, authed }  — authed=false berarti tamu (tanpa token valid)
// Bila ada token valid, player_id SELALU diambil dari token (bukan dari body/query) agar tidak bisa menyamar.
export function resolvePlayer(req, claimedPlayerId) {
  const payload = verifySessionToken(readBearer(req));
  if (payload) return { authed: true, player_id: String(payload.pid) };
  return { authed: false, player_id: String(claimedPlayerId || "").trim().slice(0, 64) };
}

// Verifikasi ID token Google lewat endpoint resmi tokeninfo; memastikan audience = Web Client ID kita.
export async function verifyGoogleIdToken(idToken, gameId = "") {
  const clientId = getWebClientId(gameId);
  if (!clientId) throw new Error("GOOGLE_WEB_CLIENT_ID belum dikonfigurasi");
  const res = await fetch(`https://oauth2.googleapis.com/tokeninfo?id_token=${encodeURIComponent(idToken)}`);
  if (!res.ok) return null;
  const info = await res.json();
  const issOk = info.iss === "https://accounts.google.com" || info.iss === "accounts.google.com";
  const allowedAuds = [clientId, String(process.env.GOOGLE_WEB_CLIENT_ID || "").trim(), String(process.env.GOOGLE_WEB_CLIENT_ID_LUDO3D || DEFAULT_LUDO3D_WEB_CLIENT_ID).trim()].filter(Boolean);
  const audOk = allowedAuds.includes(String(info.aud || ""));
  const notExpired = Number(info.exp) > Math.floor(Date.now() / 1000);
  const emailOk = String(info.email_verified) === "true";
  if (!issOk || !audOk || !notExpired || !emailOk || !info.sub) return null;
  return {
    sub: String(info.sub),
    email: String(info.email || ""),
    name: String(info.name || "").slice(0, 40),
  };
}

export function maskEmail(email) {
  const [u, d] = String(email).split("@");
  if (!d) return "";
  return `${u.slice(0, 2)}${"*".repeat(Math.max(1, u.length - 2))}@${d}`;
}
