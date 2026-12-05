// Implements: UI-016, OFF-004
import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/ids.dart';
import '../../core/ist.dart';
import '../../core/slot_rules.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../data/pending_store.dart';
import '../../services.dart';

/// UI-016: deliveries that could not be saved. When the slot was already logged meanwhile, the vendor sees both values and can save
/// theirs in another free slot of the same day, or discard it (OFF-004).
// @req UI-016, OFF-004
class AttentionScreen extends StatefulWidget {
  const AttentionScreen({super.key});

  @override
  State<AttentionScreen> createState() => _AttentionScreenState();
}

// @req UI-016, OFF-004
class _AttentionScreenState extends State<AttentionScreen> {
  late Future<List<AttentionItem>> _items = _load();

  Future<List<AttentionItem>> _load() async => (await svc.pending.attention()).where((a) => a.draft.vendorId == svc.session.uid).toList();

  void _reload() => setState(() {
        _items = _load();
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('attention.title'))),
      body: FutureBuilder<List<AttentionItem>>(
        future: _items,
        builder: (context, snap) {
          if (!snap.hasData) return const LoadingView();
          if (snap.data!.isEmpty) return EmptyView(message: context.tr('attention.empty'));
          return ListView(children: [for (final item in snap.data!) _AttentionCard(item: item, onChanged: _reload)]);
        },
      ),
    );
  }
}

// @req UI-016, OFF-004
class _AttentionCard extends StatefulWidget {
  const _AttentionCard({required this.item, required this.onChanged});

  final AttentionItem item;
  final VoidCallback onChanged;

  @override
  State<_AttentionCard> createState() => _AttentionCardState();
}

// @req UI-016, OFF-004
class _AttentionCardState extends State<_AttentionCard> {
  late Future<List<Slot>> _free = _freeSlots();
  Slot? _choice;
  bool _busy = false;

  /// Slots still free on the delivery's date, from the server's records and from other waiting deliveries.
  Future<List<Slot>> _freeSlots() async {
    final d = widget.item.draft;
    final used = <Slot>{};
    try {
      final entries = await svc.entries.watchVendorMonth(d.vendorId, Ist.monthOfDate(d.date)).first.timeout(const Duration(seconds: 5));
      used.addAll(entries.where((e) => e.date == d.date && e.counts).map((e) => e.slot));
    } catch (_) {}
    used.addAll((await svc.pending.all()).where((p) => p.vendorId == d.vendorId && p.date == d.date).map((p) => p.slot));
    return SlotRules.freeSlots(used);
  }

  Future<void> _saveInOtherSlot(Slot slot) async {
    setState(() => _busy = true);
    final old = widget.item.draft;
    final moved = old.copyWith(slot: slot, clientRequestId: newRequestId(), revision: 1, offline: true);
    await svc.pending.enqueue(moved);
    await svc.pending.resolveAttention(old.clientRequestId);
    svc.sync.syncNow(force: true);
    widget.onChanged();
  }

  Future<void> _discard() async {
    final ok = await showConfirmDialog(context, title: context.tr('attention.discardConfirm'), confirmLabel: context.tr('attention.discard'));
    if (!ok) return;
    try {
      final f = File(widget.item.draft.photoFile);
      if (await f.exists()) await f.delete();
    } catch (_) {}
    await svc.pending.resolveAttention(widget.item.draft.clientRequestId);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final d = item.draft;
    final conflict = item.kind == 'conflict';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(conflict ? context.tr('attention.conflictTitle') : context.tr('attention.failed'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('${context.strings.date(d.date)} · ${context.tr('slot.${d.slot.name}')}'),
          const SizedBox(height: 8),
          SizedBox(height: 140, child: Image.file(File(d.photoFile), fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, size: 48))),
          const SizedBox(height: 8),
          Text(context.tr('attention.yours', {'liters': context.strings.liters(d.liters)}), style: const TextStyle(fontWeight: FontWeight.w600)),
          if (conflict && item.existingId != null)
            StreamBuilder<Entry?>(
              stream: svc.entries.watch(item.existingId!),
              builder: (context, snap) => snap.data == null ? const SizedBox.shrink() : Text(context.tr('attention.farmRecord', {'liters': context.strings.liters(snap.data!.liters)})),
            ),
          if (!conflict && item.errorKey != null) Text(context.tr(item.errorKey!), style: TextStyle(color: Theme.of(context).colorScheme.error)),
          if (conflict)
            FutureBuilder<List<Slot>>(
              future: _free,
              builder: (context, snap) {
                final free = snap.data ?? const <Slot>[];
                if (!snap.hasData) return const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator());
                if (free.isEmpty) return Padding(padding: const EdgeInsets.only(top: 8), child: Text(context.tr('attention.noFreeSlot')));
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const SizedBox(height: 8),
                  Text(context.tr('attention.useSlot'), style: Theme.of(context).textTheme.titleSmall),
                  Wrap(spacing: 8, children: [for (final s in free) ChoiceChip(label: Text(context.tr('slot.${s.name}')), selected: _choice == s, onSelected: _busy ? null : (_) => setState(() => _choice = s))]),
                  const SizedBox(height: 8),
                  BigButton(label: context.tr('action.save'), busy: _busy, onPressed: _choice == null ? null : () => _saveInOtherSlot(_choice!)),
                ]);
              },
            ),
          const SizedBox(height: 8),
          TextButton(onPressed: _busy ? null : _discard, child: Text(context.tr('attention.discard'), style: TextStyle(color: Theme.of(context).colorScheme.error))),
        ]),
      ),
    );
  }
}
