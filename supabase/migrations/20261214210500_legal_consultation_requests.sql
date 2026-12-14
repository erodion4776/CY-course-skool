create table if not exists public.legal_consultation_requests (
 id uuid primary key default gen_random_uuid(), user_id uuid references auth.users(id) on delete set null,
 full_name text not null, email text not null, jurisdiction text not null, service_area text not null,
 message text not null, status text not null default 'new' check(status in ('new','contacted','closed')),
 created_at timestamptz not null default now()
);
alter table public.legal_consultation_requests enable row level security;
create policy "visitors submit consultation requests" on public.legal_consultation_requests for insert to anon,authenticated with check(status='new');
create policy "admins review consultation requests" on public.legal_consultation_requests for select to authenticated using((select private.is_admin()));
create policy "admins update consultation requests" on public.legal_consultation_requests for update to authenticated using((select private.is_admin())) with check((select private.is_admin()));
grant insert on public.legal_consultation_requests to anon,authenticated;
grant select,update on public.legal_consultation_requests to authenticated;