-- Private classroom media: only admins, enrolled students and published previews may read.
insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('course-private-media','course-private-media',false,1073741824,array['image/*','video/*','application/pdf','application/zip','application/vnd.openxmlformats-officedocument.wordprocessingml.document','application/vnd.openxmlformats-officedocument.presentationml.presentation'])
on conflict (id) do update set public=false,file_size_limit=1073741824,allowed_mime_types=excluded.allowed_mime_types;
drop policy if exists "Admins upload private course media" on storage.objects;
create policy "Admins upload private course media" on storage.objects for insert to authenticated
with check (bucket_id='course-private-media' and exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin'));
drop policy if exists "Admins manage private course media" on storage.objects;
create policy "Admins manage private course media" on storage.objects for all to authenticated
using (bucket_id='course-private-media' and exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin'))
with check (bucket_id='course-private-media' and exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin'));
drop policy if exists "Enrolled students read private course media" on storage.objects;
create policy "Enrolled students read private course media" on storage.objects for select to authenticated
using (bucket_id='course-private-media' and exists(select 1 from public.enrollments e where e.user_id=(select auth.uid()) and e.status='active' and (storage.foldername(objects.name))[1]=e.course_id::text));
drop policy if exists "Published previews read private course media" on storage.objects;
create policy "Published previews read private course media" on storage.objects for select to authenticated
using (
 (bucket_id='course-private-media' and exists(select 1 from public.courses c where c.is_published=true and c.intro_video_url='private://'||objects.name))
 or (bucket_id='course-private-media' and exists(select 1 from public.lessons l join public.course_modules m on m.id=l.module_id join public.courses c on c.id=m.course_id where c.is_published=true and l.is_preview=true and ('private://'||objects.name)=l.video_url))
 or (bucket_id='course-private-media' and exists(select 1 from public.lessons l join public.course_modules m on m.id=l.module_id join public.courses c on c.id=m.course_id where c.is_published=true and l.is_preview=true and ('private://'||objects.name)=l.resource_url))
);
