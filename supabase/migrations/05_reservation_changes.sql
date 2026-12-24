-- Reservation changes (free food, expiry, listing visibility).
-- Safe to run more than once.

-- 0) Column used for notices shown on the pass
alter table public.reservations add column if not exists notice text;

-- 1) Allow the 'expired' status
do $$
declare c record;
begin
  for c in
    select conname from pg_constraint
    where conrelid = 'public.reservations'::regclass
      and contype = 'c'
      and pg_get_constraintdef(oid) ilike '%reservation_status%'
  loop
    execute format('alter table public.reservations drop constraint %I', c.conname);
  end loop;
end
$$;

alter table public.reservations
  add constraint reservations_status_check
  check (reservation_status in
         ('pending', 'confirmed', 'completed', 'cancelled', 'expired'));

update public.reservations
set reservation_status = 'expired'
where reservation_status = 'cancelled'
  and notice like 'Expired:%';

-- 2) Free food (RM0) is confirmed at once
create or replace function public.confirm_free_reservation()
returns trigger
language plpgsql
as $$
begin
  new.reservation_status := 'confirmed';
  return new;
end;
$$;

drop trigger if exists trg_confirm_free_reservation on public.reservations;
create trigger trg_confirm_free_reservation
before insert on public.reservations
for each row
when (new.total_price = 0)
execute function public.confirm_free_reservation();

-- 3) cancel_reservation: paid ones cannot be cancelled, free ones can
create or replace function public.cancel_reservation(p_reservation_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_res public.reservations%rowtype;
  v_end timestamptz;
begin
  select * into v_res
  from public.reservations
  where reservation_id = p_reservation_id
    and customer_id = auth.uid()
  for update;

  if not found then
    raise exception 'Reservation not found';
  end if;

  if v_res.reservation_status = 'confirmed' and v_res.total_price > 0 then
    raise exception 'Paid reservations cannot be cancelled';
  end if;

  if v_res.reservation_status not in ('pending', 'confirmed') then
    raise exception 'This reservation can no longer be cancelled';
  end if;

  select pick_up_end_time into v_end
  from public.food_listings
  where listing_id = v_res.listing_id;

  if v_end is not null and now() >= v_end then
    raise exception 'Pickup time has passed';
  end if;

  update public.reservations
  set reservation_status = 'cancelled'
  where reservation_id = p_reservation_id;

  update public.food_listings
  set quantity_available = quantity_available + v_res.quantity,
      listing_status = case
        when listing_status = 'sold_out' then 'active'
        else listing_status
      end
  where listing_id = v_res.listing_id;
end;
$$;

grant execute on function public.cancel_reservation(uuid) to authenticated;

-- 4) Expire unpaid reservations
create or replace function public.expire_unpaid_reservations()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  r record;
  n integer := 0;
begin
  for r in
    select res.reservation_id, res.listing_id, res.quantity,
           (fl.pick_up_end_time is not null
            and fl.pick_up_end_time < now()) as pickup_over
    from public.reservations res
    join public.food_listings fl on fl.listing_id = res.listing_id
    where res.reservation_status = 'pending'
      and (
        res.reserved_at + interval '10 minutes' < now()
        or (fl.pick_up_end_time is not null and fl.pick_up_end_time < now())
      )
    for update of res
  loop
    update public.reservations
    set reservation_status = 'expired',
        notice = case
          when r.pickup_over
            then 'Expired: the pickup time ended before payment was completed.'
          else 'Expired: payment was not completed within 10 minutes. You may make a new reservation if the food is still available.'
        end
    where reservation_id = r.reservation_id
      and reservation_status = 'pending';

    if found then
      update public.food_listings
      set quantity_available = quantity_available + r.quantity,
          listing_status = case
            when listing_status = 'sold_out' then 'active'
            else listing_status
          end
      where listing_id = r.listing_id;
      n := n + 1;
    end if;
  end loop;
  return n;
end;
$$;

revoke all on function public.expire_unpaid_reservations()
  from public, anon, authenticated;

-- 5) Run the expiry job every minute (needs the pg_cron extension)
create extension if not exists pg_cron;
select cron.unschedule(jobid) from cron.job
where jobname = 'expire-unpaid-reservations';
select cron.schedule(
  'expire-unpaid-reservations',
  '* * * * *',
  $$ select public.expire_unpaid_reservations(); $$
);

-- 6) Customers can see listings they reserved
create or replace function public.i_reserved_listing(p_listing_id uuid)
returns boolean
language sql
security definer
stable
set search_path = public
as $$
  select exists (
    select 1 from public.reservations r
    where r.listing_id = p_listing_id
      and r.customer_id = auth.uid()
  );
$$;

grant execute on function public.i_reserved_listing(uuid) to authenticated;

drop policy if exists "customers read listings they reserved" on public.food_listings;
create policy "customers read listings they reserved"
on public.food_listings
for select
to authenticated
using (public.i_reserved_listing(listing_id));