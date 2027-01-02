// Copy this file to config.js (which is gitignored) and fill in your values.
// Never put your Supabase service_role key or Gmail App Password here.
window.SECONDPLATE_CONFIG = {
  SUPABASE_URL: "https://YOUR-PROJECT-REF.supabase.co",
  SUPABASE_PUBLISHABLE_KEY: "sb_publishable_YOUR_KEY_HERE",

  // Optional: Public URL of this Admin Portal (used inside emailed invite links).
  // Leave empty to automatically use window.location.origin + window.location.pathname.
  PORTAL_URL: "",

  // Optional (Recommended for OWASP A07): Cloudflare Turnstile Site Key.
  // Enable Turnstile in Supabase Dashboard -> Authentication -> Bot and Abuse Protection.
  // Leave empty to run without CAPTCHA during local testing.
  TURNSTILE_SITE_KEY: "",
};
