import 'package:what_if/comparison_data.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:what_if/destination_expenses.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:what_if/expense_model.dart';
import 'package:what_if/app_data.dart';
import 'package:what_if/financial_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PriceBook sample;
  setUpAll(() async {
    sample = await PriceBook.load(url: '');
  });
  testWidgets('two vehicle cards show income and savings without extra fields',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: DestinationExpenses(
                    iso: 'USA',
                    code: 'USD',
                    name: 'United States',
                    russian: false,
                    loading: false,
                    income: 5000,
                    db: null,
                    rates: null,
                    books: Future.value((sample, sample)))))));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.textContaining('4.8 mo. income'), findsOneWidget);
    expect(find.textContaining('2.7 mo. income'), findsOneWidget);
    expect(find.textContaining('~20 months'), findsOneWidget);
    expect(find.textContaining('~11 months'), findsOneWidget);
    expect(find.textContaining('Model estimate · New vehicle'), findsOneWidget);
    expect(
        find.textContaining('Model estimate · ~5 years old'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  test('vehicle price multiplier, clamp and missing data', () {
    const book = PriceBook({});
    ExpenseQuote prices(double index) => book.quote(
        'ABC',
        'USD',
        ComparisonData({}, {
          'PA.NUS.PRVT.PLI': {
            'ABC': {'2025': index}
          }
        }),
        null,
        book);
    expect(prices(10).newCar, closeTo(18720, .001));
    expect(prices(10).usedCar, closeTo(10530, .001));
    expect(prices(80).newCar, closeTo(22320, .001));
    expect(prices(80).usedCar, closeTo(12555, .001));
    expect(prices(400).newCar, 38400);
    expect(prices(400).usedCar, 21600);
    expect(prices(0).newCar, isNull);
    expect(CarAffordability.calculate(5000, 5000)!.coveredByOneMonth, 1);
    expect(CarAffordability.calculate(5001, 5000)!.monthsToBuy, 5);
    expect(CarAffordability.calculate(24000, 0), isNull);
    expect(CarAffordability.calculate(null, 5000), isNull);
  });
  test('US baseline, income remainder, and regional price conversion',
      () async {
    final db = (await AppData.load()).comparisons!;
    final local = await PriceBook.load(url: '');
    final us =
        const PriceBook({}).quote('USA', 'USD', db, null, const PriceBook({}));
    expect(local.quote('USA', 'USD', db, null, local).fuel,
        local.entries['USA']['petrol_l']);
    expect([us.center, us.outside, us.fuel, us.daily, us.monthly, us.newCar],
        [1750, 1250, 1, 45, 1350, 24000]);
    expect(us.usedCar, 13500);
    final now = DateTime.now();
    final rates = CurrencyRates(
        perUsd: {'USD': 1, 'CAD': 1.4},
        updatedAt: now,
        nextUpdateAt: now,
        fetchedAt: now,
        fromCache: false);
    expect(local.quote('USA', 'CAD', db, rates, local).usedCar,
        closeTo(18900, .01));
    final ca = local.quote('CAN', 'CAD', db, rates, local);
    expect(
        ca.center,
        closeTo(1750 * db.display('PA.NUS.PRVT.PLI', 'CAN')!.value / 100 * 1.4,
            .001));
    expect(local.quote('CAN', 'CAD', db, null, local).newCar, isNull);
  });
  test('partial feed, invalid fields and offline fallback', () async {
    final local = await PriceBook.load(url: '');
    final remote = await PriceBook.load(
        url: 'https://example.org/prices',
        client: MockClient((req) async => http.Response(
            '{"version":1,"countries":{"USA":{"source":"fixture","date":"2024-01-01","currency":"USD","rent_center":1111,"petrol_l":-3,"car_rental_month":880}}}',
            200)));
    final q = remote.quote('USA', 'USD', null, null, local);
    expect(q.center, 1111);
    expect(q.monthly, 880);
    expect(q.fuel, 1);
    expect(q.direct, {'rent_center', 'car_rental_month'});
    for (final response in [
      http.Response('offline', 503),
      http.Response('bad', 200)
    ]) {
      final fallback = await PriceBook.load(
          url: 'https://example.org/prices',
          client: MockClient((_) async => response));
      expect(fallback.remote, isFalse);
      expect(fallback.quote('USA', 'USD', null, null, fallback).newCar, 24000);
    }
  });
}
