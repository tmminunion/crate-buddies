// Login panel admin (cookie sesi). Admin Key lama tetap bisa dipakai untuk masuk.
let panelStarted = false;
const _origFetch = window.fetch.bind(window);

// Respons 401 dari API admin → kembali ke layar login.
window.fetch = async function (input, init) {
  const res = await _origFetch(input, init);
  try {
    const url = typeof input === "string" ? input : (input && input.url) || "";
    if (res.status === 401 && /\/api\/(admin|dlc|ads|ads-upload)/.test(url) && !/[?&]auth=1/.test(url)) {
      showGate("Sesi berakhir. Masuk lagi untuk melanjutkan.");
    }
  } catch (e) {}
  return res;
};

function showGate(info, err) {
  document.getElementById("panelRoot").hidden = true;
  document.getElementById("loginGate").hidden = false;
  document.getElementById("gateInfo").textContent = info || "";
  const e = document.getElementById("gateErr");
  e.className = err ? "msg err" : "msg";
  e.textContent = err || "";
}

function showPanel(user) {
  document.getElementById("loginGate").hidden = true;
  document.getElementById("panelRoot").hidden = false;
  const w = document.getElementById("whoami");
  if (w) w.textContent = user ? "Masuk sebagai " + user : "";
  const lb = document.getElementById("logoutBtn");
  if (lb) lb.textContent = user ? "Keluar (" + user + ")" : "Keluar";
  if (!panelStarted) { panelStarted = true; startPanel(); }
}

async function authCheck() {
  try {
    const r = await _origFetch("/api/admin?auth=1", { cache: "no-store" });
    const d = await r.json();
    document.getElementById("credBox").hidden = !d.configured;
    if (d.logged_in) { showPanel(d.user); return; }
    document.getElementById("keyBox").open = !d.configured;
    showGate(d.configured ? "Masukkan username dan password admin." : "Login username belum aktif (ADMIN_PASSWORD belum diset). Masuk dengan Admin Key.");
  } catch (e) {
    showGate("Tidak bisa menghubungi server.", String(e && e.message || e));
  }
}

async function doLogin(ev) {
  if (ev) ev.preventDefault();
  const btn = document.getElementById("loginBtn");
  const key = document.getElementById("loginKey").value.trim();
  const body = key ? { admin_key: key } : { username: document.getElementById("loginUser").value, password: document.getElementById("loginPass").value };
  btn.disabled = true;
  try {
    const r = await _origFetch("/api/admin?auth=1", { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(body) });
    const d = await r.json();
    if (d.ok) {
      document.getElementById("loginPass").value = "";
      document.getElementById("loginKey").value = "";
      showPanel(d.user);
    } else {
      showGate(document.getElementById("gateInfo").textContent, d.error || "Gagal masuk");
    }
  } catch (e) {
    showGate(document.getElementById("gateInfo").textContent, String(e && e.message || e));
  } finally {
    btn.disabled = false;
  }
  return false;
}

async function doLogout() {
  try { await _origFetch("/api/admin?auth=1", { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ action: "logout" }) }); } catch (e) {}
  panelStarted = false;
  authCheck();
}
