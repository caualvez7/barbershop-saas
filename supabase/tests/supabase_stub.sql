-- Minimal stand-in for the parts of Supabase that the migrations and the RLS
-- tests depend on (roles, auth.uid(), storage.objects). Lets the tests run on
-- a plain Postgres without Docker. Never apply this to a real Supabase project.

-- Roles are cluster-wide, so they may exist from a previous run.
do $$ begin
  if not exists (select 1 from pg_roles where rolname = 'anon') then create role anon nologin; end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then create role authenticated nologin; end if;
  if not exists (select 1 from pg_roles where rolname = 'service_role') then create role service_role nologin bypassrls; end if;
end $$;
grant anon, authenticated to current_user;

create extension if not exists pgcrypto;

create schema auth;
create table auth.users (id uuid primary key default gen_random_uuid(), email text);
create function auth.uid() returns uuid language sql stable as $$
  select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid
$$;
grant usage on schema auth to anon, authenticated;
grant execute on function auth.uid() to anon, authenticated;

create schema storage;
create table storage.buckets (id text primary key, name text, public boolean);
create table storage.objects (
  id uuid primary key default gen_random_uuid(),
  bucket_id text references storage.buckets(id),
  name text
);
alter table storage.objects enable row level security;
create function storage.foldername(name text) returns text[] language sql immutable as $$
  select (string_to_array(name, '/'))[1:array_length(string_to_array(name, '/'), 1) - 1]
$$;
grant usage on schema storage to anon, authenticated;
grant select, insert, update, delete on storage.objects to anon, authenticated;
grant execute on function storage.foldername(text) to anon, authenticated;

-- Supabase's own event-trigger function, present in production.
create function public.rls_auto_enable() returns event_trigger language plpgsql security definer as $$ begin end $$;

-- Supabase grants table privileges in public to the API roles by default;
-- RLS is what actually restricts access.
alter default privileges in schema public grant all on tables to anon, authenticated;
-- Like Supabase, grant EXECUTE on new functions to the API roles directly
-- (a "revoke ... from public" does not undo these grants).
alter default privileges in schema public grant execute on functions to anon, authenticated;
grant usage on schema public to anon, authenticated;
