-- Rooms & beds: what space the house has, who sleeps where, what is free.
--
-- A room has a number of beds. A resident holds a bed (room_id + bed_no)
-- while they live here — also while they are in hospital or on leave, so
-- their bed is kept for them. Leaving the home frees the bed; the last
-- room stays in residents.room as a record.
--
-- The rules live here, not in the app, so no tablet can break them:
--   • a room can't take more people than it has beds
--   • two people can't share a bed number
--   • a room for men doesn't take women, and the other way round
--   • a closed room takes no new people (those already there stay)
--   • beds can't be reduced below the people living there
--   • a room with people in it can't be deleted
-- Messages are written for staff (they reach the app as they are).
--
-- residents.room (text) is kept and filled in automatically
-- ("Block A · Room 9 · Bed 2"), so every screen that shows it keeps working.

-- ------------------------------------------------------------------ Rooms

create table public.rooms (
  id            uuid primary key default gen_random_uuid(),
  block         text not null default '' check (char_length(block) <= 40),
  name          text not null check (char_length(trim(name)) between 1 and 40),
  floor         smallint check (floor between -1 and 20),        -- 0 = ground
  beds          smallint not null check (beds between 1 and 60),
  for_gender    text not null default 'any'
                check (for_gender in ('men', 'women', 'any')),
  care_types    public.care_type[] not null default '{}',        -- empty = any
  features      text[] not null default '{}',
  closed        boolean not null default false,
  closed_reason text not null default '' check (char_length(closed_reason) <= 120),
  notes         text not null default '' check (char_length(notes) <= 500),
  created_by    uuid default auth.uid() references auth.users (id) on delete set null,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);
comment on table public.rooms is
  'Rooms, wards and dorms with their number of beds. Who sleeps where is residents.room_id / bed_no.';
create unique index rooms_block_name on public.rooms (lower(trim(block)), lower(trim(name)));

alter table public.residents
  add column room_id uuid references public.rooms (id) on delete restrict,
  add column bed_no  smallint check (bed_no between 1 and 60);
create index residents_room on public.residents (room_id) where room_id is not null;
create unique index residents_room_bed on public.residents (room_id, bed_no)
  where room_id is not null and bed_no is not null and status <> 'left';

-- "Block A · Room 9 · Bed 2" (no bed number for single rooms).
create or replace function private.room_label(p_block text, p_name text, p_beds int, p_bed int)
returns text
language sql
immutable
set search_path = ''
as $$
  select concat_ws(' · ', nullif(trim(p_block), ''), trim(p_name))
         || case when p_beds > 1 and p_bed is not null then ' · Bed ' || p_bed else '' end;
$$;

-- ------------------------------------------------- Who sleeps where: rules

create or replace function private.resident_room_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  r      public.rooms;
  v_used int;
  v_bed  int;
  v_name text;
begin
  -- Leaving frees the bed. residents.room keeps the last room as a record.
  if new.status = 'left' then
    new.room_id := null;
    new.bed_no := null;
    return new;
  end if;

  if new.room_id is null then
    new.bed_no := null;
    return new;
  end if;

  -- Nothing about the bed changed (e.g. back from hospital): no checks.
  if tg_op = 'UPDATE'
     and new.room_id is not distinct from old.room_id
     and new.bed_no is not distinct from old.bed_no
     and old.status <> 'left' then
    return new;
  end if;

  -- Lock the room so two admissions can't take the last bed at once.
  select * into r from public.rooms where id = new.room_id for update;
  if not found then
    raise exception 'That room no longer exists. Please choose another.';
  end if;
  v_name := private.room_label(r.block, r.name, 1, null);

  if r.closed and (tg_op = 'INSERT' or old.room_id is distinct from new.room_id
                   or old.status = 'left') then
    raise exception '% is closed%. Please choose another room.',
      v_name, case when r.closed_reason <> '' then ' (' || r.closed_reason || ')' else '' end;
  end if;

  if (r.for_gender = 'men' and new.gender = 'Female')
     or (r.for_gender = 'women' and new.gender = 'Male') then
    raise exception '% is for % only.', v_name,
      case r.for_gender when 'men' then 'men' else 'women' end;
  end if;

  select count(*) into v_used
    from public.residents x
   where x.room_id = new.room_id and x.status <> 'left' and x.id <> new.id;
  if v_used >= r.beds then
    raise exception '% is full — all % beds are taken.', v_name, r.beds;
  end if;

  if new.bed_no is not null then
    if new.bed_no > r.beds then
      raise exception '% has only % beds, so there is no bed %.', v_name, r.beds, new.bed_no;
    end if;
    if exists (select 1 from public.residents x
                where x.room_id = new.room_id and x.bed_no = new.bed_no
                  and x.status <> 'left' and x.id <> new.id) then
      raise exception 'Bed % in % is already taken. Please choose another bed.',
        new.bed_no, v_name;
    end if;
  else
    select min(b) into v_bed
      from generate_series(1, r.beds) b
     where not exists (select 1 from public.residents x
                        where x.room_id = new.room_id and x.bed_no = b
                          and x.status <> 'left' and x.id <> new.id);
    new.bed_no := v_bed;
  end if;

  new.room := private.room_label(r.block, r.name, r.beds, new.bed_no);
  return new;
end;
$$;

create trigger residents_room_guard
  before insert or update of room_id, bed_no, status, gender on public.residents
  for each row execute function private.resident_room_guard();

-- ------------------------------------------------------------ Room rules

create or replace function private.room_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_used int;
  v_top  int;
  v_name text := private.room_label(new.block, new.name, 1, null);
begin
  new.updated_at := now();
  select count(*), max(bed_no) into v_used, v_top
    from public.residents
   where room_id = new.id and status <> 'left';

  if new.beds < v_used then
    raise exception '% people live in %. Move % of them before making it a % bed room.',
      v_used, v_name, v_used - new.beds, new.beds;
  end if;
  if v_top is not null and new.beds < v_top then
    raise exception 'Bed % in % is in use. Move that person to a lower bed number first.',
      v_top, v_name;
  end if;
  if v_used > 0 and new.for_gender <> old.for_gender and new.for_gender <> 'any'
     and exists (select 1 from public.residents
                  where room_id = new.id and status <> 'left'
                    and gender = case new.for_gender when 'men' then 'Female' else 'Male' end) then
    raise exception 'Someone living in % doesn''t fit "%". Move them first.',
      v_name, case new.for_gender when 'men' then 'men only' else 'women only' end;
  end if;
  return new;
end;
$$;

create trigger rooms_guard
  before update on public.rooms
  for each row execute function private.room_guard();

-- Renaming a room (or changing its beds) updates everyone's label.
create or replace function private.room_relabel()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.residents x
     set room = private.room_label(new.block, new.name, new.beds, x.bed_no)
   where x.room_id = new.id;
  return null;
end;
$$;

create trigger rooms_relabel
  after update of block, name, beds on public.rooms
  for each row execute function private.room_relabel();

-- A room with people in it can't be deleted (the foreign key also stops
-- it); this says so in plain words.
create or replace function private.room_delete_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare v_used int;
begin
  select count(*) into v_used from public.residents
   where room_id = old.id and status <> 'left';
  if v_used > 0 then
    raise exception '% people live in %. Move them first, or close the room instead.',
      v_used, private.room_label(old.block, old.name, 1, null);
  end if;
  return old;
end;
$$;

create trigger rooms_delete_guard
  before delete on public.rooms
  for each row execute function private.room_delete_guard();

-- ------------------------------------------------------------- Moving

-- Give someone a bed, or move them, and note it in their Journey.
-- p_bed null = the first free bed in that room.
create or replace function public.move_resident(
  p_resident uuid, p_room uuid, p_bed smallint default null, p_reason text default '')
returns text
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_from    text;
  v_from_id uuid;
  v_to      text;
begin
  select room, room_id into v_from, v_from_id
    from public.residents where id = p_resident;
  if not found then
    raise exception 'This resident could not be found.';
  end if;

  update public.residents
     set room_id = p_room, bed_no = p_bed
   where id = p_resident
  returning room into v_to;
  if not found then
    raise exception 'Your role can''t move residents.' using errcode = '42501';
  end if;

  insert into public.resident_notes (resident_id, kind, title, detail, at)
  values (p_resident, 'note',
          case when v_from_id is null then 'Given a bed · ' || v_to
               else 'Moved to ' || v_to end,
          concat_ws(' · ',
            case when coalesce(v_from, '') <> '' and v_from <> v_to then 'From ' || v_from end,
            nullif(trim(coalesce(p_reason, '')), '')),
          now());
  return v_to;
end;
$$;
revoke execute on function public.move_resident(uuid, uuid, smallint, text) from public, anon;
grant execute on function public.move_resident(uuid, uuid, smallint, text) to authenticated;

-- ------------------------------------------------------------- Admission

-- Same as before, plus room_id / bed_no (the room label is filled in by
-- the trigger). Without a room the resident waits on "Needs a bed".
create or replace function public.admit_resident(p jsonb)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  rid uuid;
  reg text;
  x jsonb;
begin
  insert into public.residents (
    full_name, date_of_birth, dob_approximate, gender, care_type, room,
    room_id, bed_no,
    admitted_on, status, native_place, language, case_worker)
  values (
    p->>'full_name', (p->>'date_of_birth')::date,
    coalesce((p->>'dob_approximate')::boolean, false),
    coalesce(p->>'gender', ''), (p->>'care_type')::public.care_type,
    coalesce(p->>'room', ''),
    nullif(p->>'room_id', '')::uuid, nullif(p->>'bed_no', '')::smallint,
    coalesce((p->>'admitted_on')::timestamptz, now()),
    coalesce((p->>'status')::public.resident_status, 'present'),
    coalesce(p->>'native_place', ''), coalesce(p->>'language', 'Malayalam'),
    coalesce(p->>'case_worker', ''))
  returning id, register_no into rid, reg;

  insert into public.resident_care (
    resident_id, mobility, blood_group, diet, allergies, belongings,
    medications, goals, legal)
  values (
    rid,
    coalesce((p->>'mobility')::public.mobility, 'independent'),
    coalesce(p->>'blood_group', ''), coalesce(p->>'diet', ''),
    coalesce(array(select jsonb_array_elements_text(p->'allergies')), '{}'),
    coalesce(array(select jsonb_array_elements_text(p->'belongings')), '{}'),
    coalesce(p->'medications', '[]'::jsonb), coalesce(p->'goals', '[]'::jsonb),
    nullif(p->'legal', 'null'::jsonb));

  for x in select * from jsonb_array_elements(coalesce(p->'conditions', '[]'::jsonb)) loop
    insert into public.resident_conditions (resident_id, name, severity, notes)
    values (rid, x->>'name',
            coalesce((x->>'severity')::public.condition_severity, 'moderate'),
            coalesce(x->>'notes', ''));
  end loop;

  for x in select * from jsonb_array_elements(coalesce(p->'approved_visitors', '[]'::jsonb)) loop
    insert into public.approved_visitors (resident_id, name, relation, phone_last4, is_guardian)
    values (rid, x->>'name', coalesce(x->>'relation', ''),
            coalesce(x->>'phone_last4', ''), coalesce((x->>'is_guardian')::boolean, false));
  end loop;

  for x in select * from jsonb_array_elements(coalesce(p->'timeline', '[]'::jsonb)) loop
    insert into public.resident_notes (resident_id, kind, title, detail, at)
    values (rid, coalesce((x->>'kind')::public.activity_kind, 'note'), x->>'title',
            coalesce(x->>'detail', ''), coalesce((x->>'at')::timestamptz, now()));
  end loop;

  return jsonb_build_object('id', rid, 'register_no', reg);
end
$$;
revoke execute on function public.admit_resident(jsonb) from public, anon;
grant execute on function public.admit_resident(jsonb) to authenticated;

-- ---------------------------------------------------------------- Access

alter table public.rooms enable row level security;

-- Everyone who sees residents sees rooms (front office answers "do you
-- have space?"). Managers and the Super Admin set rooms up.
create policy rooms_read on public.rooms for select to authenticated
  using ((select private.has_role('super_admin', 'manager', 'nurse', 'front_office')));
create policy rooms_add on public.rooms for insert to authenticated
  with check ((select private.has_role('super_admin', 'manager')));
create policy rooms_edit on public.rooms for update to authenticated
  using ((select private.has_role('super_admin', 'manager')))
  with check ((select private.has_role('super_admin', 'manager')));
create policy rooms_remove on public.rooms for delete to authenticated
  using ((select private.has_role('super_admin', 'manager')));

revoke all on public.rooms from anon;
alter publication supabase_realtime add table public.rooms;

-- ------------------------------------------------ Existing rooms (30 Nov)

-- Turn the room names residents already have into real rooms, and give
-- each person a bed in theirs. Beds = at least 2 — check the real number
-- in Rooms & beds.
insert into public.rooms (block, name, beds, for_gender, care_types, notes)
select case when position(' · ' in room) > 0 then split_part(room, ' · ', 1) else '' end,
       case when position(' · ' in room) > 0 then split_part(room, ' · ', 2) else trim(room) end,
       greatest(count(*), 2),
       case when bool_and(gender = 'Female') then 'women'
            when bool_and(gender = 'Male') then 'men' else 'any' end,
       array_agg(distinct care_type),
       'Made from the room names residents already had. Check the number of beds.'
  from public.residents
 where status <> 'left' and trim(room) <> ''
 group by 1, 2
on conflict do nothing;

do $$
declare x record;
begin
  for x in
    select r.id, m.id as room_id
      from public.residents r
      join public.rooms m
        on lower(trim(m.block)) = lower(case when position(' · ' in r.room) > 0
                                             then split_part(r.room, ' · ', 1) else '' end)
       and lower(trim(m.name)) = lower(case when position(' · ' in r.room) > 0
                                            then split_part(r.room, ' · ', 2) else trim(r.room) end)
     where r.status <> 'left' and r.room_id is null
     order by r.admitted_on
  loop
    update public.residents set room_id = x.room_id where id = x.id;
  end loop;
end
$$;
