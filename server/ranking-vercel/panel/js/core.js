// Util inti: pindah halaman lama, pesan admin, header admin, escapeHtml
function showAdminMsg(text, isOk = true) {
  const el = document.getElementById("adminMsg");
  el.textContent = text;
  el.className = "msg " + (isOk ? "ok" : "err");
}

function adminHeaders() {
  const key = document.getElementById("adminKeyInput").value.trim();
  const h = { "Content-Type": "application/json" };
  if (key) h["X-Admin-Key"] = key;
  return h;
}

function escapeHtml(s) {
  return String(s ?? "").replace(/[&<>"']/g, (c) => ({
    "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;"
  }[c]));
}

// POST ke /api/admin, hasil berupa JSON (dipakai form shop).
async function adminPost(payload) {
  try {
    const res = await fetch("/api/admin", { method: "POST", headers: adminHeaders(), body: JSON.stringify(payload) });
    return await res.json();
  } catch (e) {
    return { ok: false, error: String(e && e.message || e) };
  }
}
