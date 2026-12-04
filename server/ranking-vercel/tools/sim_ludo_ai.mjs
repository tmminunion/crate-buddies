// Simulasi 30 hari stabilitas LP AI Ludo menggunakan rumus produksi di api/_ludo_ai.js
import { LUDO_AI, aiDeltaFor } from "../api/_ludo_ai.js";

const tier = (r) =>
  r >= 1900 ? "Raja" : r >= 1400 ? "Berlian" : r >= 1000 ? "Emas" : r >= 700 ? "Perak" : r >= 300 ? "Perunggu" : "Pemula";

const rp = new Map(LUDO_AI.map((a) => [a.player_id, a.initial_rp]));
const init = new Map(LUDO_AI.map((a) => [a.player_id, a.initial_rp]));
const ids = LUDO_AI.map((a) => a.player_id);
const N = ids.length;

function match(groupIds) {
  const g = groupIds
    .map((id) => ({ id, rp: rp.get(id), perf: init.get(id) * 0.12 + Math.random() * 300 }))
    .sort((a, b) => b.perf - a.perf);
  g.forEach((x, i) => {
    rp.set(x.id, x.rp + aiDeltaFor(x.id, x.rp, g.length, i));
  });
}

function tick(matches = 2) {
  const pool = [...ids].sort(() => Math.random() - 0.5);
  for (let m = 0; m < matches; m++) match(pool.slice(m * 4, m * 4 + 4));
}

function report(label) {
  const vals = [...rp.values()];
  const t = { Raja: 0, Berlian: 0, Emas: 0, Perak: 0, Perunggu: 0, Pemula: 0 };
  vals.forEach((r) => t[tier(r)]++);
  vals.sort((a, b) => b - a);
  const avg = Math.round(vals.reduce((x, y) => x + y, 0) / N);
  console.log(
    label.padEnd(10),
    "rata-rata",
    String(avg).padStart(5),
    "| min",
    String(vals[N - 1]).padStart(5),
    "maks",
    String(vals[0]).padStart(5),
    "|",
    Object.entries(t).map(([k, v]) => `${k}:${v}`).join(" ")
  );
}

const tickPerDay = 480; // 1 tick / 3 menit * 2 match = 960 match/hari
report("hari 0");
for (const day of [1, 3, 7, 14, 30]) {
  const prev = day === 1 ? 0 : [1, 3, 7, 14, 30][[1, 3, 7, 14, 30].indexOf(day) - 1];
  for (let d = prev; d < day; d++) for (let k = 0; k < tickPerDay; k++) tick(2);
  report("hari " + day);
}
