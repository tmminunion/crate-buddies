// Daftar game di panel. Tambah game baru: isi satu objek di sini, lalu daftarkan id-nya
// di KNOWN_GAMES (api/_game.js). Hub, menu, dan pilihan "Game" di form mengikuti otomatis.

// Katalog semua pilihan yang dikenal panel. Tiap game memilih sebagian di config-nya.
const CATALOG = {
  metrics: {
    wins: "Menang (wins)", matches: "Main Laga (matches)", objectives: "Markas + Boss / Pion finish (objectives)",
    kills: "Kalahkan Unit / Makan pion (kills)", bases: "Hancurkan Markas (bases)", bosses: "Kalahkan Boss (bosses)", podium_top3: "Podium Top 3 (podium_top3)",
  },
  modes: {
    "": "Semua Mode (Umum)", ludo: "Ludo 3D (ludo)", tdm: "Team Deathmatch (tdm)", kill: "Kill Mode (kill)", koth: "King of the Hill (koth)",
    flags: "Flags Battle (flags)", bomb: "Bomb Mode (bomb)", cupball: "Cup Ball 5v5 (cupball)", racing: "Cup Racing (racing)", br: "Battle Royale (br)",
    tank: "Tank War (tank)", fortress: "Fortress Siege (fortress)", survival: "Survival Wave (survival)", zombie: "Zombie Survival (zombie)", bossraid: "Boss Raid (bossraid)",
  },
  slotGroups: {
    pinned: "Pinned (Tampil Tiap Hari)", play_mode: "Rotasi Mainkan Mode (play_mode)", win_mode: "Rotasi Menangkan Mode (win_mode)",
    mode_challenge: "Rotasi Tantangan Mode (mode_challenge)", core: "Core Harian (core)", combat: "Aksi/Objektif Umum (combat)",
  },
  dlcKinds: {
    map: "map (Arena JSON)", track: "track (Sirkuit Cup Racing)", stadium: "stadium (Stadion Cup Ball)", ludo: "ludo (Papan Ludo 3D)", dice: "dice (Dadu)",
    flag: "flag (Bendera)", bgm: "bgm (Musik Backsound MP3/OGG)", pawn: "pawn (Skin Pion 3D .GLB)", cosmetic: "cosmetic (Skin/Aset)", pck: "pck (Godot Pack)", config: "config (Event/Balancing)",
  },
};

const GAMES = [
  {
    id: "cuptip", title: "The Cup Tip", tagline: "Arena, balap, bola, dan ranking musim", accent: "#38e8ff",
    features: {
      pages: ["lb", "misi", "event", "season", "shop", "dlc"],
      metrics: ["wins", "matches", "objectives", "kills", "bases", "bosses", "podium_top3"],
      modes: ["", "tdm", "kill", "koth", "flags", "bomb", "cupball", "racing", "br", "tank", "fortress", "survival", "zombie", "bossraid"],
      slotGroups: ["pinned", "play_mode", "win_mode", "mode_challenge", "core", "combat"],
      dlcKinds: ["map", "track", "stadium", "bgm", "cosmetic", "pck", "config"],
      loginGate: true,
    },
    icon: '<svg viewBox="0 0 64 64" aria-hidden="true"><path d="M16 12h32l-3 28a10 10 0 0 1-10 8h-6a10 10 0 0 1-10-8z" fill="currentColor"/><path d="M16 12h32v7H16z" fill="#fff" opacity=".55"/><rect x="29" y="47" width="6" height="8" fill="currentColor"/><rect x="21" y="54" width="22" height="5" rx="2.5" fill="currentColor"/></svg>',
  },
  {
    id: "ludo3d", title: "3D Ludo", tagline: "Papan, pion, dadu, bendera, dan rank", accent: "#c9a8ff",
    features: {
      pages: ["lb", "misi", "event", "season", "shop", "dlc", "rank"],
      metrics: ["wins", "matches", "podium_top3", "kills", "objectives"],
      modes: ["", "ludo"],
      slotGroups: ["pinned", "play_mode", "win_mode", "mode_challenge", "core"],
      dlcKinds: ["ludo", "dice", "flag", "pawn", "bgm", "cosmetic", "pck", "config"],
      loginGate: true,
    },
    icon: '<svg viewBox="0 0 64 64" aria-hidden="true"><rect x="8" y="8" width="48" height="48" rx="12" fill="currentColor"/><g fill="#0b1226"><circle cx="21" cy="21" r="4.5"/><circle cx="43" cy="21" r="4.5"/><circle cx="32" cy="32" r="4.5"/><circle cx="21" cy="43" r="4.5"/><circle cx="43" cy="43" r="4.5"/></g></svg>',
  },
];
const GLOBAL_SCOPE = {
  id: "all", title: "Global", tagline: "Login awal, iklan sponsor, dan pemain", accent: "#ffd15c",
  features: { pages: ["login", "ads", "players"] },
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

// Isi pilihan form sesuai game terpilih. Hub/Global menampilkan semua pilihan katalog.
function _gameFeature(key) {
  const g = (typeof panelScope === "string") ? GAMES.find((x) => x.id === panelScope) : null;
  return g ? g.features[key] : Object.keys(CATALOG[key]);
}
function setSelectOptions(id, map, ids) {
  const el = document.getElementById(id);
  if (!el) return;
  const keep = el.value;
  el.innerHTML = "";
  ids.forEach((k) => { const o = document.createElement("option"); o.value = k; o.textContent = map[k] || k; el.appendChild(o); });
  if (ids.includes(keep)) el.value = keep;
}
// Isi nilai select; bila nilainya di luar pilihan game ini, tambahkan agar data lama tetap bisa diedit.
function setSelectValue(id, val) {
  const el = document.getElementById(id);
  if (!el) return;
  const v = String(val ?? "");
  if (![...el.options].some((o) => o.value === v)) {
    const cat = { mMetric: "metrics", mModeFilter: "modes", mSlotGroup: "slotGroups", dlcKind: "dlcKinds" }[id];
    const o = document.createElement("option"); o.value = v; o.textContent = ((cat && CATALOG[cat][v]) || v) + " (di luar game ini)"; el.appendChild(o);
  }
  el.value = v;
}
function buildScopeOptions() {
  setSelectOptions("mMetric", CATALOG.metrics, _gameFeature("metrics"));
  setSelectOptions("mModeFilter", CATALOG.modes, _gameFeature("modes"));
  setSelectOptions("mSlotGroup", CATALOG.slotGroups, _gameFeature("slotGroups"));
  setSelectOptions("dlcKind", CATALOG.dlcKinds, _gameFeature("dlcKinds"));
}
// Kartu "Login awal" dibuat dari game yang punya fitur loginGate.
function loginGateGames() { return GAMES.filter((x) => x.features && x.features.loginGate); }
