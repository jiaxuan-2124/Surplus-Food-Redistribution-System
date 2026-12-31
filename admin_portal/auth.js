// OWASP-aligned Admin Login controller:
// - Server-enforced progressive lockout (3 failures -> 5 / 15 / 30 min)
// - Optional server-verified Cloudflare Turnstile CAPTCHA
// - Generic error messages (never leaks whether an email exists or role)
// - Immediate sign-out + audit log if a non-admin authenticates
(() => {
  const S = window.SP_SECURITY;

  function initLogin({ supabase, turnstileSiteKey, onAdminAuthenticated }) {
    const form = document.getElementById("admin-login-form");
    const emailInput = document.getElementById("loginEmail");
    const passwordInput = document.getElementById("loginPassword");
    const alertEl = document.getElementById("login-alert");
    const lockBanner = document.getElementById("login-lock-banner");
    const submitBtn = document.getElementById("login-submit-btn");
    const submitText = document.getElementById("login-submit-text");
    const submitSpinner = document.getElementById("login-submit-spinner");
    const captchaContainer = document.getElementById("login-turnstile");

    let captchaToken = null;
    let captchaWidget = null;
    let lockCountdownId = null;
    let lockSecondsLeft = 0;

    if (turnstileSiteKey) {
      S.mountTurnstile(captchaContainer, turnstileSiteKey, {
        onToken: (t) => {
          captchaToken = t;
        },
        onExpire: () => {
          captchaToken = null;
        },
      }).then((w) => {
        captchaWidget = w;
      }).catch(() => {
        S.showAlert(alertEl, "Security verification widget failed to load. Please refresh.");
      });
    }

    function setLoading(loading) {
      submitBtn.disabled = loading || lockSecondsLeft > 0;
      submitText.textContent = loading ? "Signing In..." : "Sign In to Admin Portal";
      submitSpinner.classList.toggle("hidden", !loading);
    }

    function startLockCountdown(seconds) {
      if (lockCountdownId) {
        window.clearInterval(lockCountdownId);
        lockCountdownId = null;
      }
      lockSecondsLeft = Math.max(0, Math.floor(seconds));
      if (lockSecondsLeft <= 0) {
        lockBanner.classList.add("hidden");
        lockBanner.textContent = "";
        submitBtn.disabled = false;
        return;
      }

      const render = () => {
        lockBanner.textContent = `Too many failed attempts. Login locked for ${S.formatDuration(lockSecondsLeft)}.`;
        lockBanner.classList.remove("hidden");
        submitBtn.disabled = true;
      };
      render();

      lockCountdownId = window.setInterval(() => {
        lockSecondsLeft -= 1;
        if (lockSecondsLeft <= 0) {
          window.clearInterval(lockCountdownId);
          lockCountdownId = null;
          lockBanner.classList.add("hidden");
          lockBanner.textContent = "";
          submitBtn.disabled = false;
        } else {
          render();
        }
      }, 1000);
    }

    async function verifyCurrentAdminProfile(user) {
      const { data, error } = await supabase
        .from("users")
        .select("user_id, full_name, email, role")
        .eq("user_id", user.id)
        .maybeSingle();

      if (error || !data) return null;
      if (String(data.role || "").toLowerCase() !== "administrator") {
        return null;
      }
      return data;
    }

    form.addEventListener("submit", async (e) => {
      e.preventDefault();
      S.clearAlert(alertEl);
      if (!supabase) return;

      const email = emailInput.value.trim().toLowerCase();
      const password = passwordInput.value;

      if (!S.EMAIL_REGEX.test(email) || !password) {
        return S.showAlert(alertEl, "Please enter your administrator email and password.");
      }

      if (turnstileSiteKey && !captchaToken) {
        return S.showAlert(alertEl, "Please complete the security verification check.");
      }

      setLoading(true);
      try {
        // 1. Check server-side lockout BEFORE attempting auth
        const { data: lockData } = await supabase.rpc("portal_check_lock", {
          p_email: email,
        });
        const lockRow = Array.isArray(lockData) ? lockData[0] : lockData;
        if (lockRow && Number(lockRow.seconds_left) > 0) {
          startLockCountdown(Number(lockRow.seconds_left));
          S.showAlert(
            alertEl,
            "Too many failed login attempts. Please wait until the lockout timer finishes."
          );
          return;
        }

        // 2. Authenticate with Supabase Auth (passing Turnstile token if enabled)
        const signInPayload = {
          email,
          password,
          ...(captchaToken ? { options: { captchaToken } } : {}),
        };

        const { data: authData, error: authErr } =
          await supabase.auth.signInWithPassword(signInPayload);

        if (captchaWidget) {
          captchaWidget.reset();
          captchaToken = null;
        }

        if (authErr || !authData?.user) {
          const { data: failData } = await supabase.rpc("portal_record_failure", {
            p_email: email,
          });
          const failRow = Array.isArray(failData) ? failData[0] : failData;
          if (failRow && Number(failRow.seconds_left) > 0) {
            startLockCountdown(Number(failRow.seconds_left));
          }
          // Generic error message (OWASP A07 - never leak account existence)
          S.showAlert(alertEl, "Invalid email or password.");
          return;
        }

        // 3. Enforce administrator role (OWASP A01)
        const adminProfile = await verifyCurrentAdminProfile(authData.user);
        if (!adminProfile) {
          try {
            await supabase.rpc("portal_log_event", {
              p_action: "login_denied_non_admin",
              p_target: email,
            });
          } catch (_) {}
          await supabase.auth.signOut();
          const { data: failData } = await supabase.rpc("portal_record_failure", {
            p_email: email,
          });
          const failRow = Array.isArray(failData) ? failData[0] : failData;
          if (failRow && Number(failRow.seconds_left) > 0) {
            startLockCountdown(Number(failRow.seconds_left));
          }
          // Same generic message so non-admins cannot enumerate admin accounts
          S.showAlert(alertEl, "Invalid email or password.");
          return;
        }

        // 4. Verified admin -> clear failures & audit login_success
        try {
          await supabase.rpc("portal_clear_failures");
        } catch (_) {}

        passwordInput.value = "";
        startLockCountdown(0);
        onAdminAuthenticated(adminProfile);
      } catch (_) {
        S.showAlert(alertEl, "Unable to sign in right now. Please try again.");
      } finally {
        setLoading(false);
      }
    });

    return {
      verifyCurrentAdminProfile,
      showNotice(msg, type = "error") {
        S.showAlert(alertEl, msg, type);
      },
    };
  }

  window.SP_AUTH = { initLogin };
})();
