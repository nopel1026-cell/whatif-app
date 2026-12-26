import 'cloud_helper.dart';
import 'dart:convert';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:what_if/app_data.dart';
import 'package:what_if/currency_rates.dart';
import 'package:what_if/main.dart';

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppData data;
  setUpAll(() async => data = await AppData.load());
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> prepare(WidgetTester tester, CurrencyRateService service) async {
    tester.view.physicalSize = const Size(700, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MediaQuery(
        data: MediaQueryData.fromView(tester.view)
            .copyWith(disableAnimations: true),
        child: WhatIfApp(initialData: data, rateService: service)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Age (years)'), '18');
    await chooseWorld(tester, 'Canada');
    await tapVisible(tester, find.text('Continue'));
    expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'CAD'))
            .selected,
        isFalse);
    await tapVisible(tester, find.widgetWithText(ChoiceChip, 'CAD'));
  }

  testWidgets(
      'CAD income needs no conversion and Canadian costs request USD once',
      (tester) async {
    var calls = 0;
    final client = MockClient((_) async {
      calls++;
      return http.Response('', 500);
    });
    addTearDown(client.close);
    await prepare(tester, CurrencyRateService(client: client));
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Income'), '5000');
    await tapVisible(tester, find.text('Continue'));
    await tapVisible(tester, find.text('See your results'));
    await tab(tester, 'Your options');
    expect(find.textContaining('5000.00 CAD per month'), findsOneWidget);
    expect(find.textContaining('no exchange rate is needed'), findsOneWidget);
    await tab(tester, 'Economy and costs');
    expect(find.text('Price level'), findsOneWidget);
    expect(find.textContaining('US = 100'), findsOneWidget);
    expect(calls, 1);
  });

  testWidgets('manual RUB choice converts annual income and attributes rate',
      (tester) async {
    final now = DateTime.now().toUtc();
    final timestamp =
        now.subtract(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000;
    final client = MockClient((request) async => http.Response(
        jsonEncode({
          'result': 'success',
          'base_code': 'USD',
          'time_last_update_unix': timestamp,
          'time_next_update_unix': timestamp + 86400,
          'rates': {'USD': 1, 'CAD': 1.4, 'RUB': 100},
        }),
        200));
    addTearDown(client.close);
    await prepare(tester, CurrencyRateService(client: client));
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Income'), '120000');
    await tapVisible(tester, find.text('RUB'));
    await tapVisible(tester, find.text('Per year'));
    await tapVisible(tester, find.text('Continue'));
    await tapVisible(tester, find.text('See your results'));
    await tab(tester, 'Your options');
    await tester.pumpAndSettle();
    expect(find.textContaining('140.00 CAD per month'), findsOneWidget);
    expect(find.textContaining('Indicative rate updated'), findsOneWidget);
    expect(find.text('Rates By Exchange Rate API'), findsOneWidget);
  });

  testWidgets('offline cache displays its date and stale warning',
      (tester) async {
    final old = DateTime.now().toUtc().subtract(const Duration(days: 5));
    final timestamp = old.millisecondsSinceEpoch ~/ 1000;
    SharedPreferences.setMockInitialValues({
      CurrencyRateService.cacheKey: jsonEncode({
        'result': 'success',
        'base_code': 'USD',
        'time_last_update_unix': timestamp,
        'time_next_update_unix': timestamp + 86400,
        '_cached_at': old.toIso8601String(),
        'rates': {'USD': 1, 'CAD': 1.4, 'RUB': 100},
      })
    });
    final client = MockClient((_) async => throw StateError('offline'));
    addTearDown(client.close);
    await prepare(tester, CurrencyRateService(client: client));
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Income'), '10000');
    await tapVisible(tester, find.text('RUB'));
    await tapVisible(tester, find.text('Continue'));
    await tapVisible(tester, find.text('See your results'));
    await tab(tester, 'Your options');
    expect(find.textContaining('Cached rate.'), findsOneWidget);
    expect(find.textContaining('more than 3 days old'), findsOneWidget);
    expect(find.textContaining('Indicative rate updated'), findsOneWidget);
  });

  testWidgets('picture card flips only on its button and remembers the hint',
      (tester) async {
    final service = CurrencyRateService(disabled: true);
    addTearDown(service.client.close);
    await prepare(tester, service);
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Income'), '5000');
    await tapVisible(tester, find.text('Continue'));
    await tapVisible(tester, find.text('See your results'));
    await tab(tester, 'Development');
    final front = find.byKey(const ValueKey('scenario-front'));
    expect(front, findsOneWidget);
    final originalSize = tester.getSize(front);
    void checkCorner() {
      final button =
          tester.getRect(find.byKey(const ValueKey('scenario-flip')));
      final bounds = tester.getRect(front);
      expect(button.right, closeTo(bounds.right - 2, .1));
      expect(button.top, closeTo(bounds.top, .1));
    }

    checkCorner();
    expect(find.byTooltip('About this picture'), findsOneWidget);
    await tester.drag(front, const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('scenario-front')), findsOneWidget);
    await tapVisible(tester, find.byKey(const ValueKey('scenario-flip')));
    expect(find.byKey(const ValueKey('scenario-back')), findsOneWidget);
    expect(tester.getSize(find.byKey(const ValueKey('scenario-back'))),
        originalSize);
    checkCorner();
    expect(find.textContaining('mountain lake'), findsOneWidget);
    expect(find.byTooltip('Back to scenario'), findsOneWidget);
    expect(
        (await SharedPreferences.getInstance())
            .getBool('whatif_scenario_flip_learned_v1'),
        isNot(true));
    await tapVisible(tester, find.byKey(const ValueKey('scenario-flip')));
    expect(find.byKey(const ValueKey('scenario-front')), findsOneWidget);
    expect(tester.getSize(find.byKey(const ValueKey('scenario-front'))),
        originalSize);
    expect(find.text('About this picture'), findsNothing);
    expect(
        (await SharedPreferences.getInstance())
            .getBool('whatif_scenario_flip_learned_v1'),
        isTrue);
    expect(find.byTooltip('About this picture'), findsOneWidget);
    await tapVisible(tester, find.byKey(const ValueKey('scenario-flip')));
    expect(find.byKey(const ValueKey('scenario-back')), findsOneWidget);
    expect(find.byTooltip('Back to scenario'), findsOneWidget);
    await tapVisible(tester, find.byKey(const ValueKey('scenario-flip')));
    expect(find.byKey(const ValueKey('scenario-front')), findsOneWidget);

    // Recreate the application without clearing preferences to check persistence.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await prepare(tester, service);
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Income'), '5000');
    await tapVisible(tester, find.text('Continue'));
    await tapVisible(tester, find.text('See your results'));
    await tab(tester, 'Development');
    expect(find.text('About this picture'), findsNothing);
    expect(find.byTooltip('About this picture'), findsOneWidget);
  });
}
