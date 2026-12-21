-- Add creator-community categories and category-aware feed pagination.
alter table public.community_posts
  add column if not exists category text not null default 'general';

alter table public.community_posts
  drop constraint if exists community_posts_category_check;
alter table public.community_posts
  add constraint community_posts_category_check
  check (category in ('general','wins','workflows','qa','announcement'));

update public.community_posts
set category='announcement'
where post_type='announcement' and category='general';

create index if not exists community_posts_category_created_at_idx
  on public.community_posts (category, created_at desc, id desc);

create or replace function public.community_feed_page(
  p_limit integer default 12,
  p_offset integer default 0,
  p_post_type text default null,
  p_category text default null
)
returns setof jsonb
language sql
stable
security invoker
set search_path = public
as $$
  select jsonb_build_object(
    'id', p.id,
    'author_id', p.author_id,
    'body', p.body,
    'post_type', p.post_type,
    'category', p.category,
    'created_at', p.created_at,
    'profiles', jsonb_build_object('full_name', author.full_name, 'role', author.role),
    'comment_count', (select count(*) from public.community_comments c where c.post_id = p.id),
    'like_count', (select count(*) from public.community_likes l where l.post_id = p.id),
    'liked_by_me', exists (
      select 1 from public.community_likes mine
      where mine.post_id = p.id and mine.user_id = auth.uid()
    ),
    'recent_comments', coalesce((
      select jsonb_agg(
        jsonb_build_object(
          'id', recent.id,
          'author_id', recent.author_id,
          'body', recent.body,
          'created_at', recent.created_at,
          'profiles', jsonb_build_object('full_name', commenter.full_name)
        ) order by recent.created_at desc, recent.id desc
      )
      from (
        select c.id, c.author_id, c.body, c.created_at
        from public.community_comments c
        where c.post_id = p.id
        order by c.created_at desc, c.id desc
        limit 2
      ) recent
      left join public.profiles commenter on commenter.id = recent.author_id
    ), '[]'::jsonb)
  )
  from public.community_posts p
  left join public.profiles author on author.id = p.author_id
  where (p_post_type is null or p.post_type = p_post_type)
    and (p_category is null or p.category = p_category)
  order by p.created_at desc, p.id desc
  limit greatest(1, least(coalesce(p_limit, 12), 30))
  offset greatest(coalesce(p_offset, 0), 0);
$$;

grant execute on function public.community_feed_page(integer, integer, text, text) to authenticated;
