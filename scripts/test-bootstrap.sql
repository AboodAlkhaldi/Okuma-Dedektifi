-- ════════════════════════════════════════════════════════════════════
--  TEST BOOTSTRAP — mock Supabase scaffolding for local validation.
--  This file is NOT shipped to production — Supabase provides all of
--  this natively. We only need it so we can run our migrations
--  against a vanilla Postgres for syntax + RLS testing.
-- ════════════════════════════════════════════════════════════════════

-- Roles (Supabase has these)
do $$ begin
  if not exists (select 1 from pg_roles where rolname = 'anon') then
    create role anon nologin;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then
    create role authenticated nologin;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'service_role') then
    create role service_role nologin bypassrls;
  end if;
end $$;

grant usage on schema public to anon, authenticated, service_role;
grant all   on schema public to service_role;
alter default privileges in schema public
  grant select, insert, update, delete on tables to authenticated;
alter default privileges in schema public
  grant usage, select on sequences to authenticated;
alter default privileges in schema public
  grant execute on functions to authenticated;

-- Schemas Supabase provides
create schema if not exists auth;
create schema if not exists storage;
create schema if not exists extensions;

grant usage on schema auth, storage, extensions to anon, authenticated, service_role;

-- auth.users — minimum mock for the FK in profiles + the trigger source
create table if not exists auth.users (
  id                    uuid primary key default gen_random_uuid(),
  email                 text unique,
  raw_user_meta_data    jsonb default '{}'::jsonb,
  created_at            timestamptz default now()
);

-- auth.uid() — mock that reads from a session var.
-- Supabase derives this from the JWT.
create or replace function auth.uid()
returns uuid
language sql
stable
as $$
  select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid;
$$;

-- auth.role() — mock; returns 'authenticated' if a uid is set, else 'anon'.
create or replace function auth.role()
returns text
language sql
stable
as $$
  select case when nullif(current_setting('request.jwt.claim.sub', true), '') is null
              then 'anon' else 'authenticated' end;
$$;

-- storage.buckets and storage.objects — mock for migration 005 to compile.
create table if not exists storage.buckets (
  id                   text primary key,
  name                 text,
  public               boolean default false,
  file_size_limit      bigint,
  allowed_mime_types   text[],
  created_at           timestamptz default now()
);

create table if not exists storage.objects (
  id          uuid primary key default gen_random_uuid(),
  bucket_id   text references storage.buckets(id),
  name        text,
  owner       uuid,
  created_at  timestamptz default now()
);

-- storage.foldername() — splits the path on '/' and returns the segments
create or replace function storage.foldername(name text)
returns text[]
language sql
immutable
as $$
  select string_to_array(name, '/');
$$;

alter table storage.objects enable row level security;

-- In real Supabase, the storage extension grants these. We mock that here.
grant select, insert, update, delete on storage.objects to authenticated, anon;
grant select, insert, update, delete on storage.buckets to authenticated, anon;
