create table if not exists public.login_lockouts (
  email text primary key,
  failed_attempts int not null default 0,
  lock_count int not null default 0,
  locked_until timestamptz,
  last_failed_at timestamptz not null default now()
);

alter table public.login_lockouts enable row level security;

create or replace function public.check_login_lock(p_email text)
returns table (attempts int, seconds_left int)
language sql
security definer
set search_path = public
stable
as $$
  select
    coalesce(l.failed_attempts, 0),
    greatest(coalesce(ceil(extract(epoch from (l.locked_until - now())))::int, 0), 0)
  from (select 1) d
  left join public.login_lockouts l on l.email = lower(trim(p_email))
  where not exists (
    select 1 from public.users u
    where lower(u.email) = lower(trim(p_email))
      and (coalesce(u.is_deleted, false) or u.deleted_at is not null)
  );
$$;

create or replace function public.record_failed_login(p_email text)
returns table (attempts int, seconds_left int)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_email text := lower(trim(p_email));
  v_row public.login_lockouts;
  v_minutes int;
begin
  if v_email is null or v_email = '' then
    return query select 0, 0;
    return;
  end if;

  if exists (
    select 1 from public.users u
    where lower(u.email) = v_email
      and (coalesce(u.is_deleted, false) or u.deleted_at is not null)
  ) then
    delete from public.login_lockouts where email = v_email;
    return query select 0, 0;
    return;
  end if;

  update public.login_lockouts
  set failed_attempts = 0, lock_count = 0, locked_until = null
  where email = v_email
    and last_failed_at < now() - interval '1 day'
    and (locked_until is null or locked_until < now());

  select * into v_row from public.login_lockouts where email = v_email for update;
  if found and v_row.locked_until is not null and v_row.locked_until > now() then
    return query select v_row.failed_attempts,
      ceil(extract(epoch from (v_row.locked_until - now())))::int;
    return;
  end if;

  insert into public.login_lockouts as l (email, failed_attempts, last_failed_at)
  values (v_email, 1, now())
  on conflict (email) do update
    set failed_attempts = l.failed_attempts + 1,
        last_failed_at = now()
  returning * into v_row;

  if v_row.failed_attempts >= 3 then
    v_minutes := case v_row.lock_count when 0 then 5 when 1 then 15 else 30 end;
    update public.login_lockouts
    set lock_count = lock_count + 1,
        locked_until = now() + make_interval(mins => v_minutes)
    where email = v_email
    returning * into v_row;
  end if;

  return query select v_row.failed_attempts,
    greatest(coalesce(ceil(extract(epoch from (v_row.locked_until - now())))::int, 0), 0);
end;
$$;

create or replace function public.clear_my_login_failures()
returns void
language sql
security definer
set search_path = public
as $$
  delete from public.login_lockouts
  where email = lower((select email from auth.users where id = auth.uid()));
$$;

create or replace function public.admin_list_locked_accounts()
returns table (
  email text,
  full_name text,
  role text,
  attempts int,
  lock_count int,
  seconds_left int
)
language plpgsql
security definer
set search_path = public
stable
as $$
begin
  if not public.is_admin() then
    raise exception 'Admins only';
  end if;

  return query
  select
    l.email,
    u.full_name,
    u.role,
    l.failed_attempts,
    l.lock_count,
    ceil(extract(epoch from (l.locked_until - now())))::int
  from public.login_lockouts l
  left join public.users u on lower(u.email) = l.email
  where l.locked_until > now()
    and coalesce(u.is_deleted, false) = false
    and u.deleted_at is null
  order by l.locked_until desc;
end;
$$;

revoke all on function public.check_login_lock(text) from public;
revoke all on function public.record_failed_login(text) from public;
revoke all on function public.clear_my_login_failures() from public;
revoke all on function public.admin_list_locked_accounts() from public;

grant execute on function public.check_login_lock(text) to anon, authenticated;
grant execute on function public.record_failed_login(text) to anon, authenticated;
grant execute on function public.clear_my_login_failures() to authenticated;
grant execute on function public.admin_list_locked_accounts() to authenticated;