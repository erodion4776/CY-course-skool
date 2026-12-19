# Cloudflare R2 video Worker

This Worker replaces the Supabase Edge Function as the control plane for course-video uploads and playback. Video bytes travel directly from the admin's browser to Cloudflare R2 using short-lived, signed multipart part URLs. Supabase remains responsible for authentication, roles, course records, enrolments, and payments.

## Deploy

Run from the repository root in a terminal with access to the Cloudflare account:

```bash
npx wrangler@latest deploy
```

The included `wrangler.toml` deploys `workers/r2-course-videos/index.ts` as `cyazor-r2-course-videos`.

## Configure Worker secrets

In Cloudflare Dashboard → Workers & Pages → cyazor-r2-course-videos → Settings → Variables and Secrets, add these as **secrets** (not plaintext variables):

- `SUPABASE_URL` — `https://uhenwbdgzozxjvreivkw.supabase.co`
- `SUPABASE_ANON_KEY` — the existing browser-safe Supabase publishable/anon key
- `SUPABASE_SERVICE_ROLE_KEY` — the Supabase service-role secret; never expose it in the browser or commit it
- `R2_ACCOUNT_ID`
- `R2_ACCESS_KEY_ID`
- `R2_SECRET_ACCESS_KEY`
- `R2_BUCKET_NAME` — the existing private course-video bucket, `cyazor-course-videos`

The allowed origins are configured in `wrangler.toml`. Add any production custom domain origin there only if the Academy is moved from `https://cyskool.netlify.app`.

## Switch the Academy to the Worker

After deploying, copy the Worker URL (normally `https://cyazor-r2-course-videos.<your-subdomain>.workers.dev`). Add it to Netlify → Site configuration → Environment variables as:

`VITE_R2_UPLOAD_WORKER_URL=<the exact Worker URL>`

Trigger a new Netlify deploy so the Vite frontend receives the variable. Until this variable is set, the frontend deliberately keeps using the existing Supabase Edge Function as a fallback. This prevents a broken upload path during deployment.

## Verification checklist

1. Open the deployed Worker URL in a browser; a GET should return `Method not allowed` (expected).
2. Sign in to the Academy admin and upload a small test video.
3. Confirm the browser sends multipart PUT requests to the R2 endpoint, and the Worker handles create/sign/list/complete actions.
4. Confirm the saved lesson stores an `r2://courses/...` reference.
5. Confirm an enrolled student can play the video and a non-enrolled student cannot.
6. Test resume by interrupting a test upload and selecting the exact same file again.
7. Only after these pass should the old Supabase Edge Function be retired. Do not delete it during migration.

The Worker uses 8 MiB multipart parts by default. Existing R2 objects are not moved or renamed.
