// Implements: UI-005, UI-006, UI-007, REG-003, REG-006, REG-007, VMG-003
import 'package:flutter/material.dart';

import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../services.dart';
import 'signup_screen.dart';

// @req UI-005, UI-006, UI-007
class _StatusScaffold extends StatelessWidget {
  const _StatusScaffold({required this.icon, required this.title, required this.children});

  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('app.name'))),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(24), children: [
          Icon(icon, size: 64, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 12),
          Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          ...children,
          const SizedBox(height: 16),
          TextButton(onPressed: svc.session.signOut, child: Text(context.tr('settings.logout'))),
        ]),
      ),
    );
  }
}

// @req UI-005, UI-006
class _VendorDetails extends StatelessWidget {
  const _VendorDetails(this.vendor);
  final Vendor vendor;

  @override
  Widget build(BuildContext context) {
    Widget row(String key, String value) => ListTile(dense: true, title: Text(context.tr(key), style: Theme.of(context).textTheme.bodySmall), subtitle: Text(value.isEmpty ? '—' : value, style: Theme.of(context).textTheme.bodyLarge));
    return Card(
      margin: EdgeInsets.zero,
      child: Column(children: [
        row('field.name', vendor.name),
        row('field.shop', vendor.shopName),
        row('field.address', vendor.address),
        row('field.area', vendor.area),
        row('field.phone', vendor.phone),
      ]),
    );
  }
}

/// UI-005: a pending vendor sees what they submitted and can refresh; they cannot log entries (REG-003).
// @req UI-005, REG-003
class PendingScreen extends StatelessWidget {
  const PendingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: svc.session,
      builder: (context, _) {
        final vendor = svc.session.vendor;
        return _StatusScaffold(icon: Icons.hourglass_top, title: context.tr('pending.title'), children: [
          Text(context.tr('pending.message'), textAlign: TextAlign.center),
          const SizedBox(height: 16),
          if (vendor != null) ...[SectionTitle(context.tr('pending.details')), _VendorDetails(vendor)],
          const SizedBox(height: 16),
          BigButton(label: context.tr('action.refresh'), icon: Icons.refresh, onPressed: svc.session.refresh),
        ]);
      },
    );
  }
}

/// UI-006: shows the admin's reason and lets the vendor correct the details and submit again (REG-006, REG-007).
// @req UI-006, REG-006, REG-007
class RejectedScreen extends StatelessWidget {
  const RejectedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: svc.session,
      builder: (context, _) {
        final vendor = svc.session.vendor;
        return _StatusScaffold(icon: Icons.cancel_outlined, title: context.tr('rejected.title'), children: [
          Text(context.tr('rejected.message'), textAlign: TextAlign.center),
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            color: const Color(0xFFFDECEA),
            child: ListTile(title: Text(context.tr('rejected.reason')), subtitle: Text(vendor?.statusReason ?? '—', style: Theme.of(context).textTheme.bodyLarge)),
          ),
          const SizedBox(height: 16),
          BigButton(
            label: context.tr('rejected.resubmit'),
            icon: Icons.edit,
            onPressed: vendor == null ? null : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SignupScreen(initial: vendor))),
          ),
        ]);
      },
    );
  }
}

/// UI-007: a deactivated vendor can only read this notice (VMG-003).
// @req UI-007, VMG-003
class DeactivatedScreen extends StatelessWidget {
  const DeactivatedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _StatusScaffold(icon: Icons.block, title: context.tr('deactivated.title'), children: [
      Text(context.tr('deactivated.message'), textAlign: TextAlign.center),
      const SizedBox(height: 16),
      BigButton(label: context.tr('action.refresh'), icon: Icons.refresh, onPressed: svc.session.refresh),
    ]);
  }
}
