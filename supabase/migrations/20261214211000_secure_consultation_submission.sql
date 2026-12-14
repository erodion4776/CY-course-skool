drop policy if exists "visitors submit consultation requests" on public.legal_consultation_requests;
create policy "visitors submit consultation requests" on public.legal_consultation_requests
for insert to anon,authenticated
with check (
 status='new' and (
   (select auth.uid()) is null and user_id is null
   or (select auth.uid()) is not null and (user_id is null or user_id=(select auth.uid()))
 )
);