-- Keep the official Master Admin exempt from organizer subscription gates.
-- Existing subscriptions and tournament data are untouched.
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
