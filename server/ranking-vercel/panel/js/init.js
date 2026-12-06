// Titik masuk panel.
document.getElementById("refreshBtn").addEventListener("click", loadData);
initScope();
if (panelPage === "lb") loadData();
