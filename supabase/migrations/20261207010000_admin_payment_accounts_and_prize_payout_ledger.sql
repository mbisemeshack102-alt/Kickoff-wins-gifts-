-- Admin-only payment destination details and auditable manual prize payouts.
-- This migration stores account details; it does not move money or claim a payout was sent.

create table if not exists public.tournament_admin_payment_accounts (
  id uuid primary key default gen_random_uuid(),
  admin_user_id uuid not null references auth.users(id) on delete cascade,
  payment_type text not null check (payment_type in ('mobile_money','bank')),
  provider_name text not null check (length(trim(provider_name)) between 2 and 100),
  account_holder text not null check (length(trim(account_holder)) between 2 and 160),
  account_number text not null check (length(trim(account_number)) between 4 and 80),
  phone_number text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(admin_user_id, payment_type, provider_name, account_number)
);

create index if not exists tournament_admin_payment_accounts_owner_idx
  on public.tournament_admin_payment_accounts(admin_user_id, is_active);

alter table public.tournament_admin_payment_accounts enable row level security;

drop policy if exists "Admins manage own payment accounts" on public.tournament_admin_payment_accounts;
create policy "Admins manage own payment accounts"
on public.tournament_admin_payment_accounts for all to authenticated
using (
  admin_user_id = (select auth.uid())
  and exists (
    select 1 from public.tournaments t
    where t.created_by = (select auth.uid())
       or (
         t.group_id is not null
         and exists (
           select 1 from public.group_members gm
           where gm.group_id = t.group_id
             and gm.user_id = (select auth.uid())
             and gm.role in ('owner','admin')
         )
       )
  )
)
with check (
  admin_user_id = (select auth.uid())
  and exists (
    select 1 from public.tournaments t
    where t.created_by = (select auth.uid())
       or (
         t.group_id is not null
         and exists (
           select 1 from public.group_members gm
           where gm.group_id = t.group_id
             and gm.user_id = (select auth.uid())
             and gm.role in ('owner','admin')
         )
       )
  )
);

drop policy if exists "Players view tournament admin payment accounts" on public.tournament_admin_payment_accounts;
create policy "Players view tournament admin payment accounts"
on public.tournament_admin_payment_accounts for select to authenticated
using (
  is_active and exists (
    select 1 from public.tournaments t
    where t.created_by = tournament_admin_payment_accounts.admin_user_id
      and exists (
        select 1 from public.tournament_registrations r
        where r.tournament_id = t.id and r.player_id = (select auth.uid())
      )
  )
  or is_active and exists (
    select 1 from public.tournaments t
    join public.tournament_registrations r on r.tournament_id = t.id
    where r.player_id = (select auth.uid())
      and exists (
        select 1 from public.group_members gm
        where gm.group_id = t.group_id
          and gm.user_id = tournament_admin_payment_accounts.admin_user_id
          and gm.role in ('owner','admin')
      )
  )
);

grant select, insert, update, delete on public.tournament_admin_payment_accounts to authenticated;

create table if not exists public.tournament_prize_payouts (
  id uuid primary key default gen_random_uuid(),
  prize_id uuid not null unique references public.tournament_prizes(id) on delete restrict,
  tournament_id uuid not null references public.tournaments(id) on delete cascade,
  paid_by uuid not null default auth.uid() references auth.users(id),
  winner_name text not null check (length(trim(winner_name)) between 2 and 160),
  amount numeric(14,2) not null check (amount > 0),
  currency_code text not null check (currency_code in ('TZS','USD','KSH')),
  payment_method text not null check (payment_method in ('mobile_money','bank','cash','other')),
  recipient_account text not null check (length(trim(recipient_account)) between 4 and 100),
  transaction_reference text not null check (length(trim(transaction_reference)) between 3 and 160),
  notes text not null default '' check (length(notes) <= 1000),
  status text not null default 'paid' check (status in ('paid','reversed')),
  paid_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);

create index if not exists tournament_prize_payouts_tournament_idx
  on public.tournament_prize_payouts(tournament_id, paid_at desc);

alter table public.tournament_prize_payouts enable row level security;

drop policy if exists "Tournament admins view prize payout ledger" on public.tournament_prize_payouts;
create policy "Tournament admins view prize payout ledger"
on public.tournament_prize_payouts for select to authenticated
using (
  exists (
    select 1 from public.tournaments t
    where t.id = tournament_prize_payouts.tournament_id
      and (t.created_by = (select auth.uid()) or public.is_group_admin(t.group_id))
  )
  or exists (
    select 1 from public.tournament_registrations r
    where r.tournament_id = tournament_prize_payouts.tournament_id
      and r.player_id = (select auth.uid())
  )
);

drop policy if exists "Tournament admins record prize payouts" on public.tournament_prize_payouts;
create policy "Tournament admins record prize payouts"
on public.tournament_prize_payouts for insert to authenticated
with check (
  paid_by = (select auth.uid())
  and exists (
    select 1 from public.tournaments t
    where t.id = tournament_prize_payouts.tournament_id
      and (t.created_by = (select auth.uid()) or public.is_group_admin(t.group_id))
  )
  and exists (
    select 1 from public.tournament_prizes p
    where p.id = tournament_prize_payouts.prize_id
      and p.tournament_id = tournament_prize_payouts.tournament_id
      and p.prize_type = 'cash'
      and p.fulfillment_status <> 'delivered'
  )
);

grant select, insert on public.tournament_prize_payouts to authenticated;

-- No UPDATE or DELETE policy: payout evidence is append-only and duplicate payouts
-- are blocked by UNIQUE(prize_id). Reversal requires a separately audited process.


-- Members who are registered in a tournament may view its prize list and
-- confirmed payout history. They receive SELECT only; admin writes stay protected.
drop policy if exists "Registered players view tournament prizes" on public.tournament_prizes;
create policy "Registered players view tournament prizes"
on public.tournament_prizes for select to authenticated
using (
  exists (
    select 1 from public.tournament_registrations r
    where r.tournament_id = tournament_prizes.tournament_id
      and r.player_id = (select auth.uid())
  )
);
grant select on public.tournament_prizes to authenticated;
