-- Clearer journey notes when an appointment is updated: say what happened
-- ("done" / "missed"), and use a readable name for untitled ones.
create or replace function private.appointment_note()
returns trigger
language plpgsql
security definer
set search_path to ''
as $$
declare
  label text := coalesce(nullif(new.title, ''), case new.kind
    when 'doctor' then 'Doctor visit'
    when 'hospital' then 'Hospital OPD'
    when 'lab' then 'Lab test'
    when 'eye' then 'Eye check'
    when 'dental' then 'Dental visit'
    when 'therapy' then 'Therapy'
    when 'counselling' then 'Counselling'
    else 'Appointment' end);
begin
  if new.status in ('done', 'missed') and old.status is distinct from new.status then
    insert into public.resident_notes (resident_id, kind, title, detail, at)
    values (new.resident_id, 'health',
            label || case new.status when 'done' then ' · done' else ' · missed' end,
            concat_ws(' · ', nullif(new.with_whom, ''), nullif(new.place, ''),
                      nullif(new.outcome, '')),
            now());
  end if;
  return new;
end
$$;
