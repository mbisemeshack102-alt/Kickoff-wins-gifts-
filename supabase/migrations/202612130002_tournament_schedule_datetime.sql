-- Add an optional scheduled start timestamp without changing existing tournament rows.
alter table public.tournaments
  add column if not exists scheduled_at timestamptz;

create index if not exists tournaments_scheduled_at_idx
  on public.tournaments (scheduled_at)
  where scheduled_at is not null;
