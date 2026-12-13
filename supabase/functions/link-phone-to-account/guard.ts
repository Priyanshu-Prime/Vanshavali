// Pure guard logic for link-phone-to-account (no I/O, unit-testable).

export interface AuthUserLite {
  id: string;
  email?: string | null;
  phone?: string | null;
  phone_confirmed_at?: string | null;
}

export type GuardError = "phone_user_not_empty" | "email_account_has_other_phone";

const digits = (s?: string | null) => (s ?? "").replace(/\D/g, "");

/**
 * Decides whether phone user `p` may be merged into email user `e`.
 * Call once with `e` undefined before consuming the email code (checks P only),
 * then again with `e` after verifyOtp.
 *
 * P must be a confirmed phone-only account with no family_members profile.
 * E must have no phone, or the same phone as P.
 */
export function decide(
  p: AuthUserLite,
  pHasProfile: boolean,
  e?: AuthUserLite,
): GuardError | null {
  if (!p.phone || !p.phone_confirmed_at || p.email || pHasProfile) {
    return "phone_user_not_empty";
  }
  if (e && e.phone && digits(e.phone) !== digits(p.phone)) {
    return "email_account_has_other_phone";
  }
  return null;
}
