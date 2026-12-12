-- Add the tournament start timestamp expected by the Flutter create form.
-- Nullable so existing tournament rows remain valid and no data is rewritten.
alter table public.tournaments
  add column if not exists scheduled_at timestamptz;

-- Refresh PostgREST's schema cache so the API can see the new column.
notify pgrst, 'reload schema';
