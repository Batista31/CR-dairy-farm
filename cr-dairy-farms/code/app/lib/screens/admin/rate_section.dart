// Implements: PRC-001, PRC-002, PRC-004, PRC-006
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/ist.dart';
import '../../core/money.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services.dart';

/// On the vendor's page: the price per liter and its history, with "Set price" and "Stop pricing". If no price is set, only liters
/// are shown anywhere (PRC-003). This is a display figure only: there are no payments, dues or invoices (PRC-006).
// @req PRC-001, PRC-002, PRC-004, PRC-006
class RateSection extends StatelessWidget {
  const RateSection({super.key, required this.vendor});

  final Vendor vendor;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<RateRecord>>(
      stream: svc.rates.watch(vendor.uid),
      builder: (context, snap) {
        final rates = snap.data ?? const <RateRecord>[];
        final open = rates.where((r) => r.effectiveTo == null).toList();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SectionTitle(context.tr('rate.title')),
          if (rates.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(context.tr('rate.none')))
          else
            Card(
              child: Column(children: [
                for (final r in rates)
                  ListTile(
                    dense: true,
                    title: Text(context.tr('rate.perLiter', {'rate': Money.format(r.ratePerLiter)}), style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(r.effectiveTo == null ? context.tr('rate.from', {'date': context.strings.date(r.effectiveFrom)}) : '${context.tr('rate.from', {'date': context.strings.date(r.effectiveFrom)})} · ${context.tr('rate.until', {'date': context.strings.date(r.effectiveTo!)})}'),
                  ),
              ]),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(children: [
              Expanded(child: OutlinedButton(onPressed: () => _set(context), child: Text(context.tr('rate.set')))),
              if (open.isNotEmpty) ...[const SizedBox(width: 12), Expanded(child: OutlinedButton(onPressed: () => _end(context, open.first), child: Text(context.tr('rate.end'))))],
            ]),
          ),
        ]);
      },
    );
  }

  Future<void> _set(BuildContext context) async {
    final controller = TextEditingController();
    var from = Ist.today();
    final result = await showDialog<({double rate, String from})>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final parsed = Money.parseRate(controller.text);
          return AlertDialog(
            title: Text(ctx.tr('rate.set')),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: controller,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: ctx.tr('rate.fieldLabel'), errorText: controller.text.isNotEmpty && parsed == null ? ctx.tr('rate.invalid') : null),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_today),
                label: Text('${ctx.tr('rate.startDate')}: ${ctx.strings.date(from)}'),
                onPressed: () async {
                  final p = from.split('-').map(int.parse).toList();
                  final picked = await showDatePicker(context: ctx, initialDate: DateTime(p[0], p[1], p[2]), firstDate: DateTime(2020), lastDate: DateTime.now().add(const Duration(days: 365)));
                  if (picked != null) setState(() => from = '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}');
                },
              ),
            ]),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: Text(ctx.tr('action.cancel'))),
              FilledButton(onPressed: parsed == null ? null : () => Navigator.pop(ctx, (rate: parsed, from: from)), child: Text(ctx.tr('action.save'))),
            ],
          );
        },
      ),
    );
    if (result == null || !context.mounted) return;
    await runAction(context, () => svc.api.setRate(vendorId: vendor.uid, ratePerLiter: result.rate, effectiveFrom: result.from), successMessage: context.tr('rate.saved'));
  }

  Future<void> _end(BuildContext context, RateRecord open) async {
    final p = Ist.today().split('-').map(int.parse).toList();
    final picked = await showDatePicker(
      context: context,
      helpText: context.tr('rate.endTitle'),
      initialDate: DateTime(p[0], p[1], p[2]),
      firstDate: DateTime.parse(open.effectiveFrom).add(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked == null || !context.mounted) return;
    final from = '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    await runAction(context, () => svc.api.endRate(vendorId: vendor.uid, from: from), successMessage: context.tr('rate.ended'));
  }
}
