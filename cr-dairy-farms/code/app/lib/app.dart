// Implements: GEN-001, I18N-001, I18N-002
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/strings.dart';
import 'navigation.dart';
import 'core/theme.dart';
import 'screens/common/splash_screen.dart';

/// Root widget: title "CR Dairy Farms", English/Telugu localization, theme.
// @req GEN-001, I18N-001, I18N-002
class CrDairyApp extends StatelessWidget {
  const CrDairyApp({super.key, this.home = const SplashScreen()});

  final Widget home;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: localeController,
      builder: (context, _) => MaterialApp(
        title: 'CR Dairy Farms',
        navigatorKey: navigatorKey,
        scaffoldMessengerKey: messengerKey,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        locale: localeController.locale,
        supportedLocales: AppStrings.supported,
        localizationsDelegates: const [
          AppStrings.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: home,
      ),
    );
  }
}
