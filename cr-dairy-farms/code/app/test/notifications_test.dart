// Verifies: ADB-005, SET-001, NTF-009, NTF-002
import 'dart:convert';
import 'dart:io';

import 'package:cr_dairy_farms/core/deep_link.dart';
import 'package:cr_dairy_farms/core/ist.dart';
import 'package:cr_dairy_farms/core/missed_slots.dart';
import 'package:cr_dairy_farms/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // @verifies ADB-005
  test('missed slots follow the shared vectors (Dart and TypeScript agree)', () {
    final cases = (jsonDecode(File('../contract/vectors/missed.json').readAsStringSync()) as Map<String, dynamic>)['cases'] as List;
    for (final c in cases) {
      final vendors = [
        for (final v in c['vendors'] as List)
          Vendor(uid: v['uid'] as String, name: v['uid'] as String, shopName: '', address: '', area: '', phone: '', status: 'active', approvedAt: v['approvedAt'] == null ? null : DateTime.parse(v['approvedAt'] as String)),
      ];
      final entries = [
        for (final e in c['entries'] as List)
          Entry(
            id: 'x',
            vendorId: e['vendorId'] as String,
            date: e['date'] as String,
            month: (e['date'] as String).substring(0, 7),
            slot: SlotKeys.tryParse(e['slot'] as String)!,
            liters: 1,
            capturedAt: DateTime.utc(2026),
            enteredBy: 'vendor',
            voided: e['status'] == 'voided',
            revision: 1,
          ),
      ];
      final got = missedSlots(c['date'] as String, vendors, entries).map((m) => '${m.vendor.uid}|${m.slot.name}').toList();
      expect(got, (c['missed'] as List).cast<String>(), reason: c['name'] as String);
    }
  });

  // @verifies ADB-005
  test('only active vendors are expected to log', () {
    final pending = Vendor(uid: 'p', name: 'p', shopName: '', address: '', area: '', phone: '', status: 'pending');
    final off = Vendor(uid: 'd', name: 'd', shopName: '', address: '', area: '', phone: '', status: 'deactivated');
    expect(missedSlots('2026-12-10', [pending, off], const []), isEmpty);
  });

  // @verifies SET-001
  test('reminder settings must satisfy morning < evening <= cutoff, with valid HH:mm times', () {
    expect(SettingsRules.isValidOrder('09:00', '20:00', '23:59'), isTrue);
    expect(SettingsRules.isValidOrder('09:00', '20:00', '20:00'), isTrue);
    expect(SettingsRules.isValidOrder('20:00', '20:00', '23:59'), isFalse);
    expect(SettingsRules.isValidOrder('21:00', '20:00', '23:59'), isFalse);
    expect(SettingsRules.isValidOrder('09:00', '20:00', '19:00'), isFalse);
    expect(SettingsRules.isValidOrder('9:00', '20:00', '23:59'), isFalse);
    expect(SettingsRules.isValidOrder('09:00', '24:00', '23:59'), isFalse);
    expect(SettingsRules.minutes('23:59'), 1439);
  });

  // @verifies NTF-009
  test('notification routes open the right screen and everything else is ignored', () {
    expect(DeepLink.parse('admin/approvals')?.kind, 'approvals');
    expect(DeepLink.parse('admin/missed')?.kind, 'missed');
    expect(DeepLink.parse('admin/alerts')?.kind, 'alerts');
    expect(DeepLink.parse('admin/entry/v1_20261210_morning')?.id, 'v1_20261210_morning');
    expect(DeepLink.parse('vendor/entry/abc')?.kind, 'entry');
    expect(DeepLink.parse('vendor/home')?.kind, 'home');
    for (final bad in [null, '', 'admin', 'admin/entry', 'admin/entry/', 'admin/unknown', 'other/entry/x', 'vendor/approvals']) {
      expect(DeepLink.parse(bad), isNull, reason: '$bad');
    }
  });

  // @verifies NTF-009
  test('a link is only followed by the role it was meant for', () {
    expect(DeepLink.allowedFor('admin/approvals', isAdmin: true), isTrue);
    expect(DeepLink.allowedFor('admin/approvals', isAdmin: false), isFalse);
    expect(DeepLink.allowedFor('vendor/home', isAdmin: false), isTrue);
    expect(DeepLink.allowedFor('vendor/home', isAdmin: true), isFalse);
  });

  // @verifies NTF-002
  test('the reminder slot names match the slots the app uses', () {
    expect(['morning', 'evening'], [Slot.morning.name, Slot.evening.name]);
  });
}
