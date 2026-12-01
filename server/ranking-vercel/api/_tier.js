// Tangga 7 Rank & Level standar untuk The Cup Tip:
// 1. Rookie (0 - 199 RP)
// 2. Veteran (200 - 449 RP)
// 3. Elite (450 - 749 RP)
// 4. Pro (750 - 1099 RP)
// 5. Master (1100 - 1499 RP)
// 6. Grand Master (1500 - 1999 RP)
// 7. Legendary (2000+ RP)
// Level (berbasis XP akun): naik bertahap dari akumulasi XP

export function computeTier(rp) {
  const pts = Number(rp) || 0;
  if (pts >= 2000) return "Legendary";
  if (pts >= 1500) return "Grand Master";
  if (pts >= 1100) return "Master";
  if (pts >= 750) return "Pro";
  if (pts >= 450) return "Elite";
  if (pts >= 200) return "Veteran";
  return "Rookie";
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
