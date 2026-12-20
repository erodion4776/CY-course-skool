-- CyAzor AI Academy community foundation
create table if not exists public.community_posts (
 id uuid primary key default gen_random_uuid(),
 author_id uuid not null references public.profiles(id) on delete cascade,
 body text not null check (char_length(trim(body)) between 1 and 5000),
 post_type text not null default 'discussion' check (post_type in ('discussion','announcement')),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create table if not exists public.community_comments (
 id uuid primary key default gen_random_uuid(),
 post_id uuid not null references public.community_posts(id) on delete cascade,
 author_id uuid not null references public.profiles(id) on delete cascade,
 body text not null check (char_length(trim(body)) between 1 and 2000),
 created_at timestamptz not null default now()
);
create table if not exists public.community_likes (
 id uuid primary key default gen_random_uuid(),
 post_id uuid not null references public.community_posts(id) on delete cascade,
 user_id uuid not null references public.profiles(id) on delete cascade,
 created_at timestamptz not null default now(),
 unique(post_id,user_id)
);
create index if not exists community_posts_created_idx on public.community_posts(created_at desc);
create index if not exists community_comments_post_idx on public.community_comments(post_id,created_at);
create index if not exists community_likes_post_idx on public.community_likes(post_id);
alter table public.community_posts enable row level security;
alter table public.community_comments enable row level security;
alter table public.community_likes enable row level security;
-- Authenticated academy members can see community profiles so names can be shown beside posts.
drop policy if exists "community members read profiles" on public.profiles;
create policy "community members read profiles" on public.profiles for select to authenticated using(true);
create policy "authenticated read community posts" on public.community_posts for select to authenticated using(true);
create policy "members create own discussions" on public.community_posts for insert to authenticated with check(author_id=(select auth.uid()) and post_type='discussion');
create policy "admins create announcements" on public.community_posts for insert to authenticated with check(author_id=(select auth.uid()) and post_type='announcement' and (select private.is_admin()));
create policy "authors or admins delete posts" on public.community_posts for delete to authenticated using(author_id=(select auth.uid()) or (select private.is_admin()));
create policy "authenticated read comments" on public.community_comments for select to authenticated using(true);
create policy "members create own comments" on public.community_comments for insert to authenticated with check(author_id=(select auth.uid()));
create policy "authors or admins delete comments" on public.community_comments for delete to authenticated using(author_id=(select auth.uid()) or (select private.is_admin()));
create policy "authenticated read likes" on public.community_likes for select to authenticated using(true);
create policy "members like as themselves" on public.community_likes for insert to authenticated with check(user_id=(select auth.uid()));
create policy "members remove own likes" on public.community_likes for delete to authenticated using(user_id=(select auth.uid()));
grant select on public.community_posts,public.community_comments,public.community_likes to authenticated;
grant insert,delete on public.community_posts,public.community_comments,public.community_likes to authenticated;
