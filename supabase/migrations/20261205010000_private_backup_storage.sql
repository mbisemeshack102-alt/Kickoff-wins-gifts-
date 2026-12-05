-- Private storage for authenticated backup exports.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('private-backups', 'private-backups', false, 52428800, array['application/json'])
on conflict (id) do update set public = false, file_size_limit = 52428800,
  allowed_mime_types = array['application/json'];

alter table public.backup_export_requests
  add column if not exists download_count integer not null default 0;

create index if not exists backup_export_requests_expiry_idx
  on public.backup_export_requests(expires_at) where status = 'ready';
