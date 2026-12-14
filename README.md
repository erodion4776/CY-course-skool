# CyAzor AI Academy

React, TypeScript, Vite and Supabase course platform.

Features: public course catalogue and detail pages; student sign-up, email confirmation and sign-in; student dashboard; private owner dashboard; course CRUD and publishing; curriculum modules and lessons; student management; enrolment/payment records; Row Level Security; private academy asset bucket; Stripe Payment Link verification Edge Function and signed webhook.

## Local setup
Run npm install, copy .env.example to .env, then npm run dev.
Netlify build command: npm run build. Publish directory: dist.

## Cynthia owner access
After Cynthia creates and confirms her account, run this SQL in Supabase SQL Editor, replacing the email with her exact registered email:
UPDATE public.profiles p SET role='admin' FROM auth.users u WHERE p.id=u.id AND lower(u.email)=lower('CYNTHIA_REGISTERED_EMAIL');
She must sign out and sign back in. Public signup cannot grant admin access.

## Stripe
Cynthia creates one Stripe Payment Link per paid course and pastes it into that course. The app appends the signed-in student's Supabase user ID as client_reference_id. Configure the Stripe Payment Link after-payment redirect as:
https://YOUR-ACADEMY-DOMAIN/confirmation?session_id={CHECKOUT_SESSION_ID}

Deploy supabase/functions/verify-payment and supabase/functions/stripe-webhook. Set Supabase secrets STRIPE_SECRET_KEY and STRIPE_WEBHOOK_SECRET. Also set SUPABASE_SERVICE_ROLE_KEY as a function secret if it is not already available in the runtime. Stripe webhook endpoint: https://uhenwbdgzozxjvreivkw.supabase.co/functions/v1/stripe-webhook. Subscribe to checkout.session.completed.

A redirect alone never grants access. Server-side verification retrieves the Checkout Session from Stripe, checks paid status, the signed-in student reference and the exact Payment Link attached to the published course before creating enrolment. Never put Stripe secrets in Vite environment variables.
