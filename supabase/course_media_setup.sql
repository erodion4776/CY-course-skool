-- Run once in the CyAzor AI Academy Supabase SQL Editor.
-- Creates a public delivery bucket for course covers and lesson assets.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'course-media',
  'course-media',
  true,
  1073741824,
  array[
    'image/*',
    'video/*',
    'application/pdf',
    'application/zip',
    'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document'
  ]
)
on conflict (id) do update
set public = true,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

do $$
begin
  if not exists (select 1 from pg_policies where schemaname='storage' and tablename='objects' and policyname='Public course media downloads') then
    create policy "Public course media downloads"
      on storage.objects for select to anon, authenticated
      using (bucket_id = 'course-media');
  end if;
  if not exists (select 1 from pg_policies where schemaname='storage' and tablename='objects' and policyname='Admins upload course media') then
    create policy "Admins upload course media"
      on storage.objects for insert to authenticated
      with check (
        bucket_id = 'course-media'
        and exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role = 'admin')
      );
  end if;
  if not exists (select 1 from pg_policies where schemaname='storage' and tablename='objects' and policyname='Admins update course media') then
    create policy "Admins update course media"
      on storage.objects for update to authenticated
      using (
        bucket_id = 'course-media'
        and exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role = 'admin')
      )
      with check (
        bucket_id = 'course-media'
        and exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role = 'admin')
      );
  end if;
  if not exists (select 1 from pg_policies where schemaname='storage' and tablename='objects' and policyname='Admins delete course media') then
    create policy "Admins delete course media"
      on storage.objects for delete to authenticated
      using (
        bucket_id = 'course-media'
        and exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role = 'admin')
      );
  end if;
end $$;
