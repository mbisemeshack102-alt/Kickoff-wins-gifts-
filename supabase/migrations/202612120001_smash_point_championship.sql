-- KICK OFF AND WINS: optional Smash Point Championship mode.
-- Safe additive migration: existing tournament and match data is not changed.
create table if not exists public.smash_point_settings (
  id uuid primary key default gen_random_uuid(),
  tournament_id uuid not null unique references public.tournaments(id) on delete cascade,
  enabled boolean not null default false,
  target_points integer not null default 135 check (target_points between 1 and 100000),
  kill_points integer not null default 1 check (kill_points between 0 and 100),
  champion_team_id uuid null references public.teams(id) on delete set null,
  champion_match_id uuid null references public.tournament_matches(id) on delete set null,
  created_by uuid not null default auth.uid() references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.smash_point_results (
  id uuid primary key default gen_random_uuid(),
  tournament_id uuid not null references public.tournaments(id) on delete cascade,
  match_id uuid not null references public.tournament_matches(id) on delete cascade,
  team_id uuid not null references public.teams(id) on delete cascade,
  kills integer not null default 0 check (kills >= 0),
  placement integer not null check (placement between 1 and 100),
  chicken_dinner boolean not null default false,
  points integer not null default 0 check (points >= 0),
  created_by uuid not null default auth.uid() references auth.users(id),
  created_at timestamptz not null default now(),
  unique(match_id, team_id)
);

create index if not exists smash_point_results_tournament_team_idx
  on public.smash_point_results(tournament_id, team_id);

alter table public.smash_point_settings enable row level security;
alter table public.smash_point_results enable row level security;

-- Public tournament members may view standings; only that tournament's
-- creator or its group owner/admin may change the mode or record scores.
drop policy if exists smash_settings_read on public.smash_point_settings;
create policy smash_settings_read on public.smash_point_settings
  for select to authenticated using (
    exists (select 1 from public.tournaments t
      where t.id = tournament_id)
  );

drop policy if exists smash_results_read on public.smash_point_results;
create policy smash_results_read on public.smash_point_results
  for select to authenticated using (
    exists (select 1 from public.tournaments t
      where t.id = tournament_id)
  );

drop policy if exists smash_settings_admin_write on public.smash_point_settings;
create policy smash_settings_admin_write on public.smash_point_settings
  for all to authenticated using (
    exists (select 1 from public.tournaments t
      where t.id = tournament_id and (
        t.created_by = auth.uid() or exists (
          select 1 from public.group_members gm
          where gm.group_id = t.group_id and gm.user_id = auth.uid()
            and gm.role in ('owner','admin')
        )
      ))
  ) with check (
    exists (select 1 from public.tournaments t
      where t.id = tournament_id and (
        t.created_by = auth.uid() or exists (
          select 1 from public.group_members gm
          where gm.group_id = t.group_id and gm.user_id = auth.uid()
            and gm.role in ('owner','admin')
        )
      ))
  );

create or replace function public.save_smash_point_result(
  p_tournament_id uuid,
  p_match_id uuid,
  p_team_id uuid,
  p_kills integer,
  p_placement integer,
  p_chicken_dinner boolean
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_group_id uuid;
  v_settings public.smash_point_settings%rowtype;
  v_points integer;
  v_total integer;
  v_champion uuid;
  v_champion_match uuid;
begin
  if auth.uid() is null then raise exception 'AUTH_REQUIRED'; end if;
  if p_kills < 0 or p_placement < 1 or p_placement > 100 then
    raise exception 'INVALID_SCORE';
  end if;

  select group_id into v_group_id from public.tournaments
    where id = p_tournament_id;
  if not found then raise exception 'TOURNAMENT_NOT_FOUND'; end if;

  if not exists (
    select 1 from public.tournaments t
    where t.id = p_tournament_id and (
      t.created_by = auth.uid() or exists (
        select 1 from public.group_members gm
        where gm.group_id = t.group_id and gm.user_id = auth.uid()
          and gm.role in ('owner','admin')
      )
    )
  ) then raise exception 'ADMIN_ONLY'; end if;

  select * into v_settings from public.smash_point_settings
    where tournament_id = p_tournament_id for update;
  if not found or not v_settings.enabled then raise exception 'SMASH_MODE_DISABLED'; end if;

  if not exists (select 1 from public.tournament_matches
      where id = p_match_id and tournament_id = p_tournament_id) then
    raise exception 'MATCH_NOT_IN_TOURNAMENT';
  end if;
  if not exists (select 1 from public.teams
      where id = p_team_id and group_id = v_group_id) then
    raise exception 'TEAM_NOT_IN_TOURNAMENT_GROUP';
  end if;

  -- Standard default Battle Royale placement scoring; administrators can
  -- adjust the kill value. Placement points: 1st=10, 2nd=6, 3rd=5,
  -- 4th=4, 5th=3, 6th=2, 7th=1, otherwise 0.
  v_points := (p_kills * v_settings.kill_points) +
    case p_placement when 1 then 10 when 2 then 6 when 3 then 5
      when 4 then 4 when 5 then 3 when 6 then 2 when 7 then 1
      else 0 end;

  insert into public.smash_point_results
    (tournament_id, match_id, team_id, kills, placement,
     chicken_dinner, points, created_by)
  values (p_tournament_id, p_match_id, p_team_id, p_kills,
     p_placement, p_chicken_dinner, v_points, auth.uid())
  on conflict (match_id, team_id) do update set
    kills = excluded.kills,
    placement = excluded.placement,
    chicken_dinner = excluded.chicken_dinner,
    points = excluded.points,
    created_by = excluded.created_by,
    created_at = now();

  select coalesce(sum(points),0) into v_total
    from public.smash_point_results
    where tournament_id = p_tournament_id and team_id = p_team_id;

  -- A team must already have reached the target BEFORE the Chicken Dinner
  -- match begins. Recalculate using earlier match numbers only, so a team
  -- cannot qualify retroactively from points earned in its winning match.
  if v_settings.champion_team_id is null then
    select r.team_id, r.match_id into v_champion, v_champion_match
      from public.smash_point_results r
      join public.tournament_matches rm on rm.id = r.match_id
      where r.tournament_id = p_tournament_id
        and r.chicken_dinner = true
        and (
          select coalesce(sum(x.points), 0)
          from public.smash_point_results x
          join public.tournament_matches xm on xm.id = x.match_id
          where x.tournament_id = p_tournament_id
            and x.team_id = r.team_id
            and xm.match_number < rm.match_number
        ) >= v_settings.target_points
      order by rm.match_number, r.created_at, r.id
      limit 1;
    if v_champion is not null then
      update public.smash_point_settings
        set champion_team_id = v_champion,
            champion_match_id = v_champion_match,
            updated_at = now()
        where tournament_id = p_tournament_id;
    end if;
  end if;

  return jsonb_build_object(
    'points_awarded', v_points,
    'team_total_points', v_total,
    'match_point_eligible', v_total >= v_settings.target_points,
    'champion_team_id', coalesce(v_settings.champion_team_id, v_champion)
  );
end;
$$;

revoke all on function public.save_smash_point_result(uuid,uuid,uuid,integer,integer,boolean) from public;
grant execute on function public.save_smash_point_result(uuid,uuid,uuid,integer,integer,boolean) to authenticated;

grant select on public.smash_point_settings, public.smash_point_results to authenticated;
grant insert, update, delete on public.smash_point_settings to authenticated;
-- Score rows are intentionally writable only through the checked RPC above.
revoke insert, update, delete on public.smash_point_results from anon, authenticated;
