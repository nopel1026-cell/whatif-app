// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:what_if/expense_model.dart';
import 'package:what_if/destination_expenses.dart';

void main() {
  DailyCosts sample(String tier, {double? rate = 2, Map extra = const {}}) =>
      DailyCosts.calculate({
        'currency': 'EUR',
        'transit_tier': tier,
        'food_pli': .8,
        'food_year': 2021,
        ...extra
      }, null, 'EUR', rate, .5);
  test('Food ICP normalised to US and monthly food allowance', () {
    final quote = sample('full_network');
    expect(quote.groceries, closeTo(385 * .85 * 2, 1e-8));
    expect(quote.meal, closeTo(18 * .83 * 2, 1e-8));
    expect(quote.meals(3000), 10);
    expect(quote.meals(null), isNull);
    expect(quote.meals(0), isNull);
    expect(quote.pass, 78);
    expect(quote.ticket, 2.75);
    expect(quote.cheaperFrom, 29);
  });
  test('Local observations, missing FX, bad values and strict threshold', () {
    final q = sample('full_network', rate: null, extra: {
      'monthly_groceries': 200,
      'casual_meal': 10,
      'transit_pass_month': 60,
      'transit_single_ticket': 2
    });
    expect(q.groceries, 200);
    expect(q.meals(1000), 10);
    expect(q.cheaperFrom, 31);
    expect(sample('full_network', rate: null).meal, isNull);
    expect(sample('informal_only').ticket, 1.2);
    expect(sample('informal_only').pass, isNull);
    expect(sample('no_public_transit').ticket, isNull);
    expect(sample('unknown').ticket, isNull);
    expect(sample('local_network').pass, isNull);
    expect(
        DailyCosts.calculate(
                {'currency': 'USD', 'monthly_groceries': 11}, null, 'EUR', 1, 1)
            .groceries,
        isNull);
    expect(sample('full_network', extra: {'casual_meal': -8}).meal,
        closeTo(29.88, .001));
  });
  test('Offline quotes survive invalid prices and moving to another city', () {
    final local = {
      'currency': 'EUR',
      'fare_city': 'Lyon',
      'transit_single_ticket': 2.1,
      'transit_pass_month': 75,
      'food_pli': .9,
      'casual_meal': 11
    };
    final broken = DailyCosts.calculate(
        {'currency': 'EUR', 'casual_meal': -2, 'food_pli': 'bad'},
        local,
        'EUR',
        1,
        1);
    expect(broken.meal, 11);
    expect(broken.groceries, closeTo(385 * (.25 + .75 * .9), .001));
    final moved = DailyCosts.calculate(
        {'currency': 'EUR', 'fare_city': 'Paris', 'transit_single_ticket': 3},
        local,
        'EUR',
        null,
        null);
    expect(moved.ticket, 3);
    expect(moved.pass, isNull);
    expect(moved.cheaperFrom, isNull);
    final wrong = DailyCosts.calculate(
        {'currency': 'EUR', 'fare_currency': 'USD', 'transit_single_ticket': 9},
        null,
        'EUR',
        null,
        null);
    expect(wrong.ticket, isNull);
  });
  test('Latest snapshot is usable offline, with matching city references',
      () async {
    final snapshot = await PriceBook.load(url: '');
    final canada =
        DailyCosts.calculate(null, snapshot.entries['CAN'], 'CAD', null, null);
    expect(canada.observed,
        containsAll(['transit_pass_month', 'transit_single_ticket']));
    expect(canada.cheaperFrom, greaterThan(1));
    expect(canada.meal, greaterThan(0));
    expect(canada.groceries, isNull);
  });
  for (final tier in ['full_network', 'informal_only', 'no_public_transit']) {
    testWidgets('Food and public transport · ' + tier, (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final book = PriceBook({
        'USA': {
          'currency': 'USD',
          'food_pli': 1,
          'food_year': 2021,
          'transit_tier': tier
        }
      });
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: SingleChildScrollView(
                  child: DestinationExpenses(
                      iso: 'USA',
                      code: 'USD',
                      name: 'USA',
                      russian: false,
                      loading: false,
                      income: 1800,
                      db: null,
                      rates: null,
                      books: Future.value((book, book)))))));
      await tester.pumpAndSettle();
      expect(find.textContaining('Monthly groceries'), findsOneWidget);
      expect(find.textContaining('10 meals'), findsOneWidget);
      expect(find.text('Monthly pass'),
          tier == 'full_network' ? findsOneWidget : findsNothing);
      expect(find.text('Single ticket'),
          tier == 'no_public_transit' ? findsNothing : findsOneWidget);
      expect(find.textContaining('29 rides'),
          tier == 'full_network' ? findsOneWidget : findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
