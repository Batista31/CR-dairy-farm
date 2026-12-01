// Implements: I18N-001, I18N-002, I18N-004, I18N-005
import 'dart:convert';
import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ist.dart';
import 'liters.dart';

/// Translation files live in assets/l10n/<lang>/<part>.json. Every key must exist in both languages (checked in CI).
// @req I18N-001
const List<String> kL10nParts = ['common', 'auth', 'admin', 'vendor'];

// @req I18N-001, I18N-004
class AppStrings {
  AppStrings(this.locale, this._map);

  final Locale locale;
  final Map<String, String> _map;

  static const List<Locale> supported = [Locale('en'), Locale('te')];
  static const LocalizationsDelegate<AppStrings> delegate = _AppStringsDelegate();

  static const List<String> _monthsEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static const List<String> _monthsTe = [
    'జనవరి',
    'ఫిబ్రవరి',
    'మార్చి',
    'ఏప్రిల్',
    'మే',
    'జూన్',
    'జూలై',
    'ఆగస్టు',
    'సెప్టెంబర్',
    'అక్టోబర్',
    'నవంబర్',
    'డిసెంబర్',
  ];

  static AppStrings of(BuildContext context) => Localizations.of<AppStrings>(context, AppStrings)!;

  static Future<AppStrings> load(Locale locale) async {
    final lang = locale.languageCode == 'te' ? 'te' : 'en';
    final merged = <String, String>{};
    for (final part in kL10nParts) {
      final raw = await rootBundle.loadString('assets/l10n/$lang/$part.json');
      merged.addAll(_decode(raw));
    }
    return AppStrings(Locale(lang), merged);
  }

  /// Visible for tests.
  static Map<String, String> decodeForTest(String raw) => _decode(raw);

  static Map<String, String> _decode(String raw) {
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map((k, v) => MapEntry(k, '$v'));
  }

  String t(String key, [Map<String, Object?> params = const {}]) {
    var text = _map[key];
    if (text == null) {
      assert(() {
        debugPrint('Missing translation: $key');
        return true;
      }());
      return key;
    }
    params.forEach((k, v) => text = text!.replaceAll('{$k}', '$v'));
    return text!;
  }

  bool has(String key) => _map.containsKey(key);

  bool get isTelugu => locale.languageCode == 'te';

  String _monthName(int month) => (isTelugu ? _monthsTe : _monthsEn)[month - 1];

  /// "12 Jan 2026" with Western digits (I18N-004). [dateKey] is yyyy-MM-dd.
  String date(String dateKey) {
    final p = dateKey.split('-').map(int.parse).toList();
    return '${p[2]} ${_monthName(p[1])} ${p[0]}';
  }

  /// "Jan 2026" for a yyyy-MM key.
  String month(String monthKey) {
    final p = monthKey.split('-').map(int.parse).toList();
    return '${_monthName(p[1])} ${p[0]}';
  }

  String liters(num value) => Liters.format(value);

  /// "12 Jan 2026 14:05" in IST for a point in time.
  String dateTime(DateTime t) => '${date(Ist.dateKey(t))} ${Ist.hhmm(t)}';
}

// @req I18N-001
class _AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const _AppStringsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'en' || locale.languageCode == 'te';

  @override
  Future<AppStrings> load(Locale locale) => AppStrings.load(locale);

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppStrings> old) => false;
}

// @req I18N-001
extension TranslateContext on BuildContext {
  String tr(String key, [Map<String, Object?> params = const {}]) => AppStrings.of(this).t(key, params);
  AppStrings get strings => AppStrings.of(this);
}

/// Holds the chosen language. First launch has no choice yet (I18N-002); the choice is saved on the phone and,
/// once signed in, on the user's profile through [onChanged].
// @req I18N-002
class LocaleController extends ChangeNotifier {
  static const String _prefsKey = 'language';

  Locale? _locale;
  bool get hasChosen => _locale != null;
  Locale get locale => _locale ?? const Locale('en');

  /// Called after the language changes while signed in (wired in services.dart).
  Future<void> Function(String languageCode)? onChanged;

  Future<void> restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final code = prefs.getString(_prefsKey);
      if (code == 'en' || code == 'te') _locale = Locale(code!);
    } catch (_) {
      // Storage unavailable: fall back to asking again.
    }
    notifyListeners();
  }

  /// Forgets the chosen language (tests start from a fresh install).
  @visibleForTesting
  void resetForTest() {
    _locale = null;
    onChanged = null;
  }

  /// Applies a language that came from the server profile without writing it back.
  void adopt(String? code) {
    if (code != 'en' && code != 'te') return;
    if (_locale?.languageCode == code) return;
    _locale = Locale(code!);
    SharedPreferences.getInstance().then((p) => p.setString(_prefsKey, code)).catchError((_) => false);
    notifyListeners();
  }

  Future<void> choose(String code) async {
    _locale = Locale(code);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, code);
    } catch (_) {
      // Non-fatal.
    }
    await onChanged?.call(code);
  }
}

// @req I18N-002
final LocaleController localeController = LocaleController();
