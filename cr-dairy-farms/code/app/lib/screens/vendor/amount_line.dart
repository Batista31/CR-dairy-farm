// Implements: VDB-004, PRC-003, PRC-005
import 'package:flutter/material.dart';

import '../../core/money.dart';
import '../../core/strings.dart';
import '../../data/models.dart';
import '../../services.dart';

/// The vendor's month amount and current price per liter. It appears only when every entry of the month has a rate; with no rate
/// (or a month that is only partly priced) nothing about money is shown at all (VDB-004, PRC-003, PRC-005).
// @req VDB-004, PRC-003, PRC-005
class AmountLine extends StatelessWidget {
  const AmountLine({super.key, required this.totals, required this.vendorId});

  final MonthlyTotals? totals;
  final String vendorId;

  @override
  Widget build(BuildContext context) {
    final t = totals;
    if (t == null || !t.showAmount) return const SizedBox.shrink();
    return StreamBuilder<List<RateRecord>>(
      stream: svc.rates.watch(vendorId),
      builder: (context, snap) {
        final current = (snap.data ?? const <RateRecord>[]).where((r) => r.effectiveTo == null).toList();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.currency_rupee),
              title: Text(context.tr('money.amount', {'amount': Money.format(t.amount!)}), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              subtitle: current.isEmpty ? null : Text(context.tr('rate.perLiter', {'rate': Money.format(current.first.ratePerLiter)})),
            ),
          ),
        );
      },
    );
  }
}
