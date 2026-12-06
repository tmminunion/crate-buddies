// Leaderboard, rival, dan misi pemain
async function loadData() {
  const pid = document.getElementById("pidInput").value.trim();
  const q = (pid ? `?limit=25&player_id=${encodeURIComponent(pid)}` : "?limit=25") + panelGameParam();
  const res = await fetch(`/api/leaderboard${q}`);
  const data = await res.json();
  if (!data.ok) {
    document.getElementById("seasonInfo").textContent = "Error: " + (data.error || "gagal memuat");
    return;
  }
  document.getElementById("seasonInfo").textContent =
    `${panelScope === "all" ? "The Cup Tip" : GAME_LABEL[panelScope]} · Season Aktif: ${data.season.title} (${data.season.season_id})`;

  const tbody = document.getElementById("lbBody");
  if (!data.leaderboard || data.leaderboard.length === 0) {
    tbody.innerHTML = `<tr><td colspan="6">Belum ada data ranking di season ini.</td></tr>`;
  } else {
    tbody.innerHTML = data.leaderboard.map((row) => `
      <tr>
        <td><strong>#${row.rank}</strong></td>
        <td>${escapeHtml(row.nickname)} <span style="color:#6d85ab;font-size:12px;">(${escapeHtml(row.player_id)})</span></td>
        <td><span class="badge">${escapeHtml(row.tier)}</span></td>
        <td><strong>${row.rank_points}</strong> RP</td>
        <td>${row.wins}/${row.matches_played}</td>
        <td>${row.total_xp} XP</td>
      </tr>
    `).join("");
  }

  const pCard = document.getElementById("playerCard");
  if (pid && data.player) {
    pCard.style.display = "block";
    const mRes = await fetch(`/api/missions?player_id=${encodeURIComponent(pid)}${panelGameParam()}`);
    const mData = await mRes.json();
    const evBanner = document.getElementById("eventBanner");
    if (mData.active_event) {
      evBanner.style.display = "block";
      evBanner.innerHTML = `<strong>EVENT AKTIF: ${escapeHtml(mData.active_event.title)}</strong> — XP x${mData.active_event.xp_mult}, RP x${mData.active_event.rp_mult}, Bonus +${mData.active_event.bonus_xp} XP / +${mData.active_event.bonus_rp} RP`;
    } else {
      evBanner.style.display = "none";
    }
    const missions = mData.missions || [];
    document.getElementById("missionsBox").innerHTML =
      `<strong>Misi Harian (${mData.day_key || ""}):</strong><br/>` +
      missions.map((m) =>
        `<div style="margin-top:6px;">• ${escapeHtml(m.title)}: <strong>${m.progress}/${m.target}</strong> (+${m.reward_xp} XP, +${m.reward_rp} RP) ${m.claimed ? "[Diklaim]" : ""}</div>`
      ).join("");

    const rivals = data.rivals || [];
    document.getElementById("rivalsBox").innerHTML =
      `<strong>Rekam Jejak Rival (Head-to-Head):</strong><br/>` +
      (rivals.length === 0
        ? `<div style="color:#8ea5c8;margin-top:6px;">Belum ada catatan pertemuan dengan player lain.</div>`
        : rivals.map((r) =>
            `<div style="margin-top:6px;">• vs <strong>${escapeHtml(r.opponent_name)}</strong>: Menang ${r.wins} - Kalah ${r.losses} (Kill: ${r.kills_on_opp} / Gugur: ${r.deaths_by_opp})</div>`
          ).join(""));
  } else {
    pCard.style.display = "none";
  }
}
