// Supabase Edge Function: send-admin-invites
// Creates (or resends) single-use admin invitation links via Postgres RPCs
// and sends them automatically using Google Mail Server (Gmail SMTP).
//
// Required Supabase Secrets (set via `supabase secrets set`):
//   GMAIL_USER          = your Gmail address (e.g. secondplate.utem@gmail.com)
//   GMAIL_APP_PASSWORD  = 16-char Google App Password (NOT your normal Gmail password)
//   PORTAL_URL          = optional default portal URL (e.g. https://secondplate-admin.pages.dev)

import { createClient } from "npm:@supabase/supabase-js@2.49.4";
import nodemailer from "npm:nodemailer@6.9.16";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function jsonResponse(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function escapeHtml(text: string): string {
  return text
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&#39;");
}

function buildEmailHtml(inviteUrl: string, expiresAtIso: string): string {
  const safeUrl = escapeHtml(inviteUrl);
  const expiresLabel = new Date(expiresAtIso).toUTCString();
  return `
  <div style="font-family: 'Segoe UI', Arial, sans-serif; max-width: 560px; margin: 0 auto; background: #f6f8f2; padding: 24px; border-radius: 16px;">
    <div style="background: #1b432c; color: #ffffff; padding: 20px 24px; border-radius: 12px 12px 0 0;">
      <div style="font-size: 11px; letter-spacing: 1px; color: #c6e85b; font-weight: 700;">SECONDPLATE STAFF PORTAL</div>
      <h1 style="margin: 6px 0 0; font-size: 22px;">Administrator Invitation</h1>
    </div>
    <div style="background: #ffffff; padding: 24px; border: 1px solid #e2e8e0; border-top: none; border-radius: 0 0 12px 12px; color: #13251a;">
      <p style="margin-top: 0; line-height: 1.6;">
        You have been invited to create an <strong>Administrator</strong> account for the
        <strong>SecondPlate</strong> UTeM Campus Surplus Food Redistribution System.
      </p>
      <p style="line-height: 1.6;">
        Click the button below to complete your registration. You will need your
        <strong>Worker ID</strong> (matric format, e.g. <code>B032415071</code>).
      </p>
      <div style="text-align: center; margin: 26px 0;">
        <a href="${safeUrl}" style="display: inline-block; background: #1b432c; color: #ffffff; text-decoration: none; font-weight: 700; padding: 13px 26px; border-radius: 10px;">
          Accept Administrator Invitation
        </a>
      </div>
      <p style="font-size: 12px; color: #5a6b60; line-height: 1.5; word-break: break-all;">
        If the button does not work, copy and paste this link into your browser:<br />
        <a href="${safeUrl}" style="color: #1b432c;">${safeUrl}</a>
      </p>
      <hr style="border: none; border-top: 1px solid #e5ebe2; margin: 18px 0;" />
      <p style="font-size: 12px; color: #5a6b60; margin-bottom: 0;">
        This invitation link is <strong>single-use</strong>, locked to your email address, and expires on
        <strong>${escapeHtml(expiresLabel)}</strong>. Do not forward this email.
      </p>
    </div>
  </div>`;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return jsonResponse({ error: "Missing Authorization header" }, 401);
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
    if (!supabaseUrl || !supabaseAnonKey) {
      return jsonResponse({ error: "Supabase environment is not configured" }, 500);
    }

    // Act strictly as the calling authenticated admin (enforces is_admin() inside Postgres)
    const supabase = createClient(supabaseUrl, supabaseAnonKey, {
      global: { headers: { Authorization: authHeader } },
    });

    const payload = await req.json();
    const mode = payload?.mode === "resend" ? "resend" : "create";
    const basePortalUrl = String(
      payload?.portalUrl || Deno.env.get("PORTAL_URL") || ""
    ).replace(/\/+$/, "");

    if (!basePortalUrl || !/^https?:\/\//i.test(basePortalUrl)) {
      return jsonResponse({ error: "Valid portalUrl is required" }, 400);
    }

    type InviteResultRow = {
      email: string;
      status: string;
      message: string;
      invite_id: string | null;
      raw_token: string | null;
      expires_at: string | null;
    };

    let rows: InviteResultRow[] = [];

    if (mode === "resend") {
      const inviteId = String(payload?.inviteId || "").trim();
      if (!inviteId) {
        return jsonResponse({ error: "inviteId is required for resend" }, 400);
      }
      const { data, error } = await supabase.rpc("resend_admin_invite", {
        p_invite_id: inviteId,
      });
      if (error) {
        return jsonResponse({ error: error.message }, 400);
      }
      rows = (data ?? []).map((r: Record<string, unknown>) => ({
        email: String(r.email ?? ""),
        status: "created",
        message: "Invitation resent.",
        invite_id: r.invite_id ? String(r.invite_id) : null,
        raw_token: r.raw_token ? String(r.raw_token) : null,
        expires_at: r.expires_at ? String(r.expires_at) : null,
      }));
    } else {
      const emails = Array.isArray(payload?.emails)
        ? payload.emails.map((e: unknown) => String(e ?? ""))
        : [];
      if (emails.length === 0) {
        return jsonResponse({ error: "At least one email is required" }, 400);
      }
      const { data, error } = await supabase.rpc("create_admin_invites", {
        p_emails: emails,
      });
      if (error) {
        return jsonResponse({ error: error.message }, 400);
      }
      rows = (data ?? []) as InviteResultRow[];
    }

    // Configure Google Mail Server (Gmail SMTP) if secrets are present
    const gmailUser = Deno.env.get("GMAIL_USER")?.trim() || "";
    const gmailPass = Deno.env.get("GMAIL_APP_PASSWORD")?.trim() || "";
    const smtpConfigured = Boolean(gmailUser && gmailPass);

    const transporter = smtpConfigured
      ? nodemailer.createTransport({
          host: "smtp.gmail.com",
          port: 465,
          secure: true,
          auth: {
            user: gmailUser,
            pass: gmailPass,
          },
        })
      : null;

    const results = [];
    for (const row of rows) {
      const inviteUrl = row.raw_token
        ? `${basePortalUrl}/?invite=${encodeURIComponent(row.raw_token)}`
        : null;

      let emailSent = false;
      let emailError: string | null = null;

      if (row.status === "created" && inviteUrl) {
        if (!transporter) {
          emailError =
            "Gmail SMTP secrets (GMAIL_USER / GMAIL_APP_PASSWORD) are not configured yet. Use Copy Link or Send via Email.";
        } else {
          try {
            await transporter.sendMail({
              from: `"SecondPlate Admin Portal" <${gmailUser}>`,
              to: row.email,
              subject: "SecondPlate — Your Administrator Invitation",
              text:
                `You have been invited to register an Administrator account on SecondPlate.\n\n` +
                `Open your single-use invitation link (expires in 48 hours):\n${inviteUrl}\n\n` +
                `You will need your Worker ID (matric format, e.g. B032415071). Do not forward this link.`,
              html: buildEmailHtml(inviteUrl, row.expires_at ?? new Date().toISOString()),
            });
            emailSent = true;
          } catch (mailErr) {
            emailError =
              mailErr instanceof Error
                ? mailErr.message
                : "Failed to send via Gmail SMTP";
          }
        }
      }

      results.push({
        email: row.email,
        status: row.status,
        message: row.message,
        invite_id: row.invite_id,
        expires_at: row.expires_at,
        invite_url: inviteUrl,
        email_sent: emailSent,
        email_error: emailError,
      });
    }

    return jsonResponse({
      smtp_configured: smtpConfigured,
      results,
    });
  } catch (err) {
    return jsonResponse(
      { error: err instanceof Error ? err.message : "Unexpected server error" },
      500
    );
  }
});
