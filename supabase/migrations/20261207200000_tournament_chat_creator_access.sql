drop policy if exists "Participants and group admins read tournament chat" on public.tournament_chat_messages;
drop policy if exists "Participants send tournament chat" on public.tournament_chat_messages;
drop policy if exists "Group admins delete tournament chat" on public.tournament_chat_messages;

create policy "Tournament members and admins read chat"
on public.tournament_chat_messages
for select to authenticated
using (
  exists (
    select 1 from public.tournaments t
    where t.id = tournament_chat_messages.tournament_id
      and t.created_by = (select auth.uid())
  )
  or is_group_admin((
    select t.group_id from public.tournaments t
    where t.id = tournament_chat_messages.tournament_id
  ))
  or exists (
    select 1 from public.tournament_registrations r
    where r.tournament_id = tournament_chat_messages.tournament_id
      and r.player_id = (select auth.uid())
  )
);

create policy "Tournament members and admins send chat"
on public.tournament_chat_messages
for insert to authenticated
with check (
  sender_id = (select auth.uid())
  and (
    exists (
      select 1 from public.tournaments t
      where t.id = tournament_chat_messages.tournament_id
        and t.created_by = (select auth.uid())
    )
    or is_group_admin((
      select t.group_id from public.tournaments t
      where t.id = tournament_chat_messages.tournament_id
    ))
    or exists (
      select 1 from public.tournament_registrations r
      where r.tournament_id = tournament_chat_messages.tournament_id
        and r.player_id = (select auth.uid())
    )
  )
);

create policy "Tournament creators and group admins delete chat"
on public.tournament_chat_messages
for delete to authenticated
using (
  exists (
    select 1 from public.tournaments t
    where t.id = tournament_chat_messages.tournament_id
      and t.created_by = (select auth.uid())
  )
  or is_group_admin((
    select t.group_id from public.tournaments t
    where t.id = tournament_chat_messages.tournament_id
  ))
);
