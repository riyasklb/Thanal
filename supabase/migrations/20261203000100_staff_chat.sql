-- Staff chat (WhatsApp-style): one-to-one and group chats between people
-- with a Thanal login. Only members of a chat can read it — enforced here,
-- not in the app. Read receipts and unread counts come from each member's
-- last_read_at. New messages notify the other members (push, via the
-- send-push edge function, without the message text on the lock screen).

-- ------------------------------------------------------------------ Tables
create table public.chat_threads (
  id uuid primary key default gen_random_uuid(),
  is_group boolean not null default false,
  title text check (title is null or char_length(title) between 1 and 60),
  -- one-to-one chats: "<smaller uuid>:<larger uuid>", so there is only one
  direct_key text unique,
  created_by uuid references public.logins(user_id) on delete set null,
  created_at timestamptz not null default now(),
  last_message_at timestamptz,
  last_preview text,
  last_sender uuid references public.logins(user_id) on delete set null,
  last_kind text,
  constraint chat_threads_shape check (
    (is_group and direct_key is null and title is not null)
    or (not is_group and direct_key is not null))
);
create index chat_threads_created_by_idx on public.chat_threads (created_by);
create index chat_threads_last_sender_idx on public.chat_threads (last_sender);

create table public.chat_members (
  thread_id uuid not null references public.chat_threads(id) on delete cascade,
  user_id uuid not null references public.logins(user_id) on delete cascade,
  is_admin boolean not null default false,
  muted boolean not null default false,
  joined_at timestamptz not null default now(),
  last_read_at timestamptz not null default now(),
  primary key (thread_id, user_id)
);
create index chat_members_user_idx on public.chat_members (user_id);

create table public.chat_messages (
  id uuid primary key default gen_random_uuid(),
  thread_id uuid not null references public.chat_threads(id) on delete cascade,
  sender uuid references public.logins(user_id) on delete set null,
  kind text not null default 'text' check (kind in ('text','photo','system')),
  body text not null default '' check (char_length(body) <= 4000),
  photo_path text,
  reply_to uuid references public.chat_messages(id) on delete set null,
  created_at timestamptz not null default now(),
  deleted_at timestamptz,
  constraint chat_messages_photo check (kind <> 'photo' or deleted_at is not null or photo_path is not null),
  constraint chat_messages_text check (kind <> 'text' or deleted_at is not null or char_length(trim(body)) > 0)
);
create index chat_messages_thread_idx on public.chat_messages (thread_id, created_at desc);
create index chat_messages_sender_idx on public.chat_messages (sender);
create index chat_messages_reply_idx on public.chat_messages (reply_to);

alter table public.chat_threads enable row level security;
alter table public.chat_members enable row level security;
alter table public.chat_messages enable row level security;

-- ----------------------------------------------------------------- Helpers
create or replace function private.is_chat_member(p_thread uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.chat_members m
      join public.logins l on l.user_id = m.user_id and l.active
     where m.thread_id = p_thread and m.user_id = auth.uid())
$$;

-- Storage paths are "<thread id>/<file>"; a bad folder name is just "no".
create or replace function private.chat_folder_ok(p_name text)
returns boolean language plpgsql stable security definer set search_path = '' as $$
begin
  return private.is_chat_member(split_part(p_name, '/', 1)::uuid);
exception when others then
  return false;
end $$;

create or replace function private.chat_name(p_user uuid)
returns text language sql stable security definer set search_path = '' as $$
  select coalesce(nullif(trim(p.preferred_name), ''), split_part(l.display_name, ' ', 1), 'Someone')
    from public.logins l left join public.profiles p on p.user_id = l.user_id
   where l.user_id = p_user
$$;

-- ---------------------------------------------------------------- Policies
create policy chat_threads_read on public.chat_threads
  for select to authenticated using ((select private.is_chat_member(id)));
create policy chat_members_read on public.chat_members
  for select to authenticated using ((select private.is_chat_member(thread_id)));
create policy chat_messages_read on public.chat_messages
  for select to authenticated using ((select private.is_chat_member(thread_id)));
create policy chat_messages_send on public.chat_messages
  for insert to authenticated
  with check (
    sender = (select auth.uid())
    and kind in ('text','photo')
    and deleted_at is null
    and (select private.is_chat_member(thread_id))
  );
-- No direct update/delete: reading, muting, deleting and groups go through
-- the functions below.
grant select on public.chat_threads, public.chat_members, public.chat_messages to authenticated;
grant insert on public.chat_messages to authenticated;

-- ------------------------------------------------------- Message triggers
create or replace function private.chat_message_defaults()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  new.created_at := clock_timestamp();
  new.body := trim(new.body);
  new.deleted_at := null;
  if new.reply_to is not null and not exists (
       select 1 from public.chat_messages r
        where r.id = new.reply_to and r.thread_id = new.thread_id) then
    new.reply_to := null;
  end if;
  return new;
end $$;
create trigger chat_message_defaults before insert on public.chat_messages
  for each row execute function private.chat_message_defaults();

create or replace function private.chat_preview(p_kind text, p_body text)
returns text language sql immutable set search_path = '' as $$
  select case p_kind
    when 'photo' then case when trim(p_body) = '' then '📷 Photo' else '📷 ' || left(trim(p_body), 100) end
    else left(regexp_replace(trim(p_body), '\s+', ' ', 'g'), 120)
  end
$$;

create or replace function private.chat_after_message()
returns trigger language plpgsql security definer set search_path = '' as $$
declare v_url text; v_secret text;
begin
  update public.chat_threads
     set last_message_at = new.created_at,
         last_preview = private.chat_preview(new.kind, new.body),
         last_sender = new.sender,
         last_kind = new.kind
   where id = new.thread_id;
  -- The sender has read everything up to their own message.
  if new.sender is not null then
    update public.chat_members set last_read_at = greatest(last_read_at, new.created_at)
     where thread_id = new.thread_id and user_id = new.sender;
  end if;

  if new.kind = 'system' then return new; end if;
  begin
    select decrypted_secret into v_url from vault.decrypted_secrets where name = 'send_push_url';
    select decrypted_secret into v_secret from vault.decrypted_secrets where name = 'push_hook_secret';
    if v_url is not null and v_secret is not null then
      perform net.http_post(
        url := v_url,
        body := jsonb_build_object('kind', 'chat', 'id', new.id),
        headers := jsonb_build_object('Content-Type','application/json','x-push-secret', v_secret),
        timeout_milliseconds := 5000);
    end if;
  exception when others then
    null; -- a failed notification never blocks the message
  end;
  return new;
end $$;
create trigger chat_after_message after insert on public.chat_messages
  for each row execute function private.chat_after_message();

create or replace function private.chat_system(p_thread uuid, p_text text)
returns void language sql security definer set search_path = '' as $$
  insert into public.chat_messages (thread_id, sender, kind, body)
  values (p_thread, auth.uid(), 'system', p_text)
$$;

-- --------------------------------------------------------------- Functions
create or replace function public.chat_open_direct(p_other uuid)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  k text;
  t uuid;
begin
  if (select private.my_role()) is null then
    raise exception 'Sign in first' using errcode = '42501';
  end if;
  if p_other is null or p_other = me then
    raise exception 'Choose a colleague' using errcode = '22023';
  end if;
  if not private.is_active_login(p_other) then
    raise exception 'This person no longer has a login' using errcode = '22023';
  end if;
  k := least(me::text, p_other::text) || ':' || greatest(me::text, p_other::text);
  insert into public.chat_threads (is_group, direct_key, created_by)
  values (false, k, me)
  on conflict (direct_key) do nothing
  returning id into t;
  if t is null then
    select id into t from public.chat_threads where direct_key = k;
  end if;
  insert into public.chat_members (thread_id, user_id)
  values (t, me), (t, p_other)
  on conflict do nothing;
  return t;
end $$;

create or replace function public.chat_create_group(p_title text, p_members uuid[])
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  t uuid;
  n int;
begin
  if (select private.my_role()) is null then
    raise exception 'Sign in first' using errcode = '42501';
  end if;
  if char_length(trim(coalesce(p_title, ''))) = 0 then
    raise exception 'Give the group a name' using errcode = '22023';
  end if;
  insert into public.chat_threads (is_group, title, created_by)
  values (true, left(trim(p_title), 60), me) returning id into t;
  insert into public.chat_members (thread_id, user_id, is_admin) values (t, me, true);
  insert into public.chat_members (thread_id, user_id)
  select t, l.user_id from public.logins l
   where l.active and l.user_id = any(p_members) and l.user_id <> me
  on conflict do nothing;
  get diagnostics n = row_count;
  if n = 0 then
    raise exception 'Add at least one colleague' using errcode = '22023';
  end if;
  perform private.chat_system(t, private.chat_name(me) || ' created the group “' || left(trim(p_title), 60) || '”');
  return t;
end $$;

create or replace function public.chat_add_members(p_thread uuid, p_members uuid[])
returns void language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  names text;
begin
  if not exists (select 1 from public.chat_members m join public.chat_threads t on t.id = m.thread_id
                  where m.thread_id = p_thread and m.user_id = me and m.is_admin and t.is_group) then
    raise exception 'Only the group admin can add people' using errcode = '42501';
  end if;
  with added as (
    insert into public.chat_members (thread_id, user_id)
    select p_thread, l.user_id from public.logins l
     where l.active and l.user_id = any(p_members)
    on conflict do nothing
    returning user_id)
  select string_agg(private.chat_name(user_id), ', ') into names from added;
  if names is not null then
    perform private.chat_system(p_thread, private.chat_name(me) || ' added ' || names);
  end if;
end $$;

create or replace function public.chat_rename(p_thread uuid, p_title text)
returns void language plpgsql security definer set search_path = '' as $$
declare me uuid := auth.uid();
begin
  if not exists (select 1 from public.chat_members m join public.chat_threads t on t.id = m.thread_id
                  where m.thread_id = p_thread and m.user_id = me and m.is_admin and t.is_group) then
    raise exception 'Only the group admin can rename it' using errcode = '42501';
  end if;
  if char_length(trim(coalesce(p_title, ''))) = 0 then
    raise exception 'Give the group a name' using errcode = '22023';
  end if;
  update public.chat_threads set title = left(trim(p_title), 60) where id = p_thread;
  perform private.chat_system(p_thread, private.chat_name(me) || ' renamed the group to “' || left(trim(p_title), 60) || '”');
end $$;

create or replace function public.chat_leave(p_thread uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare me uuid := auth.uid();
begin
  if not exists (select 1 from public.chat_threads where id = p_thread and is_group) then
    raise exception 'You can only leave groups' using errcode = '22023';
  end if;
  if not private.is_chat_member(p_thread) then return; end if;
  perform private.chat_system(p_thread, private.chat_name(me) || ' left');
  delete from public.chat_members where thread_id = p_thread and user_id = me;
  -- Someone must stay in charge.
  if not exists (select 1 from public.chat_members where thread_id = p_thread and is_admin) then
    update public.chat_members set is_admin = true
     where thread_id = p_thread
       and user_id = (select user_id from public.chat_members where thread_id = p_thread
                       order by joined_at limit 1);
  end if;
end $$;

create or replace function public.chat_mark_read(p_thread uuid)
returns void language sql security definer set search_path = '' as $$
  update public.chat_members set last_read_at = greatest(last_read_at, clock_timestamp())
   where thread_id = p_thread and user_id = auth.uid()
$$;

create or replace function public.chat_set_muted(p_thread uuid, p_muted boolean)
returns void language sql security definer set search_path = '' as $$
  update public.chat_members set muted = coalesce(p_muted, false)
   where thread_id = p_thread and user_id = auth.uid()
$$;

-- "Delete for everyone": the sender, within a day. The app removes the
-- photo file itself first.
create or replace function public.chat_delete_message(p_id uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare m public.chat_messages;
begin
  select * into m from public.chat_messages where id = p_id for update;
  if not found or m.deleted_at is not null then return; end if;
  if m.sender is distinct from auth.uid() then
    raise exception 'You can only delete your own messages' using errcode = '42501';
  end if;
  if m.created_at < now() - interval '1 day' then
    raise exception 'Messages can be deleted for a day after sending' using errcode = '22023';
  end if;
  update public.chat_messages set deleted_at = now(), body = '', photo_path = null where id = p_id;
  update public.chat_threads set last_preview = 'This message was deleted'
   where id = m.thread_id and last_message_at = m.created_at;
end $$;

-- One line per chat for the chat list, newest first.
create or replace function public.chat_inbox()
returns table (
  thread_id uuid, is_group boolean, title text, other_user uuid, members uuid[],
  last_message_at timestamptz, last_preview text, last_sender uuid, last_kind text,
  unread int, muted boolean, is_admin boolean, others_read_at timestamptz, created_at timestamptz
)
language sql stable security definer set search_path = '' as $$
  select t.id, t.is_group, t.title,
         case when not t.is_group then
           (select m2.user_id from public.chat_members m2
             where m2.thread_id = t.id and m2.user_id <> auth.uid() limit 1) end,
         array(select m3.user_id from public.chat_members m3
                where m3.thread_id = t.id order by m3.joined_at),
         t.last_message_at, t.last_preview, t.last_sender, t.last_kind,
         (select count(*)::int from public.chat_messages x
           where x.thread_id = t.id and x.created_at > me.last_read_at
             and x.sender is distinct from auth.uid() and x.kind <> 'system'
             and x.deleted_at is null),
         me.muted, me.is_admin,
         (select min(m4.last_read_at) from public.chat_members m4
           where m4.thread_id = t.id and m4.user_id <> auth.uid()),
         t.created_at
    from public.chat_members me
    join public.chat_threads t on t.id = me.thread_id
   where me.user_id = auth.uid()
     and (select private.my_role()) is not null
     -- an empty one-to-one chat shows only for the person who opened it
     and (t.is_group or t.last_message_at is not null or t.created_by = auth.uid())
   order by coalesce(t.last_message_at, t.created_at) desc
$$;

revoke all on function public.chat_open_direct(uuid), public.chat_create_group(text, uuid[]),
  public.chat_add_members(uuid, uuid[]), public.chat_rename(uuid, text), public.chat_leave(uuid),
  public.chat_mark_read(uuid), public.chat_set_muted(uuid, boolean),
  public.chat_delete_message(uuid), public.chat_inbox() from public, anon;
grant execute on function public.chat_open_direct(uuid), public.chat_create_group(text, uuid[]),
  public.chat_add_members(uuid, uuid[]), public.chat_rename(uuid, text), public.chat_leave(uuid),
  public.chat_mark_read(uuid), public.chat_set_muted(uuid, boolean),
  public.chat_delete_message(uuid), public.chat_inbox() to authenticated;
revoke all on function private.is_chat_member(uuid), private.chat_folder_ok(text),
  private.chat_name(uuid), private.chat_system(uuid, text) from public, anon;
grant execute on function private.is_chat_member(uuid), private.chat_folder_ok(text) to authenticated;

-- ------------------------------------------------------------------ Photos
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('chat-photos', 'chat-photos', false, 10485760,
        array['image/jpeg','image/png','image/webp','image/heic'])
on conflict (id) do nothing;

create policy chat_photos_read on storage.objects for select to authenticated
  using (bucket_id = 'chat-photos' and (select private.chat_folder_ok(name)));
create policy chat_photos_upload on storage.objects for insert to authenticated
  with check (bucket_id = 'chat-photos' and (select private.chat_folder_ok(name)));
create policy chat_photos_remove on storage.objects for delete to authenticated
  using (bucket_id = 'chat-photos' and owner_id = (select auth.uid())::text);

-- ---------------------------------------------------------------- Realtime
alter publication supabase_realtime add table public.chat_messages, public.chat_members, public.chat_threads;
