// Memuat data admin dan merender tabel misi/event
async function loadAdminData() {
  const key = document.getElementById("adminKeyInput").value.trim();
  const qs = key ? `?admin_key=${encodeURIComponent(key)}` : "";
  const res = await fetch(`/api/admin${qs}`);
  const data = await res.json();
  if (!data.ok) {
    showAdminMsg(data.error || "Gagal memuat data admin", false);
    return;
  }

  if (data.season) {
    document.getElementById("sId").value = data.season.season_id || "S1-2026";
    document.getElementById("sTitle").value = data.season.title || "";
    document.getElementById("sActive").value = String(data.season.is_active ?? 1);
    document.getElementById("sGames").value = data.season.target_games || "";
  }
  renderSeasonChips((data.seasons || []).filter((x) => inScope(x.target_games)));
  renderLoginGateModes(data.login_gate_modes || { ludo3d: "open", cuptip: "open" });
  if (data.rank_config) { document.getElementById("rankTop").value = data.rank_config.top; }
  previewRankTiers();
  if (data.rank_rewards) { renderRankRewards(data.rank_rewards); }

  renderAdminShopItems((data.shop_items || []).filter((x) => inScope(x.target_games)));
  const mb = document.getElementById("adminMissionsBody");
  const ms = (data.missions || []).filter((x) => inScope(x.target_games));
  mb.innerHTML = ms.length === 0
    ? `<tr><td colspan="6">Belum ada template misi.</td></tr>`
    : ms.map((m) => `
        <tr>
          <td><code>${escapeHtml(m.mission_id)}</code></td>
          <td>${escapeHtml(m.title)} <span style="color:#7da0cc;font-size:11px;">(${escapeHtml(m.metric)}${m.mode_filter ? " · mode:" + escapeHtml(m.mode_filter) : ""} · game:${escapeHtml(m.target_games || "semua")} · ${escapeHtml(m.slot_group || "pinned")})</span></td>
          <td>${m.target}</td>
          <td>+${m.reward_xp} XP · +${m.reward_rp} RP</td>
          <td><span class="badge ${m.is_active ? "live" : "off"}">${m.is_active ? "AKTIF" : "OFF"}</span></td>
          <td>
            <button class="sec" onclick="fillMissionForm(${JSON.stringify(String(m.mission_id))}, ${JSON.stringify(String(m.title))}, ${JSON.stringify(String(m.metric))}, ${Number(m.target)}, ${Number(m.reward_xp)}, ${Number(m.reward_rp)}, ${Number(m.is_active)}, ${JSON.stringify(String(m.mode_filter || ""))}, ${JSON.stringify(String(m.slot_group || "pinned"))}, ${JSON.stringify(String(m.target_games || ""))})">Edit</button>
            <button class="warn" onclick="deleteMission(${JSON.stringify(String(m.mission_id))})">Hapus</button>
          </td>
        </tr>
      `).join("");

  const eb = document.getElementById("adminEventsBody");
  const evs = (data.events || []).filter((x) => inScope(x.target_games));
  eb.innerHTML = evs.length === 0
    ? `<tr><td colspan="6">Belum ada event dibuat.</td></tr>`
    : evs.map((e) => `
        <tr>
          <td><code>${escapeHtml(e.event_id)}</code></td>
          <td><strong>${escapeHtml(e.title)}</strong><div style="color:#8ea5c8;font-size:11px;">${escapeHtml(e.description || "")} · game:${escapeHtml(e.target_games || "semua")}</div></td>
          <td>XP x${e.xp_mult} · RP x${e.rp_mult}</td>
          <td>+${e.bonus_xp} XP · +${e.bonus_rp} RP</td>
          <td><span class="badge ${e.is_active ? "live" : "off"}">${e.is_active ? "AKTIF" : "OFF"}</span></td>
          <td>
            <button class="ok" onclick="toggleEvent(${JSON.stringify(String(e.event_id))}, ${e.is_active ? 0 : 1})">${e.is_active ? "Matikan" : "Aktifkan"}</button>
            <button class="warn" onclick="deleteEvent(${JSON.stringify(String(e.event_id))})">Hapus</button>
          </td>
        </tr>
      `).join("");
  applyScopeToForms();
  if (_isGame()) {
    // Form season mengikuti season milik game terpilih (aktif lebih dulu).
    const own = (data.seasons || []).filter((x) => String(x.target_games || "").split(",").map((t) => t.trim()).includes(panelScope));
    const cur = own.find((x) => x.is_active) || own[0];
    if (cur) {
      document.getElementById("sId").value = cur.season_id || "";
      document.getElementById("sTitle").value = cur.title || "";
      document.getElementById("sActive").value = String(cur.is_active ?? 1);
    }
  }
  loadSponsorAds();
  loadDlcPackages();
  loadAdminPlayers();
}
