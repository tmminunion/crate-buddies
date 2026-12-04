// Bandingkan kebijakan pemilihan AI untuk simulasi match antar AI Ludo.
// Jalankan: node tools/sim_ludo_ai_policies.mjs [matchPerHari=960]
// 960 match/hari = batas atas (1 instance aktif terus, tick 2 match per 3 menit). Dunia nyata lebih rendah.
const PER_DAY = Number(process.argv[2] || 960);
const SPREAD = [[4, 1900, 2150], [10, 1400, 1899], [22, 1000, 1399], [36, 700, 999], [56, 300, 699], [16, 150, 299]];
const INIT = SPREAD.flatMap(([n, lo, hi]) => Array.from({ length: n }, (_, i) => lo + Math.round(((hi - lo) * i) / n)));
const N = INIT.length;
const TIER = (r) => (r >= 1900 ? 0 : r >= 1400 ? 1 : r >= 1000 ? 2 : r >= 700 ? 3 : r >= 300 ? 4 : 5);
const TIER_NAME = ["Raja", "Berlian", "Emas", "Perak", "Perunggu", "Pemula"];
const CUR = [30, 12, -8, -18]; // tabel sekarang (jumlah +16)
const ZERO = [18, 6, -6, -18]; // jumlah nol
const mean = (a) => a.reduce((x, y) => x + y, 0) / a.length;
const sd = (a) => Math.sqrt(mean(a.map((x) => (x - mean(a)) ** 2)));
function spearman(a, b) {
  const rk = (v) => { const o = v.map((x, i) => [x, i]).sort((p, q) => p[0] - q[0]); const r = Array(v.length); o.forEach(([, i], k) => (r[i] = k)); return r; };
  const ra = rk(a), rb = rk(b), n = a.length;
  return 1 - (6 * ra.reduce((s, x, i) => s + (x - rb[i]) ** 2, 0)) / (n * (n * n - 1));
}

const ids = () => [...Array(N).keys()];
const shuffle = (a) => a.sort(() => Math.random() - 0.5);
const chunks = (a) => [a.slice(0, 4), a.slice(4, 8)];

// Tiap kebijakan: pick(state) -> 2 grup @4 id; table (delta per urutan); perfW (bobot LP pada performa); pull (tarikan ke LP awal per match)
const POLICIES = {
  "P0 sekarang (acak)": { pick: () => chunks(shuffle(ids())), table: CUR, perfW: 0.15, pull: 0 },
  "P1 poin-rendah-dulu murni": { pick: (s) => chunks(ids().sort((a, b) => s.rp[a] - s.rp[b])), table: CUR, perfW: 0.15, pull: 0 },
  "P2 rendah-dulu murni + nol-jumlah": { pick: (s) => chunks(ids().sort((a, b) => s.rp[a] - s.rp[b])), table: ZERO, perfW: 0.15, pull: 0 },
  "P3 rendah-dulu LUNAK + nol-jumlah": { pick: (s) => chunks(ids().sort((a, b) => s.rp[a] + Math.random() * 500 - (s.rp[b] + Math.random() * 500))), table: ZERO, perfW: 0.15, pull: 0 },
  "P4 paling-sedikit-main + nol-jumlah": { pick: (s) => chunks(ids().sort((a, b) => s.mp[a] - s.mp[b] || Math.random() - 0.5)), table: ZERO, perfW: 0.15, pull: 0 },
  "P6 HIBRIDA defisit + paling-sedikit-main + tarikan": { pick: (s) => { const m = mean(s.mp); return chunks(ids().sort((a, b) => ((s.rp[a] - INIT[a]) + 4 * (s.mp[a] - m)) - ((s.rp[b] - INIT[b]) + 4 * (s.mp[b] - m)) + (Math.random() - 0.5) * 120)); }, table: ZERO, perfW: 0.05, pull: 0.04 },
  "P5 defisit-dulu + nol-jumlah + tarikan": { pick: (s) => chunks(ids().sort((a, b) => (s.rp[a] - INIT[a]) - (s.rp[b] - INIT[b]) + (Math.random() - 0.5) * 120)), table: ZERO, perfW: 0.05, pull: 0.04 },
};

function run(P, checkpoints) {
  const s = { rp: [...INIT], mp: Array(N).fill(0) };
  const rows = [];
  let done = 0;
  for (const day of checkpoints) {
    while (done < day * PER_DAY) {
      for (const grp of P.pick(s)) {
        const g = grp.map((id) => ({ id, perf: s.rp[id] * P.perfW + Math.random() * 300 })).sort((a, b) => b.perf - a.perf);
        g.forEach((x, i) => {
          let d = P.table[i];
          if (d < 0 && s.rp[x.id] < 300) d = Math.ceil(d / 2);
          s.rp[x.id] = Math.max(0, s.rp[x.id] + d + (P.pull ? P.pull * (INIT[x.id] - s.rp[x.id]) : 0));
          s.mp[x.id]++;
        });
        done++;
      }
    }
    const t = Array(6).fill(0); s.rp.forEach((r) => t[TIER(r)]++);
    rows.push({ day, avg: Math.round(mean(s.rp)), min: Math.round(Math.min(...s.rp)), max: Math.round(Math.max(...s.rp)), sd: Math.round(sd(s.rp)),
      rho: spearman(INIT, s.rp).toFixed(2), mpMin: Math.min(...s.mp), mpMax: Math.max(...s.mp), tiers: t.join("/") });
  }
  return rows;
}

console.log(`Simulasi ${N} AI, ${PER_DAY} match/hari. Awal: rata-rata ${Math.round(mean(INIT))}, sd ${Math.round(sd(INIT))}, tier ${TIER_NAME.join("/")} = 4/10/22/36/56/16`);
console.log("rho = korelasi urutan dengan LP awal (1.00 = hierarki tier terjaga); match/AI = min-maks jumlah match tiap AI\n");
for (const [name, P] of Object.entries(POLICIES)) {
  console.log(name);
  for (const r of run(P, [1, 7, 30])) {
    console.log(`  hari ${String(r.day).padStart(2)}: rata2 ${String(r.avg).padStart(6)} | min ${String(r.min).padStart(5)} maks ${String(r.max).padStart(6)} | sd ${String(r.sd).padStart(5)} | rho ${r.rho} | match/AI ${r.mpMin}-${r.mpMax} | tier ${r.tiers}`);
  }
}
