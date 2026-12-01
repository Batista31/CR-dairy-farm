// Implements: UI-000
import 'package:flutter/material.dart';

import '../../core/app_shell.dart';
import '../common/settings_screen.dart';
import 'admin_home_screen.dart';
import 'admin_settings_section.dart';
import 'daily_screen.dart';
import 'reports_screen.dart';
import 'vendors_screen.dart';

/// Admin navigation: Home, Vendors, Daily, Reports, Settings (UI-000). Approvals, edits to review, missed deliveries and alerts open
/// from the badges on the admin Home screen.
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
