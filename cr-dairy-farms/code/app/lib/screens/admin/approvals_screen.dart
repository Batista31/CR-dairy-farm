// Implements: UI-023, REG-004, REG-005, REG-006
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/ist.dart';
import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services.dart';

/// UI-023: pending sign-ups, oldest first, with Approve and Reject (a reason of at least 5 characters is required to reject).
// @req UI-023, REG-004, REG-005, REG-006
class ApprovalsScreen extends StatefulWidget {
  const ApprovalsScreen({super.key});

  @override
  State<ApprovalsScreen> createState() => _ApprovalsScreenState();
}

// @req UI-023, REG-004, REG-005, REG-006
class _ApprovalsScreenState extends State<ApprovalsScreen> {
  final Set<String> _busy = {};

  Future<void> _approve(Vendor v) async {
    setState(() => _busy.add(v.uid));
    await runAction(context, () => svc.api.reviewVendor(vendorId: v.uid, action: 'approve'), successMessage: context.tr('approvals.approved', {'name': v.name}));
    if (mounted) setState(() => _busy.remove(v.uid));
  }

  Future<void> _reject(Vendor v) async {
    final reason = await showReasonDialog(context, title: context.tr('approvals.rejectTitle'), confirmLabel: context.tr('approvals.reject'), hint: context.tr('approvals.rejectHint'));
    if (reason == null || !mounted) return;
    setState(() => _busy.add(v.uid));
    await runAction(context, () => svc.api.reviewVendor(vendorId: v.uid, action: 'reject', reason: reason), successMessage: context.tr('approvals.rejected', {'name': v.name}));
    if (mounted) setState(() => _busy.remove(v.uid));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('approvals.title'))),
      body: StreamBuilder<List<Vendor>>(
        stream: svc.vendors.watchPending(),
        builder: (context, snap) {
          if (snap.hasError) return ErrorView(message: errorText(context, snap.error!));
          if (!snap.hasData) return const LoadingView();
          final pending = snap.data!;
          if (pending.isEmpty) return EmptyView(message: context.tr('approvals.empty'));
          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: pending.length,
            itemBuilder: (context, i) => _card(context, pending[i]),
          );
        },
      ),
    );
  }

  Widget _card(BuildContext context, Vendor v) {
    final busy = _busy.contains(v.uid);
    final when = v.createdAt == null ? '' : context.strings.dateTime(v.createdAt!);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(v.name, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          Text(v.shopName, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(v.address),
          if (v.area.isNotEmpty) Text(v.area),
          const SizedBox(height: 4),
          Text(v.phone, style: const TextStyle(fontWeight: FontWeight.w600)),
          if (when.isNotEmpty) Text(context.tr('approvals.signedUp', {'when': when}), style: Theme.of(context).textTheme.bodySmall),
          if (v.statusHistory.any((h) => h.status == 'rejected'))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                v.statusHistory.where((h) => h.status == 'rejected').map((h) => '${context.tr('status.rejected')}: ${h.reason ?? ''}').join('\n'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: busy ? null : () => _reject(v), child: Text(context.tr('approvals.reject')))),
            const SizedBox(width: 12),
            Expanded(child: FilledButton(onPressed: busy ? null : () => _approve(v), child: busy ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 3)) : Text(context.tr('approvals.approve')))),
          ]),
        ]),
      ),
    );
  }
}
