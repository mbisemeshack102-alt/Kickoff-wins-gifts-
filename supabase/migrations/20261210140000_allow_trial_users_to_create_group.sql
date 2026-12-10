-- Permit group creation without a one-time access code only while the account's
-- automatically granted seven-day organizer trial is still active.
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
  v_trial_active boolean := false;
begin
  if private.is_current_user_banned() then
    raise exception 'ACCOUNT BANNED: access is blocked';
  end if;
  if v_user is null then raise exception 'Ingia kwanza.'; end if;
  if char_length(trim(coalesce(p_name,''))) < 3 or char_length(trim(p_name)) > 60 then
    raise exception 'Jina la group liwe herufi 3 hadi 60.';
  end if;

  select exists (
    select 1 from public.platform_subscriptions s
    where s.organizer_id = v_user
      and s.status = 'active'
      and s.is_trial = true
      and s.expires_at > now()
  ) into v_trial_active;

  -- A valid seven-day trial bypasses the one-time code. After expiry, the
  -- existing paid access-code flow applies again. Master Admin remains exempt.
  if v_user <> v_admin and not v_trial_active then
    if coalesce(trim(p_access_code),'') = '' then
      raise exception 'Special Activation Code inahitajika.';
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
