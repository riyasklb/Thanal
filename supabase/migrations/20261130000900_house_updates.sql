-- Latest updates on Home: short announcements anyone signed in can read,
-- posted by care and front-office staff. Pinned ones stay on top.

create table public.house_updates (
  id          uuid primary key default gen_random_uuid(),
  title       text not null check (length(btrim(title)) between 2 and 120),
  body        text not null check (length(btrim(body)) between 1 and 2000),
  kind        text not null default 'news'
                check (kind in ('news', 'health', 'donation', 'event', 'staff', 'urgent')),
  pinned      boolean not null default false,
  created_by  uuid default auth.uid(),
  created_at  timestamptz not null default now(),
  updated_by  uuid,
  updated_at  timestamptz
);

create index house_updates_recent on public.house_updates (pinned desc, created_at desc);

create or replace function private.stamp_house_update()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    new.created_by := coalesce(auth.uid(), new.created_by);
    -- Seeds may give a time; posts from the app are "now".
    if auth.uid() is not null then new.created_at := now(); end if;
    new.updated_by := null;
    new.updated_at := null;
  else
    new.created_by := old.created_by;
    new.created_at := old.created_at;
    new.updated_by := auth.uid();
    new.updated_at := now();
  end if;
  new.title := btrim(new.title);
  new.body := btrim(new.body);
  return new;
end $$;

create trigger house_updates_stamp
  before insert or update on public.house_updates
  for each row execute function private.stamp_house_update();

alter table public.house_updates enable row level security;

create policy updates_read on public.house_updates for select to authenticated
  using ((select private.my_role()) is not null);
create policy updates_add on public.house_updates for insert to authenticated
  with check ((select private.has_role('super_admin', 'manager', 'nurse', 'front_office')));
create policy updates_edit on public.house_updates for update to authenticated
  using ((select private.has_role('super_admin', 'manager')) or created_by = (select auth.uid()))
  with check ((select private.has_role('super_admin', 'manager')) or created_by = (select auth.uid()));
create policy updates_remove on public.house_updates for delete to authenticated
  using ((select private.has_role('super_admin', 'manager')) or created_by = (select auth.uid()));

grant select, insert, update, delete on public.house_updates to authenticated;
revoke all on function private.stamp_house_update() from public, anon, authenticated;

alter publication supabase_realtime add table public.house_updates;
