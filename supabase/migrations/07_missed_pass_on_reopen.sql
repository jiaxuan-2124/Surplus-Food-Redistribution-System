-- 07_missed_pass_on_reopen.sql
-- Finalize missed reservations when an expired food listing is reopened.
-- Prevents old uncollected paid passes from jumping back into Active Passes
-- when a merchant edits an expired listing's pickup window to a new future time.
-- Safe to run more than once.

do $$
declare
  v_con text;
begin
  -- Drop existing CHECK constraint(s) on reservation_status so we can include 'expired' and 'missed'
  for v_con in
    select conname
    from pg_constraint
    where conrelid = 'public.reservations'::regclass
      and contype = 'c'
      and pg_get_constraintdef(oid) ilike '%reservation_status%'
  loop
    execute format('alter table public.reservations drop constraint %I', v_con);
  end loop;
end $$;

alter table public.reservations
  add constraint reservations_reservation_status_check
  check (reservation_status in ('pending', 'confirmed', 'completed', 'cancelled', 'expired', 'missed'));

create or replace function public.finalize_missed_on_listing_reopen()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_now timestamp with time zone := timezone('utc'::text, now());
begin
  -- Only when an already-expired listing is reopened into a future pickup window
  if old.pick_up_end_time < v_now and new.pick_up_end_time > v_now then
    -- Mark old uncollected paid/confirmed passes from the previous window as permanently 'missed'
    update public.reservations
    set reservation_status = 'missed',
        notice = coalesce(notice, 'Pickup window was missed before this listing was reopened.')
    where listing_id = new.listing_id
      and reservation_status = 'confirmed'
      and reserved_at <= old.pick_up_end_time;

    -- Also finalize any leftover pending unpaid reservations from the previous window
    update public.reservations
    set reservation_status = 'expired',
        notice = coalesce(notice, 'Reservation expired before this listing was reopened.')
    where listing_id = new.listing_id
      and reservation_status = 'pending'
      and reserved_at <= old.pick_up_end_time;
  end if;

  return new;
end;
$$;

drop trigger if exists trg_finalize_missed_on_listing_reopen on public.food_listings;
create trigger trg_finalize_missed_on_listing_reopen
  before update of pick_up_end_time on public.food_listings
  for each row execute function public.finalize_missed_on_listing_reopen();
