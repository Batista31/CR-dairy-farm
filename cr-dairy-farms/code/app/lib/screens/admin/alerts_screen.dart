// Implements: UI-027, NTF-003, NTF-004, NTF-005, NTF-006, NTF-008, NTF-009
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../push/open_link.dart';
import '../../services.dart';

/// The alert's title and text in the admin's language, built from the values saved on the alert (NTF-008, NTF-010).
// @req NTF-003, NTF-004, NTF-005, NTF-006, NTF-008
({String title, String body}) alertText(BuildContext context, AlertItem a) {
  final s = context.strings;
  final p = a.payload;
  String slot() => context.tr('slot.${p['slot']}');
  String date() => s.date('${p['date']}');
  String liters(Object? v) => s.liters((v as num?) ?? 0);
  final params = <String, Object?>{
    'name': p['name'] ?? '',
    'shop': p['shop'] ?? '',
    'count': p['count'] ?? 0,
    'vendors': p['vendors'] ?? 0,
    if (p['date'] != null) 'date': date(),
    if (p['slot'] != null) 'slot': slot(),
    if (p['before'] != null) 'before': liters(p['before']),
    if (p['after'] != null) 'after': liters(p['after']),
  };
  final key = 'alert.${a.type}';
  if (!s.has('$key.title')) return (title: a.type, body: '');
  return (title: context.tr('$key.title'), body: context.tr('$key.body', params));
}

/// Where tapping an alert leads (NTF-009).
// @req NTF-009
String? alertRoute(AlertItem a) => switch (a.type) {
      'new_signup' => 'admin/approvals',
      'vendor_edit' || 'sync_conflict' => a.entryId == null ? null : 'admin/entry/${a.entryId}',
      'missed_digest' => 'admin/missed',
      _ => null,
    };

/// UI-027: every admin alert, newest first, unread ones highlighted, so nothing is lost if push notifications are off (NTF-008).
// @req UI-027, NTF-008, NTF-009
class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('alerts.title')),
        actions: [TextButton(onPressed: () => runAction(context, svc.alerts.markAllRead), child: Text(context.tr('alerts.markAll'), style: const TextStyle(color: Colors.white)))],
      ),
      body: StreamBuilder<List<AlertItem>>(
        stream: svc.alerts.watch(),
        builder: (context, snap) {
          if (snap.hasError) return ErrorView(message: errorText(context, snap.error!));
          if (!snap.hasData) return const LoadingView();
          if (snap.data!.isEmpty) return EmptyView(message: context.tr('alerts.empty'));
          return ListView.separated(
            itemCount: snap.data!.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final a = snap.data![i];
              final t = alertText(context, a);
              return ListTile(
                tileColor: a.read ? null : const Color(0xFFE8F5E9),
                leading: Icon(a.read ? Icons.notifications_none : Icons.notifications_active, color: a.read ? null : Theme.of(context).colorScheme.primary),
                title: Text(t.title, style: TextStyle(fontWeight: a.read ? FontWeight.w400 : FontWeight.w700)),
                subtitle: Text([t.body, if (a.createdAt != null) context.strings.dateTime(a.createdAt!)].where((x) => x.isNotEmpty).join('\n')),
                isThreeLine: t.body.isNotEmpty,
                onTap: () async {
                  if (!a.read) await svc.alerts.markRead(a.id);
                  if (context.mounted) openDeepLink(alertRoute(a), isAdmin: true, date: a.payload['date'] as String?);
                },
              );
            },
          );
        },
      ),
    );
  }
}
