// Verifies: PRC-001, PRC-003, PRC-005
import 'package:cr_dairy_farms/core/money.dart';
import 'package:cr_dairy_farms/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // @verifies PRC-005
  test('amounts use rupees with Indian digit grouping and two decimals', () {
    expect(Money.format(0), '₹0.00');
    expect(Money.format(500), '₹500.00');
    expect(Money.format(1234.5), '₹1,234.50');
    expect(Money.format(123456.5), '₹1,23,456.50');
    expect(Money.format(12345678), '₹1,23,45,678.00');
    expect(Money.format(999.999), '₹1,000.00');
  });

  // @verifies PRC-001
  test('a price is above 0, at most 100,000 and has at most 2 decimals', () {
    expect(Money.parseRate('50'), 50);
    expect(Money.parseRate(' 45.75 '), 45.75);
    expect(Money.parseRate('45,5'), 45.5);
    for (final bad in ['', '0', '0.00', '-5', '45.123', '100001', 'abc', '5.']) {
      expect(Money.parseRate(bad), isNull, reason: bad);
    }
  });

  // @verifies PRC-003
  test('a month is shown with money only when the server worked out a full amount; a partly priced month shows liters only', () {
    final full = MonthlyTotals.fromMap({'liters': 10, 'amount': 500, 'pricedEntries': 1, 'unpricedEntries': 0});
    expect(full.showAmount, isTrue);
    final none = MonthlyTotals.fromMap({'liters': 10, 'pricedEntries': 0, 'unpricedEntries': 1});
    expect(none.showAmount, isFalse);
    expect(none.partlyPriced, isFalse);
    final partly = MonthlyTotals.fromMap({'liters': 10, 'pricedEntries': 1, 'unpricedEntries': 1});
    expect(partly.showAmount, isFalse);
    expect(partly.partlyPriced, isTrue);
  });
}
