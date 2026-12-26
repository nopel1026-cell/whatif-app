import 'package:flutter_test/flutter_test.dart';
import 'package:what_if/app_data.dart';
import 'package:what_if/financial_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppData data;
  setUpAll(() async => data = await AppData.load());

  test('household benchmarks preserve country coverage, years and units', () {
    const countries = [
      'AUS',
      'CAN',
      'CHN',
      'GBR',
      'MNG',
      'NZL',
      'POL',
      'RUS',
      'URY',
      'USA',
      'ZAF'
    ];
    for (final code in countries) {
      final consumption = data.find(code, 'household_consumption_ppp');
      expect(consumption, isNotNull, reason: code);
      expect(consumption!.value, greaterThan(0));
      expect(consumption.unit, contains('international dollars'));
      expect(consumption.year, greaterThanOrEqualTo(2015));
    }
    for (final code in ['AUS', 'CAN', 'GBR', 'NZL', 'POL', 'USA']) {
      expect(data.find(code, 'rent_burden')?.value, inExclusiveRange(0, 100),
          reason: code);
    }
    for (final code in ['CHN', 'MNG', 'RUS', 'URY', 'ZAF']) {
      expect(data.find(code, 'rent_burden'), isNull, reason: code);
    }
  });

  test('only recent comparable household income can be classified', () {
    final canada = data.find('CAN', 'median_equivalised_disposable_income')!;
    final median = MedianIncome('CAN', 'CAD', canada.value, canada.year);
    String? compare(
            {bool net = true, bool household = true, int year = 2026}) =>
        median.compare(
            annualNetHouseholdIncome: canada.value * 2,
            people: 4,
            incomeCurrency: 'CAD',
            currentYear: year,
            afterTax: net,
            coversWholeHousehold: household);
    expect(compare(), 'around');
    expect(compare(net: false), isNull);
    expect(compare(household: false), isNull);
    expect(compare(year: 2029), isNull);
    expect(data.find('MNG', 'median_equivalised_disposable_income'), isNull);
    expect(data.find('URY', 'median_equivalised_disposable_income'), isNull);
  });
}
