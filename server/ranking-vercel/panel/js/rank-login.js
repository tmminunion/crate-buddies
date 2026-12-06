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
