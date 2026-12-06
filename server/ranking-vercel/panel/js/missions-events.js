// Form misi harian dan event
function fillMissionForm(id, title, metric, target, xp, rp, active, modeFilter = "", slotGroup = "pinned", games = "") {
  document.getElementById("mGames").value = games || "";
  document.getElementById("mId").value = id;
  document.getElementById("mTitle").value = title;
  document.getElementById("mMetric").value = metric || "wins";
  document.getElementById("mModeFilter").value = modeFilter || "";
  document.getElementById("mSlotGroup").value = slotGroup || "pinned";
  document.getElementById("mTarget").value = target;
  document.getElementById("mXp").value = xp;
  document.getElementById("mRp").value = rp;
  document.getElementById("mActive").value = String(active);
  showAdminMsg(`Form misi diisi: ${id}`, true);
}

async function saveMission() {
  const payload = {
    action: "upsert_mission",
    mission_id: document.getElementById("mId").value.trim(),
    title: document.getElementById("mTitle").value.trim(),
    metric: document.getElementById("mMetric").value,
    target_games: document.getElementById("mGames").value,
    mode_filter: document.getElementById("mModeFilter").value,
    slot_group: document.getElementById("mSlotGroup").value,
    target: Number(document.getElementById("mTarget").value || 1),
    reward_xp: Number(document.getElementById("mXp").value || 0),
    reward_rp: Number(document.getElementById("mRp").value || 0),
    is_active: Number(document.getElementById("mActive").value) === 1,
    sync_today: true,
  };
  const res = await fetch("/api/admin", { method: "POST", headers: adminHeaders(), body: JSON.stringify(payload) });
  const data = await res.json();
  showAdminMsg(data.ok ? (data.message || "Misi disimpan.") : (data.error || "Gagal menyimpan misi."), !!data.ok);
  if (data.ok) loadAdminData();
}

async function deleteMission(missionId) {
  const res = await fetch("/api/admin", {
    method: "POST",
    headers: adminHeaders(),
    body: JSON.stringify({ action: "delete_mission", mission_id: missionId }),
  });
  const data = await res.json();
  showAdminMsg(data.ok ? "Misi dihapus." : (data.error || "Gagal hapus misi."), !!data.ok);
  if (data.ok) loadAdminData();
}

async function saveEvent() {
  const payload = {
    action: "upsert_event",
    event_id: document.getElementById("eId").value.trim(),
    title: document.getElementById("eTitle").value.trim(),
    description: document.getElementById("eDesc").value.trim(),
    xp_mult: Number(document.getElementById("eXpMult").value || 1),
    rp_mult: Number(document.getElementById("eRpMult").value || 1),
    bonus_xp: Number(document.getElementById("eBonusXp").value || 0),
    bonus_rp: Number(document.getElementById("eBonusRp").value || 0),
    is_active: Number(document.getElementById("eActive").value) === 1,
    target_games: document.getElementById("eGames").value,
  };
  const res = await fetch("/api/admin", { method: "POST", headers: adminHeaders(), body: JSON.stringify(payload) });
  const data = await res.json();
  showAdminMsg(data.ok ? (data.message || "Event disimpan.") : (data.error || "Gagal menyimpan event."), !!data.ok);
  if (data.ok) loadAdminData();
}

async function toggleEvent(eventId, isActive) {
  const res = await fetch("/api/admin", {
    method: "POST",
    headers: adminHeaders(),
    body: JSON.stringify({ action: "set_event_active", event_id: eventId, is_active: isActive === 1 }),
  });
  const data = await res.json();
  showAdminMsg(data.ok ? "Status event diperbarui." : (data.error || "Gagal update event."), !!data.ok);
  if (data.ok) loadAdminData();
}

async function deleteEvent(eventId) {
  const res = await fetch("/api/admin", {
    method: "POST",
    headers: adminHeaders(),
    body: JSON.stringify({ action: "delete_event", event_id: eventId }),
  });
  const data = await res.json();
  showAdminMsg(data.ok ? "Event dihapus." : (data.error || "Gagal hapus event."), !!data.ok);
  if (data.ok) loadAdminData();
}
