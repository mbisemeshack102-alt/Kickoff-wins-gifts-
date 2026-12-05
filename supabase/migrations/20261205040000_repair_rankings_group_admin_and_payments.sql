-- Repair rankings scoring, group-member deletion boundaries, and payment ledger fields.
alter table public.tournaments
  add column if not exists entry_fee_tzs integer not null default 0
  check (entry_fee_tzs >= 0);

alter table public.payment_intents
  drop constraint if exists payment_intents_provider_check;
alter table public.payment_intents
  add constraint payment_intents_provider_check
  check (provider in ('mpesa','card','visa','mastercard'));

alter table public.payment_intents
  add column if not exists checkout_url text,
  add column if not exists customer_phone text,
  add column if not exists paid_amount bigint not null default 0,
  add column if not exists provider_status text,
  add column if not exists provider_transaction_id text;

create index if not exists payment_intents_checkout_reference_idx
  on public.payment_intents(checkout_reference);

drop policy if exists "Group owners manage membership" on public.group_members;
create policy "Owners manage members and admins manage players"
on public.group_members for delete to authenticated
using (
  user_id <> (select auth.uid())
  and exists (
    select 1 from public.groups g
    where g.id = group_members.group_id
      and (
        g.owner_id = (select auth.uid())
        or (
          group_members.role = 'player'
          and exists (
            select 1 from public.group_members actor
            where actor.group_id = group_members.group_id
              and actor.user_id = (select auth.uid())
              and actor.role in ('owner','admin')
          )
        )
      )
  )
);

create or replace view public.tournament_leaderboard
with (security_invoker = true)
as
with team_scores as (
  select r.tournament_id, r.team_a as team_name,
    count(*) filter (where r.score_a > r.score_b) as wins,
    count(*) filter (where r.score_a = r.score_b) as draws,
    count(*) filter (where r.score_a < r.score_b) as losses,
    coalesce(sum(r.score_a),0) as scored,
    coalesce(sum(r.score_b),0) as conceded,
    sum(case when r.score_a > r.score_b then coalesce(t.points_win,3)
             when r.score_a = r.score_b then coalesce(t.points_draw,1)
             else coalesce(t.points_loss,0) end) as points
  from public.tournament_results r
  join public.tournaments t on t.id = r.tournament_id
  group by r.tournament_id, r.team_a
  union all
  select r.tournament_id, r.team_b as team_name,
    count(*) filter (where r.score_b > r.score_a) as wins,
    count(*) filter (where r.score_b = r.score_a) as draws,
    count(*) filter (where r.score_b < r.score_a) as losses,
    coalesce(sum(r.score_b),0) as scored,
    coalesce(sum(r.score_a),0) as conceded,
    sum(case when r.score_b > r.score_a then coalesce(t.points_win,3)
             when r.score_b = r.score_a then coalesce(t.points_draw,1)
             else coalesce(t.points_loss,0) end) as points
  from public.tournament_results r
  join public.tournaments t on t.id = r.tournament_id
  group by r.tournament_id, r.team_b
)
select tournament_id, team_name,
  sum(wins)::bigint as wins, sum(draws)::bigint as draws,
  sum(losses)::bigint as losses, sum(scored)::bigint as scored,
  sum(conceded)::bigint as conceded,
  (sum(scored)-sum(conceded))::bigint as goal_difference,
  sum(points)::bigint as points
from team_scores group by tournament_id, team_name;

grant select on public.tournament_leaderboard to authenticated;