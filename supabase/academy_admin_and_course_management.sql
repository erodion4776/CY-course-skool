-- CyAzor AI Academy: admin access, course recommendations and newsletter foundation.
-- Run against the CyAzor AI Academy Supabase project.

alter table public.profiles add column if not exists email text;
update public.profiles p set email=u.email from auth.users u where u.id=p.id and coalesce(p.email,'')='';

alter table public.enrollments add column if not exists access_source text not null default 'purchase';
alter table public.enrollments add column if not exists granted_by uuid references auth.users(id);
alter table public.enrollments add column if not exists grant_note text;
alter table public.enrollments drop constraint if exists enrollments_access_source_check;
alter table public.enrollments add constraint enrollments_access_source_check check(access_source in ('purchase','free','admin_grant','subscription'));

create table if not exists public.academy_subscriptions (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
 plan_name text not null default 'Academy access', status text not null default 'active' check(status in ('active','cancelled','expired','pending')),
 starts_at timestamptz not null default now(), ends_at timestamptz,
 access_source text not null default 'admin_grant' check(access_source in ('purchase','admin_grant')),
 granted_by uuid references auth.users(id), grant_note text, external_reference text,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index if not exists academy_subscriptions_user_status_idx on public.academy_subscriptions(user_id,status);
create index if not exists academy_subscriptions_granted_by_idx on public.academy_subscriptions(granted_by);
create index if not exists enrollments_granted_by_idx on public.enrollments(granted_by);
create index if not exists enrollments_granted_by_idx on public.enrollments(granted_by);
create index if not exists academy_subscriptions_granted_by_idx on public.academy_subscriptions(granted_by);

create table if not exists public.course_related (
 course_id uuid not null references public.courses(id) on delete cascade,
 related_course_id uuid not null references public.courses(id) on delete cascade,
 position integer not null default 0, created_at timestamptz not null default now(),
 primary key(course_id,related_course_id), constraint course_related_not_self check(course_id<>related_course_id)
);
create index if not exists course_related_related_course_idx on public.course_related(related_course_id);
create index if not exists course_related_related_course_idx on public.course_related(related_course_id);

create table if not exists public.newsletter_subscribers (
 id uuid primary key default gen_random_uuid(), email text not null unique, full_name text not null default '',
 status text not null default 'subscribed' check(status in ('subscribed','unsubscribed')),
 source text not null default 'website', created_at timestamptz not null default now(), unsubscribed_at timestamptz
);
create table if not exists public.newsletter_campaigns (
 id uuid primary key default gen_random_uuid(), subject text not null, body text not null default '',
 status text not null default 'draft' check(status in ('draft','queued','sent','failed')),
 recipient_count integer not null default 0, created_by uuid references auth.users(id),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(), sent_at timestamptz
);
create table if not exists public.newsletter_deliveries (
 id uuid primary key default gen_random_uuid(), campaign_id uuid not null references public.newsletter_campaigns(id) on delete cascade,
 subscriber_id uuid references public.newsletter_subscribers(id) on delete set null, email text not null,
 status text not null default 'pending' check(status in ('pending','sent','failed')), error_message text, sent_at timestamptz,
 created_at timestamptz not null default now(), unique(campaign_id,email)
);
create index if not exists newsletter_deliveries_subscriber_idx on public.newsletter_deliveries(subscriber_id);
create index if not exists newsletter_deliveries_subscriber_idx on public.newsletter_deliveries(subscriber_id);

alter table public.academy_subscriptions enable row level security;
alter table public.course_related enable row level security;
alter table public.newsletter_subscribers enable row level security;
alter table public.newsletter_campaigns enable row level security;
alter table public.newsletter_deliveries enable row level security;

grant select,insert,update,delete on public.academy_subscriptions,public.course_related,public.newsletter_subscribers,public.newsletter_campaigns,public.newsletter_deliveries to authenticated;

drop policy if exists "Admins manage academy subscriptions" on public.academy_subscriptions;
create policy "Admins manage academy subscriptions" on public.academy_subscriptions for all to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin')) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin'));
drop policy if exists "Users read own active subscriptions" on public.academy_subscriptions;
create policy "Users read own active subscriptions" on public.academy_subscriptions for select to authenticated using(user_id=(select auth.uid()) and status='active' and (ends_at is null or ends_at>now()));

drop policy if exists "Admins manage related courses" on public.course_related;
create policy "Admins manage related courses" on public.course_related for all to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin')) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin'));
drop policy if exists "Public read related courses for published courses" on public.course_related;
create policy "Public read related courses for published courses" on public.course_related for select to anon,authenticated using(exists(select 1 from public.courses c where c.id=course_id and c.is_published=true) and exists(select 1 from public.courses r where r.id=related_course_id and r.is_published=true));

drop policy if exists "Admins manage newsletter subscribers" on public.newsletter_subscribers;
create policy "Admins manage newsletter subscribers" on public.newsletter_subscribers for all to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin')) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin'));
drop policy if exists "Admins manage newsletter campaigns" on public.newsletter_campaigns;
create policy "Admins manage newsletter campaigns" on public.newsletter_campaigns for all to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin')) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin'));
drop policy if exists "Admins manage newsletter deliveries" on public.newsletter_deliveries;
create policy "Admins manage newsletter deliveries" on public.newsletter_deliveries for all to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin')) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='admin'));


create or replace function public.sync_profile_email() returns trigger language plpgsql security definer set search_path='' as $$
begin update public.profiles set email=new.email where id=new.id; return new; end; $$;
drop trigger if exists sync_profile_email_after_auth_write on auth.users;
create trigger sync_profile_email_after_auth_write after insert or update of email on auth.users for each row execute function public.sync_profile_email();
revoke all on function public.sync_profile_email() from public,anon,authenticated;

-- Subscription grants also unlock lessons, module records, prompts and private media.
drop policy if exists "modules visible for enrolled or admin" on public.course_modules;
create policy "modules visible for enrolled or admin" on public.course_modules for select to authenticated using ((select private.is_admin()) or exists(select 1 from public.courses c where c.id=course_modules.course_id and c.is_published=true and (c.is_free or coalesce(c.price,0)=0 or exists(select 1 from public.enrollments e where e.course_id=c.id and e.user_id=(select auth.uid()) and e.status='active') or exists(select 1 from public.academy_subscriptions s where s.user_id=(select auth.uid()) and s.status='active' and (s.ends_at is null or s.ends_at>now())))));
drop policy if exists "lessons visible for enrolled or preview" on public.lessons;
create policy "lessons visible for enrolled or preview" on public.lessons for select to authenticated using ((select private.is_admin()) or is_preview or exists(select 1 from public.course_modules m join public.courses c on c.id=m.course_id where m.id=lessons.module_id and c.is_published=true and (c.is_free or coalesce(c.price,0)=0 or exists(select 1 from public.enrollments e where e.course_id=c.id and e.user_id=(select auth.uid()) and e.status='active') or exists(select 1 from public.academy_subscriptions s where s.user_id=(select auth.uid()) and s.status='active' and (s.ends_at is null or s.ends_at>now())))));
drop policy if exists "Students read prompts for accessible courses" on public.course_prompts;
create policy "Students read prompts for accessible courses" on public.course_prompts for select to authenticated using (exists(select 1 from public.courses c where c.id=course_prompts.course_id and c.is_published=true and (c.is_free or coalesce(c.price,0)=0 or exists(select 1 from public.enrollments e where e.course_id=c.id and e.user_id=(select auth.uid()) and e.status='active') or exists(select 1 from public.academy_subscriptions s where s.user_id=(select auth.uid()) and s.status='active' and (s.ends_at is null or s.ends_at>now())))));
drop policy if exists "Enrolled students read private course media" on storage.objects;
create policy "Enrolled students read private course media" on storage.objects for select to authenticated using (bucket_id='course-private-media' and (exists(select 1 from public.enrollments e where e.user_id=(select auth.uid()) and e.status='active' and (storage.foldername(objects.name))[1]=e.course_id::text) or exists(select 1 from public.academy_subscriptions s where s.user_id=(select auth.uid()) and s.status='active' and (s.ends_at is null or s.ends_at>now()))));
update public.profiles p set email=u.email from auth.users u where u.id=p.id and coalesce(p.email,'')='';

-- Allow visitors to subscribe, without exposing the subscriber list.
grant insert on public.newsletter_subscribers to anon,authenticated;
drop policy if exists "Public can subscribe to newsletter" on public.newsletter_subscribers;
create policy "Public can subscribe to newsletter" on public.newsletter_subscribers for insert to anon,authenticated with check(status='subscribed' and email ~* '^[A-Z0-9._%+-]+@[A-Z0-9.-]+[.][A-Z]{2,}$');


-- PIN-protected promotion of registered academy users to admin.
create extension if not exists pgcrypto with schema extensions;
create table if not exists private.academy_admin_access (
  id boolean primary key default true check (id = true),
  pin_hash text not null,
  updated_by uuid references auth.users(id),
  updated_at timestamptz not null default now()
);
revoke all on private.academy_admin_access from public, anon, authenticated;

create or replace function public.set_academy_admin_pin(p_pin text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null or not private.is_admin() then raise exception 'Only an existing academy admin can register the access PIN.'; end if;
  if p_pin is null or p_pin !~ '^[0-9]{4} then raise exception 'PIN must contain exactly 4 digits.'; end if;
  insert into private.academy_admin_access(id,pin_hash,updated_by,updated_at)
  values (true, extensions.crypt(p_pin, extensions.gen_salt('bf', 12)), auth.uid(), now())
  on conflict (id) do update set pin_hash=excluded.pin_hash, updated_by=excluded.updated_by, updated_at=now();
end; $$;

create or replace function public.promote_academy_admin(p_user_id uuid,p_pin text)
returns void language plpgsql security definer set search_path = '' as $$
declare v_hash text;
begin
  if auth.uid() is null or not private.is_admin() then raise exception 'Only an existing academy admin can promote users.'; end if;
  if p_user_id is null or p_user_id=auth.uid() then raise exception 'Select another registered user.'; end if;
  select pin_hash into v_hash from private.academy_admin_access where id=true;
  if v_hash is null then raise exception 'Register the admin access PIN before promoting anyone.'; end if;
  if p_pin is null or extensions.crypt(p_pin,v_hash)<>v_hash then raise exception 'Incorrect access PIN.'; end if;
  perform 1 from public.profiles where id=p_user_id;
  if not found then raise exception 'User profile was not found.'; end if;
  perform set_config('app.academy_admin_promotion','on',true);
  update public.profiles set role='admin' where id=p_user_id;
end; $$;

create or replace function public.guard_academy_admin_role_change()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.role is distinct from old.role and coalesce(current_setting('app.academy_admin_promotion',true),'')<>'on' then
    raise exception 'Admin role changes must use the verified access PIN workflow.';
  end if;
  return new;
end; $$;
drop trigger if exists guard_academy_admin_role_change on public.profiles;
create trigger guard_academy_admin_role_change before update of role on public.profiles
for each row execute function public.guard_academy_admin_role_change();
revoke all on function public.set_academy_admin_pin(text) from public,anon;
revoke all on function public.promote_academy_admin(uuid,text) from public,anon;
grant execute on function public.set_academy_admin_pin(text) to authenticated;
grant execute on function public.promote_academy_admin(uuid,text) to authenticated;
 then raise exception 'PIN must contain exactly 4 digits.'; end if;
  insert into private.academy_admin_access(id,pin_hash,updated_by,updated_at)
  values (true, extensions.crypt(p_pin, extensions.gen_salt('bf', 12)), auth.uid(), now())
  on conflict (id) do update set pin_hash=excluded.pin_hash, updated_by=excluded.updated_by, updated_at=now();
end; $$;

create or replace function public.promote_academy_admin(p_user_id uuid,p_pin text)
returns void language plpgsql security definer set search_path = '' as $$
declare v_hash text;
begin
  if auth.uid() is null or not private.is_admin() then raise exception 'Only an existing academy admin can promote users.'; end if;
  if p_user_id is null or p_user_id=auth.uid() then raise exception 'Select another registered user.'; end if;
  select pin_hash into v_hash from private.academy_admin_access where id=true;
  if v_hash is null then raise exception 'Register the admin access PIN before promoting anyone.'; end if;
  if p_pin is null or extensions.crypt(p_pin,v_hash)<>v_hash then raise exception 'Incorrect access PIN.'; end if;
  perform 1 from public.profiles where id=p_user_id;
  if not found then raise exception 'User profile was not found.'; end if;
  perform set_config('app.academy_admin_promotion','on',true);
  update public.profiles set role='admin' where id=p_user_id;
end; $$;

create or replace function public.guard_academy_admin_role_change()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.role is distinct from old.role and coalesce(current_setting('app.academy_admin_promotion',true),'')<>'on' then
    raise exception 'Admin role changes must use the verified access PIN workflow.';
  end if;
  return new;
end; $$;
drop trigger if exists guard_academy_admin_role_change on public.profiles;
create trigger guard_academy_admin_role_change before update of role on public.profiles
for each row execute function public.guard_academy_admin_role_change();
revoke all on function public.set_academy_admin_pin(text) from public,anon;
revoke all on function public.promote_academy_admin(uuid,text) from public,anon;
grant execute on function public.set_academy_admin_pin(text) to authenticated;
grant execute on function public.promote_academy_admin(uuid,text) to authenticated;
