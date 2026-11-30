-- Events: celebrations, festivals, medical camps, group visits, meetings
-- and outings — with a readiness checklist. Everyone signed in sees them;
-- care and front-office staff plan them; every change says who made it.

create type public.event_kind as enum
  ('celebration', 'festival', 'medical_camp', 'visit', 'meeting', 'outing', 'other');

create table public.house_events (
  id              uuid primary key default gen_random_uuid(),
  title           text not null check (length(btrim(title)) between 2 and 120),
  kind            public.event_kind not null default 'celebration',
  starts_at       timestamptz not null,
  ends_at         timestamptz,
  all_day         boolean not null default false,
  place           text not null default '',
  -- Empty means everyone in the house.
  for_care_types  text[] not null default '{}',
  in_charge       uuid,
  guests          text not null default '',
  expected_guests integer not null default 0 check (expected_guests between 0 and 100000),
  sponsor         text not null default '',
  notes           text not null default '',
  status          text not null default 'planned'
                    check (status in ('planned', 'cancelled', 'done')),
  status_note     text not null default '',
  created_by      uuid default auth.uid(),
  created_at      timestamptz not null default now(),
  updated_by      uuid,
  updated_at      timestamptz,
  check (ends_at is null or ends_at >= starts_at)
);

create index house_events_starts_at on public.house_events (starts_at);

create table public.event_tasks (
  id          uuid primary key default gen_random_uuid(),
  event_id    uuid not null references public.house_events (id) on delete cascade,
  title       text not null check (length(btrim(title)) between 1 and 160),
  assignee    uuid,
  position    integer not null default 0,
  done_at     timestamptz,
  done_by     uuid,
  created_by  uuid default auth.uid(),
  created_at  timestamptz not null default now()
);

create index event_tasks_event on public.event_tasks (event_id, position);

-- ------------------------------------------------------------ Stamps

create or replace function private.stamp_house_event()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    new.created_by := coalesce(auth.uid(), new.created_by);
    new.created_at := now();
    new.updated_by := null;
    new.updated_at := null;
  else
    new.created_by := old.created_by;
    new.created_at := old.created_at;
    new.updated_by := auth.uid();
    new.updated_at := now();
  end if;
  new.title := btrim(new.title);
  return new;
end $$;

create trigger house_events_stamp
  before insert or update on public.house_events
  for each row execute function private.stamp_house_event();

-- Ticking a task records who did it and when — taken from the login.
create or replace function private.stamp_event_task()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    new.created_by := coalesce(auth.uid(), new.created_by);
    new.created_at := now();
    if new.done_at is not null then
      new.done_at := now();
      new.done_by := auth.uid();
    else
      new.done_by := null;
    end if;
  else
    new.event_id := old.event_id;
    new.created_by := old.created_by;
    new.created_at := old.created_at;
    if new.done_at is null then
      new.done_by := null;
    elsif old.done_at is null then
      new.done_at := now();
      new.done_by := auth.uid();
    else
      new.done_at := old.done_at;
      new.done_by := old.done_by;
    end if;
  end if;
  new.title := btrim(new.title);
  return new;
end $$;

create trigger event_tasks_stamp
  before insert or update on public.event_tasks
  for each row execute function private.stamp_event_task();

-- -------------------------------------------------------------- Rules

-- Who can change an event: managers, whoever planned it, and the person
-- in charge.
create or replace function private.can_edit_event(e uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select (select private.has_role('super_admin', 'manager'))
      or exists (select 1 from public.house_events h
                  where h.id = e
                    and (h.created_by = (select auth.uid())
                         or h.in_charge = (select auth.uid())))
$$;

alter table public.house_events enable row level security;
alter table public.event_tasks enable row level security;

create policy events_read on public.house_events for select to authenticated
  using ((select private.my_role()) is not null);
create policy events_add on public.house_events for insert to authenticated
  with check ((select private.has_role('super_admin', 'manager', 'nurse', 'front_office')));
create policy events_edit on public.house_events for update to authenticated
  using ((select private.can_edit_event(id)))
  with check ((select private.can_edit_event(id)));
create policy events_remove on public.house_events for delete to authenticated
  using ((select private.has_role('super_admin', 'manager'))
         or created_by = (select auth.uid()));

create policy event_tasks_read on public.event_tasks for select to authenticated
  using ((select private.my_role()) is not null);
create policy event_tasks_add on public.event_tasks for insert to authenticated
  with check ((select private.can_edit_event(event_id)));
-- The person a task is given to can tick it off themselves.
create policy event_tasks_edit on public.event_tasks for update to authenticated
  using ((select private.can_edit_event(event_id)) or assignee = (select auth.uid()))
  with check ((select private.can_edit_event(event_id)) or assignee = (select auth.uid()));
create policy event_tasks_remove on public.event_tasks for delete to authenticated
  using ((select private.can_edit_event(event_id)));

grant select, insert, update, delete on public.house_events, public.event_tasks to authenticated;
revoke all on function private.stamp_house_event() from public, anon, authenticated;
revoke all on function private.stamp_event_task() from public, anon, authenticated;

alter publication supabase_realtime add table public.house_events;
alter publication supabase_realtime add table public.event_tasks;
