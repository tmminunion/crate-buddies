import crypto from "node:crypto";

// Sesi login panel admin: cookie HttpOnly bertanda tangan HMAC (kunci turunan AUTH_SECRET,
// terpisah dari token sesi pemain). Kredensial dari env ADMIN_USERNAME (default "admin") dan ADMIN_PASSWORD.
export const ADMIN_COOKIE = "ct_admin";
const TTL_SEC = 60 * 60 * 24 * 30; // 30 hari

function signingKey() {
  const s = String(process.env.AUTH_SECRET || "").trim();
  return s ? `${s}:admin-panel` : "";
}

export function adminLoginConfigured() {
  return Boolean(signingKey()) && Boolean(String(process.env.ADMIN_PASSWORD || ""));
}

function sha(s) {
  return crypto.createHash("sha256").update(String(s)).digest();
}

function safeEqual(a, b) {
  return crypto.timingSafeEqual(sha(a), sha(b));
}

export function checkAdminCredentials(username, password) {
  const expUser = String(process.env.ADMIN_USERNAME || "admin").trim().toLowerCase();
  const expPass = String(process.env.ADMIN_PASSWORD || "");
  if (!expPass) return false;
  const okUser = safeEqual(String(username || "").trim().toLowerCase(), expUser);
  const okPass = safeEqual(String(password || ""), expPass);
  return okUser && okPass;
}

export function checkAdminKey(key) {
  const k = String(process.env.RANKING_ADMIN_KEY || "").trim();
  if (!k || !key) return false;
  return safeEqual(String(key).trim(), k);
}

export function signAdminSession(user) {
  const key = signingKey();
  if (!key) throw new Error("AUTH_SECRET belum dikonfigurasi");
  const exp = Math.floor(Date.now() / 1000) + TTL_SEC;
  const p = Buffer.from(JSON.stringify({ adm: String(user || "admin"), exp })).toString("base64url");
  const sig = crypto.createHmac("sha256", key).update(p).digest("base64url");
  return { token: `${p}.${sig}`, exp };
}

function readCookie(req, name) {
  const raw = String(req.headers?.cookie || "");
  for (const part of raw.split(";")) {
    const i = part.indexOf("=");
    if (i > 0 && part.slice(0, i).trim() === name) return decodeURIComponent(part.slice(i + 1).trim());
  }
  return "";
}

// Mengembalikan { user } bila cookie sesi valid, selain itu null.
export function verifyAdminSession(req) {
  const key = signingKey();
  const token = readCookie(req, ADMIN_COOKIE);
  if (!key || !token) return null;
  const parts = token.split(".");
  if (parts.length !== 2) return null;
  const expected = crypto.createHmac("sha256", key).update(parts[0]).digest("base64url");
  try {
    if (!crypto.timingSafeEqual(Buffer.from(parts[1]), Buffer.from(expected))) return null;
    const payload = JSON.parse(Buffer.from(parts[0], "base64url").toString("utf8"));
    if (!payload || !payload.adm || Number(payload.exp) < Math.floor(Date.now() / 1000)) return null;
    return { user: String(payload.adm) };
  } catch {
    return null;
  }
}

export function sessionCookieHeader(token, maxAgeSec = TTL_SEC, secure = true) {
  return `${ADMIN_COOKIE}=${encodeURIComponent(token)}; Path=/; HttpOnly; SameSite=Strict; Max-Age=${maxAgeSec}${secure ? "; Secure" : ""}`;
}
