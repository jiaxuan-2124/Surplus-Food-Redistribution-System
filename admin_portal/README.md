# SecondPlate Admin Onboarding Portal

Standalone website for securely creating **Administrator** accounts using a secret server-verified Admin Invite Key.

## Setup (One-Time)
1. Run `supabase/migrations/04_admin_onboarding.sql` once in your **Supabase SQL Editor**.
   - Default invite key seeded: `SECONDPLATE-ADMIN-2026` (you can edit, rotate, or deactivate keys anytime in Supabase Table Editor → `admin_invite_codes`).
2. Copy `admin_portal/config.example.js` to `admin_portal/config.js` and fill in your `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` (same values as `supabase_config.json`).

## How to Open
- Double-click `admin_portal/index.html` to open it in Chrome/Brave/Edge, **or** run a quick local server:
  ```powershell
  python -m http.server 8090 --directory admin_portal
  ```
  and open `http://localhost:8090`.
- Once created, sign in with the new email & password in the main **SecondPlate** app to land directly on `AdminMainScreen`.
