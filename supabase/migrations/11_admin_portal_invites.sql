-- 11_admin_portal_invites.sql
-- Admin Portal v2: OWASP-aligned Admin Login Lockout, Single-Use Hashed Email Invites,
-- Unique Worker ID (matric format e.g. B032415071), Admin Directory, and Audit Logging.
-- Run once in Supabase SQL Editor. Safe to re-run (idempotent).

create extension if not exists pgcrypto;

--------------------------------------------------------------------------------
-- 1. CLEAN UP LEGACY SHARED INVITE-KEY SYSTEM (from 04_admin_onboarding.sql)
--------------------------------------------------------------------------------
drop function if exists public.validate_admin_invite_code(text);
drop table if exists public.admin_invite_codes;

--------------------------------------------------------------------------------
-- 2. WORKER ID ON public.administrators (one worker = one admin account)
--------------------------------------------------------------------------------
alter table public.administrators
  add column if not exists worker_id text;

alter table public.administrators
  drop constraint if exists administrators_worker_id_format_check;

alter table public.administrators
  add constraint administrators_worker_id_format_check
  check (worker_id is null or worker_id ~ '^B[0-9]{9}$');

create unique index if not exists idx_administrators_worker_id_unique
  on public.administrators (upper(worker_id))
  where worker_id is not null;

--------------------------------------------------------------------------------
-- 3. AUDIT LOG TABLE (OWASP A09: Security Logging & Monitoring)
--    Append-only via SECURITY DEFINER functions; readable only by admins.
--------------------------------------------------------------------------------
create table if not exists public.admin_audit_log (
  log_id uuid primary key default gen_random_uuid(),
  actor_id uuid references public.users(user_id) on delete set null,
  actor_email text,
  action text not null,
  target text,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default timezone('utc'::text, now())
);

alter table public.admin_audit_log enable row level security;

drop policy if exists "Admins can read admin_audit_log" on public.admin_audit_log;
create policy "Admins can read admin_audit_log"
  on public.admin_audit_log for select
  to authenticated
  using (public.is_admin());

create index if not exists idx_admin_audit_log_created_at
  on public.admin_audit_log (created_at desc);

create or replace function public._write_admin_audit(
  p_actor_id uuid,
  p_actor_email text,
  p_action text,
  p_target text default null,
  p_details jsonb default '{}'::jsonb
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.admin_audit_log (actor_id, actor_email, action, target, details)
  values (p_actor_id, lower(nullif(trim(coalesce(p_actor_email, '')), '')), p_action, p_target, coalesce(p_details, '{}'::jsonb));
end;
$$;

revoke all on function public._write_admin_audit(uuid, text, text, text, jsonb) from public, anon, authenticated;

--------------------------------------------------------------------------------
-- 4. INDEPENDENT PORTAL LOGIN LOCKOUT (OWASP A07: Brute-Force Protection)
--    3 failed attempts -> 5 min / 15 min / 30 min progressive lockout.
--------------------------------------------------------------------------------
create table if not exists public.admin_portal_login_attempts (
  email text primary key,
  failed_attempts int not null default 0,
  lock_count int not null default 0,
  locked_until timestamptz,
  last_failed_at timestamptz not null default timezone('utc'::text, now())
);

alter table public.admin_portal_login_attempts enable row level security;

create or replace function public.portal_check_lock(p_email text)
returns table (attempts int, seconds_left int)
language sql
security definer
set search_path = public
stable
as $$
  select
    coalesce(a.failed_attempts, 0),
    greatest(coalesce(ceil(extract(epoch from (a.locked_until - timezone('utc'::text, now()))))::int, 0), 0)
  from (select 1) d
  left join public.admin_portal_login_attempts a
    on a.email = lower(trim(coalesce(p_email, '')));
$$;

create or replace function public.portal_record_failure(p_email text)
returns table (attempts int, seconds_left int)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_email text := lower(trim(coalesce(p_email, '')));
  v_row public.admin_portal_login_attempts;
  v_now timestamptz := timezone('utc'::text, now());
  v_minutes int;
  v_secs int;
begin
  if v_email = '' then
    return query select 0, 0;
    return;
  end if;

  -- Reset stale failure history after 24 hours of no failures
  update public.admin_portal_login_attempts
  set failed_attempts = 0, lock_count = 0, locked_until = null
  where email = v_email
    and last_failed_at < v_now - interval '1 day'
    and (locked_until is null or locked_until < v_now);

  select * into v_row
  from public.admin_portal_login_attempts
  where email = v_email
  for update;

  if found and v_row.locked_until is not null and v_row.locked_until > v_now then
    v_secs := ceil(extract(epoch from (v_row.locked_until - v_now)))::int;
    return query select v_row.failed_attempts, greatest(v_secs, 0);
    return;
  end if;

  insert into public.admin_portal_login_attempts as a (email, failed_attempts, last_failed_at)
  values (v_email, 1, v_now)
  on conflict (email) do update
    set failed_attempts = a.failed_attempts + 1,
        last_failed_at = v_now
  returning * into v_row;

  perform public._write_admin_audit(
    null, v_email, 'login_failed', v_email,
    jsonb_build_object('attempts', v_row.failed_attempts)
  );

  if v_row.failed_attempts >= 3 then
    v_minutes := case v_row.lock_count when 0 then 5 when 1 then 15 else 30 end;
    update public.admin_portal_login_attempts
    set lock_count = lock_count + 1,
        locked_until = v_now + make_interval(mins => v_minutes)
    where email = v_email
    returning * into v_row;

    perform public._write_admin_audit(
      null, v_email, 'account_locked', v_email,
      jsonb_build_object('lock_minutes', v_minutes, 'lock_count', v_row.lock_count)
    );
  end if;

  v_secs := greatest(coalesce(ceil(extract(epoch from (v_row.locked_until - v_now)))::int, 0), 0);
  return query select v_row.failed_attempts, v_secs;
end;
$$;

create or replace function public.portal_clear_failures()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_email text;
begin
  if v_uid is null then
    return;
  end if;

  select lower(email) into v_email from auth.users where id = v_uid;
  if v_email is not null then
    delete from public.admin_portal_login_attempts where email = v_email;
    if public.is_admin() then
      perform public._write_admin_audit(v_uid, v_email, 'login_success', v_email, '{}'::jsonb);
    end if;
  end if;
end;
$$;

create or replace function public.portal_log_event(
  p_action text,
  p_target text default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_email text;
begin
  if p_action not in ('logout', 'idle_logout', 'login_denied_non_admin') then
    raise exception 'Unsupported audit action';
  end if;

  if v_uid is not null then
    select lower(email) into v_email from auth.users where id = v_uid;
  end if;

  perform public._write_admin_audit(v_uid, coalesce(v_email, p_target), p_action, p_target, '{}'::jsonb);
end;
$$;

revoke all on function public.portal_check_lock(text) from public;
revoke all on function public.portal_record_failure(text) from public;
revoke all on function public.portal_clear_failures() from public;
revoke all on function public.portal_log_event(text, text) from public;

grant execute on function public.portal_check_lock(text) to anon, authenticated;
grant execute on function public.portal_record_failure(text) to anon, authenticated;
grant execute on function public.portal_clear_failures() to authenticated;
grant execute on function public.portal_log_event(text, text) to authenticated;

--------------------------------------------------------------------------------
-- 5. SINGLE-USE HASHED ADMIN INVITES TABLE
--    Raw 256-bit tokens are NEVER stored; only SHA-256 hex hashes are persisted.
--------------------------------------------------------------------------------
create table if not exists public.admin_invites (
  invite_id uuid primary key default gen_random_uuid(),
  email text not null,
  token_hash text unique not null,
  invited_by uuid references public.users(user_id) on delete set null,
  created_at timestamptz not null default timezone('utc'::text, now()),
  expires_at timestamptz not null default (timezone('utc'::text, now()) + interval '48 hours'),
  used_at timestamptz,
  used_by uuid references public.users(user_id) on delete set null,
  revoked_at timestamptz
);

alter table public.admin_invites enable row level security;

-- Only one pending (unused & unrevoked) invite per email at a time
create unique index if not exists idx_admin_invites_one_pending_email
  on public.admin_invites (lower(email))
  where used_at is null and revoked_at is null;

create index if not exists idx_admin_invites_created_at
  on public.admin_invites (created_at desc);

--------------------------------------------------------------------------------
-- 6. RPC: create_admin_invites(p_emails text[])
--    Admin-only batch invite generator (max 20/batch, max 50/admin/24h).
--    Returns each raw token ONCE for emailing / copying.
--------------------------------------------------------------------------------
create or replace function public.create_admin_invites(p_emails text[])
returns table (
  email text,
  status text,
  message text,
  invite_id uuid,
  raw_token text,
  expires_at timestamptz
)
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_uid uuid := auth.uid();
  v_actor_email text;
  v_now timestamptz := timezone('utc'::text, now());
  v_daily_count int;
  v_raw text;
  v_clean text;
  v_seen text[] := '{}';
  v_token text;
  v_hash text;
  v_new_id uuid;
  v_exp timestamptz;
begin
  if v_uid is null or not public.is_admin() then
    raise exception 'Administrators only.';
  end if;

  if p_emails is null or array_length(p_emails, 1) is null then
    raise exception 'Please provide at least one email address.';
  end if;

  if array_length(p_emails, 1) > 20 then
    raise exception 'Maximum 20 invitations per batch.';
  end if;

  select lower(u.email) into v_actor_email from public.users u where u.user_id = v_uid;

  select count(*) into v_daily_count
  from public.admin_invites i
  where i.invited_by = v_uid
    and i.created_at > v_now - interval '24 hours';

  foreach v_raw in array p_emails loop
    v_clean := lower(trim(coalesce(v_raw, '')));

    if v_clean = '' then
      continue;
    end if;

    if v_clean = any(v_seen) then
      email := v_clean;
      status := 'duplicate_in_batch';
      message := 'Duplicate email in this batch.';
      invite_id := null;
      raw_token := null;
      expires_at := null;
      return next;
      continue;
    end if;
    v_seen := array_append(v_seen, v_clean);

    -- Basic RFC-safe email check
    if v_clean !~ '^[a-z0-9._%+\-]+@[a-z0-9.\-]+\.[a-z]{2,}$' then
      email := v_clean;
      status := 'invalid';
      message := 'Invalid email address format.';
      invite_id := null;
      raw_token := null;
      expires_at := null;
      return next;
      continue;
    end if;

    if v_daily_count >= 50 then
      email := v_clean;
      status := 'rate_limited';
      message := 'Daily limit (50 invites / 24h) reached.';
      invite_id := null;
      raw_token := null;
      expires_at := null;
      return next;
      continue;
    end if;

    -- Already registered user?
    if exists (select 1 from public.users u where lower(u.email) = v_clean)
       or exists (select 1 from auth.users au where lower(au.email) = v_clean) then
      email := v_clean;
      status := 'already_registered';
      message := 'An account with this email already exists.';
      invite_id := null;
      raw_token := null;
      expires_at := null;
      return next;
      continue;
    end if;

    -- Auto-revoke expired unrevoked invites for this email so a fresh one can be issued
    update public.admin_invites ai
    set revoked_at = v_now
    where lower(ai.email) = v_clean
      and ai.used_at is null
      and ai.revoked_at is null
      and ai.expires_at <= v_now;

    -- Active pending invite already exists?
    if exists (
      select 1 from public.admin_invites ai
      where lower(ai.email) = v_clean
        and ai.used_at is null
        and ai.revoked_at is null
        and ai.expires_at > v_now
    ) then
      email := v_clean;
      status := 'already_invited';
      message := 'Active pending invitation already exists (use Resend or Revoke).';
      invite_id := null;
      raw_token := null;
      expires_at := null;
      return next;
      continue;
    end if;

    -- Generate 256-bit cryptographically random token and store only SHA-256 hash
    v_token := encode(gen_random_bytes(32), 'hex');
    v_hash := encode(digest(v_token, 'sha256'), 'hex');
    v_exp := v_now + interval '48 hours';

    insert into public.admin_invites (email, token_hash, invited_by, expires_at)
    values (v_clean, v_hash, v_uid, v_exp)
    returning public.admin_invites.invite_id into v_new_id;

    v_daily_count := v_daily_count + 1;

    perform public._write_admin_audit(
      v_uid, v_actor_email, 'invite_created', v_clean,
      jsonb_build_object('invite_id', v_new_id, 'expires_at', v_exp)
    );

    email := v_clean;
    status := 'created';
    message := 'Invitation created.';
    invite_id := v_new_id;
    raw_token := v_token;
    expires_at := v_exp;
    return next;
  end loop;
end;
$$;

--------------------------------------------------------------------------------
-- 7. PUBLIC RPC: get_invite_info(p_token text)
--    Validates a raw invite token from the URL and returns ONLY the locked email.
--------------------------------------------------------------------------------
create or replace function public.get_invite_info(p_token text)
returns table (
  is_valid boolean,
  email text,
  expires_at timestamptz,
  reason text
)
language plpgsql
security definer
set search_path = public, extensions
stable
as $$
declare
  v_clean text := trim(coalesce(p_token, ''));
  v_hash text;
  v_row public.admin_invites;
  v_now timestamptz := timezone('utc'::text, now());
begin
  if length(v_clean) < 32 then
    return query select false, null::text, null::timestamptz, 'Invalid or missing invitation link.';
    return;
  end if;

  v_hash := encode(digest(v_clean, 'sha256'), 'hex');

  select * into v_row
  from public.admin_invites
  where token_hash = v_hash;

  if not found then
    return query select false, null::text, null::timestamptz, 'Invitation link is invalid or does not exist.';
    return;
  end if;

  if v_row.used_at is not null then
    return query select false, null::text, null::timestamptz, 'This invitation link has already been used.';
    return;
  end if;

  if v_row.revoked_at is not null then
    return query select false, null::text, null::timestamptz, 'This invitation link has been revoked by an administrator.';
    return;
  end if;

  if v_row.expires_at <= v_now then
    return query select false, null::text, null::timestamptz, 'This invitation link has expired. Ask an administrator to resend it.';
    return;
  end if;

  return query select true, v_row.email, v_row.expires_at, 'ok'::text;
end;
$$;

--------------------------------------------------------------------------------
-- 7B. INVITE-GATED PRE-CHECK RPC: check_admin_registration_availability
--     Requires a valid pending invite token so strangers cannot enumerate
--     Worker IDs or usernames. Gives clear errors before auth.signUp() runs
--     (since Supabase Auth wraps trigger exceptions as "Database error saving new user").
--------------------------------------------------------------------------------
create or replace function public.check_admin_registration_availability(
  p_token text,
  p_worker_id text,
  p_username text
)
returns table (
  ok boolean,
  reason text
)
language plpgsql
security definer
set search_path = public, extensions
stable
as $$
declare
  v_clean_token text := trim(coalesce(p_token, ''));
  v_worker text := upper(trim(coalesce(p_worker_id, '')));
  v_user text := trim(coalesce(p_username, ''));
  v_hash text;
  v_now timestamptz := timezone('utc'::text, now());
begin
  if length(v_clean_token) < 32 then
    return query select false, 'Invalid or missing invitation link.';
    return;
  end if;

  v_hash := encode(digest(v_clean_token, 'sha256'), 'hex');

  if not exists (
    select 1 from public.admin_invites
    where token_hash = v_hash
      and used_at is null
      and revoked_at is null
      and expires_at > v_now
  ) then
    return query select false, 'This invitation link is invalid, expired, revoked, or already used.';
    return;
  end if;

  if v_worker !~ '^B[0-9]{9}$' then
    return query select false, 'Worker ID must start with B followed by 9 digits (e.g. B032415071).';
    return;
  end if;

  if exists (
    select 1 from public.administrators a
    where upper(a.worker_id) = v_worker
  ) then
    return query select false, 'This Worker ID is already registered to an administrator account. Each worker can only have one admin account.';
    return;
  end if;

  if exists (
    select 1 from public.users u
    where lower(u.username) = lower(v_user)
  ) then
    return query select false, 'That username is already taken. Please choose another.';
    return;
  end if;

  return query select true, 'ok'::text;
end;
$$;

revoke all on function public.check_admin_registration_availability(text, text, text) from public;
grant execute on function public.check_admin_registration_availability(text, text, text) to anon, authenticated;

--------------------------------------------------------------------------------
-- 8. ADMIN DASHBOARD RPCs: list / revoke / resend / directory / audit log
--------------------------------------------------------------------------------
create or replace function public.list_admin_invites()
returns table (
  invite_id uuid,
  email text,
  status text,
  invited_by_name text,
  invited_by_email text,
  created_at timestamptz,
  expires_at timestamptz,
  used_at timestamptz,
  revoked_at timestamptz
)
language plpgsql
security definer
set search_path = public
stable
as $$
declare
  v_now timestamptz := timezone('utc'::text, now());
begin
  if auth.uid() is null or not public.is_admin() then
    raise exception 'Administrators only.';
  end if;

  return query
  select
    ai.invite_id,
    ai.email,
    case
      when ai.used_at is not null then 'used'
      when ai.revoked_at is not null then 'revoked'
      when ai.expires_at <= v_now then 'expired'
      else 'pending'
    end as status,
    u.full_name as invited_by_name,
    u.email as invited_by_email,
    ai.created_at,
    ai.expires_at,
    ai.used_at,
    ai.revoked_at
  from public.admin_invites ai
  left join public.users u on u.user_id = ai.invited_by
  order by ai.created_at desc
  limit 100;
end;
$$;

create or replace function public.revoke_admin_invite(p_invite_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_actor_email text;
  v_target_email text;
begin
  if v_uid is null or not public.is_admin() then
    raise exception 'Administrators only.';
  end if;

  select lower(u.email) into v_actor_email from public.users u where u.user_id = v_uid;

  update public.admin_invites
  set revoked_at = timezone('utc'::text, now())
  where invite_id = p_invite_id
    and used_at is null
    and revoked_at is null
  returning email into v_target_email;

  if not found then
    raise exception 'Invitation not found or cannot be revoked.';
  end if;

  perform public._write_admin_audit(
    v_uid, v_actor_email, 'invite_revoked', v_target_email,
    jsonb_build_object('invite_id', p_invite_id)
  );
end;
$$;

create or replace function public.resend_admin_invite(p_invite_id uuid)
returns table (
  invite_id uuid,
  email text,
  raw_token text,
  expires_at timestamptz
)
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_uid uuid := auth.uid();
  v_actor_email text;
  v_old public.admin_invites;
  v_now timestamptz := timezone('utc'::text, now());
  v_token text;
  v_hash text;
  v_new_id uuid;
  v_exp timestamptz;
begin
  if v_uid is null or not public.is_admin() then
    raise exception 'Administrators only.';
  end if;

  select * into v_old from public.admin_invites where public.admin_invites.invite_id = p_invite_id;
  if not found then
    raise exception 'Invitation not found.';
  end if;

  if v_old.used_at is not null then
    raise exception 'Cannot resend an invitation that has already been used.';
  end if;

  if exists (select 1 from public.users u where lower(u.email) = lower(v_old.email)) then
    raise exception 'An account with this email already exists.';
  end if;

  -- Revoke the old pending invite so only the new token is valid
  update public.admin_invites
  set revoked_at = v_now
  where lower(public.admin_invites.email) = lower(v_old.email)
    and used_at is null
    and revoked_at is null;

  v_token := encode(gen_random_bytes(32), 'hex');
  v_hash := encode(digest(v_token, 'sha256'), 'hex');
  v_exp := v_now + interval '48 hours';

  insert into public.admin_invites (email, token_hash, invited_by, expires_at)
  values (lower(v_old.email), v_hash, v_uid, v_exp)
  returning public.admin_invites.invite_id into v_new_id;

  select lower(u.email) into v_actor_email from public.users u where u.user_id = v_uid;
  perform public._write_admin_audit(
    v_uid, v_actor_email, 'invite_resent', lower(v_old.email),
    jsonb_build_object('old_invite_id', p_invite_id, 'new_invite_id', v_new_id)
  );

  return query select v_new_id, lower(v_old.email), v_token, v_exp;
end;
$$;

create or replace function public.list_admins()
returns table (
  user_id uuid,
  full_name text,
  email text,
  username text,
  phone_number text,
  worker_id text,
  created_at timestamptz,
  invited_by_name text
)
language plpgsql
security definer
set search_path = public
stable
as $$
begin
  if auth.uid() is null or not public.is_admin() then
    raise exception 'Administrators only.';
  end if;

  return query
  select
    u.user_id,
    u.full_name,
    u.email,
    u.username,
    u.phone_number,
    a.worker_id,
    u.created_at,
    inviter.full_name as invited_by_name
  from public.users u
  left join public.administrators a on a.user_id = u.user_id
  left join public.admin_invites ai on ai.used_by = u.user_id
  left join public.users inviter on inviter.user_id = ai.invited_by
  where lower(u.role) = 'administrator'
  order by u.created_at desc;
end;
$$;

create or replace function public.list_audit_log(p_limit int default 100)
returns table (
  log_id uuid,
  actor_email text,
  action text,
  target text,
  details jsonb,
  created_at timestamptz
)
language plpgsql
security definer
set search_path = public
stable
as $$
begin
  if auth.uid() is null or not public.is_admin() then
    raise exception 'Administrators only.';
  end if;

  return query
  select
    l.log_id,
    l.actor_email,
    l.action,
    l.target,
    l.details,
    l.created_at
  from public.admin_audit_log l
  order by l.created_at desc
  limit greatest(1, least(coalesce(p_limit, 100), 250));
end;
$$;

revoke all on function public.create_admin_invites(text[]) from public;
revoke all on function public.get_invite_info(text) from public;
revoke all on function public.list_admin_invites() from public;
revoke all on function public.revoke_admin_invite(uuid) from public;
revoke all on function public.resend_admin_invite(uuid) from public;
revoke all on function public.list_admins() from public;
revoke all on function public.list_audit_log(int) from public;

grant execute on function public.create_admin_invites(text[]) to authenticated;
grant execute on function public.get_invite_info(text) to anon, authenticated;
grant execute on function public.list_admin_invites() to authenticated;
grant execute on function public.revoke_admin_invite(uuid) to authenticated;
grant execute on function public.resend_admin_invite(uuid) to authenticated;
grant execute on function public.list_admins() to authenticated;
grant execute on function public.list_audit_log(int) to authenticated;

--------------------------------------------------------------------------------
-- 9. DATABASE-LEVEL SECURITY GUARD ON public.users INSERT & auth.users SYNC
--    BEFORE INSERT validates the single-use invite token + unique Worker ID.
--    AFTER INSERT marks the invite as used (once public.users row exists for FK)
--    and writes the admin_registered audit log entry.
--------------------------------------------------------------------------------
create or replace function public.verify_admin_invite_on_user_insert()
returns trigger
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_token text;
  v_worker_id text;
  v_hash text;
  v_now timestamptz := timezone('utc'::text, now());
begin
  if lower(coalesce(new.role, '')) <> 'administrator' then
    return new;
  end if;

  -- Skip if this is an ON CONFLICT DO UPDATE for an existing user row
  if exists (select 1 from public.users u where u.user_id = new.user_id) then
    return new;
  end if;

  -- Allow service_role (Supabase SQL Editor) or already-authenticated admin
  if current_setting('request.jwt.claim.role', true) = 'service_role' then
    return new;
  end if;

  if auth.uid() is not null and public.is_admin() then
    return new;
  end if;

  -- Read invite token and Worker ID from auth.users metadata
  select
    trim(coalesce(raw_user_meta_data->>'admin_invite_token', '')),
    upper(trim(coalesce(raw_user_meta_data->>'worker_id', '')))
  into v_token, v_worker_id
  from auth.users
  where id = new.user_id;

  if v_token is null or length(v_token) < 32 then
    raise exception 'A valid administrator invitation link is required.';
  end if;

  if v_worker_id is null or v_worker_id !~ '^B[0-9]{9}$' then
    raise exception 'Worker ID must follow matric format (e.g. B032415071).';
  end if;

  if exists (
    select 1 from public.administrators a
    where upper(a.worker_id) = v_worker_id
  ) then
    raise exception 'This Worker ID is already registered to an administrator account.';
  end if;

  v_hash := encode(digest(v_token, 'sha256'), 'hex');

  -- Verify token hash matches email, is unused, unrevoked, and unexpired (with row lock)
  perform 1
  from public.admin_invites
  where token_hash = v_hash
    and lower(email) = lower(trim(new.email))
    and used_at is null
    and revoked_at is null
    and expires_at > v_now
  for update;

  if not found then
    raise exception 'Invalid, expired, revoked, or email-mismatched administrator invitation.';
  end if;

  return new;
end;
$$;

drop trigger if exists trg_verify_admin_invite_on_user_insert on public.users;
create trigger trg_verify_admin_invite_on_user_insert
  before insert on public.users
  for each row execute function public.verify_admin_invite_on_user_insert();

create or replace function public.consume_admin_invite_after_user_insert()
returns trigger
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_token text;
  v_worker_id text;
  v_hash text;
  v_invite_id uuid;
  v_now timestamptz := timezone('utc'::text, now());
begin
  if lower(coalesce(new.role, '')) <> 'administrator' then
    return new;
  end if;

  select
    trim(coalesce(raw_user_meta_data->>'admin_invite_token', '')),
    upper(trim(coalesce(raw_user_meta_data->>'worker_id', '')))
  into v_token, v_worker_id
  from auth.users
  where id = new.user_id;

  if v_token is null or length(v_token) < 32 then
    return new;
  end if;

  v_hash := encode(digest(v_token, 'sha256'), 'hex');

  update public.admin_invites
  set used_at = v_now,
      used_by = new.user_id
  where token_hash = v_hash
    and lower(email) = lower(trim(new.email))
    and used_at is null
    and revoked_at is null
  returning invite_id into v_invite_id;

  if found then
    perform public._write_admin_audit(
      new.user_id, new.email, 'admin_registered', new.email,
      jsonb_build_object('invite_id', v_invite_id, 'worker_id', v_worker_id)
    );
  end if;

  return new;
end;
$$;

drop trigger if exists trg_consume_admin_invite_after_user_insert on public.users;
create trigger trg_consume_admin_invite_after_user_insert
  after insert on public.users
  for each row execute function public.consume_admin_invite_after_user_insert();

create or replace function public.sync_admin_from_auth()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_role text := lower(trim(coalesce(new.raw_user_meta_data->>'role', '')));
  v_name text;
  v_username text;
  v_phone text;
  v_worker_id text;
begin
  if v_role <> 'administrator' then
    return new;
  end if;

  v_name := coalesce(
    nullif(trim(new.raw_user_meta_data->>'full_name'), ''),
    nullif(trim(new.raw_user_meta_data->>'employee_name'), ''),
    split_part(new.email, '@', 1)
  );
  v_username := coalesce(
    nullif(trim(new.raw_user_meta_data->>'username'), ''),
    split_part(new.email, '@', 1) || '_' || substr(new.id::text, 1, 6)
  );
  v_phone := nullif(trim(new.raw_user_meta_data->>'phone'), '');
  v_worker_id := upper(nullif(trim(coalesce(new.raw_user_meta_data->>'worker_id', '')), ''));

  update public.users
  set full_name = coalesce(v_name, full_name),
      phone_number = coalesce(v_phone, phone_number)
  where user_id = new.id;

  if not found then
    insert into public.users (user_id, full_name, email, username, phone_number, role)
    values (new.id, v_name, new.email, v_username, v_phone, 'administrator');
  end if;

  insert into public.administrators (user_id, employee_name, worker_id)
  values (new.id, v_name, v_worker_id)
  on conflict (user_id) do update
    set employee_name = excluded.employee_name,
        worker_id = coalesce(excluded.worker_id, public.administrators.worker_id);

  return new;
end;
$$;

drop trigger if exists trg_sync_admin_from_auth on auth.users;
create trigger trg_sync_admin_from_auth
  after insert on auth.users
  for each row execute function public.sync_admin_from_auth();
