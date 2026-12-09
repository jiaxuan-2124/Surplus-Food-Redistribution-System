-- 03_payment_and_pickup_qr.sql
-- Simulated Payment, Receipt, Pickup QR Token generation, and Merchant QR Verification.
-- Run this once in the Supabase SQL Editor.

--------------------------------------------------------------------------------
-- 1. RLS POLICIES FOR public.payment AND public.pick_up_verification
--------------------------------------------------------------------------------
-- Customers can view payment records for their own reservations
drop policy if exists "Customers can view own payments" on public.payment;
create policy "Customers can view own payments"
  on public.payment for select
  to authenticated
  using (
    exists (
      select 1 from public.reservations r
      where r.reservation_id = payment.reservation_id
        and r.customer_id = auth.uid()
    )
  );

-- Merchants can view payment records for reservations on their listings
drop policy if exists "Merchants can view listing payments" on public.payment;
create policy "Merchants can view listing payments"
  on public.payment for select
  to authenticated
  using (
    exists (
      select 1
      from public.reservations r
      join public.food_listings f on f.listing_id = r.listing_id
      where r.reservation_id = payment.reservation_id
        and f.merchant_id = auth.uid()
    )
  );

-- Customers can view pickup QR verification records for their own reservations
drop policy if exists "Customers can view own pickup verification" on public.pick_up_verification;
create policy "Customers can view own pickup verification"
  on public.pick_up_verification for select
  to authenticated
  using (
    exists (
      select 1 from public.reservations r
      where r.reservation_id = pick_up_verification.reservation_id
        and r.customer_id = auth.uid()
    )
  );

-- Merchants can view pickup QR verification records for their own listings
drop policy if exists "Merchants can view listing pickup verification" on public.pick_up_verification;
create policy "Merchants can view listing pickup verification"
  on public.pick_up_verification for select
  to authenticated
  using (
    exists (
      select 1
      from public.reservations r
      join public.food_listings f on f.listing_id = r.listing_id
      where r.reservation_id = pick_up_verification.reservation_id
        and f.merchant_id = auth.uid()
    )
  );

--------------------------------------------------------------------------------
-- 2. AUTOMATIC PICKUP QR GENERATION WHENEVER A RESERVATION IS CONFIRMED
--    Covers both paid reservations (via complete_payment) AND free/donation
--    reservations (which start as 'confirmed' immediately).
--------------------------------------------------------------------------------
create or replace function public.ensure_pickup_qr_on_confirm()
returns trigger
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_token text;
begin
  if new.reservation_status = 'confirmed' then
    v_token := 'SPQR-' || upper(replace(gen_random_uuid()::text, '-', ''));
    insert into public.pick_up_verification (reservation_id, qr_code_token, verification_status)
    values (new.reservation_id, v_token, 'pending')
    on conflict (reservation_id) do nothing;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_ensure_pickup_qr_on_confirm on public.reservations;
create trigger trg_ensure_pickup_qr_on_confirm
  after insert or update of reservation_status on public.reservations
  for each row execute function public.ensure_pickup_qr_on_confirm();

-- Backfill pickup QR tokens for any already-confirmed reservations
insert into public.pick_up_verification (reservation_id, qr_code_token, verification_status)
select
  r.reservation_id,
  'SPQR-' || upper(replace(gen_random_uuid()::text, '-', '')),
  case when r.reservation_status = 'completed' then 'verified' else 'pending' end
from public.reservations r
where r.reservation_status in ('confirmed', 'completed')
  and not exists (
    select 1 from public.pick_up_verification p where p.reservation_id = r.reservation_id
  )
on conflict (reservation_id) do nothing;

--------------------------------------------------------------------------------
-- 3. RPC: complete_payment
--    Atomically verifies the 10-minute payment deadline, records the simulated
--    payment in public.payment, confirms public.reservations, and returns the
--    receipt + QR token payload.
--------------------------------------------------------------------------------
create or replace function public.complete_payment(
  p_reservation_id uuid,
  p_payment_method text
)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_uid uuid := auth.uid();
  v_res public.reservations%rowtype;
  v_listing public.food_listings%rowtype;
  v_txn_ref text;
  v_qr_token text;
  v_paid_at timestamp with time zone := timezone('utc'::text, now());
  v_method text := trim(coalesce(p_payment_method, ''));
begin
  if v_uid is null then
    raise exception 'Authentication required.';
  end if;

  if v_method = '' then
    raise exception 'Payment method is required.';
  end if;

  -- Lock the reservation row so double-taps cannot double-pay
  select * into v_res
  from public.reservations
  where reservation_id = p_reservation_id
    and customer_id = v_uid
  for update;

  if not found then
    raise exception 'Reservation not found.';
  end if;

  if v_res.reservation_status = 'confirmed' or v_res.reservation_status = 'completed' then
    -- Idempotent return if already paid
    select transaction_reference, paid_at into v_txn_ref, v_paid_at
    from public.payment
    where reservation_id = p_reservation_id;

    select qr_code_token into v_qr_token
    from public.pick_up_verification
    where reservation_id = p_reservation_id;

    return jsonb_build_object(
      'reservation_id', v_res.reservation_id,
      'transaction_reference', coalesce(v_txn_ref, 'TXN-CONFIRMED'),
      'payment_method', v_method,
      'amount', v_res.total_price,
      'payment_status', 'paid',
      'paid_at', coalesce(v_paid_at, now()),
      'qr_code_token', v_qr_token
    );
  end if;

  if v_res.reservation_status <> 'pending' then
    raise exception 'This reservation can no longer be paid (status: %).', v_res.reservation_status;
  end if;

  -- Enforce 10-minute payment window
  if timezone('utc'::text, now()) > (v_res.reserved_at + interval '10 minutes') then
    raise exception 'Payment time has expired. Please reserve again.';
  end if;

  -- Check that pickup window has not ended
  select * into v_listing
  from public.food_listings
  where listing_id = v_res.listing_id;

  if found and timezone('utc'::text, now()) > v_listing.pick_up_end_time then
    raise exception 'Pickup window has already ended.';
  end if;

  -- Generate unique transaction reference & QR token
  v_txn_ref := 'TXN-' || to_char(v_paid_at, 'YYMMDDHH24MISS') || '-' ||
               upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 4));
  v_qr_token := 'SPQR-' || upper(replace(gen_random_uuid()::text, '-', ''));

  -- 1. Confirm reservation
  update public.reservations
  set reservation_status = 'confirmed'
  where reservation_id = p_reservation_id;

  -- 2. Insert payment record (no credentials stored—only method name & reference)
  insert into public.payment (
    reservation_id,
    payment_method,
    transaction_reference,
    amount,
    payment_status,
    paid_at
  )
  values (
    p_reservation_id,
    v_method,
    v_txn_ref,
    v_res.total_price,
    'paid',
    v_paid_at
  )
  on conflict (reservation_id) do update
    set payment_method = excluded.payment_method,
        payment_status = 'paid',
        paid_at = excluded.paid_at
  returning transaction_reference into v_txn_ref;

  -- 3. Ensure pickup verification QR token exists
  insert into public.pick_up_verification (
    reservation_id,
    qr_code_token,
    verification_status
  )
  values (
    p_reservation_id,
    v_qr_token,
    'pending'
  )
  on conflict (reservation_id) do nothing;

  select qr_code_token into v_qr_token
  from public.pick_up_verification
  where reservation_id = p_reservation_id;

  return jsonb_build_object(
    'reservation_id', p_reservation_id,
    'transaction_reference', v_txn_ref,
    'payment_method', v_method,
    'amount', v_res.total_price,
    'payment_status', 'paid',
    'paid_at', v_paid_at,
    'qr_code_token', v_qr_token
  );
end;
$$;

grant execute on function public.complete_payment(uuid, text) to authenticated;

--------------------------------------------------------------------------------
-- 4. RPC: verify_pickup
--    Merchant scans customer's QR token (SPQR-...) OR enters short pass code
--    (SFRS-XXXXXX). Verifies merchant ownership, status, and pickup expiry,
--    then marks pick_up_verification = 'verified' and reservation = 'completed'.
--------------------------------------------------------------------------------
create or replace function public.verify_pickup(p_code text)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_merchant_uid uuid := auth.uid();
  v_clean_code text := upper(trim(coalesce(p_code, '')));
  v_short text;
  v_res_id uuid;
  v_ver public.pick_up_verification%rowtype;
  v_res public.reservations%rowtype;
  v_listing public.food_listings%rowtype;
  v_customer_name text;
  v_payment_method text;
  v_verified_at timestamp with time zone := timezone('utc'::text, now());
begin
  if v_merchant_uid is null then
    raise exception 'Authentication required.';
  end if;

  if v_clean_code = '' then
    raise exception 'Invalid QR code.';
  end if;

  -- 1. Try matching full QR token in pick_up_verification
  select reservation_id into v_res_id
  from public.pick_up_verification
  where upper(qr_code_token) = v_clean_code
  limit 1;

  -- 2. Fallback: match short pass code (accepts "SFRS-18B6C3", "SFRS 18B6C3", or "18B6C3")
  if v_res_id is null then
    v_short := regexp_replace(v_clean_code, '^SFRS[\s\-]*', '');
    v_short := regexp_replace(v_short, '[^A-Z0-9]', '', 'g');

    if length(v_short) >= 6 then
      select r.reservation_id into v_res_id
      from public.reservations r
      where upper(substr(replace(r.reservation_id::text, '-', ''), 1, 6)) = substr(v_short, 1, 6)
      order by r.reserved_at desc
      limit 1;
    end if;
  end if;

  if v_res_id is null then
    raise exception 'Invalid QR pass. No matching pickup found.';
  end if;

  -- Lock reservation & fetch listing
  select * into v_res
  from public.reservations
  where reservation_id = v_res_id
  for update;

  select * into v_listing
  from public.food_listings
  where listing_id = v_res.listing_id;

  if not found or v_listing.merchant_id <> v_merchant_uid then
    raise exception 'This pass belongs to a different merchant.';
  end if;

  if v_res.reservation_status = 'completed' then
    raise exception 'This pass has already been collected and redeemed.';
  end if;

  if v_res.reservation_status = 'cancelled' then
    raise exception 'This reservation was cancelled.';
  end if;

  if v_res.reservation_status <> 'confirmed' then
    raise exception 'This reservation has not been paid yet.';
  end if;

  if v_verified_at > v_listing.pick_up_end_time then
    raise exception 'Pickup window has already ended for this pass.';
  end if;

  -- Ensure pick_up_verification row exists, then lock & check it
  insert into public.pick_up_verification (reservation_id, qr_code_token, verification_status)
  values (
    v_res.reservation_id,
    'SPQR-' || upper(replace(gen_random_uuid()::text, '-', '')),
    'pending'
  )
  on conflict (reservation_id) do nothing;

  select * into v_ver
  from public.pick_up_verification
  where reservation_id = v_res.reservation_id
  for update;

  if v_ver.verification_status = 'verified' then
    raise exception 'This pass has already been collected and redeemed.';
  end if;

  -- Mark as verified & completed
  update public.pick_up_verification
  set verification_status = 'verified',
      verified_at = v_verified_at
  where verification_id = v_ver.verification_id;

  update public.reservations
  set reservation_status = 'completed'
  where reservation_id = v_res.reservation_id;

  -- Fetch customer name & payment method for merchant confirmation receipt
  select full_name into v_customer_name
  from public.users
  where user_id = v_res.customer_id;

  select payment_method into v_payment_method
  from public.payment
  where reservation_id = v_res.reservation_id;

  return jsonb_build_object(
    'reservation_id', v_res.reservation_id,
    'pass_code', 'SFRS-' || upper(substr(replace(v_res.reservation_id::text, '-', ''), 1, 6)),
    'food_name', v_listing.food_name,
    'quantity', v_res.quantity,
    'total_price', v_res.total_price,
    'customer_name', coalesce(v_customer_name, 'Customer'),
    'payment_method', coalesce(v_payment_method, case when v_res.total_price = 0 then 'Free Donation' else 'Paid' end),
    'verified_at', v_verified_at
  );
end;
$$;

grant execute on function public.verify_pickup(text) to authenticated;

--------------------------------------------------------------------------------
-- 5. RPC: request_refund
--    Simulated refund for a PAID pass that has not been collected yet.
--    Marks the payment as 'refunded', cancels the reservation with a notice
--    ("Your order has been processed for refund."), and returns the portions to
--    the listing while its pickup window is still open.
--------------------------------------------------------------------------------
create or replace function public.request_refund(p_reservation_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_uid uuid := auth.uid();
  v_res public.reservations%rowtype;
  v_listing public.food_listings%rowtype;
begin
  if v_uid is null then
    raise exception 'Authentication required.';
  end if;

  select * into v_res
  from public.reservations
  where reservation_id = p_reservation_id
    and customer_id = v_uid
  for update;

  if not found then
    raise exception 'Reservation not found.';
  end if;

  if v_res.reservation_status <> 'confirmed' or v_res.total_price <= 0 then
    raise exception 'This order cannot be refunded.';
  end if;

  if exists (
    select 1 from public.pick_up_verification
    where reservation_id = p_reservation_id and verification_status = 'verified'
  ) then
    raise exception 'This order cannot be refunded.';
  end if;

  select * into v_listing
  from public.food_listings
  where listing_id = v_res.listing_id
  for update;

  if found and timezone('utc'::text, now()) > v_listing.pick_up_end_time then
    raise exception 'This order cannot be refunded.';
  end if;

  update public.payment
  set payment_status = 'refunded'
  where reservation_id = p_reservation_id;

  update public.reservations
  set reservation_status = 'cancelled',
      notice = 'Your order has been processed for refund.'
  where reservation_id = p_reservation_id;

  -- Return the portions so other customers can reserve them
  if found then
    update public.food_listings
    set quantity_available = quantity_available + v_res.quantity,
        listing_status = case when listing_status = 'sold_out' then 'active' else listing_status end
    where listing_id = v_res.listing_id;
  end if;

  return jsonb_build_object(
    'reservation_id', p_reservation_id,
    'refund_status', 'processed',
    'amount', v_res.total_price
  );
end;
$$;

grant execute on function public.request_refund(uuid) to authenticated;
