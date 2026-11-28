-- Thanal · visitors at the gate, donations and donor profiles.
--
-- Who can do what
--   guest_visits  read + write: super_admin, manager, front_office, nurse
--                 (the gate is staffed by whoever is on duty);
--                 delete: super_admin only (bookings are cancelled, not deleted)
--   donors        read + write: super_admin, manager, front_office
--                 (no donor details for nurses); delete: super_admin only
--
-- Numbers are given by the database, so two phones can never hand out the
-- same visitor pass or receipt:
--   pass_no     1, 2, 3 … per day (India time), when a guest is checked in
--   receipt_no  GBIT/26-27/0001 … per financial year (April–March), when
--               money is received

-- ------------------------------------------------------------------ Types

create type public.guest_purpose as enum (
  'donate_items', 'sponsor_meal', 'celebrate', 'donate_money', 'volunteer',
  'group_visit', 'enquiry', 'official'
);
create type public.guest_status as enum ('expected', 'in_house', 'done', 'cancelled');
create type public.meal_slot as enum ('breakfast', 'lunch', 'dinner');
create type public.pay_mode as enum ('cash', 'upi', 'cheque', 'bank');
create type public.donor_kind as enum ('person', 'family', 'organisation');

-- ------------------------------------------------------------------ Donors

create table public.donors (
  id             bigint generated always as identity primary key,
  name           text not null default '',
  kind           public.donor_kind not null default 'person',
  since          date not null default (now() at time zone 'Asia/Kolkata')::date,
  phone          text not null default ''
                 check (phone = '' or phone ~ '^[0-9]{10}$'),
  organisation   text not null default '',
  place          text not null default '',
  email          text not null default '',
  tags           text[] not null default '{}',
  -- [{"label": "Husband's memorial", "month": 3, "day": 14}, …]
  remember       jsonb not null default '[]'::jsonb
                 check (jsonb_typeof(remember) = 'array'),
  notes          text not null default '',
  ok_to_contact  boolean not null default true,
  anonymous      boolean not null default false,
  created_by     uuid default auth.uid() references auth.users (id) on delete set null,
  created_at     timestamptz not null default now(),
  check (char_length(name) >= 2 or char_length(organisation) >= 2)
);

-- One profile per phone number (profiles without a phone are allowed).
create unique index donors_phone_key on public.donors (phone) where phone <> '';
create index donors_created_by_idx on public.donors (created_by);

comment on table public.donors is
  'Donor / well-wisher profiles, saved only with their permission.';

-- ------------------------------------------------------------ Guest visits

create table public.guest_visits (
  id             bigint generated always as identity primary key,
  pass_no        integer not null default 0 check (pass_no >= 0),
  name           text not null default '',
  phone          text not null default ''
                 check (phone = '' or phone ~ '^[0-9]{10}$'),
  organisation   text not null default '',
  group_size     integer not null default 1 check (group_size between 1 and 2000),
  purpose        public.guest_purpose not null,
  status         public.guest_status not null,
  expected_at    timestamptz,
  check_in       timestamptz,
  check_out      timestamptz,
  occasion       text not null default '',
  meal           public.meal_slot,
  servings       integer not null default 0 check (servings >= 0),
  items          text[] not null default '{}',
  amount         integer not null default 0 check (amount >= 0),  -- rupees
  pay_mode       public.pay_mode,
  receipt_no     text not null default '',
  activity       text not null default '',
  escort         text not null default '',
  photo_consent  boolean not null default false,
  notes          text not null default '',
  thanked        boolean not null default false,
  donor_id       bigint references public.donors (id) on delete set null,
  in_person      boolean not null default true,
  reference      text not null default '',  -- UTR, cheque no., "Shop delivery"
  created_by     uuid default auth.uid() references auth.users (id) on delete set null,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  check (status <> 'expected' or expected_at is not null)
);

create unique index guest_visits_receipt_key
  on public.guest_visits (receipt_no) where receipt_no <> '';
create index guest_visits_donor_idx on public.guest_visits (donor_id);
create index guest_visits_created_by_idx on public.guest_visits (created_by);
create index guest_visits_status_idx on public.guest_visits (status)
  where status in ('expected', 'in_house');
create index guest_visits_check_in_idx on public.guest_visits (check_in desc);

comment on table public.guest_visits is
  'Guests at the gate (booked or walk-in) and gifts that arrived without a visit (in_person = false).';

-- --------------------------------------------------------------- Numbering

create table private.counters (
  name  text primary key,
  last  integer not null default 0
);
revoke all on private.counters from public, anon, authenticated;

-- Next number in a series, safely (one at a time).
create or replace function private.next_number(series text)
returns integer
language sql
security definer
set search_path = ''
as $$
  insert into private.counters as c (name, last) values (series, 1)
  on conflict (name) do update set last = c.last + 1
  returning last;
$$;
revoke execute on function private.next_number(text) from public, anon, authenticated;

-- Financial year label: Nov 2026 → "26-27", Feb 2027 → "26-27".
create or replace function private.fy_label(d date)
returns text
language sql
stable
set search_path = ''
as $$
  select case when extract(month from d) >= 4
    then to_char(d, 'YY') || '-' || to_char(d + interval '1 year', 'YY')
    else to_char(d - interval '1 year', 'YY') || '-' || to_char(d, 'YY')
  end;
$$;

create or replace function private.guest_numbers()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  today date := (now() at time zone 'Asia/Kolkata')::date;
  fy text;
begin
  new.updated_at := now();

  -- Visitor pass: when a guest is let in.
  if new.status = 'in_house' and new.pass_no = 0 then
    new.pass_no := private.next_number('pass:' || today::text);
    new.check_in := coalesce(new.check_in, now());
  end if;

  -- Receipt: when money has been received.
  if new.status = 'done' and new.amount > 0 and new.receipt_no = '' then
    fy := private.fy_label(today);
    new.receipt_no := 'GBIT/' || fy || '/' ||
      lpad(private.next_number('receipt:' || fy)::text, 4, '0');
  end if;

  if new.status = 'done' then
    new.check_out := coalesce(new.check_out, now());
  end if;
  return new;
end
$$;
revoke execute on function private.guest_numbers() from public, anon, authenticated;

create trigger guest_visits_numbers
  before insert or update on public.guest_visits
  for each row execute function private.guest_numbers();

-- ---------------------------------------------------------------------- RLS

alter table public.donors enable row level security;
alter table public.guest_visits enable row level security;

create policy guests_read on public.guest_visits for select to authenticated
  using ((select private.has_role('super_admin', 'manager', 'front_office', 'nurse')));
create policy guests_add on public.guest_visits for insert to authenticated
  with check ((select private.has_role('super_admin', 'manager', 'front_office', 'nurse')));
create policy guests_edit on public.guest_visits for update to authenticated
  using ((select private.has_role('super_admin', 'manager', 'front_office', 'nurse')))
  with check ((select private.has_role('super_admin', 'manager', 'front_office', 'nurse')));
create policy guests_remove on public.guest_visits for delete to authenticated
  using ((select private.has_role('super_admin')));

create policy donors_read on public.donors for select to authenticated
  using ((select private.has_role('super_admin', 'manager', 'front_office')));
create policy donors_add on public.donors for insert to authenticated
  with check ((select private.has_role('super_admin', 'manager', 'front_office')));
create policy donors_edit on public.donors for update to authenticated
  using ((select private.has_role('super_admin', 'manager', 'front_office')))
  with check ((select private.has_role('super_admin', 'manager', 'front_office')));
create policy donors_remove on public.donors for delete to authenticated
  using ((select private.has_role('super_admin')));

revoke all on public.donors, public.guest_visits from anon;

-- Other phones at the gate see check-ins as they happen.
alter publication supabase_realtime add table public.guest_visits, public.donors;
