-- CyAzor AI Academy: Resend bulk newsletter delivery
-- Adds campaign lifecycle states and per-subscriber unsubscribe tokens.
alter table public.newsletter_campaigns
  drop constraint if exists newsletter_campaigns_status_check;
alter table public.newsletter_campaigns
  add constraint newsletter_campaigns_status_check
  check (status = any (array['draft','queued','sending','sent','partial','failed']));

alter table public.newsletter_subscribers
  add column if not exists unsubscribe_token uuid not null default gen_random_uuid();

create unique index if not exists newsletter_subscribers_unsubscribe_token_uidx
  on public.newsletter_subscribers(unsubscribe_token);
