(function () {
  var el = document.getElementById("visits");
  var url = window.COUNTER_API_URL;
  if (!el) return;
  if (!url) { el.textContent = "(counter off locally)"; return; }

  fetch(url, { method: "POST" })
    .then(function (res) {
      if (!res.ok) throw new Error("HTTP " + res.status);
      return res.json();
    })
    .then(function (data) { el.textContent = Number(data.visits).toLocaleString(); })
    .catch(function (err) {
      console.error("Visitor counter failed:", err);
      el.textContent = "a few";
    });
})();
