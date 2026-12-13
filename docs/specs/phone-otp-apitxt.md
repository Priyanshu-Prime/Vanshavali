# Spec: Phone OTP sign-in via apitxt

## Goal

"Set up our app for phone-based OTP verification via apitxt. Phone becomes primary
for now, but allow the option to use email instead, and let every user add any
missing phone or email in their profile if they did not already. Start with India
only but don't restrict ourselves to it."

## How it works

Supabase Auth still generates, stores, rate-limits and verifies the OTP. Supabase's
**Send SMS Hook** calls our Edge Function `send-sms-hook`, which verifies the
Standard-Webhooks signature and forwards the code to apitxt:

```
POST https://apitxt.com/api/sendOTP
{ "authkey": <APITXT_AUTH_KEY>, "mobile": "919876543210", "otp": "123456", "channel": "sms" }
→ 200 { "status": "success", "message": "Sms OTP Sent Successfully", "data": { "request_id": … } }
→ 401 { "status": "AUTH_FAILED", "message": "Invalid Auth Key" }   (verified live)
```

apitxt's OTP route needs no DLT. `mobile` is the country code plus the number, digits only.
The key lives only in Supabase secrets, never in the app. The function is reused from
`fix/phone-otp` (Fast2SMS), with only the delivery call swapped.

## Acceptance criteria

1. **Phone-first login.** The login screen opens on a phone-number field. Next to it is
   a country-code field that defaults to `+91` and accepts any other code. There is a
   large "Send code" button, and a clear "Use email instead" button switches to the
   existing email login (magic link and password, unchanged). A "Use phone instead"
   button switches back.
2. **Validation.** For `+91` the number must be exactly 10 digits. For any other code
   it must be 6–14 digits. Spaces, dashes and a leading 0 are stripped before checking.
   An invalid number shows an inline bilingual error and sends no request.
3. **Code entry.** After "Send code", a 6-digit code screen shows the number the code
   went to. It has a "Change number" link and a "Resend code" link that stays disabled
   with a visible countdown for 60 s. Entering the correct code signs the user in, and
   the user lands where email sign-in would send them (profile creation for a new
   user, Home for an existing one). The invite/claim flow is unchanged.
4. **Wrong or expired code** shows a bilingual error and keeps the user on the screen
   to retry. **SMS send failure** (out of credit, provider down) shows a bilingual
   "couldn't send the code, try again or use email" message and is logged to
   `error_logs` with context `auth.phone_send`. Verify failures are logged as
   `auth.phone_verify`.
5. **No password gate for phone users.** An account with a confirmed phone is never
   forced onto `SetPasswordScreen`, because password login is email-only. Email
   accounts with no password keep today's mandatory prompt.
6. **Add missing phone.** Settings gets a new "Login details" section showing the
   account's phone and email, with "Not added" for a missing one. If the phone is
   missing, "Add phone" opens a number and country-code entry, sends an OTP, and on
   the correct code links the phone to the **same** account
   (`updateUser(phone)` + `verifyOTP(type: phoneChange)`). No new account or profile
   is created. After that the user can sign in with either phone or email.
7. **Add missing email.** If the email is missing, "Add email" takes an address and
   sends Supabase's confirmation email, which carries both a code and a link. Entering
   the 6-digit code in the app (`verifyOTP(type: emailChange)`) or tapping the link
   confirms it, and the email then shows as added.
8a. **"Already have an account" → map, don't duplicate.** After a phone code is
   verified and the account is brand new (no profile, no email), the user sees
   "New here?" / "I already have an account". The second asks for an email and sends a
   6-digit code to it (`signInWithOtp(email, shouldCreateUser: false)`). The code goes to
   a new Edge Function `link-phone-to-account`, along with the phone session's JWT. The
   function:
   - verifies the email code with GoTrue, which proves the email;
   - checks that the phone user has no profile and no email, and that the email account
     has no phone, or the same one;
   - deletes the empty phone-only auth user and sets the phone on the email account
     (`phone_confirm: true`);
   - returns the email account's session, which the app adopts with `setSession`.

   The user lands on Home with their existing profile, and from then on phone sign-in
   goes straight to that account. It costs one SMS in total. If the email account already
   has a *different* phone, the user sees a bilingual error. An unknown email shows "No
   account with this email" plus an option to continue as new.
8. **Already taken.** Adding a phone or email that belongs to another account shows a
   bilingual "already used by another account" message. Nothing changes.
9. **Bilingual.** Every new string exists in `app_en.arb` and `app_gu.arb`.
10. **Backend is secure and cost-capped.** The hook rejects unsigned or wrongly signed
    calls with 401. The function returns a non-2xx error when apitxt fails, so the app
    never shows "code sent" when nothing went out. Supabase limits are set to one SMS
    per number per 60 s and 10 SMS per hour across the project, to protect the ₹10
    credit.

## Tasks

| # | Task | Owns |
|---|------|------|
| A | Edge Functions: `link-phone-to-account` (criterion 8a) + port `send-sms-hook` from `fix/phone-otp`, Fast2SMS → apitxt; README; config.toml (`[auth.sms] enable_signup`, `[auth.hook.send_sms]`, `max_frequency = "60s"`, `sms_sent = 10`); `.env.local.example` keys (`APITXT_AUTH_KEY`, `SEND_SMS_HOOK_SECRET`) | `supabase/functions/send-sms-hook/*`, `supabase/functions/link-phone-to-account/*`, `supabase/config.toml`, `supabase/.env.local.example` |
| B | App: phone login, OTP screen, phone/email linking, password-gate change, l10n | `lib/services/supabase_service.dart`, `lib/providers/auth_provider.dart`, `lib/screens/auth/*`, `lib/screens/settings/settings_screen.dart`, `lib/main.dart`, `lib/widgets/common_widgets.dart` (error mapping), `lib/l10n/*` |
| C | Tests | `test/**`, `integration_test/**` |
| D | Prod rollout (me, needs refreshed access token): deploy function, set secrets, enable phone provider + hook + rate limits + a **test OTP number** via the Management API | prod config only |

A and B run in parallel. C runs after B.

## Test plan

| Criterion | How |
|---|---|
| 1, 2 | Widget tests: login opens on phone, email toggle both ways, validation per country code (unit test on the phone normaliser) |
| 3, 4 | Widget test of the OTP screen (countdown, error state) with a fake provider; on-device sign-in on the owner's phone using a Supabase **test OTP number** (fixed code, no SMS, no credit spent) |
| 5 | Unit test of the gate predicate in `AppNavigator`/`AuthProvider` |
| 8a | Deno unit test of the function's guard logic + on-device: email test account, sign in with test phone → "I already have an account" → lands on existing profile; DB check exactly one auth user remains |
| 6, 8 | On-device: phone-only test account adds email; email test account adds the test phone; second account tries a taken phone |
| 7 | On-device: link email on a test account (`test+<ts>@…`), open link via adb deep link |
| 9 | `flutter gen-l10n` + arb key-parity check |
| 10 | Unsigned `curl` to the deployed function → 401; **one** real SMS to the owner's phone to prove apitxt delivery end to end |

## Out of scope / risks

- **apitxt's message text is fixed** on the no-DLT OTP route, and we can't brand it.
  If they later require DLT for volume, it's a hook-only change.
- **Per-SMS price is unknown.** ₹10 may be only a handful of SMS. The 10/hour cap and
  the test-number approach keep testing from using it up.
- **International delivery** depends on apitxt. The app accepts any code, but
  non-Indian numbers may fail at the provider (criterion 4's message covers that).
- Prod config changes (Management API): enable phone provider + Send SMS hook,
  `sms_otp_exp` 60 → 300, `sms_max_frequency` 60, `rate_limit_sms_sent` 10,
  `mailer_otp_length` 8 → 6, add `{{ .Token }}` code to the magic-link and
  email-change templates (link stays), `sms_test_otp` for one fake test number.
- apitxt returns **HTTP 200 with `status:"error"`** for some failures — the hook
  must check `status === "success"`, not just the HTTP code.
- No WhatsApp OTP channel, even though apitxt supports `channel`. That's for later.

## Status — paused 2026-12-13

- Built and committed on branch `worktree-phone-otp`. Code review + UX audit findings fixed.
- Prod: both Edge Functions deployed, phone provider + Send SMS hook ON, limits set,
  sms_autoconfirm=false confirmed. One real SMS to the owner's phone verified end to end
  (sender appears as apitxt's shared "PAYXPZ").
- Tests: 228 unit/widget green. Emulator flows green: phone_signin, phone_link_existing_account,
  login_details_settings (criteria 1–9, 8a). Criterion 10: prod curl 401 + real SMS.
- **Resume here:**
  1. Re-run integration_test/smoke_test.dart and flows/create_profile_test.dart (interrupted;
     create_profile may need the gender/village picks the new harness helper does).
  2. Docs-keeper pass on docs/claude_handoff/* (not started).
  3. Owner decision: add a "sender may look unfamiliar (PAYXPZ)" hint on the code screen, or DLT later.
  4. Open PR → owner approves merge to main → version bump → release (never release from this branch).
