// Implements: UI-022, ADB-003, REG-005, REG-006, REG-007, VMG-002, VMG-003, VMG-004
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services.dart';
import 'audit_screen.dart';
import 'edit_vendor_screen.dart';

/// UI-022: profile, status and its history (including earlier rejection reasons, REG-007) and the admin's actions on one vendor.
/// Later checklist items add the month grid, rate, log-on-behalf and chart sections here.
// @req UI-022, ADB-003, REG-007
class VendorDetailScreen extends StatelessWidget {
  const VendorDetailScreen({super.key, required this.vendorId});

  final String vendorId;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Vendor?>(
      stream: svc.vendors.watch(vendorId),
      builder: (context, snap) {
        final vendor = snap.data;
        return Scaffold(
          appBar: AppBar(title: Text(vendor?.name ?? context.tr('vendor.title'))),
          body: snap.hasError
              ? ErrorView(message: errorText(context, snap.error!))
              : vendor == null
                  ? const LoadingView()
                  : ListView(padding: const EdgeInsets.only(bottom: 24), children: _sections(context, vendor)),
        );
      },
    );
  }

  List<Widget> _sections(BuildContext context, Vendor v) {
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Row(children: [
          Expanded(child: Text(v.shopName, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
          StatusChip(v.status),
        ]),
      ),
      SectionTitle(context.tr('vendor.profile')),
      Card(
        child: Column(children: [
          _row(context, 'field.name', v.name),
          _row(context, 'field.shop', v.shopName),
          _row(context, 'field.address', v.address),
          _row(context, 'field.area', v.area),
          _row(context, 'field.phone', v.phone),
        ]),
      ),
      Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: BigButton(label: context.tr('vendor.edit'), icon: Icons.edit, outlined: true, onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EditVendorScreen(vendor: v))))),
      if (v.status == 'pending') ..._pendingActions(context, v),
      if (v.status == 'active')
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: BigButton(label: context.tr('vendor.deactivate'), icon: Icons.block, outlined: true, onPressed: () => _deactivate(context, v))),
      if (v.status == 'deactivated')
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: BigButton(label: context.tr('vendor.reactivate'), icon: Icons.restart_alt, onPressed: () => _reactivate(context, v))),
      SectionTitle(context.tr('vendor.history')),
      Card(
        child: Column(children: [
          for (final h in v.statusHistory.reversed)
            ListTile(
              dense: true,
              leading: const Icon(Icons.circle, size: 10),
              title: Text(context.tr('status.${h.status}')),
              subtitle: Text([if (h.at != null) context.strings.dateTime(h.at!), if (h.reason != null && h.reason!.isNotEmpty) h.reason!].join('\n')),
            ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: BigButton(label: context.tr('audit.title'), icon: Icons.history, outlined: true, onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AuditScreen(vendorId: v.uid)))),
      ),
    ];
  }

  List<Widget> _pendingActions(BuildContext context, Vendor v) => [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => _reject(context, v), child: Text(context.tr('approvals.reject')))),
            const SizedBox(width: 12),
            Expanded(child: FilledButton(onPressed: () => runAction(context, () => svc.api.reviewVendor(vendorId: v.uid, action: 'approve'), successMessage: context.tr('approvals.approved', {'name': v.name})), child: Text(context.tr('approvals.approve')))),
          ]),
        ),
      ];

  Widget _row(BuildContext context, String labelKey, String value) => ListTile(
        dense: true,
        title: Text(context.tr(labelKey), style: Theme.of(context).textTheme.bodySmall),
        subtitle: Text(value.isEmpty ? context.tr('common.noValue') : value, style: Theme.of(context).textTheme.bodyLarge),
      );

  Future<void> _reject(BuildContext context, Vendor v) async {
    final reason = await showReasonDialog(context, title: context.tr('approvals.rejectTitle'), confirmLabel: context.tr('approvals.reject'), hint: context.tr('approvals.rejectHint'));
    if (reason == null || !context.mounted) return;
    await runAction(context, () => svc.api.reviewVendor(vendorId: v.uid, action: 'reject', reason: reason), successMessage: context.tr('approvals.rejected', {'name': v.name}));
  }

  /// Deactivation asks for confirmation and takes an optional reason (VMG-003).
  Future<void> _deactivate(BuildContext context, Vendor v) async {
    final reason = await showReasonDialog(
      context,
      title: context.tr('vendor.deactivateTitle', {'name': v.name}),
      confirmLabel: context.tr('vendor.deactivate'),
      required: false,
      hint: context.tr('vendor.deactivateHint'),
    );
    if (reason == null || !context.mounted) return;
    await runAction(context, () => svc.api.reviewVendor(vendorId: v.uid, action: 'deactivate', reason: reason.isEmpty ? null : reason), successMessage: context.tr('vendor.deactivated', {'name': v.name}));
  }

  Future<void> _reactivate(BuildContext context, Vendor v) async {
    await runAction(context, () => svc.api.reviewVendor(vendorId: v.uid, action: 'reactivate'), successMessage: context.tr('vendor.reactivated', {'name': v.name}));
  }
}
