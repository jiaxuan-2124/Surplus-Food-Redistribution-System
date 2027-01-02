create or replace function public.is_email_unverified(p_email text)
returns boolean
language sql
stable
security definer
set search_path = public, auth
as $$
  select exists (
    select 1
    from auth.users
    where lower(email) = lower(trim(p_email))
      and email_confirmed_at is null
  );
$$;

revoke all on function public.is_email_unverified(text) from public;
grant execute on function public.is_email_unverified(text) to anon, authenticated;