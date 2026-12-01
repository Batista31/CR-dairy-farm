// Implements: EDT-007, EDT-004
import 'package:flutter/material.dart';

import '../../core/storage_image.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services.dart';

/// Every change of an entry, newest first: who, when, what changed (liters before and after, photos) and why (EDT-007).
/// The admin sees the full history; a vendor sees the history of their own entries.
// @req EDT-007, EDT-004
class RevisionHistory extends StatelessWidget {
  const RevisionHistory({super.key, required this.entryId});

  final String entryId;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Revision>>(
      stream: svc.entries.watchRevisions(entryId),
      builder: (context, snap) {
        final revisions = snap.data;
        if (revisions == null) return const SizedBox.shrink();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SectionTitle(context.tr('revision.title')),
          Card(
            child: Column(children: [for (final r in revisions) _tile(context, r)]),
          ),
        ]);
      },
    );
  }

  Widget _tile(BuildContext context, Revision r) {
    final s = context.strings;
    final lines = <String>[
      if (r.at != null) s.dateTime(r.at!),
      if (r.byRole != null) context.tr('revision.by.${r.byRole}'),
      if (r.beforeLiters != null && r.afterLiters != null && r.beforeLiters != r.afterLiters) '${s.liters(r.beforeLiters!)} → ${s.liters(r.afterLiters!)}',
      if (r.reason != null && r.reason!.isNotEmpty) '${context.tr('revision.reason')}: ${r.reason}',
    ];
    final photoChanged = r.action == 'edit' && r.beforePhotoPath != null && r.afterPhotoPath != null && r.beforePhotoPath != r.afterPhotoPath;
    return ListTile(
      dense: true,
      leading: CircleAvatar(radius: 14, child: Text('${r.n}', style: const TextStyle(fontSize: 12))),
      title: Text(context.tr('revision.action.${r.action}'), style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(lines.join('\n')),
        if (photoChanged)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(children: [
              Expanded(child: Column(children: [Text(context.tr('revision.before'), style: Theme.of(context).textTheme.bodySmall), StorageImage(path: r.beforePhotoPath, height: 80)])),
              const SizedBox(width: 8),
              Expanded(child: Column(children: [Text(context.tr('revision.after'), style: Theme.of(context).textTheme.bodySmall), StorageImage(path: r.afterPhotoPath, height: 80)])),
            ]),
          ),
      ]),
    );
  }
}
