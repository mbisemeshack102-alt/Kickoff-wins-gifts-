alter table public.platform_subscriptions
  add column if not exists is_trial boolean not null default false;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = 'public'
as $function$
begin
  insert into public.profiles(id, display_name, role)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'display_name', split_part(coalesce(new.email, new.phone, 'player'), '@', 1)),
    'player'
  )
  on conflict (id) do nothing;

  -- A new account receives one seven-day organizer trial.
  -- The unique organizer_id constraint prevents a second trial for the same account.
  insert into public.platform_subscriptions (
    organizer_id, plan_code, status, starts_at, expires_at, is_trial
  )
  values (
    new.id, 'starter', 'active', now(), now() + interval '7 days', true
  )
  on conflict (organizer_id) do nothing;

  return new;
end;
$function$;

revoke all on function public.handle_new_user() from public, anon, authenticated;
