-- Add top-three placement and selectable payout currencies to tournament prizes.
alter table public.tournament_prizes
  add column if not exists placement integer not null default 1
    check (placement between 1 and 3),
  add column if not exists currency_code text not null default 'TZS'
    check (currency_code in ('TZS', 'USD', 'KSH'));

create index if not exists tournament_prizes_tournament_placement_idx
  on public.tournament_prizes(tournament_id, placement, created_at);
