-- Game links and downloadable files inside each tournament Match Room.
-- Existing tournament, player, and payment data is not modified.

create table if not exists public.match_room_game_resources (
  id uuid primary key default gen_random_uuid(),
  tournament_id uuid not null references public.tournaments(id) on delete cascade,
  game_name text not null check (length(trim(game_name)) between 2 and 80),
  title text not null check (length(trim(title)) between 2 and 160),
  resource_type text not null check (resource_type in ('link', 'file')),
  url text,
  storage_path text,
  file_name text,
  mime_type text,
  file_size bigint,
  created_by uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  constraint match_room_game_resource_payload_check check (
    (resource_type = 'link' and url is not null and storage_path is null)
    or
    (resource_type = 'file' and storage_path is not null and file_name is not null and url is null)
  )
);

create index if not exists match_room_game_resources_tournament_created_idx
  on public.match_room_game_resources(tournament_id, created_at desc);

alter table public.match_room_game_resources enable row level security;

drop policy if exists "Room participants and admins read game resources" on public.match_room_game_resources;
create policy "Room participants and admins read game resources"
on public.match_room_game_resources for select to authenticated
using (
  exists (
    select 1 from public.tournaments t
    where t.id = match_room_game_resources.tournament_id
      and (
        t.created_by = (select auth.uid())
        or (t.group_id is not null and public.is_group_admin(t.group_id))
        or (
          coalesce(t.entry_fee_tzs, 0) <= 0
          and exists (
            select 1 from public.tournament_registrations r
            where r.tournament_id = t.id and r.player_id = (select auth.uid())
          )
        )
        or exists (
          select 1 from public.tournament_access_requests a
          where a.tournament_id = t.id
            and a.player_id = (select auth.uid())
            and a.status = 'approved'
        )
      )
  )
);

drop policy if exists "Tournament admins add game resources" on public.match_room_game_resources;
create policy "Tournament admins add game resources"
on public.match_room_game_resources for insert to authenticated
with check (
  created_by = (select auth.uid())
  and exists (
    select 1 from public.tournaments t
    where t.id = match_room_game_resources.tournament_id
      and (
        t.created_by = (select auth.uid())
        or (t.group_id is not null and public.is_group_admin(t.group_id))
      )
  )
);

drop policy if exists "Tournament admins delete game resources" on public.match_room_game_resources;
create policy "Tournament admins delete game resources"
on public.match_room_game_resources for delete to authenticated
using (
  exists (
    select 1 from public.tournaments t
    where t.id = match_room_game_resources.tournament_id
      and (
        t.created_by = (select auth.uid())
        or (t.group_id is not null and public.is_group_admin(t.group_id))
      )
  )
);

grant select, insert, delete on public.match_room_game_resources to authenticated;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'match-room-games', 'match-room-games', false, 209715200,
  array[
    'application/vnd.android.package-archive', 'application/zip',
    'application/x-zip-compressed', 'application/octet-stream',
    'application/pdf', 'video/mp4'
  ]
)
on conflict (id) do update
set public = false, file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Room participants read game files" on storage.objects;
create policy "Room participants read game files"
on storage.objects for select to authenticated
using (
  bucket_id = 'match-room-games'
  and exists (
    select 1 from public.match_room_game_resources r
    join public.tournaments t on t.id = r.tournament_id
    where r.storage_path = storage.objects.name
      and (
        t.created_by = (select auth.uid())
        or (t.group_id is not null and public.is_group_admin(t.group_id))
        or (
          coalesce(t.entry_fee_tzs, 0) <= 0
          and exists (
            select 1 from public.tournament_registrations reg
            where reg.tournament_id = t.id and reg.player_id = (select auth.uid())
          )
        )
        or exists (
          select 1 from public.tournament_access_requests a
          where a.tournament_id = t.id
            and a.player_id = (select auth.uid())
            and a.status = 'approved'
        )
      )
  )
);

drop policy if exists "Tournament admins upload game files" on storage.objects;
create policy "Tournament admins upload game files"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'match-room-games'
  and exists (
    select 1 from public.tournaments t
    where t.id::text = (storage.foldername(name))[1]
      and (
        t.created_by = (select auth.uid())
        or (t.group_id is not null and public.is_group_admin(t.group_id))
      )
  )
);

drop policy if exists "Tournament admins delete game files" on storage.objects;
create policy "Tournament admins delete game files"
on storage.objects for delete to authenticated
using (
  bucket_id = 'match-room-games'
  and exists (
    select 1 from public.tournaments t
    where t.id::text = (storage.foldername(name))[1]
      and (
        t.created_by = (select auth.uid())
        or (t.group_id is not null and public.is_group_admin(t.group_id))
      )
  )
);
