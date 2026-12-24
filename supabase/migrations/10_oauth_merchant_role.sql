create or replace function public.complete_oauth_merchant(
  p_business_name text,
  p_campus_hub text
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_role text;
begin
  if v_uid is null then
    raise exception 'Not signed in';
  end if;

  if coalesce(trim(p_business_name), '') = '' then
    raise exception 'Business name is required';
  end if;

  select role into v_role from public.users where user_id = v_uid;

  if v_role is null then
    raise exception 'Profile not found';
  end if;

  if v_role = 'administrator' then
    raise exception 'Not allowed';
  end if;

  if v_role = 'customer' then
    if exists (
      select 1 from public.reservations where customer_id = v_uid
    ) then
      raise exception 'This account already has reservations';
    end if;

    perform set_config('request.jwt.claim.role', 'service_role', true);
    update public.users set role = 'merchant' where user_id = v_uid;
    perform set_config('request.jwt.claim.role', 'authenticated', true);
  end if;

  insert into public.merchants (user_id, business_name, business_address, approval_status)
  values (v_uid, trim(p_business_name), coalesce(p_campus_hub, ''), 'pending')
  on conflict (user_id) do update
    set business_name = excluded.business_name,
        business_address = excluded.business_address
    where public.merchants.approval_status <> 'approved';
end;
$$;

revoke all on function public.complete_oauth_merchant(text, text) from public;
grant execute on function public.complete_oauth_merchant(text, text) to authenticated;