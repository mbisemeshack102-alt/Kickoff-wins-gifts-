-- Grant the existing pre-trial account its first seven-day trial.
-- Keep the already-approved monthly payment and its unused access code intact.
-- The paid month starts when the access code is redeemed; create_group()
-- advances from the current subscription expiry.
update public.platform_subscriptions
set plan_code = 'starter',
    status = 'active',
    starts_at = now(),
    expires_at = now() + interval '7 days',
    is_trial = true,
    updated_at = now()
where organizer_id = '2f749424-d2c8-4d22-83ce-c1b4222bd7ad'::uuid
  and status = 'inactive'
  and is_trial = false
  and exists (
    select 1
    from public.platform_subscription_payments p
    where p.organizer_id = '2f749424-d2c8-4d22-83ce-c1b4222bd7ad'::uuid
      and p.status = 'approved'
  )
  and exists (
    select 1
    from private.platform_access_codes c
    where c.generated_for = '2f749424-d2c8-4d22-83ce-c1b4222bd7ad'::uuid
      and c.redeemed_at is null
      and c.expires_at > now()
  );
