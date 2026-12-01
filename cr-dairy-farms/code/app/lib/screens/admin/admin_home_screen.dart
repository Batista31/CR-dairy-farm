// Implements: UI-020, ADB-001, REG-004
import 'package:flutter/material.dart';

import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services.dart';
import 'approvals_screen.dart';
import 'audit_screen.dart';

/// UI-020: the admin's starting screen. Badges open the lists that need attention; the totals and charts are added in later
/// checklist items (ADB-001).
// @req UI-020, ADB-001, REG-004
class AdminHomeScreen extends StatelessWidget {
  const AdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('app.name'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        StreamBuilder<List<Vendor>>(
          stream: svc.vendors.watchPending(),
          builder: (context, snap) {
            final count = snap.data?.length ?? 0;
            return StatTile(
              label: context.tr('admin.home.approvals'),
              value: '$count',
              badge: count,
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ApprovalsScreen())),
            );
          },
        ),
        const SizedBox(height: 12),
        ListTile(
          tileColor: Colors.white,
          leading: const Icon(Icons.history),
          title: Text(context.tr('admin.home.audit')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AuditScreen())),
        ),
      ]),
    );
  }
}
