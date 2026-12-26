/* Isı Kaybı V2 · TS 825 / TS 2164
   Sıfırdan V2 web uygulaması. Tüm fizik hesapları /api/v2 üzerinden Rust motoruna gider.
   Dinamik veri yalnızca textContent / DOM düğümü ile yazılır. */
(function () {
  "use strict";

  var API_BASE = "/api/v2";
  var DISCLAIMER = "Ön hesaplama sonucudur, nihai onay yetkili mühendisin sorumluluğundadır.";
  var PROFESSIONS = [
    "Makina Mühendisi",
    "Tesisat Ustası / Tekniker",
    "Mimar / İnşaat",
    "Firma / Taahhüt",
    "Öğrenci / Akademik",
    "Diğer"
  ];
  var ROOM_PRESETS = [
    { name: "Salon", temp: 22 },
    { name: "Yatak Odası", temp: 20 },
    { name: "Mutfak", temp: 18 },
    { name: "Banyo", temp: 26 },
    { name: "Ofis", temp: 20 }
  ];
  var ORIENTATIONS = ["K", "KD", "KB", "D", "B", "G", "GD", "GB"];
  var REGIMES = ["90/70/20", "75/65/20", "70/55/20", "55/45/20"];
  var UNITS = ["W", "kW", "kcal/h"];
  var COASTAL_DISTRICTS = { "Bozcaada": true, "Kuşadası": true };

  var ICONS = {
    back: '<svg width="20" height="20" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M11.5 4.5 6 10l5.5 5.5M6 10h9"/></svg>',
    eye: '<svg width="18" height="18" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M2.5 10S5.5 5.5 10 5.5 17.5 10 17.5 10 14.5 14.5 10 14.5 2.5 10 2.5 10z"/><circle cx="10" cy="10" r="2.4"/></svg>',
    eyeOff: '<svg width="18" height="18" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 3l14 14M8.2 8.3A2.4 2.4 0 0 0 10 12.4c.6 0 1.2-.2 1.6-.6M6.3 6.5C4.1 7.9 2.5 10 2.5 10S5.5 14.5 10 14.5c1.2 0 2.3-.3 3.2-.8M9 5.6c.3 0 .7-.1 1-.1 4.5 0 7.5 4.5 7.5 4.5s-.8 1.2-2 2.4"/></svg>',
    grid: '<svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3" y="3" width="5" height="5" rx="1"/><rect x="10" y="3" width="5" height="5" rx="1"/><rect x="3" y="10" width="5" height="5" rx="1"/><rect x="10" y="10" width="5" height="5" rx="1"/></svg>',
    radiator: '<svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3.5" y="4" width="11" height="10" rx="1.6"/><path d="M6.5 4v10M9 4v10M11.5 4v10"/></svg>',
    pipe: '<svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 13h5a5 5 0 0 0 5-5V5"/><path d="M10.5 7.5 13 5l2.5 2.5"/></svg>',
    pump: '<svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="8" cy="9" r="4.5"/><path d="M12.5 9H16M8 4.5V2M8 12.5 5.5 16"/><circle cx="8" cy="9" r="1.3"/></svg>',
    ufh: '<svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 6h12M3 9h12M3 12h12"/><path d="M5 6v6M9 6v6M13 6v6" opacity="0.45"/></svg>',
    heatpump: '<svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3.5" y="3.5" width="11" height="11" rx="2"/><path d="M6.5 6.5h5v5h-5z"/><path d="M9 2v1.5M9 14.5V16"/></svg>',
    gas: '<svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M9 2.5s3.5 3.4 3.5 6.6A3.5 3.5 0 0 1 9 12.6a3.5 3.5 0 0 1-3.5-3.5C5.5 5.9 9 2.5 9 2.5z"/><path d="M9 15.5v-2"/></svg>',
    boiler: '<svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="4" y="3" width="10" height="12" rx="2"/><path d="M7 6.5h4M7 9.5h4"/></svg>',
    layers: '<svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M9 3 3.5 6 9 9l5.5-3L9 3z"/><path d="M3.5 9 9 12l5.5-3M3.5 12 9 15l5.5-3"/></svg>',
    folder: '<svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 5.5a1.6 1.6 0 0 1 1.6-1.6h2.5l1.6 2h4.7A1.6 1.6 0 0 1 15 7.5v5A1.6 1.6 0 0 1 13.4 14H4.6A1.6 1.6 0 0 1 3 12.4z"/></svg>',
    plus: '<svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" aria-hidden="true"><path d="M8 3v10M3 8h10"/></svg>',
    arrow: '<svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 8h9M8.5 4.5 12 8l-3.5 3.5"/></svg>',
    close: '<svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" aria-hidden="true"><path d="M4.5 4.5l9 9M13.5 4.5l-9 9"/></svg>',
    doc: '<svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 2.5h5l3 3v8H4z"/><path d="M9 2.5v3h3M6 8.5h4M6 11h4"/></svg>'
  };

  /* Anahtarlar backend `TOOLS` ve Rust motoru ile birebir aynıdır. */
  var TOOLS = [
    { key: "radiator", name: "Radyatör", std: "EN 442 · M2", icon: "radiator" },
    { key: "pipe", name: "Boru çapı", std: "M4 · hız kontrolü", icon: "pipe" },
    { key: "pressure-pump", name: "Basınç ve pompa", std: "Darcy-Weisbach · M5", icon: "pump" },
    { key: "ufh", name: "Yerden ısıtma", std: "TS EN 1264 · M6", icon: "ufh" },
    { key: "heat-pump", name: "Isı pompası", std: "Ön seçim · M6", icon: "heatpump" },
    { key: "natural-gas", name: "Doğalgaz ön hesap", std: "TS 7363 · ≤50 mbar", icon: "gas" },
    { key: "boiler", name: "Kazan / kombi", std: "Toplam yük · M3", icon: "boiler" },
    { key: "u-value", name: "Yalıtım U değeri", std: "190 malzeme · M1", icon: "layers" }
  ];

  /* ------------------------------------------------------------------ */
  /* Yardımcılar                                                        */
  /* ------------------------------------------------------------------ */

  Object.assign(ICONS, {
    brand: '<svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3" y="4.5" width="12" height="9.5" rx="1.8"/><path d="M6.5 4.5v9.5M9 4.5v9.5M11.5 4.5v9.5"/><path d="M5 2.5v2M13 2.5v2"/></svg>',
    bell: '<svg width="20" height="20" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5.5 8.2a4.5 4.5 0 0 1 9 0c0 3.2 1 4.4 1.5 5H4c.5-.6 1.5-1.8 1.5-5z"/><path d="M8 15.5a2.1 2.1 0 0 0 4 0"/></svg>',
    duplicate: '<svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="6" y="6" width="8.5" height="8.5" rx="1.6"/><path d="M3.5 11.5V5a1.5 1.5 0 0 1 1.5-1.5h6.5"/></svg>',
    trash: '<svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3.5 5h11M7 5V3.5h4V5M5 5l.7 9.2a1.3 1.3 0 0 0 1.3 1.2h4a1.3 1.3 0 0 0 1.3-1.2L13 5"/><path d="M7.7 8v4.5M10.3 8v4.5"/></svg>',
    user: '<svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="9" cy="6.5" r="2.6"/><path d="M4 15c.7-2.6 2.5-3.9 5-3.9s4.3 1.3 5 3.9"/></svg>',
    settings: '<svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="9" cy="9" r="2.3"/><path d="M9 2.8v1.6M9 13.6v1.6M2.8 9h1.6M13.6 9h1.6M4.6 4.6l1.1 1.1M12.3 12.3l1.1 1.1M13.4 4.6l-1.1 1.1M5.7 12.3l-1.1 1.1"/></svg>',
    book: '<svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 4.2c1.8 0 3.7.6 6 1.6 2.3-1 4.2-1.6 6-1.6v9.2c-1.8 0-3.7.6-6 1.6-2.3-1-4.2-1.6-6-1.6z"/><path d="M9 5.8v9.2"/></svg>',
    shield: '<svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M9 2.5 14.5 4.5v4.4c0 3.3-2.3 5.4-5.5 6.6-3.2-1.2-5.5-3.3-5.5-6.6V4.5z"/><path d="m6.8 8.8 1.6 1.6 2.9-3"/></svg>'
  });

  function el(tag, cls, text) {
    var n = document.createElement(tag);
    if (cls) n.className = cls;
    if (text !== undefined && text !== null) n.textContent = String(text);
    return n;
  }
  function iconNode(name) {
    var wrap = el("span");
    wrap.style.display = "inline-flex";
    wrap.innerHTML = ICONS[name] || "";
    return wrap;
  }
  function clear(node) { while (node.firstChild) node.removeChild(node.firstChild); }
  function add(parent) {
    for (var i = 1; i < arguments.length; i++) parent.appendChild(arguments[i]);
    return parent;
  }
  function fmt(v, d) {
    var n = Number(v);
    if (!isFinite(n)) return "—";
    return n.toLocaleString("tr-TR", { minimumFractionDigits: d, maximumFractionDigits: d });
  }
  function fmtInt(v) { return fmt(v, 0); }
  function num(v) {
    if (v === "" || v === null || v === undefined) return NaN;
    var n = Number(String(v).replace(",", "."));
    return isFinite(n) ? n : NaN;
  }
  function lower(s) { return String(s || "").toLocaleLowerCase("tr-TR"); }
  function titleCase(s) {
    var low = lower(s).trim();
    if (!low) return "";
    return low.split(/\s+/).map(function (w) {
      return w.charAt(0).toLocaleUpperCase("tr-TR") + w.slice(1);
    }).join(" ");
  }
  function initials(name) {
    var parts = String(name || "").trim().split(/\s+/).filter(Boolean);
    if (!parts.length) return "?";
    var first = parts[0].charAt(0);
    var last = parts.length > 1 ? parts[parts.length - 1].charAt(0) : "";
    return (first + last).toLocaleUpperCase("tr-TR");
  }
  function debounce(fn, ms) {
    var t = null;
    return function () {
      var args = arguments, self = this;
      window.clearTimeout(t);
      t = window.setTimeout(function () { fn.apply(self, args); }, ms);
    };
  }

  var toastTimer = null;
  function toast(text) {
    var t = document.getElementById("toast");
    t.textContent = text;
    t.classList.add("show");
    window.clearTimeout(toastTimer);
    toastTimer = window.setTimeout(function () { t.classList.remove("show"); }, 2800);
  }
  function announce(text) {
    var live = document.getElementById("live");
    if (live) live.textContent = text;
  }

  /* ------------------------------------------------------------------ */
  /* API                                                                */
  /* ------------------------------------------------------------------ */
  function ApiError(message, status, code, data) {
    this.name = "ApiError";
    this.message = message;
    this.status = status;
    this.code = code;
    this.data = data;
  }
  ApiError.prototype = Object.create(Error.prototype);

  async function request(method, path, body, opts) {
    opts = opts || {};
    var init = {
      method: method,
      credentials: "include",
      headers: {},
      redirect: opts.redirect || "follow"
    };
    if (body !== undefined) {
      init.headers["Content-Type"] = "application/json";
      init.body = JSON.stringify(body);
    }
    var res;
    try {
      res = await fetch(API_BASE + path, init);
    } catch (err) {
      var netErr = new ApiError(
        "Sunucuya ulaşılamıyor. Bağlantıyı kontrol edip yeniden deneyin.",
        0, "NETWORK", null
      );
      throw netErr;
    }
    if (opts.raw) return res;
    var text = await res.text();
    var data = null;
    if (text) {
      try { data = JSON.parse(text); } catch (e) { data = { detail: text }; }
    }
    if (!res.ok) {
      var env = data && data.error;
      var detail = env ? env.message : (data && (data.detail || data.message));
      if (Array.isArray(detail)) detail = detail.map(function (d) { return d.msg || String(d); }).join(" ");
      throw new ApiError(
        detail || "İşlem tamamlanamadı.",
        res.status,
        (env && env.code) || (data && data.code),
        data
      );
    }
    return data;
  }
  var api = {
    get: function (p) { return request("GET", p); },
    post: function (p, b) { return request("POST", p, b === undefined ? {} : b); },
    put: function (p, b) { return request("PUT", p, b); },
    patch: function (p, b) { return request("PATCH", p, b); },
    del: function (p, b) { return request("DELETE", p, b); }
  };

  /* ------------------------------------------------------------------ */
  /* Durum                                                              */
  /* ------------------------------------------------------------------ */
  var state = {
    user: null,
    authScreen: "login",
    pendingEmail: "",
    devOtp: "",
    otpCooldown: 0,
    screen: "home",
    tab: "home",
    online: true,
    bootError: null,
    projects: [],
    projectsLoaded: false,
    locations: [],
    materials: [],
    refsLoaded: false,
    project: null,
    result: null,
    calcBusy: false,
    wizard: null,
    tool: null,
    toolInputs: null,
    toolResult: null,
    toolBusy: false,
    settings: { regime: "75/65/20", unit: "W" },
    forgotStep: 1,
    challengeToken: "",
    resetToken: "",
    otpAttemptsLeft: null,
    projectsError: false,
    projectQuery: "",
    notifications: { loaded: false, items: [], unread: 0, banners: [] },
    autosaveAt: null,
    adminTab: "notify",
    guideData: null
  };

  var authRoot = document.getElementById("authRoot");
  var authCard = document.getElementById("authCard");
  var appRoot = document.getElementById("appRoot");
  var appbar = document.getElementById("appbar");
  var view = document.getElementById("view");
  var tabbar = document.getElementById("tabbar");
  var sheetRoot = document.getElementById("sheetRoot");
  var netBanner = document.getElementById("netBanner");
  var netText = document.getElementById("netText");
  var bootEl = document.getElementById("boot");
  var bootText = document.getElementById("bootText");

  /* ------------------------------------------------------------------ */
  /* Ağ durumu                                                          */
  /* ------------------------------------------------------------------ */
  function setOnline(ok, message) {
    state.online = !!ok;
    if (ok) {
      netBanner.hidden = true;
    } else {
      netBanner.hidden = false;
      netText.textContent = message || "Çevrimdışı mod: hesaplamalar cihazda yerel motorla çalışıyor.";
    }
  }
  function handleError(err, fallback) {
    if (err && err.code === "NETWORK") {
      setOnline(false, "Sunucuya ulaşılamıyor. Bağlantı gelince yeniden deneyin.");
      return "Sunucuya ulaşılamıyor.";
    }
    if (err && err.status >= 400 && err.status < 500) return err.message;
    return (err && err.message) || fallback || "İşlem tamamlanamadı.";
  }

  /* ------------------------------------------------------------------ */
  /* Auth ekranları                                                     */
  /* ------------------------------------------------------------------ */
  function showAuth() {
    bootEl.hidden = true;
    appRoot.hidden = true;
    authRoot.hidden = false;
    renderAuth();
  }
  function showApp() {
    bootEl.hidden = true;
    authRoot.hidden = true;
    appRoot.hidden = false;
  }

  function authHeader(title, sub) {
    var frag = document.createDocumentFragment();
    frag.appendChild(el("h1", null, title));
    if (sub) frag.appendChild(el("p", "sub", sub));
    return frag;
  }

  function passwordField(id, opts) {
    opts = opts || {};
    var wrap = el("div", "field");
    var top = el("div", "field-top");
    var label = el("label", null, opts.label || "Şifre");
    label.setAttribute("for", id);
    top.appendChild(label);
    if (opts.forgot) {
      var forgot = el("button", "link-quiet", "Şifremi unuttum");
      forgot.type = "button";
      forgot.addEventListener("click", function () { state.authScreen = "forgot"; state.forgotStep = 1; renderAuth(); });
      top.appendChild(forgot);
    }
    wrap.appendChild(top);

    var pw = el("div", "pass-wrap");
    var input = el("input", "input");
    input.id = id;
    input.type = "password";
    input.name = id;
    input.autocomplete = opts.autocomplete || "current-password";
    input.placeholder = opts.placeholder || "••••••••";
    input.required = true;
    if (opts.minlength) input.minLength = opts.minlength;
    var toggle = el("button", "pass-toggle");
    toggle.type = "button";
    toggle.setAttribute("aria-label", "Şifreyi göster");
    toggle.setAttribute("aria-pressed", "false");
    toggle.appendChild(iconNode("eye"));
    toggle.addEventListener("click", function () {
      var shown = input.type === "text";
      input.type = shown ? "password" : "text";
      toggle.setAttribute("aria-pressed", shown ? "false" : "true");
      toggle.setAttribute("aria-label", shown ? "Şifreyi göster" : "Şifreyi gizle");
      clear(toggle);
      toggle.appendChild(iconNode(shown ? "eye" : "eyeOff"));
      input.focus();
    });
    add(pw, input, toggle);
    wrap.appendChild(pw);
    if (opts.hint) wrap.appendChild(el("p", "hint", opts.hint));
    return wrap;
  }

  function emailField() {
    var wrap = el("div", "field");
    var label = el("label", null, "E-posta");
    label.setAttribute("for", "email");
    var input = el("input", "input");
    input.id = "email";
    input.type = "email";
    input.name = "email";
    input.autocomplete = "email";
    input.placeholder = "ornek@alanadi.com";
    input.required = true;
    input.inputMode = "email";
    input.spellcheck = false;
    wrap.appendChild(label);
    wrap.appendChild(input);
    return wrap;
  }

  function authError() {
    var box = el("div", "error-summary");
    box.id = "authError";
    box.setAttribute("role", "alert");
    box.tabIndex = -1;
    box.hidden = true;
    return box;
  }
  function showAuthError(box, message) {
    if (!box) return;
    box.textContent = message;
    box.hidden = false;
    box.focus();
  }
  function busy(btn, isBusy, label) {
    if (!btn) return;
    btn.disabled = !!isBusy;
    if (isBusy) btn.setAttribute("aria-busy", "true");
    else btn.removeAttribute("aria-busy");
    if (label) btn.textContent = label;
  }

  function renderAuth() {
    clear(authCard);
    var screens = {
      login: renderLogin,
      register: renderRegister,
      verify: renderVerify,
      "login-otp": renderLoginOtp,
      forgot: renderForgot,
      onboarding: renderOnboarding
    };
    (screens[state.authScreen] || renderLogin)();
  }

  /* --- A1 Giriş Yap --- */
  var TERMS_VERSION = "v1.0-2026-12";

  function normalizeUser(res) {
    if (!res) return null;
    return res.user || res;
  }

  function renderLogin() {
    var frag = document.createDocumentFragment();
    frag.appendChild(authHeader("Hesabına giriş yap", "Projelerin ve hesaplamaların hesabında."));
    var errBox = authError();
    frag.appendChild(errBox);

    var form = el("form");
    form.noValidate = true;
    form.appendChild(emailField());
    form.appendChild(passwordField("password", {
      label: "Şifre",
      autocomplete: "current-password",
      forgot: true
    }));

    var submit = el("button", "btn-primary btn-block", "Giriş yap");
    submit.type = "submit";
    form.appendChild(submit);

    form.addEventListener("submit", async function (event) {
      event.preventDefault();
      errBox.hidden = true;
      var email = form.querySelector("#email").value.trim();
      var password = form.querySelector("#password").value;
      if (!email || !password) {
        showAuthError(errBox, "E-posta ve şifre gerekli.");
        return;
      }
      busy(submit, true, "Giriş yapılıyor...");
      try {
        var res = await api.post("/auth/login", { email: email, password: password });
        setOnline(true);
        state.pendingEmail = (res && res.email) || email;
        state.devOtp = (res && res.dev_otp) || "";
        if (res && res.next_step === "verify_email") {
          state.authScreen = "verify";
          state.otpCooldown = 60;
          state.otpAttemptsLeft = null;
          renderAuth();
          startCooldown();
          return;
        }
        if (res && res.next_step === "login_otp") {
          state.challengeToken = res.challenge_token || "";
          state.authScreen = "login-otp";
          state.otpCooldown = 60;
          state.otpAttemptsLeft = null;
          renderAuth();
          startCooldown();
          return;
        }
        state.user = normalizeUser(res);
        afterAuth();
      } catch (err) {
        busy(submit, false, "Giriş yap");
        showAuthError(errBox, err.status === 401 || err.status === 403
          ? "E-posta veya şifre hatalı."
          : handleError(err));
      }
    });
    frag.appendChild(form);

    frag.appendChild(el("div", "divider", "veya"));
    frag.appendChild(googleButton("Google ile Devam Et"));

    var alt = el("p", "auth-alt", "Hesabın yok mu?");
    var signup = el("button", "link-quiet", "Kayıt ol");
    signup.type = "button";
    signup.addEventListener("click", function () {
      state.authScreen = "register";
      state.devOtp = "";
      renderAuth();
    });
    alt.appendChild(signup);
    frag.appendChild(alt);
    authCard.appendChild(frag);
  }

  function googleButton(label) {
    var wrap = document.createDocumentFragment();
    var btn = el("button", "btn-secondary btn-block");
    btn.type = "button";
    btn.setAttribute("aria-label", label);
    var g = el("span");
    g.setAttribute("aria-hidden", "true");
    g.style.fontWeight = "600";
    g.textContent = "G";
    btn.appendChild(g);
    btn.appendChild(document.createTextNode(label));
    var band = el("div", "otp-info");
    band.hidden = true;
    band.style.marginTop = "12px";
    band.setAttribute("role", "status");

    btn.addEventListener("click", async function () {
      band.hidden = true;
      busy(btn, true);
      var startUrl = API_BASE + "/auth/google/start";
      try {
        /* 302 → Google; 503 → JSON hata. Tek istek, sonra tek yönlendirme. */
        var res = await fetch(startUrl, { credentials: "include", redirect: "manual" });
        if (res.type === "opaqueredirect" || (res.status >= 300 && res.status < 400)) {
          window.location.assign(startUrl);
          return;
        }
        var data = null;
        try { data = await res.json(); } catch (e) { data = null; }
        if (res.ok && data && data.auth_url) {
          window.location.assign(data.auth_url);
          return;
        }
        var code = data && data.error && data.error.code;
        if (res.status === 503 || code === "GOOGLE_OAUTH_NOT_CONFIGURED") {
          band.textContent = "Google girişi şu an yapılandırılmamış. E-posta ve şifre ile devam edebilirsin.";
        } else {
          band.textContent = (data && data.error && data.error.message) ||
            "Google girişi şu an kullanılamıyor. E-posta ve şifre ile devam edebilirsin.";
        }
        band.hidden = false;
      } catch (err) {
        band.textContent = "Google girişi şu an kullanılamıyor. E-posta ve şifre ile devam edebilirsin.";
        band.hidden = false;
      } finally {
        busy(btn, false);
      }
    });
    wrap.appendChild(btn);
    wrap.appendChild(band);
    return wrap;
  }

  function renderRegister() {
    var frag = document.createDocumentFragment();
    frag.appendChild(authHeader("Hesap oluştur", "E-posta ve şifre ile başla. Adını sonra soracağız."));
    var errBox = authError();
    frag.appendChild(errBox);

    var form = el("form");
    form.noValidate = true;
    form.appendChild(emailField());
    form.appendChild(passwordField("newPassword", {
      label: "Şifre",
      autocomplete: "new-password",
      placeholder: "En az 8 karakter",
      minlength: 8
    }));

    var termsRow = el("label", "check-row");
    var terms = el("input");
    terms.type = "checkbox";
    terms.id = "termsAccepted";
    terms.required = true;
    termsRow.appendChild(terms);
    var termsText = el("span");
    termsText.appendChild(document.createTextNode("Kullanım Koşulları ve KVKK aydınlatma metnini okudum, kabul ediyorum."));
    termsRow.appendChild(termsText);
    form.appendChild(termsRow);

    var marketingRow = el("label", "check-row");
    marketingRow.style.marginTop = "4px";
    var marketing = el("input");
    marketing.type = "checkbox";
    marketing.id = "marketingOptIn";
    marketingRow.appendChild(marketing);
    marketingRow.appendChild(el("span", null,
      "Duyuru ve kampanya e-postaları almak istiyorum. İsteğe bağlıdır, sonradan kapatabilirim."));
    form.appendChild(marketingRow);

    var submit = el("button", "btn-primary btn-block", "Kayıt ol");
    submit.type = "submit";
    submit.disabled = true;
    form.appendChild(submit);
    terms.addEventListener("change", function () {
      submit.disabled = !terms.checked;
    });

    form.addEventListener("submit", async function (event) {
      event.preventDefault();
      errBox.hidden = true;
      var email = form.querySelector("#email").value.trim();
      var password = form.querySelector("#newPassword").value;
      if (!terms.checked) {
        showAuthError(errBox, "Devam etmek için koşulları onayla.");
        terms.focus();
        return;
      }
      if (!email) { showAuthError(errBox, "Geçerli bir e-posta gir."); return; }
      if (password.length < 8) { showAuthError(errBox, "Şifre en az 8 karakter olmalı."); return; }
      busy(submit, true, "Hesap oluşturuluyor...");
      try {
        var res = await api.post("/auth/register", {
          email: email,
          password: password,
          terms_accepted: true,
          terms_version: TERMS_VERSION,
          email_marketing_opt_in: !!marketing.checked
        });
        state.pendingEmail = (res && res.email) || email;
        state.devOtp = (res && res.dev_otp) || "";
        state.otpCooldown = 60;
        state.otpAttemptsLeft = null;
        state.authScreen = "verify";
        renderAuth();
        startCooldown();
      } catch (err) {
        busy(submit, false, "Kayıt ol");
        showAuthError(errBox, handleError(err));
      }
    });
    frag.appendChild(form);

    frag.appendChild(el("div", "divider", "veya"));
    frag.appendChild(googleButton("Google ile Devam Et"));

    var alt = el("p", "auth-alt", "Hesabın var mı?");
    var login = el("button", "link-quiet", "Giriş yap");
    login.type = "button";
    login.addEventListener("click", function () { state.authScreen = "login"; renderAuth(); });
    alt.appendChild(login);
    frag.appendChild(alt);
    authCard.appendChild(frag);
  }

  /* --- Ortak 6 haneli OTP bileşeni --- */
  var cooldownTimer = null;
  function startCooldown() {
    window.clearInterval(cooldownTimer);
    cooldownTimer = window.setInterval(function () {
      if (state.otpCooldown > 0) state.otpCooldown -= 1;
      var label = document.getElementById("resendLabel");
      var btn = document.getElementById("resendBtn");
      if (label) {
        label.textContent = state.otpCooldown > 0
          ? "Kod " + state.otpCooldown + " sn içinde tekrar gönderilebilir"
          : "Kodu tekrar gönder";
      }
      if (btn) btn.disabled = state.otpCooldown > 0;
      if (state.otpCooldown <= 0) window.clearInterval(cooldownTimer);
    }, 1000);
  }

  function otpScreen(cfg) {
    clear(authCard);
    var frag = document.createDocumentFragment();

    var back = el("button", "btn-quiet");
    back.type = "button";
    back.style.padding = "0";
    back.style.marginBottom = "8px";
    back.appendChild(iconNode("back"));
    back.appendChild(document.createTextNode("Geri"));
    back.addEventListener("click", function () {
      state.devOtp = "";
      state.authScreen = cfg.screen === "forgot" ? "forgot" : "login";
      state.forgotStep = 1;
      renderAuth();
    });
    frag.appendChild(back);
    frag.appendChild(authHeader(cfg.title, cfg.subtitle));
    var errBox = authError();
    frag.appendChild(errBox);

    var form = el("form");
    form.noValidate = true;
    var group = el("div", "otp-group");
    group.setAttribute("role", "group");
    group.setAttribute("aria-label", "6 haneli doğrulama kodu");
    var boxes = [];
    var i;
    for (i = 0; i < 6; i++) {
      var box = el("input", "otp-box");
      box.type = "text";
      box.inputMode = "numeric";
      box.autocomplete = i === 0 ? "one-time-code" : "off";
      box.maxLength = 1;
      box.setAttribute("aria-label", (i + 1) + ". hane");
      box.setAttribute("pattern", "[0-9]");
      group.appendChild(box);
      boxes.push(box);
    }
    form.appendChild(group);

    var attempts = el("p", "otp-attempts");
    attempts.hidden = true;
    form.appendChild(attempts);

    function currentCode() {
      return boxes.map(function (b) { return b.value.replace(/\D/g, ""); }).join("");
    }
    function paintAttempts(left) {
      if (typeof left === "number" && left >= 0) {
        state.otpAttemptsLeft = left;
        attempts.hidden = false;
        attempts.textContent = "Kalan deneme hakkı: " + left;
      }
    }
    function setInvalid(on) {
      boxes.forEach(function (b) {
        if (on) b.setAttribute("aria-invalid", "true");
        else b.removeAttribute("aria-invalid");
      });
    }
    function distribute(raw) {
      var digits = String(raw || "").replace(/\D/g, "").slice(0, 6);
      if (!digits) return;
      for (var k = 0; k < 6; k++) boxes[k].value = digits.charAt(k) || "";
      var focusIndex = Math.min(digits.length, 5);
      boxes[focusIndex].focus();
    }

    boxes.forEach(function (box, index) {
      box.addEventListener("input", function () {
        var digits = box.value.replace(/\D/g, "");
        if (digits.length > 1) {
          distribute(digits);
          return;
        }
        box.value = digits;
        setInvalid(false);
        if (digits && index < 5) boxes[index + 1].focus();
      });
      box.addEventListener("keydown", function (event) {
        if (event.key === "Backspace" && !box.value && index > 0) {
          event.preventDefault();
          boxes[index - 1].value = "";
          boxes[index - 1].focus();
        } else if (event.key === "ArrowLeft" && index > 0) {
          event.preventDefault();
          boxes[index - 1].focus();
        } else if (event.key === "ArrowRight" && index < 5) {
          event.preventDefault();
          boxes[index + 1].focus();
        }
      });
      box.addEventListener("paste", function (event) {
        event.preventDefault();
        var text = (event.clipboardData || window.clipboardData).getData("text");
        distribute(text);
      });
    });

    var submit = el("button", "btn-primary btn-block", cfg.submitLabel || "Doğrula");
    submit.type = "submit";
    submit.style.marginTop = "8px";
    form.appendChild(submit);

    form.addEventListener("submit", async function (event) {
      event.preventDefault();
      errBox.hidden = true;
      setInvalid(false);
      var code = currentCode();
      if (code.length !== 6) {
        showAuthError(errBox, "Kod 6 haneli olmalı.");
        boxes[0].focus();
        return;
      }
      busy(submit, true, "Doğrulanıyor...");
      try {
        await cfg.onVerify(code);
      } catch (err) {
        busy(submit, false, cfg.submitLabel || "Doğrula");
        group.classList.remove("shake");
        void group.offsetWidth;
        group.classList.add("shake");
        setInvalid(true);
        var data = (err && err.data) || {};
        var errObj = data.error || {};
        var det = errObj.details || {};
        var left = det.remaining_attempts;
        if (left === undefined) left = det.attempts_left;
        if (left === undefined) left = errObj.remaining_attempts;
        if (left === undefined) left = errObj.attempts_left;
        if (left === undefined) left = data.remaining_attempts;
        if (left === undefined) left = data.attempts_left;
        if (typeof left === "number") paintAttempts(left);
        if (err.code === "OTP_MAX_ATTEMPTS") {
          errBox.textContent = "Kod geçersiz kaldı, yeni kod isteyin.";
          boxes.forEach(function (b) { b.value = ""; b.disabled = true; });
          submit.disabled = true;
        } else if (err.code === "OTP_EXPIRED") {
          errBox.textContent = "Kodun süresi doldu. Yeni kod isteyin.";
        } else {
          errBox.textContent = handleError(err, "Kod doğrulanamadı.");
        }
        errBox.hidden = false;
        errBox.focus();
      }
    });
    frag.appendChild(form);

    if (state.devOtp) {
      var band = el("div", "dev-band");
      band.setAttribute("role", "status");
      band.appendChild(document.createTextNode("Geliştirme modu: doğrulama kodu "));
      band.appendChild(el("b", null, state.devOtp));
      frag.appendChild(band);
    }

    var resend = el("button", "btn-quiet");
    resend.type = "button";
    resend.id = "resendBtn";
    resend.style.marginTop = "10px";
    var resendLabel = el("span");
    resendLabel.id = "resendLabel";
    resendLabel.textContent = state.otpCooldown > 0
      ? "Kod " + state.otpCooldown + " sn içinde tekrar gönderilebilir"
      : "Kodu tekrar gönder";
    resend.appendChild(resendLabel);
    resend.disabled = state.otpCooldown > 0;
    resend.addEventListener("click", async function () {
      resend.disabled = true;
      try {
        var r = await api.post("/auth/resend-code", {
          email: state.pendingEmail,
          purpose: cfg.purpose
        });
        state.devOtp = (r && r.dev_otp) || state.devOtp;
        state.otpCooldown = 60;
        state.otpAttemptsLeft = null;
        startCooldown();
        toast("Yeni kod gönderildi.");
        renderAuth();
      } catch (err) {
        toast(handleError(err));
        var wait = err && err.data && (err.data.retry_after_seconds ||
          (err.data.error && (err.data.error.retry_after_seconds ||
            (err.data.error.details && err.data.error.details.retry_after_seconds))));
        state.otpCooldown = typeof wait === "number" ? wait : 60;
        startCooldown();
      }
    });
    frag.appendChild(resend);

    var change = el("button", "btn-quiet", "E-postayı değiştir");
    change.type = "button";
    change.addEventListener("click", function () {
      state.authScreen = cfg.screen === "forgot" ? "forgot" : "login";
      state.forgotStep = 1;
      state.devOtp = "";
      renderAuth();
    });
    frag.appendChild(change);

    authCard.appendChild(frag);
    if (state.otpCooldown > 0) startCooldown();
    window.setTimeout(function () { boxes[0].focus(); }, 40);
    paintAttempts(state.otpAttemptsLeft);
  }

  function renderVerify() {
    otpScreen({
      screen: "verify",
      purpose: "register_verify",
      title: "E-postanı doğrula",
      subtitle: "6 haneli kodu " + state.pendingEmail + " adresine gönderdik.",
      submitLabel: "Doğrula ve devam et",
      onVerify: async function (code) {
        var res = await api.post("/auth/verify-email", { email: state.pendingEmail, code: code });
        state.user = normalizeUser(res);
        setOnline(true);
        afterAuth();
      }
    });
  }

  function renderLoginOtp() {
    otpScreen({
      screen: "login-otp",
      purpose: "login_otp",
      title: "Giriş kodunu gir",
      subtitle: "Güvenli giriş için " + state.pendingEmail + " adresine 6 haneli kod gönderdik.",
      submitLabel: "Girişi tamamla",
      onVerify: async function (code) {
        var res = await api.post("/auth/login/verify-otp", {
          challenge_token: state.challengeToken,
          code: code
        });
        state.user = normalizeUser(res);
        setOnline(true);
        afterAuth();
      }
    });
  }

  function renderForgot() {
    var frag = document.createDocumentFragment();

    if (state.forgotStep === 2) {
      renderForgotCode();
      return;
    }
    if (state.forgotStep === 3) {
      frag.appendChild(authHeader("Yeni şifre oluştur", "En az 8 karakter. Kaydettiğinde tüm eski oturumlar kapanır."));
      var errNew = authError();
      frag.appendChild(errNew);
      var formNew = el("form");
      formNew.noValidate = true;
      formNew.appendChild(passwordField("resetPassword", {
        label: "Yeni şifre",
        autocomplete: "new-password",
        placeholder: "En az 8 karakter",
        minlength: 8,
        hint: "En az 8 karakter."
      }));
      formNew.appendChild(passwordField("resetPassword2", {
        label: "Yeni şifre (tekrar)",
        autocomplete: "new-password",
        placeholder: "Aynı şifreyi tekrar gir",
        minlength: 8
      }));
      var save = el("button", "btn-primary btn-block", "Şifreyi kaydet");
      save.type = "submit";
      formNew.appendChild(save);
      formNew.addEventListener("submit", async function (event) {
        event.preventDefault();
        errNew.hidden = true;
        var pw = formNew.querySelector("#resetPassword").value;
        var pw2 = formNew.querySelector("#resetPassword2").value;
        if (pw.length < 8) { showAuthError(errNew, "Şifre en az 8 karakter olmalı."); return; }
        if (pw !== pw2) { showAuthError(errNew, "Şifreler birbiriyle aynı değil."); return; }
        busy(save, true, "Kaydediliyor...");
        try {
          await api.post("/auth/reset-password", {
            reset_token: state.resetToken,
            new_password: pw
          });
          state.forgotStep = 1;
          state.resetToken = "";
          state.devOtp = "";
          state.authScreen = "login";
          renderAuth();
          toast("Şifren güncellendi. Tüm cihazlardaki oturumlar kapatıldı.");
        } catch (err) {
          busy(save, false, "Şifreyi kaydet");
          showAuthError(errNew, handleError(err));
        }
      });
      frag.appendChild(formNew);
      authCard.appendChild(frag);
      return;
    }

    frag.appendChild(authHeader("Şifre sıfırlama", "Kayıtlı e-posta adresine 6 haneli kod gönderelim."));
    var errBox = authError();
    frag.appendChild(errBox);
    var form = el("form");
    form.noValidate = true;
    form.appendChild(emailField());
    var submit = el("button", "btn-primary btn-block", "Sıfırlama kodu gönder");
    submit.type = "submit";
    form.appendChild(submit);
    form.addEventListener("submit", async function (event) {
      event.preventDefault();
      errBox.hidden = true;
      var email = form.querySelector("#email").value.trim();
      if (!email) { showAuthError(errBox, "Geçerli bir e-posta gir."); return; }
      busy(submit, true, "Gönderiliyor...");
      try {
        var res = await api.post("/auth/forgot-password", { email: email });
        state.pendingEmail = email;
        state.devOtp = (res && res.dev_otp) || "";
        state.otpCooldown = 60;
        state.otpAttemptsLeft = null;
        state.forgotStep = 2;
        renderAuth();
        startCooldown();
      } catch (err) {
        busy(submit, false, "Sıfırlama kodu gönder");
        showAuthError(errBox, handleError(err));
      }
    });
    frag.appendChild(form);
    var back = el("button", "btn-quiet", "Giriş ekranına dön");
    back.type = "button";
    back.addEventListener("click", function () { state.authScreen = "login"; state.forgotStep = 1; renderAuth(); });
    frag.appendChild(back);
    authCard.appendChild(frag);
  }

  function renderForgotCode() {
    otpScreen({
      screen: "forgot",
      purpose: "password_reset",
      title: "Sıfırlama kodunu gir",
      subtitle: "Bu e-posta kayıtlıysa " + state.pendingEmail + " adresine 6 haneli kod gönderildi.",
      submitLabel: "Kodu doğrula",
      onVerify: async function (code) {
        var res = await api.post("/auth/forgot-password/verify-code", {
          email: state.pendingEmail,
          code: code
        });
        state.resetToken = (res && res.reset_token) || "";
        state.forgotStep = 3;
        renderAuth();
      }
    });
  }

  function renderOnboarding() {
    var frag = document.createDocumentFragment();
    frag.appendChild(authHeader("Profilini tamamla", "Hesaplamalarına başlamadan önce birkaç bilgiye ihtiyacımız var."));
    var errBox = authError();
    frag.appendChild(errBox);

    var form = el("form");
    form.noValidate = true;

    var nameField = el("div", "field");
    var nameLabel = el("label", null, "İsim Soyisim");
    nameLabel.setAttribute("for", "fullName");
    var nameInput = el("input", "input");
    nameInput.id = "fullName";
    nameInput.type = "text";
    nameInput.autocomplete = "name";
    nameInput.maxLength = 80;
    nameInput.minLength = 2;
    nameInput.placeholder = "Örn. Ayşe Yılmaz";
    nameInput.required = true;
    nameInput.value = (state.user && state.user.full_name) || "";
    add(nameField, nameLabel, nameInput);
    form.appendChild(nameField);

    var usageSet = el("fieldset");
    usageSet.style.border = "0";
    usageSet.style.padding = "0";
    usageSet.style.margin = "0 0 16px";
    var usageLegend = el("legend", "field-label", "Kullanım Tipi");
    usageSet.appendChild(usageLegend);
    var usageGrid = el("div", "chip-grid");
    usageGrid.setAttribute("role", "radiogroup");
    usageGrid.setAttribute("aria-label", "Kullanım tipi");
    var usage = "";
    var usageCards = [];
    [
      { value: "Ticari", desc: "Firma, taahhüt veya ofis işleri" },
      { value: "Bireysel", desc: "Kendi evim için hesaplıyorum" }
    ].forEach(function (opt, index) {
      var card = el("button", "choice-card");
      card.type = "button";
      card.setAttribute("role", "radio");
      card.setAttribute("aria-checked", "false");
      card.tabIndex = index === 0 ? 0 : -1;
      card.setAttribute("data-value", opt.value);
      card.appendChild(el("span", null, opt.value));
      card.appendChild(el("span", null, opt.desc));
      card.addEventListener("click", function () { pickUsage(opt.value); });
      card.addEventListener("keydown", function (event) {
        if (event.key === "ArrowRight" || event.key === "ArrowDown" ||
            event.key === "ArrowLeft" || event.key === "ArrowUp") {
          event.preventDefault();
          var next = (index + 1) % 2;
          pickUsage(next === 0 ? "Ticari" : "Bireysel");
          usageCards[next].focus();
        }
      });
      usageCards.push(card);
      usageGrid.appendChild(card);
    });
    function pickUsage(value) {
      usage = value;
      usageCards.forEach(function (c) {
        c.setAttribute("aria-checked", c.getAttribute("data-value") === value ? "true" : "false");
        c.tabIndex = c.getAttribute("data-value") === value ? 0 : -1;
      });
    }
    usageSet.appendChild(usageGrid);
    form.appendChild(usageSet);

    var group = el("fieldset");
    group.style.border = "0";
    group.style.padding = "0";
    group.style.margin = "0 0 16px";
    var legend = el("legend", "field-label", "Meslek Bilgisi");
    group.appendChild(legend);
    var chipBox = el("div", "chip-grid");
    chipBox.setAttribute("role", "radiogroup");
    chipBox.setAttribute("aria-label", "Meslek grubu");
    var selected = "";
    var chips = [];
    PROFESSIONS.forEach(function (p, i) {
      var chip = el("button", "chip");
      chip.type = "button";
      chip.setAttribute("role", "radio");
      chip.setAttribute("aria-checked", "false");
      chip.tabIndex = i === 0 ? 0 : -1;
      chip.setAttribute("data-value", p);
      var dot = el("span", "dot");
      dot.setAttribute("aria-hidden", "true");
      chip.appendChild(dot);
      chip.appendChild(el("span", null, p));
      chip.addEventListener("click", function () { selectGroup(p); });
      chip.addEventListener("keydown", function (event) {
        var idx = chips.indexOf(chip);
        var next = null;
        if (event.key === "ArrowRight" || event.key === "ArrowDown") next = idx + 1;
        else if (event.key === "ArrowLeft" || event.key === "ArrowUp") next = idx - 1;
        else if (event.key === "Home") next = 0;
        else if (event.key === "End") next = chips.length - 1;
        else if (event.key === " " || event.key === "Enter") {
          event.preventDefault(); selectGroup(p); return;
        } else return;
        event.preventDefault();
        next = (next + chips.length) % chips.length;
        selectGroup(chips[next].getAttribute("data-value"));
        chips[next].focus();
      });
      chips.push(chip);
      chipBox.appendChild(chip);
    });
    function selectGroup(value) {
      selected = value;
      chips.forEach(function (c) {
        var on = c.getAttribute("data-value") === value;
        c.setAttribute("aria-checked", on ? "true" : "false");
        c.tabIndex = on ? 0 : -1;
      });
    }
    group.appendChild(chipBox);
    form.appendChild(group);

    form.appendChild(el("p", "hint", "Firma adı ve MMO sicil no istenmez, saklanmaz."));

    var submit = el("button", "btn-primary btn-block", "Kaydet ve başla");
    submit.type = "submit";
    submit.style.marginTop = "16px";
    form.appendChild(submit);

    form.addEventListener("submit", async function (event) {
      event.preventDefault();
      errBox.hidden = true;
      var fullName = nameInput.value.trim().replace(/\s+/g, " ");
      if (fullName.length < 2 || fullName.length > 80) {
        nameInput.setAttribute("aria-invalid", "true");
        showAuthError(errBox, "İsim soyisim 2 ile 80 karakter arasında olmalı.");
        nameInput.focus();
        return;
      }
      if (!usage) { showAuthError(errBox, "Bir kullanım tipi seç."); return; }
      if (!selected) { showAuthError(errBox, "Bir meslek grubu seç."); return; }
      nameInput.removeAttribute("aria-invalid");
      busy(submit, true, "Kaydediliyor...");
      try {
        var res = await api.put("/profile", {
          full_name: fullName,
          usage_type: usage,
          profession_group: selected
        });
        state.user = normalizeUser(res) || state.user;
        if (state.user) state.user.onboarding_completed = true;
        afterAuth();
      } catch (err) {
        busy(submit, false, "Kaydet ve başla");
        showAuthError(errBox, handleError(err));
      }
    });

    frag.appendChild(form);
    authCard.appendChild(frag);
  }
  function afterAuth() {
    state.user = normalizeUser(state.user);
    if (state.user && state.user.theme_preference) {
      applyTheme(state.user.theme_preference, false);
    }
    if (!state.user || state.user.onboarding_completed === false ||
        state.user.onboarding_completed === 0) {
      state.authScreen = "onboarding";
      showAuth();
      return;
    }
    showApp();
    state.tab = "home";
    state.screen = "home";
    render();
    loadProjects();
    loadRefs();
    loadNotifications();
  }

  /* ------------------------------------------------------------------ */
  /* Tema                                                               */
  /* ------------------------------------------------------------------ */
  var themeMedia = null;
  function themePref() {
    return document.documentElement.getAttribute("data-theme-pref") || "system";
  }
  function applyTheme(pref, persist) {
    if (["light", "dark", "system"].indexOf(pref) < 0) pref = "system";
    var dark = pref === "dark" ||
      (pref === "system" && window.matchMedia("(prefers-color-scheme: dark)").matches);
    document.documentElement.setAttribute("data-theme", dark ? "dark" : "light");
    document.documentElement.setAttribute("data-theme-pref", pref);
    if (persist) {
      try { localStorage.setItem("ik_theme", pref); } catch (e) { /* depolama kapalı */ }
    }
  }
  function setTheme(pref) {
    applyTheme(pref, true);
    if (state.user) {
      state.user.theme_preference = pref;
      api.patch("/profile/preferences", { theme_preference: pref }).catch(function (err) {
        toast(handleError(err));
      });
    }
    if (state.screen === "settings") render();
    else renderAppbar();
  }
  function initTheme() {
    applyTheme(themePref(), false);
    themeMedia = window.matchMedia("(prefers-color-scheme: dark)");
    var onChange = function () {
      if (themePref() === "system") applyTheme("system", false);
    };
    if (themeMedia.addEventListener) themeMedia.addEventListener("change", onChange);
    else if (themeMedia.addListener) themeMedia.addListener(onChange);
  }

  /* ------------------------------------------------------------------ */
  /* Kabuk                                                              */
  /* ------------------------------------------------------------------ */
  function renderAppbar() {
    clear(appbar);
    var rootScreens = ["home", "tools", "guide", "profile"];
    if (rootScreens.indexOf(state.screen) < 0) {
      var back = el("button", "iconbtn");
      back.type = "button";
      back.setAttribute("aria-label", "Geri");
      back.appendChild(iconNode("back"));
      back.addEventListener("click", function () { goBack(); });
      appbar.appendChild(back);
    } else {
      var mark = el("span", "mark");
      mark.setAttribute("aria-hidden", "true");
      mark.appendChild(iconNode("brand"));
      appbar.appendChild(mark);
    }

    var brand = el("div", "wordmark");
    brand.appendChild(el("div", "name", "Isı Kaybı"));
    brand.appendChild(el("div", "std", screenStd()));
    appbar.appendChild(brand);

    var bell = el("button", "iconbtn");
    bell.type = "button";
    bell.setAttribute("data-focus-id", "notifications");
    bell.setAttribute("aria-label", "Bildirimler" +
      (state.notifications.unread ? ", " + state.notifications.unread + " okunmamış" : ""));
    bell.appendChild(iconNode("bell"));
    if (state.notifications.unread > 0) {
      var badge = el("span", "bell-badge", state.notifications.unread > 9 ? "9+" : String(state.notifications.unread));
      badge.setAttribute("aria-hidden", "true");
      bell.appendChild(badge);
    }
    bell.addEventListener("click", openNotifications);
    appbar.appendChild(bell);

    var user = state.user || {};
    var av = el("button", "avatar");
    av.type = "button";
    av.setAttribute("data-focus-id", "profile");
    av.textContent = initials(user.full_name || user.email || "?");
    av.setAttribute("aria-label", "Profil ve ayarlar");
    av.addEventListener("click", function () { go("profile"); });
    appbar.appendChild(av);
    renderCriticalBanner();
  }

  function screenStd() {
    if (state.screen === "tool" && state.tool) {
      var t = TOOLS.filter(function (x) { return x.key === state.tool; })[0];
      return t ? t.std : "TS 825 / TS 2164";
    }
    if (state.screen === "calc") return "Yeni hesap · " + (state.wizard ? "Adım " + state.wizard.step : "");
    return "TS 825 / TS 2164";
  }

  function setNavActive() {
    var tabs = tabbar.querySelectorAll(".tab");
    Array.prototype.forEach.call(tabs, function (t) {
      if (t.getAttribute("data-nav") === state.tab) t.setAttribute("aria-current", "page");
      else t.removeAttribute("aria-current");
    });
  }

  function render() {
    renderAppbar();
    setNavActive();
    clear(view);
    var node;
    switch (state.screen) {
      case "calc": node = renderWizard(); break;
      case "tools": node = renderTools(); break;
      case "tool": node = renderTool(); break;
      case "guide": node = renderGuide(); break;
      case "settings": node = renderSettings(); break;
      case "profile": node = renderProfile(); break;
      case "profile-info": node = renderProfileInfo(); break;
      case "admin": node = renderAdmin(); break;
      case "detail": node = renderDetail(); break;
      default: node = renderHome();
    }
    view.appendChild(node);
    try { view.focus({ preventScroll: true }); } catch (e) { view.focus(); }
  }

  function go(screen, opts) {
    opts = opts || {};
    state.screen = screen;
    if (screen === "home") state.tab = "home";
    else if (screen === "tools" || screen === "tool") state.tab = "tools";
    else if (screen === "guide") state.tab = "guide";
    else if (screen === "settings" || screen === "profile" ||
             screen === "profile-info" || screen === "admin") state.tab = "profile";
    else if (screen === "calc" || screen === "detail") state.tab = "home";
    render();
    announce(opts.announce || (view.querySelector("h1") ? view.querySelector("h1").textContent : ""));
    view.scrollTop = 0;
    window.scrollTo(0, 0);
  }

  function goBack() {
    if (state.screen === "calc" && state.wizard && state.wizard.step > 1) {
      state.wizard.step -= 1;
      render();
      return;
    }
    if (state.screen === "tool") { go("tools"); return; }
    if (state.screen === "detail") { go("home"); return; }
    if (state.screen === "profile-info" || state.screen === "settings" || state.screen === "admin") {
      go("profile");
      return;
    }
    go("home");
  }

  tabbar.addEventListener("click", function (event) {
    var btn = event.target.closest("[data-nav]");
    if (!btn) return;
    go(btn.getAttribute("data-nav"));
  });

  async function loadProjects() {
    state.projectsError = false;
    try {
      var res = await api.get("/projects");
      state.projects = Array.isArray(res) ? res : (res.items || res.projects || []);
      state.projectsLoaded = true;
      setOnline(true);
      if (state.screen === "home") render();
    } catch (err) {
      state.projectsLoaded = true;
      if (err.status === 401) { sessionLost(); return; }
      state.projectsError = true;
      setOnline(false, "Projeler yüklenemedi. Bağlantı gelince yeniden denenecek.");
      if (state.screen === "home") render();
    }
  }

  async function loadRefs() {
    if (state.refsLoaded) return;
    try {
      var res = await Promise.all([api.get("/reference/locations"), api.get("/reference/materials")]);
      state.locations = Array.isArray(res[0]) ? res[0] : (res[0].locations || []);
      state.materials = Array.isArray(res[1]) ? res[1] : (res[1].materials || []);
      state.refsLoaded = true;
    } catch (err) {
      if (err.status === 401) sessionLost();
    }
  }
  function sessionLost() {
    state.user = null;
    state.screen = "home";
    state.authScreen = "login";
    showAuth();
    toast("Oturum sona erdi. Yeniden giriş yapın.");
  }

  /* ------------------------------------------------------------------ */
  /* U1 Ana ekran                                                       */
  /* ------------------------------------------------------------------ */
  function technicalDrawing() {
    var wrap = el("div", "empty-draw");
    wrap.setAttribute("aria-hidden", "true");
    wrap.innerHTML =
      '<svg viewBox="0 0 320 132" fill="none" role="img">' +
      '<g stroke="var(--color-border-strong)" stroke-width="1.2">' +
      '<rect x="40" y="16" width="104" height="86" rx="4"/>' +
      '<path d="M52 26v66M64 26v66M76 26v66M88 26v66M100 26v66M112 26v66M124 26v66" stroke-width="0.8" opacity="0.5"/>' +
      '<path d="M46 16v-7M46 9h-7"/><path d="M138 16v-7M138 9h7"/>' +
      '<rect x="132" y="9" width="6" height="6" fill="var(--color-accent)" stroke="none"/>' +
      '</g>' +
      '<g stroke="var(--color-text-muted)" stroke-width="0.9">' +
      '<path d="M40 112h104M40 108v8M144 108v8"/>' +
      '</g>' +
      '<text x="92" y="124" font-family="var(--font-sans)" font-size="8" fill="var(--color-text-muted)" text-anchor="middle" style="font-variant-numeric:tabular-nums">W 1000</text>' +
      '<g stroke="var(--color-text-muted)" stroke-width="0.9"><path d="M160 16v86M156 16h8M156 102h8"/></g>' +
      '<text x="168" y="60" font-family="var(--font-sans)" font-size="8" fill="var(--color-text-muted)" style="font-variant-numeric:tabular-nums">H 600</text>' +
      '<g><rect x="228" y="70" width="60" height="28" stroke="var(--color-text-muted)" stroke-width="0.9"/>' +
      '<line x1="228" y1="84" x2="288" y2="84" stroke="var(--color-text-muted)" stroke-width="0.9"/>' +
      '<text x="258" y="80" font-family="var(--font-sans)" font-size="7.5" fill="var(--color-text-primary)" text-anchor="middle">TS 2164</text>' +
      '<text x="258" y="93" font-family="var(--font-sans)" font-size="7.5" fill="var(--color-text-muted)" text-anchor="middle">tip 22</text></g>' +
      '<line x1="144" y1="102" x2="228" y2="84" stroke="var(--color-text-muted)" stroke-width="0.6" stroke-dasharray="2 3"/>' +
      '</svg>';
    return wrap;
  }

  function disclaimerBox(text) {
    var box = el("div", "disclaimer", text || DISCLAIMER);
    box.setAttribute("role", "note");
    return box;
  }

  /* ------------------------------------------------------------------ */
  /* Araçlar                                                            */
  /* ------------------------------------------------------------------ */
  function toolGrid(list) {
    var grid = el("div", "tools");
    list.forEach(function (t) {
      var b = el("button", "tool");
      b.type = "button";
      var ic = el("span", "ticon");
      ic.setAttribute("aria-hidden", "true");
      ic.appendChild(iconNode(t.icon));
      b.appendChild(ic);
      var txt = el("span");
      txt.appendChild(el("span", "tname", t.name));
      txt.appendChild(el("span", "tstd", t.std));
      b.appendChild(txt);
      b.addEventListener("click", function () { openTool(t.key); });
      grid.appendChild(b);
    });
    return grid;
  }

  function renderTools() {
    var frag = document.createDocumentFragment();
    var head = el("div", "page-head");
    head.appendChild(el("div", "kicker", "Araçlar"));
    head.appendChild(el("h1", null, "Hızlı mühendislik araçları"));
    head.appendChild(el("p", "sub", "Her araç Rust motorunda çalışır; sonuç ön hesaplamadır."));
    frag.appendChild(head);
    frag.appendChild(toolGrid(TOOLS));
    frag.appendChild(disclaimerBox());
    return frag;
  }

  function toolDefaults(key) {
    switch (key) {
      case "radiator":
        return { heat_loss_W: 1850, radiator_type: "22PKKP", height_mm: 600, q_ref_W_per_m: 1740, ref_dt_c: 50, supply_temp_c: 70, return_temp_c: 55, room_temp_c: 20 };
      case "pipe":
        return { load_kW: 15, delta_T_c: 15, pipe_material: "PPR", max_velocity_m_s: 0.8 };
      case "pressure-pump":
        return { heat_load_kW: 30, delta_T_c: 15, pipe_material: "steel", pipe_inner_mm: 25, length_m: 40, sum_zeta: 5, supply_temp_c: 70, return_temp_c: 55, critical_head_mSS: 6 };
      case "ufh":
        return { area_m2: 120, spacing_cm: 15, pipe_spec: "16x2", max_loop_length_m: 90 };
      case "heat-pump":
        return { building_loss_kW: 12, climate_zone: 3, flow_temp_c: 45 };
      case "natural-gas":
        return { input_mode: "power", power_kW: 24, flow_rate_Nm3_h: 3.2, equivalent_length_m: 18, pipe_inner_mm: 21.6, operating_pressure_mbar: 21 };
      case "boiler":
        return { total_heat_loss_kcal_h: 18500, safety_factor: 0.1, dhw_load_kW: 4 };
      case "u-value":
        return {
          heat_flow_direction: "horizontal",
          layers: [
            { name: "İç sıva", lambda_W_mK: 0.87, thickness_cm: 2 },
            { name: "Tuğla duvar", lambda_W_mK: 0.45, thickness_cm: 19 },
            { name: "EPS yalıtım", lambda_W_mK: 0.04, thickness_cm: 5 },
            { name: "Dış sıva", lambda_W_mK: 1.4, thickness_cm: 2 }
          ]
        };
      default:
        return {};
    }
  }

  function openTool(key) {
    state.tool = key;
    state.toolInputs = toolDefaults(key);
    state.toolResult = null;
    state.toolBusy = false;
    go("tool");
  }

  function toolMeta(key) {
    return TOOLS.filter(function (t) { return t.key === key; })[0] || TOOLS[0];
  }

  function renderTool() {
    var key = state.tool || "radiator";
    var meta = toolMeta(key);
    var frag = document.createDocumentFragment();
    var head = el("div", "page-head");
    head.appendChild(el("div", "kicker", "Araç"));
    head.appendChild(el("h1", null, meta.name));
    head.appendChild(el("p", "sub", meta.std));
    frag.appendChild(head);

    frag.appendChild(toolResultBox(key));

    var card = el("div", "card card-pad");
    card.appendChild(el("div", "kicker", "Girişler"));
    card.appendChild(toolForm(key));
    var run = el("button", "btn-primary", state.toolBusy ? "Hesaplanıyor..." : "Hesapla");
    run.type = "button";
    run.style.marginTop = "14px";
    run.disabled = state.toolBusy;
    if (state.toolBusy) run.setAttribute("aria-busy", "true");
    run.addEventListener("click", function () { runTool(); });
    card.appendChild(run);
    frag.appendChild(card);
    frag.appendChild(disclaimerBox());
    return frag;
  }

  function numberInput(key, label, unit, opts) {
    opts = opts || {};
    var wrap = el("div", "field");
    var lab = el("label", null, label);
    var id = "in-" + key;
    lab.setAttribute("for", id);
    if (unit) {
      var u = el("span", "hint");
      u.style.display = "inline";
      u.style.marginLeft = "6px";
      u.textContent = unit;
      lab.appendChild(u);
    }
    var input = el("input", "input");
    input.id = id;
    input.type = "number";
    input.inputMode = "decimal";
    input.step = opts.step || "any";
    if (opts.min !== undefined) input.min = opts.min;
    if (opts.max !== undefined) input.max = opts.max;
    input.value = state.toolInputs[key];
    input.addEventListener("input", function () {
      state.toolInputs[key] = input.value;
    });
    wrap.appendChild(lab);
    wrap.appendChild(input);
    return wrap;
  }
  function selectInput(key, label, options) {
    var wrap = el("div", "field");
    var lab = el("label", null, label);
    var id = "in-" + key;
    lab.setAttribute("for", id);
    var sel = el("select", "select");
    sel.id = id;
    options.forEach(function (o) {
      var opt = el("option", null, o.label);
      opt.value = o.value;
      if (String(state.toolInputs[key]) === String(o.value)) opt.selected = true;
      sel.appendChild(opt);
    });
    sel.addEventListener("change", function () {
      state.toolInputs[key] = sel.value;
      if (key === "pipe_material") {
        state.toolInputs.pipe_inner_mm = sel.value === "ppr" ? 20 : 25;
        render();
      }
    });
    wrap.appendChild(lab);
    wrap.appendChild(sel);
    return wrap;
  }

  function toolForm(key) {
    var wrap = el("div");
    if (key === "radiator") {
      wrap.appendChild(numberInput("heat_loss_W", "Mahal ısı kaybı", "W"));
      wrap.appendChild(selectInput("radiator_type", "Radyatör tipi", [
        { value: "11PK", label: "11 PK" },
        { value: "22PKKP", label: "22 PKKP" },
        { value: "33PKKPKP", label: "33 PKKPKP" }
      ]));
      wrap.appendChild(numberInput("height_mm", "Yükseklik", "mm"));
      wrap.appendChild(numberInput("q_ref_W_per_m", "Referans ısıl güç", "W/m"));
      wrap.appendChild(numberInput("supply_temp_c", "Gidiş", "°C"));
      wrap.appendChild(numberInput("return_temp_c", "Dönüş", "°C"));
      wrap.appendChild(numberInput("room_temp_c", "Mahal", "°C"));
      return wrap;
    }
    if (key === "pipe") {
      wrap.appendChild(numberInput("load_kW", "Isı yükü", "kW"));
      wrap.appendChild(numberInput("delta_T_c", "Sıcaklık farkı", "°C"));
      wrap.appendChild(selectInput("pipe_material", "Boru malzemesi", [
        { value: "PPR", label: "PPR" },
        { value: "steel", label: "Çelik" },
        { value: "copper", label: "Bakır" }
      ]));
      wrap.appendChild(numberInput("max_velocity_m_s", "Azami hız", "m/s", { step: 0.1 }));
      return wrap;
    }
    if (key === "pressure-pump") {
      wrap.appendChild(numberInput("heat_load_kW", "Isı yükü", "kW"));
      wrap.appendChild(numberInput("delta_T_c", "Sıcaklık farkı", "°C"));
      wrap.appendChild(selectInput("pipe_material", "Boru malzemesi", [
        { value: "steel", label: "Çelik" },
        { value: "ppr", label: "PPR" }
      ]));
      wrap.appendChild(numberInput("pipe_inner_mm", "İç çap", "mm"));
      wrap.appendChild(numberInput("length_m", "Kritik devre uzunluğu", "m"));
      wrap.appendChild(numberInput("sum_zeta", "Yerel kayıp katsayısı Σζ", ""));
      wrap.appendChild(numberInput("supply_temp_c", "Gidiş", "°C"));
      wrap.appendChild(numberInput("return_temp_c", "Dönüş", "°C"));
      wrap.appendChild(numberInput("critical_head_mSS", "Kritik basınç", "mSS"));
      return wrap;
    }
    if (key === "ufh") {
      wrap.appendChild(numberInput("area_m2", "Alan", "m²"));
      wrap.appendChild(selectInput("spacing_cm", "Boru aralığı", [
        { value: "10", label: "10 cm" },
        { value: "15", label: "15 cm" },
        { value: "20", label: "20 cm" }
      ]));
      wrap.appendChild(selectInput("pipe_spec", "Boru", [
        { value: "16x2", label: "16 × 2 mm" },
        { value: "17x2", label: "17 × 2 mm" },
        { value: "20x2", label: "20 × 2 mm" }
      ]));
      wrap.appendChild(numberInput("max_loop_length_m", "Azami devre uzunluğu", "m"));
      return wrap;
    }
    if (key === "heat-pump") {
      wrap.appendChild(numberInput("building_loss_kW", "Bina ısı kaybı", "kW"));
      wrap.appendChild(selectInput("climate_zone", "İklim bölgesi", [
        { value: "1", label: "1. bölge" },
        { value: "2", label: "2. bölge" },
        { value: "3", label: "3. bölge" },
        { value: "4", label: "4. bölge" }
      ]));
      wrap.appendChild(numberInput("flow_temp_c", "Gidiş sıcaklığı", "°C"));
      return wrap;
    }
    if (key === "natural-gas") {
      wrap.appendChild(selectInput("input_mode", "Girdi türü", [
        { value: "power", label: "Cihaz gücü (kW)" },
        { value: "flow", label: "Debi (Nm³/h)" }
      ]));
      wrap.appendChild(numberInput("power_kW", "Cihaz gücü", "kW"));
      wrap.appendChild(numberInput("flow_rate_Nm3_h", "Debi", "Nm³/h"));
      wrap.appendChild(numberInput("equivalent_length_m", "Eşdeğer uzunluk", "m"));
      wrap.appendChild(numberInput("pipe_inner_mm", "İç çap", "mm"));
      wrap.appendChild(numberInput("operating_pressure_mbar", "İşletme basıncı", "mbar"));
      return wrap;
    }
    if (key === "boiler") {
      wrap.appendChild(numberInput("total_heat_loss_kcal_h", "Toplam ısı kaybı", "kcal/h"));
      wrap.appendChild(numberInput("safety_factor", "Emniyet katsayısı", "0–1", { step: 0.05, min: 0, max: 1 }));
      wrap.appendChild(numberInput("dhw_load_kW", "Sıcak su yükü", "kW"));
      return wrap;
    }
    if (key === "u-value") {
      var dirWrap = el("div", "field");
      var dirLabel = el("label", null, "Isı akış yönü");
      var dirSel = el("select", "select");
      ["horizontal", "vertical"].forEach(function (d) {
        var o = el("option", null, d === "horizontal" ? "Yatay" : "Dikey");
        o.value = d;
        if (state.toolInputs.heat_flow_direction === d) o.selected = true;
        dirSel.appendChild(o);
      });
      dirSel.addEventListener("change", function () { state.toolInputs.heat_flow_direction = dirSel.value; });
      add(dirWrap, dirLabel, dirSel);
      wrap.appendChild(dirWrap);

      var listBox = el("div");
      wrap.appendChild(listBox);
      function renderLayers() {
        clear(listBox);
        state.toolInputs.layers.forEach(function (layer, i) {
          var row = el("div", "card-pad");
          row.style.border = "1px solid var(--hairline)";
          row.style.borderRadius = "10px";
          row.style.marginTop = "8px";
          row.style.padding = "10px 12px";
          var top = el("div", "field-top");
          top.appendChild(el("span", null, (i + 1) + ". " + (layer.name || "Katman")));
          var rm = el("button", "btn-quiet", "Kaldır");
          rm.type = "button";
          rm.addEventListener("click", function () {
            if (state.toolInputs.layers.length <= 1) return;
            state.toolInputs.layers.splice(i, 1);
            renderLayers();
          });
          top.appendChild(rm);
          row.appendChild(top);

          var thick = el("div", "field");
          thick.style.marginBottom = "0";
          thick.style.marginTop = "8px";
          var tl = el("label", null, "Kalınlık (cm)");
          var ti = el("input", "input");
          ti.type = "number";
          ti.step = "0.5";
          ti.inputMode = "decimal";
          ti.value = layer.thickness_cm;
          ti.addEventListener("input", function () { layer.thickness_cm = ti.value; });
          add(thick, tl, ti);
          row.appendChild(thick);
          listBox.appendChild(row);
        });

        var addBtn = el("button", "btn-secondary btn-block", "Malzeme ekle");
        addBtn.type = "button";
        addBtn.style.marginTop = "10px";
        addBtn.appendChild(iconNode("plus"));
        addBtn.addEventListener("click", function () {
          openMaterialSheet(function (m) {
            state.toolInputs.layers.push({
              name: m.name,
              lambda_W_mK: m.lambda_W_mK,
              thickness_cm: 5
            });
            renderLayers();
          });
        });
        listBox.appendChild(addBtn);
      }
      renderLayers();
      return wrap;
    }
    return wrap;
  }

  /* Sözleşme: alanlar Rust `deny_unknown_fields` yapılarıyla birebir aynıdır.
     Türetilmiş değerler (mm→m, kW→W) burada dönüştürülür; motor yalnız SI bekler. */
  function toolPayload(key) {
    var i = state.toolInputs;
    function n(k) { return num(i[k]); }
    if (key === "radiator") {
      var rad = {
        heat_loss_W: n("heat_loss_W"), radiator_type: i.radiator_type, height_mm: n("height_mm"),
        ref_dt_c: n("ref_dt_c"),
        supply_temp_c: n("supply_temp_c"), return_temp_c: n("return_temp_c"), room_temp_c: n("room_temp_c")
      };
      if (n("q_ref_W_per_m") > 0) rad.q_ref_w_per_m = n("q_ref_W_per_m");
      return rad;
    }
    if (key === "pipe") {
      return { load_kW: n("load_kW"), delta_T_c: n("delta_T_c"), pipe_material: i.pipe_material, max_velocity_m_s: n("max_velocity_m_s") };
    }
    if (key === "pressure-pump") {
      return {
        heat_load_W: n("heat_load_kW") * 1000,
        delta_T_c: n("delta_T_c"),
        inner_diameter_m: n("pipe_inner_mm") / 1000,
        length_m: n("length_m"),
        sum_zeta: n("sum_zeta"),
        supply_temp_c: n("supply_temp_c"),
        return_temp_c: n("return_temp_c"),
        critical_head_mSS: n("critical_head_mSS")
      };
    }
    if (key === "ufh") {
      return { area_m2: n("area_m2"), spacing_cm: n("spacing_cm"), pipe_spec: i.pipe_spec, max_loop_length_m: n("max_loop_length_m") };
    }
    if (key === "heat-pump") {
      return { building_loss_kW: n("building_loss_kW"), climate_zone: n("climate_zone"), flow_temp_c: n("flow_temp_c") };
    }
    if (key === "natural-gas") {
      var ng = {
        inner_diameter_mm: n("pipe_inner_mm"),
        equivalent_length_m: n("equivalent_length_m"),
        operating_pressure_mbar: n("operating_pressure_mbar")
      };
      if (i.input_mode === "power") ng.power_kW = n("power_kW");
      else ng.flow_rate_Nm3_h = n("flow_rate_Nm3_h");
      return ng;
    }
    if (key === "boiler") {
      return { total_heat_loss_kcal_h: n("total_heat_loss_kcal_h"), safety_factor: n("safety_factor"), dhw_load_kW: n("dhw_load_kW") };
    }
    if (key === "u-value") {
      return uValuePayload(i.heat_flow_direction, i.layers);
    }
    return {};
  }

  /* U değeri katmanları: yalnız thickness_m ve lambda_kcal_mhC gider.
     λ[W/mK] → λ[kcal/mh°C] = × 0.859845 (eski hatalı çarpan kullanılmaz). */
  function uValuePayload(direction, layers) {
    return {
      heat_flow_direction: direction,
      layers: (layers || []).map(function (l) {
        return {
          thickness_m: num(l.thickness_cm) / 100,
          lambda_kcal_mhC: Number(l.lambda_W_mK) * 0.859845
        };
      })
    };
  }

  async function runTool() {
    var key = state.tool;
    state.toolBusy = true;
    state.toolResult = null;
    render();
    try {
      var res = await api.post("/calc/tool", { tool: key, payload: toolPayload(key) });
      state.toolResult = res.result || res;
      setOnline(true);
    } catch (err) {
      toast(handleError(err));
    } finally {
      state.toolBusy = false;
      render();
    }
  }

  function toolResultBox(key) {
    if (state.toolBusy) {
      var sk = el("div", "card skeleton-card");
      sk.setAttribute("aria-busy", "true");
      add(sk, el("div", "skeleton w40"), el("div", "skeleton w60"), el("div", "skeleton tall"));
      return sk;
    }
    if (!state.toolResult) {
      var empty = el("div", "card card-pad");
      empty.appendChild(el("div", "kicker", "Sonuç"));
      empty.appendChild(el("p", "hint", "Değerleri girip Hesapla'ya basın. Sonuç yalnızca Rust motorundan gelir."));
      return empty;
    }
    var r = state.toolResult;
    var spec = toolSpec(key, r);
    var box = el("div", "result-box");
    box.appendChild(el("div", "rkicker", spec.kicker));
    var val = el("div", "rval");
    val.appendChild(document.createTextNode(spec.value));
    if (spec.unit) val.appendChild(el("small", null, spec.unit));
    box.appendChild(val);

    if (spec.badges && spec.badges.length) {
      var badges = el("div", "rbadges");
      spec.badges.forEach(function (b) {
        badges.appendChild(el("span", "badge " + b.kind, b.text));
      });
      box.appendChild(badges);
    }
    if (spec.metrics && spec.metrics.length) {
      var sub = el("div", "rsub");
      spec.metrics.forEach(function (m) {
        var s = el("span", null, m[0] + ": ");
        s.appendChild(el("b", null, m[1]));
        sub.appendChild(s);
      });
      box.appendChild(sub);
    }
    var frag = document.createDocumentFragment();
    frag.appendChild(box);
    if (spec.rows && spec.rows.length) {
      var card = el("div", "card card-pad");
      card.style.marginTop = "12px";
      spec.rows.forEach(function (row) { card.appendChild(kv(row[0], row[1])); });
      frag.appendChild(card);
    }
    return frag;
  }

  function kv(k, v) {
    var row = el("div", "kv");
    row.appendChild(el("span", "k", k));
    row.appendChild(el("span", "v", v));
    return row;
  }

  function pick(primary) {
    var cur = primary;
    for (var i = 1; i < arguments.length; i++) {
      var arg = arguments[i];
      if (typeof arg === "string") {
        if (cur && cur[arg] !== undefined && cur[arg] !== null) return cur[arg];
      } else if (arg && typeof arg === "object") {
        cur = arg;
      }
    }
    return undefined;
  }

  function toolSpec(key, r) {
    if (key === "radiator") {
      return {
        kicker: "Radyatör boyu",
        value: fmt(pick(r, r, "total_length_mm"), 0), unit: "mm",
        metrics: [
          ["Parça", (pick(r, r, "piece_count") || 1) + " × " + fmt(pick(r, r, "piece_length_mm"), 0) + " mm"],
          ["Kurulu güç", fmt(pick(r, r, "installed_capacity_W"), 0) + " W"]
        ],
        rows: [
          ["Rejim ısıl gücü", fmt(pick(r, r, "q_regime_W_per_m"), 0) + " W/m"],
          ["Düzeltme katsayısı", fmt(pick(r, r, "correction_factor"), 3)]
        ]
      };
    }
    if (key === "pipe") {
      var vOk = pick(r, r, "velocity_ok");
      return {
        kicker: "Seçilen boru",
        value: pick(r, r, "selected_nominal") || "—", unit: "",
        badges: [{
          kind: vOk ? "ok" : "warn",
          text: (vOk ? "Hız uygun" : "Hız sınırı") + " · " + fmt(pick(r, r, "velocity_m_s"), 2) + " m/s"
        }],
        metrics: [["Debi", fmt(pick(r, r, "flow_rate_l_h", r, "flow_rate_L_h"), 0) + " L/h"]],
        rows: [
          ["İç çap", fmt(pick(r, r, "selected_inner_diameter_mm"), 1) + " mm"],
          ["Sınır", fmt(pick(r, r, "max_velocity_m_s"), 2) + " m/s"]
        ]
      };
    }
    if (key === "pressure-pump") {
      var p = pick(r, r, "pressure") || {};
      var pump = pick(r, r, "pump") || {};
      var v = Number(pick(p, p, "velocity_m_s"));
      var vOk2 = isFinite(v) && v > 0 && v <= 0.8;
      var length = num(state.toolInputs.length_m);
      var dpF = Number(pick(p, p, "dp_friction_Pa"));
      var perM = isFinite(length) && length > 0 && isFinite(dpF) ? dpF / length : NaN;
      var rOk = isFinite(perM) && perM >= 60 && perM <= 150;
      return {
        kicker: "Önerilen pompa basması",
        value: fmt(pick(pump, pump, "recommended_pump_head_mSS"), 1), unit: "mSS",
        badges: [
          { kind: vOk2 ? "ok" : "warn", text: (vOk2 ? "Hız uygun" : "Hız sınırı") + " · " + fmt(v, 2) + " m/s (≤ 0,80)" },
          { kind: rOk ? "ok" : "warn", text: (rOk ? "Sürtünme uygun" : "Sürtünme sınırı") + " · " + fmt(perM, 0) + " Pa/m (60–150)" }
        ],
        metrics: [
          ["Debi", fmt(pick(pump, pump, "pump_flow_m3_h"), 2) + " m³/h"],
          ["ΔP toplam", fmt(pick(p, p, "dp_total_Pa"), 0) + " Pa"]
        ],
        rows: [
          ["Sürtünme", fmt(dpF, 0) + " Pa"],
          ["Yerel direnç", fmt(pick(p, p, "dp_local_Pa"), 0) + " Pa"],
          ["Rejim", regimeLabel(pick(p, p, "flow_regime"))],
          ["Reynolds", fmt(pick(p, p, "reynolds"), 0)]
        ]
      };
    }
    if (key === "ufh") {
      return {
        kicker: "Toplam boru",
        value: fmt(pick(r, r, "total_pipe_length_m"), 0), unit: "m",
        metrics: [["Devre", fmtInt(pick(r, r, "loop_count"))]],
        rows: [
          ["Ortalama devre", fmt(pick(r, r, "avg_loop_length_m"), 1) + " m"],
          ["Kollektör ağzı", fmtInt(pick(r, r, "manifold_ports"))],
          ["Boru", pick(r, r, "pipe_spec") || "—"]
        ]
      };
    }
    if (key === "heat-pump") {
      return {
        kicker: "Önerilen ısı pompası",
        value: fmt(pick(r, r, "recommended_standard_kW"), 0), unit: "kW",
        metrics: [
          ["Gerekli", fmt(pick(r, r, "required_capacity_kW"), 2) + " kW"],
          ["COP", fmt(pick(r, r, "cop_min"), 1) + " – " + fmt(pick(r, r, "cop_max"), 1)]
        ],
        rows: [["Bivalent kontrol", pick(r, r, "bivalent_check_required") ? "Gerekli" : "Gerekli değil"]]
      };
    }
    if (key === "natural-gas") {
      var status = pick(r, r, "status");
      var gasOk = status === "uygun";
      return {
        kicker: "Hat basınç düşümü",
        value: fmt(pick(r, r, "dp_mbar"), 2), unit: "mbar",
        badges: [{ kind: gasOk ? "ok" : "warn", text: gasLabel(status) }],
        metrics: [["Hız", fmt(pick(r, r, "velocity_m_s"), 2) + " m/s"]],
        rows: [
          ["Basınç sınırı", "≤ " + fmt(pick(r, r, "max_dp_mbar"), 1) + " mbar"],
          ["Hız sınırı", "≤ " + fmt(pick(r, r, "max_velocity_m_s"), 1) + " m/s"]
        ]
      };
    }
    if (key === "boiler") {
      return {
        kicker: "Önerilen kapasite",
        value: fmt(pick(r, r, "recommended_standard_kW"), 0), unit: "kW",
        metrics: [["Gerekli", fmt(pick(r, r, "required_capacity_kW"), 2) + " kW"]],
        rows: [
          ["Toplam ısı kaybı", fmt(pick(r, r, "total_heat_loss_kW"), 2) + " kW"],
          ["Kcal/h", fmt(pick(r, r, "required_capacity_kcal_h"), 0)]
        ]
      };
    }
    if (key === "u-value") {
      var u = Number(pick(r, r, "U_W_m2K"));
      return {
        kicker: "Isı geçiş katsayısı",
        value: fmt(u, 2), unit: "W/m²K",
        badges: [{
          kind: isFinite(u) && u <= 0.48 ? "ok" : "warn",
          text: isFinite(u) && u <= 0.48 ? "3. bölge sınırı altında" : "3. bölge sınırı üstünde"
        }],
        metrics: [["K", fmt(pick(r, r, "K_kcal_m2hC"), 3) + " kcal/m²h°C"]],
        rows: [["Toplam R", fmt(pick(r, r, "R_total_m2hC_kcal"), 3) + " m²h°C/kcal"]]
      };
    }
    return { kicker: "Sonuç", value: "—", metrics: [], rows: [] };
  }

  function regimeLabel(v) {
    return { zero: "Durgun", laminar: "Laminer", transitional: "Geçiş", turbulent: "Türbülanslı" }[v] || v || "—";
  }
  function gasLabel(v) {
    return {
      uygun: "Uygun",
      basinc_kaybi_asimi: "Basınç aşımı",
      hiz_asimi: "Hız aşımı",
      basinc_ve_hiz_asimi: "Basınç ve hız aşımı"
    }[v] || v || "—";
  }

  /* ------------------------------------------------------------------ */
  /* Alt sayfalar                                                       */
  /* ------------------------------------------------------------------ */
  var sheetOpener = null;
  var sheetOpenerId = null;
  function openSheet(opts) {
    clear(sheetRoot);
    sheetOpener = document.activeElement;
    sheetOpenerId = sheetOpener && sheetOpener.getAttribute
      ? sheetOpener.getAttribute("data-focus-id") : null;
    var overlay = el("div", "overlay");
    var backdrop = el("div", "backdrop");
    var sheet = el("div", "sheet");
    sheet.setAttribute("role", "dialog");
    sheet.setAttribute("aria-modal", "true");
    sheet.setAttribute("aria-label", opts.title);
    sheet.tabIndex = -1;

    var grab = el("div", "sheet-grab");
    grab.setAttribute("aria-hidden", "true");
    var head = el("div", "sheet-head");
    head.appendChild(el("h2", null, opts.title));
    if (opts.headerAction) head.appendChild(opts.headerAction);
    var close = el("button", "sheet-close");
    close.type = "button";
    close.setAttribute("aria-label", "Kapat");
    close.appendChild(iconNode("close"));
    close.addEventListener("click", closeSheet);
    head.appendChild(close);
    add(sheet, grab, head);

    if (opts.tools) {
      var tools = el("div", "sheet-tools");
      tools.appendChild(opts.tools);
      sheet.appendChild(tools);
    }
    var body = el("div", "sheet-list");
    body.appendChild(opts.body);
    sheet.appendChild(body);
    if (opts.footer) {
      var foot = el("div", "sheet-foot");
      foot.appendChild(opts.footer);
      sheet.appendChild(foot);
    }

    backdrop.addEventListener("click", closeSheet);
    add(overlay, backdrop, sheet);
    sheetRoot.appendChild(overlay);

    /* Arka planı klavye ve ekran okuyucudan çıkar. */
    var appRoot = document.getElementById("appRoot");
    var authRoot = document.getElementById("authRoot");
    if (appRoot) appRoot.inert = true;
    if (authRoot) authRoot.inert = true;

    function focusables() {
      var sel = 'a[href],button:not([disabled]),input:not([disabled]),select:not([disabled]),textarea:not([disabled]),[tabindex]:not([tabindex="-1"])';
      return Array.prototype.filter.call(sheet.querySelectorAll(sel), function (n) {
        return n.offsetParent !== null;
      });
    }
    sheet.addEventListener("keydown", function (event) {
      if (event.key !== "Tab") return;
      var f = focusables();
      if (!f.length) { event.preventDefault(); sheet.focus(); return; }
      var first = f[0], last = f[f.length - 1];
      var inside = sheet.contains(document.activeElement);
      if (event.shiftKey && (!inside || document.activeElement === first)) {
        event.preventDefault(); last.focus();
      } else if (!event.shiftKey && (!inside || document.activeElement === last)) {
        event.preventDefault(); first.focus();
      }
    });

    window.setTimeout(function () {
      var f = sheet.querySelector("input, button");
      (f || sheet).focus();
    }, 30);
    return sheet;
  }
  function closeSheet() {
    var opener = sheetOpener;
    var openerId = sheetOpenerId;
    sheetOpener = null;
    sheetOpenerId = null;
    clear(sheetRoot);
    var appRoot = document.getElementById("appRoot");
    var authRoot = document.getElementById("authRoot");
    if (appRoot) appRoot.inert = false;
    if (authRoot) authRoot.inert = false;
    var target = null;
    if (opener && typeof opener.focus === "function" && document.contains(opener)) target = opener;
    else if (openerId) target = document.querySelector('[data-focus-id="' + openerId + '"]');
    if (!target) target = document.querySelector("#appRoot .tabbar .tab[aria-current='page']");
    if (!target) target = document.getElementById("view");
    if (target && typeof target.focus === "function") {
      try { target.focus({ preventScroll: true }); } catch (err) { /* odaklanamıyorsa sessiz geç */ }
    }
  }
  document.addEventListener("keydown", function (event) {
    if (event.key !== "Escape") return;
    if (sheetRoot.firstChild) closeSheet();
  });

  function openMaterialSheet(onPick) {
    var search = el("input", "search-input");
    search.type = "search";
    search.placeholder = "Malzeme adı ara";
    search.setAttribute("aria-label", "Malzeme ara");
    var list = el("div");

    function paint() {
      clear(list);
      var q = lower(search.value).trim();
      var rows = state.materials.filter(function (m) {
        return !q || lower(m.name).indexOf(q) >= 0;
      }).slice(0, 60);
      if (!rows.length) {
        list.appendChild(el("div", "empty", state.materials.length ? "Eşleşen malzeme yok." : "Malzeme listesi yüklenemedi."));
        return;
      }
      rows.forEach(function (m) {
        var b = el("button", "mrow");
        b.type = "button";
        var mid = el("span", "m-mid");
        mid.appendChild(el("span", "m-name", m.name));
        var meta = [m.category, m.density_kg_m3 ? fmt(m.density_kg_m3, 0) + " kg/m³" : ""].filter(Boolean).join(" · ");
        mid.appendChild(el("span", "m-meta", meta || "TS 825 Ek-1"));
        b.appendChild(mid);
        b.appendChild(el("span", "m-lambda", "λ " + fmt(m.lambda_W_mK, 3)));
        b.addEventListener("click", function () {
          closeSheet();
          onPick(m);
        });
        list.appendChild(b);
      });
    }
    search.addEventListener("input", debounce(paint, 150));
    paint();
    openSheet({ title: "Malzeme seç", tools: search, body: list });
  }

  function locationLabel(loc) {
    var parts = [loc.name, loc.province].filter(Boolean);
    return parts.join(", ");
  }

  function openLocationSheet(onPick) {
    var search = el("input", "search-input");
    search.type = "search";
    search.placeholder = "İl veya ilçe ara";
    search.setAttribute("aria-label", "İl veya ilçe ara");
    var list = el("div");

    function paint() {
      clear(list);
      var q = lower(search.value).trim();
      var rows = state.locations.filter(function (l) {
        if (!q) return true;
        return lower(locationLabel(l)).indexOf(q) >= 0;
      }).slice(0, 80);
      if (!state.locations.length) {
        list.appendChild(el("div", "empty", "Yerleşim listesi yüklenemedi."));
        return;
      }
      if (!rows.length) {
        list.appendChild(el("div", "empty", "Eşleşen yerleşim yok."));
        return;
      }
      rows.forEach(function (l) {
        var b = el("button", "zrow");
        b.type = "button";
        var mid = el("span", "z-mid");
        mid.appendChild(el("span", "zr-city", titleCase(l.name)));
        var sub = [l.province ? titleCase(l.province) : "", l.is_flagged ? "Doğrulama gerekli" : "", l.windy_region ? "Rüzgarlı bölge" : ""].filter(Boolean).join(" · ");
        mid.appendChild(el("span", "zr-zone", sub || "TS 825 Ek-2"));
        b.appendChild(mid);
        if (l.windy_region) b.appendChild(el("span", "tag", "R"));
        if (l.is_flagged === true) {
          /* Sessiz ham değer yasak: ham değer üstü çizili, önerilen değer altında. */
          var right = el("span", "zr-temp zr-temp-flag");
          right.style.display = "flex";
          right.style.flexDirection = "column";
          right.style.alignItems = "flex-end";
          right.style.gap = "2px";
          right.style.flex = "none";
          var raw = el("span", null, fmt(l.design_temp_c, 1) + " °C (ham)");
          raw.style.color = "var(--color-text-muted)";
          raw.style.textDecoration = "line-through";
          raw.style.fontSize = "11px";
          raw.style.fontVariantNumeric = "tabular-nums";
          var suggested = (l.suggested_temp_c !== undefined && l.suggested_temp_c !== null)
            ? l.suggested_temp_c : l.design_temp_c;
          var sug = el("span", null, "önerilen " + fmt(suggested, 1) + " °C");
          sug.style.color = "var(--color-warn-text)";
          sug.style.fontSize = "12px";
          sug.style.fontWeight = "600";
          sug.style.fontVariantNumeric = "tabular-nums";
          add(right, raw, sug);
          b.appendChild(right);
        } else {
          b.appendChild(el("span", "zr-temp", fmt(l.design_temp_c, 1) + " °C"));
        }
        b.addEventListener("click", function () {
          closeSheet();
          onPick(l);
        });
        list.appendChild(b);
      });
      if (state.locations.length > 80) {
        var more = el("div", "empty", "İlk 80 sonuç gösteriliyor. Aramayı daraltın.");
        list.appendChild(more);
      }
    }
    search.addEventListener("input", debounce(paint, 160));
    paint();
    openSheet({ title: "Yerleşim seç", tools: search, body: list });
  }

  /* ------------------------------------------------------------------ */
  /* U2 Sihirbaz                                                        */
  /* ------------------------------------------------------------------ */
  function startWizard() {
    state.wizard = {
      step: 1,
      name: "",
      location: null,
      confirmedFlag: false,
      overrideTemp: "",
      projectId: null,
      rooms: [],
      draft: {
        name: "Salon", temp: 22, area: 24, height: 2.8,
        grossWall: 22, windowArea: 4, orientation: "K",
        wallU: 0.48, windowU: 1.8
      },
      summary: null,
      error: null
    };
    go("calc", { announce: "Yeni hesap" });
  }
  function markAutosaved() {
    state.autosaveAt = new Date().toLocaleTimeString("tr-TR", { hour: "2-digit", minute: "2-digit" });
  }
  function touchDraft(w) {
    if (!w || !w.projectId) return;
    api.patch("/projects/" + w.projectId, { name: String(w.name || "").trim() })
      .then(function () { markAutosaved(); })
      .catch(function () { /* taslak kaydı bir sonraki adımda yeniden denenir */ });
  }

  function stepBar(step) {
    var wrap = el("div", "steps");
    [["Konum", 1], ["Mahaller", 2], ["Sonuç", 3]].forEach(function (s) {
      var item = el("div", "st" + (s[1] < step ? " done" : ""));
      if (s[1] === step) item.setAttribute("aria-current", "step");
      item.appendChild(el("span", "num", s[1] < step ? "✓" : String(s[1])));
      item.appendChild(el("span", null, s[0]));
      wrap.appendChild(item);
    });
    return wrap;
  }

  function renderWizard() {
    var w = state.wizard;
    if (!w) { startWizard(); return el("div"); }
    var frag = document.createDocumentFragment();
    var grid = el("div", "home-grid");
    var left = el("div", "home-col");
    var right = el("div", "home-col sticky-aside");

    var head = el("div", "page-head");
    head.appendChild(el("div", "kicker", "Yeni hesap"));
    head.appendChild(el("h1", null, w.step === 1 ? "Proje ve konum" : w.step === 2 ? "Mahal ve yapı elemanları" : "Sonuç ve rapor"));
    left.appendChild(head);
    left.appendChild(stepBar(w.step));
    if (w.step > 1) {
      var save = el("p", "autosave", state.autosaveAt
        ? "Taslak otomatik kaydedildi · " + state.autosaveAt
        : "Taslak otomatik kaydedilir");
      left.appendChild(save);
    }

    if (w.step === 1) left.appendChild(wizardStep1());
    else if (w.step === 2) left.appendChild(wizardStep2());
    else left.appendChild(wizardStep3());

    right.appendChild(wizardSummaryAside(w));
    right.appendChild(disclaimerBox());
    grid.appendChild(left);
    grid.appendChild(right);
    frag.appendChild(grid);
    return frag;
  }

  /* Masaüstünde sağ sütunda yapışkan kalan hesap özeti. */
  function wizardSummaryAside(w) {
    var card = el("div", "card card-pad summary-aside");
    card.appendChild(el("div", "kicker", "Hesap özeti"));
    card.appendChild(kv("Proje", w.name ? w.name : "Adlandırılmadı"));
    card.appendChild(kv("Yerleşim", w.location ? titleCase(w.location.name) : "Seçilmedi"));
    if (w.location) {
      var t = w.location.is_flagged && isFinite(num(w.overrideTemp))
        ? num(w.overrideTemp) : Number(w.location.design_temp_c);
      card.appendChild(kv("Tasarım sıcaklığı", fmt(t, 1) + " °C"));
      card.appendChild(kv("Rüzgarlı bölge", effectiveWindy(w.location) ? "Evet" : "Hayır"));
    }
    card.appendChild(kv("Mahal", String(w.rooms ? w.rooms.length : 0)));
    if (w.summary) {
      card.appendChild(kv("Toplam ısı kaybı", fmt(resultTotalW(w.summary), 0) + " W"));
    }
    return card;
  }

  function wizardStep1() {
    var w = state.wizard;
    var card = el("div", "card card-pad");
    var errBox = el("div", "error-summary");
    errBox.setAttribute("role", "alert");
    errBox.tabIndex = -1;
    errBox.hidden = true;
    if (w.error) { errBox.textContent = w.error; errBox.hidden = false; }
    card.appendChild(errBox);

    var nameField = el("div", "field");
    var nameLabel = el("label", null, "Proje adı");
    nameLabel.setAttribute("for", "projectName");
    var nameInput = el("input", "input");
    nameInput.id = "projectName";
    nameInput.type = "text";
    nameInput.maxLength = 80;
    nameInput.placeholder = "Örn. Yılmaz apartmanı · 3. kat";
    nameInput.value = w.name;
    nameInput.addEventListener("input", function () { w.name = nameInput.value; });
    add(nameField, nameLabel, nameInput);
    card.appendChild(nameField);

    var locField = el("div", "field");
    var locLabel = el("label", null, "İl / ilçe");
    locField.appendChild(locLabel);

    var locTempText = "";
    if (w.location) {
      var shownTemp = w.location.is_flagged && w.confirmedFlag && isFinite(num(w.overrideTemp))
        ? num(w.overrideTemp) : Number(w.location.design_temp_c);
      locTempText = fmt(shownTemp, 1) + " °C";
      if (w.location.is_flagged && w.confirmedFlag) locTempText += " · onaylı";
    }

    var locBtn = el("button", "btn-secondary btn-block loc-btn");
    locBtn.type = "button";
    var locMain = el("span", "loc-main");
    locMain.appendChild(el("span", "loc-name", w.location
      ? titleCase(w.location.name) + (w.location.province ? " · " + titleCase(w.location.province) : "")
      : "Yerleşim seç (548 ilçe)"));
    if (w.location) {
      locMain.appendChild(el("span", "loc-temp", locTempText));
    }
    locBtn.appendChild(locMain);
    var locChev = el("span", "loc-chev");
    locChev.setAttribute("aria-hidden", "true");
    locChev.textContent = "›";
    locBtn.appendChild(locChev);
    locBtn.addEventListener("click", function () {
      openLocationSheet(function (loc) {
        w.location = loc;
        w.confirmedFlag = false;
        w.overrideTemp = "";
        render();
      });
    });
    locField.appendChild(locBtn);
    if (w.location) {
      var meta = [w.location.is_flagged ? (effectiveWindy(w.location) ? "Rüzgarlı bölge (R)" : "Rüzgarlı değil") : (w.location.windy_region ? "Rüzgarlı bölge (R)" : ""), "TS 825 Ek-2"].filter(Boolean).join(" · ");
      locField.appendChild(el("p", "hint", meta));
    }
    card.appendChild(locField);

    if (w.location && w.location.is_flagged) {
      card.appendChild(flagPanel(w));
    }

    var go2 = el("button", "btn-primary btn-block", "Devam et");
    go2.type = "button";
    go2.style.marginTop = "16px";
    go2.addEventListener("click", function () { submitStep1(w, errBox); });
    card.appendChild(go2);
    return card;
  }

  function effectiveWindy(loc) {
    if (!loc) return false;
    return (loc.suggested_windy_region !== null && loc.suggested_windy_region !== undefined)
      ? !!loc.suggested_windy_region : !!loc.windy_region;
  }

  function flagPanel(w) {
    var loc = w.location;
    var panel = el("div", "flag-panel");
    panel.setAttribute("role", "alert");
    panel.appendChild(el("h3", null, "Kaynak tablo doğrulaması gerekli"));
    panel.appendChild(el("div", "fp-place", titleCase(loc.name) + (loc.province ? " (" + titleCase(loc.province) + ")" : "")));
    panel.appendChild(kv("Kaynak Ek-2 ham değeri", fmt(loc.design_temp_c, 1) + " °C"));
    if (loc.suggested_temp_c !== undefined && loc.suggested_temp_c !== null) {
      panel.appendChild(kv("Önerilen standart değer", fmt(loc.suggested_temp_c, 1) + " °C"));
    }
    panel.appendChild(el("p", "fp-reason", loc.flag_reason ||
      "Bu kayıt standart sıcaklık adımına uymuyor. Değeri mühendis olarak doğrulayın."));

    var row = el("div", "btn-row");
    var useSuggested = el("button", "chip", "Önerilen değeri kullan");
    useSuggested.type = "button";
    useSuggested.addEventListener("click", function () {
      w.overrideTemp = String(loc.suggested_temp_c !== undefined && loc.suggested_temp_c !== null
        ? loc.suggested_temp_c : loc.design_temp_c);
      w.confirmedFlag = true;
      render();
    });
    row.appendChild(useSuggested);

    if (COASTAL_DISTRICTS[loc.name] || (loc.alternative_temp_c !== null && loc.alternative_temp_c !== undefined)) {
      var coastal = el("button", "chip", "Kıyı seçeneği (0 °C)");
      coastal.type = "button";
      coastal.addEventListener("click", function () {
        w.overrideTemp = "0";
        w.confirmedFlag = true;
        render();
      });
      row.appendChild(coastal);
    }
    panel.appendChild(row);

    var man = el("div", "field");
    man.style.marginTop = "12px";
    man.style.marginBottom = "0";
    var lab = el("label", null, "Manuel onay sıcaklığı (°C)");
    var input = el("input", "input");
    input.type = "number";
    input.step = "1";
    input.inputMode = "decimal";
    input.placeholder = "Örn. -9";
    input.value = w.overrideTemp;
    input.addEventListener("input", function () { w.overrideTemp = input.value; w.confirmedFlag = false; });
    add(man, lab, input);
    panel.appendChild(man);

    var confirm = el("button", "btn-secondary btn-block", w.confirmedFlag ? "Değer onaylandı: " + fmt(num(w.overrideTemp), 1) + " °C" : "Manuel değeri onayla");
    confirm.type = "button";
    confirm.style.marginTop = "10px";
    confirm.addEventListener("click", function () {
      var t = num(w.overrideTemp);
      if (!isFinite(t) || t < -35 || t > 10) {
        toast("Sıcaklık -35 ile +10 °C arasında olmalı.");
        return;
      }
      w.confirmedFlag = true;
      render();
    });
    panel.appendChild(confirm);

    if (w.confirmedFlag && isFinite(num(w.overrideTemp))) {
      var saved = el("p", "fp-save");
      saved.setAttribute("role", "status");
      saved.textContent = "Kaydedilecek: " + fmt(num(w.overrideTemp), 1) + " °C · " +
        (effectiveWindy(loc) ? "Rüzgarlı" : "Rüzgarlı değil");
      panel.appendChild(saved);
    }
    return panel;
  }

  async function submitStep1(w, errBox) {
    w.error = null;
    errBox.hidden = true;
    if (!w.name.trim()) {
      w.error = "Proje adı gerekli.";
      errBox.textContent = w.error; errBox.hidden = false; errBox.focus();
      return;
    }
    if (!w.location) {
      w.error = "İl veya ilçe seçin.";
      errBox.textContent = w.error; errBox.hidden = false; errBox.focus();
      return;
    }
    if (w.location.is_flagged && !w.confirmedFlag) {
      w.error = "Şüpheli ilçe kaydı için sıcaklığı onaylamadan devam edilemez.";
      errBox.textContent = w.error; errBox.hidden = false; errBox.focus();
      return;
    }
    var designTemp = w.location.is_flagged ? num(w.overrideTemp) : Number(w.location.design_temp_c);
    /* Şüpheli ilçede önerilen rüzgarlı bölge kullanılır; ham değer ezmesin. */
    var windy = w.location.is_flagged ? effectiveWindy(w.location) : !!w.location.windy_region;
    var payload = {
      name: w.name.trim(),
      settlement_name: w.location.name,
      province: w.location.province || null,
      district: w.location.district || null,
      design_temp_c: designTemp,
      windy_region: windy,
      operation_mode: 3,
      regime: state.settings.regime,
      unit: state.settings.unit
    };
    if (w.location.is_flagged) {
      payload.settlement_override_note = "Mühendis onayı: " + fmt(designTemp, 1) + " °C (ham " +
        fmt(w.location.design_temp_c, 1) + " °C)";
    }
    try {
      var res = await api.post("/projects", payload);
      w.projectId = res.id || (res.project && res.project.id);
      w.project = res.project || res;
      w.step = 2;
      view.scrollTop = 0;
      markAutosaved();
      touchDraft(w);
      render();
    } catch (err) {
      w.error = handleError(err);
      errBox.textContent = w.error;
      errBox.hidden = false;
      errBox.focus();
    }
  }

  function wizardStep2() {
    var w = state.wizard;
    var frag = document.createDocumentFragment();

    var card = el("div", "card card-pad");
    card.appendChild(el("div", "kicker", "Hızlı mahal"));
    var chips = el("div", "chips");
    chips.style.marginTop = "8px";
    ROOM_PRESETS.forEach(function (p) {
      var active = w.draft.name === p.name;
      var chip = el("button", "chip", p.name + " (" + p.temp + " °C)");
      chip.type = "button";
      chip.setAttribute("aria-pressed", active ? "true" : "false");
      chip.addEventListener("click", function () {
        w.draft.name = p.name;
        w.draft.temp = p.temp;
        render();
      });
      chips.appendChild(chip);
    });
    card.appendChild(chips);

    card.appendChild(el("div", "kicker", "Mahal ölçüleri")).style.marginTop = "16px";

    function inField(label, key, unit, step, text) {
      var f = el("div", "field");
      var lab = el("label", null, label);
      var input = el("input", "input");
      input.type = text ? "text" : "number";
      if (text) {
        input.maxLength = 40;
        input.autocomplete = "off";
      } else {
        input.inputMode = "decimal";
        input.step = step || "any";
      }
      if (unit) {
        var u = el("span", "hint");
        u.textContent = " " + unit;
        u.style.display = "inline";
        lab.appendChild(u);
      }
      input.value = w.draft[key];
      input.addEventListener("input", function () {
        w.draft[key] = input.value;
        if (key === "grossWall" || key === "windowArea") updateNetHint();
      });
      add(f, lab, input);
      return f;
    }
    card.appendChild(inField("Mahal adı", "name", "", "any", true));
    card.appendChild(inField("Mahal sıcaklığı", "temp", "°C", "1"));
    card.appendChild(inField("Taban alanı", "area", "m²", "0.1"));
    card.appendChild(inField("Kat yüksekliği", "height", "m", "0.1"));
    card.appendChild(inField("Brüt dış duvar alanı", "grossWall", "m²", "0.1"));
    card.appendChild(inField("Pencere / kapı alanı", "windowArea", "m²", "0.1"));

    var netHint = el("p", "hint");
    netHint.style.marginTop = "-6px";
    netHint.style.marginBottom = "12px";
    card.appendChild(netHint);
    function updateNetHint() {
      var net = num(w.draft.grossWall) - num(w.draft.windowArea);
      if (!isFinite(net)) { netHint.textContent = ""; return; }
      if (net <= 0) {
        netHint.textContent = "Net duvar alanı " + fmt(net, 2) + " m². Pencere alanı brüt duvardan küçük olmalı.";
        netHint.style.color = "var(--warn)";
      } else {
        netHint.textContent = "Net duvar alanı " + fmt(net, 2) + " m².";
        netHint.style.color = "var(--muted)";
      }
    }
    updateNetHint();

    var orField = el("div", "field");
    var orLabel = el("label", null, "Yön");
    var orSel = el("select", "select");
    ORIENTATIONS.forEach(function (o) {
      var opt = el("option", null, o);
      opt.value = o;
      if (w.draft.orientation === o) opt.selected = true;
      orSel.appendChild(opt);
    });
    orSel.addEventListener("change", function () { w.draft.orientation = orSel.value; });
    add(orField, orLabel, orSel);
    card.appendChild(orField);

    card.appendChild(inField("Duvar U değeri", "wallU", "W/m²K", "0.01"));
    card.appendChild(inField("Pencere U değeri", "windowU", "W/m²K", "0.01"));

    var matBtn = el("button", "btn-secondary btn-block", "Malzemeden U hesapla");
    matBtn.type = "button";
    matBtn.addEventListener("click", openULayerSheet);
    card.appendChild(matBtn);

    var addBtn = el("button", "btn-primary btn-block", state.calcBusy ? "Hesaplanıyor..." : "Mahal ekle ve hesapla");
    addBtn.type = "button";
    addBtn.style.marginTop = "14px";
    addBtn.disabled = state.calcBusy;
    if (state.calcBusy) addBtn.setAttribute("aria-busy", "true");
    addBtn.addEventListener("click", addRoom);
    card.appendChild(addBtn);
    frag.appendChild(summaryStrip(w));
    frag.appendChild(card);

    if (w.rooms && w.rooms.length) {
      var sect = el("div", "sect");
      sect.appendChild(el("h2", null, "Eklenen mahaller"));
      frag.appendChild(sect);
      var list = el("div", "plist");
      w.rooms.forEach(function (r) {
        var row = el("div", "prow");
        var mid = el("span", "p-mid");
        mid.appendChild(el("span", "p-name", r.name));
        mid.appendChild(el("span", "p-meta",
          fmt(r.area_m2, 1) + " m² · " + fmt(r.indoor_temp_c, 0) + " °C"));
        row.appendChild(mid);
        var del = el("button", "btn-quiet", "Sil");
        del.type = "button";
        del.setAttribute("aria-label", r.name + " mahallini sil");
        del.addEventListener("click", function () { deleteRoom(r.id); });
        row.appendChild(del);
        list.appendChild(row);
      });
      frag.appendChild(list);
    }

    var next = el("button", "btn-primary btn-block", "Sonuçlara geç");
    next.type = "button";
    next.style.marginTop = "12px";
    next.disabled = !(w.rooms && w.rooms.length);
    next.addEventListener("click", function () {
      if (!w.rooms.length) { toast("Önce en az bir mahal ekleyin."); return; }
      w.step = 3;
      view.scrollTop = 0;
      render();
    });
    frag.appendChild(next);
    return frag;
  }

  function summaryStrip(w) {
    var strip = el("div", "sticky-summary");
    if (!w.summary) {
      strip.appendChild(el("span", "lbl", "Canlı özet"));
      strip.appendChild(el("span", "val", "Mahal ekleyin"));
      return strip;
    }
    var totalW = resultTotalW(w.summary);
    var rad = resultRadiatorMm(w.summary);
    var a = el("div");
    a.appendChild(el("div", "lbl", "Toplam ısı kaybı"));
    a.appendChild(el("div", "val", fmt(totalW / 1000, 2) + " kW"));
    strip.appendChild(a);
    strip.appendChild(el("span", "sep"));
    var b = el("div");
    b.appendChild(el("div", "lbl", "Önerilen radyatör"));
    b.appendChild(el("div", "val", rad ? fmt(rad, 0) + " mm" : "—"));
    strip.appendChild(b);
    return strip;
  }

  function resultTotalW(r) {
    if (!r) return 0;
    var v = pick(r, r, "total_heat_load_w", "total_Qh_W", "total_heat_loss_W", "totalQhW");
    if (v !== undefined) return Number(v) || 0;
    if (Array.isArray(r.rooms)) {
      return r.rooms.reduce(function (sum, room) {
        var q = pick(room, room, "Qh_W", "heat_loss_w", "heat_loss_W", "qh_w");
        return sum + (Number(q) || 0);
      }, 0);
    }
    return 0;
  }
  function resultRadiatorMm(r) {
    if (!r) return 0;
    if (Array.isArray(r.rooms)) {
      var total = 0;
      r.rooms.forEach(function (room) {
        var rad = room.radiator || room;
        var len = pick(rad, rad, "total_length_mm", "length_mm");
        if (len) total += Number(len);
      });
      if (total) return total;
    }
    var direct = pick(r, r, "radiator_total_length_mm");
    return direct ? Number(direct) : 0;
  }

  async function addRoom() {
    var w = state.wizard;
    var d = w.draft;
    var gross = num(d.grossWall);
    var win = num(d.windowArea) || 0;
    var net = gross - win;
    if (!String(d.name || "").trim()) { toast("Mahal adı gerekli."); return; }
    if (!isFinite(gross) || gross <= 0) { toast("Brüt duvar alanı 0'dan büyük olmalı."); return; }
    if (!isFinite(net) || net <= 0) { toast("Net duvar alanı 0 veya negatif olamaz."); return; }
    state.calcBusy = true;
    render();
    try {
      var roomRes = await api.post("/projects/" + w.projectId + "/rooms", {
        name: String(d.name).trim(),
        floor_no: 1,
        indoor_temp_c: num(d.temp),
        area_m2: num(d.area),
        height_m: num(d.height),
        orientation: d.orientation
      });
      var roomId = roomRes.id || (roomRes.room && roomRes.room.id);
      var wallU = num(d.wallU);
      var extTemp = w.location.is_flagged ? num(w.overrideTemp) : Number(w.location.design_temp_c);
      await api.post("/projects/" + w.projectId + "/rooms/" + roomId + "/elements", {
        symbol: "DD",
        orientation: d.orientation,
        gross_area_m2: gross,
        deducted_area_m2: win,
        u_w_m2k: wallU,
        k_kcal_m2h_c: wallU * 0.859845,
        adjacent_temp_c: extTemp
      });
      if (win > 0) {
        var windowU = num(d.windowU);
        await api.post("/projects/" + w.projectId + "/rooms/" + roomId + "/elements", {
          symbol: "ÇCP",
          orientation: d.orientation,
          gross_area_m2: win,
          deducted_area_m2: 0,
          u_w_m2k: windowU,
          k_kcal_m2h_c: windowU * 0.859845,
          adjacent_temp_c: extTemp
        });
      }
      var calc = await api.post("/projects/" + w.projectId + "/calculate", {});
      w.summary = calc.result || calc.snapshot || calc;
      w.rooms.push({
        id: roomId, name: String(d.name).trim(), area_m2: num(d.area), indoor_temp_c: num(d.temp)
      });
      setOnline(true);
      markAutosaved();
      touchDraft(w);
      toast("Mahal eklendi ve hesaplandı.");
    } catch (err) {
      toast(handleError(err));
    } finally {
      state.calcBusy = false;
      render();
    }
  }

  async function deleteRoom(roomId) {
    var w = state.wizard;
    try {
      await api.del("/projects/" + w.projectId + "/rooms/" + roomId);
      w.rooms = w.rooms.filter(function (r) { return r.id !== roomId; });
      if (w.rooms.length) {
        var calc = await api.post("/projects/" + w.projectId + "/calculate", {});
        w.summary = calc.result || calc.snapshot || calc;
      } else {
        w.summary = null;
      }
      render();
    } catch (err) {
      toast(handleError(err));
    }
  }

  function openULayerSheet() {
    var layers = [
      { name: "İç sıva", lambda_W_mK: 0.87, thickness_cm: 2 },
      { name: "Tuğla duvar", lambda_W_mK: 0.45, thickness_cm: 19 },
      { name: "EPS yalıtım", lambda_W_mK: 0.04, thickness_cm: 5 },
      { name: "Dış sıva", lambda_W_mK: 1.4, thickness_cm: 2 }
    ];
    function paint(sheetBody) {
      clear(sheetBody);
      layers.forEach(function (layer, i) {
        var row = el("div", "card-pad");
        row.style.padding = "10px 8px";
        row.style.borderBottom = "1px solid var(--hairline)";
        var top = el("div", "field-top");
        top.appendChild(el("span", null, (i + 1) + ". " + layer.name));
        var rm = el("button", "btn-quiet", "Kaldır");
        rm.type = "button";
        rm.addEventListener("click", function () {
          if (layers.length <= 1) return;
          layers.splice(i, 1);
          paint(sheetBody);
        });
        top.appendChild(rm);
        row.appendChild(top);
        var f = el("div", "field");
        f.style.margin = "8px 0 0";
        var lab = el("label", null, "Kalınlık (cm)");
        var inp = el("input", "input");
        inp.type = "number";
        inp.step = "0.5";
        inp.inputMode = "decimal";
        inp.value = layer.thickness_cm;
        inp.addEventListener("input", function () { layer.thickness_cm = inp.value; });
        add(f, lab, inp);
        row.appendChild(f);
        sheetBody.appendChild(row);
      });
      var addBtn = el("button", "btn-secondary btn-block", "Malzeme ekle");
      addBtn.type = "button";
      addBtn.style.margin = "10px 0 0";
      addBtn.appendChild(iconNode("plus"));
      addBtn.addEventListener("click", function () {
        openMaterialSheet(function (m) {
          layers.push({ name: m.name, lambda_W_mK: m.lambda_W_mK, thickness_cm: 5 });
          var body = document.querySelector(".sheet-list");
          if (body) paint(body);
        });
      });
      sheetBody.appendChild(addBtn);
    }

    var body = el("div");
    paint(body);
    var footer = el("div");
    var apply = el("button", "btn-primary btn-block", "U değerini uygula");
    apply.type = "button";
    footer.appendChild(apply);
    apply.addEventListener("click", async function () {
      apply.disabled = true;
      apply.textContent = "Hesaplanıyor...";
      try {
        var res = await api.post("/calc/tool", {
          tool: "u-value",
          payload: uValuePayload("horizontal", layers)
        });
        var result = res.result || res;
        var u = Number(pick(result, result, "U_W_m2K"));
        if (isFinite(u)) {
          state.wizard.draft.wallU = u.toFixed(3);
          closeSheet();
          render();
          toast("Duvar U değeri " + fmt(u, 2) + " W/m²K.");
        } else {
          toast("U değeri okunamadı.");
        }
      } catch (err) {
        toast(handleError(err));
      } finally {
        apply.disabled = false;
        apply.textContent = "U değerini uygula";
      }
    });
    openSheet({ title: "Katmanlardan U değeri", body: body, footer: footer });
  }

  function wizardStep3() {
    var w = state.wizard;
    var frag = document.createDocumentFragment();
    var r = w.summary;

    if (!r) {
      var empty = el("div", "card card-pad");
      empty.appendChild(el("p", "hint", "Henüz hesaplanmış bir mahal yok."));
      var back = el("button", "btn-secondary btn-block", "Mahallere dön");
      back.type = "button";
      back.style.marginTop = "10px";
      back.addEventListener("click", function () { w.step = 2; render(); });
      empty.appendChild(back);
      frag.appendChild(empty);
      return frag;
    }

    var totalW = resultTotalW(r);
    var box = el("div", "result-box");
    box.appendChild(el("div", "rkicker", "Toplam ısı kaybı"));
    var val = el("div", "rval");
    val.appendChild(document.createTextNode(fmt(totalW, 0)));
    val.appendChild(el("small", null, "W"));
    box.appendChild(val);
    var totalKcal = pick(r, r, "total_Qh_kcal_h");
    var totalKw = pick(r, r, "total_Qh_kW");
    var sub = el("div", "rsub");
    var kcal = el("span", null, "kcal/h: ");
    kcal.appendChild(el("b", null, fmt(totalKcal !== undefined ? totalKcal : totalW * 0.859845, 0)));
    sub.appendChild(kcal);
    var kw = el("span", null, "kW: ");
    kw.appendChild(el("b", null, fmt(totalKw !== undefined ? totalKw : totalW / 1000, 2)));
    sub.appendChild(kw);
    var rooms = el("span", null, "Mahal: ");
    rooms.appendChild(el("b", null, String(w.rooms.length)));
    sub.appendChild(rooms);
    box.appendChild(sub);
    frag.appendChild(box);

    var roomsInfo = null;
    if (Array.isArray(r.rooms) && r.rooms.length) roomsInfo = r.rooms[0];

    if (roomsInfo) {
      var rad = roomsInfo.radiator || {};
      var radCard = el("div", "card card-pad");
      radCard.appendChild(el("div", "kicker", "Radyatör & metraj (EN 442)"));
      radCard.appendChild(kv("Boy", fmt(pick(rad, rad, "total_length_mm"), 0) + " mm"));
      radCard.appendChild(kv("Parça", (pick(rad, rad, "piece_count") || 1) + " × " +
        fmt(pick(rad, rad, "piece_length_mm"), 0) + " mm"));
      radCard.appendChild(kv("Kurulu güç", fmt(pick(rad, rad, "installed_capacity_W"), 0) + " W"));
      var bom = rad.bom || roomsInfo.bom || pick(r, r, "bom");
      if (bom) {
        radCard.appendChild(kv("Radyatör vanası", fmtInt(pick(bom, bom, "radiator_valves"))));
        radCard.appendChild(kv("Dönüş vanası", fmtInt(pick(bom, bom, "lockshield_valves"))));
        radCard.appendChild(kv("Purjör seti", fmtInt(pick(bom, bom, "air_vent_plug_sets"))));
        radCard.appendChild(kv("Duvar konsolu", fmtInt(pick(bom, bom, "wall_brackets"))));
      }
      frag.appendChild(radCard);
    }

    var boiler = pick(r, r, "boiler");
    if (boiler) {
      var bCard = el("div", "card card-pad");
      bCard.appendChild(el("div", "kicker", "Kazan / kombi"));
      bCard.appendChild(kv("Gerekli", fmt(pick(boiler, boiler, "required_capacity_kW"), 2) + " kW"));
      bCard.appendChild(kv("Önerilen", fmt(pick(boiler, boiler, "recommended_standard_kW"), 0) + " kW"));
      frag.appendChild(bCard);
    }

    var pipe = pick(r, r, "main_pipe", "pipe", "pipe_sizing");
    if (pipe) {
      var pCard = el("div", "card card-pad");
      pCard.appendChild(el("div", "kicker", "Ana boru çapı"));
      pCard.appendChild(kv("Seçilen", String(pick(pipe, pipe, "selected_nominal") || "—")));
      pCard.appendChild(kv("Hız", fmt(pick(pipe, pipe, "velocity_m_s"), 2) + " m/s"));
      frag.appendChild(pCard);
    }

    var actions = el("div", "btn-row");
    actions.style.marginTop = "14px";
    var report = el("a", "btn-primary", "Raporu aç");
    report.href = API_BASE + "/projects/" + w.projectId + "/report";
    report.target = "_blank";
    report.rel = "noopener";
    report.style.textDecoration = "none";
    actions.appendChild(report);
    var again = el("button", "btn-secondary", "Yeni mahal");
    again.type = "button";
    again.addEventListener("click", function () { w.step = 2; render(); });
    actions.appendChild(again);
    frag.appendChild(actions);

    var done = el("button", "btn-secondary btn-block", "Projelerime dön");
    done.type = "button";
    done.style.marginTop = "10px";
    done.addEventListener("click", function () {
      state.wizard = null;
      go("home");
      loadProjects();
    });
    frag.appendChild(done);
    return frag;
  }

  function openProject(id) {
    go("detail");
    state.project = null;
    state.result = null;
    var loading = el("div", "card skeleton-card");
    add(loading, el("div", "skeleton w40"), el("div", "skeleton w80"));
    clear(view);
    view.appendChild(loading);
    api.get("/projects/" + id).then(function (p) {
      var proj = p.project || p;
      if (proj && p && p.latest_snapshot && !proj.latest_snapshot) {
        proj.latest_snapshot = p.latest_snapshot;
      }
      state.project = proj;
      render();
    }).catch(function (err) {
      toast(handleError(err));
      go("home");
    });
  }

  function renderDetail() {
    var p = state.project;
    var frag = document.createDocumentFragment();
    var head = el("div", "page-head");
    head.appendChild(el("div", "kicker", "Proje"));
    head.appendChild(el("h1", null, p ? (p.name || "Adsız proje") : "Proje"));
    if (p) {
      var meta = [p.settlement_name ? titleCase(p.settlement_name) : "",
        p.design_temp_c !== undefined ? fmt(p.design_temp_c, 1) + " °C" : ""]
        .filter(Boolean).join(" · ");
      head.appendChild(el("p", "sub", meta || "Kayıtlı proje"));
    }
    frag.appendChild(head);
    if (!p) { frag.appendChild(el("p", "hint", "Yükleniyor...")); return frag; }

    var card = el("div", "card card-pad");
    card.appendChild(el("div", "kicker", "Özet"));
    card.appendChild(kv("Yerleşim", titleCase(p.settlement_name || "—")));
    card.appendChild(kv("Tasarım sıcaklığı", p.design_temp_c !== undefined ? fmt(p.design_temp_c, 1) + " °C" : "—"));
    card.appendChild(kv("Rejim", p.regime || state.settings.regime));
    if (p.total_heat_load_w !== undefined && p.total_heat_load_w !== null) {
      card.appendChild(kv("Toplam ısı kaybı", fmt(p.total_heat_load_w, 0) + " W"));
    }
    var snap = p.latest_snapshot;
    if (snap && snap.total_heat_load_w !== undefined && snap.total_heat_load_w !== null) {
      var snapVal = fmt(snap.total_heat_load_w, 0) + " W";
      if (snap.calculated_at) {
        var rawAt = String(snap.calculated_at);
        var dt = /^\d+$/.test(rawAt) ? new Date(Number(rawAt) * 1000) : new Date(rawAt);
        if (!isNaN(dt.getTime())) snapVal += " · " + dt.toLocaleString("tr-TR");
      }
      card.appendChild(kv("Son hesap", snapVal));
    }
    frag.appendChild(card);

    var actions = el("div", "btn-row");
    actions.style.marginTop = "12px";
    var report = el("a", "btn-primary", "Raporu aç");
    report.href = API_BASE + "/projects/" + p.id + "/report";
    report.target = "_blank";
    report.rel = "noopener";
    report.style.textDecoration = "none";
    actions.appendChild(report);
    var del = el("button", "btn-danger", "Projeyi sil");
    del.type = "button";
    del.addEventListener("click", function () { confirmDelete(p); });
    actions.appendChild(del);
    frag.appendChild(actions);
    frag.appendChild(disclaimerBox());
    return frag;
  }

  function confirmDelete(p) {
    var body = el("p", "hint",
      '"' + (p.name || "proje") + '" kalıcı olarak silinecek. Bu işlem geri alınamaz.');
    var footer = el("div", "btn-row");
    var cancel = el("button", "btn-secondary", "Vazgeç");
    cancel.type = "button";
    cancel.addEventListener("click", closeSheet);
    footer.appendChild(cancel);
    var ok = el("button", "btn-danger", "Sil");
    ok.type = "button";
    ok.addEventListener("click", async function () {
      try {
        await api.del("/projects/" + p.id);
        closeSheet();
        toast("Proje silindi.");
        state.project = null;
        go("home");
        loadProjects();
      } catch (err) {
        toast(handleError(err));
      }
    });
    footer.appendChild(ok);
    openSheet({ title: "Silme onayı", body: body, footer: footer });
  }

  /* ------------------------------------------------------------------ */
  /* Rehber / Ayarlar                                                   */
  /* ------------------------------------------------------------------ */
  function renderHome() {
    var frag = document.createDocumentFragment();
    var head = el("div", "page-head");
    head.appendChild(el("div", "kicker", "Projeler"));
    head.appendChild(el("h1", null, "Isı kaybı hesapları"));
    head.appendChild(el("p", "sub", state.projects.length
      ? state.projects.length + " kayıtlı proje"
      : "Henüz kayıtlı projeniz yok."));
    frag.appendChild(head);

    if (state.projectsError && !state.projects.length) {
      var errCard = el("div", "state-card error");
      errCard.appendChild(el("p", "state-title", "Projeler yüklenemedi"));
      errCard.appendChild(el("p", "state-desc", "Bağlantıyı kontrol edip yeniden deneyin."));
      var retry = el("button", "btn-secondary", "Tekrar dene");
      retry.type = "button";
      retry.addEventListener("click", function () { loadProjects(); });
      errCard.appendChild(retry);
      frag.appendChild(errCard);
      frag.appendChild(disclaimerBox());
      return frag;
    }

    if (!state.projectsLoaded) {
      var sk = el("div", "card skeleton-card");
      sk.setAttribute("aria-hidden", "true");
      add(sk, el("div", "skeleton w40"), el("div", "skeleton w80"), el("div", "skeleton tall"));
      frag.appendChild(sk);
      return frag;
    }

    if (!state.projects.length) {
      var card = el("div", "empty-card");
      card.appendChild(technicalDrawing());
      var body = el("div", "empty-body");
      body.appendChild(el("p", "empty-title", "Henüz kayıtlı projeniz yok"));
      body.appendChild(el("p", "empty-desc", "İlçe seçip mahalleri ekleyin; ısı kaybı, radyatör ve rapor hazır olsun."));
      var start = el("button", "btn-primary", "Yeni Hesap Başlat");
      start.type = "button";
      start.appendChild(iconNode("arrow"));
      start.addEventListener("click", startWizard);
      body.appendChild(start);
      card.appendChild(body);
      frag.appendChild(card);
    } else {
      var newBtn = el("button", "btn-primary btn-block", "Yeni Hesap Başlat");
      newBtn.type = "button";
      newBtn.appendChild(iconNode("arrow"));
      newBtn.addEventListener("click", startWizard);
      frag.appendChild(newBtn);

      var toolbar = el("div", "list-toolbar");
      toolbar.style.marginTop = "14px";
      var search = el("input", "search-input");
      search.type = "search";
      search.placeholder = "Proje veya ilçe ara";
      search.setAttribute("aria-label", "Proje ara");
      var list = el("div", "plist");
      var noResult = el("p", "empty", "Aramanla eşleşen proje yok.");
      noResult.hidden = true;

      function projectMeta(p) {
        return [p.settlement_name ? titleCase(p.settlement_name) : "",
          p.design_temp_c !== undefined && p.design_temp_c !== null ? fmt(p.design_temp_c, 1) + " °C" : ""]
          .filter(Boolean).join(" · ") || "Kayıtlı proje";
      }
      state.projects.forEach(function (p) {
        var row = el("div", "prow");
        row.setAttribute("data-search", lower((p.name || "") + " " + (p.settlement_name || "") + " " + (p.province || "")));
        var openBtn = el("button", "prow-open");
        openBtn.type = "button";
        openBtn.style.cssText = "display:flex;align-items:center;gap:12px;flex:1;min-width:0;background:none;border:0;text-align:left;min-height:44px;color:inherit;padding:0";
        var mid = el("span", "p-mid");
        mid.appendChild(el("span", "p-name", p.name || "Adsız proje"));
        mid.appendChild(el("span", "p-meta", projectMeta(p)));
        openBtn.appendChild(mid);
        var kw = el("span", "kw");
        var total = p.total_heat_load_w;
        kw.appendChild(document.createTextNode(total !== undefined && total !== null ? fmt(total / 1000, 1) : "—"));
        kw.appendChild(el("small", null, "kW"));
        openBtn.appendChild(kw);
        openBtn.addEventListener("click", function () { openProject(p.id); });
        row.appendChild(openBtn);

        var actions = el("div", "prow-actions");
        var dup = el("button", "prow-act");
        dup.type = "button";
        dup.setAttribute("aria-label", (p.name || "Proje") + " projesini çoğalt");
        dup.appendChild(iconNode("duplicate"));
        dup.addEventListener("click", function () { duplicateProject(p); });
        actions.appendChild(dup);
        var del = el("button", "prow-act");
        del.type = "button";
        del.setAttribute("aria-label", (p.name || "Proje") + " projesini sil");
        del.appendChild(iconNode("trash"));
        del.addEventListener("click", function () { confirmDelete(p); });
        actions.appendChild(del);
        row.appendChild(actions);
        list.appendChild(row);
      });

      function filterRows() {
        var q = lower(search.value.trim());
        var shown = 0;
        Array.prototype.forEach.call(list.querySelectorAll(".prow"), function (row) {
          var match = !q || (row.getAttribute("data-search") || "").indexOf(q) >= 0;
          row.hidden = !match;
          if (match) shown += 1;
        });
        noResult.hidden = shown > 0;
      }
      search.addEventListener("input", filterRows);
      toolbar.appendChild(search);
      frag.appendChild(toolbar);
      frag.appendChild(list);
      frag.appendChild(noResult);
    }

    var sect2 = el("div", "sect");
    sect2.appendChild(el("h2", null, "Hızlı araçlar"));
    var all = el("button", "all", "Tümü");
    all.type = "button";
    all.addEventListener("click", function () { go("tools"); });
    sect2.appendChild(all);
    frag.appendChild(sect2);
    frag.appendChild(toolGrid(TOOLS.slice(0, 4)));

    frag.appendChild(disclaimerBox());
    return frag;
  }

  async function duplicateProject(p) {
    try {
      await api.post("/projects/" + p.id + "/duplicate", {});
      toast("Proje çoğaltıldı.");
      await loadProjects();
    } catch (err) {
      toast(handleError(err));
    }
  }

  /* ------------------------------------------------------------------ */
  /* Bildirim merkezi                                                   */
  /* ------------------------------------------------------------------ */
  async function loadNotifications() {
    try {
      var res = await api.get("/notifications");
      state.notifications = {
        items: (res && res.items) || [],
        unread: (res && res.unread_count) || 0,
        banners: (res && res.critical_banners) || []
      };
      renderAppbar();
    } catch (err) {
      if (err.status === 401) sessionLost();
    }
  }

  function renderCriticalBanner() {
    var host = document.getElementById("criticalBanner");
    if (!host) return;
    clear(host);
    var banners = (state.notifications && state.notifications.banners) || [];
    if (!banners.length) return;
    banners.slice(0, 2).forEach(function (b) {
      var bar = el("div", "critical-banner");
      bar.appendChild(iconNode("bell"));
      var text = el("div", "grow");
      text.appendChild(el("strong", null, b.title || "Kritik duyuru"));
      if (b.body) text.appendChild(document.createTextNode(" " + b.body));
      bar.appendChild(text);
      host.appendChild(bar);
    });
  }

  function openNotifications() {
    var body = el("div");
    var toolbar = el("button", "btn-quiet", "Tümünü okundu");
    toolbar.type = "button";
    toolbar.setAttribute("aria-label", "Tümünü okundu işaretle");
    toolbar.style.marginRight = "4px";
    openSheet({ title: "Bildirimler", headerAction: toolbar, body: body });

    function paint() {
      clear(body);
      if (!state.notifications.loaded) {
        var sk = el("div");
        add(sk, el("div", "skeleton w40"), el("div", "skeleton w80"), el("div", "skeleton w60"));
        body.appendChild(sk);
        return;
      }
      var items = state.notifications.items;
      if (!items.length) {
        var empty = el("div", "state-card");
        empty.appendChild(el("p", "state-title", "Bildirim yok"));
        empty.appendChild(el("p", "state-desc", "Yeni duyurular burada görünecek."));
        body.appendChild(empty);
        return;
      }
      items.forEach(function (n) {
        var item = el("div", "notif-item" + (n.is_read ? "" : " unread"));
        item.appendChild(el("p", "n-title", n.title || "Bildirim"));
        if (n.body) item.appendChild(el("p", "n-body", n.body));
        var meta = el("div", "n-meta");
        if (n.priority === "critical_banner") meta.appendChild(el("span", "notif-badge", "Kritik"));
        meta.appendChild(el("span", null, n.created_at ? new Date(n.created_at).toLocaleString("tr-TR") : ""));
        item.appendChild(meta);
        if (!n.is_read) {
          var read = el("button", "btn-quiet", "Okundu işaretle");
          read.type = "button";
          read.style.padding = "0";
          read.addEventListener("click", async function () {
            try {
              var res = await api.post("/notifications/" + n.id + "/read", {});
              n.is_read = true;
              state.notifications.unread = (res && res.unread_count) || 0;
              renderAppbar();
              paint();
            } catch (err) { toast(handleError(err)); }
          });
          item.appendChild(read);
        }
        body.appendChild(item);
      });
    }

    toolbar.addEventListener("click", async function () {
      try {
        await api.post("/notifications/read-all", {});
        state.notifications.items.forEach(function (n) { n.is_read = true; });
        state.notifications.unread = 0;
        renderAppbar();
        paint();
        toast("Tüm bildirimler okundu.");
      } catch (err) { toast(handleError(err)); }
    });

    paint();
    api.get("/notifications").then(function (res) {
      state.notifications = {
        loaded: true,
        items: (res && res.items) || [],
        unread: (res && res.unread_count) || 0,
        banners: (res && res.critical_banners) || state.notifications.banners || []
      };
      renderAppbar();
      paint();
    }).catch(function (err) {
      clear(body);
      var card = el("div", "state-card error");
      card.appendChild(el("p", "state-title", "Bildirimler yüklenemedi"));
      card.appendChild(el("p", "state-desc", handleError(err)));
      body.appendChild(card);
    });
  }

  /* ------------------------------------------------------------------ */
  /* Profil — 4 bölüm                                                   */
  /* ------------------------------------------------------------------ */
  function renderProfile() {
    var user = state.user || {};
    var frag = document.createDocumentFragment();
    var head = el("div", "page-head");
    head.appendChild(el("div", "kicker", "Profil"));
    head.appendChild(el("h1", null, user.full_name || "Hesabım"));
    head.appendChild(el("p", "sub", user.email || ""));
    frag.appendChild(head);

    var sections = el("div", "card section-card");
    sections.appendChild(menuRow("Kişisel Bilgiler",
      [user.full_name || "Tanımlı değil", user.usage_type || "", user.profession_group || ""].filter(Boolean).join(" · "),
      "user", function () { go("profile-info"); }));
    sections.appendChild(menuRow("Ayarlar",
      "Tema, şifre, oturumlar, bildirim tercihleri ve hesabı sil",
      "settings", function () { go("settings"); }));
    sections.appendChild(menuRow("Rehber & Destek",
      "Kullanım kılavuzu, TS 825 / TS 2164 özeti, SSS ve destek formu",
      "book", function () { go("guide"); }));
    if (user.role === "admin") {
      sections.appendChild(menuRow("Kontrol Paneli",
        "Bildirim, özel e-posta, destek talepleri ve gönderim logları",
        "shield", function () { go("admin"); }));
    }
    frag.appendChild(sections);

    var out = el("button", "btn-secondary btn-block", "Çıkış Yap");
    out.type = "button";
    out.style.marginTop = "16px";
    out.addEventListener("click", function () { confirmLogout(); });
    frag.appendChild(out);
    frag.appendChild(disclaimerBox());
    return frag;
  }

  function menuRow(title, sub, iconName, onClick) {
    var row = el("button", "menu-row");
    row.type = "button";
    var ic = el("span", "mr-icon");
    ic.appendChild(iconNode(iconName));
    row.appendChild(ic);
    var body = el("span", "mr-body");
    body.appendChild(el("span", "mr-title", title));
    if (sub) body.appendChild(el("span", "mr-sub", sub));
    row.appendChild(body);
    row.appendChild(el("span", "mr-chev", "›"));
    row.addEventListener("click", onClick);
    return row;
  }

  function renderProfileInfo() {
    var user = state.user || {};
    var frag = document.createDocumentFragment();
    var head = el("div", "page-head");
    head.appendChild(el("div", "kicker", "Profil"));
    head.appendChild(el("h1", null, "Kişisel Bilgiler"));
    head.appendChild(el("p", "sub", "Hesaplamalarda görünen üç alan."));
    frag.appendChild(head);

    var card = el("div", "card card-pad");
    var errBox = authError();
    card.appendChild(errBox);
    var form = el("form");
    form.noValidate = true;

    var nameField = el("div", "field");
    var nameLabel = el("label", null, "İsim Soyisim");
    nameLabel.setAttribute("for", "piName");
    var nameInput = el("input", "input");
    nameInput.id = "piName";
    nameInput.type = "text";
    nameInput.autocomplete = "name";
    nameInput.maxLength = 80;
    nameInput.value = user.full_name || "";
    add(nameField, nameLabel, nameInput);
    form.appendChild(nameField);

    var usage = user.usage_type || "Bireysel";
    var usageField = el("div", "field");
    usageField.appendChild(el("span", "field-label", "Kullanım Tipi"));
    var seg = el("div", "segmented");
    seg.setAttribute("role", "group");
    seg.setAttribute("aria-label", "Kullanım tipi");
    ["Ticari", "Bireysel"].forEach(function (value) {
      var b = el("button", null, value);
      b.type = "button";
      b.setAttribute("aria-pressed", usage === value ? "true" : "false");
      b.addEventListener("click", function () {
        usage = value;
        Array.prototype.forEach.call(seg.children, function (x) {
          x.setAttribute("aria-pressed", x.textContent === value ? "true" : "false");
        });
      });
      seg.appendChild(b);
    });
    usageField.appendChild(seg);
    form.appendChild(usageField);

    var groupField = el("div", "field");
    var groupLabel = el("label", null, "Meslek Bilgisi");
    groupLabel.setAttribute("for", "piProfession");
    var select = el("select", "select");
    select.id = "piProfession";
    PROFESSIONS.forEach(function (p) {
      var opt = el("option", null, p);
      opt.value = p;
      if (user.profession_group === p) opt.selected = true;
      select.appendChild(opt);
    });
    add(groupField, groupLabel, select);
    form.appendChild(groupField);
    form.appendChild(el("p", "hint", "Firma adı ve MMO sicil no istenmez, saklanmaz."));

    var save = el("button", "btn-primary btn-block", "Kaydet");
    save.type = "submit";
    save.style.marginTop = "12px";
    form.appendChild(save);
    form.addEventListener("submit", async function (event) {
      event.preventDefault();
      errBox.hidden = true;
      var fullName = nameInput.value.trim().replace(/\s+/g, " ");
      if (fullName.length < 2 || fullName.length > 80) {
        showAuthError(errBox, "İsim soyisim 2 ile 80 karakter arasında olmalı.");
        nameInput.focus();
        return;
      }
      busy(save, true, "Kaydediliyor...");
      try {
        var res = await api.put("/profile", {
          full_name: fullName,
          usage_type: usage,
          profession_group: select.value
        });
        state.user = normalizeUser(res) || state.user;
        toast("Kişisel bilgiler güncellendi.");
        go("profile");
      } catch (err) {
        showAuthError(errBox, handleError(err));
      } finally {
        busy(save, false, "Kaydet");
      }
    });
    card.appendChild(form);
    frag.appendChild(card);
    return frag;
  }

  function renderSettings() {
    var user = state.user || {};
    var frag = document.createDocumentFragment();
    var head = el("div", "page-head");
    head.appendChild(el("div", "kicker", "Ayarlar"));
    head.appendChild(el("h1", null, "Profil ve tercihler"));
    head.appendChild(el("p", "sub", "Görünüm, güvenlik ve bildirimler."));
    frag.appendChild(head);

    var themeCard = el("div", "card card-pad");
    themeCard.appendChild(el("h3", null, "Tema"));
    themeCard.appendChild(el("p", "hint", "Seçim anında uygulanır ve hesabına kaydedilir."));
    var seg = el("div", "segmented");
    seg.style.marginTop = "10px";
    seg.setAttribute("role", "group");
    seg.setAttribute("aria-label", "Tema");
    [["light", "Açık"], ["dark", "Koyu"], ["system", "Sistem"]].forEach(function (pair) {
      var b = el("button", null, pair[1]);
      b.type = "button";
      b.setAttribute("aria-pressed", themePref() === pair[0] ? "true" : "false");
      b.addEventListener("click", function () { setTheme(pair[0]); });
      seg.appendChild(b);
    });
    themeCard.appendChild(seg);
    frag.appendChild(themeCard);

    var prefCard = el("div", "card card-pad");
    prefCard.appendChild(el("h3", null, "Bildirim ve duyuru tercihleri"));
    prefCard.appendChild(el("p", "hint", "Güvenlik ve doğrulama mailleri kapatılamaz."));
    var inApp = prefSwitch("Uygulama içi bildirimler",
      "Yeni duyurular ve hesap hareketleri için zil rozetini göster.",
      user.in_app_notifications_enabled !== false && user.in_app_notifications_enabled !== 0,
      function (checked) { savePreference({ in_app_notifications_enabled: checked }); });
    var mail = prefSwitch("Duyuru ve kampanya e-postaları",
      "Yalnızca açık rıza verdiğinde gönderilir. İstediğin an kapatabilirsin.",
      !!user.email_marketing_opt_in,
      function (checked) { savePreference({ email_marketing_opt_in: checked }); });
    prefCard.appendChild(inApp);
    prefCard.appendChild(mail);
    frag.appendChild(prefCard);

    var pwCard = el("div", "card card-pad");
    pwCard.appendChild(el("h3", null, "Şifre değiştir"));
    var errPw = authError();
    pwCard.appendChild(errPw);
    var pwForm = el("form");
    pwForm.noValidate = true;
    pwForm.style.marginTop = "10px";
    pwForm.appendChild(passwordField("curPassword", { label: "Mevcut şifre", autocomplete: "current-password" }));
    pwForm.appendChild(passwordField("newPw", { label: "Yeni şifre", autocomplete: "new-password", minlength: 8, hint: "En az 8 karakter." }));
    var pwSave = el("button", "btn-primary btn-block", "Şifreyi değiştir");
    pwSave.type = "submit";
    pwForm.appendChild(pwSave);
    pwForm.addEventListener("submit", async function (event) {
      event.preventDefault();
      errPw.hidden = true;
      var cur = pwForm.querySelector("#curPassword").value;
      var next = pwForm.querySelector("#newPw").value;
      if (next.length < 8) { showAuthError(errPw, "Yeni şifre en az 8 karakter olmalı."); return; }
      busy(pwSave, true, "Değiştiriliyor...");
      try {
        await api.post("/profile/change-password", { current_password: cur, new_password: next });
        toast("Şifren değiştirildi. Yeniden giriş yap.");
        signedOut();
      } catch (err) {
        busy(pwSave, false, "Şifreyi değiştir");
        showAuthError(errPw, handleError(err));
      }
    });
    pwCard.appendChild(pwForm);
    frag.appendChild(pwCard);

    var sessionCard = el("div", "card card-pad");
    sessionCard.appendChild(el("h3", null, "Oturumlar"));
    sessionCard.appendChild(el("p", "hint", "Tüm cihazlardaki oturumları kapatabilirsin."));
    var logoutAll = el("button", "btn-secondary btn-block", "Tüm cihazlardan çıkış yap");
    logoutAll.type = "button";
    logoutAll.style.marginTop = "10px";
    logoutAll.addEventListener("click", async function () {
      busy(logoutAll, true, "Kapatılıyor...");
      try { await api.post("/auth/logout-all", {}); } catch (err) { /* oturum zaten kapalı olabilir */ }
      signedOut();
      toast("Tüm oturumlar kapatıldı.");
    });
    sessionCard.appendChild(logoutAll);
    frag.appendChild(sessionCard);

    var danger = el("div", "card section-card danger-zone");
    var dHead = el("div", "section-head");
    dHead.appendChild(el("h3", null, "Hesabı Sil"));
    danger.appendChild(dHead);
    var dBody = el("div", "section-body");
    dBody.appendChild(el("p", "hint", "Hesabın ve tüm projelerin kalıcı olarak silinir. Bu işlem geri alınamaz."));
    var del = el("button", "btn-danger btn-block", "Hesabımı sil");
    del.type = "button";
    del.style.marginTop = "10px";
    del.addEventListener("click", openDeleteAccount);
    dBody.appendChild(del);
    danger.appendChild(dBody);
    frag.appendChild(danger);

    frag.appendChild(disclaimerBox());
    return frag;
  }

  function prefSwitch(title, sub, checked, onChange) {
    var row = el("div", "pref-row");
    var body = el("div", "pr-body");
    body.appendChild(el("p", "pr-title", title));
    body.appendChild(el("p", "pr-sub", sub));
    row.appendChild(body);
    var wrap = el("label", "switch");
    var input = el("input");
    input.type = "checkbox";
    input.checked = !!checked;
    input.setAttribute("aria-label", title);
    var track = el("span", "track");
    input.addEventListener("change", function () { onChange(input.checked); });
    wrap.appendChild(input);
    wrap.appendChild(track);
    row.appendChild(wrap);
    return row;
  }

  async function savePreference(patch) {
    try {
      var res = await api.patch("/profile/preferences", patch);
      var updated = normalizeUser(res);
      if (updated) state.user = Object.assign({}, state.user, updated);
      else state.user = Object.assign({}, state.user, patch);
      toast("Tercih kaydedildi.");
    } catch (err) {
      toast(handleError(err));
    }
  }

  function openDeleteAccount() {
    var user = state.user || {};
    var body = el("div");
    body.appendChild(el("p", "hint",
      "Onaylamak için aşağıya HESABIMI SIL yaz. Şifreli hesapta mevcut şifren de gerekir."));
    var phraseField = el("div", "field");
    phraseField.style.marginTop = "12px";
    var phraseLabel = el("label", null, "Onay metni");
    phraseLabel.setAttribute("for", "delPhrase");
    var phrase = el("input", "input");
    phrase.id = "delPhrase";
    phrase.type = "text";
    phrase.autocomplete = "off";
    phrase.placeholder = "HESABIMI SIL";
    add(phraseField, phraseLabel, phrase);
    body.appendChild(phraseField);

    var pwField = el("div", "field");
    var pwLabel = el("label", null, "Şifre");
    pwLabel.setAttribute("for", "delPassword");
    var pw = el("input", "input");
    pw.id = "delPassword";
    pw.type = "password";
    pw.autocomplete = "current-password";
    add(pwField, pwLabel, pw);
    body.appendChild(pwField);

    var footer = el("div", "btn-row");
    var cancel = el("button", "btn-secondary", "Vazgeç");
    cancel.type = "button";
    cancel.addEventListener("click", closeSheet);
    footer.appendChild(cancel);
    var ok = el("button", "btn-danger", "Hesabı sil");
    ok.type = "button";
    ok.addEventListener("click", async function () {
      if (phrase.value.trim() !== "HESABIMI SIL") {
        toast("Onay metni HESABIMI SIL olmalı.");
        phrase.focus();
        return;
      }
      if (!pw.value) {
        toast("Şifreni gir.");
        pw.focus();
        return;
      }
      busy(ok, true, "Siliniyor...");
      try {
        await api.del("/profile/account", { confirm_phrase: "HESABIMI SIL", password: pw.value });
        closeSheet();
        signedOut();
        toast("Hesabın silindi.");
      } catch (err) {
        busy(ok, false, "Hesabı sil");
        toast(handleError(err));
      }
    });
    footer.appendChild(ok);
    openSheet({ title: "Hesabı Sil", body: body, footer: footer });
  }

  function confirmLogout() {
    var body = el("p", "hint", "Bu cihazdaki oturumun kapatılacak.");
    var footer = el("div", "btn-row");
    var cancel = el("button", "btn-secondary", "Vazgeç");
    cancel.type = "button";
    cancel.addEventListener("click", closeSheet);
    footer.appendChild(cancel);
    var ok = el("button", "btn-danger", "Çıkış yap");
    ok.type = "button";
    ok.addEventListener("click", async function () {
      try { await api.post("/auth/logout", {}); } catch (err) { /* zaten kapalı */ }
      closeSheet();
      signedOut();
    });
    footer.appendChild(ok);
    openSheet({ title: "Çıkış Yap", body: body, footer: footer });
  }

  function signedOut() {
    state.user = null;
    state.projects = [];
    state.projectsLoaded = false;
    state.projectsError = false;
    state.notifications = { loaded: false, items: [], unread: 0, banners: [] };
    state.authScreen = "login";
    state.forgotStep = 1;
    showAuth();
  }

  /* ------------------------------------------------------------------ */
  /* Rehber & Destek                                                    */
  /* ------------------------------------------------------------------ */
  var GUIDE_FALLBACK = {
    usage_guide: [
      { title: "Kayıt ve doğrulama", body: "E-posta ve şifre ile kayıt ol, koşulları onayla. E-postana gelen 6 haneli kodu gir." },
      { title: "Giriş", body: "Şifren doğruysa e-postana giriş kodu gelir. Kod olmadan oturum açılmaz." },
      { title: "İlk kurulum", body: "İsim soyisim, kullanım tipi ve meslek bilgisini doldur. Firma adı ve MMO sicil no istenmez." },
      { title: "Yeni Hesap Başlat", body: "İlçe seç, mahal ve yapı elemanlarını gir, sonuç ve PDF raporu al." },
      { title: "Proje yönetimi", body: "Projeleri ara, çoğalt veya onay vererek sil. Taslaklar otomatik kaydedilir." },
      { title: "Tema ve hesap", body: "Profil bölümünden tema, şifre, bildirim tercihi ve hesap silme işlemlerini yönet." }
    ],
    ts_summary: [
      "Dış tasarım sıcaklığı ilçe kaydından gelir; Kahta, Bozcaada, Kuşadası ve Yunak onay ister.",
      "U değeri katman kalınlığı ve ısı iletkenliğinden hesaplanır; net alan brüt alandan boşluklar düşülerek bulunur.",
      "Radyatör gücü EN 442'ye göre 100 mm'ye yuvarlanır; 2000 mm'yi geçen gövde bölünür.",
      "Boru çapı, pompa, yerden ısıtma ve ≤50 mbar doğalgaz kapsam içindedir."
    ],
    faq: [
      { q: "Giriş kodu neden zorunlu?", a: "Şifre tek başına yeterli olmadığında hesabı ikinci bir adımla korur." },
      { q: "Doğrulama kodu gelmezse ne olur?", a: "60 saniye sonra kodu tekrar gönderebilirsin. Hesap kilitlenmez." },
      { q: "Firma adı ve MMO sicil no neden istenmiyor?", a: "Kapsam dışı ve gereksiz kişisel veri toplanmaz." },
      { q: "Dört ilçe uyarısı nedir?", a: "Kaynak tablo değeri standart adıma uymadığı için mühendis onayı istenir." },
      { q: "Rapor resmi ruhsat yerine geçer mi?", a: "Hayır. Ön hesaplama sonucudur, nihai onay yetkili mühendisin sorumluluğundadır." },
      { q: "Verilerim silinirse ne olur?", a: "Hesap ve projeler kalıcı silinir; denetim kayıtları anonimleştirilir." }
    ]
  };

  function renderGuide() {
    var frag = document.createDocumentFragment();
    var head = el("div", "page-head");
    head.appendChild(el("div", "kicker", "Rehber & Destek"));
    head.appendChild(el("h1", null, "Kullanım ve standartlar"));
    head.appendChild(el("p", "sub", "Kılavuz, TS 825 / TS 2164 özeti ve sık sorulan sorular."));
    frag.appendChild(head);

    var contentHost = el("div");
    frag.appendChild(contentHost);
    renderGuideContent(contentHost);

    var support = el("div", "card card-pad");
    support.appendChild(el("h3", null, "Destek / Hata Bildir"));
    support.appendChild(el("p", "hint", "Talebin admin kontrol paneline düşer."));
    var errBox = authError();
    support.appendChild(errBox);
    var form = el("form");
    form.noValidate = true;
    form.style.marginTop = "10px";
    var catField = el("div", "field");
    var catLabel = el("label", null, "Konu");
    catLabel.setAttribute("for", "ticketCategory");
    var cat = el("select", "select");
    cat.id = "ticketCategory";
    [["bug", "Hata"], ["feature", "Öneri"], ["account", "Hesap"], ["calculation", "Hesaplama"]].forEach(function (p) {
      var o = el("option", null, p[1]);
      o.value = p[0];
      cat.appendChild(o);
    });
    add(catField, catLabel, cat);
    form.appendChild(catField);

    var subField = el("div", "field");
    var subLabel = el("label", null, "Başlık");
    subLabel.setAttribute("for", "ticketSubject");
    var subj = el("input", "input");
    subj.id = "ticketSubject";
    subj.type = "text";
    subj.maxLength = 120;
    subj.required = true;
    add(subField, subLabel, subj);
    form.appendChild(subField);

    var msgField = el("div", "field");
    var msgLabel = el("label", null, "Mesaj");
    msgLabel.setAttribute("for", "ticketMessage");
    var msg = el("textarea", "input");
    msg.id = "ticketMessage";
    msg.rows = 4;
    msg.maxLength = 2000;
    msg.required = true;
    add(msgField, msgLabel, msg);
    form.appendChild(msgField);

    var send = el("button", "btn-primary btn-block", "Gönder");
    send.type = "submit";
    form.appendChild(send);
    form.addEventListener("submit", async function (event) {
      event.preventDefault();
      errBox.hidden = true;
      if (!subj.value.trim() || !msg.value.trim()) {
        showAuthError(errBox, "Başlık ve mesaj gerekli.");
        return;
      }
      busy(send, true, "Gönderiliyor...");
      try {
        await api.post("/support/tickets", {
          category: cat.value,
          subject: subj.value.trim(),
          message: msg.value.trim()
        });
        form.reset();
        toast("Talebin gönderildi.");
      } catch (err) {
        showAuthError(errBox, handleError(err));
      } finally {
        busy(send, false, "Gönder");
      }
    });
    support.appendChild(form);
    frag.appendChild(support);
    frag.appendChild(disclaimerBox());
    return frag;
  }

  function renderGuideContent(host) {
    clear(host);
    if (state.guideData) { paintGuide(host, state.guideData); return; }
    var sk = el("div", "card skeleton-card");
    sk.setAttribute("aria-hidden", "true");
    add(sk, el("div", "skeleton w40"), el("div", "skeleton w80"), el("div", "skeleton w60"));
    host.appendChild(sk);

    fetch("/guide_content.json", { credentials: "same-origin" })
      .then(function (res) { if (!res.ok) throw new Error("yok"); return res.json(); })
      .catch(function () { return api.get("/guide/content"); })
      .catch(function () { return GUIDE_FALLBACK; })
      .then(function (data) {
        state.guideData = data || GUIDE_FALLBACK;
        paintGuide(host, state.guideData);
      });
  }

  function paintGuide(host, data) {
        clear(host);
        var guide = (data && (data.guide_sections || data.usage_guide)) || GUIDE_FALLBACK.usage_guide;
        var ts = (data && data.ts_summary) || GUIDE_FALLBACK.ts_summary;
        var faq = (data && data.faq) || GUIDE_FALLBACK.faq;

        var card = el("div", "card card-pad");
        card.appendChild(el("h2", null, "Uygulama kullanım kılavuzu"));
        guide.forEach(function (item) {
          var box = el("div", "guide-section");
          box.appendChild(el("h3", null, typeof item === "string" ? item : item.title));
          if (item && item.body) box.appendChild(el("p", "hint", item.body));
          if (item && Array.isArray(item.steps) && item.steps.length) {
            var ol = el("ol", "guide-steps");
            item.steps.forEach(function (step) { ol.appendChild(el("li", null, step)); });
            box.appendChild(ol);
          }
          card.appendChild(box);
        });
        host.appendChild(card);

        var tsCard = el("div", "card card-pad");
        tsCard.appendChild(el("h2", null, "TS 825 / TS 2164 özeti"));
        ts.forEach(function (line) {
          var p = el("p", "hint", typeof line === "string" ? line : (line.title ? line.title + ": " + line.body : ""));
          p.style.marginBottom = "6px";
          tsCard.appendChild(p);
        });
        host.appendChild(tsCard);

        var faqCard = el("div", "card card-pad");
        faqCard.appendChild(el("h2", null, "Sık sorulan sorular"));
        faq.forEach(function (item) {
          var details = el("details", "faq-item");
          details.appendChild(el("summary", null, item.q));
          details.appendChild(el("p", null, item.a));
          faqCard.appendChild(details);
        });
        host.appendChild(faqCard);
  }

  /* ------------------------------------------------------------------ */
  /* ADMIN_SYS                                                          */
  /* ------------------------------------------------------------------ */
  function renderAdmin() {
    var frag = document.createDocumentFragment();
    if (!state.user || state.user.role !== "admin") {
      var denied = el("div", "state-card error");
      denied.appendChild(el("p", "state-title", "Bu sayfaya erişemezsin"));
      denied.appendChild(el("p", "state-desc", "Kontrol paneli yalnızca admin kullanıcılar içindir."));
      var back = el("button", "btn-secondary", "Profile dön");
      back.type = "button";
      back.addEventListener("click", function () { go("profile"); });
      denied.appendChild(back);
      frag.appendChild(denied);
      return frag;
    }
    var head = el("div", "page-head");
    head.appendChild(el("div", "kicker", "Kontrol Paneli"));
    head.appendChild(el("h1", null, "Sistem yönetimi"));
    frag.appendChild(head);

    var tabs = el("div", "admin-tabs");
    tabs.setAttribute("role", "tablist");
    [
      ["notify", "Bildirim Gönder"],
      ["email", "Özel E-posta"],
      ["tickets", "Destek Talepleri"],
      ["logs", "Gönderim Logları"]
    ].forEach(function (pair) {
      var b = el("button", null, pair[1]);
      b.type = "button";
      b.setAttribute("role", "tab");
      b.setAttribute("aria-selected", state.adminTab === pair[0] ? "true" : "false");
      b.addEventListener("click", function () {
        state.adminTab = pair[0];
        render();
      });
      tabs.appendChild(b);
    });
    frag.appendChild(tabs);

    var host = el("div");
    frag.appendChild(host);
    if (state.adminTab === "email") adminEmailForm(host);
    else if (state.adminTab === "tickets") adminTickets(host);
    else if (state.adminTab === "logs") adminLogs(host);
    else adminNotifyForm(host);

    frag.appendChild(disclaimerBox());
    return frag;
  }

  function adminTargetFields(form, prefix) {
    var targetType = el("div", "field");
    var l1 = el("label", null, "Hedef");
    l1.setAttribute("for", prefix + "Target");
    var sel = el("select", "select");
    sel.id = prefix + "Target";
    [["all", "Tüm kullanıcılar"], ["usage_type", "Kullanım tipi segmenti"],
      ["profession_group", "Meslek segmenti"], ["user", "Tek kullanıcı"]].forEach(function (p) {
      var o = el("option", null, p[1]);
      o.value = p[0];
      sel.appendChild(o);
    });
    add(targetType, l1, sel);
    form.appendChild(targetType);

    var valueField = el("div", "field");
    var l2 = el("label", null, "Segment / kullanıcı kimliği");
    l2.setAttribute("for", prefix + "Value");
    var value = el("input", "input");
    value.id = prefix + "Value";
    value.type = "text";
    value.placeholder = "Ticari, Makina Mühendisi veya usr_...";
    value.disabled = true;
    add(valueField, l2, value);
    form.appendChild(valueField);
    sel.addEventListener("change", function () { value.disabled = sel.value === "all"; });
    return { type: sel, value: value };
  }

  function adminNotifyForm(host) {
    var card = el("div", "card card-pad");
    card.appendChild(el("h2", null, "Uygulama içi bildirim"));
    var errBox = authError();
    card.appendChild(errBox);
    var form = el("form");
    form.noValidate = true;
    form.style.marginTop = "10px";
    var target = adminTargetFields(form, "an");

    var titleField = el("div", "field");
    var lt = el("label", null, "Başlık");
    lt.setAttribute("for", "anTitle");
    var title = el("input", "input");
    title.id = "anTitle";
    title.maxLength = 120;
    add(titleField, lt, title);
    form.appendChild(titleField);

    var bodyField = el("div", "field");
    var lb = el("label", null, "Mesaj");
    lb.setAttribute("for", "anBody");
    var body = el("textarea", "input");
    body.id = "anBody";
    body.rows = 3;
    add(bodyField, lb, body);
    form.appendChild(bodyField);

    var priField = el("div", "field");
    var lp = el("label", null, "Öncelik");
    lp.setAttribute("for", "anPriority");
    var pri = el("select", "select");
    pri.id = "anPriority";
    [["normal", "Normal bildirim"], ["critical_banner", "Kritik banner"]].forEach(function (p) {
      var o = el("option", null, p[1]);
      o.value = p[0];
      pri.appendChild(o);
    });
    add(priField, lp, pri);
    form.appendChild(priField);

    var send = el("button", "btn-primary btn-block", "Bildirimi gönder");
    send.type = "submit";
    form.appendChild(send);
    form.addEventListener("submit", async function (event) {
      event.preventDefault();
      errBox.hidden = true;
      if (!title.value.trim() || !body.value.trim()) {
        showAuthError(errBox, "Başlık ve mesaj gerekli.");
        return;
      }
      busy(send, true, "Gönderiliyor...");
      try {
        var res = await api.post("/admin/notifications", {
          target_type: target.type.value,
          target_value: target.type.value === "all" ? null : target.value.value.trim(),
          title: title.value.trim(),
          body: body.value.trim(),
          priority: pri.value
        });
        form.reset();
        target.value.disabled = true;
        toast((res && res.recipient_count ? res.recipient_count + " kullanıcıya" : "") + " bildirim gönderildi.");
      } catch (err) {
        showAuthError(errBox, handleError(err));
      } finally {
        busy(send, false, "Bildirimi gönder");
      }
    });
    card.appendChild(form);
    host.appendChild(card);
  }

  function adminEmailForm(host) {
    var card = el("div", "card card-pad");
    card.appendChild(el("h2", null, "Özel e-posta"));
    card.appendChild(el("p", "hint", "Yalnızca duyuru izni açık kullanıcılara gönderilir."));
    var errBox = authError();
    card.appendChild(errBox);
    var form = el("form");
    form.noValidate = true;
    form.style.marginTop = "10px";
    var target = adminTargetFields(form, "ae");

    var subField = el("div", "field");
    var ls = el("label", null, "Konu");
    ls.setAttribute("for", "aeSubject");
    var subject = el("input", "input");
    subject.id = "aeSubject";
    subject.maxLength = 140;
    add(subField, ls, subject);
    form.appendChild(subField);

    var htmlField = el("div", "field");
    var lh = el("label", null, "HTML gövde");
    lh.setAttribute("for", "aeHtml");
    var html = el("textarea", "input");
    html.id = "aeHtml";
    html.rows = 4;
    add(htmlField, lh, html);
    form.appendChild(htmlField);

    var textField = el("div", "field");
    var lx = el("label", null, "Düz metin gövde");
    lx.setAttribute("for", "aeText");
    var text = el("textarea", "input");
    text.id = "aeText";
    text.rows = 3;
    add(textField, lx, text);
    form.appendChild(textField);

    var send = el("button", "btn-primary btn-block", "E-postayı gönder");
    send.type = "submit";
    form.appendChild(send);
    form.addEventListener("submit", async function (event) {
      event.preventDefault();
      errBox.hidden = true;
      if (!subject.value.trim() || !html.value.trim()) {
        showAuthError(errBox, "Konu ve HTML gövde gerekli.");
        return;
      }
      busy(send, true, "Gönderiliyor...");
      try {
        var res = await api.post("/admin/emails/send", {
          target_type: target.type.value,
          target_value: target.type.value === "all" ? null : target.value.value.trim(),
          subject: subject.value.trim(),
          body_html: html.value,
          body_text: text.value || subject.value
        });
        form.reset();
        target.value.disabled = true;
        toast("Gönderildi: " + ((res && res.sent_count) || 0) +
          ", atlandı (izin yok): " + ((res && res.skipped_opt_out) || 0));
      } catch (err) {
        showAuthError(errBox, handleError(err));
      } finally {
        busy(send, false, "E-postayı gönder");
      }
    });
    card.appendChild(form);
    host.appendChild(card);
  }

  function adminTickets(host) {
    var card = el("div", "card card-pad");
    card.appendChild(el("h2", null, "Destek talepleri"));
    var list = el("div");
    list.style.marginTop = "10px";
    var sk = el("div");
    add(sk, el("div", "skeleton w40"), el("div", "skeleton w80"));
    list.appendChild(sk);
    card.appendChild(list);
    host.appendChild(card);

    api.get("/admin/tickets").then(function (res) {
      clear(list);
      var items = (res && (res.items || res.tickets)) || [];
      if (!items.length) {
        var empty = el("div", "state-card");
        empty.appendChild(el("p", "state-title", "Destek talebi yok"));
        empty.appendChild(el("p", "state-desc", "Kullanıcı formları burada listelenir."));
        list.appendChild(empty);
        return;
      }
      items.forEach(function (t) {
        var tc = el("div", "ticket-card");
        var tcHead = el("div", "tc-head");
        tcHead.appendChild(el("p", "tc-subject", t.subject || "Talep"));
        tcHead.appendChild(el("span", "badge neutral", t.status || "open"));
        tc.appendChild(tcHead);
        tc.appendChild(el("p", "hint", (t.category || "") + " · " + (t.created_at ? new Date(t.created_at).toLocaleString("tr-TR") : "")));
        tc.appendChild(el("p", "hint", t.message || ""));
        var statusField = el("div", "field");
        statusField.style.marginTop = "8px";
        var sl = el("label", null, "Durum");
        var sel = el("select", "select");
        [["open", "Açık"], ["in_progress", "İşlemde"], ["resolved", "Çözüldü"], ["closed", "Kapalı"]].forEach(function (p) {
          var o = el("option", null, p[1]);
          o.value = p[0];
          if (t.status === p[0]) o.selected = true;
          sel.appendChild(o);
        });
        add(statusField, sl, sel);
        tc.appendChild(statusField);
        var note = el("textarea", "input");
        note.rows = 2;
        note.placeholder = "Yönetici notu";
        note.value = t.admin_note || "";
        tc.appendChild(note);
        var save = el("button", "btn-secondary btn-block", "Güncelle");
        save.type = "button";
        save.style.marginTop = "8px";
        save.addEventListener("click", async function () {
          busy(save, true, "Kaydediliyor...");
          try {
            await api.patch("/admin/tickets/" + t.id, { status: sel.value, admin_note: note.value });
            toast("Talep güncellendi.");
          } catch (err) {
            toast(handleError(err));
          } finally {
            busy(save, false, "Güncelle");
          }
        });
        tc.appendChild(save);
        list.appendChild(tc);
      });
    }).catch(function (err) {
      clear(list);
      var errCard = el("div", "state-card error");
      errCard.appendChild(el("p", "state-title", "Talepler yüklenemedi"));
      errCard.appendChild(el("p", "state-desc", handleError(err)));
      var retry = el("button", "btn-secondary", "Tekrar dene");
      retry.type = "button";
      retry.addEventListener("click", function () { render(); });
      errCard.appendChild(retry);
      list.appendChild(errCard);
    });
  }

  function adminLogs(host) {
    var card = el("div", "card card-pad");
    card.appendChild(el("h2", null, "Gönderim logları"));
    var list = el("div");
    list.style.marginTop = "10px";
    var sk = el("div");
    add(sk, el("div", "skeleton w40"), el("div", "skeleton w80"));
    list.appendChild(sk);
    card.appendChild(list);
    host.appendChild(card);

    api.get("/admin/logs/emails?limit=50").then(function (res) {
      clear(list);
      var items = (res && (res.items || res.logs)) || [];
      if (!items.length) {
        var empty = el("div", "state-card");
        empty.appendChild(el("p", "state-title", "Log kaydı yok"));
        empty.appendChild(el("p", "state-desc", "Gönderilen e-postalar burada listelenir."));
        list.appendChild(empty);
        return;
      }
      items.forEach(function (log) {
        var row = el("div", "log-row");
        var left = el("div");
        left.appendChild(el("div", null, log.template_key || "email"));
        left.appendChild(el("div", "hint", (log.recipient_email || "") + " · " +
          (log.created_at ? new Date(log.created_at).toLocaleString("tr-TR") : "")));
        row.appendChild(left);
        var status = el("span", "lr-status " + (log.status === "sent" ? "sent" : "failed"), log.status || "");
        row.appendChild(status);
        list.appendChild(row);
      });
    }).catch(function (err) {
      clear(list);
      var errCard = el("div", "state-card error");
      errCard.appendChild(el("p", "state-title", "Loglar yüklenemedi"));
      errCard.appendChild(el("p", "state-desc", handleError(err)));
      list.appendChild(errCard);
    });
  }
  async function bootstrapSession() {
    var me = await api.get("/auth/me");
    state.user = normalizeUser(me);
    setOnline(true);
    afterAuth();
  }

  document.getElementById("netRetry").addEventListener("click", async function () {
    try {
      await bootstrapSession();
      toast("Bağlantı kuruldu.");
    } catch (err) {
      setOnline(false);
      toast(handleError(err));
    }
  });

  initTheme();

  (async function boot() {
    try {
      await bootstrapSession();
    } catch (err) {
      if (err.status === 401) {
        showAuth();
      } else {
        setOnline(false, err.code === "NETWORK"
          ? "Sunucuya ulaşılamıyor. Giriş için bağlantı gerekir."
          : "Sunucu yanıt vermedi. Yeniden deneyin.");
        showAuth();
      }
    }
  })();
})();
