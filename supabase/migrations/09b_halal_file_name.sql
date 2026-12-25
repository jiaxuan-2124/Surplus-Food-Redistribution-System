alter table public.merchant_documents
  add column if not exists halal_file_name text;

drop function if exists public.submit_halal_cert(text);

create or replace function public.submit_halal_cert(p_path text, p_file_name text default null)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Not signed in';
  end if;
  if not exists (select 1 from public.merchants m where m.user_id = v_uid) then
    raise exception 'Merchants only';
  end if;
  if p_path is null or p_path = '' or split_part(p_path, '/', 1) <> v_uid::text then
    raise exception 'Invalid file path';
  end if;

  insert into public.merchant_documents
    (user_id, halal_cert_path, halal_cert_status, halal_submitted_at, halal_review_note, halal_file_name)
  values
    (v_uid, p_path, 'pending', now(), null, nullif(trim(p_file_name), ''))
  on conflict (user_id) do update
    set halal_cert_path = excluded.halal_cert_path,
        halal_cert_status = 'pending',
        halal_submitted_at = now(),
        halal_review_note = null,
        halal_file_name = excluded.halal_file_name;
end;
$$;

drop function if exists public.admin_list_halal_requests();

create or replace function public.admin_list_halal_requests()
returns table (
  merchant_user_id uuid,
  business_name text,
  owner_name text,
  halal_cert_path text,
  halal_file_name text,
  submitted_at timestamptz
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
    d.user_id,
    m.business_name,
    u.full_name,
    d.halal_cert_path,
    d.halal_file_name,
    d.halal_submitted_at
  from public.merchant_documents d
  left join public.merchants m on m.user_id = d.user_id
  left join public.users u on u.user_id = d.user_id
  where d.halal_cert_status = 'pending'
  order by d.halal_submitted_at asc nulls last;
end;
$$;

revoke all on function public.submit_halal_cert(text, text) from public;
revoke all on function public.admin_list_halal_requests() from public;
grant execute on function public.submit_halal_cert(text, text) to authenticated;
grant execute on function public.admin_list_halal_requests() to authenticated;