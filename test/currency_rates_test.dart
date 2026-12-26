import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:what_if/currency_rates.dart';
import 'package:what_if/financial_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime.utc(2026, 12, 25, 12);
  final rates = {'USD': 1, 'RUB': 100, 'AUD': 2, 'PLN': 4, 'MNT': 3500, 'UYU': 40, 'GBP': .8, 'ZAR': 18, 'NZD': 2, 'CAD': 1.4, 'CNY': 7};
  String response({DateTime? date, Map<String, num>? values, String? fetched}) => jsonEncode({
    'result': 'success', 'base_code': 'USD', 'time_last_update_unix': (date ?? now.subtract(const Duration(hours: 2))).millisecondsSinceEpoch ~/ 1000,
    'time_next_update_unix': (date ?? now.subtract(const Duration(hours: 2))).add(const Duration(days: 1)).millisecondsSinceEpoch ~/ 1000,
    'rates': values ?? rates, if (fetched != null) '_cached_at': fetched,
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('RUB to USD, AUD to PLN and USD to MNT use correct direction', () {
    final snapshot = CurrencyRates(perUsd: rates.map((k, v) => MapEntry(k, v.toDouble())), updatedAt: now, nextUpdateAt: now, fetchedAt: now, fromCache: false);
    expect(snapshot.convert(10000, 'RUB', 'USD'), 100);
    expect(snapshot.convert(100, 'AUD', 'PLN'), 200);
    expect(snapshot.convert(2, 'USD', 'MNT'), 7000);
    expect(snapshot.convert(7, 'USD', 'USD'), 7);
    expect(snapshot.convert(7, 'USD', 'XXX'), isNull);
  });

  test('retrieves all supported currencies and sends no user input', () async {
    final client = MockClient((request) async {
      expect(request.url, CurrencyRateService.endpoint);
      expect(request.method, 'GET');
      expect(request.body, isEmpty);
      return http.Response(response(), 200);
    });
    final service = CurrencyRateService(client: client, clock: () => now);
    final snapshot = await service.load();
    expect(snapshot!.perUsd.keys.toSet(), CurrencyRateService.supported);
    expect(snapshot.fromCache, isFalse);
    expect((await SharedPreferences.getInstance()).getString(CurrencyRateService.cacheKey), isNotNull);
    client.close();
  });

  test('valid cache is used without a network request', () async {
    SharedPreferences.setMockInitialValues({CurrencyRateService.cacheKey: response(fetched: now.toIso8601String())});
    final client = MockClient((_) async => throw StateError('unexpected request'));
    final snapshot = await CurrencyRateService(client: client, clock: () => now).load();
    expect(snapshot!.fromCache, isTrue);
    expect(snapshot.isStale(now), isFalse);
    client.close();
  });

  test('offline stale cache is returned and marked stale', () async {
    final old = now.subtract(const Duration(days: 5));
    SharedPreferences.setMockInitialValues({CurrencyRateService.cacheKey: response(date: old, fetched: old.toIso8601String())});
    final client = MockClient((_) async => throw StateError('offline'));
    final snapshot = await CurrencyRateService(client: client, clock: () => now).load();
    expect(snapshot!.fromCache, isTrue);
    expect(snapshot.isStale(now), isTrue);
    client.close();
  });

  test('offline without cache, missing rate, future and malformed data', () async {
    final client = MockClient((_) async => throw StateError('offline'));
    final service = CurrencyRateService(client: client, clock: () => now);
    expect(await service.load(), isNull);
    expect(service.parse(response(date: now.add(const Duration(days: 1))), fromCache: false), isNull);
    expect(service.parse('{bad', fromCache: false), isNull);
    expect(service.parse(response(values: {'USD': 1}), fromCache: false)!.convert(10, 'USD', 'MNT'), isNull);
    client.close();
  });

  test('median comparisons require same currency, freshness and household size', () {
    const m = MedianIncome('USA', 'USD', 12000, 2024);
    expect(m.compare(annualNetHouseholdIncome: 24000, people: 4, incomeCurrency: 'USD', currentYear: 2026, afterTax: true, coversWholeHousehold: true), 'around');
    expect(m.compare(annualNetHouseholdIncome: 18000, people: 4, incomeCurrency: 'USD', currentYear: 2026, afterTax: true, coversWholeHousehold: true), 'below');
    expect(m.compare(annualNetHouseholdIncome: 30000, people: 4, incomeCurrency: 'USD', currentYear: 2026, afterTax: true, coversWholeHousehold: true), 'above');
    expect(m.compare(annualNetHouseholdIncome: 24000, people: 4, incomeCurrency: 'RUB', currentYear: 2026, afterTax: true, coversWholeHousehold: true), isNull);
    expect(m.compare(annualNetHouseholdIncome: 24000, people: 4, incomeCurrency: 'USD', currentYear: 2028, afterTax: true, coversWholeHousehold: true), isNull);
    expect(m.compare(annualNetHouseholdIncome: 24000, people: 4, incomeCurrency: 'USD', currentYear: 2026, afterTax: false, coversWholeHousehold: true), isNull);
    expect(m.compare(annualNetHouseholdIncome: 24000, people: 4, incomeCurrency: 'USD', currentYear: 2026, afterTax: true, coversWholeHousehold: false), isNull);
  });
}
