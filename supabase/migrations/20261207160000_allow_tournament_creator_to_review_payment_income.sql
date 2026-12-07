drop policy if exists "Players and group admins view payment records" on public.tournament_payments;
create policy "Players and tournament admins view payment records"
on public.tournament_payments for select to authenticated
using (
  user_id = (select auth.uid())
  or exists (
    select 1 from public.tournaments t
    where t.id = tournament_payments.tournament_id
      and (t.created_by = (select auth.uid()) or public.is_group_admin(t.group_id))
  )
);
