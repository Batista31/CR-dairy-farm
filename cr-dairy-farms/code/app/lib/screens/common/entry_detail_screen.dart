// Implements: UI-013, UI-032, VDB-003, PHO-004, PHO-007, ADB-003, EDT-001, EDT-003, EDT-006, EDT-007, LOG-009
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/edit_rules.dart';
import '../../core/errors.dart';
import '../../core/ist.dart';
import '../../core/storage_image.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services.dart';
import 'edit_entry_screen.dart';
import 'revision_history.dart';

/// UI-013 (vendor) and UI-032 (admin): one entry with its photo, liters, times, labels and flags, its revision history, and the
/// actions that apply: the vendor edits their own entries of this month; the admin edits, voids, or marks an edit reviewed.
/// The admin also sees the GPS position with a "View on map" link (PHO-004).
// @req UI-013, UI-032, VDB-003, PHO-004, PHO-007, ADB-003, EDT-001, EDT-003, EDT-006, EDT-007, LOG-009
class EntryDetailScreen extends StatelessWidget {
  const EntryDetailScreen({super.key, required this.entryId});

  final String entryId;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Entry?>(
      stream: svc.entries.watch(entryId),
      builder: (context, snap) {
        if (snap.hasError) return Scaffold(appBar: AppBar(), body: ErrorView(message: errorText(context, snap.error!)));
        final entry = snap.data;
        if (!snap.hasData || entry == null) return Scaffold(appBar: AppBar(), body: snap.connectionState == ConnectionState.waiting ? const LoadingView() : const EmptyView());
        return Scaffold(
          appBar: AppBar(title: Text('${context.strings.date(entry.date)} · ${context.tr('slot.${entry.slot.name}')}')),
          body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [..._content(context, entry), ..._actions(context, entry), RevisionHistory(entryId: entry.id)]),
        );
      },
    );
  }

  List<Widget> _content(BuildContext context, Entry e) {
    final admin = svc.session.isAdmin;
    final s = context.strings;
    Widget row(String key, String value) => ListTile(dense: true, title: Text(context.tr(key), style: Theme.of(context).textTheme.bodySmall), subtitle: Text(value, style: Theme.of(context).textTheme.bodyLarge));
    return [
      Padding(padding: const EdgeInsets.all(12), child: Center(child: StorageImage(path: e.photoPath, height: 260))),
      Center(
        child: Text(
          s.liters(e.liters),
          style: TextStyle(fontSize: 40, fontWeight: FontWeight.w800, decoration: e.voided ? TextDecoration.lineThrough : null),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Wrap(alignment: WrapAlignment.center, spacing: 6, children: [
          if (e.voided) const FlagChip('voided'),
          for (final f in e.flags) FlagChip(f),
          if (EditRules.needsReview(e) && admin) Chip(label: Text(context.tr('entry.needsReview')), visualDensity: VisualDensity.compact, backgroundColor: const Color(0xFFFDECEA)),
        ]),
      ),
      if (e.voided && e.voidReason != null) row('entry.voidReason', e.voidReason!),
      row('entry.slot', context.tr('slot.${e.slot.name}')),
      row('entry.date', s.date(e.date)),
      row('entry.captured', s.dateTime(e.capturedAt)),
      if (e.receivedAt != null) row('entry.received', s.dateTime(e.receivedAt!)),
      if (e.note != null && e.note!.isNotEmpty) row('entry.note', e.note!),
      if (e.adminEntered) row('entry.enteredBy', context.tr('flag.admin_entered')),
      if (admin) _location(context, e) else row('entry.location', e.gps == null ? context.tr('log.review.locationMissing') : context.tr('log.review.locationOk', {'meters': e.gps!.accuracy.round()})),
    ];
  }

  List<Widget> _actions(BuildContext context, Entry e) {
    final session = svc.session;
    final pad = const EdgeInsets.fromLTRB(16, 8, 16, 0);
    if (session.isAdmin) {
      return [
        if (EditRules.needsReview(e))
          Padding(padding: pad, child: BigButton(label: context.tr('review.markReviewed'), icon: Icons.done_all, onPressed: () => runAction(context, () => svc.api.markEditReviewed(e.id), successMessage: context.tr('review.done')))),
        if (EditRules.adminCanEdit(e)) Padding(padding: pad, child: BigButton(label: context.tr('action.edit'), icon: Icons.edit, outlined: true, onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EditEntryScreen(entry: e))))),
        if (EditRules.adminCanVoid(e)) Padding(padding: pad, child: BigButton(label: context.tr('void.action'), icon: Icons.delete_outline, outlined: true, onPressed: () => _void(context, e))),
      ];
    }
    final canEdit = EditRules.vendorCanEdit(e, vendorId: session.uid ?? '', vendorStatus: session.vendor?.status ?? '', currentMonth: Ist.monthKey(Ist.now()));
    return [if (canEdit) Padding(padding: pad, child: BigButton(label: context.tr('action.edit'), icon: Icons.edit, onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EditEntryScreen(entry: e)))))];
  }

  /// Cancelling an entry needs a reason; it stays visible, struck through, and no longer counts (LOG-009).
  Future<void> _void(BuildContext context, Entry e) async {
    final reason = await showReasonDialog(context, title: context.tr('void.title'), confirmLabel: context.tr('void.action'), hint: context.tr('void.hint'));
    if (reason == null || !context.mounted) return;
    await runAction(context, () => svc.api.voidEntry(entryId: e.id, reason: reason), successMessage: context.tr('void.done'));
  }

  Widget _location(BuildContext context, Entry e) {
    final gps = e.gps;
    if (gps == null) return ListTile(dense: true, title: Text(context.tr('entry.location'), style: Theme.of(context).textTheme.bodySmall), subtitle: Text(context.tr('flag.gps_unavailable')));
    return ListTile(
      dense: true,
      title: Text(context.tr('entry.location'), style: Theme.of(context).textTheme.bodySmall),
      subtitle: Text('${gps.lat.toStringAsFixed(5)}, ${gps.lng.toStringAsFixed(5)}  (±${gps.accuracy.round()} m)', style: Theme.of(context).textTheme.bodyLarge),
      trailing: TextButton.icon(
        icon: const Icon(Icons.map_outlined),
        label: Text(context.tr('entry.viewOnMap')),
        onPressed: () => launchUrl(Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': '${gps.lat},${gps.lng}'}), mode: LaunchMode.externalApplication),
      ),
    );
  }
}
