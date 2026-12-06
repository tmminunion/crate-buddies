// Titik masuk panel: periksa sesi login dulu, lalu jalankan panel.
function startPanel() {
  document.getElementById("refreshBtn").onclick = loadData;
  initScope();
  if (panelPage === "lb") loadData();
}
authCheck();
