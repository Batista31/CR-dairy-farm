// Implements: PRC-001, PRC-003, PRC-005
/// Rupee amounts. Shown only when every entry of the month has a rate (PRC-003); there are no payments, dues or invoices (PRC-006).
// @req PRC-001, PRC-003, PRC-005
class Money {
  Money._();

  /// ₹1,23,456.50 (Indian digit grouping: the last three digits, then groups of two).
  static String format(num amount) {
    final fixed = amount.toStringAsFixed(2);
    final parts = fixed.split('.');
    var whole = parts[0];
    final negative = whole.startsWith('-');
    if (negative) whole = whole.substring(1);
    String grouped;
    if (whole.length <= 3) {
      grouped = whole;
    } else {
      final head = whole.substring(0, whole.length - 3);
      final tail = whole.substring(whole.length - 3);
      final buffer = StringBuffer();
      for (var i = 0; i < head.length; i++) {
        if (i > 0 && (head.length - i) % 2 == 0) buffer.write(',');
        buffer.write(head[i]);
      }
      grouped = '$buffer,$tail';
    }
    return '${negative ? '-' : ''}₹$grouped.${parts[1]}';
  }

  /// A price per liter: more than 0, at most 100,000, at most 2 decimals (PRC-001). Null when invalid.
  static double? parseRate(String input) {
    final text = input.trim().replaceAll(',', '.');
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(text)) return null;
    final value = double.parse(text);
    return value > 0 && value <= 100000 ? value : null;
  }
}
