-- Live Chat message retention and sender/admin deletion.
-- Existing messages receive the tournament's current retention window.
alter table public.tournaments
  add column if not exists chat_message_retention_minutes integer not null default 1440
  check (chat_message_retention_minutes between 1 and 10080);

alter table public.tournament_chat_messages
  add column if not exists expires_at timestamptz;

create or replace function public.set_tournament_chat_message_expiry()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  retention_minutes integer;
begin
  select t.chat_message_retention_minutes into retention_minutes
  from public.tournaments t where t.id = new.tournament_id;

  new.expires_at := coalesce(new.created_at, now())
    + make_interval(mins => coalesce(retention_minutes, 1440));
  return new;
end;
$$;

drop trigger if exists tournament_chat_message_expiry on public.tournament_chat_messages;
create trigger tournament_chat_message_expiry
before insert on public.tournament_chat_messages
for each row execute function public.set_tournament_chat_message_expiry();

update public.tournament_chat_messages m
set expires_at = m.created_at + make_interval(mins => t.chat_message_retention_minutes)
from public.tournaments t
where t.id = m.tournament_id and m.expires_at is null;

drop policy if exists "Tournament members and admins read chat" on public.tournament_chat_messages;
create policy "Tournament members and admins read unexpired chat"
on public.tournament_chat_messages for select to authenticated
using (
  expires_at > now()
  and (
    exists (select 1 from public.tournaments t
      where t.id = tournament_chat_messages.tournament_id
      and t.created_by = (select auth.uid()))
    or public.is_group_admin((select t.group_id from public.tournaments t
      where t.id = tournament_chat_messages.tournament_id))
    or exists (select 1 from public.tournament_registrations r
      where r.tournament_id = tournament_chat_messages.tournament_id
      and r.player_id = (select auth.uid()))
  )
);

drop policy if exists "Tournament creators and group admins delete chat" on public.tournament_chat_messages;
create policy "Senders and tournament admins delete chat"
on public.tournament_chat_messages for delete to authenticated
using (
  sender_id = (select auth.uid())
  or exists (select 1 from public.tournaments t
    where t.id = tournament_chat_messages.tournament_id
    and t.created_by = (select auth.uid()))
  or public.is_group_admin((select t.group_id from public.tournaments t
    where t.id = tournament_chat_messages.tournament_id))
);

grant select, insert, delete on public.tournament_chat_messages to authenticated;
grant update on public.tournaments to authenticated;
