import 'cloud_helper.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:what_if/app_data.dart';
import 'package:what_if/currency_rates.dart';
import 'package:what_if/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppData data;
  setUpAll(() async => data = await AppData.load());
  testWidgets(
      'currency defaults for every origin and destination through the form',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final names = {
      'RUS': 'Russia',
      'USA': 'United States',
      'GBR': 'England',
      'URY': 'Uruguay',
      'ZAF': 'South Africa',
      'POL': 'Poland',
      'NZL': 'New Zealand',
      'CAN': 'Canada',
      'CHN': 'China',
      'MNG': 'Mongolia',
      'AUS': 'Australia'
    };
    final service = CurrencyRateService(disabled: true);
    addTearDown(service.client.close);
    tester.view.physicalSize = const Size(700, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    var count = 0;
    for (final origin in <Country?>[
      null,
      ...data.countries.where((c) => names.containsKey(c.iso3))
    ]) {
      for (final target in data.countries.where((c) =>
          c.destination && c.iso3 != "AUS" && names.containsKey(c.iso3))) {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(MediaQuery(
            data: MediaQueryData.fromView(tester.view)
                .copyWith(disableAnimations: true),
            child: WhatIfApp(initialData: data, rateService: service)));
        await tester.pumpAndSettle();
        await tap(find.text('Get started'));
        await tester.enterText(
            find.widgetWithText(TextFormField, 'Age (years)'), '25');
        if (origin != null)
          await chooseWorld(tester,names[origin.iso3]!,current:true);
        await chooseWorld(tester,names[target.iso3]!);
        await tap(find.text('Continue'));
        final expected = origin?.currency;
        final selected = tester
            .widgetList<ChoiceChip>(find.byType(ChoiceChip))
            .where((c) => c.selected && c.label is Text)
            .map((c) => (c.label as Text).data)
            .toList();
        if (expected == null) {
          for (final code in tester
              .widgetList<ChoiceChip>(find.byType(ChoiceChip))
              .map((c) => (c.label as Text).data!)
              .where((v) => v.length == 3 && v == v.toUpperCase())) {
            expect(
                tester
                    .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, code))
                    .selected,
                isFalse,
                reason: 'No origin -> ${target.iso3}: no currency default');
          }
          await tester.enterText(
              find.widgetWithText(TextFormField, 'Income'), '5000');
          await tap(find.text('Continue'));
          expect(find.text('Please choose your income currency to continue.'),
              findsOneWidget);
          await tap(find.widgetWithText(ChoiceChip, target.currency));
          await tap(find.text('Continue'));
          expect(find.text('See your results'), findsOneWidget);
        } else {
          expect(selected, contains(expected),
              reason:
                  '${origin?.iso3 ?? 'none'} -> ${target.iso3} must select $expected');
          expect(
              tester
                  .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, expected))
                  .selected,
              isTrue);
        }
        count++;
      }
    }
    print(
        'Verified $count origin/destination combinations through the actual form.');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
