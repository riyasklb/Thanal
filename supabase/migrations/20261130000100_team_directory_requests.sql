-- Team: everyone with a login can see colleagues (work details only),
-- call them, and send them a request. Applied 30 Nov 2026 as
-- team_directory_and_requests + team_requests_sender_can_close +
-- the is_active_login policy fix; this file is the final state.

-- ---------------------------------------------------------------- Directory
create or replace function public.team_directory()
returns table (
  user_id uuid, name text, preferred_name text, role public.app_role,
  phone text, whatsapp text, email text, languages text[],
  qualification text, photo_path text, staff_id bigint, job text,
  department text, work_place text, is_head boolean, joined_on date,
  responsibilities text[]
)
language plpgsql stable security definer set search_path = '' as $$
begin
  if (select private.my_role()) is null then
    raise exception 'Sign in to see the team' using errcode = '42501';
  end if;
  return query
  select l.user_id, l.display_name, nullif(trim(p.preferred_name), ''), l.role,
         l.phone, nullif(trim(p.whatsapp), ''), nullif(trim(p.email), ''),
         coalesce(p.languages, '{}'::text[]),
         coalesce(nullif(trim(p.qualification), ''), nullif(trim(s.qualification), '')),
         coalesce(p.photo_path, s.photo_path), s.id, s.job, s.department::text,
         nullif(trim(s.work_place), ''), coalesce(s.is_head, false), s.joined_on,
         coalesce(s.responsibilities, '{}'::text[])
    from public.logins l
    left join public.profiles p on p.user_id = l.user_id
    left join public.staff s on s.id = l.staff_id
   where l.active
   order by l.display_name;
end;
$$;
revoke all on function public.team_directory() from public, anon;
grant execute on function public.team_directory() to authenticated;

-- ---------------------------------------------------------------- Requests
create table public.team_requests (
  id bigint generated always as identity primary key,
  from_user uuid not null references public.logins(user_id) on delete cascade,
  from_name text not null,
  to_user uuid references public.logins(user_id) on delete cascade,
  to_role public.app_role,
  kind text not null check (kind in ('call_me','come_help','cover_duty','check_resident','other')),
  message text not null default '' check (char_length(message) <= 500),
  place text not null default '' check (char_length(place) <= 80),
  urgent boolean not null default false,
  status text not null default 'open'
    check (status in ('open','accepted','declined','done','cancelled')),
  taken_by uuid references public.logins(user_id) on delete set null,
  taken_name text,
  reply text not null default '' check (char_length(reply) <= 300),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint team_requests_one_target check ((to_user is null) <> (to_role is null)),
  constraint team_requests_not_self check (to_user is null or to_user <> from_user)
);
create index team_requests_to_user_idx on public.team_requests (to_user, status);
create index team_requests_to_role_idx on public.team_requests (to_role, status) where to_role is not null;
create index team_requests_from_idx on public.team_requests (from_user, created_at desc);
create index team_requests_taken_idx on public.team_requests (taken_by);

alter table public.team_requests enable row level security;

create or replace function private.is_active_login(p_user uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.logins l where l.user_id = p_user and l.active)
$$;

-- Sender, the person it's for, or (for "any nurse" requests) anyone in
-- that role until someone takes it — then only the one who took it.
create policy team_requests_read on public.team_requests
  for select to authenticated
  using (
    from_user = (select auth.uid())
    or to_user = (select auth.uid())
    or taken_by = (select auth.uid())
    or (to_role is not null and taken_by is null
        and to_role = (select private.my_role()))
  );

create policy team_requests_send on public.team_requests
  for insert to authenticated
  with check (
    from_user = (select auth.uid())
    and (select private.my_role()) is not null
    and status = 'open' and taken_by is null and reply = ''
    and (to_user is null or (select private.is_active_login(to_user)))
  );
-- No update/delete policies: answers go through respond_team_request.

create or replace function private.team_request_defaults()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  select coalesce(nullif(trim(p.preferred_name), ''), l.display_name)
    into new.from_name
    from public.logins l left join public.profiles p on p.user_id = l.user_id
   where l.user_id = new.from_user;
  new.message := trim(new.message);
  new.place := trim(new.place);
  new.created_at := now();
  new.updated_at := now();
  return new;
end $$;
create trigger team_request_defaults before insert on public.team_requests
  for each row execute function private.team_request_defaults();

-- accept · decline · done (receiver) — cancel · done (sender)
create or replace function public.respond_team_request(p_id bigint, p_action text, p_reply text default '')
returns void language plpgsql security definer set search_path = '' as $$
declare
  r public.team_requests;
  me uuid := auth.uid();
  my_role public.app_role := (select private.my_role());
  my_name text;
begin
  if my_role is null then raise exception 'Sign in first' using errcode = '42501'; end if;
  select * into r from public.team_requests where id = p_id for update;
  if not found then raise exception 'This request is gone' using errcode = 'P0002'; end if;

  select coalesce(nullif(trim(p.preferred_name), ''), l.display_name) into my_name
    from public.logins l left join public.profiles p on p.user_id = l.user_id
   where l.user_id = me;

  if r.from_user = me then
    if r.status not in ('open','accepted') then raise exception 'Already closed' using errcode = '22023'; end if;
    if p_action = 'cancel' then
      update public.team_requests set status = 'cancelled', updated_at = now() where id = p_id;
    elsif p_action = 'done' then
      update public.team_requests set status = 'done', updated_at = now() where id = p_id;
    else
      raise exception 'You sent this request' using errcode = '22023';
    end if;
    return;
  end if;

  if p_action = 'cancel' then
    raise exception 'Only the sender can cancel' using errcode = '42501';
  end if;
  if not (r.to_user = me or r.taken_by = me
          or (r.to_role is not null and r.taken_by is null and r.to_role = my_role)) then
    raise exception 'This request isn''t for you' using errcode = '42501';
  end if;

  if p_action = 'accept' then
    if r.status <> 'open' then raise exception 'Someone already answered this' using errcode = '22023'; end if;
    update public.team_requests
       set status = 'accepted', taken_by = me, taken_name = my_name,
           reply = left(trim(coalesce(p_reply, '')), 300), updated_at = now()
     where id = p_id;
  elsif p_action = 'decline' then
    if r.to_user is distinct from me then
      raise exception 'Group requests can only be taken, not declined' using errcode = '22023';
    end if;
    if r.status not in ('open','accepted') then raise exception 'Already closed' using errcode = '22023'; end if;
    update public.team_requests
       set status = 'declined', taken_by = me, taken_name = my_name,
           reply = left(trim(coalesce(p_reply, '')), 300), updated_at = now()
     where id = p_id;
  elsif p_action = 'done' then
    if r.status not in ('open','accepted') then raise exception 'Already closed' using errcode = '22023'; end if;
    update public.team_requests
       set status = 'done', taken_by = me, taken_name = my_name,
           reply = case when trim(coalesce(p_reply,'')) = '' then reply else left(trim(p_reply), 300) end,
           updated_at = now()
     where id = p_id;
  else
    raise exception 'Unknown answer' using errcode = '22023';
  end if;
end;
$$;
revoke all on function public.respond_team_request(bigint, text, text) from public, anon;
grant execute on function public.respond_team_request(bigint, text, text) to authenticated;
grant select, insert on public.team_requests to authenticated;

-- ------------------------------------------------------------------- Push
create or replace function private.push_team_request()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  v_url text; v_secret text; v_kind text;
begin
  if tg_op = 'INSERT' then
    v_kind := 'request';
  elsif new.status is distinct from old.status
        and new.status in ('accepted','declined','done')
        and (select auth.uid()) is distinct from new.from_user then
    v_kind := 'request_reply';
  else
    return new;
  end if;
  select decrypted_secret into v_url from vault.decrypted_secrets where name = 'send_push_url';
  select decrypted_secret into v_secret from vault.decrypted_secrets where name = 'push_hook_secret';
  if v_url is null or v_secret is null then return new; end if;
  perform net.http_post(
    url := v_url,
    body := jsonb_build_object('kind', v_kind, 'id', new.id),
    headers := jsonb_build_object('Content-Type','application/json','x-push-secret', v_secret),
    timeout_milliseconds := 5000);
  return new;
exception when others then
  return new; -- a failed notification never blocks the request
end $$;
create trigger team_request_push after insert or update of status on public.team_requests
  for each row execute function private.push_team_request();

alter publication supabase_realtime add table public.team_requests;

-- ------------------------------------------------- Who closed it (added)
-- Applied with execute_sql the same day: the sender closing a request
-- ("Sorted — close") must not read as "Done by <the person on it>".
alter table public.team_requests add column if not exists closed_by uuid
  references public.logins(user_id) on delete set null;
create index if not exists team_requests_closed_by_idx on public.team_requests (closed_by);
alter policy team_requests_send on public.team_requests
  with check (
    from_user = (select auth.uid())
    and (select private.my_role()) is not null
    and status = 'open' and taken_by is null and closed_by is null and reply = ''
    and (to_user is null or (select private.is_active_login(to_user)))
  );
-- respond_team_request now also sets closed_by = auth.uid() on cancel,
-- done and decline (see the live function definition).
