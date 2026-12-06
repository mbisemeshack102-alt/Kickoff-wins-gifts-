-- Allow the creator of a tournament to see its participant registrations.
drop policy if exists "Tournament creators view registrations" on public.tournament_registrations;
create policy "Tournament creators view registrations"
on public.tournament_registrations
for select to authenticated
using (
  exists (
    select 1 from public.tournaments t
    where t.id = tournament_registrations.tournament_id
      and t.created_by = (select auth.uid())
  )
);