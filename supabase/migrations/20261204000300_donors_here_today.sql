-- Thanal · Donors who came in person today on one of their special days —
-- for the bell panel of every login (nurses and staff can't read donors or
-- gate records, so only this short list is shared, nothing else).
create or replace function public.donors_here_today()
returns table (visit_id bigint, donor_id bigint, who text, check_in timestamptz,
               still_here boolean, occasions jsonb)
language sql stable security definer set search_path = '' as $$
  select distinct on (g.donor_id)
         g.id, g.donor_id,
         coalesce(nullif(btrim(d.organisation), ''), d.name),
         g.check_in, g.check_out is null and g.status::text = 'in_house',
         public.donor_special_today(g.donor_id)
    from public.guest_visits g
    join public.donors d on d.id = g.donor_id
   where (select private.my_role()) is not null
     and g.in_person and g.check_in is not null
     and (g.check_in at time zone 'Asia/Kolkata')::date = (now() at time zone 'Asia/Kolkata')::date
     and public.donor_special_today(g.donor_id) <> '[]'::jsonb
   order by g.donor_id, g.check_in desc
$$;
revoke all on function public.donors_here_today() from public, anon;
grant execute on function public.donors_here_today() to authenticated;
