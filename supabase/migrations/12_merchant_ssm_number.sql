alter table public.merchants add column if not exists ssm_number text;

create or replace function public.fill_merchant_ssm()
returns trigger
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  v_ssm text;
begin
  select nullif(trim(raw_user_meta_data->>'ssm_number'), '')
    into v_ssm
  from auth.users
  where id = new.user_id;

  if v_ssm is not null then
    new.ssm_number := v_ssm;
  end if;

  return new;
end;
$$;

drop trigger if exists trg_fill_merchant_ssm on public.merchants;
create trigger trg_fill_merchant_ssm
  before insert or update on public.merchants
  for each row execute function public.fill_merchant_ssm();

update public.merchants m
set ssm_number = nullif(trim(au.raw_user_meta_data->>'ssm_number'), '')
from auth.users au
where au.id = m.user_id
  and nullif(trim(au.raw_user_meta_data->>'ssm_number'), '') is not null;