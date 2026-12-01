// Implements: LOG-010
import '../data/models.dart';
import 'ist.dart';
import 'liters.dart';

/// Asks the vendor to double-check a delivery that is more than twice their usual size (LOG-010).
// @req LOG-010
class UnusualQuantity {
  UnusualQuantity._();

  static const int windowDays = 30;
  static const int minEntries = 5;
  static const double factor = 2;

  /// The vendor's average liters per entry over the last 30 days, or null when there are fewer than 5 entries to compare with.
  static double? average(Iterable<Entry> entries, {required String today}) {
    final since = Ist.addDays(today, -windowDays);
    final recent = entries.where((e) => e.counts && e.date.compareTo(since) >= 0 && e.date.compareTo(today) <= 0).toList();
    if (recent.length < minEntries) return null;
    return Liters.round(recent.fold<double>(0, (a, e) => a + e.liters) / recent.length);
  }

  /// The average to show in the warning when [liters] is more than 2x the average, otherwise null (no warning).
  static double? warningAverage(double liters, Iterable<Entry> entries, {required String today}) {
    final avg = average(entries, today: today);
    if (avg == null || avg <= 0) return null;
    return liters > avg * factor ? avg : null;
  }
}
