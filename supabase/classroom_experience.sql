-- CyAzor AI Academy classroom enhancements
alter table public.courses add column if not exists intro_video_url text;
alter table public.courses add column if not exists learning_objectives text;
alter table public.lessons add column if not exists is_preview boolean not null default false;
create table if not exists public.course_prompts (
  id uuid primary key default gen_random_uuid(),
  course_id uuid not null references public.courses(id) on delete cascade,
  title text not null,
  description text not null default '',
  prompt text not null,
  position integer not null default 0,
  is_preview boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.course_prompts enable row level security;
grant select, insert, update, delete on public.course_prompts to authenticated;
drop policy if exists "Admins manage course prompts" on public.course_prompts;
create policy "Admins manage course prompts" on public.course_prompts for all to authenticated
using (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role = 'admin'))
with check (exists (select 1 from public.profiles p where p.id = (select auth.uid()) and p.role = 'admin'));
drop policy if exists "Students read prompts for accessible courses" on public.course_prompts;
create policy "Students read prompts for accessible courses" on public.course_prompts for select to authenticated
using (exists (
  select 1 from public.courses c
  where c.id = course_prompts.course_id and c.is_published = true
  and (c.is_free = true or coalesce(c.price,0) = 0 or exists (
    select 1 from public.enrollments e where e.course_id = c.id and e.user_id = (select auth.uid()) and e.status = 'active'
  ))
));
