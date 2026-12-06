// Rank 3D Ludo dan login gate
function renderLoginGateModes(modes) {
  const mLudo = (modes && modes.ludo3d === "login") ? "login" : "open";
  const mCup = (modes && modes.cuptip === "login") ? "login" : "open";
  const elLudo = document.getElementById("lgStatusLudo");
  const elCup = document.getElementById("lgStatusCuptip");
  if (elLudo) {
    elLudo.textContent = mLudo === "open" ? "OPEN (Bypass Login)" : "LOGIN (Google & Tamu)";
    elLudo.style.background = mLudo === "open" ? "#104c2c" : "#1b3a6b";
    elLudo.style.color = mLudo === "open" ? "#72f7b0" : "#9ad3ff";
  }
  if (elCup) {
    elCup.textContent = mCup === "open" ? "OPEN (Bypass Login)" : "LOGIN (Google & Tamu)";
    elCup.style.background = mCup === "open" ? "#104c2c" : "#1b3a6b";
    elCup.style.color = mCup === "open" ? "#72f7b0" : "#9ad3ff";
  }
}

function previewRankTiers() {
  const top = Number(document.getElementById("rankTop").value) || 1550;
  const names = ["Prajurit", "Ksatria", "Tumenggung", "Adipati", "Patih", "Raja"];
  const units = [0, 1, 3, 7, 15, 31];
  const mins = units.map((u) => Math.round((u * top) / 31));
  document.getElementById("rankPreview").innerHTML = names.map((n, i) =>
    `<span class="pill" style="margin-right:6px;">${n}: ${mins[i]}${i < 5 ? "&ndash;" + (mins[i + 1] - 1) : "+"}</span>`).join("");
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
