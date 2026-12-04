-- Thanal · A donor arrives on their special day → the whole team is told.
--
-- When a donor / well-wisher with a profile is checked in (walk-in, or a
-- booked visit arriving, or a gift handed over in person) and today is
-- their birthday, wedding anniversary, a family member's birthday or a day
-- they asked us to remember, every active login gets a notification, so
-- whoever meets them can wish them (or, on a memorial day, be gentle).
-- Once per donor per day: a second visit the same day doesn't notify again.

-- What is special about this day for this donor, as a list:
--   [{kind: birthday|anniversary|family|remember, title, turning?}]
create or replace function public.donor_special_today(p_donor bigint, p_day date default null)
returns jsonb language sql stable security definer set search_path = '' as $$
  with d as (
    select dn.*, coalesce(p_day, (now() at time zone 'Asia/Kolkata')::date) as day
      from public.donors dn where dn.id = p_donor
  ), parts as (
    select extract(day from day)::int dd, extract(month from day)::int mm,
           extract(year from day)::int yy, d.* from d
  )
  select coalesce(jsonb_agg(o), '[]'::jsonb) from (
    select jsonb_build_object('kind', 'birthday',
             'title', case when kind::text = 'organisation' then 'founding day' else 'birthday' end,
             'turning', case when birth_year is not null then yy - birth_year end) o
      from parts where birth_day = dd and birth_month = mm
    union all
    select jsonb_build_object('kind', 'anniversary', 'title', 'wedding anniversary',
             'turning', case when anniversary_year is not null then yy - anniversary_year end)
      from parts where anniversary_day = dd and anniversary_month = mm
    union all
    select jsonb_build_object('kind', 'family',
             'title', btrim(coalesce(f->>'relation', '') || ' ' || coalesce(f->>'name', '')) || '’s birthday')
      from parts, jsonb_array_elements(family) f
     where (f->>'day')::int = dd and (f->>'month')::int = mm
    union all
    select jsonb_build_object('kind', 'remember', 'title', r->>'label')
      from parts, jsonb_array_elements(remember) r
     where (r->>'day')::int = dd and (r->>'month')::int = mm
  ) x
$$;
revoke all on function public.donor_special_today(bigint, date) from public, anon, authenticated;
grant execute on function public.donor_special_today(bigint, date) to service_role;

create or replace function private.push_donor_special()
returns trigger language plpgsql security definer set search_path = '' as $$
declare v_url text; v_secret text; v_today date := (now() at time zone 'Asia/Kolkata')::date;
begin
  if new.donor_id is null or new.check_in is null or new.in_person is false then return new; end if;
  if (new.check_in at time zone 'Asia/Kolkata')::date <> v_today then return new; end if;
  -- Only the moment they arrive (or are first tied to their profile).
  if tg_op = 'UPDATE' and old.check_in is not null and old.donor_id is not distinct from new.donor_id then
    return new;
  end if;
  -- Once a day per donor.
  if exists (select 1 from public.guest_visits g
              where g.donor_id = new.donor_id and g.id <> new.id and g.in_person
                and g.check_in is not null
                and (g.check_in at time zone 'Asia/Kolkata')::date = v_today) then
    return new;
  end if;
  if public.donor_special_today(new.donor_id) = '[]'::jsonb then return new; end if;

  begin
    select decrypted_secret into v_url from vault.decrypted_secrets where name = 'send_push_url';
    select decrypted_secret into v_secret from vault.decrypted_secrets where name = 'push_hook_secret';
    if v_url is not null and v_secret is not null then
      perform net.http_post(
        url := v_url,
        body := jsonb_build_object('kind', 'donor_special', 'id', new.id),
        headers := jsonb_build_object('Content-Type','application/json','x-push-secret', v_secret),
        timeout_milliseconds := 5000);
    end if;
  exception when others then
    null; -- a failed notification never blocks the check-in
  end;
  return new;
end $$;
revoke all on function private.push_donor_special() from public, anon, authenticated;

create trigger guest_visits_donor_special after insert or update of check_in, donor_id on public.guest_visits
  for each row execute function private.push_donor_special();
