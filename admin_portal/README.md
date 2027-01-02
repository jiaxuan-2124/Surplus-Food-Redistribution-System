# SecondPlate Staff Admin Portal (v2)

Standalone, OWASP-hardened web portal for inviting and onboarding **SecondPlate Administrators**.

## Security Highlights
- **Admin Login with Brute-Force Protection (OWASP A07):** Progressive server-side lockout (`3 failures -> 5 / 15 / 30 min`), generic error messages, 15-minute idle auto-logout, and optional server-verified **Cloudflare Turnstile CAPTCHA**.
- **Invitation-Only Registration (OWASP A01 / A02):** Opening the portal shows only Login. New admins can only register via a **256-bit single-use link** (stored only as a SHA-256 hash, locked to one email, expiring in 48 hours).
- **One Account Per Worker ID:** Enforces unique Worker ID (`B` + 9 digits, e.g. `B032415071`) at both UI and PostgreSQL `CHECK` + `UNIQUE` constraint level.
- **XSS & Header Hardening (OWASP A03 / A05):** Zero `innerHTML`, strict Cloudflare `_headers` (`CSP`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`, `HSTS`).
- **Audit Logging (OWASP A09):** Records logins, failed attempts, lockouts, invites created/revoked/resent, and new admin registrations.

---

## Setup Guide

### 1. Run Database Migration
Run `supabase/migrations/11_admin_portal_invites.sql` once in the **Supabase SQL Editor**.

### 2. Configure `admin_portal/config.js` (gitignored)
Copy `admin_portal/config.example.js` to `admin_portal/config.js` and fill in:
- `SUPABASE_URL`
- `SUPABASE_PUBLISHABLE_KEY`
- `PORTAL_URL` (e.g. `https://secondplate-admin.pages.dev`)
- `TURNSTILE_SITE_KEY` *(optional — enable Turnstile in Supabase Dashboard → Authentication → Bot and Abuse Protection)*

### 3. Deploy Google Mail Server (Gmail SMTP) Edge Function
To email invite links automatically via Gmail:
1. Enable 2-Step Verification on your Gmail account and create a **16-character Google App Password** (Google Account → Security → App Passwords).
2. Set the Supabase Edge Function secrets and deploy:
   ```powershell
   supabase secrets set GMAIL_USER="your_gmail@gmail.com" GMAIL_APP_PASSWORD="your_16_char_app_password" PORTAL_URL="https://secondplate-admin.pages.dev"
   supabase functions deploy send-admin-invites
   ```
*(If the Edge Function is not deployed yet, the portal automatically falls back to generating single-use links with **Copy Link** and **Send via Email** buttons.)*

### 4. Deploy to Cloudflare Pages
```powershell
npx wrangler pages deploy admin_portal --project-name=secondplate-admin
```
