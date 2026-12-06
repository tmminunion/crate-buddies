import { setCors } from "./_turso.js";
import {
  adminLoginConfigured, checkAdminCredentials, checkAdminKey,
  signAdminSession, verifyAdminSession, sessionCookieHeader,
} from "./_admin_session.js";

// Pembatas percobaan login (best-effort per instance): 6 gagal -> kunci 60 detik per IP.
const fails = new Map();
function clientIp(req) {
  return String(req.headers["x-forwarded-for"] || req.socket?.remoteAddress || "").split(",")[0].trim();
}
function locked(ip) {
  const f = fails.get(ip);
  return Boolean(f && f.n >= 6 && Date.now() < f.until);
}
function noteFail(ip) {
  const f = fails.get(ip) || { n: 0, until: 0 };
  f.n += 1;
  f.until = Date.now() + 60_000;
  fails.set(ip, f);
  if (fails.size > 500) fails.clear();
}
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const isSecure = (req) => !/^(localhost|127\.)/.test(String(req.headers.host || ""));

// Dipanggil dari api/admin.js saat ?auth=1 (tidak jadi fungsi Vercel sendiri agar batas jumlah fungsi aman).
export async function handleAdminLogin(req, res) {
  setCors(res);
  res.setHeader("Cache-Control", "no-store");
  if (req.method === "OPTIONS") return res.status(200).end();

  if (req.method === "GET") {
    const s = verifyAdminSession(req);
    return res.status(200).json({ ok: true, logged_in: Boolean(s), user: s?.user || "", configured: adminLoginConfigured() });
  }
  if (req.method !== "POST") return res.status(405).json({ ok: false, error: "Method not allowed" });

  const body = typeof req.body === "string" ? JSON.parse(req.body || "{}") : (req.body || {});

  if (body.action === "logout") {
    res.setHeader("Set-Cookie", sessionCookieHeader("", 0, isSecure(req)));
    return res.status(200).json({ ok: true, logged_in: false });
  }

  const ip = clientIp(req);
  if (locked(ip)) return res.status(429).json({ ok: false, error: "Terlalu banyak percobaan. Coba lagi 1 menit lagi." });

  let ok = false;
  if (body.admin_key) ok = checkAdminKey(body.admin_key);
  else if (adminLoginConfigured()) ok = checkAdminCredentials(body.username, body.password);
  else return res.status(503).json({ ok: false, error: "Login belum aktif: set ADMIN_PASSWORD (dan AUTH_SECRET) di Vercel, atau masuk dengan Admin Key." });

  if (!ok) {
    noteFail(ip);
    await sleep(700);
    return res.status(401).json({ ok: false, error: body.admin_key ? "Admin key salah." : "Username atau password salah." });
  }
  fails.delete(ip);
  try {
    const user = body.admin_key ? "admin" : String(body.username || "admin").trim().toLowerCase();
    const { token } = signAdminSession(user);
    res.setHeader("Set-Cookie", sessionCookieHeader(token, undefined, isSecure(req)));
    return res.status(200).json({ ok: true, logged_in: true, user });
  } catch (e) {
    return res.status(503).json({ ok: false, error: "Sesi tidak bisa dibuat: AUTH_SECRET belum diset." });
  }
}
