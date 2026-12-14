create table if not exists public.digital_products (
 id uuid primary key default gen_random_uuid(), title text not null, slug text not null unique,
 category text not null, description text not null default '', preview_url text not null default '',
 price numeric(12,2) not null default 0 check(price >= 0), currency text not null default 'USD',
 drive_file_id text not null default '', delivery_path text not null default '',
 customization_tutorial_url text not null default '', creator_id uuid references public.profiles(id),
 is_published boolean not null default false, created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index if not exists digital_products_published_idx on public.digital_products(is_published,category);
create table if not exists public.digital_product_orders (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
 product_id uuid not null references public.digital_products(id),
 status text not null default 'pending' check(status in ('pending','paid','refunded','cancelled')),
 amount_paid numeric(12,2) not null default 0, currency text not null default 'USD',
 stripe_checkout_session_id text unique, purchased_at timestamptz, created_at timestamptz not null default now()
);
create index if not exists digital_product_orders_user_idx on public.digital_product_orders(user_id,status);
create table if not exists public.creator_applications (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
 display_name text not null, creator_type text not null check(creator_type in ('instructor','seller','both')),
 portfolio_url text not null default '', proposal text not null default '',
 status text not null default 'pending' check(status in ('pending','approved','rejected')),
 reviewed_at timestamptz, reviewed_by uuid references public.profiles(id), created_at timestamptz not null default now(), unique(user_id)
);
create table if not exists public.creator_profiles (
 user_id uuid primary key references auth.users(id) on delete cascade, display_name text not null,
 bio text not null default '', approved_by uuid not null references public.profiles(id),
 approved_at timestamptz not null default now(), is_active boolean not null default true
);
create table if not exists public.academy_settings (key text primary key,value jsonb not null default '{}'::jsonb,updated_at timestamptz not null default now());
insert into public.academy_settings(key,value) values ('creator_marketplace_enabled','false'::jsonb),('creator_applications_enabled','false'::jsonb) on conflict(key) do nothing;
alter table public.digital_products enable row level security;
alter table public.digital_product_orders enable row level security;
alter table public.creator_applications enable row level security;
alter table public.creator_profiles enable row level security;
alter table public.academy_settings enable row level security;
create policy "published digital products public" on public.digital_products for select to anon,authenticated using(is_published=true or (select private.is_admin()));
create policy "admins manage digital products" on public.digital_products for all to authenticated using((select private.is_admin())) with check((select private.is_admin()));
create policy "buyers read own digital orders" on public.digital_product_orders for select to authenticated using(user_id=(select auth.uid()) or (select private.is_admin()));
create policy "users submit own creator application" on public.creator_applications for insert to authenticated with check(user_id=(select auth.uid()) and status='pending');
create policy "users read own creator application" on public.creator_applications for select to authenticated using(user_id=(select auth.uid()) or (select private.is_admin()));
create policy "admins review creator applications" on public.creator_applications for update to authenticated using((select private.is_admin())) with check((select private.is_admin()));
create policy "admins manage creator profiles" on public.creator_profiles for all to authenticated using((select private.is_admin())) with check((select private.is_admin()));
create policy "admins manage academy settings" on public.academy_settings for all to authenticated using((select private.is_admin())) with check((select private.is_admin()));
grant select on public.digital_products to anon,authenticated;
grant select on public.digital_product_orders,public.creator_applications to authenticated;
grant insert,update on public.creator_applications to authenticated;
grant select,insert,update,delete on public.digital_products,public.creator_profiles,public.academy_settings to authenticated;
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('digital-deliveries','digital-deliveries',false,524288000,array['application/zip','application/pdf','video/mp4','image/png','image/jpeg','image/webp']) on conflict(id) do nothing;
create policy "digital product admins upload" on storage.objects for insert to authenticated with check(bucket_id='digital-deliveries' and (select private.is_admin()));
create policy "digital product admins update" on storage.objects for update to authenticated using(bucket_id='digital-deliveries' and (select private.is_admin())) with check(bucket_id='digital-deliveries' and (select private.is_admin()));
create policy "paid buyers download purchased files" on storage.objects for select to authenticated using(bucket_id='digital-deliveries' and exists(select 1 from public.digital_product_orders o join public.digital_products p on p.id=o.product_id where o.user_id=(select auth.uid()) and o.status='paid' and p.delivery_path=name));
insert into public.courses(title,slug,subtitle,description,category,level,duration,language,price,currency,is_free,is_published,featured)
values('AI Digital Content Creation Masterclass','ai-digital-content-creation-masterclass','Learn to create, customize and monetize AI-powered digital content.','A practical, growing masterclass covering the complete process of creating, animating, editing, customizing and selling AI-generated digital content. Topics include animated characters, motivational reels, short storytelling, motion graphics, faith-based and seasonal content, greeting cards, cinematic videos, business adverts, sound design, final editing, branding and customization. New modules will be added over time and included with lifetime access.','AI Digital Content Creation','All levels','Lifetime access','English',39,'USD',false,true,true)
on conflict(slug) do update set title=excluded.title,subtitle=excluded.subtitle,description=excluded.description,price=39,currency='USD',is_published=true,featured=true;