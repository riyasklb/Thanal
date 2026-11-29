-- A resident who has left the home (went with family, moved, passed
-- away…). Kept for the record; hidden from the daily lists.
alter type public.resident_status add value if not exists 'left';
