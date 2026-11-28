-- Staff photos: private bucket. Anyone with a login can view (via signed
-- URLs); only the Super Admin and managers can add, replace or remove.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('staff-photos', 'staff-photos', false, 5242880,
        array['image/jpeg', 'image/png', 'image/webp', 'image/heic'])
on conflict (id) do nothing;

create policy staff_photos_read on storage.objects
  for select to authenticated
  using (bucket_id = 'staff-photos' and (select private.my_role()) is not null);

create policy staff_photos_add on storage.objects
  for insert to authenticated
  with check (bucket_id = 'staff-photos'
              and (select private.has_role('super_admin', 'manager')));

create policy staff_photos_change on storage.objects
  for update to authenticated
  using (bucket_id = 'staff-photos'
         and (select private.has_role('super_admin', 'manager')))
  with check (bucket_id = 'staff-photos'
              and (select private.has_role('super_admin', 'manager')));

create policy staff_photos_remove on storage.objects
  for delete to authenticated
  using (bucket_id = 'staff-photos'
         and (select private.has_role('super_admin', 'manager')));
