-- KICK OFF AND WINS: feature foundations
-- Applied to Supabase project mljecunjrfgicasyhwac on 2026-12-05.
-- Payment provider callbacks, WebRTC credentials, FCM delivery and platform backups
-- must remain server-side and are intentionally not simulated by client code.

alter table public.teams add column if not exists group_id uuid references public.groups(id) on delete cascade;
create index if not exists teams_group_id_idx on public.teams(group_id);
create index if not exists tournament_matches_tournament_scheduled_idx on public.tournament_matches(tournament_id, scheduled_at);

create table if not exists public.player_reports (
  id uuid primary key default gen_random_uuid(),
  tournament_id uuid not null references public.tournaments(id) on delete cascade,
  reporter_id uuid not null references auth.users(id) on delete cascade,
  reported_user_id uuid references auth.users(id) on delete set null,
  category text not null check (category in ('cheating','abuse','harassment','spam','other')),
  description text not null check (length(trim(description)) between 10 and 2000),
  status text not null default 'open' check (status in ('open','reviewing','resolved','dismissed')),
  admin_note text,
  created_at timestamptz not null default now(),
  resolved_at timestamptz
);
create index if not exists player_reports_tournament_idx on public.player_reports(tournament_id, created_at desc);

create table if not exists public.app_notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null check (length(title) between 1 and 120),
  body text not null check (length(body) between 1 and 1000),
  kind text not null default 'general',
  data jsonb not null default '{}'::jsonb,
  read_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists app_notifications_user_created_idx on public.app_notifications(user_id, created_at desc);

create table if not exists public.payment_intents (
  id uuid primary key default gen_random_uuid(),
  tournament_id uuid not null references public.tournaments(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  provider text not null check (provider in ('mpesa','visa','mastercard')),
  amount_minor bigint not null check (amount_minor > 0),
  currency text not null default 'TZS' check (currency in ('TZS','USD')),
  status text not null default 'pending' check (status in ('pending','processing','paid','failed','cancelled','refunded')),
  provider_reference text,
  checkout_reference text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(provider, provider_reference)
);
create index if not exists payment_intents_user_idx on public.payment_intents(user_id, created_at desc);

create table if not exists public.backup_export_requests (
  id uuid primary key default gen_random_uuid(),
  requested_by uuid not null references auth.users(id) on delete cascade,
  scope text not null check (scope in ('profile','group','tournament')),
  group_id uuid references public.groups(id) on delete cascade,
  tournament_id uuid references public.tournaments(id) on delete cascade,
  status text not null default 'requested' check (status in ('requested','processing','ready','failed','expired')),
  storage_path text,
  expires_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists backup_export_user_idx on public.backup_export_requests(requested_by, created_at desc);

alter table public.player_reports enable row level security;
alter table public.app_notifications enable row level security;
alter table public.payment_intents enable row level security;
alter table public.backup_export_requests enable row level security;

drop policy if exists "Players submit reports for tournaments they joined" on public.player_reports;
create policy "Players submit reports for tournaments they joined" on public.player_reports
for insert to authenticated with check (
  reporter_id = (select auth.uid()) and (
    exists (select 1 from public.tournament_registrations r
      where r.tournament_id = player_reports.tournament_id and r.player_id = (select auth.uid()))
    or public.is_group_admin((select t.group_id from public.tournaments t where t.id = player_reports.tournament_id))
  )
);
drop policy if exists "Reporters and group admins view reports" on public.player_reports;
create policy "Reporters and group admins view reports" on public.player_reports
for select to authenticated using (
  reporter_id = (select auth.uid())
  or public.is_group_admin((select t.group_id from public.tournaments t where t.id = player_reports.tournament_id))
);
drop policy if exists "Group admins review reports" on public.player_reports;
create policy "Group admins review reports" on public.player_reports
for update to authenticated using (
  public.is_group_admin((select t.group_id from public.tournaments t where t.id = player_reports.tournament_id))
) with check (
  public.is_group_admin((select t.group_id from public.tournaments t where t.id = player_reports.tournament_id))
);

drop policy if exists "Users view own notifications" on public.app_notifications;
create policy "Users view own notifications" on public.app_notifications for select to authenticated
using (user_id = (select auth.uid()));
drop policy if exists "Users update own notifications" on public.app_notifications;
create policy "Users update own notifications" on public.app_notifications for update to authenticated
using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
drop policy if exists "Users delete own notifications" on public.app_notifications;
create policy "Users delete own notifications" on public.app_notifications for delete to authenticated
using (user_id = (select auth.uid()));

drop policy if exists "Users view own payment intents" on public.payment_intents;
create policy "Users view own payment intents" on public.payment_intents for select to authenticated
using (user_id = (select auth.uid()) or public.is_group_admin((select t.group_id from public.tournaments t where t.id = payment_intents.tournament_id)));
drop policy if exists "Users create own payment intents" on public.payment_intents;
create policy "Users create own payment intents" on public.payment_intents for insert to authenticated
with check (user_id = (select auth.uid()));
-- No client UPDATE policy: only trusted server-side payment webhooks may mark a payment paid.

drop policy if exists "Users view own backup requests" on public.backup_export_requests;
create policy "Users view own backup requests" on public.backup_export_requests for select to authenticated
using (requested_by = (select auth.uid()));
drop policy if exists "Users request own backups" on public.backup_export_requests;
create policy "Users request own backups" on public.backup_export_requests for insert to authenticated
with check (
  requested_by = (select auth.uid()) and (
    (scope = 'profile' and group_id is null and tournament_id is null)
    or (scope = 'group' and group_id is not null and public.is_group_admin(group_id))
    or (scope = 'tournament' and tournament_id is not null
      and public.is_group_admin((select t.group_id from public.tournaments t where t.id = backup_export_requests.tournament_id)))
  )
);

grant usage on schema public to authenticated;
grant select, insert, update on public.player_reports to authenticated;
grant select, update, delete on public.app_notifications to authenticated;
grant select, insert on public.payment_intents to authenticated;
grant select, insert on public.backup_export_requests to authenticated;
