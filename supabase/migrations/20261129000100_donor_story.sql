-- Donor story: why someone gives, kept only with their OK.
--
-- story_ok       they agreed we may keep their reasons and words
-- story_reasons  e.g. {'In memory of someone','Faith or a vow'}
-- story_words    their reason in their own words (short)
-- heard_via      how they first heard of Gandhibhavan
-- cares_for      causes they want their gifts to go to
-- story_at       when the story was last recorded

alter table public.donors
  add column if not exists story_ok boolean not null default false,
  add column if not exists story_reasons text[] not null default '{}',
  add column if not exists story_words text not null default '',
  add column if not exists heard_via text not null default '',
  add column if not exists cares_for text[] not null default '{}',
  add column if not exists story_at timestamptz;

-- Their reasons are personal: never stored without their OK.
alter table public.donors
  drop constraint if exists donors_story_needs_ok,
  add constraint donors_story_needs_ok
    check (story_ok or (cardinality(story_reasons) = 0 and story_words = '')),
  drop constraint if exists donors_story_words_len,
  add constraint donors_story_words_len check (char_length(story_words) <= 1000);
