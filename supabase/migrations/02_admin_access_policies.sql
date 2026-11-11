-- 02_admin_access_policies.sql
-- Lets administrators read/manage users and merchants from the app, and lets
-- merchants read their own approval status.
-- Run this once in the Supabase SQL editor.

--------------------------------------------------------------------------------
-- 1. Non-recursive admin check
--    The old policy "Admins can view all profiles" queries public.users from
--    inside a policy ON public.users, which causes
--    "infinite recursion detected in policy for relation users".
--    A SECURITY DEFINER function runs without RLS, so it avoids the loop.
--------------------------------------------------------------------------------
create or replace function public.is_admin()
returns boolean
language sql
security definer
stable
set search_path = public
as $$
  select exists (
    select 1 from public.users
    where user_id = auth.uid() and role = 'administrator'
  );
$$;

grant execute on function public.is_admin() to authenticated;

drop policy if exists "Admins can view all profiles" on public.users;
create policy "Admins can view all profiles"
  on public.users for select
  to authenticated
  using (public.is_admin());

--------------------------------------------------------------------------------
-- 2. public.merchants had RLS enabled but NO policies, so every query returned
--    zero rows (and every write was denied).
--------------------------------------------------------------------------------
drop policy if exists "Admins can view all merchants" on public.merchants;
create policy "Admins can view all merchants"
  on public.merchants for select
  to authenticated
  using (public.is_admin());

drop policy if exists "Merchants can view own merchant row" on public.merchants;
create policy "Merchants can view own merchant row"
  on public.merchants for select
  to authenticated
  using (auth.uid() = user_id);

drop policy if exists "Admins can insert merchants" on public.merchants;
create policy "Admins can insert merchants"
  on public.merchants for insert
  to authenticated
  with check (public.is_admin());

drop policy if exists "Admins can update merchants" on public.merchants;
create policy "Admins can update merchants"
  on public.merchants for update
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- Allow rejected merchants to re-apply by updating their own store details
-- and setting their approval_status back to 'pending' (never 'approved').
drop policy if exists "Merchants can reapply own merchant row" on public.merchants;
create policy "Merchants can reapply own merchant row"
  on public.merchants for update
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id and approval_status = 'pending');

--------------------------------------------------------------------------------
-- 3. AUTOMATIC ROLE SUB-TABLE SYNC (public.administrators / merchants / customers)
--    Whenever you change a user's role to 'administrator' in public.users,
--    this trigger automatically adds them into public.administrators and
--    removes any old row from public.merchants or public.customers.
--------------------------------------------------------------------------------
create or replace function public.sync_user_role_subtable()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.role = 'administrator' then
    delete from public.merchants where user_id = new.user_id;
    delete from public.customers where user_id = new.user_id;

    insert into public.administrators (user_id, employee_name)
    values (new.user_id, coalesce(new.full_name, new.username, 'Administrator'))
    on conflict (user_id) do update
      set employee_name = excluded.employee_name;

  elsif new.role = 'merchant' then
    delete from public.administrators where user_id = new.user_id;
    delete from public.customers where user_id = new.user_id;

  elsif new.role = 'customer' then
    delete from public.administrators where user_id = new.user_id;
    delete from public.merchants where user_id = new.user_id;

    insert into public.customers (user_id)
    values (new.user_id)
    on conflict (user_id) do nothing;
  end if;

  return new;
end;
$$;

drop trigger if exists on_user_role_changed on public.users;
create trigger on_user_role_changed
  after insert or update of role, full_name on public.users
  for each row execute function public.sync_user_role_subtable();

-- Backfill any existing administrator in public.users into public.administrators
insert into public.administrators (user_id, employee_name)
select user_id, coalesce(full_name, username, 'Administrator')
from public.users
where role = 'administrator'
on conflict (user_id) do update
  set employee_name = excluded.employee_name;

--------------------------------------------------------------------------------
-- 4. SOFT DELETE SUPPORT FOR public.users
--    Adds is_deleted and deleted_at columns so accounts are deactivated safely
--    without losing historical records or breaking foreign keys.
--------------------------------------------------------------------------------
alter table public.users
  add column if not exists is_deleted boolean not null default false,
  add column if not exists deleted_at timestamp with time zone;

-- Automatically set/clear deleted_at whenever is_deleted is toggled
create or replace function public.sync_user_soft_delete()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.is_deleted = true and (old.is_deleted is distinct from true) then
    new.deleted_at := timezone('utc'::text, now());
  elsif new.is_deleted = false then
    new.deleted_at := null;
  end if;
  return new;
end;
$$;

drop trigger if exists on_user_soft_delete on public.users;
create trigger on_user_soft_delete
  before update of is_deleted on public.users
  for each row execute function public.sync_user_soft_delete();

-- Allow administrators to soft-delete / restore users in public.users
drop policy if exists "Admins can update all profiles" on public.users;
create policy "Admins can update all profiles"
  on public.users for update
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- Restore any user that was previously hard-deleted from public.users
-- back into public.users as a soft-deleted row (is_deleted = true)
insert into public.users (user_id, full_name, email, username, role, is_deleted, deleted_at)
select
  au.id,
  coalesce(au.raw_user_meta_data->>'full_name', au.raw_user_meta_data->>'owner_name', 'Deleted User'),
  au.email,
  coalesce(au.raw_user_meta_data->>'username', split_part(au.email, '@', 1)),
  case
    when au.raw_user_meta_data->>'role' in ('merchant', 'customer', 'administrator')
      then au.raw_user_meta_data->>'role'
    else 'customer'
  end,
  true,
  timezone('utc'::text, now())
from auth.users au
where not exists (
  select 1 from public.users pu where pu.user_id = au.id
)
on conflict do nothing;

--------------------------------------------------------------------------------
-- 5. USER SUSPENSION HISTORY TABLE (public.user_suspensions)
--    Tracks how many times a user has been suspended, the reason for each
--    suspension, when it occurred, and when it was lifted.
--------------------------------------------------------------------------------
create table if not exists public.user_suspensions (
  suspension_id uuid primary key default uuid_generate_v4(),
  user_id uuid not null references public.users(user_id) on delete cascade,
  reason text not null,
  suspended_by uuid references public.users(user_id) on delete set null,
  suspended_at timestamp with time zone not null default timezone('utc'::text, now()),
  lifted_at timestamp with time zone,
  lifted_by uuid references public.users(user_id) on delete set null
);

alter table public.user_suspensions enable row level security;

drop policy if exists "Admins can manage user_suspensions" on public.user_suspensions;
create policy "Admins can manage user_suspensions"
  on public.user_suspensions for all
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists "Users can view own suspensions" on public.user_suspensions;
create policy "Users can view own suspensions"
  on public.user_suspensions for select
  to authenticated
  using (auth.uid() = user_id);






