// Kelola pemain
let _adminPlayersCache = [];

async function loadAdminPlayers() {
  const tb = document.getElementById("adminPlayersBody");
  if (!tb) return;
  tb.innerHTML = `<tr><td colspan="6" style="color:#8aa4c8;">Memuat daftar pemain...</td></tr>`;
  try {
    const res = await fetch("/api/admin", {
      method: "POST",
      headers: adminHeaders(),
      body: JSON.stringify({ action: "list_players" }),
    });
    const data = await res.json();
    if (!data.ok) {
      tb.innerHTML = `<tr><td colspan="6" style="color:#ff8a80;">${escapeHtml(data.error || "Gagal memuat pemain.")}</td></tr>`;
      return;
    }
    _adminPlayersCache = Array.isArray(data.players) ? data.players : [];
    renderAdminPlayers();
  } catch (err) {
    tb.innerHTML = `<tr><td colspan="6" style="color:#ff8a80;">Error: ${escapeHtml(err?.message || err)}</td></tr>`;
  }
}

function renderAdminPlayers() {
  const tb = document.getElementById("adminPlayersBody");
  const sum = document.getElementById("adminPlayersSummary");
  if (!tb) return;
  const q = (document.getElementById("playerSearchInput")?.value || "").trim().toLowerCase();
  const ft = document.getElementById("playerFilterType")?.value || "all";
  const total = _adminPlayersCache.length;
  const linkedCnt = _adminPlayersCache.filter((p) => p.google_linked).length;
  const guestCnt = total - linkedCnt;
  if (sum) {
    sum.textContent = `Total Pemain Human: ${total} · Guest (bisa dihapus): ${guestCnt} · Google Linked (dilindungi): ${linkedCnt}`;
  }
  const rows = _adminPlayersCache.filter((p) => {
    if (ft === "guest" && p.google_linked) return false;
    if (ft === "google" && !p.google_linked) return false;
    if (q) {
      const hay = `${p.nickname || ""} ${p.player_id || ""}`.toLowerCase();
      if (!hay.includes(q)) return false;
    }
    return true;
  });
  if (!rows.length) {
    tb.innerHTML = `<tr><td colspan="6" style="color:#8aa4c8;">Tidak ada pemain yang cocok dengan filter.</td></tr>`;
    return;
  }
  tb.innerHTML = rows.map((p) => {
    const pid = String(p.player_id || "");
    const linked = !!p.google_linked;
    const badge = linked
      ? `<span class="badge live">GOOGLE</span>`
      : `<span class="badge off">GUEST</span>`;
    const chk = linked
      ? `<input type="checkbox" disabled title="Akun Google dilindungi" />`
      : `<input type="checkbox" class="guest-chk" value="${escapeHtml(pid)}" />`;
    const act = linked
      ? `<span style="font-size:11px;color:#7da0cc;">Dilindungi</span>`
      : `<button class="warn" onclick="deleteSinglePlayer(${JSON.stringify(pid)}, ${JSON.stringify(String(p.nickname || pid))})">Hapus</button>`;
    const upd = String(p.updated_at || "").replace("T", " ").slice(0, 19);
    return `
      <tr>
        <td>${chk}</td>
        <td><strong>${escapeHtml(p.nickname || "(tanpa nama)")}</strong><br/><code style="font-size:11px;color:#8aa4c8;">${escapeHtml(pid)}</code></td>
        <td>${badge}</td>
        <td>${Number(p.rank_points || 0)} RP · ${Number(p.total_xp || 0)} XP · ${Number(p.lifetime_matches || 0)} match</td>
        <td style="font-size:12px;color:#8aa4c8;">${escapeHtml(upd)}</td>
        <td>${act}</td>
      </tr>
    `;
  }).join("");
}

function toggleSelectAllGuests() {
  const chks = Array.from(document.querySelectorAll(".guest-chk"));
  if (!chks.length) return;
  const allChecked = chks.every((c) => c.checked);
  chks.forEach((c) => { c.checked = !allChecked; });
}

async function deleteSinglePlayer(pid, nick) {
  if (!confirm(`Hapus permanen akun guest "${nick}" (${pid}) beserta seluruh statistiknya?`)) return;
  await _execDeletePlayers([pid]);
}

async function deleteSelectedPlayers() {
  const ids = Array.from(document.querySelectorAll(".guest-chk:checked")).map((c) => c.value).filter(Boolean);
  if (!ids.length) {
    showAdminMsg("Pilih minimal 1 akun guest terlebih dahulu.", false);
    return;
  }
  if (!confirm(`Hapus permanen ${ids.length} akun guest terpilih beserta seluruh datanya?`)) return;
  await _execDeletePlayers(ids);
}

async function _execDeletePlayers(ids) {
  const res = await fetch("/api/admin", {
    method: "POST",
    headers: adminHeaders(),
    body: JSON.stringify({ action: "delete_players", player_ids: ids }),
  });
  const data = await res.json();
  if (!data.ok) {
    showAdminMsg(data.error || "Gagal menghapus pemain.", false);
    return;
  }
  const delN = (data.deleted || []).length;
  const skipN = (data.skipped || []).length;
  showAdminMsg(`Berhasil menghapus ${delN} akun guest${skipN ? ` (${skipN} dilewati/dilindungi)` : ""}.`, true);
  loadAdminPlayers();
}
