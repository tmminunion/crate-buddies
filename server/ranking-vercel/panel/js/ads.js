// Iklan sponsor + galeri Google Drive
function normalizeDriveUrl(u) {
  const val = String(u || "").trim();
  const m = val.match(/drive\.google\.com\/file\/d\/([a-zA-Z0-9_-]+)/) || val.match(/[?&]id=([a-zA-Z0-9_-]+)/);
  if (m && m[1]) return `https://dev.bungtemin.net/api/drive/${m[1]}`;
  return val;
}

function updateAdPreview() {
  const url = normalizeDriveUrl(document.getElementById("adImageUrl").value);
  const wrap = document.getElementById("adPreviewWrap");
  const img = document.getElementById("adPreviewImg");
  if (url && url.startsWith("http")) {
    img.src = url;
    wrap.style.display = "block";
  } else {
    wrap.style.display = "none";
  }
}

function resetAdForm() {
  document.getElementById("adId").value = "";
  document.getElementById("adTitle").value = "";
  document.getElementById("adSubtitle").value = "";
  document.getElementById("adPlacement").value = "all";
  document.getElementById("adReward").value = "250";
  document.getElementById("adImageUrl").value = "";
  document.getElementById("adClickUrl").value = "";
  document.getElementById("adActive").value = "1";
  updateAdPreview();
}

async function loadSponsorAds() {
  const tbody = document.getElementById("adsTableBody");
  if (!tbody) return;
  try {
    const res = await fetch("/api/ads?all=1", { headers: adminHeaders() });
    const data = await res.json();
    const list = data.ads || [];
    if (!list.length) {
      tbody.innerHTML = '<tr><td colspan="6" style="color:#8aa4c8;">Belum ada iklan sponsor.</td></tr>';
      return;
    }
    window._cachedSponsorAds = list;
    tbody.innerHTML = list.map((a, idx) => `
      <tr>
        <td>${a.image_url ? `<img src="${escapeHtml(a.image_url)}" style="height:44px;width:78px;object-fit:cover;border-radius:6px;border:1px solid #243b61;" />` : '<span style="color:#7c96b8;">(Default)</span>'}</td>
        <td><strong>${escapeHtml(a.title)}</strong><br/><span style="font-size:11px;color:#8aa4c8;">${escapeHtml(a.id)} · ${escapeHtml(a.placement)}</span></td>
        <td>+${Number(a.reward_coins || 0)}</td>
        <td>${Number(a.impressions || 0)} / ${Number(a.clicks || 0)} / ${Number(a.rewards || 0)}</td>
        <td>${Number(a.active) === 1 ? '<span style="color:#4ade80;font-weight:700;">AKTIF</span>' : '<span style="color:#f87171;">PAUSE</span>'}</td>
        <td>
          <button class="tab-btn" style="padding:4px 8px;font-size:12px;" onclick="editSponsorAd(${idx})">Edit</button>
          <button class="tab-btn" style="padding:4px 8px;font-size:12px;border-color:#ef4444;color:#fca5a5;" onclick="deleteSponsorAd('${escapeHtml(a.id)}')">Hapus</button>
        </td>
      </tr>
    `).join("");
  } catch (e) {
    tbody.innerHTML = '<tr><td colspan="6" style="color:#f87171;">Gagal memuat daftar iklan.</td></tr>';
  }
}

function editSponsorAd(idx) {
  const a = (window._cachedSponsorAds || [])[idx];
  if (!a) return;
  document.getElementById("adId").value = a.id || "";
  document.getElementById("adTitle").value = a.title || "";
  document.getElementById("adSubtitle").value = a.subtitle || "";
  document.getElementById("adPlacement").value = a.placement || "all";
  document.getElementById("adReward").value = String(a.reward_coins ?? 250);
  document.getElementById("adImageUrl").value = a.image_url || "";
  document.getElementById("adClickUrl").value = a.click_url || "";
  document.getElementById("adActive").value = String(Number(a.active) === 1 ? 1 : 0);
  updateAdPreview();
}

async function saveSponsorAd() {
  const payload = {
    action: "upsert",
    id: document.getElementById("adId").value.trim(),
    title: document.getElementById("adTitle").value.trim(),
    subtitle: document.getElementById("adSubtitle").value.trim(),
    placement: document.getElementById("adPlacement").value,
    reward_coins: Number(document.getElementById("adReward").value || 250),
    image_url: normalizeDriveUrl(document.getElementById("adImageUrl").value),
    click_url: document.getElementById("adClickUrl").value.trim(),
    active: Number(document.getElementById("adActive").value) === 1,
  };
  const res = await fetch("/api/ads", { method: "POST", headers: adminHeaders(), body: JSON.stringify(payload) });
  const data = await res.json();
  showAdminMsg(data.ok ? ("Iklan disimpan (" + data.id + ").") : (data.error || "Gagal simpan iklan."), !!data.ok);
  if (data.ok) loadSponsorAds();
}

async function deleteSponsorAd(id) {
  if (!confirm("Hapus iklan " + id + "?")) return;
  const res = await fetch("/api/ads", { method: "POST", headers: adminHeaders(), body: JSON.stringify({ action: "delete", id }) });
  const data = await res.json();
  showAdminMsg(data.ok ? "Iklan dihapus." : (data.error || "Gagal hapus iklan."), !!data.ok);
  if (data.ok) loadSponsorAds();
}

async function uploadAdImageToGdrive() {
  const inp = document.getElementById("adFileInput");
  const f = inp && inp.files && inp.files[0];
  if (!f) { showAdminMsg("Pilih file gambar (JPG/PNG/WEBP) terlebih dahulu.", false); return; }
  if (f.size > 4 * 1024 * 1024) { showAdminMsg("Ukuran file maks 4 MB.", false); return; }
  showAdminMsg("Mengunggah gambar ke Imageproxy (dev.bungtemin.net)...", true);
  const reader = new FileReader();
  reader.onload = async () => {
    const res = await fetch("/api/ads-upload", {
      method: "POST",
      headers: adminHeaders(),
      body: JSON.stringify({ filename: f.name, mime_type: f.type || "image/jpeg", base64: reader.result, category: "story" }),
    });
    const data = await res.json();
    if (data.ok && data.proxyUrl) {
      document.getElementById("adImageUrl").value = data.proxyUrl;
      updateAdPreview();
      showAdminMsg("Gambar terunggah ke Google Drive: " + data.proxyUrl, true);
    } else {
      showAdminMsg(data.error || "Upload Google Drive gagal.", false);
    }
  };
  reader.readAsDataURL(f);
}

async function loadGdriveGallery() {
  const box = document.getElementById("gdrivePickerBox");
  const grid = document.getElementById("gdriveGrid");
  box.style.display = "block";
  grid.innerHTML = '<div style="color:#8aa4c8;font-size:12px;">Memuat galeri Imageproxy (dev.bungtemin.net)...</div>';
  const res = await fetch("/api/ads-upload?limit=24", { headers: adminHeaders() });
  const data = await res.json();
  if (!data.ok) {
    grid.innerHTML = `<div style="color:#f87171;font-size:12px;">${escapeHtml(data.error || "Gagal memuat galeri.")}</div>`;
    return;
  }
  const items = data.items || [];
  if (!items.length) {
    grid.innerHTML = '<div style="color:#8aa4c8;font-size:12px;">Belum ada gambar di Imageproxy (dev.bungtemin.net).</div>';
    return;
  }
  grid.innerHTML = items.map((it) => `
    <div onclick="document.getElementById('adImageUrl').value='${escapeHtml(it.proxyUrl)}';updateAdPreview();document.getElementById('gdrivePickerBox').style.display='none';" style="cursor:pointer;background:#0f1d38;border:1px solid #243b61;border-radius:8px;padding:6px;text-align:center;">
      <img src="${escapeHtml(it.thumbUrl || it.proxyUrl)}" style="width:100%;height:70px;object-fit:cover;border-radius:6px;" />
      <div style="font-size:11px;color:#cde0f5;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;margin-top:4px;">${escapeHtml(it.name)}</div>
    </div>
  `).join("");
}
