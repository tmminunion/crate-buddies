import { ensureActiveSeason, setCors } from "./_turso.js";

export default async function handler(req, res) {
  setCors(res);
  if (req.method === "OPTIONS") return res.status(200).end();
  try {
    const season = await ensureActiveSeason("cuptip");
    return res.status(200).json({
      ok: true,
      service: "thecuptip-ranking-turso",
      activeSeason: season,
      timestamp: new Date().toISOString(),
    });
  } catch (err) {
    return res.status(500).json({ ok: false, error: err.message });
  }
}
