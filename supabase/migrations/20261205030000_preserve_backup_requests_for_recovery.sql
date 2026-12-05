alter table public.backup_export_requests
  drop constraint if exists backup_export_requests_group_id_fkey,
  drop constraint if exists backup_export_requests_tournament_id_fkey;
alter table public.backup_export_requests
  add constraint backup_export_requests_group_id_fkey
    foreign key (group_id) references public.groups(id) on delete set null,
  add constraint backup_export_requests_tournament_id_fkey
    foreign key (tournament_id) references public.tournaments(id) on delete set null;
alter table public.backup_export_requests
  add column if not exists restored_at timestamptz,
  add column if not exists restore_count integer not null default 0;
