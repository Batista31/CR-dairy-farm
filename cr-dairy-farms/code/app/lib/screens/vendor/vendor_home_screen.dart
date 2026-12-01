// Implements: UI-010, LOG-002, VDB-001, OFF-006
import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/ist.dart';
import '../../core/slot_rules.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../data/draft_entry.dart';
import '../../data/models.dart';
import '../../services.dart';
import '../common/entry_detail_screen.dart';
import 'amount_line.dart';
import 'attention_screen.dart';
import 'log_delivery_screen.dart';

/// UI-010: this month's total, today's slots and the "Log delivery" button. Morning and Evening always show; Extra 1 and 2
/// appear once used (LOG-002).
// @req UI-010, LOG-002, VDB-001, NFR-001
class VendorHomeScreen extends StatefulWidget {
  const VendorHomeScreen({super.key});

  @override
  State<VendorHomeScreen> createState() => _VendorHomeScreenState();
}

// @req UI-010, LOG-002, VDB-001
class _VendorHomeScreenState extends State<VendorHomeScreen> {
  late String _today = Ist.today();
  Timer? _clock;

  String get _uid => svc.session.uid!;

  @override
  void initState() {
    super.initState();
    // The day can change while the app is open: check every 30 seconds.
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      final now = Ist.today();
      if (now != _today && mounted) setState(() => _today = now);
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _openLog([Slot? slot]) async {
    await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => LogDeliveryScreen(initialSlot: slot)));
  }

  @override
  Widget build(BuildContext context) {
    final month = _today.substring(0, 7);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('app.name'))),
      body: StreamBuilder<List<Entry>>(
        stream: svc.entries.watchVendorMonth(_uid, month),
        builder: (context, entriesSnap) {
          if (entriesSnap.hasError) return ErrorView(message: errorText(context, entriesSnap.error!));
          if (!entriesSnap.hasData) return const LoadingView();
          return StreamBuilder<List<DraftEntry>>(
            stream: svc.pending.watchCount().asyncMap((_) => svc.pending.all()),
            builder: (context, pendingSnap) {
              final pending = (pendingSnap.data ?? const <DraftEntry>[]).where((d) => d.vendorId == _uid).toList();
              return _body(context, month, entriesSnap.data!, pending);
            },
          );
        },
      ),
    );
  }

  Widget _body(BuildContext context, String month, List<Entry> entries, List<DraftEntry> pending) {
    final todayEntries = {for (final e in entries.where((e) => e.date == _today && e.counts)) e.slot: e};
    final todayPending = {for (final d in pending.where((d) => d.date == _today)) d.slot: d};
    final used = {...todayEntries.keys, ...todayPending.keys};
    final pendingLiters = pending.where((d) => d.date.startsWith(month)).fold<double>(0, (a, d) => a + d.liters);
    final shown = [Slot.morning, Slot.evening, if (used.contains(Slot.extra1)) Slot.extra1, if (used.contains(Slot.extra2)) Slot.extra2];

    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      const _SyncBanners(),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: StreamBuilder<MonthlyTotals>(
          stream: svc.totals.watchVendorMonth(_uid, month),
          builder: (context, snap) {
            final liters = snap.data?.liters ?? 0;
            final days = snap.data?.daysLogged ?? 0;
            final pendingText = pendingLiters > 0 ? context.tr('home.pendingLiters', {'liters': context.strings.liters(pendingLiters)}) : null;
            return Column(children: [
              StatTile(
                label: '${context.tr('home.monthTotal')} · ${context.strings.month(month)}',
                value: context.strings.liters(liters),
                sub: [context.tr('home.daysLogged', {'days': days}), if (pendingText != null) pendingText].join('  ·  '),
              ),
              AmountLine(totals: snap.data, vendorId: _uid),
            ]);
          },
        ),
      ),
      SectionTitle(context.tr('home.today', {'date': context.strings.date(_today)})),
      for (final slot in shown) _slotCard(context, slot, todayEntries[slot], todayPending[slot]),
      const SizedBox(height: 12),
      if (SlotRules.freeSlots(used).isEmpty)
        Padding(padding: const EdgeInsets.all(16), child: Text(context.tr('home.allLogged'), textAlign: TextAlign.center))
      else ...[
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: BigButton(label: context.tr('home.logDelivery'), icon: Icons.add_a_photo, onPressed: () => _openLog())),
        if (SlotRules.canAddExtra(used))
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: BigButton(label: context.tr('home.addExtra'), icon: Icons.add, outlined: true, onPressed: () => _openLog(SlotRules.freeSlots(used).firstWhere((s) => s.isExtra))),
          ),
      ],
    ]);
  }

  Widget _slotCard(BuildContext context, Slot slot, Entry? entry, DraftEntry? pending) {
    final label = context.tr('slot.${slot.name}');
    if (entry != null) {
      return Card(
        child: ListTile(
          leading: const Icon(Icons.check_circle, color: Colors.green, size: 32),
          title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Wrap(spacing: 6, children: [
            Text(context.tr('home.slot.logged')),
            if (entry.edited) FlagChip('edited'),
            if (entry.adminEntered) FlagChip('admin_entered'),
          ]),
          trailing: Text(context.strings.liters(entry.liters), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EntryDetailScreen(entryId: entry.id))),
        ),
      );
    }
    if (pending != null) {
      return Card(
        child: ListTile(
          leading: const Icon(Icons.cloud_upload_outlined, color: Colors.orange, size: 32),
          title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(context.tr('home.slot.pending')),
          trailing: Text(context.strings.liters(pending.liters), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        ),
      );
    }
    return Card(
      child: ListTile(
        leading: const Icon(Icons.radio_button_unchecked, size: 32),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(context.tr('home.slot.notLogged')),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _openLog(slot),
      ),
    );
  }
}

/// Shows how many deliveries are waiting to upload (with an "Upload now" button) and how many need the vendor's decision (OFF-006).
// @req OFF-006, OFF-004
class _SyncBanners extends StatelessWidget {
  const _SyncBanners();

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      StreamBuilder<int>(
        stream: svc.pending.watchCount().asyncMap((_) => svc.pendingEntryCount()),
        builder: (context, snap) {
          final count = snap.data ?? 0;
          if (count == 0) return const SizedBox.shrink();
          return Material(
            color: const Color(0xFFFFF3E0),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(children: [
                const Icon(Icons.cloud_upload_outlined, color: Color(0xFFB45309)),
                const SizedBox(width: 12),
                Expanded(child: Text(context.tr('sync.pendingBanner', {'count': count}))),
                TextButton(onPressed: () => svc.sync.syncNow(force: true), child: Text(context.tr('sync.uploadNow'))),
              ]),
            ),
          );
        },
      ),
      StreamBuilder<int>(
        stream: svc.pending.watchAttentionCount(),
        builder: (context, snap) {
          final count = snap.data ?? 0;
          if (count == 0) return const SizedBox.shrink();
          return Material(
            color: const Color(0xFFFDECEA),
            child: ListTile(
              dense: true,
              leading: const Icon(Icons.warning_amber, color: Color(0xFFB3261E)),
              title: Text(context.tr('sync.attentionBanner', {'count': count})),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AttentionScreen())),
            ),
          );
        },
      ),
    ]);
  }
}
