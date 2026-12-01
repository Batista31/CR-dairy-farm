// Implements: UI-000, OFF-007
import 'package:flutter/material.dart';

import 'strings.dart';
import 'widgets.dart';

// @req UI-000
class ShellTab {
  const ShellTab({required this.labelKey, required this.icon, required this.selectedIcon, required this.builder});

  final String labelKey;
  final IconData icon;
  final IconData selectedIcon;
  final WidgetBuilder builder;
}

/// Bottom navigation used by both roles: Vendor (Home, History, Charts, Settings) and Admin (Home, Vendors, Daily, Reports, Settings).
// @req UI-000
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.tabs});

  final List<ShellTab> tabs;

  @override
  State<AppShell> createState() => _AppShellState();
}

// @req UI-000
class _AppShellState extends State<AppShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        const OfflineBanner(),
        Expanded(
          child: IndexedStack(index: _index, children: [for (final t in widget.tabs) Builder(builder: t.builder)]),
        ),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          for (final t in widget.tabs) NavigationDestination(icon: Icon(t.icon), selectedIcon: Icon(t.selectedIcon), label: context.tr(t.labelKey)),
        ],
      ),
    );
  }
}
