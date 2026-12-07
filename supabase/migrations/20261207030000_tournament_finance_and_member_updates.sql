create table if not exists public.tournament_financial_entries (
  id uuid primary key default gen_random_uuid(),
  tournament_id uuid not null references public.tournaments(id) on delete cascade,
  entry_type text not null check (entry_type in ('budget','income','expense','prize')),
  title text not null,
  description text,
  amount numeric(14,2) not null check (amount >= 0),
  currency_code text not null default 'TZS' check (currency_code in ('TZS','USD','KSH')),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);
create index if not exists tournament_financial_entries_tournament_idx
  on public.tournament_financial_entries(tournament_id, created_at desc);
alter table public.tournament_financial_entries enable row level security;
drop policy if exists "Tournament members view financial entries" on public.tournament_financial_entries;
create policy "Tournament members view financial entries"
on public.tournament_financial_entries for select to authenticated
using (
  exists (select 1 from public.tournament_registrations r
    where r.tournament_id = tournament_financial_entries.tournament_id
      and r.player_id = (select auth.uid()))
  or exists (select 1 from public.tournaments t
    where t.id = tournament_financial_entries.tournament_id
      and (t.created_by = (select auth.uid()) or public.is_group_admin(t.group_id)))
);
drop policy if exists "Tournament admins manage financial entries" on public.tournament_financial_entries;
create policy "Tournament admins manage financial entries"
on public.tournament_financial_entries for all to authenticated
using (exists (select 1 from public.tournaments t
  where t.id = tournament_financial_entries.tournament_id
    and (t.created_by = (select auth.uid()) or public.is_group_admin(t.group_id))))
with check (
  created_by = (select auth.uid()) and exists (select 1 from public.tournaments t
    where t.id = tournament_financial_entries.tournament_id
      and (t.created_by = (select auth.uid()) or public.is_group_admin(t.group_id)))
);
grant select, insert, update, delete on public.tournament_financial_entries to authenticated;

create table if not exists public.tournament_member_updates (
  id uuid primary key default gen_random_uuid(),
  tournament_id uuid not null references public.tournaments(id) on delete cascade,
  player_id uuid references auth.users(id) on delete cascade,
  update_type text not null check (update_type in ('approved','removed','rejected','notice')),
  message text not null,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);
create index if not exists tournament_member_updates_player_idx
  on public.tournament_member_updates(tournament_id, player_id, created_at desc);
alter table public.tournament_member_updates enable row level security;
drop policy if exists "Players view own tournament updates" on public.tournament_member_updates;
create policy "Players view own tournament updates"
on public.tournament_member_updates for select to authenticated
using (
  player_id = (select auth.uid())
  or (player_id is null and exists (select 1 from public.tournament_registrations r
      where r.tournament_id = tournament_member_updates.tournament_id
        and r.player_id = (select auth.uid())))
  or exists (select 1 from public.tournaments t
      where t.id = tournament_member_updates.tournament_id
        and (t.created_by = (select auth.uid()) or public.is_group_admin(t.group_id)))
);
drop policy if exists "Tournament admins create member updates" on public.tournament_member_updates;
create policy "Tournament admins create member updates"
on public.tournament_member_updates for insert to authenticated
with check (
  created_by = (select auth.uid()) and exists (select 1 from public.tournaments t
    where t.id = tournament_member_updates.tournament_id
      and (t.created_by = (select auth.uid()) or public.is_group_admin(t.group_id)))
);
grant select, insert on public.tournament_member_updates to authenticated;

create or replace function public.notify_tournament_access_decision()
returns trigger
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_message text;
begin
  if new.status is distinct from old.status and new.status in ('approved','rejected') then
    v_message := case when new.status = 'approved'
      then 'Admin amekuruhusu kuendelea na mashindano.'
      else 'Admin amekuondoa au amekataa ombi lako la kushiriki. Wasiliana na Admin ikiwa unahitaji ufafanuzi.'
    end;
    insert into public.tournament_member_updates
      (tournament_id, player_id, update_type, message, created_by)
    values (new.tournament_id, new.player_id,
      case when new.status = 'approved' then 'approved' else 'removed' end,
      v_message, new.reviewed_by);
  end if;
  return new;
end;
$$;
revoke all on function public.notify_tournament_access_decision() from public, anon, authenticated;
drop trigger if exists tournament_access_decision_notice on public.tournament_access_requests;
create trigger tournament_access_decision_notice
after update of status on public.tournament_access_requests
for each row execute function public.notify_tournament_access_decision();
