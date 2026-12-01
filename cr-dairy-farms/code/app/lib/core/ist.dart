// Implements: GEN-006, GEN-007, LOG-001, LOG-008
// IST (Asia/Kolkata) dates, months and entry ids. TypeScript twin: functions/src/domain/time.ts.
// Both are tested against code/contract/vectors/time.json.

// @req LOG-001
enum Slot { morning, evening, extra1, extra2 }

// @req LOG-001
extension SlotKeys on Slot {
  String get key => name;
  bool get isExtra => this == Slot.extra1 || this == Slot.extra2;
  static Slot? tryParse(String? value) {
    for (final s in Slot.values) {
      if (s.name == value) return s;
    }
    return null;
  }
}

// @req GEN-006, GEN-007
class Ist {
  Ist._();

  static const Duration offset = Duration(hours: 5, minutes: 30);

  /// Replaceable clock for tests.
  static DateTime Function() clock = () => DateTime.now().toUtc();

  static DateTime now() => clock();

  /// The wall-clock time in IST, carried in a UTC-flagged DateTime (use only year..minute).
  static DateTime wall(DateTime t) => t.toUtc().add(offset);

  static String _p(int n, [int width = 2]) => n.toString().padLeft(width, '0');

  static String dateKey(DateTime t) {
    final w = wall(t);
    return '${_p(w.year, 4)}-${_p(w.month)}-${_p(w.day)}';
  }

  static String monthKey(DateTime t) => dateKey(t).substring(0, 7);

  static String hhmm(DateTime t) {
    final w = wall(t);
    return '${_p(w.hour)}:${_p(w.minute)}';
  }

  static String monthOfDate(String date) => date.substring(0, 7);

  static bool isCurrentMonth(String month) => month == monthKey(now());

  static String today() => dateKey(now());

  /// `{vendorId}_{yyyyMMdd}_{slot}` (LOG-008).
  static String entryId(String vendorId, String date, Slot slot) => '${vendorId}_${date.replaceAll('-', '')}_${slot.name}';

  static DateTime _parseDate(String date) {
    final p = date.split('-').map(int.parse).toList();
    return DateTime.utc(p[0], p[1], p[2]);
  }

  static String addDays(String date, int days) {
    final d = _parseDate(date).add(Duration(days: days));
    return '${_p(d.year, 4)}-${_p(d.month)}-${_p(d.day)}';
  }

  static List<String> previousMonths(String month, int count) {
    final p = month.split('-').map(int.parse).toList();
    final out = <String>[];
    for (var i = 0; i < count; i++) {
      final idx = p[0] * 12 + (p[1] - 1) - i;
      out.add('${_p(idx ~/ 12, 4)}-${_p(idx % 12 + 1)}');
    }
    return out;
  }

  static int daysInMonth(String month) {
    final p = month.split('-').map(int.parse).toList();
    return DateTime.utc(p[0], p[1] + 1, 0).day;
  }

  static String dateInMonth(String month, int day) => '$month-${_p(day)}';

  /// The IST month containing [date] shifted by [delta] months.
  static String shiftMonth(String month, int delta) {
    final p = month.split('-').map(int.parse).toList();
    final idx = p[0] * 12 + (p[1] - 1) + delta;
    return '${_p(idx ~/ 12, 4)}-${_p(idx % 12 + 1)}';
  }
}
