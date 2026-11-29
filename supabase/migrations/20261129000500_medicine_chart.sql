-- Medicine chart: one row per medicine a resident takes, with its times.
-- Replaces resident_care.medications (a loose JSON list) so nurses can add,
-- change and stop medicines with a proper history.

create table public.resident_medicines (
  id              uuid primary key default gen_random_uuid(),
  resident_id     uuid not null references public.residents (id) on delete cascade,
  name            text not null check (length(trim(name)) between 1 and 80),
  dose            text not null default '' check (length(dose) <= 40),
  form            text not null default 'tablet'
                  check (form in ('tablet', 'capsule', 'syrup', 'injection',
                                  'drops', 'inhaler', 'ointment', 'other')),
  times           time[] not null default '{}',
  as_needed       boolean not null default false,
  instructions    text not null default '' check (length(instructions) <= 120),
  purpose         text not null default '' check (length(purpose) <= 80),
  prescribed_by   text not null default '' check (length(prescribed_by) <= 80),
  start_on        date not null default current_date,
  end_on          date,
  stopped_on      date,
  stop_reason     text not null default '' check (length(stop_reason) <= 120),
  prescription_doc uuid references public.resident_documents (id) on delete set null,
  created_by      uuid default auth.uid(),
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  -- A regular medicine needs at least one time; a when-needed one has none.
  constraint resident_medicines_times check (as_needed or cardinality(times) >= 1),
  constraint resident_medicines_dates check (end_on is null or end_on >= start_on)
);

create index resident_medicines_resident on public.resident_medicines (resident_id);
create index resident_medicines_doc on public.resident_medicines (prescription_doc);

alter table public.resident_medicines enable row level security;

create policy medicines_all on public.resident_medicines
  for all to authenticated
  using ((select private.has_role('super_admin', 'manager', 'nurse')))
  with check ((select private.has_role('super_admin', 'manager', 'nurse')));

-- Move the existing loose list across: one row per medicine, its times
-- gathered together.
-- They were already being given, so they date from admission.
insert into public.resident_medicines
  (resident_id, name, dose, times, purpose, start_on, created_at)
select c.resident_id,
       trim(m->>'name'),
       coalesce(m->>'dose', ''),
       array_agg(make_time(coalesce((m->>'hour')::int, 8),
                           coalesce((m->>'minute')::int, 0), 0)
                 order by (m->>'hour')::int, (m->>'minute')::int),
       coalesce(m->>'purpose', ''),
       r.admitted_on::date,
       r.admitted_on
  from public.resident_care c
  join public.residents r on r.id = c.resident_id,
       jsonb_array_elements(coalesce(c.medications, '[]'::jsonb)) m
 where trim(coalesce(m->>'name', '')) <> ''
 group by c.resident_id, r.admitted_on, trim(m->>'name'),
          coalesce(m->>'dose', ''), coalesce(m->>'purpose', '');

update public.resident_care set medications = '[]'::jsonb where medications <> '[]'::jsonb;
comment on column public.resident_care.medications is
  'No longer used — see public.resident_medicines.';

-- Every start, change and stop goes on the resident's Journey.
create or replace function private.medicine_note()
returns trigger
language plpgsql
security definer
set search_path to ''
as $$
declare
  what text := new.name || case when new.dose <> '' then ' ' || new.dose else '' end;
  sched text := case
    when new.as_needed then 'when needed'
    else (select string_agg(to_char(t, 'FMHH12:MI AM'), ', ' order by t)
            from unnest(new.times) t)
  end;
begin
  if tg_op = 'INSERT' then
    insert into public.resident_notes (resident_id, kind, title, detail)
    values (new.resident_id, 'medication', 'Started ' || what,
            concat_ws(' · ', sched, nullif(new.instructions, ''),
                      nullif(new.purpose, ''),
                      case when new.prescribed_by <> '' then 'by ' || new.prescribed_by end,
                      case when new.end_on is not null
                           then 'until ' || to_char(new.end_on, 'FMDD Mon') end));
  elsif new.stopped_on is not null and old.stopped_on is null then
    insert into public.resident_notes (resident_id, kind, title, detail)
    values (new.resident_id, 'medication', 'Stopped ' || what,
            coalesce(nullif(new.stop_reason, ''), 'No reason given'));
  elsif old.stopped_on is not null and new.stopped_on is null then
    insert into public.resident_notes (resident_id, kind, title, detail)
    values (new.resident_id, 'medication', 'Restarted ' || what, sched);
  elsif (old.dose, old.times, old.as_needed, old.end_on, old.instructions)
        is distinct from
        (new.dose, new.times, new.as_needed, new.end_on, new.instructions) then
    insert into public.resident_notes (resident_id, kind, title, detail)
    values (new.resident_id, 'medication', 'Changed ' || what,
            concat_ws(' · ', sched, nullif(new.instructions, ''),
                      case when new.end_on is not null
                           then 'until ' || to_char(new.end_on, 'FMDD Mon') end));
  end if;
  new.updated_at := now();
  return new;
end
$$;

create trigger resident_medicines_note
  before insert or update on public.resident_medicines
  for each row execute function private.medicine_note();

-- Allergy changes matter for safety — note them too.
create or replace function private.allergy_note()
returns trigger
language plpgsql
security definer
set search_path to ''
as $$
begin
  if new.allergies is distinct from old.allergies then
    insert into public.resident_notes (resident_id, kind, title, detail)
    values (new.resident_id, 'health', 'Allergies updated',
            coalesce(nullif(array_to_string(new.allergies, ', '), ''),
                     'No known allergies'));
  end if;
  return new;
end
$$;

create trigger resident_care_allergy_note
  after update of allergies on public.resident_care
  for each row execute function private.allergy_note();

alter publication supabase_realtime add table public.resident_medicines;
