// Implements: NTF-009
import 'package:flutter/widgets.dart';
import 'package:flutter/material.dart';

/// Keys that let code outside a screen (a tapped notification, a message that arrives while the app is open) open a screen or
/// show a message.
// @req NTF-009
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

// @req NTF-009
final GlobalKey<ScaffoldMessengerState> messengerKey = GlobalKey<ScaffoldMessengerState>();
