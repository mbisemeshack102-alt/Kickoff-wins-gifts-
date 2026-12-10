-- Automatic Web Risk scanning for URLs shared in tournament chat.
create table if not exists public.link_scan_history (
  id uuid primary key default gen_random_uuid(),
  tournament_id uuid references public.tournaments(id) on delete cascade,
  user_id uuid references auth.users(id) on delete set null,
  source text not null check (source in ('match_room', 'tournament_chat', 'link_check')),
  url text not null,
  verdict text not null check (verdict in ('safe', 'blocked', 'review', 'unavailable')),
  threat_types text[] not null default '{}',
  provider text not null default 'google_web_risk',
  created_at timestamptz not null default now()
);
create index if not exists link_scan_history_created_at_idx on public.link_scan_history (created_at desc);
create index if not exists link_scan_history_tournament_idx on public.link_scan_history (tournament_id, created_at desc);
alter table public.link_scan_history enable row level security;
revoke all on table public.link_scan_history from public, anon, authenticated;
grant select on table public.link_scan_history to authenticated;
drop policy if exists "Admin Mkuu views link scan history" on public.link_scan_history;
create policy "Admin Mkuu views link scan history" on public.link_scan_history
for select to authenticated
using ((select auth.uid()) = 'f6f7be77-40e0-4d56-a4cd-074516a26d53'::uuid);

create or replace function private.has_valid_chat_link_scan_approval(
  p_tournament_id uuid, p_message text, p_user_id uuid
) returns boolean language sql stable security definer
set search_path = pg_catalog, public, private
as $$
  select p_user_id = (select auth.uid())
    and not exists (
      select 1
      from regexp_matches(p_message, 'https?://[^[:space:]<>"]+', 'gi') as found(match)
      where not exists (
        select 1 from public.link_scan_approvals a
        where a.tournament_id = p_tournament_id and a.user_id = p_user_id
          and a.url = regexp_replace(found.match[1], '[.,!?;:)}]+$', '')
          and a.expires_at > statement_timestamp()
      )
    );
$$;
revoke all on function private.has_valid_chat_link_scan_approval(uuid, text, uuid) from public, anon;
grant usage on schema private to authenticated;
grant execute on function private.has_valid_chat_link_scan_approval(uuid, text, uuid) to authenticated;

create or replace function private.enforce_chat_link_scan()
returns trigger language plpgsql security definer
set search_path = pg_catalog, public, private
as $$
begin
  if new.message ~* 'https?://' then
    if not private.has_valid_chat_link_scan_approval(new.tournament_id, new.message, new.sender_id) then
      raise exception 'LINK_SCAN_REQUIRED' using errcode = '42501';
    end if;
    delete from public.link_scan_approvals a
    where a.tournament_id = new.tournament_id and a.user_id = new.sender_id
      and a.expires_at > statement_timestamp()
      and a.url in (
        select regexp_replace(found.match[1], '[.,!?;:)}]+$', '')
        from regexp_matches(new.message, 'https?://[^[:space:]<>"]+', 'gi') as found(match)
      );
  end if;
  return new;
end;
$$;
drop trigger if exists enforce_chat_link_scan on public.tournament_chat_messages;
create trigger enforce_chat_link_scan before insert on public.tournament_chat_messages
for each row execute function private.enforce_chat_link_scan();
