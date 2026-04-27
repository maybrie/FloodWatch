-- Run this in Supabase SQL editor.
-- Creates tables used by FloodWatch app for persistent user/data storage.

create table if not exists public.app_users (
  username text primary key,
  full_name text not null,
  email text not null unique,
  password text not null,
  role text not null default 'user',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.flood_reports (
  id text primary key,
  username text not null,
  name text not null,
  address text not null,
  level text not null,
  image_path text,
  image_base64 text,
  created_at timestamptz not null default now()
);

create table if not exists public.user_profiles (
  username text primary key,
  full_name text not null,
  gender text,
  birthday text,
  phone text,
  email text,
  display_username text,
  address text,
  avatar text,
  updated_at timestamptz not null default now()
);

create table if not exists public.user_safety_settings (
  username text primary key,
  checklist_json jsonb,
  reminder_enabled boolean not null default false,
  updated_at timestamptz not null default now()
);

create table if not exists public.admin_alerts (
  id text primary key,
  title text not null,
  detail text not null,
  severity text not null,
  status text not null default 'active',
  updated_at timestamptz not null default now(),
  notified_at timestamptz,
  resolved_at timestamptz
);

alter table public.app_users enable row level security;
alter table public.flood_reports enable row level security;
alter table public.user_profiles enable row level security;
alter table public.user_safety_settings enable row level security;
alter table public.admin_alerts enable row level security;

-- Demo policy: allow authenticated and anon clients for development.
-- Tighten these policies before production deployment.
do $$
begin
  if not exists (
    select 1 from pg_policies where schemaname='public' and tablename='app_users' and policyname='app_users_dev_all'
  ) then
    create policy app_users_dev_all on public.app_users for all to anon, authenticated using (true) with check (true);
  end if;

  if not exists (
    select 1 from pg_policies where schemaname='public' and tablename='flood_reports' and policyname='flood_reports_dev_all'
  ) then
    create policy flood_reports_dev_all on public.flood_reports for all to anon, authenticated using (true) with check (true);
  end if;

  if not exists (
    select 1 from pg_policies where schemaname='public' and tablename='user_profiles' and policyname='user_profiles_dev_all'
  ) then
    create policy user_profiles_dev_all on public.user_profiles for all to anon, authenticated using (true) with check (true);
  end if;

  if not exists (
    select 1 from pg_policies where schemaname='public' and tablename='user_safety_settings' and policyname='user_safety_settings_dev_all'
  ) then
    create policy user_safety_settings_dev_all on public.user_safety_settings for all to anon, authenticated using (true) with check (true);
  end if;

  if not exists (
    select 1 from pg_policies where schemaname='public' and tablename='admin_alerts' and policyname='admin_alerts_dev_all'
  ) then
    create policy admin_alerts_dev_all on public.admin_alerts for all to anon, authenticated using (true) with check (true);
  end if;
end $$;
