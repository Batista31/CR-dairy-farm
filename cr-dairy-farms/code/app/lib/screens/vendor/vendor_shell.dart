// Implements: UI-000
import 'package:flutter/material.dart';

import '../../core/app_shell.dart';
import '../common/settings_screen.dart';
import 'charts_screen.dart';
import 'history_screen.dart';
import 'vendor_home_screen.dart';

/// Vendor navigation: Home, History, Charts, Settings (UI-000). Tabs other than Settings are added in later checklist items.
// @req UI-000
class VendorShell extends StatelessWidget {
  const VendorShell({super.key});

  @override
  Widget build(BuildContext context) {
    return AppShell(tabs: [
      ShellTab(labelKey: 'nav.home', icon: Icons.home_outlined, selectedIcon: Icons.home, builder: (_) => const VendorHomeScreen()),
      ShellTab(labelKey: 'nav.history', icon: Icons.calendar_month_outlined, selectedIcon: Icons.calendar_month, builder: (_) => const HistoryScreen()),
      ShellTab(labelKey: 'nav.charts', icon: Icons.bar_chart_outlined, selectedIcon: Icons.bar_chart, builder: (_) => const ChartsScreen()),
      ShellTab(labelKey: 'nav.settings', icon: Icons.settings_outlined, selectedIcon: Icons.settings, builder: (_) => const SettingsScreen()),
    ]);
  }
}

// @req UI-000
class _Pending extends StatelessWidget {
  const _Pending(this.labelKey);
  final String labelKey;

  @override
  Widget build(BuildContext context) => const Scaffold(body: SizedBox.expand());
}
