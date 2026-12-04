-- Who has been invited to an event (on WhatsApp, for now). Staff tap
-- "Send" on each person; the app opens WhatsApp with the invitation
-- written and records the invite here, so every tablet sees the same ticks
-- and nobody is invited twice.

create table if not exists public.event_invites (
  id          uuid primary key default gen_random_uuid(),
  event_id    uuid not null references public.house_events (id) on delete cascade,
  kind        text not null check (kind in ('donor', 'staff')),
  person_id   bigint not null,
  channel     text not null default 'whatsapp' check (channel in ('whatsapp', 'sms', 'call')),
  invited_by  uuid default auth.uid() references auth.users (id) on delete set null,
  invited_at  timestamptz not null default now(),
  unique (event_id, kind, person_id)
);

create index if not exists event_invites_event_idx on public.event_invites (event_id);
create index if not exists event_invites_invited_by_idx on public.event_invites (invited_by);

alter table public.event_invites enable row level security;

-- Staff invites: anyone with a role may see them. Donor invites: only
-- those who see donors (front office, managers, super admin).
drop policy if exists event_invites_read on public.event_invites;
create policy event_invites_read on public.event_invites
  for select to authenticated
  using (
    (kind = 'staff' and (select private.my_role()) is not null)
    or (select private.has_role('super_admin', 'manager', 'front_office'))
  );

-- Anyone who can plan events (not the plain staff role) may invite staff;
-- donors only by those who see donors.
drop policy if exists event_invites_add on public.event_invites;
create policy event_invites_add on public.event_invites
  for insert to authenticated
  with check (
    (select private.has_role('super_admin', 'manager', 'nurse', 'front_office'))
    and (kind = 'staff'
         or (select private.has_role('super_admin', 'manager', 'front_office')))
  );

-- Undo ("not sent"): your own invite, or a manager.
drop policy if exists event_invites_undo on public.event_invites;
create policy event_invites_undo on public.event_invites
  for delete to authenticated
  using (
    invited_by = (select auth.uid())
    or (select private.has_role('super_admin', 'manager'))
  );

create or replace function private.stamp_event_invite()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  new.invited_by := coalesce(auth.uid(), new.invited_by);
  new.invited_at := now();
  return new;
end $$;

drop trigger if exists event_invites_stamp on public.event_invites;
create trigger event_invites_stamp before insert on public.event_invites
  for each row execute function private.stamp_event_invite();

revoke all on public.event_invites from anon;
grant select, insert, delete on public.event_invites to authenticated;

alter publication supabase_realtime add table public.event_invites;
