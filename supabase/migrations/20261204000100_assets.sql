-- Thanal · Assets (furniture, appliances, electronics, office things)
--
-- What the home owns, where it is, and what state it is in. Anyone signed in
-- can look things up and report a problem ("the fan in Room 4 is making a
-- noise"); admins and managers add and edit assets, work on the problems and
-- log servicing. Urgent problems notify admins and managers; the person who
-- reported a problem hears when it is fixed.
--
--   assets          one row per thing (or a set of identical things: qty)
--   asset_issues    reported problems → repairs (open → in progress → fixed)
--   asset_services  servicing / maintenance done (AMC visits, cleaning…)
--
-- Tags: GB-A-0001… given by the database. Rooms are linked by id, and the
-- room's name is copied onto the asset (room_label) so staff who can't read
-- the rooms table still see where a thing is.

-- ------------------------------------------------------------------ Tables
create table public.assets (
  id uuid primary key default gen_random_uuid(),
  tag text not null unique,
  name text not null check (length(btrim(name)) between 1 and 120),
  category text not null default 'other'
    check (category in ('furniture','appliance','electronics','office','medical','kitchen','security','other')),
  brand text check (length(brand) <= 80),
  model text check (length(model) <= 80),
  serial_no text check (length(serial_no) <= 80),
  room_id uuid references public.rooms(id) on delete set null,
  room_label text,
  place text check (length(place) <= 80),
  quantity integer not null default 1 check (quantity between 1 and 9999),
  condition text not null default 'good'
    check (condition in ('good','needs_attention','broken','disposed')),
  purchased_on date,
  cost numeric(12,2) check (cost >= 0),
  vendor text check (length(vendor) <= 120),
  vendor_phone text check (vendor_phone ~ '^[0-9+ -]{6,20}$'),
  warranty_until date,
  service_every_months smallint check (service_every_months between 1 and 60),
  last_service_on date,
  next_service_on date,
  photo_path text,
  notes text check (length(notes) <= 2000),
  disposed_on date,
  disposed_reason text check (length(disposed_reason) <= 300),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_by uuid references auth.users(id) on delete set null,
  updated_at timestamptz
);
create index assets_room_idx on public.assets (room_id);
create index assets_next_service_idx on public.assets (next_service_on) where next_service_on is not null;

create table public.asset_issues (
  id uuid primary key default gen_random_uuid(),
  asset_id uuid not null references public.assets(id) on delete cascade,
  problem text not null check (length(btrim(problem)) between 2 and 1000),
  urgency text not null default 'normal' check (urgency in ('low','normal','urgent')),
  status text not null default 'open' check (status in ('open','in_progress','fixed','cant_fix')),
  photo_path text,
  reported_by uuid references auth.users(id) on delete set null,
  reported_name text,
  reported_at timestamptz not null default now(),
  assigned_to text check (length(assigned_to) <= 120),
  cost numeric(12,2) check (cost >= 0),
  resolved_note text check (length(resolved_note) <= 1000),
  resolved_by uuid references auth.users(id) on delete set null,
  resolved_at timestamptz,
  updated_at timestamptz
);
create index asset_issues_asset_idx on public.asset_issues (asset_id);
create index asset_issues_open_idx on public.asset_issues (status) where status in ('open','in_progress');
create index asset_issues_reporter_idx on public.asset_issues (reported_by);

create table public.asset_services (
  id uuid primary key default gen_random_uuid(),
  asset_id uuid not null references public.assets(id) on delete cascade,
  done_on date not null default current_date,
  kind text not null default 'service' check (kind in ('service','repair','inspection','cleaning')),
  done_by text check (length(done_by) <= 120),
  cost numeric(12,2) check (cost >= 0),
  note text check (length(note) <= 1000),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);
create index asset_services_asset_idx on public.asset_services (asset_id, done_on desc);

-- ---------------------------------------------------------------- Triggers
create or replace function private.next_service(p_last date, p_bought date, p_made timestamptz, p_every smallint)
returns date language sql immutable set search_path = '' as $$
  select case when p_every is null then null
              else (coalesce(p_last, p_bought, p_made::date) + make_interval(months => p_every))::date end
$$;

create or replace function private.asset_defaults()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    new.tag := 'GB-A-' || lpad(private.next_number('asset')::text, 4, '0');
    new.created_by := coalesce(auth.uid(), new.created_by);
    new.created_at := now();
    new.updated_by := null;
    new.updated_at := null;
  else
    new.tag := old.tag;
    new.created_by := old.created_by;
    new.created_at := old.created_at;
    new.updated_by := auth.uid();
    new.updated_at := now();
  end if;
  new.name := btrim(new.name);
  new.place := nullif(btrim(new.place), '');
  if new.room_id is null then
    new.room_label := null;
  elsif tg_op = 'INSERT' or new.room_id is distinct from old.room_id or new.room_label is null then
    select private.room_label(r.block, r.name, 1, null) into new.room_label
      from public.rooms r where r.id = new.room_id;
  end if;
  if new.condition = 'disposed' then
    new.disposed_on := coalesce(new.disposed_on, current_date);
    new.next_service_on := null;
  else
    new.disposed_on := null;
    new.disposed_reason := null;
    new.next_service_on := private.next_service(new.last_service_on, new.purchased_on,
                                                new.created_at, new.service_every_months);
  end if;
  return new;
end $$;
create trigger asset_defaults before insert or update on public.assets
  for each row execute function private.asset_defaults();

-- A renamed room renames the label on its assets.
create or replace function private.asset_room_relabel()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.block is distinct from old.block or new.name is distinct from old.name then
    update public.assets set room_label = private.room_label(new.block, new.name, 1, null)
     where room_id = new.id;
  end if;
  return new;
end $$;
create trigger asset_room_relabel after update on public.rooms
  for each row execute function private.asset_room_relabel();

create or replace function private.asset_issue_defaults()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    new.reported_by := coalesce(auth.uid(), new.reported_by);
    new.reported_at := now();
    select coalesce(nullif(btrim(p.preferred_name), ''), l.display_name)
      into new.reported_name
      from public.logins l left join public.profiles p on p.user_id = l.user_id
     where l.user_id = new.reported_by;
    new.status := 'open';
    new.assigned_to := null;
    new.cost := null;
    new.resolved_note := null;
    new.resolved_by := null;
    new.resolved_at := null;
    new.updated_at := null;
  else
    new.asset_id := old.asset_id;
    new.reported_by := old.reported_by;
    new.reported_name := old.reported_name;
    new.reported_at := old.reported_at;
    new.updated_at := now();
    if new.status in ('fixed','cant_fix') then
      if old.status not in ('fixed','cant_fix') then
        new.resolved_by := auth.uid();
        new.resolved_at := now();
      else
        new.resolved_by := old.resolved_by;
        new.resolved_at := old.resolved_at;
      end if;
    else
      new.resolved_by := null;
      new.resolved_at := null;
    end if;
  end if;
  new.problem := btrim(new.problem);
  new.assigned_to := nullif(btrim(new.assigned_to), '');
  return new;
end $$;
create trigger asset_issue_defaults before insert or update on public.asset_issues
  for each row execute function private.asset_issue_defaults();

-- Keep the asset's condition in step with its problems, and send pushes.
create or replace function private.asset_issue_after()
returns trigger language plpgsql security definer set search_path = '' as $$
declare v_url text; v_secret text; v_kind text;
begin
  if tg_op = 'INSERT' then
    update public.assets set condition = 'needs_attention'
     where id = new.asset_id and condition = 'good';
    if new.urgency = 'urgent' then v_kind := 'asset_issue'; end if;
  elsif new.status = 'fixed' and old.status <> 'fixed' then
    if not exists (select 1 from public.asset_issues i
                    where i.asset_id = new.asset_id and i.id <> new.id
                      and i.status in ('open','in_progress')) then
      update public.assets set condition = 'good'
       where id = new.asset_id and condition in ('needs_attention','broken');
    end if;
    if new.reported_by is not null and new.reported_by is distinct from auth.uid() then
      v_kind := 'asset_fixed';
    end if;
  end if;

  if v_kind is null then return new; end if;
  begin
    select decrypted_secret into v_url from vault.decrypted_secrets where name = 'send_push_url';
    select decrypted_secret into v_secret from vault.decrypted_secrets where name = 'push_hook_secret';
    if v_url is not null and v_secret is not null then
      perform net.http_post(
        url := v_url,
        body := jsonb_build_object('kind', v_kind, 'id', new.id),
        headers := jsonb_build_object('Content-Type','application/json','x-push-secret', v_secret),
        timeout_milliseconds := 5000);
    end if;
  exception when others then
    null; -- a failed notification never blocks the report
  end;
  return new;
end $$;
create trigger asset_issue_after after insert or update on public.asset_issues
  for each row execute function private.asset_issue_after();

create or replace function private.asset_service_defaults()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  new.created_by := coalesce(auth.uid(), new.created_by);
  new.created_at := now();
  new.done_by := nullif(btrim(new.done_by), '');
  return new;
end $$;
create trigger asset_service_defaults before insert on public.asset_services
  for each row execute function private.asset_service_defaults();

-- The last service date is the newest one logged.
create or replace function private.asset_service_after()
returns trigger language plpgsql security definer set search_path = '' as $$
declare a uuid := coalesce(new.asset_id, old.asset_id);
begin
  update public.assets set last_service_on =
    (select max(s.done_on) from public.asset_services s where s.asset_id = a)
   where id = a;
  return null;
end $$;
create trigger asset_service_after after insert or update or delete on public.asset_services
  for each row execute function private.asset_service_after();

revoke all on function private.asset_defaults(), private.asset_room_relabel(),
  private.asset_issue_defaults(), private.asset_issue_after(),
  private.asset_service_defaults(), private.asset_service_after() from public, anon, authenticated;

-- --------------------------------------------------------------------- RLS
alter table public.assets enable row level security;
alter table public.asset_issues enable row level security;
alter table public.asset_services enable row level security;

create policy assets_read on public.assets for select to authenticated
  using ((select private.my_role()) is not null);
create policy assets_add on public.assets for insert to authenticated
  with check ((select private.has_role('super_admin','manager')));
create policy assets_edit on public.assets for update to authenticated
  using ((select private.has_role('super_admin','manager')))
  with check ((select private.has_role('super_admin','manager')));
create policy assets_remove on public.assets for delete to authenticated
  using ((select private.has_role('super_admin')));

create policy asset_issues_read on public.asset_issues for select to authenticated
  using ((select private.my_role()) is not null);
create policy asset_issues_report on public.asset_issues for insert to authenticated
  with check ((select private.my_role()) is not null);
create policy asset_issues_edit on public.asset_issues for update to authenticated
  using ((select private.has_role('super_admin','manager')))
  with check ((select private.has_role('super_admin','manager')));
-- The reporter can take back a report nobody has started on.
create policy asset_issues_remove on public.asset_issues for delete to authenticated
  using ((select private.has_role('super_admin','manager'))
         or (reported_by = (select auth.uid()) and status = 'open'));

create policy asset_services_read on public.asset_services for select to authenticated
  using ((select private.my_role()) is not null);
create policy asset_services_add on public.asset_services for insert to authenticated
  with check ((select private.has_role('super_admin','manager')));
create policy asset_services_edit on public.asset_services for update to authenticated
  using ((select private.has_role('super_admin','manager')))
  with check ((select private.has_role('super_admin','manager')));
create policy asset_services_remove on public.asset_services for delete to authenticated
  using ((select private.has_role('super_admin','manager')));

-- ------------------------------------------------------------------ Photos
-- assets/<asset id>/… (managers) · issues/<anything>/… (anyone reporting)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('asset-photos', 'asset-photos', false, 10485760,
        array['image/jpeg','image/png','image/webp','image/heic'])
on conflict (id) do nothing;

create policy asset_photos_read on storage.objects for select to authenticated
  using (bucket_id = 'asset-photos' and (select private.my_role()) is not null);
create policy asset_photos_upload on storage.objects for insert to authenticated
  with check (bucket_id = 'asset-photos' and (
    ((storage.foldername(name))[1] = 'issues' and (select private.my_role()) is not null)
    or ((storage.foldername(name))[1] = 'assets' and (select private.has_role('super_admin','manager')))));
create policy asset_photos_replace on storage.objects for update to authenticated
  using (bucket_id = 'asset-photos' and (select private.has_role('super_admin','manager')));
create policy asset_photos_remove on storage.objects for delete to authenticated
  using (bucket_id = 'asset-photos' and (owner_id = (select auth.uid())::text
         or (select private.has_role('super_admin','manager'))));

-- ---------------------------------------------------------------- Realtime
alter publication supabase_realtime add table public.assets, public.asset_issues, public.asset_services;
