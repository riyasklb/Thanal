-- Daily care: the medicine record (who gave which dose, when), medicine
-- stock that counts itself down, hospital trips, doctor appointments,
-- shift handover notes, and leaving the home.
--
-- Everything here is for the care team (super admin, manager, nurse).

-- ------------------------------------------------------------ Medicines

-- One row per dose that was dealt with. No row = still pending.
create table public.med_doses (
  id          uuid primary key default gen_random_uuid(),
  resident_id uuid not null references public.residents (id) on delete cascade,
  day         date not null,
  med_name    text not null,
  dose        text not null default '',
  due         time not null,
  status      text not null check (status in ('given', 'refused', 'held', 'missed')),
  note        text not null default '' check (char_length(note) <= 500),
  by_name     text not null default '',
  by_user     uuid default auth.uid(),
  at          timestamptz not null default now(),
  unique (resident_id, day, med_name, due)
);
create index med_doses_day on public.med_doses (day);
create index med_doses_resident_day on public.med_doses (resident_id, day);

-- How many of each medicine are left for a resident.
create table public.med_stock (
  resident_id uuid not null references public.residents (id) on delete cascade,
  med_name    text not null,
  count       integer not null default 0 check (count >= 0),
  unit        text not null default 'tablets',
  updated_at  timestamptz not null default now(),
  primary key (resident_id, med_name)
);

-- Giving a dose takes one from stock; undoing it puts it back.
create or replace function private.med_stock_follow()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op in ('UPDATE', 'DELETE') and old.status = 'given' then
    update public.med_stock
       set count = count + 1, updated_at = now()
     where resident_id = old.resident_id and med_name = old.med_name;
  end if;
  if tg_op in ('INSERT', 'UPDATE') and new.status = 'given' then
    update public.med_stock
       set count = greatest(count - 1, 0), updated_at = now()
     where resident_id = new.resident_id and med_name = new.med_name;
  end if;
  return coalesce(new, old);
end
$$;
revoke execute on function private.med_stock_follow() from public, anon, authenticated;

create trigger med_doses_stock
  after insert or update or delete on public.med_doses
  for each row execute function private.med_stock_follow();

-- ------------------------------------------------------- Hospital trips

create table public.hospital_trips (
  id            uuid primary key default gen_random_uuid(),
  resident_id   uuid not null references public.residents (id) on delete cascade,
  hospital      text not null check (char_length(hospital) between 1 and 200),
  reason        text not null default '',
  urgent        boolean not null default false,
  escort        text not null default '',
  left_at       timestamptz not null default now(),
  expected_back date,
  returned_at   timestamptz,
  outcome       text not null default '',
  created_by    uuid default auth.uid(),
  created_at    timestamptz not null default now()
);
create index hospital_trips_resident on public.hospital_trips (resident_id);
-- Only one open trip per resident.
create unique index hospital_trips_one_open
  on public.hospital_trips (resident_id) where returned_at is null;

create or replace function public.send_to_hospital(
  p_resident uuid, p_hospital text, p_reason text, p_urgent boolean,
  p_escort text, p_expected date)
returns uuid
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_id uuid;
begin
  insert into public.hospital_trips
    (resident_id, hospital, reason, urgent, escort, expected_back)
  values (p_resident, trim(p_hospital), coalesce(trim(p_reason), ''),
          coalesce(p_urgent, false), coalesce(trim(p_escort), ''), p_expected)
  returning id into v_id;

  update public.residents set status = 'hospital' where id = p_resident;

  insert into public.resident_notes (resident_id, kind, title, detail, at)
  values (p_resident, 'health', 'Sent to hospital · ' || trim(p_hospital),
          concat_ws(' · ',
            nullif(trim(coalesce(p_reason, '')), ''),
            case when p_urgent then 'Emergency' end,
            case when coalesce(trim(p_escort), '') <> '' then 'With ' || trim(p_escort) end),
          now());
  return v_id;
end
$$;

create or replace function public.back_from_hospital(p_trip uuid, p_outcome text)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_resident uuid;
  v_hospital text;
  v_left timestamptz;
  v_days integer;
begin
  update public.hospital_trips
     set returned_at = now(), outcome = coalesce(trim(p_outcome), '')
   where id = p_trip and returned_at is null
  returning resident_id, hospital, left_at into v_resident, v_hospital, v_left;
  if v_resident is null then
    raise exception 'This hospital trip is already closed.';
  end if;

  update public.residents set status = 'present' where id = v_resident;

  v_days := greatest((now()::date - v_left::date), 0);
  insert into public.resident_notes (resident_id, kind, title, detail, at)
  values (v_resident, 'health', 'Back from hospital · ' || v_hospital,
          concat_ws(' · ',
            case when v_days = 0 then 'Same day'
                 when v_days = 1 then '1 day away'
                 else v_days || ' days away' end,
            nullif(trim(coalesce(p_outcome, '')), '')),
          now());
end
$$;

-- ---------------------------------------------------------- Appointments

create table public.care_appointments (
  id          uuid primary key default gen_random_uuid(),
  resident_id uuid not null references public.residents (id) on delete cascade,
  kind        text not null check (kind in
                ('doctor', 'hospital', 'lab', 'eye', 'dental', 'therapy', 'counselling', 'other')),
  title       text not null default '',
  at          timestamptz not null,
  place       text not null default '',
  with_whom   text not null default '',
  notes       text not null default '',
  status      text not null default 'planned'
                check (status in ('planned', 'done', 'missed', 'cancelled')),
  outcome     text not null default '',
  created_by  uuid default auth.uid(),
  created_at  timestamptz not null default now()
);
create index care_appointments_at on public.care_appointments (at);
create index care_appointments_resident on public.care_appointments (resident_id);

-- A finished appointment goes into the resident's record.
create or replace function private.appointment_note()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status = 'done' and old.status is distinct from 'done' then
    insert into public.resident_notes (resident_id, kind, title, detail, at)
    values (new.resident_id, 'health',
            coalesce(nullif(new.title, ''), initcap(new.kind) || ' appointment')
              || case when new.with_whom <> '' then ' · ' || new.with_whom else '' end,
            concat_ws(' · ', nullif(new.place, ''), nullif(new.outcome, '')),
            now());
  end if;
  return new;
end
$$;
revoke execute on function private.appointment_note() from public, anon, authenticated;

create trigger care_appointments_note
  after update on public.care_appointments
  for each row execute function private.appointment_note();

-- -------------------------------------------------------------- Handover

create table public.handover_notes (
  id          uuid primary key default gen_random_uuid(),
  shift       text not null check (shift in ('morning', 'evening', 'night')),
  body        text not null check (char_length(body) between 1 and 2000),
  urgent      boolean not null default false,
  residents   text[] not null default '{}',     -- register numbers
  author_name text not null default '',
  author      uuid default auth.uid(),
  at          timestamptz not null default now(),
  seen_by     text[] not null default '{}'
);
create index handover_notes_at on public.handover_notes (at desc);

create or replace function public.ack_handover(p_id uuid, p_name text)
returns void
language sql
security invoker
set search_path = ''
as $$
  update public.handover_notes
     set seen_by = array_append(seen_by, p_name)
   where id = p_id and not (p_name = any (seen_by));
$$;

-- ------------------------------------------------------ Leaving the home

alter table public.residents
  add column if not exists left_on timestamptz,
  add column if not exists exit_kind text
    check (exit_kind in ('family', 'transferred', 'recovered', 'passed', 'absconded')),
  add column if not exists exit_notes text not null default '',
  add column if not exists exit_checklist jsonb not null default '[]';

create or replace function public.resident_leave(
  p_resident uuid, p_kind text, p_at timestamptz, p_notes text, p_checklist jsonb)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_at timestamptz := coalesce(p_at, now());
  v_label text := case p_kind
    when 'family' then 'Went home with family'
    when 'transferred' then 'Moved to another home or hospital'
    when 'recovered' then 'Discharged — living on their own'
    when 'passed' then 'Passed away'
    when 'absconded' then 'Left without telling us'
    else 'Left' end;
begin
  if not (select private.has_role('super_admin', 'manager')) then
    raise exception 'Only a manager can record that someone has left.';
  end if;

  update public.residents
     set status = 'left', left_on = v_at, exit_kind = p_kind,
         exit_notes = coalesce(trim(p_notes), ''),
         exit_checklist = coalesce(p_checklist, '[]'::jsonb)
   where id = p_resident;

  update public.hospital_trips
     set returned_at = v_at, outcome = v_label
   where resident_id = p_resident and returned_at is null;

  update public.care_appointments
     set status = 'cancelled'
   where resident_id = p_resident and status = 'planned' and at > v_at;

  insert into public.resident_notes (resident_id, kind, title, detail, at)
  values (p_resident, 'note', 'Left Gandhibhavan · ' || v_label,
          coalesce(trim(p_notes), ''), v_at);
end
$$;

-- Undo a leaving recorded by mistake, or welcome someone back.
create or replace function public.resident_return(p_resident uuid)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if not (select private.has_role('super_admin', 'manager')) then
    raise exception 'Only a manager can do this.';
  end if;
  update public.residents
     set status = 'present', left_on = null, exit_kind = null,
         exit_notes = '', exit_checklist = '[]'::jsonb
   where id = p_resident and status = 'left';
  insert into public.resident_notes (resident_id, kind, title, detail, at)
  values (p_resident, 'note', 'Back at Gandhibhavan', '', now());
end
$$;

-- ---------------------------------------------------------------- Access

alter table public.med_doses enable row level security;
alter table public.med_stock enable row level security;
alter table public.hospital_trips enable row level security;
alter table public.care_appointments enable row level security;
alter table public.handover_notes enable row level security;

create policy med_doses_all on public.med_doses for all to authenticated
  using ((select private.has_role('super_admin', 'manager', 'nurse')))
  with check ((select private.has_role('super_admin', 'manager', 'nurse')));
create policy med_stock_all on public.med_stock for all to authenticated
  using ((select private.has_role('super_admin', 'manager', 'nurse')))
  with check ((select private.has_role('super_admin', 'manager', 'nurse')));
create policy hospital_trips_all on public.hospital_trips for all to authenticated
  using ((select private.has_role('super_admin', 'manager', 'nurse')))
  with check ((select private.has_role('super_admin', 'manager', 'nurse')));
create policy care_appointments_all on public.care_appointments for all to authenticated
  using ((select private.has_role('super_admin', 'manager', 'nurse')))
  with check ((select private.has_role('super_admin', 'manager', 'nurse')));
create policy handover_read on public.handover_notes for select to authenticated
  using ((select private.has_role('super_admin', 'manager', 'nurse')));
create policy handover_add on public.handover_notes for insert to authenticated
  with check ((select private.has_role('super_admin', 'manager', 'nurse')));
create policy handover_edit on public.handover_notes for update to authenticated
  using ((select private.has_role('super_admin', 'manager', 'nurse')))
  with check ((select private.has_role('super_admin', 'manager', 'nurse')));
create policy handover_remove on public.handover_notes for delete to authenticated
  using ((select private.has_role('super_admin', 'manager'))
         or author = (select auth.uid()));

revoke all on public.med_doses, public.med_stock, public.hospital_trips,
  public.care_appointments, public.handover_notes from anon;

revoke execute on function public.send_to_hospital(uuid, text, text, boolean, text, date) from public, anon;
revoke execute on function public.back_from_hospital(uuid, text) from public, anon;
revoke execute on function public.ack_handover(uuid, text) from public, anon;
revoke execute on function public.resident_leave(uuid, text, timestamptz, text, jsonb) from public, anon;
revoke execute on function public.resident_return(uuid) from public, anon;
grant execute on function public.send_to_hospital(uuid, text, text, boolean, text, date) to authenticated;
grant execute on function public.back_from_hospital(uuid, text) to authenticated;
grant execute on function public.ack_handover(uuid, text) to authenticated;
grant execute on function public.resident_leave(uuid, text, timestamptz, text, jsonb) to authenticated;
grant execute on function public.resident_return(uuid) to authenticated;

alter publication supabase_realtime add table
  public.med_doses, public.med_stock, public.hospital_trips,
  public.care_appointments, public.handover_notes;
