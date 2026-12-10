-- Add PUBG Mobile UC as a first-class tournament prize.
-- UC is recorded as an in-game reward; this schema does not generate UC or
-- connect to PUBG/KRAFTON accounts. Admins manually verify delivery.
alter table public.tournament_prizes
  add column if not exists uc_amount bigint,
  add column if not exists game_player_id text,
  add column if not exists fulfillment_reference text;

alter table public.tournament_prizes
  drop constraint if exists tournament_prizes_prize_type_check,
  drop constraint if exists tournament_prizes_cash_amount_check,
  drop constraint if exists tournament_prizes_currency_code_check;

alter table public.tournament_prizes
  add constraint tournament_prizes_prize_type_check
    check (prize_type in ('cash', 'item', 'uc')),
  add constraint tournament_prizes_cash_amount_check
    check (
      (prize_type = 'cash' and amount is not null and amount > 0
        and uc_amount is null)
      or (prize_type = 'item' and amount is null and uc_amount is null)
      or (prize_type = 'uc' and amount is null and amount_tzs is null
        and uc_amount is not null and uc_amount > 0)
    ),
  add constraint tournament_prizes_currency_code_check
    check (currency_code in ('TZS', 'KES', 'USD', 'KSH', 'UGX', 'RWF', 'NGN', 'ZAR', 'UC'));

alter table public.tournament_prizes
  add constraint tournament_prizes_game_player_id_length
    check (game_player_id is null or length(trim(game_player_id)) between 3 and 80),
  add constraint tournament_prizes_fulfillment_reference_length
    check (fulfillment_reference is null or length(trim(fulfillment_reference)) <= 160);

create index if not exists tournament_prizes_uc_idx
  on public.tournament_prizes(tournament_id, uc_amount)
  where prize_type = 'uc';
