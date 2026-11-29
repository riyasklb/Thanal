-- Urgent handover note → push notification to the care team.
--
-- When a note is saved as urgent (or later marked urgent), the database
-- calls the send-push Edge Function in the background (pg_net). Saving the
-- note never waits for it and never fails because of it.
--
-- Two values live in Supabase Vault, set once per project (not in git):
--   send_push_url     https://<project>.supabase.co/functions/v1/send-push
--   push_hook_secret  random; send-push only obeys calls that carry it
-- If either is missing, notes are still saved — just without a push.

create extension if not exists pg_net with schema extensions;

-- send-push asks the database "is this the right secret?" instead of
-- keeping its own copy. Only the service role (the Edge Function) may ask.
create or replace function public.push_hook_ok(p_secret text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from vault.decrypted_secrets
     where name = 'push_hook_secret'
       and decrypted_secret = p_secret
       and coalesce(p_secret, '') <> ''
  );
$$;
revoke execute on function public.push_hook_ok(text) from public, anon, authenticated;
grant execute on function public.push_hook_ok(text) to service_role;

create or replace function private.push_urgent_handover()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_url    text;
  v_secret text;
begin
  if not new.urgent then return new; end if;
  if tg_op = 'UPDATE' and old.urgent then return new; end if; -- already sent

  select decrypted_secret into v_url
    from vault.decrypted_secrets where name = 'send_push_url';
  select decrypted_secret into v_secret
    from vault.decrypted_secrets where name = 'push_hook_secret';
  if v_url is null or v_secret is null then return new; end if;

  perform net.http_post(
    url     := v_url,
    body    := jsonb_build_object('kind', 'handover', 'id', new.id),
    headers := jsonb_build_object(
                 'Content-Type', 'application/json',
                 'x-push-secret', v_secret),
    timeout_milliseconds := 5000
  );
  return new;
end;
$$;

create trigger handover_push
  after insert or update of urgent on public.handover_notes
  for each row execute function private.push_urgent_handover();
