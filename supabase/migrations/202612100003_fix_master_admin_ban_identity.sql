create or replace function private.admin_set_account_ban(
  p_user_id uuid,
  p_ban boolean,
  p_reason text default null,
  p_days integer default 0
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_admin uuid := auth.uid();
begin
  if v_admin is distinct from '2f749424-d2c8-4d22-83ce-c1b4222bd7ad'::uuid then
    raise exception 'Only Admin Mkuu can manage account bans';
  end if;
  if p_user_id is null or p_user_id = v_admin then
    raise exception 'Invalid account selected';
  end if;
  if p_ban and (coalesce(length(trim(p_reason)),0) < 5 or p_days < 0 or p_days > 3650) then
    raise exception 'A clear reason and valid ban duration are required';
  end if;
  insert into public.account_security(user_id,is_banned,ban_reason,ban_until,updated_by,updated_at)
  values (
    p_user_id, p_ban,
    case when p_ban then trim(p_reason) else null end,
    case when p_ban and p_days > 0 then now() + make_interval(days => p_days) else null end,
    v_admin, now()
  )
  on conflict (user_id) do update set
    is_banned = excluded.is_banned,
    ban_reason = excluded.ban_reason,
    ban_until = excluded.ban_until,
    updated_by = excluded.updated_by,
    updated_at = now();
  insert into public.account_security_audit(user_id,action,reason,ban_until,changed_by)
  values (
    p_user_id,
    case when p_ban then 'banned' else 'unbanned' end,
    case when p_ban then trim(p_reason) else 'Unbanned by Admin Mkuu' end,
    case when p_ban and p_days > 0 then now() + make_interval(days => p_days) else null end,
    v_admin
  );
end;
$function$;
