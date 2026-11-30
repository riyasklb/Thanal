-- Documents & media, made useful for inspections and daily work.
--
-- 1. Each file can say what it is: a title ("Discharge summary — Taluk
--    Hospital"), the date on the paper, when it runs out (medical fitness
--    certificates, court orders) and a note. Who changed the details is kept.
-- 2. Each resident has the papers they should have on file (from the
--    admission: CWC order, police letter, ID proof…), and any marked
--    "not available" with the reason — e.g. no ID for someone found on the
--    street — so the checklist doesn't nag about what can't be had.
-- 3. Legal papers can't vanish: only a manager / the Super Admin, or the
--    person who added the file, can remove it.

alter table public.resident_documents
  add column title      text not null default '' check (char_length(title) <= 80),
  add column doc_date   date,
  add column expires_on date,
  add column notes      text not null default '' check (char_length(notes) <= 500),
  add column updated_by uuid references auth.users (id) on delete set null,
  add column updated_at timestamptz;

alter table public.residents
  add column papers_needed text[] not null default '{}',
  add column papers_unavailable jsonb not null default '{}'::jsonb
    check (jsonb_typeof(papers_unavailable) = 'object');

-- Editing a file's details: who and when; what was uploaded stays as it was.
create or replace function private.stamp_document()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.resident_id  := old.resident_id;
  new.storage_path := old.storage_path;
  new.kind         := old.kind;
  new.created_by   := old.created_by;
  new.added_at     := old.added_at;
  new.updated_by   := coalesce(auth.uid(), new.updated_by);
  new.updated_at   := now();
  return new;
end;
$$;

create trigger resident_documents_stamp
  before update on public.resident_documents
  for each row execute function private.stamp_document();

-- Access: the care team reads, adds and edits; removing is for managers
-- and the Super Admin, or whoever added the file.
drop policy documents_all on public.resident_documents;
create policy documents_read on public.resident_documents for select to authenticated
  using ((select private.has_role('super_admin', 'manager', 'nurse')));
create policy documents_add on public.resident_documents for insert to authenticated
  with check ((select private.has_role('super_admin', 'manager', 'nurse')));
create policy documents_edit on public.resident_documents for update to authenticated
  using ((select private.has_role('super_admin', 'manager', 'nurse')))
  with check ((select private.has_role('super_admin', 'manager', 'nurse')));
create policy documents_remove on public.resident_documents for delete to authenticated
  using ((select private.has_role('super_admin', 'manager'))
         or created_by = (select auth.uid()));

drop policy resident_docs_remove on storage.objects;
create policy resident_docs_remove on storage.objects for delete to authenticated
  using (bucket_id = 'resident-documents'
         and ((select private.has_role('super_admin', 'manager'))
              or owner_id = (select auth.uid())::text));

-- Papers every resident should have, by care type (admission adds the
-- ones its arrival needs, e.g. Police letter, from now on).
update public.residents
   set papers_needed = case when care_type = 'children'
                            then array['CWC order', 'Age proof', 'ID proof']
                            else array['ID proof', 'Medical fitness certificate'] end
 where cardinality(papers_needed) = 0;
