-- Allow tournament creators and group admins to review and manually verify payment requests.
-- Manual approval is deliberately limited to pending/processing -> paid.
-- Payment provider webhooks remain the only path for automatic settlement.

drop policy if exists "Users view own payment intents" on public.payment_intents;
create policy "Users and tournament admins view payment intents"
on public.payment_intents
for select to authenticated
using (
  user_id = (select auth.uid())
  or exists (
    select 1 from public.tournaments t
    where t.id = payment_intents.tournament_id
      and (
        t.created_by = (select auth.uid())
        or public.is_group_admin(t.group_id)
      )
  )
);

drop policy if exists "Tournament admins verify pending payments" on public.payment_intents;
create policy "Tournament admins verify pending payments"
on public.payment_intents
for update to authenticated
using (
  status in ('pending', 'processing')
  and exists (
    select 1 from public.tournaments t
    where t.id = payment_intents.tournament_id
      and (
        t.created_by = (select auth.uid())
        or public.is_group_admin(t.group_id)
      )
  )
)
with check (
  status = 'paid'
  and provider_status = 'admin_verified'
  and exists (
    select 1 from public.tournaments t
    where t.id = payment_intents.tournament_id
      and (
        t.created_by = (select auth.uid())
        or public.is_group_admin(t.group_id)
      )
  )
);

-- Remove any broad table-level UPDATE grant before granting only the three
-- fields needed by the admin approval action.
revoke update on public.payment_intents from authenticated;
grant update (status, provider_status, updated_at)
on public.payment_intents to authenticated;
