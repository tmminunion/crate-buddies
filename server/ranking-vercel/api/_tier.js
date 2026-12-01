// Tangga Rank & Level standar untuk The Cup Tip:
// Rank (berbasis RP musim): Rocky -> Master (C / B / A) -> Epic (C / B / A) -> Legendary (C / B / A)
// Level (berbasis XP akun): naik bertahap dari akumulasi XP

export function computeTier(rp) {
  const pts = Number(rp) || 0;
  if (pts >= 2200) return "Legendary A";
  if (pts >= 1950) return "Legendary B";
  if (pts >= 1700) return "Legendary C";
  if (pts >= 1450) return "Epic A";
  if (pts >= 1200) return "Epic B";
  if (pts >= 950) return "Epic C";
  if (pts >= 700) return "Master A";
  if (pts >= 500) return "Master B";
  if (pts >= 300) return "Master C";
  return "Rocky";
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
