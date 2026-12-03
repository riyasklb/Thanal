-- Visitor (donor / well-wisher) profiles: a photo and the personal details
-- that help staff welcome people properly — birthday, wedding anniversary,
-- family (with their birthdays), languages, occupation, address, a WhatsApp
-- number and how they like to be contacted, and skills for volunteers.
-- Same people can see and edit them as before (admin, manager, front
-- office); only kept with the person's permission (asked in the app).

alter table public.donors
  add column photo_path text,
  add column gender text not null default ''
    check (gender in ('', 'female', 'male', 'other')),
  add column birth_day smallint check (birth_day between 1 and 31),
  add column birth_month smallint check (birth_month between 1 and 12),
  add column birth_year smallint check (birth_year between 1900 and 2100),
  add column anniversary_day smallint check (anniversary_day between 1 and 31),
  add column anniversary_month smallint check (anniversary_month between 1 and 12),
  add column anniversary_year smallint check (anniversary_year between 1900 and 2100),
  add column whatsapp text not null default ''
    check (whatsapp = '' or whatsapp ~ '^[0-9]{10}$'),
  add column alt_phone text not null default ''
    check (alt_phone = '' or alt_phone ~ '^[0-9]{10}$'),
  add column address text not null default '' check (char_length(address) <= 300),
  add column occupation text not null default '' check (char_length(occupation) <= 80),
  add column languages text[] not null default '{}',
  add column preferred_contact text not null default ''
    check (preferred_contact in ('', 'call', 'whatsapp', 'email', 'visit')),
  add column skills text[] not null default '{}',
  add column family jsonb not null default '[]' check (jsonb_typeof(family) = 'array'),
  add constraint donors_birthday_whole
    check ((birth_day is null) = (birth_month is null)),
  add constraint donors_anniversary_whole
    check ((anniversary_day is null) = (anniversary_month is null));

-- ------------------------------------------------------------------ Photos
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('visitor-photos', 'visitor-photos', false, 5242880,
        array['image/jpeg','image/png','image/webp','image/heic'])
on conflict (id) do nothing;

create policy visitor_photos_read on storage.objects for select to authenticated
  using (bucket_id = 'visitor-photos'
         and (select private.has_role('super_admin','manager','front_office')));
create policy visitor_photos_add on storage.objects for insert to authenticated
  with check (bucket_id = 'visitor-photos'
              and (select private.has_role('super_admin','manager','front_office')));
create policy visitor_photos_change on storage.objects for update to authenticated
  using (bucket_id = 'visitor-photos'
         and (select private.has_role('super_admin','manager','front_office')));
create policy visitor_photos_remove on storage.objects for delete to authenticated
  using (bucket_id = 'visitor-photos'
         and (select private.has_role('super_admin','manager','front_office')));
