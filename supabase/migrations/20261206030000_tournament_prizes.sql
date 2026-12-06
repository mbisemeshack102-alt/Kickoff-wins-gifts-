-- Tournament prizes: each tournament's own group admins manage cash and physical awards.
create table if not exists public.tournament_prizes (
  id uuid primary key default gen_random_uuid(),
  tournament_id uuid not null references public.tournaments(id) on delete cascade,
  created_by uuid not null default auth.uid() references auth.users(id),
  prize_type text not null check (prize_type in ('cash','item')),
  title text not null check (length(trim(title)) between 2 and 160),
  description text not null default '' check (length(description) <= 2000),
  amount_tzs bigint,
  winner_name text,
  fulfillment_status text not null default 'pending'
    check (fulfillment_status in ('pending','awarded','delivered')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint tournament_prizes_cash_amount_check check (
    (prize_type = 'cash' and amount_tzs is not null and amount_tzs > 0)
    or (prize_type = 'item' and amount_tzs is null)
  )
);

create index if not exists tournament_prizes_tournament_idx
  on public.tournament_prizes(tournament_id, created_at);

alter table public.tournament_prizes enable row level security;

drop policy if exists "Tournament members and admins view prizes" on public.tournament_prizes;
create policy "Tournament members and admins view prizes"
on public.tournament_prizes for select to authenticated
using (
  public.is_group_admin((select t.group_id from public.tournaments t where t.id = tournament_prizes.tournament_id))
  or exists (
    select 1 from public.tournament_registrations r
    where r.tournament_id = tournament_prizes.tournament_id
      and r.player_id = (select auth.uid())
  )
);

drop policy if exists "Tournament admins create prizes" on public.tournament_prizes;
create policy "Tournament admins create prizes"
on public.tournament_prizes for insert to authenticated
with check (
  created_by = (select auth.uid())
  and public.is_group_admin((select t.group_id from public.tournaments t where t.id = tournament_prizes.tournament_id))
);

drop policy if exists "Tournament admins update prizes" on public.tournament_prizes;
create policy "Tournament admins update prizes"
on public.tournament_prizes for update to authenticated
using (public.is_group_admin((select t.group_id from public.tournaments t where t.id = tournament_prizes.tournament_id)))
with check (public.is_group_admin((select t.group_id from public.tournaments t where t.id = tournament_prizes.tournament_id)));

grant select, insert, update on public.tournament_prizes to authenticated;
