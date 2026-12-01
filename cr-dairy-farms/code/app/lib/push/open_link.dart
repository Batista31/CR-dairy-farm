// Implements: NTF-009, UI-027
import 'package:flutter/material.dart';

import '../core/deep_link.dart';
import '../navigation.dart';
import '../screens/admin/alerts_screen.dart';
import '../screens/admin/approvals_screen.dart';
import '../screens/admin/missed_slots_screen.dart';
import '../screens/common/entry_detail_screen.dart';

/// Opens the screen a notification or alert points to. Links meant for the other role are ignored.
// @req NTF-009, UI-027
void openDeepLink(String? route, {required bool isAdmin, String? date}) {
  final link = DeepLink.parse(route);
  final navigator = navigatorKey.currentState;
  if (link == null || navigator == null || !DeepLink.allowedFor(route!, isAdmin: isAdmin)) return;
  switch (link.kind) {
    case 'approvals':
      navigator.push(MaterialPageRoute<void>(builder: (_) => const ApprovalsScreen()));
    case 'missed':
      navigator.push(MaterialPageRoute<void>(builder: (_) => MissedSlotsScreen(initialDate: date)));
    case 'alerts':
      navigator.push(MaterialPageRoute<void>(builder: (_) => const AlertsScreen()));
    case 'entry':
      navigator.push(MaterialPageRoute<void>(builder: (_) => EntryDetailScreen(entryId: link.id!)));
    default:
      navigator.popUntil((r) => r.isFirst);
  }
}
