import { isAdminAuthorized, setCors } from "./_turso.js";

const GDRIVE_BASE = (process.env.GDRIVE_PROXY_URL || "https://nudb.bungtemin.net/api/gdrive").replace(/\/+$/, "");

function getGdriveKey() {
  return String(process.env.GDRIVE_API_KEY || process.env.GDRIVE_PROXY_KEY || process.env.UBDRIVE_KEY || "").trim();
}

export default async function handler(req, res) {
  setCors(res);
  if (req.method === "OPTIONS") return res.status(200).end();

  const body = req.method === "GET"
    ? {}
    : (typeof req.body === "string" ? JSON.parse(req.body || "{}") : (req.body || {}));

  if (!isAdminAuthorized(req, body)) {
    return res.status(401).json({ ok: false, error: "Akses admin ditolak: kirim X-Admin-Key yang valid." });
  }

  const gkey = getGdriveKey();
  if (!gkey) {
    return res.status(503).json({
      ok: false,
      error: "Env GDRIVE_API_KEY belum diset di Vercel Project Settings (thecuptip-ranking). Sementara bisa paste langsung URL https://nudb.bungtemin.net/gdrive/file/<ID>.",
    });
  }

  try {
    // GET /api/ads-upload -> daftar gambar yang ada di Google Drive NUDB
    if (req.method === "GET") {
      const limit = Math.max(1, Math.min(50, parseInt(req.query?.limit || "25", 10) || 25));
      const r = await fetch(`${GDRIVE_BASE}/list?category=story&type=image&limit=${limit}`, {
        headers: { "x-gdrive-key": gkey },
      });
      const data = await r.json().catch(() => ({}));
      if (!r.ok || !data.success) {
        return res.status(r.status || 502).json({ ok: false, error: data.error || "Gagal membaca daftar gambar Google Drive" });
      }
      return res.status(200).json({ ok: true, items: data.items || [] });
    }

    // POST /api/ads-upload -> upload gambar base64 ke Google Drive NUDB
    if (req.method === "POST") {
      const filename = String(body.filename || `sponsor_${Date.now()}.jpg`).replace(/[^a-zA-Z0-9._-]/g, "_");
      const mime = String(body.mime_type || "image/jpeg");
      const b64Raw = String(body.base64 || "").replace(/^data:[^;]+;base64,/, "");
      if (!b64Raw) {
        return res.status(400).json({ ok: false, error: "Data gambar (base64) kosong." });
      }
      const buf = Buffer.from(b64Raw, "base64");
      if (buf.length > 4 * 1024 * 1024) {
        return res.status(413).json({ ok: false, error: "Ukuran gambar maks 4 MB (kompres ke JPG/PNG dulu)." });
      }

      const form = new FormData();
      form.append("file", new Blob([buf], { type: mime }), filename);
      form.append("category", String(body.category || "story"));
      form.append("name", filename);
      form.append("description", String(body.description || "Sponsor Banner The Cup Tip"));

      const r = await fetch(`${GDRIVE_BASE}/upload`, {
        method: "POST",
        headers: { "x-gdrive-key": gkey },
        body: form,
      });
      const data = await r.json().catch(() => ({}));
      if (!r.ok || !data.success) {
        return res.status(r.status || 502).json({ ok: false, error: data.error || "Upload Google Drive gagal" });
      }
      const fileObj = data.file || data;
      const fid = fileObj.id || data.id || "";
      const proxyUrl = fileObj.proxyUrl || data.proxyUrl || (fid ? `https://nudb.bungtemin.net/gdrive/file/${fid}` : "");
      return res.status(200).json({ ok: true, id: fid, name: fileObj.name || filename, proxyUrl });
    }

    return res.status(405).json({ ok: false, error: "Method not allowed" });
  } catch (err) {
    return res.status(500).json({ ok: false, error: String(err?.message || err) });
  }
}
