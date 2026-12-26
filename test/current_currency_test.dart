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
  testWidgets('England to New Zealand defaults to GBP and allows manual NZD',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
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

    await tester.pumpWidget(MediaQuery(
        data: MediaQueryData.fromView(tester.view)
            .copyWith(disableAnimations: true),
        child: WhatIfApp(initialData: data, rateService: service)));
    await tester.pumpAndSettle();
    await tap(find.text('Get started'));
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Age (years)'), '25');
    await chooseWorld(tester,'England',current:true);
    await chooseWorld(tester,'New Zealand');
    await tap(find.text('Continue'));
    expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'GBP'))
            .selected,
        isTrue);
    expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'NZD'))
            .selected,
        isFalse);
    await tap(find.widgetWithText(ChoiceChip, 'NZD'));
    expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'NZD'))
            .selected,
        isTrue);
    await tap(find.text('Back'));
    await tap(find.widgetWithText(ChoiceChip, 'Not specified'));
    await tap(find.text('Continue'));
    for (final code in tester
        .widgetList<ChoiceChip>(find.byType(ChoiceChip))
        .map((c) => (c.label as Text).data!)
        .where((v) => v.length == 3 && v == v.toUpperCase())) {
      expect(
          tester
              .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, code))
              .selected,
          isFalse);
    }
  });
}
