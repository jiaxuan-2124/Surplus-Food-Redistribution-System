// Admin Portal v2 entry point & view router
(() => {
  const S = window.SP_SECURITY;
  const cfg = window.SECONDPLATE_CONFIG || {};

  const authShell = document.getElementById("auth-shell");
  const dashboardShell = document.getElementById("dashboard-shell");
  const configWarning = document.getElementById("config-warning");
  const loginCard = document.getElementById("login-card");
  const registerCard = document.getElementById("register-card");
  const registerVerifyCard = document.getElementById("register-verify-card");
  const registerSuccessCard = document.getElementById("register-success-card");
  const inviteInvalidCard = document.getElementById("invite-invalid-card");

  S.wirePasswordToggles(document);
  S.attachDelayedShade(document.querySelector(".hero-panel"), 0.85, 0.12);
  S.attachDelayedShade(document.querySelector(".form-panel"), 0.5, 0.5);

  // Purge any legacy Supabase sessions left in shared localStorage so tabs cannot leak sessions
  try {
    Object.keys(window.localStorage).forEach((k) => {
      if (k.startsWith("sb-") && k.endsWith("-auth-token")) {
        window.localStorage.removeItem(k);
      }
    });
  } catch (_) {}

  let supabase = null;
  const hasConfig = Boolean(
    cfg.SUPABASE_URL &&
      cfg.SUPABASE_PUBLISHABLE_KEY &&
      !String(cfg.SUPABASE_URL).includes("YOUR-PROJECT-REF")
  );

  if (!hasConfig) {
    configWarning.classList.remove("hidden");
  } else {
    // Use per-tab sessionStorage (isolated per tab, auto-cleared when tab closes)
    // so opening a new tab or an invite link can never access another user's session.
    supabase = window.supabase.createClient(
      cfg.SUPABASE_URL,
      cfg.SUPABASE_PUBLISHABLE_KEY,
      {
        auth: {
          storage: window.sessionStorage,
          persistSession: true,
          autoRefreshToken: true,
          detectSessionInUrl: false,
        },
      }
    );
  }

  const turnstileSiteKey = (cfg.TURNSTILE_SITE_KEY || "").trim();

  function showAuthView(which) {
    dashboardShell.classList.add("hidden");
    authShell.classList.remove("hidden");
    loginCard.classList.toggle("hidden", which !== "login");
    registerCard.classList.toggle("hidden", which !== "register");
    registerVerifyCard.classList.add("hidden");
    registerSuccessCard.classList.add("hidden");
    inviteInvalidCard.classList.toggle("hidden", which !== "invalid");
  }

  function showDashboardView() {
    authShell.classList.add("hidden");
    dashboardShell.classList.remove("hidden");
  }

  const dashboard = window.SP_DASHBOARD.initDashboard({
    supabase,
    onSignedOut(message, type = "error") {
      dashboard.deactivate();
      showAuthView("login");
      if (message) auth.showNotice(message, type);
    },
  });

  const auth = window.SP_AUTH.initLogin({
    supabase,
    turnstileSiteKey,
    async onAdminAuthenticated(adminProfile) {
      showDashboardView();
      await dashboard.activate(adminProfile);
    },
  });

  const register = window.SP_REGISTER.initRegister({
    supabase,
    turnstileSiteKey,
    onGoToLogin() {
      showAuthView("login");
    },
  });

  async function boot() {
    const params = new URLSearchParams(window.location.search);
    const inviteToken = params.get("invite");

    if (inviteToken !== null) {
      // Security: immediately clear any active admin session in this tab
      // so reloading the invitee page can never fall back into an admin's session.
      if (supabase) {
        try {
          await supabase.auth.signOut({ scope: "local" });
        } catch (_) {}
      }
      try {
        window.sessionStorage.clear();
      } catch (_) {}

      showAuthView("register");
      await register.loadInvite(inviteToken);
      return;
    }

    // Default flow: restore existing admin session if valid, otherwise show Login
    if (supabase) {
      try {
        const { data } = await supabase.auth.getSession();
        if (data?.session?.user) {
          const adminProfile = await auth.verifyCurrentAdminProfile(
            data.session.user
          );
          if (adminProfile) {
            showDashboardView();
            await dashboard.activate(adminProfile);
            return;
          }
          await supabase.auth.signOut();
        }
      } catch (_) {}
    }

    showAuthView("login");
  }

  boot();
})();
