// Implements: GEN-003, UI-001
import 'package:flutter/material.dart';

import 'boot.dart';

/// Shows the start-up screen at once, then starts the services behind it (see boot.dart).
// @req GEN-003, UI-001
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BootApp());
}
