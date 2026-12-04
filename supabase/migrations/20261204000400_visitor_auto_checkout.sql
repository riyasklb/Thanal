-- Visitors are checked out automatically once they have been in the house
-- for a set number of hours (4 by default). Runs on the server every 5
-- minutes, so it works even when no tablet is open. Managers can change the
-- hours, or turn it off, from the Visitors screen.

-- ------------------------------------------------------------ house settings

create table if not exists public.house_settings (
  id                   smallint primary key default 1 check (id = 1),
  -- null = off
  auto_checkout_hours  smallint default 4
                       check (auto_checkout_hours between 1 and 24),
  updated_by           uuid default auth.uid()
                       references auth.users (id) on delete set null,
  updated_at           timestamptz not null default now()
);
insert into public.house_settings (id) values (1) on conflict (id) do nothing;

create index if not exists house_settings_updated_by_idx
  on public.house_settings (updated_by);

alter table public.house_settings enable row level security;

drop policy if exists house_settings_read on public.house_settings;
create policy house_settings_read on public.house_settings
  for select to authenticated
  using ((select private.my_role()) is not null);

drop policy if exists house_settings_admin on public.house_settings;
create policy house_settings_admin on public.house_settings
  for update to authenticated
  using ((select private.has_role('super_admin', 'manager')))
  with check ((select private.has_role('super_admin', 'manager')));

create or replace function private.stamp_house_settings()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  new.updated_at := now();
  new.updated_by := coalesce(auth.uid(), old.updated_by);
  return new;
end $$;

drop trigger if exists house_settings_stamp on public.house_settings;
create trigger house_settings_stamp before update on public.house_settings
  for each row execute function private.stamp_house_settings();

revoke all on public.house_settings from anon;
revoke insert, update, delete on public.house_settings from authenticated;
grant select on public.house_settings to authenticated;
grant update (auto_checkout_hours) on public.house_settings to authenticated;

-- ---------------------------------------------------------- the visit flag

alter table public.guest_visits
  add column if not exists auto_checked_out boolean not null default false;
alter table public.resident_visits
  add column if not exists auto_checked_out boolean not null default false;

-- Only rows still in the house are scanned.
create index if not exists guest_visits_in_house_idx
  on public.guest_visits (check_in) where status = 'in_house';
create index if not exists resident_visits_open_idx
  on public.resident_visits (check_in) where check_out is null;

-- ----------------------------------------------------------------- the job

-- Checks out everyone in the house longer than the set hours. Their
-- check-out time is the moment the hours ran out (check-in + hours), not
-- the moment the job ran. "Seen out by" stays empty and auto_checked_out
-- is set, so the app shows "Checked out automatically".
create or replace function private.auto_check_out()
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  h       smallint;
  span    interval;
  g_count int := 0;
  f_count int := 0;
  rec     record;
begin
  -- Act as the house, not as whoever opened the app: "seen out by" stays
  -- empty and the activity log says "Thanal (automatic)".
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('request.jwt.claims', '{}', true);

  select auto_checkout_hours into h from public.house_settings where id = 1;
  if h is null then
    return jsonb_build_object('off', true);
  end if;
  span := make_interval(hours => h);

  for rec in
    update public.guest_visits gv
       set status = 'done',
           check_out = coalesce(gv.check_in, gv.created_at) + span,
           auto_checked_out = true
     where gv.status = 'in_house'
       and gv.check_out is null
       and coalesce(gv.check_in, gv.created_at) <= now() - span
    returning gv.name, gv.organisation
  loop
    g_count := g_count + 1;
    insert into public.activity_log (actor_name, action, detail)
    values ('Thanal (automatic)', 'Guest checked out automatically',
            coalesce(nullif(rec.name, ''), nullif(rec.organisation, ''), 'Guest')
              || ' · after ' || h || ' hrs');
  end loop;

  for rec in
    update public.resident_visits rv
       set check_out = rv.check_in + span,
           auto_checked_out = true
     where rv.check_out is null
       and rv.check_in <= now() - span
    returning rv.visitor_name, (select r.register_no from public.residents r
                                where r.id = rv.resident_id) as reg
  loop
    f_count := f_count + 1;
    insert into public.activity_log (actor_name, action, detail)
    values ('Thanal (automatic)', 'Family visit out automatically',
            'Resident ••' || right(coalesce(rec.reg, ''), 4)
              || ' · after ' || h || ' hrs');
  end loop;

  return jsonb_build_object('hours', h, 'guests', g_count, 'family', f_count);
end $$;

revoke all on function private.auto_check_out() from public, anon, authenticated;

-- The app calls this when the Visitors screen loads, so the list is right
-- straight away instead of waiting for the next 5-minute run.
create or replace function public.run_auto_check_out()
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
  if (select private.my_role()) is null then
    raise exception 'Not allowed' using errcode = '42501';
  end if;
  return private.auto_check_out();
end $$;

revoke all on function public.run_auto_check_out() from public, anon;
grant execute on function public.run_auto_check_out() to authenticated;

-- ---------------------------------------------------------------- schedule

create extension if not exists pg_cron with schema pg_catalog;
grant usage on schema cron to postgres;

select cron.unschedule(jobid) from cron.job where jobname = 'visitor-auto-check-out';
select cron.schedule('visitor-auto-check-out', '*/5 * * * *',
                     $$select private.auto_check_out()$$);
