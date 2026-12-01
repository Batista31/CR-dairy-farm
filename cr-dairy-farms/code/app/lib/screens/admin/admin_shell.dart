// Implements: UI-000
import 'package:flutter/material.dart';

import '../../core/app_shell.dart';
import '../common/settings_screen.dart';
import 'admin_home_screen.dart';
import 'admin_settings_section.dart';
import 'daily_screen.dart';
import 'reports_screen.dart';
import 'vendors_screen.dart';

/// Admin navigation: Home, Vendors, Daily, Reports, Settings (UI-000). Tabs other than Settings are added in later checklist items.
// @req UI-000
class AdminShell extends StatelessWidget {
  const AdminShell({super.key});

  @override
  Widget build(BuildContext context) {
    return AppShell(tabs: [
      ShellTab(labelKey: 'nav.home', icon: Icons.dashboard_outlined, selectedIcon: Icons.dashboard, builder: (_) => const AdminHomeScreen()),
      ShellTab(labelKey: 'nav.vendors', icon: Icons.store_outlined, selectedIcon: Icons.store, builder: (_) => const VendorsScreen()),
      ShellTab(labelKey: 'nav.daily', icon: Icons.today_outlined, selectedIcon: Icons.today, builder: (_) => const DailyScreen()),
      ShellTab(labelKey: 'nav.reports', icon: Icons.description_outlined, selectedIcon: Icons.description, builder: (_) => const ReportsScreen()),
      ShellTab(labelKey: 'nav.settings', icon: Icons.settings_outlined, selectedIcon: Icons.settings, builder: (_) => const SettingsScreen(extra: [AdminSettingsSection()])),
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
