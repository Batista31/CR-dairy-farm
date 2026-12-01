// Implements: GEN-005, LOG-004
// Liters parsing, formatting and summing in integer tenths. TypeScript twin: functions/src/domain/liters.ts.
// Both are tested against code/contract/vectors/liters.json.

// @req LOG-004
enum LitersError { required, format, range }

// @req LOG-004
class LitersParse {
  const LitersParse.ok(this.tenths) : error = null;
  const LitersParse.fail(this.error) : tenths = 0;

  final int tenths;
  final LitersError? error;

  bool get ok => error == null;
  double get value => tenths / 10;
}

/// The on-screen number pad: what the text becomes after one key press. Digits and one decimal point, at most 9999.9 (LOG-004, UI-040).
// @req LOG-004, UI-040
class LitersInput {
  LitersInput._();

  static String press(String current, String key) {
    if (key == 'back') return current.isEmpty ? current : current.substring(0, current.length - 1);
    if (key == '.') {
      if (current.contains('.')) return current;
      return current.isEmpty ? '0.' : '$current.';
    }
    if (!RegExp(r'^\d$').hasMatch(key)) return current;
    final dot = current.indexOf('.');
    if (dot >= 0) return current.length - dot - 1 >= 1 ? current : '$current$key';
    if (current == '0') return key; // no leading zero
    return current.length >= 4 ? current : '$current$key';
  }
}

// @req LOG-004, GEN-005
class Liters {
  Liters._();

  static const int minTenths = 1;
  static const int maxTenths = 99999;

  static final RegExp _shape = RegExp(r'^(\d*)(?:[.,](\d*))?$');

  static LitersParse parse(String input) {
    final text = input.trim();
    if (text.isEmpty) return const LitersParse.fail(LitersError.required);
    final m = _shape.firstMatch(text);
    if (m == null) return const LitersParse.fail(LitersError.format);
    final whole = m.group(1) ?? '';
    final frac = m.group(2) ?? '';
    if (whole.isEmpty && frac.isEmpty) return const LitersParse.fail(LitersError.format);
    if (frac.length > 1) return const LitersParse.fail(LitersError.format);
    if (whole.length > 5) return const LitersParse.fail(LitersError.range);
    final tenths = int.parse(whole.isEmpty ? '0' : whole) * 10 + int.parse(frac.isEmpty ? '0' : frac);
    if (tenths < minTenths || tenths > maxTenths) return const LitersParse.fail(LitersError.range);
    return LitersParse.ok(tenths);
  }

  /// "12.0 L" (GEN-005).
  static String format(num value) => '${value.toStringAsFixed(1)} L';

  static double round(num value) => (value * 10).round() / 10;

  static double sum(Iterable<num> values) {
    var tenths = 0;
    for (final v in values) {
      tenths += (v * 10).round();
    }
    return tenths / 10;
  }
}
