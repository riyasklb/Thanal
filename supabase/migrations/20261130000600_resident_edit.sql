-- Editing a resident's details: sensible rules, and a journey note that
-- says what changed and who changed it (stamped by the database, so it
-- can't be skipped or faked).

alter type public.activity_kind add value if not exists 'edit';

-- ------------------------------------------------------------ Rules

create or replace function private.resident_edit_guard()
returns trigger
language plpgsql
security definer
set search_path to ''
as $$
begin
  if new.register_no is distinct from old.register_no then
    raise exception 'The register number can’t be changed.';
  end if;
  new.created_by := old.created_by;
  new.created_at := old.created_at;

  new.full_name := btrim(new.full_name);
  if new.full_name = '' then
    raise exception 'Enter the name — or “Unidentified man/woman” if it isn’t known.';
  end if;
  if new.date_of_birth > current_date then
    raise exception 'The date of birth can’t be in the future.';
  end if;
  if new.admitted_on is distinct from old.admitted_on then
    if not (select private.has_role('super_admin', 'manager')) then
      raise exception 'Only a manager can change the admission date.';
    end if;
    if new.admitted_on > now() then
      raise exception 'The admission date can’t be in the future.';
    end if;
  end if;
  return new;
end
$$;

drop trigger if exists residents_edit_guard on public.residents;
create trigger residents_edit_guard
  before update on public.residents
  for each row execute function private.resident_edit_guard();

-- ------------------------------------------------- What changed, by whom

create or replace function private.care_type_label(t public.care_type)
returns text
language sql
immutable
set search_path to ''
as $$
  select case t::text
    when 'children' then 'Child'
    when 'elders' then 'Elder'
    when 'palliative' then 'Palliative care'
    when 'special_needs' then 'Special needs'
    when 'recovery' then 'De-addiction'
    when 'women' then 'Women’s care'
    else t::text
  end
$$;

create or replace function private.resident_details_note()
returns trigger
language plpgsql
security definer
set search_path to ''
as $$
declare
  changes text[] := '{}';
  fmt constant text := 'DD Mon YYYY';
begin
  if new.full_name is distinct from old.full_name then
    changes := changes || format('Name: %s → %s', old.full_name, new.full_name);
  end if;
  if new.date_of_birth is distinct from old.date_of_birth
     or new.dob_approximate is distinct from old.dob_approximate then
    changes := changes || format('Date of birth: %s%s → %s%s',
      to_char(old.date_of_birth, fmt), case when old.dob_approximate then ' (guess)' else '' end,
      to_char(new.date_of_birth, fmt), case when new.dob_approximate then ' (guess)' else '' end);
  end if;
  if new.gender is distinct from old.gender then
    changes := changes || format('Gender: %s → %s', old.gender, new.gender);
  end if;
  if new.care_type is distinct from old.care_type then
    changes := changes || format('Care: %s → %s',
      private.care_type_label(old.care_type), private.care_type_label(new.care_type));
  end if;
  if new.native_place is distinct from old.native_place then
    changes := changes || format('Native place: %s → %s',
      coalesce(nullif(old.native_place, ''), 'not known'),
      coalesce(nullif(new.native_place, ''), 'not known'));
  end if;
  if new.language is distinct from old.language then
    changes := changes || format('Language: %s → %s', old.language, new.language);
  end if;
  if new.case_worker is distinct from old.case_worker then
    changes := changes || format('Case worker: %s → %s',
      coalesce(nullif(old.case_worker, ''), 'none'),
      coalesce(nullif(new.case_worker, ''), 'none'));
  end if;
  if new.admitted_on is distinct from old.admitted_on then
    changes := changes || format('Admitted on: %s → %s',
      to_char(old.admitted_on at time zone 'Asia/Kolkata', fmt),
      to_char(new.admitted_on at time zone 'Asia/Kolkata', fmt));
  end if;

  if cardinality(changes) > 0 then
    insert into public.resident_notes (resident_id, kind, title, detail)
    values (new.id, 'edit', 'Details changed', array_to_string(changes, E'\n'));
  end if;
  return new;
end
$$;

drop trigger if exists residents_details_note on public.residents;
create trigger residents_details_note
  after update of full_name, date_of_birth, dob_approximate, gender, care_type,
                  native_place, language, case_worker, admitted_on
  on public.residents
  for each row execute function private.resident_details_note();

-- Court / CWC case details live with the care record.
create or replace function private.legal_note()
returns trigger
language plpgsql
security definer
set search_path to ''
as $$
begin
  if new.legal is distinct from old.legal then
    insert into public.resident_notes (resident_id, kind, title, detail)
    values (new.resident_id, 'edit', 'Case details changed',
            case
              when new.legal is null or new.legal = 'null'::jsonb then 'Case details removed'
              else concat_ws(' · ',
                     nullif(new.legal->>'authority', ''),
                     nullif('Case ' || coalesce(new.legal->>'case_number', ''), 'Case '),
                     nullif(new.legal->>'status', ''),
                     'next hearing ' || to_char((new.legal->>'next_hearing')::date, 'DD Mon YYYY'))
            end);
  end if;
  return new;
end
$$;

drop trigger if exists resident_care_legal_note on public.resident_care;
create trigger resident_care_legal_note
  after update of legal on public.resident_care
  for each row execute function private.legal_note();

revoke all on function private.resident_edit_guard() from public, anon, authenticated;
revoke all on function private.resident_details_note() from public, anon, authenticated;
revoke all on function private.legal_note() from public, anon, authenticated;
