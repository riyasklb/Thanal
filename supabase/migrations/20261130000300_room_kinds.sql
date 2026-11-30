-- Rooms & beds, part 2: kinds of space (from Gandhibhavan's own floor notes,
-- 30 Nov 2026: mostly 40-bed dormitories, a 10-bed care room, a doctor's
-- consultation room, a nursing station, an activity hall and a program
-- hall for 500).
--
-- Sleeping spaces (dormitory, room, care room) have beds and count in the
-- bed totals. Other spaces (consultation, nursing station, halls, other)
-- have no beds — halls can have seats — and never count as free beds.

alter table public.rooms
  add column kind text not null default 'room'
    check (kind in ('dormitory', 'room', 'care_room',
                    'consultation', 'nursing_station', 'activity_hall',
                    'program_hall', 'other')),
  add column seats int check (seats between 1 and 5000);

-- Dormitories can be big; spaces without beds have 0.
alter table public.rooms drop constraint rooms_beds_check;
alter table public.rooms add constraint rooms_beds_check check (
  case when kind in ('dormitory', 'room', 'care_room')
       then beds between 1 and 200
       else beds = 0 end);
alter table public.residents drop constraint residents_bed_no_check;
alter table public.residents add constraint residents_bed_no_check
  check (bed_no between 1 and 200);

-- Nobody sleeps in a hall or the nursing station.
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
  if new.status = 'left' then
    new.room_id := null;
    new.bed_no := null;
    return new;
  end if;

  if new.room_id is null then
    new.bed_no := null;
    return new;
  end if;

  if tg_op = 'UPDATE'
     and new.room_id is not distinct from old.room_id
     and new.bed_no is not distinct from old.bed_no
     and old.status <> 'left' then
    return new;
  end if;

  select * into r from public.rooms where id = new.room_id for update;
  if not found then
    raise exception 'That room no longer exists. Please choose another.';
  end if;
  v_name := private.room_label(r.block, r.name, 1, null);

  if r.beds = 0 then
    raise exception '% has no beds. Please choose a dormitory or room.', v_name;
  end if;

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

-- The rooms made from old names were all ordinary rooms; the palliative
-- one was really a bed in a ward.
update public.rooms set kind = 'care_room', name = 'Ward 1', beds = 6
 where block = 'Palliative' and name = 'Bed 4';
update public.residents set bed_no = 4
 where room_id = (select id from public.rooms where block = 'Palliative' and name = 'Ward 1')
   and bed_no = 1;
