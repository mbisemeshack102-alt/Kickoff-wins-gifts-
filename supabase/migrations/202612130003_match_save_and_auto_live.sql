-- KICK OFF AND WINS: repair match password persistence and auto-start scheduled matches.
-- Additive only: existing matches and user data are preserved.

create table if not exists public.tournament_match_passwords (
  match_id uuid primary key
    references public.tournament_matches(id) on delete cascade,
  created_by uuid not null references auth.users(id) on delete cascade,
  salt text not null,
  password_hash text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.tournament_match_passwords
  add column if not exists created_by uuid references auth.users(id) on delete cascade,
  add column if not exists salt text,
  add column if not exists password_hash text,
  add column if not exists created_at timestamptz not null default now(),
  add column if not exists updated_at timestamptz not null default now();

create unique index if not exists tournament_match_passwords_match_id_uidx
  on public.tournament_match_passwords(match_id);

alter table public.tournament_match_passwords enable row level security;

drop policy if exists tournament_match_passwords_select_creator
  on public.tournament_match_passwords;
create policy tournament_match_passwords_select_creator
  on public.tournament_match_passwords
  for select to authenticated
  using (
    created_by = auth.uid()
    and exists (
      select 1 from public.tournament_matches m
      where m.id = match_id and m.created_by = auth.uid()
    )
  );

drop policy if exists tournament_match_passwords_insert_creator
  on public.tournament_match_passwords;
create policy tournament_match_passwords_insert_creator
  on public.tournament_match_passwords
  for insert to authenticated
  with check (
    created_by = auth.uid()
    and exists (
      select 1 from public.tournament_matches m
      where m.id = match_id and m.created_by = auth.uid()
    )
  );

drop policy if exists tournament_match_passwords_update_creator
  on public.tournament_match_passwords;
create policy tournament_match_passwords_update_creator
  on public.tournament_match_passwords
  for update to authenticated
  using (
    created_by = auth.uid()
    and exists (
      select 1 from public.tournament_matches m
      where m.id = match_id and m.created_by = auth.uid()
    )
  )
  with check (
    created_by = auth.uid()
    and exists (
      select 1 from public.tournament_matches m
      where m.id = match_id and m.created_by = auth.uid()
    )
  );

grant select, insert, update on public.tournament_match_passwords to authenticated;

-- Promote only scheduled matches whose start time has arrived.
create or replace function public.start_due_tournament_matches()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_count integer;
begin
  update public.tournament_matches
     set status = 'live',
         updated_at = now()
   where status = 'scheduled'
     and scheduled_at is not null
     and scheduled_at <= now();

  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

revoke all on function public.start_due_tournament_matches() from public;
revoke all on function public.start_due_tournament_matches() from anon, authenticated;

-- Supabase Cron checks once per minute, so a match becomes LIVE within a minute
-- of its scheduled start even when no player has the app open.
create extension if not exists pg_cron;

select cron.schedule(
  'kickoff-auto-start-matches',
  '* * * * *',
  'select public.start_due_tournament_matches();'
);
