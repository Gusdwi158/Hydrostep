-- HydroStep — Skema Database PostgreSQL, Storage & Row Level Security (Supabase)
-- Jalankan script ini melalui Supabase SQL Editor pada proyek HydroStep.

-- 1. Tabel profiles (1:1 dengan auth.users)
create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  full_name text not null default '',
  daily_water_target_ml integer not null default 2000 check (daily_water_target_ml > 0),
  daily_step_target integer not null default 5000 check (daily_step_target > 0),
  created_at timestamptz not null default now()
);

-- 2. Tabel water_logs (1:N dengan auth.users)
create table if not exists public.water_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  amount_ml integer not null check (amount_ml > 0),
  note text,
  logged_at timestamptz not null default now()
);

-- 3. Tabel workout_logs (1:N dengan auth.users)
create table if not exists public.workout_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  activity_type text not null,
  duration_seconds integer not null check (duration_seconds > 0),
  steps_count integer not null default 0 check (steps_count >= 0),
  photo_url text,
  note text,
  logged_at timestamptz not null default now()
);

-- Indeks untuk mempercepat query per pengguna & tanggal
create index if not exists idx_water_logs_user_logged_at
  on public.water_logs (user_id, logged_at desc);

create index if not exists idx_workout_logs_user_logged_at
  on public.workout_logs (user_id, logged_at desc);

-- Aktifkan Row Level Security (RLS) pada seluruh tabel
alter table public.profiles enable row level security;
alter table public.water_logs enable row level security;
alter table public.workout_logs enable row level security;

-- Kebijakan RLS untuk tabel profiles (auth.uid() = id)
drop policy if exists "profiles_select_own" on public.profiles;
create policy "profiles_select_own"
  on public.profiles for select
  to authenticated
  using (auth.uid() = id);

drop policy if exists "profiles_insert_own" on public.profiles;
create policy "profiles_insert_own"
  on public.profiles for insert
  to authenticated
  with check (auth.uid() = id);

drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own"
  on public.profiles for update
  to authenticated
  using (auth.uid() = id)
  with check (auth.uid() = id);

-- Kebijakan RLS untuk tabel water_logs (auth.uid() = user_id)
drop policy if exists "water_logs_select_own" on public.water_logs;
create policy "water_logs_select_own"
  on public.water_logs for select
  to authenticated
  using (auth.uid() = user_id);

drop policy if exists "water_logs_insert_own" on public.water_logs;
create policy "water_logs_insert_own"
  on public.water_logs for insert
  to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "water_logs_update_own" on public.water_logs;
create policy "water_logs_update_own"
  on public.water_logs for update
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "water_logs_delete_own" on public.water_logs;
create policy "water_logs_delete_own"
  on public.water_logs for delete
  to authenticated
  using (auth.uid() = user_id);

-- Kebijakan RLS untuk tabel workout_logs (auth.uid() = user_id)
drop policy if exists "workout_logs_select_own" on public.workout_logs;
create policy "workout_logs_select_own"
  on public.workout_logs for select
  to authenticated
  using (auth.uid() = user_id);

drop policy if exists "workout_logs_insert_own" on public.workout_logs;
create policy "workout_logs_insert_own"
  on public.workout_logs for insert
  to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "workout_logs_update_own" on public.workout_logs;
create policy "workout_logs_update_own"
  on public.workout_logs for update
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "workout_logs_delete_own" on public.workout_logs;
create policy "workout_logs_delete_own"
  on public.workout_logs for delete
  to authenticated
  using (auth.uid() = user_id);

-- 4. Storage Bucket: workout-photos
insert into storage.buckets (id, name, public)
values ('workout-photos', 'workout-photos', true)
on conflict (id) do nothing;

-- Kebijakan Storage untuk bucket workout-photos (struktur path: <user_id>/<nama_file>)
drop policy if exists "workout_photos_select_authenticated" on storage.objects;
create policy "workout_photos_select_authenticated"
  on storage.objects for select
  to authenticated
  using (
    bucket_id = 'workout-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "workout_photos_insert_own" on storage.objects;
create policy "workout_photos_insert_own"
  on storage.objects for insert
  to authenticated
  with check (
    bucket_id = 'workout-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "workout_photos_delete_own" on storage.objects;
create policy "workout_photos_delete_own"
  on storage.objects for delete
  to authenticated
  using (
    bucket_id = 'workout-photos'
    and (storage.foldername(name))[1] = auth.uid()::text
  );
