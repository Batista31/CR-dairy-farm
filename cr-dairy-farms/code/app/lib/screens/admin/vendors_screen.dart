// Implements: UI-021, VMG-001
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/ist.dart';
import '../../core/strings.dart';
import '../../core/vendor_filter.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services.dart';
import 'vendor_detail_screen.dart';

/// UI-021: every vendor with a status filter, search, and this month's liters.
// @req UI-021, VMG-001
class VendorsScreen extends StatefulWidget {
  const VendorsScreen({super.key});

  @override
  State<VendorsScreen> createState() => _VendorsScreenState();
}

// @req UI-021, VMG-001
class _VendorsScreenState extends State<VendorsScreen> {
  static const List<String?> _statuses = [null, 'active', 'pending', 'rejected', 'deactivated'];
  String? _status;
  String _query = '';
  late final String _month = Ist.monthKey(Ist.now());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('vendors.title'))),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: context.tr('vendors.search')),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
        SizedBox(
          height: 56,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final s in _statuses)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                  child: ChoiceChip(label: Text(s == null ? context.tr('vendors.all') : context.tr('status.$s')), selected: _status == s, onSelected: (_) => setState(() => _status = s)),
                ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<List<Vendor>>(
            stream: svc.vendors.watchAll(),
            builder: (context, vendorsSnap) {
              if (vendorsSnap.hasError) return ErrorView(message: errorText(context, vendorsSnap.error!));
              if (!vendorsSnap.hasData) return const LoadingView();
              final vendors = filterVendors(vendorsSnap.data!, status: _status, query: _query);
              if (vendors.isEmpty) return EmptyView(message: context.tr('vendors.empty'));
              return StreamBuilder<List<MonthlyTotals>>(
                stream: svc.totals.watchAllVendorsMonth(_month),
                builder: (context, totalsSnap) {
                  final totals = {for (final t in totalsSnap.data ?? const <MonthlyTotals>[]) t.vendorId: t};
                  return ListView.separated(
                    itemCount: vendors.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final v = vendors[i];
                      final liters = totals[v.uid]?.liters ?? 0;
                      return ListTile(
                        title: Text(v.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${v.shopName}\n${v.phone}'),
                          Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                            Text(context.strings.liters(liters), style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text(context.tr('vendors.thisMonth'), style: Theme.of(context).textTheme.bodySmall),
                          ]),
                        ]),
                        isThreeLine: true,
                        trailing: StatusChip(v.status),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => VendorDetailScreen(vendorId: v.uid))),
                      );
                    },
                  );
                },
              );
            },
          ),
        ),
      ]),
    );
  }
}
