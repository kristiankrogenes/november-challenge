-- November 80: run the whole file once in Supabase → SQL Editor → New query → Run.

create table if not exists public.runs (
  id         uuid primary key default gen_random_uuid(),
  runner     text not null check (runner in ('Kristian', 'Peder', 'Erik', 'Lars', 'Jesper', 'Carl', 'Harald', 'Daniel')),
  km         numeric(5, 2) not null check (km > 0 and km <= 100),
  date       date not null check (date between '2026-11-01' and '2026-11-30'),
  note       text check (char_length(note) <= 80),
  created_at timestamptz not null default now()
);

-- "create table if not exists" leaves an existing table alone, so refresh the allowed names explicitly.
alter table public.runs drop constraint if exists runs_runner_check;
alter table public.runs add constraint runs_runner_check
  check (runner in ('Kristian', 'Peder', 'Erik', 'Lars', 'Jesper', 'Carl', 'Harald', 'Daniel'));

-- Optional photo per run: the file name of a JPEG in the "run-photos" storage bucket.
alter table public.runs add column if not exists photo_path text;
alter table public.runs drop constraint if exists runs_photo_path_check;
alter table public.runs add constraint runs_photo_path_check
  check (photo_path ~ '^[A-Za-z0-9-]{1,64}\.jpg$');

-- Anyone with the page link can read, add and delete runs (no login).
alter table public.runs enable row level security;

drop policy if exists "read runs"   on public.runs;
drop policy if exists "add runs"    on public.runs;
drop policy if exists "delete runs" on public.runs;

create policy "read runs"   on public.runs for select to anon using (true);
create policy "add runs"    on public.runs for insert to anon with check (true);
create policy "delete runs" on public.runs for delete to anon using (true);

grant select, insert, delete on public.runs to anon;

-- Live updates on the page when someone else logs a run.
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'runs'
  ) then
    alter publication supabase_realtime add table public.runs;
  end if;
end $$;

-- Run photos: a public bucket (anyone with the page link can view, add and delete photos, no login).
-- The page shrinks photos to JPEGs of about 200 KB before uploading; 5 MB is just a safety cap.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('run-photos', 'run-photos', true, 5242880, array['image/jpeg'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "read run photos"   on storage.objects;
drop policy if exists "add run photos"    on storage.objects;
drop policy if exists "delete run photos" on storage.objects;

create policy "read run photos"   on storage.objects for select to anon using (bucket_id = 'run-photos');
create policy "add run photos"    on storage.objects for insert to anon with check (bucket_id = 'run-photos');
create policy "delete run photos" on storage.objects for delete to anon using (bucket_id = 'run-photos');
