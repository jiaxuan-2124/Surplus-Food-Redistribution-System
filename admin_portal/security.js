// Shared security helpers, safe DOM rendering (no innerHTML), idle timer, and UI utilities.
(() => {
  const WORKER_ID_REGEX = /^B[0-9]{9}$/;
  const EMAIL_REGEX = /^[a-z0-9._%+\-]+@[a-z0-9.\-]+\.[a-z]{2,}$/i;
  const PHONE_REGEX = /^\+[1-9]\d{6,14}$/;
  const SYMBOL_REGEX = /[!@#$%^&*(),.?":{}|<>]/;

  const COUNTRIES = [
    { name: "Malaysia", code: "MY", dial: "+60", flag: "🇲🇾", placeholder: "12 279 7865" },
    { name: "Singapore", code: "SG", dial: "+65", flag: "🇸🇬", placeholder: "8123 4567" },
    { name: "Indonesia", code: "ID", dial: "+62", flag: "🇮🇩", placeholder: "812 3456 7890" },
    { name: "Brunei", code: "BN", dial: "+673", flag: "🇧🇳", placeholder: "712 3456" },
    { name: "Thailand", code: "TH", dial: "+66", flag: "🇹🇭", placeholder: "81 234 5678" },
    { name: "Afghanistan", code: "AF", dial: "+93", flag: "🇦🇫" },
    { name: "Albania", code: "AL", dial: "+355", flag: "🇦🇱" },
    { name: "Algeria", code: "DZ", dial: "+213", flag: "🇩🇿" },
    { name: "Australia", code: "AU", dial: "+61", flag: "🇦🇺" },
    { name: "Austria", code: "AT", dial: "+43", flag: "🇦🇹" },
    { name: "Bahrain", code: "BH", dial: "+973", flag: "🇧🇭" },
    { name: "Bangladesh", code: "BD", dial: "+880", flag: "🇧🇩" },
    { name: "Belgium", code: "BE", dial: "+32", flag: "🇧🇪" },
    { name: "Brazil", code: "BR", dial: "+55", flag: "🇧🇷" },
    { name: "Cambodia", code: "KH", dial: "+855", flag: "🇰🇭" },
    { name: "Canada", code: "CA", dial: "+1", flag: "🇨🇦" },
    { name: "China", code: "CN", dial: "+86", flag: "🇨🇳" },
    { name: "Denmark", code: "DK", dial: "+45", flag: "🇩🇰" },
    { name: "Egypt", code: "EG", dial: "+20", flag: "🇪🇬" },
    { name: "Finland", code: "FI", dial: "+358", flag: "🇫🇮" },
    { name: "France", code: "FR", dial: "+33", flag: "🇫🇷" },
    { name: "Germany", code: "DE", dial: "+49", flag: "🇩🇪" },
    { name: "Hong Kong", code: "HK", dial: "+852", flag: "🇭🇰" },
    { name: "India", code: "IN", dial: "+91", flag: "🇮🇳" },
    { name: "Iran", code: "IR", dial: "+98", flag: "🇮🇷" },
    { name: "Iraq", code: "IQ", dial: "+964", flag: "🇮🇶" },
    { name: "Ireland", code: "IE", dial: "+353", flag: "🇮🇪" },
    { name: "Italy", code: "IT", dial: "+39", flag: "🇮🇹" },
    { name: "Japan", code: "JP", dial: "+81", flag: "🇯🇵" },
    { name: "Jordan", code: "JO", dial: "+962", flag: "🇯🇴" },
    { name: "Kazakhstan", code: "KZ", dial: "+7", flag: "🇰🇿" },
    { name: "Kenya", code: "KE", dial: "+254", flag: "🇰🇪" },
    { name: "Kuwait", code: "KW", dial: "+965", flag: "🇰🇼" },
    { name: "Laos", code: "LA", dial: "+856", flag: "🇱🇦" },
    { name: "Lebanon", code: "LB", dial: "+961", flag: "🇱🇧" },
    { name: "Libya", code: "LY", dial: "+218", flag: "🇱🇾" },
    { name: "Macau", code: "MO", dial: "+853", flag: "🇲🇴" },
    { name: "Maldives", code: "MV", dial: "+960", flag: "🇲🇻" },
    { name: "Mexico", code: "MX", dial: "+52", flag: "🇲🇽" },
    { name: "Morocco", code: "MA", dial: "+212", flag: "🇲🇦" },
    { name: "Myanmar", code: "MM", dial: "+95", flag: "🇲🇲" },
    { name: "Nepal", code: "NP", dial: "+977", flag: "🇳🇵" },
    { name: "Netherlands", code: "NL", dial: "+31", flag: "🇳🇱" },
    { name: "New Zealand", code: "NZ", dial: "+64", flag: "🇳🇿" },
    { name: "Nigeria", code: "NG", dial: "+234", flag: "🇳🇬" },
    { name: "Norway", code: "NO", dial: "+47", flag: "🇳🇴" },
    { name: "Oman", code: "OM", dial: "+968", flag: "🇴🇲" },
    { name: "Pakistan", code: "PK", dial: "+92", flag: "🇵🇰" },
    { name: "Palestine", code: "PS", dial: "+970", flag: "🇵🇸" },
    { name: "Philippines", code: "PH", dial: "+63", flag: "🇵🇭" },
    { name: "Poland", code: "PL", dial: "+48", flag: "🇵🇱" },
    { name: "Portugal", code: "PT", dial: "+351", flag: "🇵🇹" },
    { name: "Qatar", code: "QA", dial: "+974", flag: "🇶🇦" },
    { name: "Russia", code: "RU", dial: "+7", flag: "🇷🇺" },
    { name: "Saudi Arabia", code: "SA", dial: "+966", flag: "🇸🇦" },
    { name: "South Africa", code: "ZA", dial: "+27", flag: "🇿🇦" },
    { name: "South Korea", code: "KR", dial: "+82", flag: "🇰🇷" },
    { name: "Spain", code: "ES", dial: "+34", flag: "🇪🇸" },
    { name: "Sri Lanka", code: "LK", dial: "+94", flag: "🇱🇰" },
    { name: "Sudan", code: "SD", dial: "+249", flag: "🇸🇩" },
    { name: "Sweden", code: "SE", dial: "+46", flag: "🇸🇪" },
    { name: "Switzerland", code: "CH", dial: "+41", flag: "🇨🇭" },
    { name: "Syria", code: "SY", dial: "+963", flag: "🇸🇾" },
    { name: "Taiwan", code: "TW", dial: "+886", flag: "🇹🇼" },
    { name: "Turkey", code: "TR", dial: "+90", flag: "🇹🇷" },
    { name: "United Arab Emirates", code: "AE", dial: "+971", flag: "🇦🇪" },
    { name: "United Kingdom", code: "GB", dial: "+44", flag: "🇬🇧" },
    { name: "United States", code: "US", dial: "+1", flag: "🇺🇸" },
    { name: "Vietnam", code: "VN", dial: "+84", flag: "🇻🇳" },
    { name: "Yemen", code: "YE", dial: "+967", flag: "🇾🇪" },
  ];

  function el(tag, attrs = {}, children = []) {
    const node = document.createElement(tag);
    for (const [k, v] of Object.entries(attrs || {})) {
      if (v === null || v === undefined || v === false) continue;
      if (k === "className") {
        node.className = v;
      } else if (k === "text") {
        node.textContent = String(v);
      } else if (k.startsWith("on") && typeof v === "function") {
        node.addEventListener(k.slice(2).toLowerCase(), v);
      } else if (k === "dataset" && typeof v === "object") {
        for (const [dk, dv] of Object.entries(v)) {
          node.dataset[dk] = String(dv);
        }
      } else if (v === true) {
        node.setAttribute(k, "");
      } else {
        node.setAttribute(k, String(v));
      }
    }
    const list = Array.isArray(children) ? children : [children];
    for (const child of list) {
      if (child === null || child === undefined || child === false) continue;
      if (typeof child === "string" || typeof child === "number") {
        node.appendChild(document.createTextNode(String(child)));
      } else {
        node.appendChild(child);
      }
    }
    return node;
  }

  function clear(node) {
    if (!node) return;
    while (node.firstChild) {
      node.removeChild(node.firstChild);
    }
  }

  function showAlert(alertEl, message, type = "error") {
    if (!alertEl) return;
    alertEl.textContent = message;
    alertEl.className = `alert alert-${type}`;
  }

  function clearAlert(alertEl) {
    if (!alertEl) return;
    alertEl.textContent = "";
    alertEl.className = "alert hidden";
  }

  function formatDateTime(iso) {
    if (!iso) return "—";
    const d = new Date(iso);
    if (Number.isNaN(d.getTime())) return "—";
    return d.toLocaleString(undefined, {
      year: "numeric",
      month: "short",
      day: "numeric",
      hour: "2-digit",
      minute: "2-digit",
    });
  }

  function formatDuration(totalSeconds) {
    const secs = Math.max(0, Math.floor(totalSeconds));
    const m = Math.floor(secs / 60);
    const s = secs % 60;
    return `${String(m).padStart(2, "0")}:${String(s).padStart(2, "0")}`;
  }

  function getPortalBaseUrl() {
    const cfg = window.SECONDPLATE_CONFIG || {};
    if (cfg.PORTAL_URL && /^https?:\/\//i.test(cfg.PORTAL_URL.trim())) {
      return cfg.PORTAL_URL.trim().replace(/\/+$/, "");
    }
    if (window.location.protocol === "http:" || window.location.protocol === "https:") {
      const path = window.location.pathname.replace(/\/index\.html$/i, "").replace(/\/+$/, "");
      return `${window.location.origin}${path}`;
    }
    return "https://secondplate-admin.pages.dev";
  }

  function buildMailtoUrl(email, inviteUrl) {
    const subject = encodeURIComponent("SecondPlate — Your Administrator Invitation");
    const body = encodeURIComponent(
      `Hello,\n\nYou have been invited to create an Administrator account for the SecondPlate UTeM Campus Surplus Food Redistribution System.\n\n` +
        `Open your single-use invitation link (expires in 48 hours):\n${inviteUrl}\n\n` +
        `You will need your Worker ID (matric format, e.g. B032415071). Please do not forward this link.`
    );
    return `mailto:${encodeURIComponent(email)}?subject=${subject}&body=${body}`;
  }

  async function copyToClipboard(text) {
    if (navigator.clipboard && window.isSecureContext) {
      await navigator.clipboard.writeText(text);
      return true;
    }
    const ta = document.createElement("textarea");
    ta.value = text;
    ta.setAttribute("readonly", "");
    ta.style.position = "fixed";
    ta.style.opacity = "0";
    document.body.appendChild(ta);
    ta.select();
    const ok = document.execCommand("copy");
    document.body.removeChild(ta);
    return ok;
  }

  // Idle auto-logout timer (OWASP A07)
  function createIdleManager({ timeoutSeconds = 15 * 60, onTick, onTimeout }) {
    let remaining = timeoutSeconds;
    let intervalId = null;
    let running = false;
    const events = ["pointerdown", "keydown", "scroll", "touchstart"];

    function reset() {
      if (!running) return;
      remaining = timeoutSeconds;
      if (onTick) onTick(remaining);
    }

    function start() {
      stop();
      running = true;
      remaining = timeoutSeconds;
      events.forEach((ev) => window.addEventListener(ev, reset, { passive: true }));
      if (onTick) onTick(remaining);
      intervalId = window.setInterval(() => {
        remaining -= 1;
        if (onTick) onTick(Math.max(0, remaining));
        if (remaining <= 0) {
          stop();
          if (onTimeout) onTimeout();
        }
      }, 1000);
    }

    function stop() {
      running = false;
      if (intervalId) {
        window.clearInterval(intervalId);
        intervalId = null;
      }
      events.forEach((ev) => window.removeEventListener(ev, reset));
    }

    return { start, stop, reset };
  }

  // Cloudflare Turnstile loader & widget helper (OWASP A07)
  let turnstileLoadPromise = null;
  function loadTurnstileScript() {
    if (window.turnstile) return Promise.resolve(window.turnstile);
    if (turnstileLoadPromise) return turnstileLoadPromise;
    turnstileLoadPromise = new Promise((resolve, reject) => {
      const script = document.createElement("script");
      script.src =
        "https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit";
      script.async = true;
      script.defer = true;
      script.onload = () => resolve(window.turnstile);
      script.onerror = () => reject(new Error("Could not load Turnstile CAPTCHA."));
      document.head.appendChild(script);
    });
    return turnstileLoadPromise;
  }

  async function mountTurnstile(containerEl, siteKey, { onToken, onExpire }) {
    if (!containerEl || !siteKey) return null;
    containerEl.classList.remove("hidden");
    const ts = await loadTurnstileScript();
    clear(containerEl);
    const widgetId = ts.render(containerEl, {
      sitekey: siteKey,
      theme: "light",
      callback: (token) => onToken && onToken(token),
      "expired-callback": () => onExpire && onExpire(),
      "error-callback": () => onExpire && onExpire(),
    });
    return {
      reset() {
        try {
          ts.reset(widgetId);
        } catch (_) {}
      },
    };
  }

  // Delayed silky circular hover shade on panels
  function attachDelayedShade(panel, defaultXRatio = 0.5, defaultYRatio = 0.5) {
    if (!panel) return;
    let targetX = 0;
    let targetY = 0;
    let currentX = 0;
    let currentY = 0;
    let initialized = false;
    let rafId = null;

    function animateShade() {
      currentX += (targetX - currentX) * 0.045;
      currentY += (targetY - currentY) * 0.045;
      panel.style.setProperty("--mx", `${currentX}px`);
      panel.style.setProperty("--my", `${currentY}px`);

      if (
        Math.abs(targetX - currentX) > 0.4 ||
        Math.abs(targetY - currentY) > 0.4
      ) {
        rafId = requestAnimationFrame(animateShade);
      } else {
        rafId = null;
      }
    }

    panel.addEventListener("pointerenter", (e) => {
      const rect = panel.getBoundingClientRect();
      targetX = e.clientX - rect.left;
      targetY = e.clientY - rect.top;
      if (!initialized) {
        currentX = rect.width * defaultXRatio;
        currentY = rect.height * defaultYRatio;
        initialized = true;
      }
      panel.classList.add("is-hovering");
      if (!rafId) rafId = requestAnimationFrame(animateShade);
    });

    panel.addEventListener("pointermove", (e) => {
      const rect = panel.getBoundingClientRect();
      targetX = e.clientX - rect.left;
      targetY = e.clientY - rect.top;
      if (!rafId) rafId = requestAnimationFrame(animateShade);
    });

    panel.addEventListener("pointerleave", () => {
      panel.classList.remove("is-hovering");
    });
  }

  function wirePasswordToggles(root = document) {
    root.querySelectorAll("[data-toggle-target]").forEach((btn) => {
      if (btn.dataset.wired) return;
      btn.dataset.wired = "1";
      btn.addEventListener("click", () => {
        const target = document.getElementById(btn.dataset.toggleTarget);
        if (!target) return;
        const isPw = target.type === "password";
        target.type = isPw ? "text" : "password";
        btn.textContent = isPw ? "Hide" : "Show";
      });
    });
  }

  window.SP_SECURITY = {
    WORKER_ID_REGEX,
    EMAIL_REGEX,
    PHONE_REGEX,
    SYMBOL_REGEX,
    COUNTRIES,
    el,
    clear,
    showAlert,
    clearAlert,
    formatDateTime,
    formatDuration,
    getPortalBaseUrl,
    buildMailtoUrl,
    copyToClipboard,
    createIdleManager,
    mountTurnstile,
    attachDelayedShade,
    wirePasswordToggles,
  };
})();
