// Season & Battle Pass
function renderSeasonChips(list) {
  const box = document.getElementById("adminSeasonsList");
  if (!box) return;
  box.innerHTML = list.map((x) => `<button class="sec" onclick="fillSeasonForm(${JSON.stringify(String(x.season_id))}, ${JSON.stringify(String(x.title || ""))}, ${Number(x.is_active)}, ${JSON.stringify(String(x.target_games || ""))})">${escapeHtml(x.season_id)} · ${escapeHtml(x.target_games || "semua")} · ${Number(x.is_active) ? "AKTIF" : "off"}</button>`).join("");
}

function fillSeasonForm(id, title, active, games) {
  document.getElementById("sId").value = id;
  document.getElementById("sTitle").value = title;
  document.getElementById("sActive").value = String(active);
  document.getElementById("sGames").value = games || "";
  showAdminMsg(`Form season diisi: ${id}`, true);
}

async function saveSeason() {
  const payload = {
    action: "upsert_season",
    season_id: document.getElementById("sId").value.trim(),
    title: document.getElementById("sTitle").value.trim(),
    is_active: Number(document.getElementById("sActive").value) === 1,
    target_games: document.getElementById("sGames").value,
  };
  const res = await fetch("/api/admin", { method: "POST", headers: adminHeaders(), body: JSON.stringify(payload) });
  const data = await res.json();
  showAdminMsg(data.ok ? (data.message || "Season disimpan.") : (data.error || "Gagal simpan season."), !!data.ok);
  if (data.ok) loadData();
}
