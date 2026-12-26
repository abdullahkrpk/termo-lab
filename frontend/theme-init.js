/* FOUC'suz ilk boyama: tema ilk render'dan önce uygulanır.
   Satır içi betik yerine ayrı dosya: CSP script-src 'self' ile uyumlu. */
(function () {
  "use strict";
  var pref = "system";
  try { pref = localStorage.getItem("ik_theme") || "system"; } catch (e) { pref = "system"; }
  if (["light", "dark", "system"].indexOf(pref) < 0) pref = "system";
  var dark = pref === "dark" ||
    (pref === "system" && window.matchMedia("(prefers-color-scheme: dark)").matches);
  document.documentElement.setAttribute("data-theme", dark ? "dark" : "light");
  document.documentElement.setAttribute("data-theme-pref", pref);
})();
