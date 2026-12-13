// link-phone-to-account: "I already have an account" after a phone sign-in.
//
// A user signs in by phone and GoTrue creates a brand-new, empty phone-only
// auth user P. If they actually already have an email account E (with their
// profile), we don't want a duplicate. The app sends E a 6-digit email code
// (signInWithOtp(email, shouldCreateUser:false)) and calls this function with
// P's JWT + that code. We:
//   1. resolve P from the JWT and check it's an empty phone-only account,
//   2. verify the email code with GoTrue (proves ownership of E, yields E's session),
//   3. check E has no phone (or the same one),
//   4. delete P, then set P's phone on E (phone_confirm: true),
//   5. return E's tokens; the app adopts them with setSession/refreshSession
//      (the returned JWT predates the phone update, so it lacks the phone claim
//      until refreshed — harmless).
//
// Mobile-only caller, so plain JSON, no CORS.
// Deploy: supabase functions deploy link-phone-to-account   (JWT verification ON)
// SUPABASE_URL / SUPABASE_ANON_KEY / SUPABASE_SERVICE_ROLE_KEY are auto-injected.

import { createClient } from "npm:@supabase/supabase-js@2";
import { decide } from "./guard.ts";

type ErrorCode =
  | "phone_user_not_empty"
  | "invalid_code"
  | "no_account"
  | "email_account_has_other_phone"
  | "internal";

const MESSAGES: Record<ErrorCode, string> = {
  phone_user_not_empty: "This phone sign-in is already in use and can't be linked.",
  invalid_code: "The code is wrong or has expired.",
  no_account: "No account with this email.",
  email_account_has_other_phone: "That account already has a different phone number.",
  internal: "Something went wrong. Please try again.",
};

const STATUS: Record<ErrorCode, number> = {
  phone_user_not_empty: 409,
  invalid_code: 400,
  no_account: 404,
  email_account_has_other_phone: 409,
  internal: 500,
};

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

const fail = (code: ErrorCode) =>
  json(STATUS[code], { error: code, message: MESSAGES[code] });

Deno.serve(async (req) => {
  const url = Deno.env.get("SUPABASE_URL")!;
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const noSession = { auth: { persistSession: false, autoRefreshToken: false } };

  const jwt = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
  let email: string, token: string;
  try {
    ({ email, token } = await req.json());
  } catch (_) {
    return fail("invalid_code");
  }
  if (!jwt || typeof email !== "string" || typeof token !== "string" || !email || !token) {
    return fail("invalid_code");
  }
  email = email.trim().toLowerCase();

  const admin = createClient(url, serviceKey, noSession);

  // a) Phone user P from the caller's JWT.
  const { data: pData, error: pErr } = await createClient(url, anonKey, noSession)
    .auth.getUser(jwt);
  if (pErr || !pData.user) {
    // Gateway already verified the JWT, so this is unexpected (e.g. user deleted).
    console.error("link-phone: getUser failed", pErr?.message);
    return fail("internal");
  }
  const p = pData.user;

  const { data: rows, error: rowsErr } = await admin
    .from("family_members").select("id").eq("auth_user_id", p.id).limit(1);
  if (rowsErr) {
    console.error("link-phone: profile lookup failed", rowsErr.message);
    return fail("internal");
  }
  const pHasProfile = (rows ?? []).length > 0;
  // Check P before consuming the email code.
  const pre = decide(p, pHasProfile);
  if (pre) return fail(pre);

  // b) Verify the email code -> session S for email user E.
  const { data: sData, error: vErr } = await createClient(url, anonKey, noSession)
    .auth.verifyOtp({ email, token, type: "email" });
  if (vErr || !sData.session || !sData.user) {
    console.error("link-phone: verifyOtp failed", vErr?.code, vErr?.message);
    return fail(vErr?.code === "user_not_found" ? "no_account" : "invalid_code");
  }
  const e = sData.user;
  const s = sData.session;

  // c) E must have no phone, or the same one.
  const post = decide(p, pHasProfile, e);
  if (post) return fail(post);

  // d) Delete P first (phone is unique), then move the phone onto E.
  const { error: delErr } = await admin.auth.admin.deleteUser(p.id);
  if (delErr) {
    console.error("link-phone: deleteUser(P) failed", p.id, delErr.message);
    return fail("internal");
  }
  const { error: updErr } = await admin.auth.admin.updateUserById(e.id, {
    phone: p.phone,
    phone_confirm: true,
  });
  if (updErr) {
    // P is gone but E didn't get the phone. Not data loss: P was empty, and the
    // user can still sign in by email and add the phone in Settings.
    console.error(
      "link-phone: CRITICAL phone update failed AFTER deleting phone user",
      { deletedPhoneUser: p.id, emailUser: e.id, error: updErr.message },
    );
    return fail("internal");
  }

  // e) Hand back E's session.
  return json(200, { access_token: s.access_token, refresh_token: s.refresh_token });
});
