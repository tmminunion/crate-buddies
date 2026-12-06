// Daftar game di panel. Tambah game baru: isi satu objek di sini, lalu daftarkan id-nya
// di KNOWN_GAMES (api/_game.js). Hub, menu, dan pilihan "Game" di form mengikuti otomatis.
const GAMES = [
  {
    id: "cuptip", title: "The Cup Tip", tagline: "Arena, balap, bola, dan ranking musim", accent: "#38e8ff",
    icon: '<svg viewBox="0 0 64 64" aria-hidden="true"><path d="M16 12h32l-3 28a10 10 0 0 1-10 8h-6a10 10 0 0 1-10-8z" fill="currentColor"/><path d="M16 12h32v7H16z" fill="#fff" opacity=".55"/><rect x="29" y="47" width="6" height="8" fill="currentColor"/><rect x="21" y="54" width="22" height="5" rx="2.5" fill="currentColor"/></svg>',
  },
  {
    id: "ludo3d", title: "3D Ludo", tagline: "Papan, pion, dadu, bendera, dan rank", accent: "#c9a8ff",
    icon: '<svg viewBox="0 0 64 64" aria-hidden="true"><rect x="8" y="8" width="48" height="48" rx="12" fill="currentColor"/><g fill="#0b1226"><circle cx="21" cy="21" r="4.5"/><circle cx="43" cy="21" r="4.5"/><circle cx="32" cy="32" r="4.5"/><circle cx="21" cy="43" r="4.5"/><circle cx="43" cy="43" r="4.5"/></g></svg>',
  },
];
const GLOBAL_SCOPE = {
  id: "all", title: "Global", tagline: "Login awal, iklan sponsor, dan pemain", accent: "#ffd15c",
  icon: '<svg viewBox="0 0 64 64" aria-hidden="true"><circle cx="32" cy="32" r="22" fill="none" stroke="currentColor" stroke-width="5"/><ellipse cx="32" cy="32" rx="9" ry="22" fill="none" stroke="currentColor" stroke-width="4"/><path d="M10 32h44M14 20h36M14 44h36" stroke="currentColor" stroke-width="3.5" fill="none"/></svg>',
};
const gameById = (id) => (id === "all" ? GLOBAL_SCOPE : GAMES.find((g) => g.id === id) || null);

// Isi pilihan "Game" di semua form dari daftar GAMES.
function buildGameSelects() {
  const ids = GAMES.map((g) => g.id);
  const opts = [["", "Semua game"]];
  GAMES.forEach((g) => opts.push([g.id, g.title + " saja"]));
  if (GAMES.length > 1) opts.push([ids.join(","), GAMES.map((g) => g.title).join(" + ")]);
  ["mGames", "eGames", "sGames", "shGame"].forEach((id) => {
    const el = document.getElementById(id);
    if (!el) return;
    el.innerHTML = "";
    opts.forEach(([v, t]) => { const o = document.createElement("option"); o.value = v; o.textContent = t; el.appendChild(o); });
  });
}
