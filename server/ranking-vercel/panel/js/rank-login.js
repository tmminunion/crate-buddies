// Rank 3D Ludo dan login gate
function renderLoginGateModes(modes) {
  const box = document.getElementById("lgList");
  if (!box) return;
  box.innerHTML = "";
  loginGateGames().forEach((g) => {
    const open = !(modes && modes[g.id] === "login");
    const row = document.createElement("div");
    row.style.cssText = "display:flex;align-items:center;gap:10px;flex-wrap:wrap;";
    row.innerHTML = `<strong>${g.title} (${g.id}):</strong>
      <span class="pill" style="background:${open ? "#104c2c" : "#1b3a6b"};color:${open ? "#72f7b0" : "#9ad3ff"};">${open ? "OPEN (Bypass Login)" : "LOGIN (Google & Tamu)"}</span>
      <button class="ok" type="button">Set OPEN (Bypass)</button>
      <button class="sec" type="button">Set LOGIN</button>`;
    const [bo, bl] = row.querySelectorAll("button");
    bo.onclick = () => setLoginGateMode(g.id, "open");
    bl.onclick = () => setLoginGateMode(g.id, "login");
    box.appendChild(row);
  });
}

function previewRankTiers() {
  const top = Number(document.getElementById("rankTop").value) || 2480;
  const names = ["Prajurit", "Ksatria", "Tumenggung", "Adipati", "Patih", "Raja"];
  const units = [0, 1, 3, 7, 15, 31];
  const mins = units.map((u) => Math.round((u * top) / 31));
  document.getElementById("rankPreview").innerHTML = names.map((n, i) =>
    `<span class="pill" style="margin-right:6px;">${n}: ${mins[i]}${i < 5 ? "&ndash;" + (mins[i + 1] - 1) : "+"}</span>`).join("");
}

const RANK_TIER_KEYS = ["Prajurit", "Ksatria", "Tumenggung", "Adipati", "Patih", "Raja"];
function updateRankLockBadge() {
  const cb = document.getElementById("rankEnforceLocks");
  const badge = document.getElementById("rankLockBadge");
  if (!cb || !badge) return;
  const locked = !!cb.checked;
  badge.textContent = locked ? "KUNCI RANK AKTIF" : "OPEN (Mode Bebas)";
  badge.style.background = locked ? "#6b3a10" : "#104c2c";
  badge.style.color = locked ? "#ffd27d" : "#72f7b0";
}

function renderRankRewards(cfg) {
  const body = document.getElementById("rankRewardsBody");
  const cb = document.getElementById("rankEnforceLocks");
  if (!body) return;
  if (cb) { cb.checked = !!(cfg && cfg.enforce_rank_locks); updateRankLockBadge(); }
  const tiers = (cfg && cfg.tiers) || {};
  body.innerHTML = RANK_TIER_KEYS.map((t) => {
    const r = tiers[t] || {};
    return `<tr>
      <td><strong>${t}</strong></td>
      <td><input data-rt="${t}" data-rc="avatar" value="${escapeHtml(r.avatar || "")}" style="width:110px;" /></td>
      <td><input data-rt="${t}" data-rc="pawn" value="${escapeHtml(r.pawn || "")}" style="width:140px;" /></td>
      <td><input data-rt="${t}" data-rc="flag" value="${escapeHtml(r.flag || "")}" style="width:155px;" /></td>
      <td><input data-rt="${t}" data-rc="dice" value="${escapeHtml(r.dice || "")}" style="width:145px;" /></td>
    </tr>`;
  }).join("");
}

async function saveRankRewards() {
  const cb = document.getElementById("rankEnforceLocks");
  const tiers = {};
  RANK_TIER_KEYS.forEach((t) => { tiers[t] = {}; });
  document.querySelectorAll("#rankRewardsBody input[data-rt]").forEach((inp) => {
    const t = inp.getAttribute("data-rt");
    const c = inp.getAttribute("data-rc");
    if (t && c && tiers[t]) tiers[t][c] = inp.value.trim();
  });
  const res = await fetch("/api/admin", {
    method: "POST",
    headers: adminHeaders(),
    body: JSON.stringify({ action: "set_rank_rewards", enforce_rank_locks: !!(cb && cb.checked), tiers }),
  });
  const data = await res.json();
  showAdminMsg(data.message || data.error || "Selesai", !!data.ok);
  if (data.ok && data.rank_rewards) renderRankRewards(data.rank_rewards);
}

async function saveRankConfig() {
  const top = Number(document.getElementById("rankTop").value);
  const res = await fetch("/api/admin", {
    method: "POST",
    headers: adminHeaders(),
    body: JSON.stringify({ action: "set_rank_config", top }),
  });
  const data = await res.json();
  showAdminMsg(data.message || data.error || "Selesai", !!data.ok);
  if (data.ok && data.rank_config) { document.getElementById("rankTop").value = data.rank_config.top; previewRankTiers(); }
}

async function setLoginGateMode(gameId, mode) {
  const res = await fetch("/api/admin", {
    method: "POST",
    headers: adminHeaders(),
    body: JSON.stringify({ action: "set_login_gate_mode", game_id: gameId, mode }),
  });
  const data = await res.json();
  showAdminMsg(data.message || data.error || "Selesai", !!data.ok);
  if (data.ok && data.login_gate_modes) renderLoginGateModes(data.login_gate_modes);
}
