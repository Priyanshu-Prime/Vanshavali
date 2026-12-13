# send-sms-hook

Supabase **Send SMS hook** that delivers phone-login OTPs through
[apitxt](https://apitxt.com). GoTrue still generates, stores, rate-limits and
verifies the code; this function only verifies the hook signature and forwards
the code:

```
POST https://apitxt.com/api/sendOTP
{ "authkey": <APITXT_AUTH_KEY>, "mobile": "919876543210", "otp": "123456", "channel": "sms" }
```

apitxt's OTP route needs **no DLT registration** (it sends its own fixed
message text). `mobile` is country code + number, digits only; any country is
passed through (8-15 digits), delivery outside India depends on apitxt.

## One-time setup

### 1. Secrets
Generate the hook secret (format `v1,whsec_<base64>`):

```bash
echo "v1,whsec_$(openssl rand -base64 32)"
supabase secrets set APITXT_AUTH_KEY=<key> SEND_SMS_HOOK_SECRET='v1,whsec_...'
```

The apitxt key lives only in Supabase secrets, never in the app.

### 2. Deploy

```bash
supabase functions deploy send-sms-hook --no-verify-jwt
```

`--no-verify-jwt` because GoTrue calls it server-to-server with a webhook
signature, not a user JWT. URL:
`https://<project-ref>.supabase.co/functions/v1/send-sms-hook`

### 3. Dashboard
1. **Authentication -> Providers -> Phone**: enable. Leave Twilio/Vonage empty.
2. **Authentication -> Hooks -> Send SMS hook**: enable, HTTPS, URL above,
   secret = the **same** `v1,whsec_...` value as `SEND_SMS_HOOK_SECRET`.
3. Rate limits: SMS max frequency 60 s, SMS sent per hour 10 (protects credit).

## Troubleshooting
- **Logs:** Dashboard -> Edge Functions -> `send-sms-hook` -> Logs. Every
  provider failure is logged with apitxt's response body (never the key).
- **401 `Invalid webhook signature`:** dashboard hook secret and
  `SEND_SMS_HOOK_SECRET` differ. Set both to the same string.
- **502 `SMS provider could not deliver`:** read the logged body.
  `AUTH_FAILED` / `MISSING_AUTH` = bad/missing key; `status:"error"` (HTTP 200)
  = request rejected (bad number/otp, no credit).

## Local development
`supabase/config.toml` has an `[auth.hook.send_sms]` block pointing at the
local functions server. Put `APITXT_AUTH_KEY` and `SEND_SMS_HOOK_SECRET` in
`supabase/.env.local` and run
`supabase functions serve --env-file supabase/.env.local` alongside
`supabase start`.
