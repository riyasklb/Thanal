-- My profile: each person's own details (photo, contacts, emergency
-- contact, a few personal facts). One row per login.
--
-- Who sees what:
--   * the person themselves: read + add + edit their own row
--   * Super Admin / managers: read (so they can reach an emergency contact)
--   * nobody edits someone else's profile; rows go when the login goes
--
-- Photos live in the existing staff-photos bucket under self/<user id>/,
-- so a person linked to the staff list shows the same photo there.

create table public.profiles (
  user_id             uuid primary key
                      references public.logins (user_id) on delete cascade,
  preferred_name      text not null default ''
                      check (char_length(preferred_name) <= 40),
  photo_path          text,
  email               text not null default ''
                      check (email = '' or email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
  whatsapp            text not null default ''
                      check (whatsapp = '' or whatsapp ~ '^[0-9]{10}$'),
  date_of_birth       date check (date_of_birth >= date '1930-01-01'),
  blood_group         text not null default ''
                      check (blood_group in ('', 'A+', 'A-', 'B+', 'B-',
                                             'AB+', 'AB-', 'O+', 'O-')),
  address             text not null default ''
                      check (char_length(address) <= 300),
  languages           text[] not null default '{}',
  qualification       text not null default ''
                      check (char_length(qualification) <= 120),
  registration_no     text not null default ''
                      check (char_length(registration_no) <= 60),
  emergency_name      text not null default ''
                      check (char_length(emergency_name) <= 80),
  emergency_relation  text not null default ''
                      check (char_length(emergency_relation) <= 40),
  emergency_phone     text not null default ''
                      check (emergency_phone = '' or emergency_phone ~ '^[0-9]{10}$'),
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now()
);

comment on table public.profiles is
  'Each login holder''s own details. Edited only by that person; read by them and by Super Admin / managers.';

create trigger profiles_touch
  before update on public.profiles
  for each row execute function private.touch_updated_at();

-- Keep the staff list in step for people who are on it (linked by
-- logins.staff_id, or by the same mobile number).
create or replace function private.sync_profile_to_staff()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  sid bigint;
begin
  select coalesce(l.staff_id,
                  (select s.id from public.staff s where s.phone = l.phone limit 1))
    into sid
    from public.logins l
   where l.user_id = new.user_id;
  if sid is null then
    return new;
  end if;

  update public.staff s set
    photo_path = case
      when new.photo_path is not null
       and (tg_op = 'INSERT' or new.photo_path is distinct from old.photo_path)
      then new.photo_path else s.photo_path end,
    emergency_name = case
      when new.emergency_name <> ''
       and (tg_op = 'INSERT' or new.emergency_name is distinct from old.emergency_name)
      then new.emergency_name else s.emergency_name end,
    emergency_phone = case
      when new.emergency_phone <> ''
       and (tg_op = 'INSERT' or new.emergency_phone is distinct from old.emergency_phone)
      then new.emergency_phone else s.emergency_phone end,
    qualification = case
      when new.qualification <> ''
       and (tg_op = 'INSERT' or new.qualification is distinct from old.qualification)
      then new.qualification else s.qualification end
  where s.id = sid;
  return new;
end;
$$;

revoke execute on function private.sync_profile_to_staff() from public, anon, authenticated;

create trigger profiles_sync_staff
  after insert or update on public.profiles
  for each row execute function private.sync_profile_to_staff();

-- ------------------------------------------------------------------ RLS
alter table public.profiles enable row level security;
revoke all on public.profiles from anon;
grant select, insert, update on public.profiles to authenticated;

create policy profiles_read on public.profiles
  for select to authenticated
  using (user_id = (select auth.uid())
         or (select private.has_role('super_admin', 'manager')));

create policy profiles_add on public.profiles
  for insert to authenticated
  with check (user_id = (select auth.uid())
              and (select private.my_role()) is not null);

create policy profiles_edit on public.profiles
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid())
              and (select private.my_role()) is not null);

-- -------------------------------------------- Own photo in staff-photos
-- Anyone signed in may add, replace or remove files in their own
-- self/<user id>/ folder (reading is already open to every login).
create policy staff_photos_self_add on storage.objects
  for insert to authenticated
  with check (bucket_id = 'staff-photos'
              and (storage.foldername(name))[1] = 'self'
              and (storage.foldername(name))[2] = (select auth.uid())::text
              and (select private.my_role()) is not null);

create policy staff_photos_self_change on storage.objects
  for update to authenticated
  using (bucket_id = 'staff-photos'
         and (storage.foldername(name))[1] = 'self'
         and (storage.foldername(name))[2] = (select auth.uid())::text)
  with check (bucket_id = 'staff-photos'
              and (storage.foldername(name))[1] = 'self'
              and (storage.foldername(name))[2] = (select auth.uid())::text);

create policy staff_photos_self_remove on storage.objects
  for delete to authenticated
  using (bucket_id = 'staff-photos'
         and (storage.foldername(name))[1] = 'self'
         and (storage.foldername(name))[2] = (select auth.uid())::text);

-- Live updates (e.g. an admin's Logins list showing a new photo).
alter publication supabase_realtime add table public.profiles;
