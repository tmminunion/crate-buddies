// Simulasi stabilitas RP AI Ludo (rumus produksi: ludoDelta, sama dengan pemain). Pakai: node tools/sim_ludo_ai.mjs [hari]
import { LUDO_AI, aiDeltaFor, simStats } from "../api/_ludo_ai.js";
import { ludoTier } from "../api/_ludo_rank.js";

const days = Number(process.argv[2] || 30);
const rp = new Map(LUDO_AI.map((a) => [a.player_id, a.initial_rp]));
const init = new Map(rp);
const ids = [...rp.keys()];
const perDay = 960; // batas atas: 1 tick/3 menit x 2 match x 4 pemain... kasar
for (let d = 1; d <= days; d++) {
  for (let m = 0; m < perDay / 4; m++) {
    const g = [...ids].sort(() => Math.random() - 0.5).slice(0, 4)
      .map((id) => ({ id, perf: init.get(id) * 0.15 + Math.random() * 300 })).sort((a, b) => b.perf - a.perf);
    const st = simStats(4);
    g.forEach((x, i) => rp.set(x.id, rp.get(x.id) + aiDeltaFor(x.id, rp.get(x.id), 4, i, st[i].captures, st[i].deaths)));
  }
  if (d === 1 || d === 7 || d === days) {
    const v = [...rp.values()], cnt = {};
    v.forEach((r) => { const t = ludoTier(r); cnt[t] = (cnt[t] || 0) + 1; });
    console.log(`hari ${d}: rata-rata ${(v.reduce((a, b) => a + b, 0) / v.length).toFixed(1)} maks ${Math.max(...v)}`, JSON.stringify(cnt));
  }
}
