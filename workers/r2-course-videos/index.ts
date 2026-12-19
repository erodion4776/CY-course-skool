import { createClient } from "@supabase/supabase-js";
import {
  S3Client,
  CreateMultipartUploadCommand,
  UploadPartCommand,
  ListPartsCommand,
  HeadObjectCommand,
  CompleteMultipartUploadCommand,
  AbortMultipartUploadCommand,
  GetObjectCommand,
} from "@aws-sdk/client-s3";
import { getSignedUrl } from "@aws-sdk/s3-request-presigner";

interface Env {
  SUPABASE_URL: string;
  SUPABASE_ANON_KEY: string;
  SUPABASE_SERVICE_ROLE_KEY: string;
  R2_ACCOUNT_ID: string;
  R2_ACCESS_KEY_ID: string;
  R2_SECRET_ACCESS_KEY: string;
  R2_BUCKET_NAME: string;
  ALLOWED_ORIGINS?: string;
}

const MAX_VIDEO_BYTES = 5 * 1024 * 1024 * 1024;
const PART_SIZE = 8 * 1024 * 1024;
const json = (data: unknown, status = 200, headers: HeadersInit = {}) =>
  new Response(JSON.stringify(data), {
    status,
    headers: { "content-type": "application/json; charset=utf-8", ...headers },
  });

function corsHeaders(request: Request, env: Env): HeadersInit {
  const origin = request.headers.get("Origin") || "";
  const allowed = (env.ALLOWED_ORIGINS || "https://cyskool.netlify.app,http://localhost:5173")
    .split(",").map((value) => value.trim()).filter(Boolean);
  const permitted = allowed.includes(origin);
  return {
    "access-control-allow-origin": permitted ? origin : "https://cyskool.netlify.app",
    "access-control-allow-methods": "POST, OPTIONS",
    "access-control-allow-headers": "authorization, apikey, content-type, x-client-info",
    "access-control-max-age": "86400",
    "vary": "Origin",
  };
}
const safeName = (name: string) =>
  name.toLowerCase().normalize("NFKD").replace(/[^a-z0-9.-]+/g, "-")
    .replace(/^-+|-+$/g, "").slice(-100) || "course-video";

function clients(env: Env, token: string) {
  const userClient = createClient(env.SUPABASE_URL, env.SUPABASE_ANON_KEY, {
    global: { headers: { Authorization: `Bearer ${token}` } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const adminClient = createClient(env.SUPABASE_URL, env.SUPABASE_SERVICE_ROLE_KEY, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  return { userClient, adminClient };
}
function r2(env: Env) {
  if (!env.R2_ACCOUNT_ID || !env.R2_ACCESS_KEY_ID || !env.R2_SECRET_ACCESS_KEY || !env.R2_BUCKET_NAME) {
    throw new Error("Cloudflare R2 is not fully configured on the upload Worker.");
  }
  return {
    bucket: env.R2_BUCKET_NAME,
    client: new S3Client({
      region: "auto",
      endpoint: `https://${env.R2_ACCOUNT_ID}.r2.cloudflarestorage.com`,
      credentials: { accessKeyId: env.R2_ACCESS_KEY_ID, secretAccessKey: env.R2_SECRET_ACCESS_KEY },
    }),
  };
}
async function authenticate(request: Request, env: Env) {
  const authorization = request.headers.get("Authorization") || "";
  const token = authorization.replace(/^Bearer\s+/i, "");
  if (!token) throw new Error("Sign in to the Academy first.");
  if (!env.SUPABASE_URL || !env.SUPABASE_ANON_KEY || !env.SUPABASE_SERVICE_ROLE_KEY) {
    throw new Error("The Worker is missing its Supabase authentication settings.");
  }
  const { userClient, adminClient } = clients(env, token);
  const { data, error } = await userClient.auth.getUser(token);
  if (error || !data.user) throw new Error("Your Academy session has expired. Sign in again.");
  const { data: profile, error: profileError } = await adminClient
    .from("profiles").select("role").eq("id", data.user.id).maybeSingle();
  if (profileError) throw new Error("Could not verify your Academy permissions.");
  return { user: data.user, isAdmin: profile?.role === "admin", adminClient };
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const cors = corsHeaders(request, env);
    if (request.method === "OPTIONS") return new Response(null, { status: 204, headers: cors });
    if (request.method !== "POST") return json({ error: "Method not allowed." }, 405, cors);
    const origin = request.headers.get("Origin") || "";
    const allowed = (env.ALLOWED_ORIGINS || "https://cyskool.netlify.app,http://localhost:5173")
      .split(",").map((value) => value.trim());
    if (origin && !allowed.includes(origin)) return json({ error: "Origin not allowed." }, 403, cors);

    try {
      const { user, isAdmin, adminClient } = await authenticate(request, env);
      const { bucket, client } = r2(env);
      const body = await request.json() as Record<string, unknown>;
      const action = String(body.action || "");

      if (action === "create") {
        if (!isAdmin) return json({ error: "Only Academy administrators can upload course videos." }, 403, cors);
        const courseId = String(body.courseId || "");
        const filename = String(body.filename || "");
        const contentType = String(body.contentType || "");
        const size = Number(body.size || 0);
        if (!/^[0-9a-f-]{36}$/i.test(courseId)) return json({ error: "A valid course is required before uploading." }, 400, cors);
        if (!contentType.startsWith("video/")) return json({ error: "Only video files can be uploaded to the course video bucket." }, 400, cors);
        if (!Number.isFinite(size) || size <= 0 || size > MAX_VIDEO_BYTES) return json({ error: "Course videos must be between 1 byte and 5 GB." }, 400, cors);
        const { data: course, error } = await adminClient.from("courses").select("id").eq("id", courseId).maybeSingle();
        if (error || !course) return json({ error: "Course not found. Save the course details before uploading its video." }, 404, cors);
        const key = `courses/${courseId}/${crypto.randomUUID()}-${safeName(filename)}`;
        const created = await client.send(new CreateMultipartUploadCommand({
          Bucket: bucket, Key: key, ContentType: contentType,
          Metadata: { academy: "cyazor-ai-academy", courseid: courseId, uploadedby: user.id },
        }));
        if (!created.UploadId) throw new Error("Cloudflare R2 did not return a multipart upload ID.");
        return json({ uploadId: created.UploadId, key, partSize: PART_SIZE, maxSize: MAX_VIDEO_BYTES }, 200, cors);
      }

      if (action === "check-object") {
        if (!isAdmin) return json({ error: "Only Academy administrators can verify course video uploads." }, 403, cors);
        const key = String(body.key || "");
        if (!key.startsWith("courses/")) return json({ error: "Invalid course video object." }, 400, cors);
        try {
          const head = await client.send(new HeadObjectCommand({ Bucket: bucket, Key: key }));
          return json({ exists: true, size: head.ContentLength || 0, contentType: head.ContentType || "" }, 200, cors);
        } catch (error: any) {
          if (["NotFound", "NoSuchKey"].includes(error?.name) || error?.$metadata?.httpStatusCode === 404) {
            return json({ exists: false }, 200, cors);
          }
          throw error;
        }
      }

      if (action === "list-parts") {
        if (!isAdmin) return json({ error: "Only Academy administrators can inspect course video uploads." }, 403, cors);
        const key = String(body.key || ""), uploadId = String(body.uploadId || "");
        if (!key.startsWith("courses/") || !uploadId) return json({ error: "Invalid multipart upload session." }, 400, cors);
        const result = await client.send(new ListPartsCommand({ Bucket: bucket, Key: key, UploadId: uploadId, MaxParts: 1000 }));
        return json({ parts: (result.Parts || []).map((part) => ({
          PartNumber: part.PartNumber, ETag: part.ETag, Size: part.Size,
        })) }, 200, cors);
      }

      if (action === "sign-part") {
        if (!isAdmin) return json({ error: "Only Academy administrators can upload course videos." }, 403, cors);
        const key = String(body.key || ""), uploadId = String(body.uploadId || ""), partNumber = Number(body.partNumber);
        if (!key.startsWith("courses/") || !uploadId || !Number.isInteger(partNumber) || partNumber < 1 || partNumber > 10000) {
          return json({ error: "Invalid multipart upload part." }, 400, cors);
        }
        const url = await getSignedUrl(client, new UploadPartCommand({
          Bucket: bucket, Key: key, UploadId: uploadId, PartNumber: partNumber,
        }), { expiresIn: 900 });
        return json({ url }, 200, cors);
      }

      if (action === "complete") {
        if (!isAdmin) return json({ error: "Only Academy administrators can finish course uploads." }, 403, cors);
        const key = String(body.key || ""), uploadId = String(body.uploadId || "");
        const rawParts = Array.isArray(body.parts) ? body.parts as Array<Record<string, unknown>> : [];
        if (!key.startsWith("courses/") || !uploadId || !rawParts.length || rawParts.length > 10000) {
          return json({ error: "The upload is missing its completed parts." }, 400, cors);
        }
        const parts = rawParts.map((part) => ({
          ETag: String(part.ETag || ""), PartNumber: Number(part.PartNumber),
        })).sort((a, b) => a.PartNumber - b.PartNumber);
        if (parts.some((part) => !part.ETag || !Number.isInteger(part.PartNumber) || part.PartNumber < 1)) {
          return json({ error: "One or more uploaded parts are invalid." }, 400, cors);
        }
        await client.send(new CompleteMultipartUploadCommand({
          Bucket: bucket, Key: key, UploadId: uploadId, MultipartUpload: { Parts: parts },
        }));
        return json({ videoUrl: `r2://${key}`, key }, 200, cors);
      }

      if (action === "abort") {
        if (!isAdmin) return json({ error: "Only Academy administrators can cancel course uploads." }, 403, cors);
        const key = String(body.key || ""), uploadId = String(body.uploadId || "");
        if (!key.startsWith("courses/") || !uploadId) return json({ error: "Invalid multipart upload." }, 400, cors);
        await client.send(new AbortMultipartUploadCommand({ Bucket: bucket, Key: key, UploadId: uploadId }));
        return json({ ok: true }, 200, cors);
      }

      if (action === "playback") {
        const lessonId = String(body.lessonId || "");
        if (!/^[0-9a-f-]{36}$/i.test(lessonId)) return json({ error: "A valid lesson is required." }, 400, cors);
        const { data: lesson, error: lessonError } = await adminClient
          .from("lessons").select("id,video_url,module_id").eq("id", lessonId).maybeSingle();
        if (lessonError || !lesson || !String(lesson.video_url || "").startsWith("r2://")) {
          return json({ error: "This course video could not be found." }, 404, cors);
        }
        const { data: moduleRow, error: moduleError } = await adminClient
          .from("course_modules").select("course_id").eq("id", lesson.module_id).maybeSingle();
        if (moduleError || !moduleRow) return json({ error: "Course details could not be verified." }, 404, cors);
        const { data: course, error: courseError } = await adminClient
          .from("courses").select("id,is_published,is_free,price").eq("id", moduleRow.course_id).maybeSingle();
        if (courseError || !course || !course.is_published) return json({ error: "This course is not currently available." }, 403, cors);
        let allowed = isAdmin || !!course.is_free || Number(course.price) === 0;
        if (!allowed) {
          const { data: enrollment } = await adminClient.from("enrollments").select("id")
            .eq("course_id", course.id).eq("user_id", user.id).eq("status", "active").limit(1).maybeSingle();
          const { data: subscription } = await adminClient.from("academy_subscriptions").select("id")
            .eq("user_id", user.id).eq("status", "active")
            .or("ends_at.is.null,ends_at.gt." + new Date().toISOString()).limit(1).maybeSingle();
          allowed = !!enrollment || !!subscription;
        }
        if (!allowed) return json({ error: "You need an active course enrolment or membership to watch this video." }, 403, cors);
        const key = String(lesson.video_url).slice(5);
        if (!key.startsWith(`courses/${course.id}/`)) return json({ error: "The video is not attached to this course." }, 403, cors);
        const url = await getSignedUrl(client, new GetObjectCommand({ Bucket: bucket, Key: key }), { expiresIn: 21600 });
        return json({ url, expiresIn: 21600 }, 200, cors);
      }

      return json({ error: "Unknown video action." }, 400, cors);
    } catch (error) {
      console.error("r2-course-videos Worker error:", error);
      const message = error instanceof Error ? error.message : "The video service failed.";
      const status = /session has expired|sign in/i.test(message) ? 401 : 400;
      return json({ error: message }, status, cors);
    }
  },
};
