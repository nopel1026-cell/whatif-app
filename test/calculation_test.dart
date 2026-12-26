import 'package:flutter_test/flutter_test.dart';
import 'package:what_if/calculation.dart';

void main() {
  test('annual income becomes monthly', () => expect(monthlyIncome(12000, true), 1000));
  test('conversion uses supplied rate', () => expect(convertIncome(amount: 12000, yearly: true, afterTax: true, from: 'USD', to: 'EUR', rate: const Rate(2, '2024-01-01', 'test', 'https://example.com')), 2000));
  test('missing rate is unavailable', () => expect(convertIncome(amount: 100, yearly: false, afterTax: true, from: 'USD', to: 'EUR'), isNull));
  test('gross income is never estimated', () => expect(convertIncome(amount: 100, yearly: false, afterTax: false, from: 'USD', to: 'USD'), isNull));
  test('same currency needs no external rate', () => expect(convertIncome(amount: 100, yearly: false, afterTax: true, from: 'USD', to: 'USD'), 100));
  test('invalid income is rejected', () => expect(convertIncome(amount: double.nan, yearly: false, afterTax: true, from: 'USD', to: 'USD'), isNull));
  test('price comparison uses the same index base', () => expect(priceRatio(100, 50), 50));
  test('price comparison is unavailable for missing or invalid values', () {
    expect(priceRatio(null, 50), isNull);
    expect(priceRatio(0, 50), isNull);
  });
  test('household equivalence uses square root and net annual income', () {
    expect(equivalisedAnnualIncome(2000, false, true, 2, 2), 12000);
    expect(equivalisedAnnualIncome(2000, false, false, 2, 2), isNull);
  });
  test('future or old data does not pass freshness policy', () {
    expect(isRecentYear(2024, 2026), isTrue);
    expect(isRecentYear(2017, 2026), isFalse);
    expect(isRecentYear(2027, 2026), isFalse);
  });
}
