// Invite-only Administrator Registration controller:
// - Only reachable via a valid single-use ?invite=TOKEN link
// - Strips the token from the URL bar immediately (history.replaceState)
// - Locks the email to the invited email address
// - Enforces unique Worker ID (matric format e.g. B032415071)
(() => {
  const S = window.SP_SECURITY;

  function initRegister({ supabase, turnstileSiteKey, onGoToLogin }) {
    const registerCard = document.getElementById("register-card");
    const verifyCard = document.getElementById("register-verify-card");
    const successCard = document.getElementById("register-success-card");
    const invalidCard = document.getElementById("invite-invalid-card");
    const invalidReasonEl = document.getElementById("invite-invalid-reason");
    const backToLoginBtn = document.getElementById("invalid-go-login-btn");
    const successLoginBtn = document.getElementById("success-go-login-btn");

    const verifyEmailLabel = document.getElementById("verify-email-label");
    const verifyAlertEl = document.getElementById("verify-alert");
    const verifyForm = document.getElementById("verify-otp-form");
    const verifyOtpInput = document.getElementById("verifyOtpCode");
    const verifySubmitBtn = document.getElementById("verify-submit-btn");
    const verifySubmitText = document.getElementById("verify-submit-text");
    const verifySubmitSpinner = document.getElementById("verify-submit-spinner");
    const verifyResendBtn = document.getElementById("verify-resend-btn");

    const form = document.getElementById("admin-register-form");
    const alertEl = document.getElementById("register-alert");
    const expiryEl = document.getElementById("register-invite-expiry");

    const emailInput = document.getElementById("regEmail");
    const workerIdInput = document.getElementById("regWorkerId");
    const fullNameInput = document.getElementById("regFullName");
    const usernameInput = document.getElementById("regUsername");
    const phoneInput = document.getElementById("regPhone");
    const phonePickerEl = document.getElementById("reg-phone-picker");
    const countryBtn = document.getElementById("reg-country-btn");
    const countryFlagEl = document.getElementById("reg-country-flag");
    const countryDialEl = document.getElementById("reg-country-dial");
    const countryDropdown = document.getElementById("reg-country-dropdown");
    const countrySearchInput = document.getElementById("reg-country-search");
    const countryListEl = document.getElementById("reg-country-list");
    const passwordInput = document.getElementById("regPassword");
    const confirmPasswordInput = document.getElementById("regConfirmPassword");

    let selectedCountry = S.COUNTRIES[0]; // Default: Malaysia (+60)

    function flagUrl(code) {
      return `https://flagcdn.com/w40/${String(code || "my").toLowerCase()}.png`;
    }

    function selectCountry(c) {
      selectedCountry = c;
      countryFlagEl.src = flagUrl(c.code);
      countryFlagEl.alt = c.code;
      countryDialEl.textContent = c.dial;
      phoneInput.placeholder = c.placeholder || "12 345 6789";
      closeCountryDropdown();
      phoneInput.focus();
    }

    function renderCountryList(query = "") {
      const q = query.trim().toLowerCase();
      S.clear(countryListEl);
      const matches = S.COUNTRIES.filter(
        (c) =>
          !q ||
          c.name.toLowerCase().includes(q) ||
          c.dial.includes(q) ||
          c.code.toLowerCase().includes(q)
      );
      if (matches.length === 0) {
        countryListEl.appendChild(
          S.el("li", { className: "country-empty", text: "No matching country found." })
        );
        return;
      }
      matches.forEach((c) => {
        const li = S.el(
          "li",
          {
            className:
              c.code === selectedCountry.code
                ? "country-option selected"
                : "country-option",
            role: "option",
            "aria-selected": c.code === selectedCountry.code ? "true" : "false",
            onClick: () => selectCountry(c),
          },
          [
            S.el("span", { className: "country-option-left" }, [
              S.el("img", {
                className: "country-flag-img",
                src: flagUrl(c.code),
                alt: c.code,
                width: "22",
                height: "15",
                loading: "lazy",
              }),
              S.el("span", { className: "country-option-name", text: c.name }),
            ]),
            S.el("span", { className: "country-option-dial", text: c.dial }),
          ]
        );
        countryListEl.appendChild(li);
      });
    }

    function openCountryDropdown() {
      countrySearchInput.value = "";
      renderCountryList("");
      countryDropdown.classList.remove("hidden");
      countryBtn.setAttribute("aria-expanded", "true");
      countrySearchInput.focus();
    }

    function closeCountryDropdown() {
      countryDropdown.classList.add("hidden");
      countryBtn.setAttribute("aria-expanded", "false");
    }

    countryBtn.addEventListener("click", () => {
      if (countryDropdown.classList.contains("hidden")) {
        openCountryDropdown();
      } else {
        closeCountryDropdown();
      }
    });

    countrySearchInput.addEventListener("input", () => {
      renderCountryList(countrySearchInput.value);
    });

    document.addEventListener("click", (e) => {
      if (!phonePickerEl.contains(e.target)) {
        closeCountryDropdown();
      }
    });

    // Keep digits & spaces only, strip leading 0 automatically
    phoneInput.addEventListener("input", () => {
      let val = phoneInput.value.replace(/[^\d\s-]/g, "");
      val = val.replace(/^0+/, "");
      phoneInput.value = val;
    });

    const reqLen = document.getElementById("req-len");
    const reqUpper = document.getElementById("req-upper");
    const reqSym = document.getElementById("req-sym");

    const submitBtn = document.getElementById("reg-submit-btn");
    const submitText = document.getElementById("reg-submit-text");
    const submitSpinner = document.getElementById("reg-submit-spinner");
    const captchaContainer = document.getElementById("register-turnstile");

    let activeToken = null;
    let lockedEmail = null;
    let pendingAccount = null;
    let resendCooldownId = null;
    let captchaToken = null;
    let captchaWidget = null;

    backToLoginBtn.addEventListener("click", () => onGoToLogin && onGoToLogin());
    successLoginBtn.addEventListener("click", () => onGoToLogin && onGoToLogin());

    // Keep digits only in 6-digit OTP box
    verifyOtpInput.addEventListener("input", () => {
      verifyOtpInput.value = verifyOtpInput.value.replace(/\D/g, "").slice(0, 6);
    });

    function startResendCooldown(seconds = 60) {
      if (resendCooldownId) {
        window.clearInterval(resendCooldownId);
        resendCooldownId = null;
      }
      let left = seconds;
      verifyResendBtn.disabled = true;
      verifyResendBtn.textContent = `Resend Code (${left}s)`;
      resendCooldownId = window.setInterval(() => {
        left -= 1;
        if (left <= 0) {
          window.clearInterval(resendCooldownId);
          resendCooldownId = null;
          verifyResendBtn.disabled = false;
          verifyResendBtn.textContent = "Resend Code";
        } else {
          verifyResendBtn.textContent = `Resend Code (${left}s)`;
        }
      }, 1000);
    }

    function showSuccessScreen({ fullName, workerId, email }) {
      document.getElementById("out-name").textContent = fullName;
      document.getElementById("out-worker-id").textContent = workerId;
      document.getElementById("out-email").textContent = email;
      document.getElementById("out-note").textContent =
        "Your email is verified. Open the SecondPlate app or sign in here with your email and password to access the Admin Dashboard.";
      registerCard.classList.add("hidden");
      verifyCard.classList.add("hidden");
      successCard.classList.remove("hidden");
    }

    verifyForm.addEventListener("submit", async (e) => {
      e.preventDefault();
      S.clearAlert(verifyAlertEl);
      if (!supabase || !pendingAccount) return;

      const code = verifyOtpInput.value.replace(/\D/g, "");
      if (code.length !== 6) {
        return S.showAlert(verifyAlertEl, "Please enter the 6-digit verification code.");
      }

      verifySubmitBtn.disabled = true;
      verifySubmitText.textContent = "Verifying...";
      verifySubmitSpinner.classList.remove("hidden");

      try {
        const { error } = await supabase.auth.verifyOtp({
          email: pendingAccount.email,
          token: code,
          type: "signup",
        });
        if (error) throw error;

        // Clear temporary browser session so user signs in cleanly
        try {
          await supabase.auth.signOut({ scope: "local" });
          window.sessionStorage.clear();
        } catch (_) {}

        const done = pendingAccount;
        pendingAccount = null;
        showSuccessScreen(done);
      } catch (err) {
        const msg = err?.message || "Invalid or expired verification code.";
        S.showAlert(verifyAlertEl, msg);
      } finally {
        verifySubmitBtn.disabled = false;
        verifySubmitText.textContent = "Verify Email & Finish";
        verifySubmitSpinner.classList.add("hidden");
      }
    });

    verifyResendBtn.addEventListener("click", async () => {
      S.clearAlert(verifyAlertEl);
      if (!supabase || !pendingAccount) return;
      verifyResendBtn.disabled = true;
      try {
        const { error } = await supabase.auth.resend({
          type: "signup",
          email: pendingAccount.email,
        });
        if (error) throw error;
        S.showAlert(
          verifyAlertEl,
          "A new 6-digit verification code has been sent to your email.",
          "success"
        );
        startResendCooldown(60);
      } catch (err) {
        S.showAlert(
          verifyAlertEl,
          err?.message || "Could not resend verification code. Please wait a moment."
        );
        verifyResendBtn.disabled = false;
      }
    });

    // Auto-uppercase Worker ID as the user types
    workerIdInput.addEventListener("input", () => {
      const pos = workerIdInput.selectionStart;
      workerIdInput.value = workerIdInput.value.toUpperCase().replace(/[^A-Z0-9]/g, "");
      if (pos !== null) {
        try {
          workerIdInput.setSelectionRange(pos, pos);
        } catch (_) {}
      }
    });

    // Live password strength checklist
    passwordInput.addEventListener("input", () => {
      const pw = passwordInput.value;
      reqLen.classList.toggle("met", pw.length >= 8);
      reqUpper.classList.toggle("met", /[A-Z]/.test(pw));
      reqSym.classList.toggle("met", S.SYMBOL_REGEX.test(pw));
    });

    function setLoading(loading) {
      submitBtn.disabled = loading;
      submitText.textContent = loading
        ? "Creating Administrator Account..."
        : "Create Administrator Account";
      submitSpinner.classList.toggle("hidden", !loading);
    }

    async function loadInvite(rawToken) {
      // Immediately strip token from address bar so it doesn't stay in browser history / Referer
      try {
        window.history.replaceState({}, document.title, window.location.pathname);
      } catch (_) {}

      activeToken = rawToken ? rawToken.trim() : "";
      lockedEmail = null;
      pendingAccount = null;
      S.clearAlert(alertEl);
      S.clearAlert(verifyAlertEl);
      registerCard.classList.add("hidden");
      verifyCard.classList.add("hidden");
      successCard.classList.add("hidden");
      invalidCard.classList.add("hidden");

      if (!supabase) {
        invalidReasonEl.textContent = "Portal configuration is missing.";
        invalidCard.classList.remove("hidden");
        return;
      }

      try {
        const { data, error } = await supabase.rpc("get_invite_info", {
          p_token: activeToken,
        });
        if (error) {
          throw error;
        }
        const row = Array.isArray(data) ? data[0] : data;
        if (!row || !row.is_valid) {
          invalidReasonEl.textContent =
            (row && row.reason) ||
            "This invitation link is invalid, expired, or has already been used.";
          invalidCard.classList.remove("hidden");
          return;
        }

        lockedEmail = String(row.email || "").toLowerCase();
        emailInput.value = lockedEmail;

        // Suggest username from locked email prefix
        const prefix = lockedEmail
          .split("@")[0]
          .replace(/[^a-zA-Z0-9_]/g, "")
          .toLowerCase();
        if (prefix && !usernameInput.value) {
          usernameInput.value = prefix;
        }

        expiryEl.textContent = row.expires_at
          ? `Invitation valid until ${S.formatDateTime(row.expires_at)}`
          : "Single-use invitation";

        if (turnstileSiteKey && !captchaWidget) {
          S.mountTurnstile(captchaContainer, turnstileSiteKey, {
            onToken: (t) => {
              captchaToken = t;
            },
            onExpire: () => {
              captchaToken = null;
            },
          }).then((w) => {
            captchaWidget = w;
          }).catch(() => {});
        }

        registerCard.classList.remove("hidden");
      } catch (err) {
        invalidReasonEl.textContent =
          err?.message || "Could not verify invitation link. Please contact an administrator.";
        invalidCard.classList.remove("hidden");
      }
    }

    form.addEventListener("submit", async (e) => {
      e.preventDefault();
      S.clearAlert(alertEl);
      if (!supabase || !activeToken || !lockedEmail) return;

      const workerId = workerIdInput.value.trim().toUpperCase();
      const fullName = fullNameInput.value.trim();
      const username = usernameInput.value.trim();
      const localDigits = phoneInput.value.replace(/\D/g, "").replace(/^0+/, "");
      const phone = `${selectedCountry.dial}${localDigits}`;
      const password = passwordInput.value;
      const confirmPassword = confirmPasswordInput.value;

      if (!S.WORKER_ID_REGEX.test(workerId)) {
        return S.showAlert(
          alertEl,
          "Worker ID must start with B followed by 9 digits (e.g. B032415071)."
        );
      }
      if (fullName.length < 2) {
        return S.showAlert(alertEl, "Please enter your employee / full name.");
      }
      if (username.length < 3) {
        return S.showAlert(alertEl, "Username must be at least 3 characters.");
      }
      if (selectedCountry.dial === "+60") {
        if (!/^\d{9,10}$/.test(localDigits)) {
          return S.showAlert(
            alertEl,
            "For Malaysia (+60), enter 9–10 digits without the leading 0 (e.g. 12 279 7865)."
          );
        }
      } else if (!S.PHONE_REGEX.test(phone)) {
        return S.showAlert(
          alertEl,
          "Please enter a valid phone number without the leading 0."
        );
      }
      if (
        password.length < 8 ||
        !/[A-Z]/.test(password) ||
        !S.SYMBOL_REGEX.test(password)
      ) {
        return S.showAlert(
          alertEl,
          "Password must be at least 8 characters with 1 uppercase letter and 1 symbol."
        );
      }
      if (password !== confirmPassword) {
        return S.showAlert(alertEl, "Passwords do not match.");
      }
      if (turnstileSiteKey && !captchaToken) {
        return S.showAlert(alertEl, "Please complete the security verification check.");
      }

      setLoading(true);
      try {
        // Pre-check Worker ID & username uniqueness (gated by valid invite token)
        // so the user gets an exact message instead of GoTrue's generic "Database error saving new user".
        const { data: availData, error: availErr } = await supabase.rpc(
          "check_admin_registration_availability",
          {
            p_token: activeToken,
            p_worker_id: workerId,
            p_username: username,
          }
        );
        if (!availErr) {
          const availRow = Array.isArray(availData) ? availData[0] : availData;
          if (availRow && !availRow.ok) {
            S.showAlert(
              alertEl,
              availRow.reason || "Registration details are not available."
            );
            return;
          }
        }

        const { data: signUpData, error: signUpErr } =
          await supabase.auth.signUp({
            email: lockedEmail,
            password,
            options: {
              ...(captchaToken ? { captchaToken } : {}),
              data: {
                role: "administrator",
                full_name: fullName,
                employee_name: fullName,
                username,
                phone,
                worker_id: workerId,
                admin_invite_token: activeToken,
              },
            },
          });

        if (captchaWidget) {
          captchaWidget.reset();
          captchaToken = null;
        }

        if (signUpErr) {
          throw signUpErr;
        }

        activeToken = null;
        const needsEmailConfirm = Boolean(signUpData?.user && !signUpData?.session);

        if (needsEmailConfirm) {
          pendingAccount = { fullName, workerId, email: lockedEmail };
          verifyEmailLabel.textContent = lockedEmail;
          verifyOtpInput.value = "";
          S.clearAlert(verifyAlertEl);
          registerCard.classList.add("hidden");
          verifyCard.classList.remove("hidden");
          startResendCooldown(60);
          verifyOtpInput.focus();
          return;
        }

        // Clear any temporary browser session created by signUp
        try {
          await supabase.auth.signOut({ scope: "local" });
          window.sessionStorage.clear();
        } catch (_) {}

        showSuccessScreen({ fullName, workerId, email: lockedEmail });
      } catch (err) {
        const msg = err?.message || "Could not create administrator account.";
        const lower = msg.toLowerCase();
        if (lower.includes("already registered")) {
          S.showAlert(alertEl, "This email is already registered in SecondPlate.");
        } else if (lower.includes("worker id")) {
          S.showAlert(alertEl, msg);
        } else if (lower.includes("users_username_key")) {
          S.showAlert(alertEl, "That username is already taken. Please choose another.");
        } else {
          S.showAlert(alertEl, msg);
        }
      } finally {
        setLoading(false);
      }
    });

    return { loadInvite };
  }

  window.SP_REGISTER = { initRegister };
})();
