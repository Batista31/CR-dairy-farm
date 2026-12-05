// Verifies: GEN-001, UI-000, UI-001, UI-040, NFR-006, I18N-001, I18N-004
import 'package:cr_dairy_farms/app.dart';
import 'package:cr_dairy_farms/core/app_shell.dart';
import 'package:cr_dairy_farms/core/strings.dart';
import 'package:cr_dairy_farms/core/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/harness.dart';

Widget _tabs() => CrDairyApp(
      home: AppShell(tabs: [
        ShellTab(labelKey: 'nav.home', icon: Icons.home_outlined, selectedIcon: Icons.home, builder: (_) => const Text('home body')),
        ShellTab(labelKey: 'nav.history', icon: Icons.history, selectedIcon: Icons.history, builder: (_) => const Text('history body')),
      ]),
    );

void main() {
  setUp(() {
    mockConnectivity();
    SharedPreferences.setMockInitialValues({});
    localeController.resetForTest();
  });

  // @verifies GEN-001, UI-001
  testWidgets('splash screen and app title say CR Dairy Farms', (tester) async {
    await tester.pumpFresh(const CrDairyApp());
    await tester.settle();
    expect(find.text('CR Dairy Farms'), findsOneWidget);
    expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).title, 'CR Dairy Farms');
  });

  // @verifies UI-000
  testWidgets('bottom navigation switches tabs', (tester) async {
    await tester.pumpFresh(_tabs());
    await tester.settle();
    expect(find.text('Home'), findsWidgets);
    await tester.tap(find.text('History'));
    await tester.settle();
    expect(find.text('history body'), findsOneWidget);
  });

  // @verifies UI-040
  testWidgets('primary buttons are at least 48 dp tall', (tester) async {
    await tester.pumpFresh(CrDairyApp(home: Scaffold(body: BigButton(label: 'Go', onPressed: () {}))));
    await tester.settle();
    expect(tester.getSize(find.byType(FilledButton)).height, greaterThanOrEqualTo(48));
  });

  // @verifies NFR-006
  testWidgets('navigation stays usable at 130% text size', (tester) async {
    await tester.pumpFresh(MediaQuery(data: const MediaQueryData(textScaler: TextScaler.linear(1.3)), child: _tabs()));
    await tester.settle();
    expect(tester.takeException(), isNull);
  });

  // @verifies I18N-001, I18N-004
  testWidgets('Telugu can be selected; dates keep Western digits with Telugu month names', (tester) async {
    await localeController.choose('te');
    await tester.pumpFresh(const CrDairyApp());
    await tester.settle();
    final ctx = tester.element(find.byType(Scaffold).first);
    expect(ctx.strings.date('2026-01-12'), '12 జనవరి 2026');
    expect(ctx.tr('nav.home'), 'హోమ్');
    await localeController.choose('en');
  });

  // @verifies I18N-001
  test('placeholders are filled and missing keys fall back to the key', () {
    final s = AppStrings(const Locale('en'), AppStrings.decodeForTest('{"a":"Hi {name}"}'));
    expect(s.t('a', {'name': 'Ravi'}), 'Hi Ravi');
    expect(s.t('missing.key'), 'missing.key');
  });
}
