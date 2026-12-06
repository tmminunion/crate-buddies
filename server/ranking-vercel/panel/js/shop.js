// Item shop per game
function renderAdminShopItems(items) {
  const tb = document.getElementById("adminShopBody");
  if (!tb) return;
  tb.innerHTML = items.length === 0
    ? `<tr><td colspan="6">Belum ada item shop.</td></tr>`
    : items.map((it) => `
        <tr>
          <td><code>${escapeHtml(it.item_id)}</code></td>
          <td>${escapeHtml(it.title)} <span style="color:#7da0cc;font-size:11px;">(${escapeHtml(it.slot)})</span></td>
          <td>${Number(it.cost_vp || 0)} VP</td>
          <td>${escapeHtml(it.target_games || "semua")}</td>
          <td><span class="badge ${it.is_active ? "live" : "off"}">${it.is_active ? "AKTIF" : "OFF"}</span></td>
          <td>
            <button class="sec" onclick='fillShopForm(${JSON.stringify(String(it.item_id))}, ${JSON.stringify(String(it.slot))}, ${JSON.stringify(String(it.title))}, ${JSON.stringify(String(it.subtitle || ""))}, ${Number(it.cost_vp || 0)}, ${Number(it.sort_order || 100)}, ${JSON.stringify(String(it.target_games || ""))}, ${Number(it.is_active ?? 1)})'>Edit</button>
            <button class="warn" onclick='deleteShopItem(${JSON.stringify(String(it.item_id))})'>Nonaktifkan</button>
          </td>
        </tr>
      `).join("");
}

function fillShopForm(id, slot, title, sub, cost, sort, game, active) {
  document.getElementById("shId").value = id;
  document.getElementById("shSlot").value = slot || "hat";
  document.getElementById("shTitle").value = title || "";
  document.getElementById("shSub").value = sub || "";
  document.getElementById("shCost").value = String(cost || 0);
  document.getElementById("shSort").value = String(sort || 100);
  document.getElementById("shGame").value = game || "";
  document.getElementById("shActive").value = String(active ?? 1);
}

function clearShopForm() {
  fillShopForm("", "hat", "", "", 300, 100, defaultGame("ludo3d"), 1);
}

async function saveShopItem() {
  const res = await adminPost({
    action: "upsert_shop_item",
    item_id: document.getElementById("shId").value.trim(),
    slot: document.getElementById("shSlot").value,
    title: document.getElementById("shTitle").value.trim(),
    subtitle: document.getElementById("shSub").value.trim(),
    cost_vp: Number(document.getElementById("shCost").value || 0),
    sort_order: Number(document.getElementById("shSort").value || 100),
    target_games: document.getElementById("shGame").value,
    is_active: Number(document.getElementById("shActive").value) === 1,
  });
  showAdminMsg(res.ok ? (res.message || "Item shop tersimpan.") : (res.error || "Gagal menyimpan item shop"), !!res.ok);
  if (res.ok) loadAdminData();
}

async function deleteShopItem(itemId) {
  if (!confirm(`Nonaktifkan item shop ${itemId}?`)) return;
  const res = await adminPost({ action: "delete_shop_item", item_id: itemId });
  showAdminMsg(res.ok ? (res.message || "Item shop dinonaktifkan.") : (res.error || "Gagal menonaktifkan"), !!res.ok);
  if (res.ok) loadAdminData();
}
