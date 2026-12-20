(() => {
  const cfg = window.SECONDPLATE_CONFIG;
  const configWarning = document.getElementById("config-warning");
  const formCard = document.getElementById("form-card");
  const successCard = document.getElementById("success-card");
  const form = document.getElementById("admin-register-form");
  const formAlert = document.getElementById("form-alert");
  const submitBtn = document.getElementById("submit-btn");
  const submitText = document.getElementById("submit-text");
  const submitSpinner = document.getElementById("submit-spinner");

  const inviteInput = document.getElementById("inviteCode");
  const fullNameInput = document.getElementById("fullName");
  const emailInput = document.getElementById("email");
  const usernameInput = document.getElementById("username");
  const phoneInput = document.getElementById("phone");
  const passwordInput = document.getElementById("password");
  const confirmPasswordInput = document.getElementById("confirmPassword");

  const reqLen = document.getElementById("req-len");
  const reqUpper = document.getElementById("req-upper");
  const reqSym = document.getElementById("req-sym");

  let supabaseClient = null;
  if (!cfg || !cfg.SUPABASE_URL || !cfg.SUPABASE_PUBLISHABLE_KEY) {
    configWarning.classList.remove("hidden");
    submitBtn.disabled = true;
  } else {
    supabaseClient = window.supabase.createClient(
      cfg.SUPABASE_URL,
      cfg.SUPABASE_PUBLISHABLE_KEY
    );
  }

  // Show/hide password & invite key toggles
  document.querySelectorAll("[data-toggle-target]").forEach((btn) => {
    btn.addEventListener("click", () => {
      const target = document.getElementById(btn.dataset.toggleTarget);
      if (!target) return;
      const isPassword = target.type === "password";
      target.type = isPassword ? "text" : "password";
      btn.textContent = isPassword ? "Hide" : "Show";
    });
  });

  // Auto-suggest username from email if user hasn't typed one manually
  let usernameTouched = false;
  usernameInput.addEventListener("input", () => {
    usernameTouched = usernameInput.value.trim().length > 0;
  });
  emailInput.addEventListener("input", () => {
    if (!usernameTouched && emailInput.value.includes("@")) {
      const prefix = emailInput.value
        .split("@")[0]
        .replace(/[^a-zA-Z0-9_]/g, "")
        .toLowerCase();
      if (prefix) usernameInput.value = prefix;
    }
  });

  // Live password strength checklist (matches Flutter register_screen.dart)
  const symbolRegex = /[!@#$%^&*(),.?":{}|<>]/;
  passwordInput.addEventListener("input", () => {
    const pw = passwordInput.value;
    reqLen.classList.toggle("met", pw.length >= 8);
    reqUpper.classList.toggle("met", /[A-Z]/.test(pw));
    reqSym.classList.toggle("met", symbolRegex.test(pw));
  });

  function showAlert(message, type = "error") {
    formAlert.textContent = message;
    formAlert.className = `alert alert-${type}`;
  }

  function clearAlert() {
    formAlert.className = "alert hidden";
    formAlert.textContent = "";
  }

  function setLoading(loading) {
    submitBtn.disabled = loading;
    submitText.textContent = loading
      ? "Creating Administrator Account..."
      : "Create Administrator Account";
    submitSpinner.classList.toggle("hidden", !loading);
  }

  form.addEventListener("submit", async (e) => {
    e.preventDefault();
    clearAlert();
    if (!supabaseClient) return;

    const inviteCode = inviteInput.value.trim();
    const fullName = fullNameInput.value.trim();
    const email = emailInput.value.trim().toLowerCase();
    const username = usernameInput.value.trim();
    const phone = phoneInput.value.trim();
    const password = passwordInput.value;
    const confirmPassword = confirmPasswordInput.value;

    // Client-side validation
    if (!inviteCode) {
      return showAlert("Please enter the secret admin invite key.");
    }
    if (fullName.length < 2) {
      return showAlert("Please enter the employee / full name.");
    }
    if (!email || !email.includes("@")) {
      return showAlert("Please enter a valid work email address.");
    }
    if (username.length < 3) {
      return showAlert("Username must be at least 3 characters.");
    }
    if (!/^\+60\d{9,10}$/.test(phone)) {
      return showAlert("Phone must start with +60 followed by 9–10 digits.");
    }
    if (
      password.length < 8 ||
      !/[A-Z]/.test(password) ||
      !symbolRegex.test(password)
    ) {
      return showAlert(
        "Password must be at least 8 characters with 1 uppercase letter and 1 symbol."
      );
    }
    if (password !== confirmPassword) {
      return showAlert("Passwords do not match.");
    }

    setLoading(true);
    try {
      // 1. Validate secret invite code on Supabase BEFORE signing up
      const { data: isValidCode, error: rpcErr } = await supabaseClient.rpc(
        "validate_admin_invite_code",
        { p_code: inviteCode }
      );

      if (rpcErr) {
        if (rpcErr.message.toLowerCase().includes("validate_admin_invite_code")) {
          throw new Error(
            "Admin onboarding SQL is not set up in Supabase yet. Run supabase/migrations/04_admin_onboarding.sql first."
          );
        }
        throw rpcErr;
      }

      if (!isValidCode) {
        throw new Error(
          "Invalid, expired, or exhausted Admin Invite Key. Please check with the system owner."
        );
      }

      // 2. Create user directly with role = 'administrator'
      //    (Database trigger `trg_verify_admin_invite_on_user_insert` re-verifies the key server-side)
      const { data: signUpData, error: signUpErr } =
        await supabaseClient.auth.signUp({
          email,
          password,
          options: {
            data: {
              role: "administrator",
              full_name: fullName,
              employee_name: fullName,
              username,
              phone,
              admin_invite_code: inviteCode,
            },
          },
        });

      if (signUpErr) {
        throw signUpErr;
      }

      // 3. Keep portal session clean so another admin can be registered later
      await supabaseClient.auth.signOut();

      // 4. Show confirmation card
      document.getElementById("out-name").textContent = fullName;
      document.getElementById("out-email").textContent = email;

      const needsEmailConfirm =
        signUpData.user && !signUpData.session;
      document.getElementById("out-note").innerHTML = needsEmailConfirm
        ? "Please <strong>verify your email</strong> if email confirmation is enabled, then sign in on the <strong>SecondPlate</strong> app to open the Admin Dashboard."
        : "Open the <strong>SecondPlate</strong> app and sign in with this email and password to access the Admin Dashboard.";

      formCard.classList.add("hidden");
      successCard.classList.remove("hidden");
    } catch (err) {
      const msg = err?.message || "Could not create administrator account.";
      if (msg.toLowerCase().includes("already registered")) {
        showAlert("This email is already registered in SecondPlate.");
      } else if (msg.toLowerCase().includes("users_username_key")) {
        showAlert("That username is already taken. Please choose another.");
      } else {
        showAlert(msg);
      }
    } finally {
      setLoading(false);
    }
  });

  document
    .getElementById("create-another-btn")
    .addEventListener("click", () => {
      form.reset();
      usernameTouched = false;
      reqLen.classList.remove("met");
      reqUpper.classList.remove("met");
      reqSym.classList.remove("met");
      clearAlert();
      successCard.classList.add("hidden");
      formCard.classList.remove("hidden");
    });

  // Delayed, silky circular shade following the cursor on both panels
  function attachDelayedShade(panel, defaultXRatio = 0.5, defaultYRatio = 0.5) {
    if (!panel) return;
    let targetX = 0;
    let targetY = 0;
    let currentX = 0;
    let currentY = 0;
    let initialized = false;
    let rafId = null;

    function animateShade() {
      // Low easing factor (0.045) creates a smooth, noticeable trailing delay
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
      if (!rafId) {
        rafId = requestAnimationFrame(animateShade);
      }
    });

    panel.addEventListener("pointermove", (e) => {
      const rect = panel.getBoundingClientRect();
      targetX = e.clientX - rect.left;
      targetY = e.clientY - rect.top;
      if (!rafId) {
        rafId = requestAnimationFrame(animateShade);
      }
    });

    panel.addEventListener("pointerleave", () => {
      panel.classList.remove("is-hovering");
    });
  }

  attachDelayedShade(document.querySelector(".hero-panel"), 0.85, 0.12);
  attachDelayedShade(document.querySelector(".form-panel"), 0.5, 0.5);
})();
