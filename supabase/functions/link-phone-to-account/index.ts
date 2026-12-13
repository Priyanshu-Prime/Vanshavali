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
//   4. re-check P has no profile, clear P's phone, set it on E
//      (phone_confirm: true), then delete P — each step undoable if the next
//      one fails (see d),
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
  | "too_many_attempts"
  | "internal";

const MESSAGES: Record<ErrorCode, string> = {
  phone_user_not_empty: "This phone sign-in is already in use and can't be linked.",
  invalid_code: "The code is wrong or has expired.",
  no_account: "No account with this email.",
  email_account_has_other_phone: "That account already has a different phone number.",
  too_many_attempts: "Too many wrong codes. Please try again later.",
  internal: "Something went wrong. Please try again.",
};

const STATUS: Record<ErrorCode, number> = {
  phone_user_not_empty: 409,
  invalid_code: 400,
  no_account: 404,
  email_account_has_other_phone: 409,
  too_many_attempts: 429,
  internal: 500,
};

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

const fail = (code: ErrorCode) =>
  json(STATUS[code], { error: code, message: MESSAGES[code] });

// Brute-force guard on the email code: wrong-code count lives in P's
// app_metadata (only the service role can write it). Resets after a quiet hour.
const MAX_LINK_FAILURES = 5;
const LINK_FAILURE_WINDOW_MS = 60 * 60 * 1000;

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

  // null = lookup failed.
  const pHasProfileNow = async (): Promise<boolean | null> => {
    const { data: rows, error: rowsErr } = await admin
      .from("family_members").select("id").eq("auth_user_id", p.id).limit(1);
    if (rowsErr) {
      console.error("link-phone: profile lookup failed", rowsErr.message);
      return null;
    }
    return (rows ?? []).length > 0;
  };

  const pHasProfile = await pHasProfileNow();
  if (pHasProfile === null) return fail("internal");
  // Check P before consuming the email code.
  const pre = decide(p, pHasProfile);
  if (pre) return fail(pre);

  const meta = (p.app_metadata ?? {}) as Record<string, unknown>;
  const lastFailAt = Number(meta.link_failed_at ?? 0);
  const failures = Date.now() - lastFailAt > LINK_FAILURE_WINDOW_MS
    ? 0
    : Number(meta.link_failures ?? 0);
  if (failures >= MAX_LINK_FAILURES) return fail("too_many_attempts");

  // b) Verify the email code -> session S for email user E.
  const { data: sData, error: vErr } = await createClient(url, anonKey, noSession)
    .auth.verifyOtp({ email, token, type: "email" });
  if (vErr || !sData.session || !sData.user) {
    console.error("link-phone: verifyOtp failed", vErr?.code, vErr?.message);
    // Count every failed verify (wrong code or unknown email) — both are guesses.
    const { error: metaErr } = await admin.auth.admin.updateUserById(p.id, {
      app_metadata: { link_failures: failures + 1, link_failed_at: Date.now() },
    });
    if (metaErr) console.error("link-phone: failure-count update failed", metaErr.message);
    return fail(vErr?.code === "user_not_found" ? "no_account" : "invalid_code");
  }
  const e = sData.user;
  const s = sData.session;

  // Any failure from here on must not leave the caller holding a fresh E
  // session it never receives. 'local' = only this session, not E's devices.
  const failAfterVerify = async (code: ErrorCode) => {
    const { error } = await admin.auth.admin.signOut(s.access_token, "local");
    if (error) console.error("link-phone: revoking E session failed", error.message);
    return fail(code);
  };

  // c) E must have no phone, or the same one.
  const post = decide(p, pHasProfile, e);
  if (post) return failAfterVerify(post);

  // d) Move the phone P -> E, recoverable at every step.
  // Re-check P right before mutating: if P claimed a profile since (a),
  // deleting P would orphan it (family_members.auth_user_id ON DELETE SET NULL).
  const pHasProfileLate = await pHasProfileNow();
  if (pHasProfileLate === null) return failAfterVerify("internal");
  if (pHasProfileLate) return failAfterVerify("phone_user_not_empty");

  // d1) Free the phone on P (auth.users.phone is unique). Some GoTrue versions
  // treat phone:"" as "unchanged" rather than clearing it, so check the result;
  // if it didn't clear, fall back to deleting P first (not undoable, but P is
  // empty and we can recreate a bare phone user).
  const { data: clr, error: clrErr } = await admin.auth.admin.updateUserById(p.id, {
    phone: "",
  });
  const cleared = !clrErr && !clr.user?.phone;
  if (!cleared) {
    console.warn("link-phone: clearing P's phone not supported, deleting P first", clrErr?.message);
    const { error: delErr } = await admin.auth.admin.deleteUser(p.id);
    if (delErr) {
      console.error("link-phone: deleteUser(P) failed", p.id, delErr.message);
      return failAfterVerify("internal");
    }
  }

  // d2) Phone onto E.
  const { error: updErr } = await admin.auth.admin.updateUserById(e.id, {
    phone: p.phone,
    phone_confirm: true,
  });
  if (updErr) {
    // Undo d1 so the user can still sign in by phone.
    const { error: undoErr } = cleared
      ? await admin.auth.admin.updateUserById(p.id, { phone: p.phone, phone_confirm: true })
      : await admin.auth.admin.createUser({ phone: p.phone, phone_confirm: true });
    console.error("link-phone: CRITICAL phone update on E failed", {
      phoneUser: p.id,
      emailUser: e.id,
      error: updErr.message,
      undo: cleared ? "restore P phone" : "recreate phone user",
      undoError: undoErr?.message ?? null,
    });
    return failAfterVerify("internal");
  }

  // d3) Delete P last. If this fails E already has the phone; P is a harmless
  // phone-less, profile-less orphan auth user — log loudly for manual cleanup.
  if (cleared) {
    const { error: delErr } = await admin.auth.admin.deleteUser(p.id);
    if (delErr) {
      console.error("link-phone: CRITICAL orphan auth user left behind (delete manually)", {
        orphanUser: p.id,
        emailUser: e.id,
        error: delErr.message,
      });
    }
  }

  // e) Hand back E's session.
  return json(200, { access_token: s.access_token, refresh_token: s.refresh_token });
});
