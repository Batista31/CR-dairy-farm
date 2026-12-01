// Implements: UI-031, VMG-007
import 'package:flutter/material.dart';

import '../../core/audit_text.dart';
import '../../core/errors.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services.dart';

/// UI-031: the admin's own action history, newest first, optionally for one vendor (VMG-007).
// @req UI-031, VMG-007
class AuditScreen extends StatelessWidget {
  const AuditScreen({super.key, this.vendorId});

  final String? vendorId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('audit.title'))),
      body: StreamBuilder<List<AuditRecord>>(
        stream: svc.audit.watch(vendorId: vendorId),
        builder: (context, snap) {
          if (snap.hasError) return ErrorView(message: errorText(context, snap.error!));
          if (!snap.hasData) return const LoadingView();
          final records = snap.data!;
          if (records.isEmpty) return EmptyView(message: context.tr('audit.empty'));
          return ListView.separated(
            itemCount: records.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final r = records[i];
              final label = context.strings.has('audit.action.${r.action}') ? context.tr('audit.action.${r.action}') : r.action;
              final change = describeChange(r.before, r.after);
              return ListTile(
                title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text([if (r.at != null) context.strings.dateTime(r.at!), if (change.isNotEmpty) change].join('\n')),
                isThreeLine: change.isNotEmpty,
              );
            },
          );
        },
      ),
    );
  }
}
