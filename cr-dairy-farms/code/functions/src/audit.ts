// Implements: VMG-007, DATA-009
import { FieldValue } from 'firebase-admin/firestore';
import { db } from './firebase.ts';
import type { AuditInput } from './domain/vendorReview.ts';

/** Appends an immutable record of an admin action (no client can change or delete it, SEC-005). */
// @req VMG-007, DATA-009
export async function writeAudit(input: AuditInput): Promise<void> {
  await db().collection('auditLog').add({
    action: input.action,
    targetType: input.targetType,
    targetId: input.targetId,
    vendorId: input.vendorId,
    before: input.before ?? null,
    after: input.after ?? null,
    at: FieldValue.serverTimestamp(),
  });
}
