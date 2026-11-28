-- Thanal · Gandhibhavan International Trust
-- Logins, roles, the staff list and the activity log.
--
-- How sign-in works
--   * Each person signs in with their mobile number and a 6-digit PIN.
--     In Supabase Auth they are a user with email "<mobile>@login.thanal.app"
--     and the PIN as their password (Auth stores it hashed).
--   * Logins are only created by the `admin-users` Edge Function (service
--     role), never from the app directly. It sets a one-time code; the person
--     uses it once and then chooses their own PIN (must_set_pin = false).
--   * Every rule below is enforced in the database (RLS), so a phone with an
--     old app version still can't see what its role doesn't allow.
--
-- Roles
--   super_admin   everything, creates managers, reads the activity log
--   manager       everything in the house, creates nurse / front office logins
--   nurse         residents incl. health and admissions, family visits
--   front_office  visitors and donations, residents' basic details only
--   staff         (later) contacts and care notes

-- ------------------------------------------------------------------ Types

create type public.app_role as enum (
  'super_admin', 'manager', 'nurse', 'front_office', 'staff'
);

create type public.department as enum (
  'medical', 'elder_care', 'psychosocial', 'de_addiction', 'childrens_home',
  'special_school', 'kitchen', 'housekeeping', 'security', 'office',
  'maintenance'
);

-- Helpers live in a schema the API does not expose.
create schema if not exists private;

-- ------------------------------------------------------------------ Staff

create table public.staff (
  id               bigint generated always as identity primary key,
  name             text not null check (char_length(name) between 3 and 80),
  job              text not null check (char_length(job) between 2 and 60),
  department       public.department not null,
  phone            text not null unique check (phone ~ '^[0-9]{10}$'),
  is_head          boolean not null default false,
  responsibilities text[] not null default '{}',
  work_place       text not null default '',
  qualification    text not null default '',
  joined_on        date,
  emergency_name   text not null default '',
  emergency_phone  text not null default ''
                   check (emergency_phone = '' or emergency_phone ~ '^[0-9]{10}$'),
  photo_path       text,
  notes            text not null default '',
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now()
);

create index staff_department_idx on public.staff (department);

comment on table public.staff is
  'Everyone who works in the house, department by department. Kept simple: no shifts, leave or hiring.';

-- ------------------------------------------------------------------ Logins

create table public.logins (
  user_id       uuid primary key references auth.users (id) on delete cascade,
  staff_id      bigint unique references public.staff (id) on delete set null,
  display_name  text not null check (char_length(display_name) between 2 and 80),
  phone         text not null unique check (phone ~ '^[0-9]{10}$'),
  role          public.app_role not null,
  active        boolean not null default true,
  must_set_pin  boolean not null default true,
  created_by    uuid references auth.users (id) on delete set null,
  created_at    timestamptz not null default now(),
  last_sign_in  timestamptz
);

create index logins_created_by_idx on public.logins (created_by);
create index logins_role_idx on public.logins (role) where active;

comment on table public.logins is
  'Who can sign in to Thanal and with which role. Written only by the admin-users Edge Function.';

-- ------------------------------------------------------------ Activity log

create table public.activity_log (
  id          bigint generated always as identity primary key,
  at          timestamptz not null default now(),
  actor       uuid references auth.users (id) on delete set null,
  actor_name  text not null default '',
  actor_role  public.app_role,
  action      text not null check (char_length(action) between 2 and 80),
  detail      text not null default '' check (char_length(detail) <= 300)
);

create index activity_log_at_idx on public.activity_log (at desc);
create index activity_log_actor_idx on public.activity_log (actor, at desc);

comment on table public.activity_log is
  'Append-only record of who did what. Readable by the Super Admin only.';

-- ---------------------------------------------------------------- Helpers

-- The signed-in person's role, or null when they have no active login.
create or replace function private.my_role()
returns public.app_role
language sql
stable
security definer
set search_path = ''
as $$
  select l.role
  from public.logins l
  where l.user_id = (select auth.uid())
    and l.active
$$;

-- True when the signed-in person has one of the given roles.
create or replace function private.has_role(variadic roles public.app_role[])
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select private.my_role()) = any (roles), false)
$$;

revoke all on schema private from public;
grant usage on schema private to authenticated;
revoke execute on all functions in schema private from public, anon;
grant execute on function private.my_role() to authenticated;
grant execute on function private.has_role(public.app_role[]) to authenticated;

-- Keep staff.updated_at honest.
create or replace function private.touch_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end
$$;

create trigger staff_touch
  before update on public.staff
  for each row execute function private.touch_updated_at();

-- Stamp who wrote an activity entry; the app cannot claim to be someone else.
create or replace function private.stamp_activity()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  me public.logins%rowtype;
begin
  if (select auth.uid()) is not null then
    select * into me from public.logins where user_id = (select auth.uid());
    new.actor := (select auth.uid());
    new.actor_name := coalesce(me.display_name, '');
    new.actor_role := me.role;
  end if;
  new.at := now();
  return new;
end
$$;

create trigger activity_stamp
  before insert on public.activity_log
  for each row execute function private.stamp_activity();

-- Called once after the person chooses their own PIN (auth.updateUser).
create or replace function public.finish_pin_setup()
returns void
language sql
security definer
set search_path = ''
as $$
  update public.logins
     set must_set_pin = false,
         last_sign_in = now()
   where user_id = (select auth.uid())
     and active;
$$;

-- Called after every sign-in, so admins can see who still uses the app.
create or replace function public.touch_sign_in()
returns void
language sql
security definer
set search_path = ''
as $$
  update public.logins
     set last_sign_in = now()
   where user_id = (select auth.uid())
     and active;
$$;

revoke execute on function public.finish_pin_setup() from public, anon;
revoke execute on function public.touch_sign_in() from public, anon;
grant execute on function public.finish_pin_setup() to authenticated;
grant execute on function public.touch_sign_in() to authenticated;

-- ------------------------------------------------------------------- RLS

alter table public.staff enable row level security;
alter table public.logins enable row level security;
alter table public.activity_log enable row level security;

-- Staff: everyone with a login can see the team and call them;
-- managers keep the list; only the Super Admin removes people.
create policy staff_read on public.staff
  for select to authenticated
  using ((select private.my_role()) is not null);

create policy staff_add on public.staff
  for insert to authenticated
  with check ((select private.has_role('super_admin', 'manager')));

create policy staff_edit on public.staff
  for update to authenticated
  using ((select private.has_role('super_admin', 'manager')))
  with check ((select private.has_role('super_admin', 'manager')));

create policy staff_remove on public.staff
  for delete to authenticated
  using ((select private.has_role('super_admin')));

-- Logins: you see your own; admins see everyone's.
-- No insert/update/delete policies: only the Edge Function (service role)
-- writes this table.
create policy logins_read on public.logins
  for select to authenticated
  using (
    user_id = (select auth.uid())
    or (select private.has_role('super_admin', 'manager'))
  );

-- Activity log: anyone signed in can add an entry (stamped by trigger);
-- only the Super Admin can read it; nobody can edit or delete it.
create policy activity_add on public.activity_log
  for insert to authenticated
  with check ((select private.my_role()) is not null);

create policy activity_read on public.activity_log
  for select to authenticated
  using ((select private.has_role('super_admin')));

-- The anon key gets nothing from these tables.
revoke all on public.staff, public.logins, public.activity_log from anon;
