-- Enable UUID extension if not already enabled
create extension if not exists "uuid-ossp";

--------------------------------------------------------------------------------
-- 1. USER TABLE (Linked to Supabase Auth)
--------------------------------------------------------------------------------
create table public.users (
    user_id uuid primary key references auth.users(id) on delete cascade,
    full_name text not null,
    email text unique not null,
    username text unique not null,
    phone_number text,
    role text not null check (role in ('merchant', 'customer', 'administrator')),
    profile_image text,
    created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

--------------------------------------------------------------------------------
-- 2. ROLE-SPECIFIC SUB-TABLES (Merchant, Customer, Administrator)
--------------------------------------------------------------------------------
create table public.merchants (
    user_id uuid primary key references public.users(user_id) on delete cascade,
    business_name text not null,
    business_address text not null,
    business_description text,
    approval_status text default 'pending' check (approval_status in ('pending', 'approved', 'rejected')),
    approved_by uuid references public.users(user_id)
);

create table public.customers (
    user_id uuid primary key references public.users(user_id) on delete cascade,
    preferred_payment_method text,
    dietary_preferences text
);

create table public.administrators (
    user_id uuid primary key references public.users(user_id) on delete cascade,
    employee_name text not null
);

--------------------------------------------------------------------------------
-- 3. FOOD LISTING TABLE
--------------------------------------------------------------------------------
create table public.food_listings (
    listing_id uuid primary key default uuid_generate_v4(),
    merchant_id uuid not null references public.merchants(user_id) on delete cascade,
    food_name text not null,
    description text,
    category text not null,
    price numeric(10, 2) not null check (price >= 0),
    quantity_available integer not null check (quantity_available >= 0),
    donation boolean default false not null,
    pick_up_start_time timestamp with time zone not null,
    pick_up_end_time timestamp with time zone not null,
    image_url text,
    listing_status text default 'available' check (listing_status in ('available', 'reserved', 'completed', 'expired')),
    expiry_date timestamp with time zone not null,
    created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

--------------------------------------------------------------------------------
-- 4. RESERVATIONS TABLE
--------------------------------------------------------------------------------
create table public.reservations (
    reservation_id uuid primary key default uuid_generate_v4(),
    customer_id uuid not null references public.customers(user_id) on delete cascade,
    listing_id uuid not null references public.food_listings(listing_id) on delete cascade,
    quantity integer not null check (quantity > 0),
    total_price numeric(10, 2) not null check (total_price >= 0),
    reservation_status text default 'pending' check (reservation_status in ('pending', 'confirmed', 'completed', 'cancelled')),
    reserved_at timestamp with time zone default timezone('utc'::text, now()) not null
);

--------------------------------------------------------------------------------
-- 5. PAYMENT TABLE (Foreign key points to Reservations)
--------------------------------------------------------------------------------
create table public.payment (
    payment_id uuid primary key default uuid_generate_v4(),
    reservation_id uuid not null unique references public.reservations(reservation_id) on delete cascade,
    payment_method text not null,
    transaction_reference text unique,
    amount numeric(10, 2) not null check (amount >= 0),
    payment_status text default 'pending' check (payment_status in ('pending', 'paid', 'failed', 'refunded')),
    paid_at timestamp with time zone
);

--------------------------------------------------------------------------------
-- 6. PICK UP VERIFICATION TABLE
--------------------------------------------------------------------------------
create table public.pick_up_verification (
    verification_id uuid primary key default uuid_generate_v4(),
    reservation_id uuid not null unique references public.reservations(reservation_id) on delete cascade,
    qr_code_token text unique not null,
    verification_status text default 'pending' check (verification_status in ('pending', 'verified')),
    verified_at timestamp with time zone
);

--------------------------------------------------------------------------------
-- 7. AUTOMATED PROFILE CREATION & ROLE PROTECTION TRIGGERS
--------------------------------------------------------------------------------

-- Function to automatically create a row in public.users when someone signs up via Supabase Auth
create or replace function public.handle_new_user()
returns trigger as $$
begin
  -- Ensure that required metadata fields are provided, otherwise throw an error
  if new.raw_user_meta_data->>'full_name' is null or
     new.raw_user_meta_data->>'username' is null or
     new.raw_user_meta_data->>'role' is null then
    raise exception 'Missing required user metadata: full_name, username, and role are mandatory.';
  end if;

  -- Insert into public.users using the explicit values provided
  insert into public.users (user_id, full_name, email, username, role)
  values (
    new.id,
    new.raw_user_meta_data->>'full_name',
    new.email,
    new.raw_user_meta_data->>'username',
    new.raw_user_meta_data->>'role'
  );

  return new;
end;
$$ language plpgsql security definer;

-- Trigger that fires every time a new user registers in auth.users
create or replace trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();


-- Function to prevent users from changing their own role through regular updates
create or replace function public.protect_user_role()
returns trigger as $$
begin
    if new.role is distinct from old.role then
        if current_setting('request.jwt.claim.role', true) <> 'service_role' then
            raise exception 'Access Denied: You cannot modify your own user role.';
        end if;
    end if;
    return new;
end;
$$ language plpgsql security definer;

-- Trigger that intercepts profile updates to protect the role column
create or replace trigger prevent_role_tampering
    before update on public.users
    for each row
    execute function public.protect_user_role();

alter table public.users enable row level security;
alter table public.merchants enable row level security;
alter table public.customers enable row level security;
alter table public.administrators enable row level security;
alter table public.food_listings enable row level security;
alter table public.reservations enable row level security;
alter table public.payment enable row level security;
alter table public.pick_up_verification enable row level security;

-- Grant read/write access to authenticated users
grant usage on schema public to authenticated, anon;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- Grant limited read access to anonymous users (e.g., viewing food listings before logging in)
grant select on public.food_listings to anon;
grant select on public.merchants to anon;

-- Everyone can view available food listings
create policy "Public can view food listings"
  on public.food_listings for select
  using (true);

-- Merchants can insert their own listings
create policy "Merchants can insert listings"
  on public.food_listings for insert
  to authenticated
  with check (
    auth.uid() = merchant_id
    and exists (
      select 1 from public.users
      where user_id = auth.uid() and role = 'merchant'
    )
  );

-- Merchants can update/delete their own listings
create policy "Merchants can update own listings"
  on public.food_listings for update
  to authenticated
  using (auth.uid() = merchant_id);

create policy "Merchants can delete own listings"
  on public.food_listings for delete
  to authenticated
  using (auth.uid() = merchant_id);

-- Customers can view their own reservations
create policy "Customers can view own reservations"
  on public.reservations for select
  to authenticated
  using (auth.uid() = customer_id);

-- Customers can create reservations
create policy "Customers can create reservations"
  on public.reservations for insert
  to authenticated
  with check (auth.uid() = customer_id);

-- Merchants can view reservations for their listings
create policy "Merchants can view reservations for their listings"
  on public.reservations for select
  to authenticated
  using (
    exists (
      select 1 from public.food_listings
      where food_listings.listing_id = reservations.listing_id
      and food_listings.merchant_id = auth.uid()
    )
  );

-- Users can view their own profile
create policy "Users can view own profile"
  on public.users for select
  to authenticated
  using (auth.uid() = user_id);

-- Anyone authenticated can view Merchant profiles (to browse shops)
create policy "Anyone can view merchant profiles"
  on public.users for select
  to authenticated
  using (role = 'merchant');

create policy "Admins can view all profiles"
  on public.users for select
  to authenticated
  using (
    exists (
      select 1 from public.users
      where user_id = auth.uid() and role = 'administrator'
    )
  );

select * from public.food_listings;