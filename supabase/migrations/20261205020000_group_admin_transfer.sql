-- Group-scoped administration and safe ownership transfer.
create or replace function public.set_group_admin(
  p_group_id uuid,
  p_user_id uuid,
  p_make_admin boolean
) returns void
language plpgsql
security definer
set search_path = pg_catalog, public, auth
as $$
declare
  v_owner uuid;
  v_role text;
begin
  if auth.uid() is null then raise exception 'Ingia kwanza.'; end if;
  select owner_id into v_owner
    from public.groups where id = p_group_id for update;
  if v_owner is null then raise exception 'Group halijapatikana.'; end if;
  if v_owner <> auth.uid() then
    raise exception 'Owner pekee ndiye anayeweza kusimamia Admin wa group hili.';
  end if;
  select role into v_role from public.group_members
   where group_id = p_group_id and user_id = p_user_id for update;
  if v_role is null then raise exception 'Mwanachama hajapatikana.'; end if;
  if p_user_id = v_owner then raise exception 'Owner hawezi kubadilishwa hapa.'; end if;
  update public.group_members
     set role = case when p_make_admin then 'admin' else 'player' end
   where group_id = p_group_id and user_id = p_user_id;
end;
$$;

create or replace function public.transfer_group_ownership(
  p_group_id uuid,
  p_new_owner_id uuid
) returns void
language plpgsql
security definer
set search_path = pg_catalog, public, auth
as $$
declare
  v_old_owner uuid;
  v_new_role text;
begin
  if auth.uid() is null then raise exception 'Ingia kwanza.'; end if;
  if p_new_owner_id = auth.uid() then raise exception 'Chagua mwanachama mwingine.'; end if;
  select owner_id into v_old_owner
    from public.groups where id = p_group_id for update;
  if v_old_owner is null then raise exception 'Group halijapatikana.'; end if;
  if v_old_owner <> auth.uid() then
    raise exception 'Owner wa sasa pekee ndiye anayeweza kuhamisha umiliki.';
  end if;
  select role into v_new_role from public.group_members
   where group_id = p_group_id and user_id = p_new_owner_id for update;
  if v_new_role is null then raise exception 'Mmiliki mpya lazima awe mwanachama wa group.';
  end if;
  update public.groups set owner_id = p_new_owner_id where id = p_group_id;
  update public.group_members
     set role = case
       when user_id = p_new_owner_id then 'owner'
       when user_id = v_old_owner then 'admin'
       else role
     end
   where group_id = p_group_id
     and user_id in (p_new_owner_id, v_old_owner);
end;
$$;

revoke all on function public.set_group_admin(uuid, uuid, boolean) from public, anon;
revoke all on function public.transfer_group_ownership(uuid, uuid) from public, anon;
grant execute on function public.set_group_admin(uuid, uuid, boolean) to authenticated;
grant execute on function public.transfer_group_ownership(uuid, uuid) to authenticated;
