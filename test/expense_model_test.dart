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
  testWidgets('net savings follow selected rent and other spending',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: DestinationExpenses(
                    iso: 'USA',
                    code: 'USD',
                    name: 'United States',
                    russian: false,
                    net: true,
                    loading: false,
                    income: 5000,
                    housing: 'rent',
                    db: null,
                    rates: null,
                    books: Future.value((sample, sample)))))));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '1000');
    await tester.pumpAndSettle();
    expect(find.textContaining('9 months'), findsOneWidget);
    await tester.ensureVisible(find.text('Centre'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Centre'));
    await tester.pumpAndSettle();
    expect(find.textContaining('11 months'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '3250');
    await tester.pumpAndSettle();
    expect(find.textContaining('No money left'), findsOneWidget);
  });
  test('US baseline, income remainder, and regional price conversion',
      () async {
    final db = (await AppData.load()).comparisons!;
    final local = await PriceBook.load(url: '');
    final us =
        const PriceBook({}).quote('USA', 'USD', db, null, const PriceBook({}));
    expect(local.quote('USA', 'USD', db, null, local).fuel,
        local.entries['USA']['petrol_l']);
    expect([us.center, us.outside, us.fuel, us.daily, us.monthly, us.car],
        [1750, 1250, 1, 45, 1350, 24000]);
    expect(us.months(5000, 1750, 1000), 11);
    expect(us.months(5000, 1250, 1000), 9);
    expect(us.months(5000, 0, 1000), 6);
    expect(us.months(5000, 1750, 3250), isNull);
    final now = DateTime.now();
    final rates = CurrencyRates(
        perUsd: {'USD': 1, 'CAD': 1.4},
        updatedAt: now,
        nextUpdateAt: now,
        fetchedAt: now,
        fromCache: false);
    final ca = local.quote('CAN', 'CAD', db, rates, local);
    expect(
        ca.center,
        closeTo(1750 * db.display('PA.NUS.PRVT.PLI', 'CAN')!.value / 100 * 1.4,
            .001));
    expect(local.quote('CAN', 'CAD', db, null, local).car, isNull);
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
      expect(fallback.quote('USA', 'USD', null, null, fallback).car, 24000);
    }
  });
}
