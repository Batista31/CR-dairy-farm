// Implements: UI-013, UI-032, VDB-003, PHO-004, PHO-007, ADB-003
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/errors.dart';
import '../../core/storage_image.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services.dart';

/// UI-013 (vendor) and UI-032 (admin): one entry with its photo, liters, times, labels and flags. The admin also sees the
/// GPS position with a "View on map" link (PHO-004). Edit, void and revision history are added here by later items.
// @req UI-013, UI-032, VDB-003, PHO-004, PHO-007, ADB-003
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
          body: ListView(padding: const EdgeInsets.only(bottom: 24), children: _content(context, entry)),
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
          if (e.editFlagOpen && admin) Chip(label: Text(context.tr('entry.needsReview')), visualDensity: VisualDensity.compact, backgroundColor: const Color(0xFFFDECEA)),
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
