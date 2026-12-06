// Hub, pemilih game, dan navigasi halaman panel.
// panelScope: "hub" (layar awal) | "all" (Global) | id game dari GAMES.
let panelScope = "hub";
let panelPage = "lb";
let adminLoadedFor = null; // scope yang datanya sedang tampil di halaman admin

const scopeTitle = (s) => (s === "hub" ? "PUSAT ADMIN" : s === "all" ? "PUSAT ADMIN — GLOBAL" : (gameById(s)?.title || s).toUpperCase() + " — PUSAT ADMIN");
const scopeLabel = (s) => (s === "hub" ? "Hub" : gameById(s)?.title || s);

// true bila data milik game terpilih. target_games kosong = semua game.
function inScope(targetGames) {
  if (panelScope === "all" || panelScope === "hub") return true;
  const t = String(targetGames || "").split(",").map((x) => x.trim()).filter(Boolean);
  return t.length === 0 || t.includes(panelScope);
}
const _isGame = () => panelScope !== "hub" && panelScope !== "all";

// Nilai awal isian "Game" di form: game terpilih, atau fallback.
function defaultGame(fallback = "") { return _isGame() ? panelScope : fallback; }

// Parameter &game= untuk API publik (leaderboard, misi).
function panelGameParam() { return _isGame() ? "&game=" + encodeURIComponent(panelScope) : ""; }

function applyScopeToForms(force = false) {
  if (!_isGame() && !force) return;
  const g = defaultGame("");
  const set = (id, v) => { const el = document.getElementById(id); if (el) el.value = v; };
  set("mGames", g); set("eGames", g); set("sGames", g); set("dlcTargetGames", g);
  set("shGame", defaultGame(GAMES[0] ? GAMES[0].id : ""));
}

// Halaman boleh tampil bila grupnya cocok dengan scope: game → menu "game"; Global → menu "global".
function _pageAllowed(page) {
  const btn = document.querySelector('#sideNav button[data-page="' + page + '"]');
  if (!btn || panelScope === "hub") return false;
  const group = btn.closest(".nav-group")?.dataset.group;
  if (panelScope === "all") return group === "global";
  if (group !== "game") return false;
  const g = btn.getAttribute("data-games");
  return !g || g.split(",").includes(panelScope);
}

function _firstPage() { return panelScope === "all" ? "login" : "lb"; }

function _renderSwitch() {
  const box = document.getElementById("gameSwitch");
  const items = [{ id: "hub", title: "Hub", accent: "#ffffff" }, ...GAMES, GLOBAL_SCOPE];
  box.innerHTML = "";
  items.forEach((it) => {
    const b = document.createElement("button");
    b.type = "button"; b.dataset.game = it.id; b.textContent = it.title;
    if (it.id !== "hub") { const d = document.createElement("i"); d.className = "dot"; d.style.background = it.accent; b.prepend(d); }
    b.onclick = () => setScope(it.id);
    box.appendChild(b);
  });
}

function _render() {
  const g = gameById(panelScope);
  document.body.style.setProperty("--accent", g ? g.accent : "#ffd15c");
  document.body.setAttribute("data-game", panelScope);
  document.getElementById("panelTitle").textContent = scopeTitle(panelScope);
  const hub = panelScope === "hub";
  document.getElementById("hubView").hidden = !hub;
  document.getElementById("layoutRoot").hidden = hub;
  document.querySelectorAll("#gameSwitch button").forEach((b) => b.classList.toggle("active", b.dataset.game === panelScope));
  if (hub) { document.getElementById("seasonInfo").textContent = "Pilih game untuk dikelola"; return; }
  document.getElementById("navGameTitle").textContent = panelScope === "all" ? "Global" : g ? g.title : "Per game";
  document.querySelectorAll("#sideNav .nav-group").forEach((grp) => { grp.hidden = (panelScope === "all") !== (grp.dataset.group === "global") && grp.dataset.group !== undefined && grp.dataset.group !== ""; });
  document.querySelectorAll("#sideNav button[data-page]").forEach((b) => {
    b.hidden = !_pageAllowed(b.dataset.page);
    b.classList.toggle("active", b.dataset.page === panelPage);
  });
  const isLb = panelPage === "lb";
  document.getElementById("viewLb").style.display = isLb ? "block" : "none";
  if (!isLb) document.getElementById("eventBanner").style.display = "none";
  document.getElementById("viewAdmin").style.display = isLb ? "none" : "block";
  document.querySelectorAll("#viewAdmin .card[data-page]").forEach((c) => {
    const gm = c.getAttribute("data-games") || "*";
    const okGame = gm === "*" || panelScope === "all" || gm.split(",").includes(panelScope);
    c.hidden = !(c.getAttribute("data-page") === panelPage && okGame);
  });
}

function showPage(page) {
  if (!_pageAllowed(page)) page = _firstPage();
  panelPage = page;
  _render();
  if (page === "lb") loadData();
  else if (adminLoadedFor !== panelScope) { adminLoadedFor = panelScope; loadAdminData(); }
}

function setScope(scope) {
  if (scope !== "hub" && !gameById(scope)) scope = "hub";
  panelScope = scope;
  if (scope === "hub") { _render(); loadHubStats(); return; }
  panelPage = _firstPage();
  _render();
  applyScopeToForms(true);
  if (panelPage === "lb") loadData();
  else { adminLoadedFor = panelScope; loadAdminData(); }
}

// ---- Hub ----
function _hubCard(g, stats) {
  const el = document.createElement("button");
  el.type = "button"; el.className = "hub-card"; el.style.setProperty("--c", g.accent);
  const pills = (stats || []).map((s) => `<span class="pill-stat">${s}</span>`).join("");
  el.innerHTML = `<span class="hub-ico" style="color:${g.accent}">${g.icon}</span><span class="hub-name">${g.title}</span><span class="hub-tag">${g.tagline}</span><span class="hub-stats" data-stats="${g.id}">${pills}</span><span class="hub-go">Buka ${g.title}</span>`;
  el.onclick = () => setScope(g.id);
  return el;
}

function renderHub() {
  const grid = document.getElementById("hubGrid");
  grid.innerHTML = "";
  [...GAMES, GLOBAL_SCOPE].forEach((g) => grid.appendChild(_hubCard(g, g.id === "all" ? ["Login awal", "Iklan", "Pemain"] : [])));
  const add = document.createElement("div");
  add.className = "hub-card hub-add";
  add.innerHTML = '<span class="hub-name">Game baru</span><span class="hub-tag">Daftarkan di <code>panel/js/games.js</code> dan <code>api/_game.js</code>, kartunya muncul di sini.</span>';
  grid.appendChild(add);
}

async function loadHubStats() {
  try {
    const [a, d] = await Promise.all([
      fetch("/api/admin").then((r) => r.json()),
      fetch("/api/dlc?all=1").then((r) => r.json()).catch(() => ({})),
    ]);
    if (!a || !a.ok) return;
    const has = (tg, id) => { const t = String(tg || "").split(",").map((x) => x.trim()).filter(Boolean); return t.length === 0 || t.includes(id); };
    GAMES.forEach((g) => {
      const box = document.querySelector('[data-stats="' + g.id + '"]');
      if (!box) return;
      const n = (arr) => (arr || []).filter((x) => has(x.target_games, g.id)).length;
      const evOn = (a.events || []).filter((x) => x.is_active && has(x.target_games, g.id)).length;
      const stats = [`${n(a.missions)} misi`, `${evOn} event aktif`, `${n(a.shop_items)} item shop`, `${n(d.packages)} DLC`];
      box.innerHTML = stats.map((s) => `<span class="pill-stat">${s}</span>`).join("");
    });
  } catch (e) {}
}

function initScope() {
  buildGameSelects();
  _renderSwitch();
  renderHub();
  setScope("hub");
}
