-- Who did it: every record shows the person who made it, so staff can ask
-- them (one tap to call) and managers can see who handled money and the gate.
--
-- 1. people_names(): every login, past and present — name, role, photo —
--    so old records still show "Mini · Nurse (former staff)" after someone
--    leaves. Any signed-in person may call it (names and roles only; phone
--    numbers stay in team_directory, for active logins).
-- 2. Gate and money: who checked a guest in, who checked them out, who
--    received a gift; who checked a family visitor out. Stamped by the
--    database from the signed-in person, so a tablet can't put someone
--    else's name on it.

-- ----------------------------------------------------------------- People

create or replace function public.people_names()
returns table (user_id uuid, name text, full_name text, role public.app_role,
               active boolean, photo_path text)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if (select private.my_role()) is null then
    raise exception 'Sign in first' using errcode = '42501';
  end if;
  return query
  select l.user_id,
         coalesce(nullif(trim(p.preferred_name), ''), split_part(trim(l.display_name), ' ', 1)),
         l.display_name, l.role, l.active,
         coalesce(p.photo_path, s.photo_path)
    from public.logins l
    left join public.profiles p on p.user_id = l.user_id
    left join public.staff s on s.id = l.staff_id;
end;
$$;
revoke execute on function public.people_names() from public, anon;
grant execute on function public.people_names() to authenticated;

-- -------------------------------------------------------- Gate and money

alter table public.guest_visits
  add column checked_in_by  uuid references auth.users (id) on delete set null,
  add column checked_out_by uuid references auth.users (id) on delete set null,
  add column received_by    uuid references auth.users (id) on delete set null;

alter table public.resident_visits
  add column checked_out_by uuid references auth.users (id) on delete set null;

create or replace function private.stamp_guest_visit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if tg_op = 'INSERT' then
    new.checked_in_by  := case when new.check_in  is not null then coalesce(me, new.created_by) end;
    new.checked_out_by := case when new.check_out is not null then coalesce(me, new.created_by) end;
    new.received_by    := case when new.amount > 0 or cardinality(new.items) > 0
                                 or new.servings > 0 then coalesce(me, new.created_by) end;
    return new;
  end if;

  -- Stamps can't be edited from the app; only the moments set them.
  new.checked_in_by  := old.checked_in_by;
  new.checked_out_by := old.checked_out_by;
  new.received_by    := old.received_by;
  if me is null then return new; end if;

  if new.check_in is not null and old.check_in is null then
    new.checked_in_by := me;
  end if;
  if new.check_out is not null and old.check_out is null then
    new.checked_out_by := me;
  end if;
  if (new.amount > 0 and new.amount is distinct from old.amount)
     or (cardinality(new.items) > 0 and new.items is distinct from old.items)
     or (new.servings > 0 and new.servings is distinct from old.servings) then
    new.received_by := me;
  end if;
  return new;
end;
$$;

create trigger guest_visits_stamp
  before insert or update on public.guest_visits
  for each row execute function private.stamp_guest_visit();

create or replace function private.stamp_resident_visit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    new.checked_out_by := case when new.check_out is not null then coalesce(auth.uid(), new.created_by) end;
    return new;
  end if;
  new.checked_out_by := old.checked_out_by;
  if auth.uid() is not null and new.check_out is not null and old.check_out is null then
    new.checked_out_by := auth.uid();
  end if;
  return new;
end;
$$;

create trigger resident_visits_stamp
  before insert or update on public.resident_visits
  for each row execute function private.stamp_resident_visit();

-- What we already know about past visits and gifts: whoever made the record.
alter table public.guest_visits disable trigger guest_visits_stamp;
update public.guest_visits set checked_in_by = created_by where check_in is not null;
update public.guest_visits set received_by = created_by
 where amount > 0 or cardinality(items) > 0 or servings > 0;
alter table public.guest_visits enable trigger guest_visits_stamp;
