// Verifies: GEN-003, UI-001
import 'dart:async';

import 'package:cr_dairy_farms/boot.dart';
import 'package:cr_dairy_farms/core/app_logo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // @verifies UI-001, GEN-003
  testWidgets('start-up screen shows the logo and the current step, then hands over', (tester) async {
    final gate = Completer<void>();
    var launched = false;
    await tester.pumpWidget(BootApp(
      start: (progress) async {
        progress('Connecting');
        await gate.future;
      },
      launch: () => launched = true,
    ));
    await tester.pump();
    expect(find.byType(AppLogo), findsOneWidget);
    expect(find.text('Connecting…'), findsOneWidget);
    expect(launched, isFalse);
    gate.complete();
    await tester.pump();
    expect(launched, isTrue);
  });

  // @verifies UI-001, GEN-003
  testWidgets('a failed start shows the reason and Retry runs it again', (tester) async {
    var attempts = 0;
    await tester.pumpWidget(BootApp(
      start: (progress) async {
        attempts++;
        if (attempts == 1) throw BootFailure('Connecting', 'no network');
      },
      launch: () {},
    ));
    await tester.pump();
    expect(find.textContaining('Connecting: no network'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(attempts, 2);
    expect(find.text('Retry'), findsNothing);
  });

  // @verifies GEN-003
  test('a slow non-essential step is skipped, a slow essential step fails', () async {
    await runBootStep('slow', () => Completer<void>().future, limit: const Duration(milliseconds: 20));
    expect(
      runBootStep('slow', () => Completer<void>().future, limit: const Duration(milliseconds: 20), essential: true),
      throwsA(isA<BootFailure>()),
    );
  });
}
