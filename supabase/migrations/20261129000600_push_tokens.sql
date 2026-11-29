-- Push notifications: which tablet/phone belongs to which signed-in person.
--
-- Firebase gives every installed copy of Thanal an address (a "token").
-- When someone signs in, the app claims that token for them; when they sign
-- out, it lets go. Tablets are shared between shifts, so the token is the
-- primary key: one device = one row, and whoever signed in last owns it.
--
-- The app never touches this table directly. It calls claim_push_token /
-- release_push_token, and the send-push Edge Function reads it with the
-- service role. (A plain upsert would not work here: Row Level Security
-- would stop Ravi from taking over the row that still says "Mini".)

create table public.push_tokens (
  token      text primary key check (char_length(token) between 20 and 4096),
  user_id    uuid not null references auth.users (id) on delete cascade,
  platform   text not null default 'android'
             check (platform in ('android', 'ios', 'web')),
  updated_at timestamptz not null default now()
);
comment on table public.push_tokens is
  'Device push addresses (Firebase tokens) and who is signed in on each. Written only through claim_push_token / release_push_token.';
create index push_tokens_user on public.push_tokens (user_id);

alter table public.push_tokens enable row level security;
-- No policies on purpose: clients can't read or write rows directly.
revoke all on public.push_tokens from anon, authenticated;

-- This device now belongs to the person who is signed in.
create or replace function public.claim_push_token(p_token text, p_platform text default 'android')
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not exists (
    select 1 from public.logins l where l.user_id = auth.uid() and l.active
  ) then
    raise exception 'Only an active login can receive notifications';
  end if;

  insert into public.push_tokens as t (token, user_id, platform, updated_at)
  values (p_token, auth.uid(), p_platform, now())
  on conflict (token) do update
     set user_id = excluded.user_id,
         platform = excluded.platform,
         updated_at = now();
end;
$$;

-- Signing out: stop sending this person's notifications to this device.
create or replace function public.release_push_token(p_token text)
returns void
language sql
security definer
set search_path = ''
as $$
  delete from public.push_tokens
   where token = p_token and user_id = auth.uid();
$$;

revoke execute on function public.claim_push_token(text, text) from public, anon;
revoke execute on function public.release_push_token(text) from public, anon;
grant execute on function public.claim_push_token(text, text) to authenticated;
grant execute on function public.release_push_token(text) to authenticated;
