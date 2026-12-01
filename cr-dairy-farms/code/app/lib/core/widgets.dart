// Implements: UI-040, NFR-006, ADB-006, OFF-007, VDB-002
import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';

import 'ist.dart';
import 'strings.dart';
import 'theme.dart';

/// Full-width primary action with a large touch target.
// @req UI-040
class BigButton extends StatelessWidget {
  const BigButton({super.key, required this.label, required this.onPressed, this.icon, this.outlined = false, this.busy = false});

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool outlined;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final child = busy
        ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(strokeWidth: 3))
        : Row(mainAxisSize: MainAxisSize.min, children: [if (icon != null) ...[Icon(icon), const SizedBox(width: 8)], Flexible(child: Text(label, textAlign: TextAlign.center))]);
    final cb = busy ? null : onPressed;
    return SizedBox(
      width: double.infinity,
      child: outlined ? OutlinedButton(onPressed: cb, child: child) : FilledButton(onPressed: cb, child: child),
    );
  }
}

// @req UI-040
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      );
}

/// A big number with a caption, used on both dashboards.
// @req UI-040
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.sub, this.onTap, this.badge = 0});

  final String label;
  final String value;
  final String? sub;
  final VoidCallback? onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
              if (badge > 0) Badge.count(count: badge),
            ]),
            const SizedBox(height: 6),
            Text(value, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            if (sub != null) Text(sub!, style: theme.textTheme.bodySmall),
          ]),
        ),
      ),
    );
  }
}

// @req UI-040
class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'active' => AppTheme.seed,
      'pending' => AppTheme.warning,
      _ => AppTheme.danger,
    };
    return Chip(
      label: Text(context.tr('status.$status'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      backgroundColor: color,
      visualDensity: VisualDensity.compact,
    );
  }
}

/// Small label for an entry flag (edited, admin entered, GPS unavailable, ...).
// @req ADB-006
class FlagChip extends StatelessWidget {
  const FlagChip(this.flag, {super.key});
  final String flag;

  @override
  Widget build(BuildContext context) => Chip(
        label: Text(context.tr('flag.$flag')),
        visualDensity: VisualDensity.compact,
        backgroundColor: flag == 'voided' ? const Color(0xFFFDECEA) : const Color(0xFFFFF4E5),
      );
}

// @req UI-040
class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) => const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()));
}

// @req UI-040
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, this.message, this.onRetry});
  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.error_outline, size: 48, color: AppTheme.danger),
            const SizedBox(height: 12),
            Text(message ?? context.tr('state.error'), textAlign: TextAlign.center),
            if (onRetry != null) ...[const SizedBox(height: 12), OutlinedButton(onPressed: onRetry, child: Text(context.tr('action.retry')))],
          ]),
        ),
      );
}

// @req UI-040
class EmptyView extends StatelessWidget {
  const EmptyView({super.key, this.message});
  final String? message;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(message ?? context.tr('state.empty'), textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
        ),
      );
}

/// Shows "You are offline" while the phone has no connection; screens keep showing their last loaded data.
// @req OFF-007
class OfflineBanner extends StatefulWidget {
  const OfflineBanner({super.key});

  @override
  State<OfflineBanner> createState() => _OfflineBannerState();
}

// @req OFF-007
class _OfflineBannerState extends State<OfflineBanner> {
  StreamSubscription<List<ConnectivityResult>>? _sub;
  bool _offline = false;

  @override
  void initState() {
    super.initState();
    Connectivity().checkConnectivity().then(_update);
    _sub = Connectivity().onConnectivityChanged.listen(_update);
  }

  void _update(List<ConnectivityResult> results) {
    final offline = results.isEmpty || results.every((r) => r == ConnectivityResult.none);
    if (mounted && offline != _offline) setState(() => _offline = offline);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_offline) return const SizedBox.shrink();
    return Material(
      color: AppTheme.warning,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(children: [
            const Icon(Icons.cloud_off, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(child: Text(context.tr('state.offline'), style: const TextStyle(color: Colors.white))),
          ]),
        ),
      ),
    );
  }
}

/// Asks for a reason of at least [minLength] characters. Returns null if cancelled.
// @req UI-040
Future<String?> showReasonDialog(BuildContext context, {required String title, required String confirmLabel, int minLength = 5, bool required = true, String? hint}) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final text = controller.text.trim();
        final valid = !required && text.isEmpty || text.length >= minLength;
        return AlertDialog(
          title: Text(title),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLines: 3,
            maxLength: 200,
            decoration: InputDecoration(hintText: hint, helperText: required ? ctx.tr('validation.reasonMin', {'min': minLength}) : null),
            onChanged: (_) => setState(() {}),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(ctx.tr('action.cancel'))),
            FilledButton(onPressed: valid ? () => Navigator.pop(ctx, text) : null, child: Text(confirmLabel)),
          ],
        );
      },
    ),
  );
}

// @req UI-040
Future<bool> showConfirmDialog(BuildContext context, {required String title, String? message, required String confirmLabel}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: message == null ? null : Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.tr('action.cancel'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(confirmLabel)),
      ],
    ),
  );
  return ok ?? false;
}

/// Previous / next month control. Defaults to the current IST month; never goes past it or before [minMonth].
// @req VDB-002
class MonthSwitcher extends StatelessWidget {
  const MonthSwitcher({super.key, required this.month, required this.onChanged, this.minMonth});

  final String month;
  final ValueChanged<String> onChanged;
  final String? minMonth;

  @override
  Widget build(BuildContext context) {
    final current = Ist.monthKey(Ist.now());
    final canBack = minMonth == null || month.compareTo(minMonth!) > 0;
    final canForward = month.compareTo(current) < 0;
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      IconButton(iconSize: 32, onPressed: canBack ? () => onChanged(Ist.shiftMonth(month, -1)) : null, icon: const Icon(Icons.chevron_left)),
      SizedBox(width: 160, child: Text(context.strings.month(month), textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium)),
      IconButton(iconSize: 32, onPressed: canForward ? () => onChanged(Ist.shiftMonth(month, 1)) : null, icon: const Icon(Icons.chevron_right)),
    ]);
  }
}
