-- Thanal · residents: profiles, admissions, family visits, health records
-- and documents.
--
-- Two levels of access
--   basic   (super_admin, manager, nurse, front_office)
--           residents (who they are, room, status, photo), approved visitors,
--           family visits. Front office runs the gate, so they need these.
--   care    (super_admin, manager, nurse)
--           resident_care (mobility, diet, blood group, allergies, medicines,
--           care plan, legal/custody, belongings), conditions, vitals, care
--           notes / timeline, documents.
--   Admitting, editing and approving visitors: super_admin, manager, nurse.
--   Removing a resident's record: super_admin only.
--
-- Safeguarding, enforced here (not only in the app):
--   * one visitor at a time per resident;
--   * children (and anyone under 18) meet approved visitors only, unless
--     the visit is official.
--
-- Register numbers (GB-E-0001 …) are given by the database at admission.

-- ------------------------------------------------------------------ Types

create type public.care_type as enum (
  'children', 'elders', 'palliative', 'special_needs', 'recovery', 'women'
);
create type public.resident_status as enum ('present', 'hospital', 'leave');
create type public.mobility as enum ('independent', 'assisted', 'wheelchair', 'bedridden');
create type public.condition_severity as enum ('mild', 'moderate', 'severe');
create type public.id_proof as enum (
  'aadhaar', 'voter_id', 'ration_card', 'driving_licence', 'none'
);
create type public.attachment_kind as enum ('photo', 'video', 'document');
create type public.visit_purpose as enum (
  'family', 'medical', 'official', 'volunteer', 'donor'
);
create type public.activity_kind as enum (
  'admission', 'medication', 'donation', 'visit', 'note', 'health'
);

-- ------------------------------------------------------------ Residents

create table public.residents (
  id               uuid primary key default gen_random_uuid(),
  register_no      text not null unique,
  full_name        text not null check (char_length(full_name) between 2 and 120),
  date_of_birth    date not null,
  dob_approximate  boolean not null default false,
  gender           text not null default '',
  care_type        public.care_type not null,
  room             text not null default '',
  admitted_on      timestamptz not null default now(),
  status           public.resident_status not null default 'present',
  photo_path       text,
  native_place     text not null default '',
  language         text not null default 'Malayalam',
  case_worker      text not null default '',
  created_by       uuid default auth.uid() references auth.users (id) on delete set null,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now()
);
create index residents_care_type_idx on public.residents (care_type);
create index residents_created_by_idx on public.residents (created_by);

-- One row per resident: the care side of the record.
create table public.resident_care (
  resident_id  uuid primary key references public.residents (id) on delete cascade,
  mobility     public.mobility not null default 'independent',
  blood_group  text not null default '',
  diet         text not null default '',
  allergies    text[] not null default '{}',
  belongings   text[] not null default '{}',
  -- [{"name","dose","hour","minute","purpose"}]
  medications  jsonb not null default '[]'::jsonb check (jsonb_typeof(medications) = 'array'),
  -- [{"title","progress"}]
  goals        jsonb not null default '[]'::jsonb check (jsonb_typeof(goals) = 'array'),
  -- {"authority","case_number","status","next_hearing","guardian"} or null
  legal        jsonb check (legal is null or jsonb_typeof(legal) = 'object'),
  updated_at   timestamptz not null default now()
);

create table public.resident_conditions (
  id           uuid primary key default gen_random_uuid(),
  resident_id  uuid not null references public.residents (id) on delete cascade,
  name         text not null check (char_length(name) between 1 and 120),
  severity     public.condition_severity not null default 'moderate',
  since        date not null default (now() at time zone 'Asia/Kolkata')::date,
  notes        text not null default '',
  active       boolean not null default true,
  created_by   uuid default auth.uid() references auth.users (id) on delete set null,
  created_at   timestamptz not null default now()
);
create index resident_conditions_resident_idx on public.resident_conditions (resident_id);
create index resident_conditions_created_by_idx on public.resident_conditions (created_by);

create table public.resident_vitals (
  id           uuid primary key default gen_random_uuid(),
  resident_id  uuid not null references public.residents (id) on delete cascade,
  taken_at     timestamptz not null default now(),
  systolic     integer check (systolic between 40 and 300),
  diastolic    integer check (diastolic between 20 and 200),
  sugar        integer check (sugar between 10 and 1000),
  pulse        integer check (pulse between 20 and 250),
  spo2         integer check (spo2 between 40 and 100),
  weight       numeric(5, 1) check (weight between 1 and 300),
  taken_by     text not null default '',
  created_by   uuid default auth.uid() references auth.users (id) on delete set null,
  created_at   timestamptz not null default now(),
  check (systolic is null or diastolic is null or diastolic < systolic)
);
create index resident_vitals_resident_idx on public.resident_vitals (resident_id, taken_at);
create index resident_vitals_created_by_idx on public.resident_vitals (created_by);

-- Care notes and the record's timeline (admission, files added, …).
create table public.resident_notes (
  id           uuid primary key default gen_random_uuid(),
  resident_id  uuid not null references public.residents (id) on delete cascade,
  kind         public.activity_kind not null default 'note',
  title        text not null check (char_length(title) between 1 and 120),
  detail       text not null default '' check (char_length(detail) <= 4000),
  at           timestamptz not null default now(),
  created_by   uuid default auth.uid() references auth.users (id) on delete set null,
  created_at   timestamptz not null default now()
);
create index resident_notes_resident_idx on public.resident_notes (resident_id, at desc);
create index resident_notes_created_by_idx on public.resident_notes (created_by);

create table public.resident_documents (
  id            uuid primary key default gen_random_uuid(),
  resident_id   uuid not null references public.residents (id) on delete cascade,
  category      text not null default '',
  kind          public.attachment_kind not null default 'document',
  storage_path  text not null,
  name          text not null default '',
  size_bytes    bigint not null default 0,
  added_at      timestamptz not null default now(),
  created_by    uuid default auth.uid() references auth.users (id) on delete set null
);
create index resident_documents_resident_idx on public.resident_documents (resident_id);
create index resident_documents_created_by_idx on public.resident_documents (created_by);

create table public.approved_visitors (
  id           uuid primary key default gen_random_uuid(),
  resident_id  uuid not null references public.residents (id) on delete cascade,
  name         text not null check (char_length(name) between 2 and 120),
  relation     text not null default '',
  -- Only the last four digits are ever stored.
  phone_last4  text not null default '' check (phone_last4 ~ '^[0-9]{0,4}$'),
  id_proof     public.id_proof not null default 'none',
  id_last4     text not null default '' check (char_length(id_last4) <= 4),
  is_guardian  boolean not null default false,
  approved_on  timestamptz not null default now(),
  created_by   uuid default auth.uid() references auth.users (id) on delete set null
);
create index approved_visitors_resident_idx on public.approved_visitors (resident_id);
create index approved_visitors_created_by_idx on public.approved_visitors (created_by);

create table public.resident_visits (
  id            uuid primary key default gen_random_uuid(),
  resident_id   uuid not null references public.residents (id) on delete cascade,
  visitor_name  text not null check (char_length(visitor_name) between 1 and 120),
  relation      text not null default '',
  purpose       public.visit_purpose not null default 'family',
  check_in      timestamptz not null default now(),
  check_out     timestamptz,
  notes         text not null default '',
  created_by    uuid default auth.uid() references auth.users (id) on delete set null
);
create index resident_visits_resident_idx on public.resident_visits (resident_id, check_in desc);
create index resident_visits_created_by_idx on public.resident_visits (created_by);
-- One visitor at a time per resident.
create unique index resident_visits_one_active
  on public.resident_visits (resident_id) where check_out is null;

-- ---------------------------------------------------------------- Rules

create or replace function private.touch_updated_at_any()
returns trigger language plpgsql set search_path = ''
as $$ begin new.updated_at := now(); return new; end $$;

create trigger residents_touch before update on public.residents
  for each row execute function private.touch_updated_at_any();
create trigger resident_care_touch before update on public.resident_care
  for each row execute function private.touch_updated_at_any();

-- Register number at admission: GB-<care letter>-<running number>.
create or replace function private.resident_register_no()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if new.register_no is null or new.register_no = '' then
    new.register_no := 'GB-' ||
      case new.care_type
        when 'children' then 'C' when 'elders' then 'E'
        when 'palliative' then 'P' when 'special_needs' then 'S'
        when 'recovery' then 'R' when 'women' then 'W' end
      || '-' || lpad(private.next_number('register')::text, 4, '0');
  end if;
  return new;
end
$$;
revoke execute on function private.resident_register_no() from public, anon, authenticated;

create trigger residents_register_no before insert on public.residents
  for each row execute function private.resident_register_no();

-- Children meet approved visitors only (unless official).
create or replace function private.check_resident_visit()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  r public.residents%rowtype;
begin
  select * into r from public.residents where id = new.resident_id;
  if (r.care_type = 'children'
      or r.date_of_birth > (now() at time zone 'Asia/Kolkata')::date - interval '18 years')
     and new.purpose <> 'official'
     and not exists (
       select 1 from public.approved_visitors v
       where v.resident_id = new.resident_id
         and lower(trim(v.name)) = lower(trim(new.visitor_name)))
  then
    raise exception 'Children can only meet approved visitors. Add % to the approved list first.',
      new.visitor_name using errcode = 'P0001';
  end if;
  return new;
end
$$;
revoke execute on function private.check_resident_visit() from public, anon, authenticated;

create trigger resident_visits_check before insert on public.resident_visits
  for each row execute function private.check_resident_visit();

-- ------------------------------------------------------------- Admission

-- Creates the whole record in one go (all or nothing). Runs with the
-- caller's rights, so the access rules below still apply.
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
    admitted_on, status, native_place, language, case_worker)
  values (
    p->>'full_name', (p->>'date_of_birth')::date,
    coalesce((p->>'dob_approximate')::boolean, false),
    coalesce(p->>'gender', ''), (p->>'care_type')::public.care_type,
    coalesce(p->>'room', ''), coalesce((p->>'admitted_on')::timestamptz, now()),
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

-- ---------------------------------------------------------------------- RLS

alter table public.residents enable row level security;
alter table public.resident_care enable row level security;
alter table public.resident_conditions enable row level security;
alter table public.resident_vitals enable row level security;
alter table public.resident_notes enable row level security;
alter table public.resident_documents enable row level security;
alter table public.approved_visitors enable row level security;
alter table public.resident_visits enable row level security;

-- residents: basic read for the gate; care team writes; super admin deletes.
create policy residents_read on public.residents for select to authenticated
  using ((select private.has_role('super_admin', 'manager', 'nurse', 'front_office')));
create policy residents_add on public.residents for insert to authenticated
  with check ((select private.has_role('super_admin', 'manager', 'nurse')));
create policy residents_edit on public.residents for update to authenticated
  using ((select private.has_role('super_admin', 'manager', 'nurse')))
  with check ((select private.has_role('super_admin', 'manager', 'nurse')));
create policy residents_remove on public.residents for delete to authenticated
  using ((select private.has_role('super_admin')));

-- Care tables: care team only (read and write).
create policy care_all on public.resident_care for all to authenticated
  using ((select private.has_role('super_admin', 'manager', 'nurse')))
  with check ((select private.has_role('super_admin', 'manager', 'nurse')));
create policy conditions_all on public.resident_conditions for all to authenticated
  using ((select private.has_role('super_admin', 'manager', 'nurse')))
  with check ((select private.has_role('super_admin', 'manager', 'nurse')));
create policy vitals_all on public.resident_vitals for all to authenticated
  using ((select private.has_role('super_admin', 'manager', 'nurse')))
  with check ((select private.has_role('super_admin', 'manager', 'nurse')));
create policy notes_all on public.resident_notes for all to authenticated
  using ((select private.has_role('super_admin', 'manager', 'nurse')))
  with check ((select private.has_role('super_admin', 'manager', 'nurse')));
create policy documents_all on public.resident_documents for all to authenticated
  using ((select private.has_role('super_admin', 'manager', 'nurse')))
  with check ((select private.has_role('super_admin', 'manager', 'nurse')));

-- Approved visitors: everyone at the gate can see; care team decides.
create policy approved_read on public.approved_visitors for select to authenticated
  using ((select private.has_role('super_admin', 'manager', 'nurse', 'front_office')));
create policy approved_add on public.approved_visitors for insert to authenticated
  with check ((select private.has_role('super_admin', 'manager', 'nurse')));
create policy approved_remove on public.approved_visitors for delete to authenticated
  using ((select private.has_role('super_admin', 'manager', 'nurse')));

-- Family visits: run at the gate by anyone on duty.
create policy visits_read on public.resident_visits for select to authenticated
  using ((select private.has_role('super_admin', 'manager', 'nurse', 'front_office')));
create policy visits_add on public.resident_visits for insert to authenticated
  with check ((select private.has_role('super_admin', 'manager', 'nurse', 'front_office')));
create policy visits_edit on public.resident_visits for update to authenticated
  using ((select private.has_role('super_admin', 'manager', 'nurse', 'front_office')))
  with check ((select private.has_role('super_admin', 'manager', 'nurse', 'front_office')));

revoke all on public.residents, public.resident_care, public.resident_conditions,
  public.resident_vitals, public.resident_notes, public.resident_documents,
  public.approved_visitors, public.resident_visits from anon;

-- ---------------------------------------------------------------- Files

-- Resident photos: seen by everyone at the gate; added by the care team.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('resident-photos', 'resident-photos', false, 5242880,
        array['image/jpeg', 'image/png', 'image/webp', 'image/heic'])
on conflict (id) do nothing;

-- Documents (CWC orders, police letters, ID proof, medical papers, arrival
-- photos and videos): care team only.
insert into storage.buckets (id, name, public, file_size_limit)
values ('resident-documents', 'resident-documents', false, 52428800)
on conflict (id) do nothing;

create policy resident_photos_read on storage.objects for select to authenticated
  using (bucket_id = 'resident-photos'
         and (select private.has_role('super_admin', 'manager', 'nurse', 'front_office')));
create policy resident_photos_write on storage.objects for insert to authenticated
  with check (bucket_id = 'resident-photos'
              and (select private.has_role('super_admin', 'manager', 'nurse')));
create policy resident_photos_remove on storage.objects for delete to authenticated
  using (bucket_id = 'resident-photos'
         and (select private.has_role('super_admin', 'manager', 'nurse')));

create policy resident_docs_read on storage.objects for select to authenticated
  using (bucket_id = 'resident-documents'
         and (select private.has_role('super_admin', 'manager', 'nurse')));
create policy resident_docs_write on storage.objects for insert to authenticated
  with check (bucket_id = 'resident-documents'
              and (select private.has_role('super_admin', 'manager', 'nurse')));
create policy resident_docs_remove on storage.objects for delete to authenticated
  using (bucket_id = 'resident-documents'
         and (select private.has_role('super_admin', 'manager', 'nurse')));

-- Other phones see admissions, visits and new records as they happen.
alter publication supabase_realtime add table
  public.residents, public.resident_care, public.resident_conditions,
  public.resident_vitals, public.resident_notes, public.resident_documents,
  public.approved_visitors, public.resident_visits;
