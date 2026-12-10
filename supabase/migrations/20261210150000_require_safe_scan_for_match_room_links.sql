create table if not exists public.link_scan_approvals (
  id uuid primary key default gen_random_uuid(),
  tournament_id uuid not null references public.tournaments(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  url text not null,
  expires_at timestamptz not null default (now() + interval '10 minutes'),
  created_at timestamptz not null default now()
);

alter table public.link_scan_approvals enable row level security;
revoke all on table public.link_scan_approvals from public, anon, authenticated;
grant all on table public.link_scan_approvals to service_role;

create index if not exists link_scan_approvals_lookup_idx
  on public.link_scan_approvals (tournament_id, user_id, expires_at);

alter table public.match_room_game_resources
  add column if not exists scan_status text not null default 'legacy_unscanned',
  add column if not exists scanned_at timestamptz,
  add column if not exists scan_threat_types text[] not null default '{}',
  add column if not exists scan_provider text;

update public.match_room_game_resources
set scan_status = 'not_applicable'
where resource_type <> 'link' and scan_status = 'legacy_unscanned';

create or replace function private.has_valid_link_scan_approval(
  p_tournament_id uuid,
  p_url text,
  p_user_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = pg_catalog, public, private
as $$
  select p_user_id = (select auth.uid())
    and exists (
      select 1
      from public.link_scan_approvals a
      where a.tournament_id = p_tournament_id
        and a.user_id = p_user_id
        and a.url = p_url
        and a.expires_at > statement_timestamp()
    );
$$;

revoke all on function private.has_valid_link_scan_approval(uuid, text, uuid) from public, anon;
grant usage on schema private to authenticated;
grant execute on function private.has_valid_link_scan_approval(uuid, text, uuid) to authenticated;

drop policy if exists "game resource links require a recent safe scan" on public.match_room_game_resources;
create policy "game resource links require a recent safe scan"
on public.match_room_game_resources
as restrictive
for insert
to authenticated
with check (
  resource_type <> 'link'
  or private.has_valid_link_scan_approval(tournament_id, url, created_by)
);
