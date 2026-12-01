// Tangga Rank & Level The Cup Tip:
// Sub-rank C -> B -> A untuk Rookie s.d. Grand Master, lalu puncak tunggal: Legendary.
// Level (berbasis XP akun): naik bertahap dari akumulasi XP.

export const TIER_ORDER = [
  "Rookie C",
  "Rookie B",
  "Rookie A",
  "Veteran C",
  "Veteran B",
  "Veteran A",
  "Elite C",
  "Elite B",
  "Elite A",
  "Pro C",
  "Pro B",
  "Pro A",
  "Master C",
  "Master B",
  "Master A",
  "Grand Master C",
  "Grand Master B",
  "Grand Master A",
  "Legendary",
];

export function computeTier(rp) {
  const pts = Number(rp) || 0;
  if (pts >= 2200) return "Legendary";
  if (pts >= 2050) return "Grand Master A";
  if (pts >= 1900) return "Grand Master B";
  if (pts >= 1750) return "Grand Master C";
  if (pts >= 1600) return "Master A";
  if (pts >= 1450) return "Master B";
  if (pts >= 1300) return "Master C";
  if (pts >= 1150) return "Pro A";
  if (pts >= 1000) return "Pro B";
  if (pts >= 850) return "Pro C";
  if (pts >= 700) return "Elite A";
  if (pts >= 560) return "Elite B";
  if (pts >= 420) return "Elite C";
  if (pts >= 300) return "Veteran A";
  if (pts >= 200) return "Veteran B";
  if (pts >= 120) return "Veteran C";
  if (pts >= 60) return "Rookie A";
  if (pts >= 25) return "Rookie B";
  return "Rookie C";
}

export function computeLevelFromXp(xp) {
  const totalXp = Math.max(0, Number(xp) || 0);
  // 100 XP awal lalu +50 XP per level berikutnya
  let lv = 1;
  let req = 100;
  let rem = totalXp;
  while (rem >= req && lv < 999) {
    rem -= req;
    lv += 1;
    req += 50;
  }
  return {
    level: lv,
    xp_in_level: rem,
    xp_for_next: req,
  };
}
