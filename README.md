# CyAzor AI Academy

Premium online learning platform for CyAzor AI Academy.

## Stack
- React + TypeScript + Vite
- Supabase Auth, Postgres and Storage
- Stripe Payment Links configured by the academy owner

## Local setup
1. Install Node.js LTS.
2. Run `npm install`.
3. Copy `.env.example` to `.env.local`.
4. Add the Supabase project URL and anon key.
5. Run `npm run dev`.

## Payment security
The frontend must never grant course access based only on a browser redirect. Enrolment must be granted by a trusted server-side Stripe verification/webhook process. Stripe secret keys and webhook secrets belong only in Supabase Edge Function secrets.

## Content
The catalogue starts empty. The academy owner should add verified course details, prices, lessons and Stripe Payment Links from the owner dashboard before publishing.