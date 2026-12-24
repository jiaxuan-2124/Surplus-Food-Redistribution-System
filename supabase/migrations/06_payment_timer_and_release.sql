-- Payment timer in ONE place + stock release on demand + sold-out visibility.
-- Run once in Supabase > SQL Editor. Safe to run again.
--
-- DEMO = 30 seconds. To go back to the real rule, run:
--   create or replace function public.payment_window()
--   returns interval language sql immutable as $$ select interval '10 minutes' $$;
-- and set Reservation.paymentWindow = Duration(minutes: 10) in the app.

-- 1) The payment time, defined once
create or replace function public.payment_window()
returns interval
language sql
immutable
as $$ select interval '30 seconds' $$;

-- 2) complete_payment: use payment_window() instead of a fixed 10 minutes.
--    (Rewrites the live function, so nothing else in it is changed.)
do $$
declare d text;
begin
  select pg_get_functiondef('public.complete_payment(uuid,text)'::regprocedure) into d;
  if d like '%payment_window()%' then
    null; -- already updated
  elsif d like '%interval ''10 minutes''%' then
    d := replace(d, 'interval ''10 minutes''', 'public.payment_window()');
    execute d;
  else
    raise exception 'complete_payment: 10-minute rule not found, check it by hand';
  end if;
end
$$;

-- 3) Expiry job: use payment_window()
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
        res.reserved_at + public.payment_window() < now()
        or (fl.pick_up_end_time is not null and fl.pick_up_end_time < now())
      )
    for update of res
  loop
    update public.reservations
    set reservation_status = 'expired',
        notice = case
          when r.pickup_over
            then 'Expired: the pickup time ended before payment was completed.'
          else 'Expired: payment was not completed in time. You may make a new reservation if the food is still available.'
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

-- 4) Wrapper the app may call (does the same safe cleanup, nothing else)
create or replace function public.release_expired_reservations()
returns integer
language sql
security definer
set search_path = public
as $$ select public.expire_unpaid_reservations(); $$;

revoke all on function public.release_expired_reservations() from public, anon;
grant execute on function public.release_expired_reservations() to authenticated;

-- 5) Customers can see sold-out listings (shown faded on Explore)
drop policy if exists "customers read sold out listings" on public.food_listings;
create policy "customers read sold out listings"
on public.food_listings
for select
to authenticated
using (listing_status = 'sold_out');