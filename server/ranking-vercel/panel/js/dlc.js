// Manajemen DLC
let cachedDlcList = [];

function resetDlcForm() {
  document.getElementById("dlcId").value = "";
  document.getElementById("dlcTitle").value = "";
  setSelectValue("dlcKind", (document.getElementById("dlcKind").options[0] || {}).value || "map");
  document.getElementById("dlcTargetGames").value = defaultGame("");
  document.getElementById("dlcVersion").value = "1";
  document.getElementById("dlcUrl").value = "";
  document.getElementById("dlcThumbUrl").value = "";
  document.getElementById("dlcSha256").value = "";
  document.getElementById("dlcSizeBytes").value = "0";
  document.getElementById("dlcRequired").value = "1";
  document.getElementById("dlcActive").value = "1";
  document.getElementById("dlcDesc").value = "";
}

async function loadDlcPackages() {
  const tbody = document.getElementById("dlcTableBody");
  if (!tbody) return;
  try {
    const res = await fetch("/api/dlc?all=1", { headers: adminHeaders() });
    const data = await res.json();
    const list = (data.packages || []).filter((p) => inScope(p.target_games));
    cachedDlcList = list;
    if (!list.length) {
      tbody.innerHTML = '<tr><td colspan="6" style="color:#8aa4c8;">Belum ada paket DLC.</td></tr>';
      return;
    }
    tbody.innerHTML = list.map((p, idx) => `
      <tr>
        <td><code>${escapeHtml(p.id)}</code><br/><span style="font-size:11px;color:#8aa4c8;">${escapeHtml(p.kind)}</span></td>
        <td><strong>${escapeHtml(p.title)}</strong> <span style="color:#38e8ff;font-size:11px;">v${Number(p.version || 1)}</span><br/><span style="font-size:11px;color:#8aa4c8;">${escapeHtml(p.description || p.url || "")}</span></td>
        <td>${Number(p.required) === 1 ? '<span style="color:#fbbf24;font-weight:700;">Auto</span>' : '<span style="color:#93c5fd;">Manual</span>'}</td>
        <td>${Number(p.downloads || 0)}</td>
        <td>${Number(p.active) === 1 ? '<span style="color:#4ade80;font-weight:700;">AKTIF</span>' : '<span style="color:#f87171;">OFF</span>'}</td>
        <td>
          <button class="tab-btn" style="padding:4px 8px;font-size:12px;" onclick="editDlcPackage(${idx})">Edit</button>
          <button class="tab-btn" style="padding:4px 8px;font-size:12px;border-color:#ef4444;color:#fca5a5;" onclick="deleteDlcPackage('${escapeHtml(p.id)}')">Hapus</button>
        </td>
      </tr>
    `).join("");
  } catch (e) {
    tbody.innerHTML = '<tr><td colspan="6" style="color:#f87171;">Gagal memuat daftar DLC.</td></tr>';
  }
}

function editDlcPackage(idx) {
  const p = cachedDlcList[idx];
  if (!p) return;
  document.getElementById("dlcId").value = p.id || "";
  document.getElementById("dlcTitle").value = p.title || "";
  setSelectValue("dlcKind", p.kind || "map");
  document.getElementById("dlcTargetGames").value = p.target_games || "";
  document.getElementById("dlcVersion").value = String(p.version ?? 1);
  document.getElementById("dlcUrl").value = p.url || "";
  document.getElementById("dlcThumbUrl").value = p.thumb_url || "";
  document.getElementById("dlcSha256").value = p.sha256 || "";
  document.getElementById("dlcSizeBytes").value = String(p.size_bytes ?? 0);
  document.getElementById("dlcRequired").value = String(Number(p.required) === 1 ? 1 : 0);
  document.getElementById("dlcActive").value = String(Number(p.active) === 1 ? 1 : 0);
  document.getElementById("dlcDesc").value = p.description || "";
}

async function saveDlcPackage() {
  const payload = {
    action: "upsert",
    id: document.getElementById("dlcId").value.trim(),
    title: document.getElementById("dlcTitle").value.trim(),
    kind: document.getElementById("dlcKind").value,
    target_games: document.getElementById("dlcTargetGames").value.trim(),
    version: Number(document.getElementById("dlcVersion").value || 1),
    url: normalizeDriveUrl(document.getElementById("dlcUrl").value),
    thumb_url: normalizeDriveUrl(document.getElementById("dlcThumbUrl").value),
    sha256: document.getElementById("dlcSha256").value.trim(),
    size_bytes: Number(document.getElementById("dlcSizeBytes").value || 0),
    required: Number(document.getElementById("dlcRequired").value) === 1,
    active: Number(document.getElementById("dlcActive").value) === 1,
    description: document.getElementById("dlcDesc").value.trim(),
  };
  const res = await fetch("/api/dlc", { method: "POST", headers: adminHeaders(), body: JSON.stringify(payload) });
  const data = await res.json();
  showAdminMsg(data.ok ? ("Paket DLC disimpan (" + data.id + ").") : (data.error || "Gagal simpan DLC."), !!data.ok);
  if (data.ok) loadDlcPackages();
}

async function deleteDlcPackage(id) {
  if (!confirm("Hapus paket DLC " + id + "?")) return;
  const res = await fetch("/api/dlc", { method: "POST", headers: adminHeaders(), body: JSON.stringify({ action: "delete", id }) });
  const data = await res.json();
  showAdminMsg(data.ok ? "Paket DLC dihapus." : (data.error || "Gagal hapus DLC."), !!data.ok);
  if (data.ok) loadDlcPackages();
}
