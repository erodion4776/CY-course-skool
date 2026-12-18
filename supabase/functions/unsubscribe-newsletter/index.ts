import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const html = (message: string, status = 200) => new Response(
  `<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1"><title>Newsletter preferences</title></head><body style="font-family:Arial,sans-serif;max-width:560px;margin:12vh auto;padding:24px;color:#172033"><h2>CyAzor AI Academy</h2><p>${message}</p></body></html>`,
  { status, headers: { "Content-Type": "text/html; charset=utf-8" } },
);

Deno.serve(async (req) => {
  if (req.method !== "GET" && req.method !== "POST") return html("Method not allowed.", 405);
  try {
    const token = req.method === "GET"
      ? new URL(req.url).searchParams.get("token")
      : (await req.json().catch(() => ({}))).token;
    if (!token || !/^[0-9a-f-]{36}$/i.test(token)) return html("This unsubscribe link is invalid.", 400);
    const url = Deno.env.get("SUPABASE_URL");
    const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!url || !key) return html("The unsubscribe service is temporarily unavailable.", 503);
    const admin = createClient(url, key, { auth: { persistSession: false } });
    const { data, error } = await admin.from("newsletter_subscribers")
      .update({ status: "unsubscribed", unsubscribed_at: new Date().toISOString() })
      .eq("unsubscribe_token", token)
      .eq("status", "subscribed")
      .select("id")
      .maybeSingle();
    if (error) throw error;
    if (!data) return html("This email address is already unsubscribed, or this link is no longer valid.");
    return html("You have been successfully unsubscribed from CyAzor AI Academy newsletters. You will not receive further newsletter emails.");
  } catch {
    return html("We could not update your preferences right now. Please try again later.", 500);
  }
});