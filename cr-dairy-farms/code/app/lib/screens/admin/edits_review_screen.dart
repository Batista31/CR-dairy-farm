// Implements: UI-024, EDT-005, EDT-006
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/storage_image.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services.dart';
import '../common/entry_detail_screen.dart';

/// UI-024: vendor edits waiting for the admin, newest first, with the old and new liters and photos side by side and a
/// "Mark reviewed" button (EDT-006).
// @req UI-024, EDT-005, EDT-006
class EditsReviewScreen extends StatelessWidget {
  const EditsReviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('review.title'))),
      body: StreamBuilder<List<Vendor>>(
        stream: svc.vendors.watchAll(),
        builder: (context, vendorsSnap) => StreamBuilder<List<Entry>>(
          stream: svc.entries.watchOpenEdits(),
          builder: (context, snap) {
            if (snap.hasError) return ErrorView(message: errorText(context, snap.error!));
            if (!snap.hasData || !vendorsSnap.hasData) return const LoadingView();
            if (snap.data!.isEmpty) return EmptyView(message: context.tr('review.empty'));
            final names = {for (final v in vendorsSnap.data!) v.uid: v.name};
            return ListView(children: [for (final e in snap.data!) _EditCard(entry: e, vendorName: names[e.vendorId] ?? e.vendorId)]);
          },
        ),
      ),
    );
  }
}

// @req UI-024, EDT-006
class _EditCard extends StatelessWidget {
  const _EditCard({required this.entry, required this.vendorName});

  final Entry entry;
  final String vendorName;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(vendorName, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          Text('${s.date(entry.date)} · ${context.tr('slot.${entry.slot.name}')}'),
          const SizedBox(height: 8),
          StreamBuilder<List<Revision>>(
            stream: svc.entries.watchRevisions(entry.id),
            builder: (context, snap) {
              final revisions = snap.data ?? const <Revision>[];
              final latest = revisions.where((r) => r.action == 'edit' && r.byRole == 'vendor').toList();
              final r = latest.isEmpty ? null : latest.first;
              if (r == null) return Text(s.liters(entry.liters), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800));
              final photoChanged = r.beforePhotoPath != null && r.afterPhotoPath != null && r.beforePhotoPath != r.afterPhotoPath;
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(r.beforeLiters == null ? '—' : s.liters(r.beforeLiters!), style: const TextStyle(fontSize: 18, decoration: TextDecoration.lineThrough)),
                  const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Icon(Icons.arrow_forward)),
                  Text(r.afterLiters == null ? '—' : s.liters(r.afterLiters!), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                ]),
                if (r.reason != null && r.reason!.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${context.tr('revision.reason')}: ${r.reason}')),
                if (photoChanged)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(children: [
                      Expanded(child: Column(children: [Text(context.tr('revision.before')), StorageImage(path: r.beforePhotoPath, height: 120)])),
                      const SizedBox(width: 8),
                      Expanded(child: Column(children: [Text(context.tr('revision.after')), StorageImage(path: r.afterPhotoPath, height: 120)])),
                    ]),
                  ),
              ]);
            },
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EntryDetailScreen(entryId: entry.id))), child: Text(context.tr('review.open')))),
            const SizedBox(width: 12),
            Expanded(child: FilledButton(onPressed: () => runAction(context, () => svc.api.markEditReviewed(entry.id), successMessage: context.tr('review.done')), child: Text(context.tr('review.markReviewed')))),
          ]),
        ]),
      ),
    );
  }
}
