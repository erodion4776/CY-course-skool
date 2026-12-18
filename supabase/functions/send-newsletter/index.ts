import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

const escapeHtml = (value: string) => value.replace(/[&<>"']/g, (c) => ({
  "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;",
}[c]!));

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Method not allowed." }, 405);

  const campaignId = (await req.clone().json().catch(() => ({})))?.campaignId;
  try {
    const resendKey = Deno.env.get("RESEND_API_KEY");
    const from = Deno.env.get("RESEND_FROM_EMAIL");
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!resendKey || !from || !supabaseUrl || !serviceKey) {
      return json({ error: "Email service is not configured. Set RESEND_API_KEY and RESEND_FROM_EMAIL in Supabase Edge Function secrets." }, 503);
    }

    const authHeader = req.headers.get("Authorization") || "";
    const token = authHeader.replace(/^Bearer\s+/i, "");
    if (!token) return json({ error: "Sign-in required." }, 401);

    const { campaignId: id, subscriberIds } = await req.json();
    if (!id) return json({ error: "Campaign ID is required." }, 400);

    const admin = createClient(supabaseUrl, serviceKey, { auth: { persistSession: false } });
    const { data: authData, error: authError } = await admin.auth.getUser(token);
    if (authError || !authData.user) return json({ error: "Your session is invalid. Please sign in again." }, 401);
    const { data: profile } = await admin.from("profiles").select("role").eq("id", authData.user.id).maybeSingle();
    if (profile?.role !== "admin") return json({ error: "Only academy admins can send newsletters." }, 403);

    const { data: campaign, error: campaignError } = await admin.from("newsletter_campaigns")
      .select("id,subject,body,status").eq("id", id).maybeSingle();
    if (campaignError || !campaign) return json({ error: "Newsletter campaign was not found." }, 404);

    let query = admin.from("newsletter_subscribers").select("id,email,full_name,unsubscribe_token").eq("status", "subscribed");
    if (Array.isArray(subscriberIds)) {
      if (!subscriberIds.length) return json({ error: "Select at least one active subscriber." }, 400);
      query = query.in("id", subscriberIds);
    }
    const { data: recipients, error: recipientError } = await query;
    if (recipientError) throw recipientError;
    if (!recipients?.length) return json({ error: "There are no active recipients for this campaign." }, 400);

    let sent = 0;
    let failed = 0;
    const errors: string[] = [];
    for (let i = 0; i < recipients.length; i += 100) {
      const batch = recipients.slice(i, i + 100).map((recipient) => ({
        from,
        to: [recipient.email],
        subject: campaign.subject,
        text: campaign.body,
        html: `<div style="font-family:Arial,sans-serif;line-height:1.65;white-space:pre-wrap">${escapeHtml(campaign.body)}</div><hr><p style="font-size:12px;color:#777">You received this email because you subscribed to CyAzor AI Academy updates.</p>`,
      }));
      const response = await fetch("https://api.resend.com/emails/batch", {
        method: "POST",
        headers: { "Authorization": `Bearer ${resendKey}`, "Content-Type": "application/json" },
        body: JSON.stringify(batch),
      });
      const result = await response.json().catch(() => ({}));
      if (!response.ok) {
        failed += batch.length;
        errors.push(typeof result.message === "string" ? result.message : `Resend returned HTTP ${response.status}`);
      } else {
        const accepted = Array.isArray(result.data) ? result.data.length : 0;
        sent += accepted;
        failed += Math.max(0, batch.length - accepted);
      }
    }

    const status = failed === 0 ? "sent" : sent > 0 ? "partial" : "failed";
    const { error: updateError } = await admin.from("newsletter_campaigns").update({
      status, recipient_count: recipients.length, sent_at: new Date().toISOString(),
    }).eq("id", id);
    if (updateError) throw updateError;

    return json({ ok: failed === 0, sent, failed, total: recipients.length, errors });
  } catch (error) {
    if (campaignId && Deno.env.get("SUPABASE_URL") && Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")) {
      try {
        const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
        await admin.from("newsletter_campaigns").update({ status: "failed" }).eq("id", campaignId);
      } catch { /* preserve the original error */ }
    }
    return json({ error: error instanceof Error ? error.message : "Newsletter send failed." }, 500);
  }
});