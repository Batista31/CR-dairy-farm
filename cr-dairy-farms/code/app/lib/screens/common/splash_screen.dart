// Implements: UI-001, GEN-001
import 'package:flutter/material.dart';

import '../../core/strings.dart';

/// UI-001: app name and a spinner while the session and account status are being checked.
// @req UI-001, GEN-001
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.primary,
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.water_drop, size: 72, color: scheme.onPrimary),
          const SizedBox(height: 16),
          Text(context.tr('app.name'), style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: scheme.onPrimary)),
          const SizedBox(height: 32),
          CircularProgressIndicator(color: scheme.onPrimary),
        ]),
      ),
    );
  }
}
