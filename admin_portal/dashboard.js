// Post-login Admin Portal Dashboard:
// - Primary "+ Invite New Admin" button opening multi-email batch invite modal
//   (individual rows OR paste multiple emails; calls Gmail SMTP Edge Function
//    with automatic Copy-Link & Send-via-Email fallback)
// - Invitations tab (Pending / Used / Expired / Revoked + Resend & Revoke)
// - Admin Directory tab (Name, Email, Worker ID, Phone, Invited By, Joined)
// - Security Audit Log tab (OWASP A09)
// - 15-minute idle auto-logout countdown in header bar
(() => {
  const S = window.SP_SECURITY;

  function initDashboard({ supabase, onSignedOut }) {
    const adminNameEl = document.getElementById("dash-admin-name");
    const adminEmailEl = document.getElementById("dash-admin-email");
    const signOutBtn = document.getElementById("dash-signout-btn");
    const openInviteBtn = document.getElementById("open-invite-modal-btn");
    const refreshBtn = document.getElementById("dash-refresh-btn");
    const dashAlert = document.getElementById("dash-alert");

    // Tabs
    const tabBtns = Array.from(document.querySelectorAll("[data-dash-tab]"));
    const panelInvites = document.getElementById("tab-invites");
    const panelAdmins = document.getElementById("tab-admins");
    const panelAudit = document.getElementById("tab-audit");

    const invitesBody = document.getElementById("invites-table-body");
    const adminsBody = document.getElementById("admins-table-body");
    const auditBody = document.getElementById("audit-table-body");
    const invitesCountEl = document.getElementById("count-invites");
    const adminsCountEl = document.getElementById("count-admins");
    const auditCountEl = document.getElementById("count-audit");

    // Invite Modal
    const modalBackdrop = document.getElementById("invite-modal");
    const closeModalBtn = document.getElementById("close-invite-modal-btn");
    const modeRowsBtn = document.getElementById("invite-mode-rows");
    const modeBulkBtn = document.getElementById("invite-mode-bulk");
    const rowsWrap = document.getElementById("invite-rows-wrap");
    const bulkWrap = document.getElementById("invite-bulk-wrap");
    const rowsList = document.getElementById("invite-rows-list");
    const addRowBtn = document.getElementById("add-email-row-btn");
    const bulkTextarea = document.getElementById("invite-bulk-input");
    const modalAlert = document.getElementById("invite-modal-alert");
    const sendInvitesBtn = document.getElementById("send-invites-btn");
    const sendInvitesText = document.getElementById("send-invites-text");
    const sendInvitesSpinner = document.getElementById("send-invites-spinner");
    const resultsSection = document.getElementById("invite-results-section");
    const resultsBody = document.getElementById("invite-results-body");

    let inviteMode = "rows"; // "rows" | "bulk"
    let currentAdmin = null;

    // Tab switching
    function setActiveTab(name) {
      tabBtns.forEach((b) => {
        const active = b.dataset.dashTab === name;
        b.classList.toggle("active", active);
        b.setAttribute("aria-selected", active ? "true" : "false");
      });
      panelInvites.classList.toggle("hidden", name !== "invites");
      panelAdmins.classList.toggle("hidden", name !== "admins");
      panelAudit.classList.toggle("hidden", name !== "audit");
    }

    tabBtns.forEach((btn) => {
      btn.addEventListener("click", () => setActiveTab(btn.dataset.dashTab));
    });

    // Sign out
    signOutBtn.addEventListener("click", async () => {
      try {
        await supabase.rpc("portal_log_event", {
          p_action: "logout",
          p_target: currentAdmin?.email || null,
        });
      } catch (_) {}
      await supabase.auth.signOut();
      try {
        window.sessionStorage.clear();
      } catch (_) {}
      onSignedOut("You have been signed out.", "success");
    });

    refreshBtn.addEventListener("click", () => refreshAll());

    // Helper: invoke Gmail SMTP Edge Function, fallback to direct RPC if function isn't deployed
    async function dispatchInvites({ mode, emails, inviteId }) {
      const portalUrl = S.getPortalBaseUrl();
      try {
        const { data, error } = await supabase.functions.invoke("send-admin-invites", {
          body: mode === "resend" ? { mode: "resend", inviteId, portalUrl } : { mode: "create", emails, portalUrl },
        });
        if (!error && data && Array.isArray(data.results)) {
          return { viaEdgeFunction: true, smtpConfigured: Boolean(data.smtp_configured), results: data.results };
        }
      } catch (_) {
        // Fall through to direct RPC fallback below
      }

      // Direct Postgres RPC fallback (generates single-use links for Copy / mailto)
      if (mode === "resend") {
        const { data, error } = await supabase.rpc("resend_admin_invite", {
          p_invite_id: inviteId,
        });
        if (error) throw error;
        const rows = (data || []).map((r) => ({
          email: r.email,
          status: "created",
          message: "New invitation link created.",
          invite_id: r.invite_id,
          expires_at: r.expires_at,
          invite_url: r.raw_token
            ? `${portalUrl}/?invite=${encodeURIComponent(r.raw_token)}`
            : null,
          email_sent: false,
          email_error: "Auto-email Edge Function not deployed yet — use Copy Link or Send via Email.",
        }));
        return { viaEdgeFunction: false, smtpConfigured: false, results: rows };
      }

      const { data, error } = await supabase.rpc("create_admin_invites", {
        p_emails: emails,
      });
      if (error) throw error;
      const rows = (data || []).map((r) => ({
        email: r.email,
        status: r.status,
        message: r.message,
        invite_id: r.invite_id,
        expires_at: r.expires_at,
        invite_url: r.raw_token
          ? `${portalUrl}/?invite=${encodeURIComponent(r.raw_token)}`
          : null,
        email_sent: false,
        email_error:
          r.status === "created"
            ? "Auto-email Edge Function not deployed yet — use Copy Link or Send via Email."
            : null,
      }));
      return { viaEdgeFunction: false, smtpConfigured: false, results: rows };
    }

    function makeStatusBadge(status, emailSent) {
      const s = String(status || "").toLowerCase();
      if (s === "created" && emailSent) {
        return S.el("span", { className: "status-pill pill-green", text: "Emailed" });
      }
      if (s === "created") {
        return S.el("span", { className: "status-pill pill-amber", text: "Link Ready" });
      }
      if (s === "pending") {
        return S.el("span", { className: "status-pill pill-amber", text: "Pending" });
      }
      if (s === "used") {
        return S.el("span", { className: "status-pill pill-green", text: "Used" });
      }
      if (s === "expired") {
        return S.el("span", { className: "status-pill pill-muted", text: "Expired" });
      }
      if (s === "revoked") {
        return S.el("span", { className: "status-pill pill-red", text: "Revoked" });
      }
      return S.el("span", { className: "status-pill pill-red", text: s.replaceAll("_", " ") || "Error" });
    }

    function renderInviteResults(results) {
      S.clear(resultsBody);
      resultsSection.classList.remove("hidden");

      results.forEach((r) => {
        const actionsCell = S.el("td", {
          className: "actions-cell",
          dataset: { label: "Link" },
        });
        if (r.invite_url) {
          const copyBtn = S.el("button", {
            type: "button",
            className: "mini-btn",
            text: "Copy Link",
            onClick: async () => {
              await S.copyToClipboard(r.invite_url);
              copyBtn.textContent = "Copied!";
              window.setTimeout(() => {
                copyBtn.textContent = "Copy Link";
              }, 1800);
            },
          });
          actionsCell.appendChild(copyBtn);

          // Only show manual mailto fallback if automatic Gmail SMTP failed
          if (!r.email_sent) {
            const mailtoLink = S.el("a", {
              className: "mini-btn mini-btn-outline",
              href: S.buildMailtoUrl(r.email, r.invite_url),
              text: "Send via Email",
            });
            actionsCell.appendChild(mailtoLink);
          }
        } else {
          actionsCell.textContent = "—";
        }

        const noteText = r.email_sent
          ? `Invitation email sent to ${r.email} (check Inbox or Spam).`
          : r.email_error || r.message || "";

        const tr = S.el("tr", {}, [
          S.el("td", {
            className: "mono-cell",
            dataset: { label: "Email" },
            text: r.email,
          }),
          S.el("td", { dataset: { label: "Status" } }, [
            makeStatusBadge(r.status, r.email_sent),
          ]),
          S.el("td", {
            className: "muted-cell",
            dataset: { label: "Details" },
            text: noteText,
          }),
          actionsCell,
        ]);
        resultsBody.appendChild(tr);
      });

      // Scroll results into view so the admin immediately sees delivery feedback
      try {
        resultsSection.scrollIntoView({ behavior: "smooth", block: "nearest" });
      } catch (_) {}
    }

    // Multi-email row controls
    function addEmailRow(initialValue = "") {
      if (rowsList.children.length >= 20) {
        S.showAlert(modalAlert, "Maximum 20 invitations per batch.");
        return;
      }
      const input = S.el("input", {
        type: "email",
        className: "invite-email-input",
        placeholder: "staff@utem.edu.my",
        value: initialValue,
        autocomplete: "off",
      });
      const removeBtn = S.el("button", {
        type: "button",
        className: "row-remove-btn",
        text: "×",
        "aria-label": "Remove email row",
        onClick: () => {
          if (rowsList.children.length > 1) {
            rowDiv.remove();
          } else {
            input.value = "";
          }
        },
      });
      const rowDiv = S.el("div", { className: "email-row-item" }, [input, removeBtn]);
      rowsList.appendChild(rowDiv);
    }

    function setInviteMode(mode) {
      inviteMode = mode;
      modeRowsBtn.classList.toggle("active", mode === "rows");
      modeBulkBtn.classList.toggle("active", mode === "bulk");
      rowsWrap.classList.toggle("hidden", mode !== "rows");
      bulkWrap.classList.toggle("hidden", mode !== "bulk");
    }

    function openInviteModal() {
      S.clearAlert(modalAlert);
      S.clear(resultsBody);
      resultsSection.classList.add("hidden");
      S.clear(rowsList);
      addEmailRow();
      addEmailRow();
      bulkTextarea.value = "";
      setInviteMode("rows");
      modalBackdrop.classList.remove("hidden");
    }

    function closeInviteModal() {
      modalBackdrop.classList.add("hidden");
    }

    openInviteBtn.addEventListener("click", openInviteModal);
    closeModalBtn.addEventListener("click", closeInviteModal);
    modalBackdrop.addEventListener("click", (e) => {
      if (e.target === modalBackdrop) closeInviteModal();
    });
    modeRowsBtn.addEventListener("click", () => setInviteMode("rows"));
    modeBulkBtn.addEventListener("click", () => setInviteMode("bulk"));
    addRowBtn.addEventListener("click", () => addEmailRow());

    function collectEmails() {
      if (inviteMode === "bulk") {
        return bulkTextarea.value
          .split(/[\n,;]+/)
          .map((s) => s.trim().toLowerCase())
          .filter(Boolean);
      }
      return Array.from(rowsList.querySelectorAll("input.invite-email-input"))
        .map((inp) => inp.value.trim().toLowerCase())
        .filter(Boolean);
    }

    sendInvitesBtn.addEventListener("click", async () => {
      S.clearAlert(modalAlert);
      const emails = collectEmails();
      if (emails.length === 0) {
        return S.showAlert(modalAlert, "Please enter at least one email address.");
      }
      if (emails.length > 20) {
        return S.showAlert(modalAlert, "Maximum 20 invitations per batch.");
      }

      sendInvitesBtn.disabled = true;
      sendInvitesText.textContent = "Generating & Sending...";
      sendInvitesSpinner.classList.remove("hidden");

      try {
        const res = await dispatchInvites({ mode: "create", emails });
        renderInviteResults(res.results);
        const emailedRows = res.results.filter((r) => r.email_sent);
        const emailedCount = emailedRows.length;
        const createdCount = res.results.filter((r) => r.status === "created").length;
        if (emailedCount > 0) {
          const sentList = emailedRows.map((r) => r.email).join(", ");
          S.showAlert(
            modalAlert,
            `Invitation email sent to ${sentList}. Ask them to check their Inbox (or Spam folder).`,
            "success"
          );
        } else if (createdCount > 0) {
          S.showAlert(
            modalAlert,
            `Created ${createdCount} invitation link(s). Copy or send via email below.`,
            "success"
          );
        }
        await refreshAll();
      } catch (err) {
        S.showAlert(modalAlert, err?.message || "Could not create invitations.");
      } finally {
        sendInvitesBtn.disabled = false;
        sendInvitesText.textContent = "Send Invitations";
        sendInvitesSpinner.classList.add("hidden");
      }
    });

    // Data loaders
    async function loadInvitesTable() {
      const { data, error } = await supabase.rpc("list_admin_invites");
      if (error) throw error;
      const rows = data || [];
      invitesCountEl.textContent = String(rows.length);
      S.clear(invitesBody);

      if (rows.length === 0) {
        invitesBody.appendChild(
          S.el("tr", {}, [
            S.el("td", {
              colspan: "5",
              className: "empty-cell",
              text: "No invitations yet. Click \"Invite New Admin\" above to send your first invitation.",
            }),
          ])
        );
        return;
      }

      rows.forEach((inv) => {
        const actionsCell = S.el("td", {
          className: "actions-cell",
          dataset: { label: "Actions" },
        });
        if (inv.status === "pending" || inv.status === "expired") {
          const resendBtn = S.el("button", {
            type: "button",
            className: "mini-btn",
            text: "Resend",
            onClick: async () => {
              resendBtn.disabled = true;
              S.clearAlert(dashAlert);
              try {
                const res = await dispatchInvites({
                  mode: "resend",
                  inviteId: inv.invite_id,
                });
                openInviteModal();
                renderInviteResults(res.results);
                const first = res.results[0];
                if (first?.email_sent) {
                  S.showAlert(modalAlert, `Resent invitation email to ${first.email}.`, "success");
                } else {
                  S.showAlert(modalAlert, `Fresh link created for ${inv.email}.`, "success");
                }
                await refreshAll();
              } catch (err) {
                S.showAlert(dashAlert, err?.message || "Could not resend invitation.");
              } finally {
                resendBtn.disabled = false;
              }
            },
          });
          actionsCell.appendChild(resendBtn);
        }

        if (inv.status === "pending") {
          const revokeBtn = S.el("button", {
            type: "button",
            className: "mini-btn mini-btn-danger",
            text: "Revoke",
            onClick: async () => {
              revokeBtn.disabled = true;
              S.clearAlert(dashAlert);
              try {
                const { error: revErr } = await supabase.rpc("revoke_admin_invite", {
                  p_invite_id: inv.invite_id,
                });
                if (revErr) throw revErr;
                S.showAlert(dashAlert, `Invitation for ${inv.email} revoked.`, "success");
                await refreshAll();
              } catch (err) {
                S.showAlert(dashAlert, err?.message || "Could not revoke invitation.");
              } finally {
                revokeBtn.disabled = false;
              }
            },
          });
          actionsCell.appendChild(revokeBtn);
        }

        if (!actionsCell.hasChildNodes()) {
          actionsCell.textContent = "—";
        }

        const tr = S.el("tr", {}, [
          S.el("td", {
            className: "mono-cell",
            dataset: { label: "Email" },
            text: inv.email,
          }),
          S.el("td", { dataset: { label: "Status" } }, [
            makeStatusBadge(inv.status, false),
          ]),
          S.el("td", {
            className: "muted-cell",
            dataset: { label: "Invited By" },
            text: inv.invited_by_name || inv.invited_by_email || "System",
          }),
          S.el("td", {
            className: "muted-cell",
            dataset: { label: "Expires / Used" },
            text: inv.used_at
              ? `Used ${S.formatDateTime(inv.used_at)}`
              : S.formatDateTime(inv.expires_at),
          }),
          actionsCell,
        ]);
        invitesBody.appendChild(tr);
      });
    }

    async function loadAdminsTable() {
      const { data, error } = await supabase.rpc("list_admins");
      if (error) throw error;
      const rows = data || [];
      adminsCountEl.textContent = String(rows.length);
      S.clear(adminsBody);

      if (rows.length === 0) {
        adminsBody.appendChild(
          S.el("tr", {}, [
            S.el("td", { colspan: "5", className: "empty-cell", text: "No administrators found." }),
          ])
        );
        return;
      }

      rows.forEach((a) => {
        const tr = S.el("tr", {}, [
          S.el("td", {
            className: "mono-cell",
            dataset: { label: "Name" },
            text: a.full_name || "—",
          }),
          S.el("td", {
            className: "mono-cell",
            dataset: { label: "Email" },
            text: a.email || "—",
          }),
          S.el("td", { dataset: { label: "Worker ID" } }, [
            S.el("span", {
              className: a.worker_id ? "worker-pill" : "muted-cell",
              text: a.worker_id || "—",
            }),
          ]),
          S.el("td", {
            className: "muted-cell",
            dataset: { label: "Invited By" },
            text: a.invited_by_name || "Initial Admin",
          }),
          S.el("td", {
            className: "muted-cell",
            dataset: { label: "Joined" },
            text: S.formatDateTime(a.created_at),
          }),
        ]);
        adminsBody.appendChild(tr);
      });
    }

    async function loadAuditTable() {
      const { data, error } = await supabase.rpc("list_audit_log", { p_limit: 100 });
      if (error) throw error;
      const rows = data || [];
      auditCountEl.textContent = String(rows.length);
      S.clear(auditBody);

      if (rows.length === 0) {
        auditBody.appendChild(
          S.el("tr", {}, [
            S.el("td", { colspan: "4", className: "empty-cell", text: "No security events recorded yet." }),
          ])
        );
        return;
      }

      rows.forEach((ev) => {
        const isWarn =
          ev.action === "login_failed" ||
          ev.action === "account_locked" ||
          ev.action === "login_denied_non_admin" ||
          ev.action === "invite_revoked";
        const isGood =
          ev.action === "login_success" ||
          ev.action === "admin_registered" ||
          ev.action === "invite_created";

        const badgeClass = isWarn
          ? "status-pill pill-red"
          : isGood
          ? "status-pill pill-green"
          : "status-pill pill-muted";

        const tr = S.el("tr", {}, [
          S.el("td", {
            className: "muted-cell",
            dataset: { label: "Time" },
            text: S.formatDateTime(ev.created_at),
          }),
          S.el("td", { dataset: { label: "Event" } }, [
            S.el("span", {
              className: badgeClass,
              text: String(ev.action || "").replaceAll("_", " "),
            }),
          ]),
          S.el("td", {
            className: "mono-cell",
            dataset: { label: "Actor" },
            text: ev.actor_email || "—",
          }),
          S.el("td", {
            className: "mono-cell",
            dataset: { label: "Target" },
            text: ev.target || "—",
          }),
        ]);
        auditBody.appendChild(tr);
      });
    }

    async function refreshAll() {
      S.clearAlert(dashAlert);
      try {
        await Promise.all([
          loadInvitesTable(),
          loadAdminsTable(),
          loadAuditTable(),
        ]);
      } catch (err) {
        S.showAlert(
          dashAlert,
          err?.message ||
            "Could not load dashboard data. Make sure supabase/migrations/11_admin_portal_invites.sql has been run."
        );
      }
    }

    async function activate(adminProfile) {
      currentAdmin = adminProfile;
      adminNameEl.textContent = adminProfile.full_name || "Administrator";
      adminEmailEl.textContent = adminProfile.email || "";
      setActiveTab("invites");
      await refreshAll();
    }

    function deactivate() {
      closeInviteModal();
      currentAdmin = null;
    }

    return { activate, deactivate };
  }

  window.SP_DASHBOARD = { initDashboard };
})();
