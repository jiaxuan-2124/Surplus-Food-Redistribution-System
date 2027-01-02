-- Merchant certificate uploads (bucket + table + policies).
-- Safe to run more than once.

-- Private bucket for certificates
insert into storage.buckets (id, name, public)
values ('merchant-docs', 'merchant-docs', false)
on conflict (id) do nothing;

-- Table that remembers which file belongs to which merchant
create table if not exists public.merchant_documents (
  user_id uuid primary key references auth.users(id) on delete cascade,
  halal_cert_path text,
  hygiene_cert_path text,
  created_at timestamptz default now()
);

alter table public.merchant_documents enable row level security;

-- Anyone signing up can upload (works even before email confirmation)
drop policy if exists "merchant docs upload" on storage.objects;
create policy "merchant docs upload"
on storage.objects for insert to anon, authenticated
with check (bucket_id = 'merchant-docs');

-- Administrators can read all files
drop policy if exists "merchant docs admin read" on storage.objects;
create policy "merchant docs admin read"
on storage.objects for select to authenticated
using (
  bucket_id = 'merchant-docs'
  and exists (
    select 1 from public.users u
    where u.user_id = auth.uid() and u.role = 'administrator'
  )
);

-- A merchant can read ONLY their own files (for the "View" button)
drop policy if exists "merchant_read_own_files" on storage.objects;
create policy "merchant_read_own_files"
on storage.objects for select to authenticated
using (
  bucket_id = 'merchant-docs'
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "merchant docs insert" on public.merchant_documents;
create policy "merchant docs insert"
on public.merchant_documents for insert to anon, authenticated
with check (true);

-- Own row or administrator
drop policy if exists "merchant docs read" on public.merchant_documents;
create policy "merchant docs read"
on public.merchant_documents for select to authenticated
using (
  user_id = auth.uid()
  or exists (
    select 1 from public.users u
    where u.user_id = auth.uid() and u.role = 'administrator'
  )
);