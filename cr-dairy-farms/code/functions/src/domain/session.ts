// Implements: AUTH-003, AUTH-004, AUTH-009, AUTH-007, GEN-004, REG-001, REG-002, REG-007, REG-008
// Who a signed-in phone number is: the one admin, a vendor with a status, or nobody yet.
import type { Language, StatusChange, VendorRecord, VendorStatus } from './types.ts';
import type { ProfileInput } from './validation.ts';

export type SessionInfo = { role: 'admin' } | { role: 'vendor'; status: VendorStatus } | { role: 'none' };

/** Custom claims placed on the Firebase user so security rules can enforce role and status (AUTH-007). */
export type Claims = { role: 'admin' } | { role: 'vendor'; status: VendorStatus };

/**
 * The admin is the configured phone number, or the configured e-mail address when it is verified and signed in with a password
 * (AUTH-004, AUTH-009, GEN-004). Everyone else is a vendor if a vendor record exists for their account, otherwise they still have to sign up.
 */
// @req AUTH-003, AUTH-004, GEN-004
export function resolveSession(phone: string | null, adminPhone: string, vendor: Pick<VendorRecord, 'status'> | null, adminByEmail = false): SessionInfo {
  if (adminByEmail) return { role: 'admin' };
  if (phone !== null && adminPhone !== '' && phone === adminPhone) return { role: 'admin' };
  if (vendor) return { role: 'vendor', status: vendor.status };
  return { role: 'none' };
}

/**
 * True only for the configured admin e-mail address, verified by the server's own sign-in records and used with a password.
 * An unverified address could be registered by anyone, so the verified flag is required (AUTH-009).
 */
// @req AUTH-009
export function isAdminEmail(token: { email?: unknown; email_verified?: unknown; firebase?: { sign_in_provider?: unknown } } | undefined, adminEmail: string): boolean {
  const configured = adminEmail.trim().toLowerCase();
  if (configured === '' || !token) return false;
  const email = typeof token.email === 'string' ? token.email.trim().toLowerCase() : '';
  return email === configured && token.email_verified === true && token.firebase?.sign_in_provider === 'password';
}

// @req AUTH-007
export function claimsFor(session: SessionInfo): Claims | null {
  if (session.role === 'admin') return { role: 'admin' };
  if (session.role === 'vendor') return { role: 'vendor', status: session.status };
  return null;
}

export type RegistrationPlan =
  | { ok: true; kind: 'created' | 'resubmitted'; vendor: VendorRecord; language: Language }
  | { ok: false; code: 'already-exists'; status: VendorStatus };

/**
 * A new phone number creates a `pending` vendor. A rejected vendor may correct their details and resubmit (REG-007);
 * every earlier status, with its rejection reason, stays in `statusHistory`. Any other existing account is never overwritten (REG-008).
 */
// @req REG-001, REG-002, REG-007, REG-008
export function planRegistration(existing: VendorRecord | null, input: ProfileInput & { language: Language }, phone: string, nowMs: number): RegistrationPlan {
  const pending: StatusChange = { status: 'pending', reason: null, atMs: nowMs };
  if (existing === null) {
    return {
      ok: true,
      kind: 'created',
      language: input.language,
      vendor: {
        name: input.name, shopName: input.shopName, address: input.address, area: input.area, phone,
        status: 'pending', statusReason: null, statusHistory: [pending], consentAtMs: nowMs, createdAtMs: nowMs, approvedAtMs: null,
      },
    };
  }
  if (existing.status !== 'rejected') return { ok: false, code: 'already-exists', status: existing.status };
  return {
    ok: true,
    kind: 'resubmitted',
    language: input.language,
    vendor: {
      ...existing,
      name: input.name, shopName: input.shopName, address: input.address, area: input.area,
      status: 'pending', statusReason: null, statusHistory: [...existing.statusHistory, pending], consentAtMs: nowMs, createdAtMs: nowMs,
    },
  };
}
