-- 04_admin_onboarding.sql
-- Secure Admin Account Creation via Secret Admin Invite Codes.
-- Run this once in the Supabase SQL Editor.

--------------------------------------------------------------------------------
-- 1. PROTECTED ADMIN INVITE CODES TABLE
--    RLS is enabled with NO public/anon SELECT policy so secret codes can never
--    be read from the browser. Only existing admins can view/manage codes.
--------------------------------------------------------------------------------
create table if not exists public.admin_invite_codes (
  code_id uuid primary key default gen_random_uuid(),
  code text unique not null,
  label text,
  max_uses integer not null default 10 check (max_uses > 0),
  uses_count integer not null default 0 check (uses_count >= 0),
  is_active boolean not null default true,
  expires_at timestamp with time zone,
  created_at timestamp with time zone not null default timezone('utc'::text, now())
);

alter table public.admin_invite_codes enable row level security;

drop policy if exists "Admins can manage admin_invite_codes" on public.admin_invite_codes;
create policy "Admins can manage admin_invite_codes"
  on public.admin_invite_codes for all
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- IMPORTANT: Never hardcode or commit a real admin invite key in this file.
-- Create private invite keys directly in Supabase SQL Editor or Table Editor, e.g.:
--   insert into public.admin_invite_codes (code, label, max_uses, is_active, expires_at)
--   values ('<REPLACE-WITH-RANDOM-SECRET>', 'Staff Onboarding Key', 1, true, now() + interval '24 hours');

--------------------------------------------------------------------------------
-- 2. RPC: validate_admin_invite_code(p_code)
--    Called by the Admin Onboarding Website before sign-up to give immediate
--    feedback without exposing the admin_invite_codes table.
--------------------------------------------------------------------------------
create or replace function public.validate_admin_invite_code(p_code text)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_clean text := trim(coalesce(p_code, ''));
begin
  if v_clean = '' then
    return false;
  end if;

  return exists (
    select 1
    from public.admin_invite_codes
    where upper(code) = upper(v_clean)
      and is_active = true
      and uses_count < max_uses
      and (expires_at is null or expires_at > timezone('utc'::text, now()))
  );
end;
$$;

grant execute on function public.validate_admin_invite_code(text) to anon, authenticated;

--------------------------------------------------------------------------------
-- 3. DATABASE-LEVEL SECURITY GUARD ON public.users INSERT
--    If someone signs up with role = 'administrator', verify their secret
--    admin_invite_code in auth.users metadata and increment uses_count.
--    Blocks anyone trying to spoof role = 'administrator' without a valid code.
--------------------------------------------------------------------------------
create or replace function public.verify_admin_invite_on_user_insert()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_code text;
  v_code_id uuid;
begin
  if lower(coalesce(new.role, '')) <> 'administrator' then
    return new;
  end if;

  -- Allow service_role (SQL Editor / dashboard) or existing admins to bypass
  if current_setting('request.jwt.claim.role', true) = 'service_role' then
    return new;
  end if;

  if auth.uid() is not null and public.is_admin() then
    return new;
  end if;

  -- Read the invite code submitted in auth.users raw_user_meta_data
  select trim(coalesce(raw_user_meta_data->>'admin_invite_code', ''))
    into v_code
  from auth.users
  where id = new.user_id;

  if v_code is null or v_code = '' then
    raise exception 'Admin invite code is required to create an administrator account.';
  end if;

  select code_id into v_code_id
  from public.admin_invite_codes
  where upper(code) = upper(v_code)
    and is_active = true
    and uses_count < max_uses
    and (expires_at is null or expires_at > timezone('utc'::text, now()))
  for update;

  if not found then
    raise exception 'Invalid, expired, or exhausted admin invite code.';
  end if;

  -- Consume 1 use of the invite code
  update public.admin_invite_codes
  set uses_count = uses_count + 1
  where code_id = v_code_id;

  return new;
end;
$$;

drop trigger if exists trg_verify_admin_invite_on_user_insert on public.users;
create trigger trg_verify_admin_invite_on_user_insert
  before insert on public.users
  for each row execute function public.verify_admin_invite_on_user_insert();

--------------------------------------------------------------------------------
-- 4. ENSURE NEW ADMIN SIGN-UPS FROM AUTH ALSO SAVE phone_number & administrators ROW
--    (Works cleanly alongside existing handle_new_user & on_user_role_changed)
--------------------------------------------------------------------------------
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

  insert into public.users (user_id, full_name, email, username, phone_number, role)
  values (new.id, v_name, new.email, v_username, v_phone, 'administrator')
  on conflict (user_id) do update
    set full_name = coalesce(excluded.full_name, public.users.full_name),
        phone_number = coalesce(excluded.phone_number, public.users.phone_number);

  insert into public.administrators (user_id, employee_name)
  values (new.id, v_name)
  on conflict (user_id) do update
    set employee_name = excluded.employee_name;

  return new;
end;
$$;

drop trigger if exists trg_sync_admin_from_auth on auth.users;
create trigger trg_sync_admin_from_auth
  after insert on auth.users
  for each row execute function public.sync_admin_from_auth();
