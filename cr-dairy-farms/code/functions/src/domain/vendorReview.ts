// Implements: REG-005, REG-006, VMG-002, VMG-003, VMG-004, VMG-007
// What the admin can do to a vendor account, and what each action changes.
import type { MessageKind } from './messages.ts';
import type { StatusChange, VendorRecord, VendorStatus } from './types.ts';
import { optionalText, validateReason } from './validation.ts';
import type { ProfileInput } from './validation.ts';

export type ReviewAction = 'approve' | 'reject' | 'deactivate' | 'reactivate';
export const REVIEW_ACTIONS: readonly ReviewAction[] = ['approve', 'reject', 'deactivate', 'reactivate'];

export type ReviewPlan =
  | { ok: true; vendor: VendorRecord; notify: MessageKind; reason: string | null; audit: { action: ReviewAction; before: { status: VendorStatus }; after: { status: VendorStatus; reason: string | null } } }
  | { ok: false; code: 'invalid-action' | 'invalid-transition' | 'reason-required' | 'reason-invalid'; from?: VendorStatus };

const ALLOWED_FROM: Record<ReviewAction, VendorStatus> = { approve: 'pending', reject: 'pending', deactivate: 'active', reactivate: 'deactivated' };
const RESULT: Record<ReviewAction, VendorStatus> = { approve: 'active', reject: 'rejected', deactivate: 'deactivated', reactivate: 'active' };
const NOTIFY: Record<ReviewAction, MessageKind> = {
  approve: 'account_approved',
  reject: 'account_rejected',
  deactivate: 'account_deactivated',
  reactivate: 'account_reactivated',
};

/**
 * Approve or reject a pending sign-up, deactivate an active vendor, reactivate a deactivated one.
 * A rejection needs a reason of at least 5 characters (REG-006); a deactivation may carry an optional reason (VMG-003).
 */
// @req REG-005, REG-006, VMG-003, VMG-004
export function planReview(vendor: VendorRecord, action: unknown, reasonInput: unknown, nowMs: number): ReviewPlan {
  if (typeof action !== 'string' || !(REVIEW_ACTIONS as readonly string[]).includes(action)) return { ok: false, code: 'invalid-action' };
  const act = action as ReviewAction;
  if (vendor.status !== ALLOWED_FROM[act]) return { ok: false, code: 'invalid-transition', from: vendor.status };

  let reason: string | null = null;
  if (act === 'reject') {
    const r = validateReason(reasonInput, 5);
    if (!r.ok) return { ok: false, code: r.code === 'required' ? 'reason-required' : 'reason-invalid' };
    reason = r.value;
  } else if (act === 'deactivate') {
    const r = optionalText(reasonInput);
    if (!r.ok) return { ok: false, code: 'reason-invalid' };
    reason = r.value;
  }

  const status = RESULT[act];
  const change: StatusChange = { status, reason, atMs: nowMs };
  return {
    ok: true,
    notify: NOTIFY[act],
    reason,
    vendor: {
      ...vendor,
      status,
      statusReason: reason,
      statusHistory: [...vendor.statusHistory, change],
      approvedAtMs: act === 'approve' ? nowMs : vendor.approvedAtMs,
    },
    audit: { action: act, before: { status: vendor.status }, after: { status, reason } },
  };
}

/** Name, shop, address and area can be edited; the phone number is the login and never changes (A-10). */
// @req VMG-002
export function planProfileEdit(vendor: VendorRecord, profile: ProfileInput): { vendor: VendorRecord; before: ProfileInput; after: ProfileInput; changed: boolean } {
  const before: ProfileInput = { name: vendor.name, shopName: vendor.shopName, address: vendor.address, area: vendor.area };
  const changed = (Object.keys(before) as (keyof ProfileInput)[]).some((k) => before[k] !== profile[k]);
  return { vendor: { ...vendor, ...profile }, before, after: profile, changed };
}

/** Actions recorded in the immutable admin audit log (VMG-007). */
export type AuditAction =
  | ReviewAction
  | 'edit_profile'
  | 'log_on_behalf'
  | 'edit_entry'
  | 'void_entry'
  | 'set_rate'
  | 'end_rate'
  | 'change_settings';

export interface AuditInput {
  action: AuditAction;
  targetType: 'vendor' | 'entry' | 'rate' | 'settings';
  targetId: string;
  vendorId: string | null;
  before: unknown;
  after: unknown;
}

// @req VMG-007
export function auditRecord(input: AuditInput, atMs: number): AuditInput & { atMs: number } {
  return { ...input, atMs };
}
