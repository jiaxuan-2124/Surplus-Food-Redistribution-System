create or replace function public.unverified_merchant_needs_docs(p_email text)
returns boolean
language sql
stable
security definer
set search_path = public, auth
as $$
  select exists (
    select 1
    from auth.users au
    where lower(au.email) = lower(trim(p_email))
      and au.email_confirmed_at is null
      and coalesce(au.raw_user_meta_data->>'role', '') = 'merchant'
      and not exists (
        select 1
        from public.merchant_documents d
        where d.user_id = au.id
          and coalesce(d.hygiene_cert_path, '') <> ''
      )
  );
$$;

revoke all on function public.unverified_merchant_needs_docs(text) from public;
grant execute on function public.unverified_merchant_needs_docs(text) to anon, authenticated;