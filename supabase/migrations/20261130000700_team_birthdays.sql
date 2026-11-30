-- Staff birthdays: colleagues see the day and month (never the year or
-- age), and only for people who leave "Share my birthday" on.

alter table public.profiles
  add column if not exists share_birthday boolean not null default true;

create or replace function public.team_birthdays()
returns table (user_id uuid, birth_month int, birth_day int)
language plpgsql stable security definer set search_path = '' as $$
begin
  if (select private.my_role()) is null then
    raise exception 'Sign in to see the team' using errcode = '42501';
  end if;
  return query
  select l.user_id,
         extract(month from p.date_of_birth)::int,
         extract(day from p.date_of_birth)::int
    from public.logins l
    join public.profiles p on p.user_id = l.user_id
   where l.active
     and p.date_of_birth is not null
     and p.share_birthday;
end;
$$;

revoke all on function public.team_birthdays() from public, anon;
grant execute on function public.team_birthdays() to authenticated;
