// Pemilih game (Semua / Cup Tip / 3D Ludo) dan navigasi halaman panel.
const GAME_LABEL = { all: "Semua game", cuptip: "The Cup Tip", ludo3d: "3D Ludo" };
const PANEL_TITLE = { all: "PUSAT ADMIN — SEMUA GAME", cuptip: "THE CUP TIP — PUSAT ADMIN", ludo3d: "3D LUDO — PUSAT ADMIN" };
let panelScope = "all";
let panelPage = "lb";
let adminLoadedFor = null; // game yang datanya sedang tampil di halaman admin

function _store(k, v) { try { if (v === undefined) return localStorage.getItem(k); localStorage.setItem(k, v); } catch (e) {} return null; }

// true bila data milik game terpilih. target_games kosong = semua game.
function inScope(targetGames) {
  if (panelScope === "all") return true;
  const t = String(targetGames || "").split(",").map((x) => x.trim()).filter(Boolean);
  return t.length === 0 || t.includes(panelScope);
}

// Nilai awal isian "Game" di form: game terpilih, atau fallback bila memilih Semua.
function defaultGame(fallback = "") { return panelScope === "all" ? fallback : panelScope; }

// Parameter ?game= untuk API publik (leaderboard, misi).
function panelGameParam() { return panelScope === "all" ? "" : "&game=" + encodeURIComponent(panelScope); }

function applyScopeToForms(force = false) {
  if (panelScope === "all" && !force) return;
  const g = defaultGame("");
  const set = (id, v) => { const el = document.getElementById(id); if (el) el.value = v; };
  set("mGames", g); set("eGames", g); set("sGames", g); set("dlcTargetGames", g);
  set("shGame", defaultGame("ludo3d"));
}

function _pageAllowed(page) {
  const btn = document.querySelector('#sideNav button[data-page="' + page + '"]');
  if (!btn) return false;
  const g = btn.getAttribute("data-games");
  return !g || panelScope === "all" || g.split(",").includes(panelScope);
}

function _render() {
  document.body.setAttribute("data-game", panelScope);
  document.getElementById("panelTitle").textContent = PANEL_TITLE[panelScope];
  document.getElementById("navGameTitle").textContent = panelScope === "all" ? "Semua game" : "Per game: " + GAME_LABEL[panelScope];
  document.querySelectorAll("#gameSwitch button").forEach((b) => b.classList.toggle("active", b.dataset.game === panelScope));
  document.querySelectorAll("#sideNav button[data-page]").forEach((b) => {
    b.hidden = !_pageAllowed(b.dataset.page);
    b.classList.toggle("active", b.dataset.page === panelPage);
  });
  const isLb = panelPage === "lb";
  document.getElementById("viewLb").style.display = isLb ? "block" : "none";
  if (!isLb) document.getElementById("eventBanner").style.display = "none";
  document.getElementById("viewAdmin").style.display = isLb ? "none" : "block";
  document.querySelectorAll("#viewAdmin .card[data-page]").forEach((c) => {
    const g = c.getAttribute("data-games") || "*";
    const okGame = g === "*" || panelScope === "all" || g.split(",").includes(panelScope);
    c.hidden = !(c.getAttribute("data-page") === panelPage && okGame);
  });
}

function showPage(page) {
  if (!_pageAllowed(page)) page = "lb";
  panelPage = page;
  _store("panel_page", page);
  _render();
  if (page === "lb") loadData();
  else if (adminLoadedFor !== panelScope) { adminLoadedFor = panelScope; loadAdminData(); }
}

function setScope(scope) {
  if (!GAME_LABEL[scope]) scope = "all";
  panelScope = scope;
  _store("panel_game", scope);
  if (!_pageAllowed(panelPage)) panelPage = "lb";
  _render();
  applyScopeToForms(true);
  if (panelPage === "lb") loadData();
  else { adminLoadedFor = panelScope; loadAdminData(); }
}

function initScope() {
  const s = _store("panel_game"), pg = _store("panel_page");
  panelScope = GAME_LABEL[s] ? s : "all";
  panelPage = pg || "lb";
  if (!_pageAllowed(panelPage)) panelPage = "lb";
  _render();
  applyScopeToForms();
  if (panelPage !== "lb") { adminLoadedFor = panelScope; loadAdminData(); }
}
