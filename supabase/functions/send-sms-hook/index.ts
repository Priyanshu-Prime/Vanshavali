// Supabase "Send SMS" auth hook -> apitxt.
//
// Why this exists: Supabase's built-in SMS providers (Twilio, Vonage, ...) are
// far too expensive for India at this project's strict near-zero budget. So
// GoTrue still generates + stores + rate-limits + verifies the OTP, and just
// hands us the code to deliver; we forward it through apitxt's OTP route
// (no DLT registration needed — apitxt sends its own fixed OTP template).
//
// Contract (Supabase Send SMS hook):
//   - Request is signed with the Standard Webhooks scheme using the hook
//     secret (SEND_SMS_HOOK_SECRET). We MUST verify it — the endpoint is
//     public, and an unverified endpoint is a free SMS-spend faucet.
//   - Body: { user: { phone }, sms: { otp } }. phone is E.164 (e.g.
//     "+919876543210").
//   - Return 200 on success. On failure return non-2xx with
//     { error: { http_code, message } } so GoTrue surfaces a real error to the
//     client instead of pretending the SMS was sent.
//
// Deploy:  supabase functions deploy send-sms-hook --no-verify-jwt
// Secrets: supabase secrets set APITXT_AUTH_KEY=... SEND_SMS_HOOK_SECRET=v1,whsec_...
// See README.md in this folder for the one-time setup.

import { Webhook } from "https://esm.sh/standardwebhooks@1.0.0";

const APITXT_ENDPOINT = "https://apitxt.com/api/sendOTP";

interface SendSmsPayload {
  user: { phone: string };
  sms: { otp: string };
}

function errorResponse(httpCode: number, message: string): Response {
  // GoTrue reads this shape and propagates `message` to the auth client.
  return new Response(
    JSON.stringify({ error: { http_code: httpCode, message } }),
    { status: httpCode, headers: { "Content-Type": "application/json" } },
  );
}

Deno.serve(async (req) => {
  const hookSecret = Deno.env.get("SEND_SMS_HOOK_SECRET");
  const authKey = Deno.env.get("APITXT_AUTH_KEY");

  if (!hookSecret || !authKey) {
    console.error("send-sms-hook: missing SEND_SMS_HOOK_SECRET or APITXT_AUTH_KEY");
    return errorResponse(500, "SMS delivery is not configured.");
  }

  const rawBody = await req.text();

  // 1) Verify the Standard Webhooks signature. The Supabase-issued secret is
  //    "v1,whsec_<base64>"; the library wants just the base64 part.
  let payload: SendSmsPayload;
  try {
    const wh = new Webhook(hookSecret.replace("v1,whsec_", ""));
    payload = wh.verify(rawBody, Object.fromEntries(req.headers)) as SendSmsPayload;
  } catch (err) {
    console.error("send-sms-hook: signature verification failed", String(err));
    return errorResponse(401, "Invalid webhook signature.");
  }

  const phone = payload.user?.phone;
  const otp = payload.sms?.otp;
  if (!phone || !otp) {
    return errorResponse(400, "Missing phone or OTP in hook payload.");
  }

  // apitxt wants country code + number, digits only ("919876543210").
  // Not restricted to +91 — any E.164 length is passed through.
  const mobile = phone.replace(/\D/g, "");
  if (mobile.length < 8 || mobile.length > 15) {
    console.error(`send-sms-hook: unexpected phone format "${phone}"`);
    return errorResponse(400, "Invalid phone number.");
  }

  // 2) Deliver via apitxt.
  // 4s cap: GoTrue's hook timeout is ~5s, so a hung apitxt must fail here
  // (as the 502 path) rather than surface as an opaque hook timeout.
  let resp: Response;
  let body: string;
  try {
    resp = await fetch(APITXT_ENDPOINT, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ authkey: authKey, mobile, otp, channel: "sms" }),
      signal: AbortSignal.timeout(4000),
    });
    body = await resp.text();
  } catch (err) {
    console.error("send-sms-hook: fetch to apitxt failed", String(err));
    return errorResponse(502, "Could not reach the SMS provider. Please try again.");
  }

  let parsed: { status?: unknown } = {};
  try {
    parsed = JSON.parse(body);
  } catch (_) {
    // Non-JSON body — treated as failure below.
  }

  // apitxt returns HTTP 200 with status:"error" for some failures (e.g. bad
  // otp), and 401 AUTH_FAILED / MISSING_AUTH for key problems. Only
  // HTTP ok AND status === "success" means the SMS went out.
  if (!resp.ok || parsed.status !== "success") {
    // Provider body only — it never echoes the authkey.
    console.error(`send-sms-hook: apitxt rejected (status=${resp.status}): ${body}`);
    return errorResponse(502, "The SMS provider could not deliver the code.");
  }

  return new Response(JSON.stringify({}), {
    status: 200,
    headers: { "Content-Type": "application/json" },
  });
});
