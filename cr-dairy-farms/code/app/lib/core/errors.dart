// Implements: UI-040, SEC-004
import 'package:flutter/material.dart';

import '../data/api.dart';
import 'strings.dart';

/// The text to show when a call to the server fails: "no internet" for network problems, otherwise a general message.
// @req UI-040
String errorText(BuildContext context, Object error) {
  if (error is ApiException && error.isNetwork) return context.tr('auth.error.network');
  return context.tr('state.error');
}

// @req UI-040
void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Runs a server action, shows [error] text on failure, and returns whether it worked.
// @req UI-040
Future<bool> runAction(BuildContext context, Future<void> Function() action, {String? successMessage}) async {
  try {
    await action();
    if (context.mounted && successMessage != null) showSnack(context, successMessage);
    return true;
  } catch (e) {
    if (context.mounted) showSnack(context, errorText(context, e));
    return false;
  }
}
