-- Enforce organizer access from the server, not only from the Flutter UI.
-- Sign-in, payment submission, tournament discovery, and player participation remain available.
create or replace function private.has_active_organizer_access()
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select coalesce(auth.uid() = 'f6f7be77-40e0-4d56-a4cd-074516a26d53'::uuid, false)
      or exists (
        select 1
        from public.platform_subscriptions s
        where s.organizer_id = auth.uid()
          and s.status = 'active'
          and s.expires_at > now()
      );
$function$;

revoke all on function private.has_active_organizer_access() from public, anon;
grant execute on function private.has_active_organizer_access() to authenticated;

-- Block organizer-owned group changes after expiry, without deleting any data.
create or replace function private.guard_group_organizer_write()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if not private.has_active_organizer_access() then
    raise exception 'SUBSCRIPTION_REQUIRED: Trial imeisha. Lipa ada ya mwezi na subiri Admin Mkuu athibitishe.';
  end if;
  if tg_op = 'INSERT' and new.owner_id is distinct from auth.uid()
     and auth.uid() is distinct from 'f6f7be77-40e0-4d56-a4cd-074516a26d53'::uuid then
    raise exception 'Huwezi kuunda group kwa akaunti ya mtu mwingine.';
  end if;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$function$;

drop trigger if exists enforce_group_subscription_write on public.groups;
create trigger enforce_group_subscription_write
before insert or update or delete on public.groups
for each row execute function private.guard_group_organizer_write();

-- Group owners/admins may still read existing groups when expired. They may not
-- change another member's role or remove another member until reactivated.
create or replace function private.guard_group_member_admin_write()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if auth.uid() is distinct from old.user_id
     and not private.has_active_organizer_access() then
    raise exception 'SUBSCRIPTION_REQUIRED: Trial imeisha. Lipa ada ya mwezi na subiri Admin Mkuu athibitishe.';
  end if;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$function$;

drop trigger if exists enforce_group_member_admin_subscription on public.group_members;
create trigger enforce_group_member_admin_subscription
before update or delete on public.group_members
for each row execute function private.guard_group_member_admin_write();

-- Tournament creation/editing is organizer-only; public discovery and player
-- registration/payment tables are intentionally not gated here.
create or replace function private.guard_tournament_organizer_write()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if not private.has_active_organizer_access() then
    raise exception 'SUBSCRIPTION_REQUIRED: Trial imeisha. Lipa ada ya mwezi na subiri Admin Mkuu athibitishe.';
  end if;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$function$;

drop trigger if exists enforce_tournament_subscription_write on public.tournaments;
create trigger enforce_tournament_subscription_write
before insert or update or delete on public.tournaments
for each row execute function private.guard_tournament_organizer_write();

-- Protect the organizer's match/result/schedule/prize/announcement operations.
create or replace function private.guard_tournament_admin_child_write()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if not private.has_active_organizer_access() then
    raise exception 'SUBSCRIPTION_REQUIRED: Trial imeisha. Lipa ada ya mwezi na subiri Admin Mkuu athibitishe.';
  end if;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$function$;

drop trigger if exists enforce_subscription_on_tournament_matches on public.tournament_matches;
create trigger enforce_subscription_on_tournament_matches before insert or update or delete on public.tournament_matches for each row execute function private.guard_tournament_admin_child_write();
drop trigger if exists enforce_subscription_on_tournament_results on public.tournament_results;
create trigger enforce_subscription_on_tournament_results before insert or update or delete on public.tournament_results for each row execute function private.guard_tournament_admin_child_write();
drop trigger if exists enforce_subscription_on_tournament_game_results on public.tournament_game_results;
create trigger enforce_subscription_on_tournament_game_results before insert or update or delete on public.tournament_game_results for each row execute function private.guard_tournament_admin_child_write();
drop trigger if exists enforce_subscription_on_tournament_schedule on public.tournament_schedule;
create trigger enforce_subscription_on_tournament_schedule before insert or update or delete on public.tournament_schedule for each row execute function private.guard_tournament_admin_child_write();
drop trigger if exists enforce_subscription_on_tournament_prizes on public.tournament_prizes;
create trigger enforce_subscription_on_tournament_prizes before insert or update or delete on public.tournament_prizes for each row execute function private.guard_tournament_admin_child_write();
drop trigger if exists enforce_subscription_on_tournament_announcements on public.tournament_announcements;
create trigger enforce_subscription_on_tournament_announcements before insert or update or delete on public.tournament_announcements for each row execute function private.guard_tournament_admin_child_write();
drop trigger if exists enforce_subscription_on_tournament_financial_entries on public.tournament_financial_entries;
create trigger enforce_subscription_on_tournament_financial_entries before insert or update or delete on public.tournament_financial_entries for each row execute function private.guard_tournament_admin_child_write();

-- A successful manual payment approval activates the account immediately for
-- one month from approval time (or from the existing paid expiry, if later).
create or replace function private.approve_platform_subscription_payment(
  p_payment_id uuid,
  p_approve boolean,
  p_admin_note text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_admin_id uuid := auth.uid();
  v_payment public.platform_subscription_payments%rowtype;
  v_start timestamptz;
  v_end timestamptz;
begin
  if v_admin_id is distinct from 'f6f7be77-40e0-4d56-a4cd-074516a26d53'::uuid then
    raise exception 'Only Admin Mkuu can review subscription payments';
  end if;

  select * into v_payment
  from public.platform_subscription_payments
  where id = p_payment_id
  for update;

  if not found then raise exception 'Subscription payment not found'; end if;
  if v_payment.status <> 'pending' then
    raise exception 'This payment has already been reviewed';
  end if;

  if p_approve then
    select greatest(now(), coalesce(s.expires_at, now()))
      into v_start
    from (select 1) seed
    left join public.platform_subscriptions s
      on s.organizer_id = v_payment.organizer_id;
    v_end := v_start + interval '1 month';

    insert into public.platform_subscriptions
      (organizer_id, plan_code, status, starts_at, expires_at, updated_at, is_trial)
    values
      (v_payment.organizer_id, v_payment.plan_code, 'active', v_start, v_end, now(), false)
    on conflict (organizer_id) do update
      set plan_code = excluded.plan_code,
          status = 'active',
          starts_at = excluded.starts_at,
          expires_at = excluded.expires_at,
          is_trial = false,
          updated_at = now();

    update public.platform_subscription_payments
    set status = 'approved',
        verified_by = v_admin_id,
        verified_at = now(),
        period_starts_at = v_start,
        period_ends_at = v_end,
        admin_note = p_admin_note
    where id = p_payment_id;
  else
    update public.platform_subscription_payments
    set status = 'rejected',
        verified_by = v_admin_id,
        verified_at = now(),
        admin_note = p_admin_note
    where id = p_payment_id;
  end if;
end;
$function$;

-- Active trial OR paid subscription permits group creation without a legacy
-- access code. Expired/no-subscription accounts must pay and be approved first.
create or replace function public.create_group(p_name text, p_description text, p_access_code text)
returns table(group_id uuid, invite_code text)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user uuid := auth.uid();
  v_admin constant uuid := 'f6f7be77-40e0-4d56-a4cd-074516a26d53'::uuid;
  v_hash bytea;
  v_code_id uuid;
  v_code_plan text;
  v_payment_id uuid;
  v_group_id uuid;
  v_invite text;
  v_start timestamptz;
  v_end timestamptz;
begin
  if private.is_current_user_banned() then
    raise exception 'ACCOUNT BANNED: access is blocked';
  end if;
  if v_user is null then raise exception 'Ingia kwanza.'; end if;
  if char_length(trim(coalesce(p_name,''))) < 3 or char_length(trim(p_name)) > 60 then
    raise exception 'Jina la group liwe herufi 3 hadi 60.';
  end if;

  if v_user <> v_admin and not private.has_active_organizer_access() then
    if coalesce(trim(p_access_code),'') = '' then
      raise exception 'SUBSCRIPTION_REQUIRED: Trial imeisha. Lipa ada ya mwezi na subiri Admin Mkuu athibitishe.';
    end if;

    v_hash := extensions.digest(upper(trim(p_access_code)), 'sha256');
    select c.id, c.plan_code, c.payment_id
      into v_code_id, v_code_plan, v_payment_id
    from private.platform_access_codes c
    where c.code_hash = v_hash
      and (c.generated_for = v_user
           or (c.generated_for is null and c.created_by = v_admin))
      and c.redeemed_at is null
      and c.expires_at > now()
    for update;

    if v_code_id is null then
      raise exception 'Access code is invalid, expired, or already used.';
    end if;
  end if;

  insert into public.groups(name, description, owner_id)
  values(trim(p_name), left(coalesce(p_description,''),500), v_user)
  returning id, groups.invite_code into v_group_id, v_invite;

  insert into public.group_members(group_id,user_id,role)
  values(v_group_id,v_user,'owner');

  if v_code_id is not null then
    update private.platform_access_codes
    set redeemed_at = now(),
        redeemed_user_id = v_user,
        generated_for = coalesce(generated_for, v_user)
    where id = v_code_id and redeemed_at is null;

    if not found then
      raise exception 'The access code has already been used.';
    end if;

    select greatest(now(), coalesce(s.expires_at, now()))
      into v_start
    from (select 1) seed
    left join public.platform_subscriptions s on s.organizer_id = v_user;
    v_end := v_start + interval '1 month';

    insert into public.platform_subscriptions
      (organizer_id, plan_code, status, starts_at, expires_at, updated_at, is_trial)
    values (v_user, v_code_plan, 'active', v_start, v_end, now(), false)
    on conflict (organizer_id) do update
      set plan_code = excluded.plan_code,
          status = 'active',
          starts_at = excluded.starts_at,
          expires_at = excluded.expires_at,
          is_trial = false,
          updated_at = now();

    if v_payment_id is not null then
      update public.platform_subscription_payments
      set period_starts_at = v_start,
          period_ends_at = v_end
      where id = v_payment_id
        and organizer_id = v_user
        and status = 'approved';
    end if;
  end if;

  return query select v_group_id, v_invite;
end;
$function$;

revoke all on function private.approve_platform_subscription_payment(uuid, boolean, text) from public, anon;
grant execute on function private.approve_platform_subscription_payment(uuid, boolean, text) to authenticated;
