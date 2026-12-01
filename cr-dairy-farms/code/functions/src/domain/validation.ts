// Implements: REG-001, REG-006, VMG-002, AUTH-001, EDT-003, LOG-009
// Input validation shared by the Cloud Functions. Dart twin: code/app/lib/core/validators.dart
// (both are tested against code/contract/vectors/signup.json).
import type { Language } from './types.ts';

export interface ProfileInput {
  name: string;
  shopName: string;
  address: string;
  area: string;
}

export interface SignupInput extends ProfileInput {
  language: Language;
}

export type FieldCode = 'required' | 'length' | 'invalid';
export type FieldErrors = Record<string, FieldCode>;

/** Length is counted in Unicode code points so Telugu text is measured the same on the phone and the server. */
// @req REG-001
export function textLength(text: string): number {
  return [...text].length;
}

// @req REG-001
export function str(value: unknown): string {
  return typeof value === 'string' ? value.trim() : '';
}

// @req REG-001
function checkLength(errors: FieldErrors, field: string, value: string, min: number, max: number): void {
  if (min > 0 && value === '') errors[field] = 'required';
  else if (textLength(value) < min || textLength(value) > max) errors[field] = 'length';
}

/** Name 2-60, shop 2-80, address 5-200, area optional up to 60 (REG-001). */
// @req REG-001, VMG-002
export function validateProfile(input: unknown): { ok: true; value: ProfileInput } | { ok: false; errors: FieldErrors } {
  const raw = (input ?? {}) as Record<string, unknown>;
  const value: ProfileInput = { name: str(raw.name), shopName: str(raw.shopName), address: str(raw.address), area: str(raw.area) };
  const errors: FieldErrors = {};
  checkLength(errors, 'name', value.name, 2, 60);
  checkLength(errors, 'shopName', value.shopName, 2, 80);
  checkLength(errors, 'address', value.address, 5, 200);
  checkLength(errors, 'area', value.area, 0, 60);
  return Object.keys(errors).length ? { ok: false, errors } : { ok: true, value };
}

// @req REG-001
export function validateSignup(input: unknown): { ok: true; value: SignupInput } | { ok: false; errors: FieldErrors } {
  const profile = validateProfile(input);
  const language = str((input as Record<string, unknown> | null)?.language);
  const errors: FieldErrors = profile.ok ? {} : { ...profile.errors };
  if (language !== 'en' && language !== 'te') errors.language = 'invalid';
  if (Object.keys(errors).length || !profile.ok) return { ok: false, errors };
  return { ok: true, value: { ...profile.value, language: language as Language } };
}

/** A reason of at least `min` characters (default 5) and at most 200 (REG-006, EDT-003, LOG-009, VMG-005 note). */
// @req REG-006, EDT-003, LOG-009
export function validateReason(input: unknown, min = 5): { ok: true; value: string } | { ok: false; code: 'required' | 'length' } {
  const value = str(input);
  if (value === '') return { ok: false, code: 'required' };
  if (textLength(value) < min || textLength(value) > 200) return { ok: false, code: 'length' };
  return { ok: true, value };
}

/** Optional text of at most 200 characters (reason for a vendor edit, deactivation reason). */
// @req EDT-001, VMG-003
export function optionalText(input: unknown): { ok: true; value: string | null } | { ok: false } {
  const value = str(input);
  if (value === '') return { ok: true, value: null };
  return textLength(value) <= 200 ? { ok: true, value } : { ok: false };
}

/** Indian mobile number: +91 followed by exactly 10 digits (AUTH-001). */
// @req AUTH-001
export function normalizePhone(input: unknown): string | null {
  if (typeof input !== 'string') return null;
  const compact = input.replace(/[\s-]/g, '');
  return /^\+91\d{10}$/.test(compact) ? compact : null;
}
