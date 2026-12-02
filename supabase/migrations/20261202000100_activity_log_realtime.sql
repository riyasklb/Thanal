-- The Activity log screen updates live. RLS still applies to realtime:
-- only the Super Admin receives these rows.
alter publication supabase_realtime add table public.activity_log;
