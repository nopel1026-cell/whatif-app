import 'cloud_helper.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:what_if/app_data.dart';
import 'package:what_if/main.dart';
import 'package:what_if/currency_rates.dart';

const destinations = <String, String>{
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
};
const backgrounds = <String, String>{
  'RUS': 'russia',
  'USA': 'usa',
  'GBR': 'england',
  'URY': 'uruguay',
  'ZAF': 'south_africa',
  'POL': 'poland',
  'NZL': 'new_zealand',
  'CAN': 'canada',
  'CHN': 'china',
  'MNG': 'mongolia',
};

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppData data;
  setUpAll(() async {
    data = await AppData.load();
  });

  for (final destination in destinations.entries) {
    testWidgets('Russia to ${destination.value}: actual screens and data',
        (tester) async {
      tester.view.physicalSize = const Size(700, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(MediaQuery(
          data: MediaQueryData.fromView(tester.view)
              .copyWith(disableAnimations: true),
          child: WhatIfApp(
              initialData: data,
              rateService: CurrencyRateService(disabled: true))));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Age (years)'), '30');
      await chooseWorld(tester, 'Russia', current: true);
      await tapVisible(tester, find.byType(Switch));
      await chooseWorld(tester, destination.value);
      await tapVisible(tester, find.text('Continue'));
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Income'), '100000');
      await tapVisible(tester, find.text('RUB'));
      await tapVisible(tester, find.text('Continue'));
      await tapVisible(tester, find.text('See your results'));

      expect(find.textContaining('If you suddenly found yourself in'),
          findsOneWidget);
      final expectedAsset =
          'assets/${backgrounds[destination.key]}_scenario.png';
      expect(find.byWidgetPredicate((widget) {
        if (widget is! Container || widget.decoration is! BoxDecoration)
          return false;
        final image = (widget.decoration! as BoxDecoration).image?.image;
        return image is AssetImage && image.assetName == expectedAsset;
      }), findsOneWidget);
      expect(find.text('Human development · HDI'), findsOneWidget);
      expect(find.text('Life expectancy'), findsOneWidget);
      await tab(tester, 'Economy and costs');
      expect(find.text('Уровень цен'), findsNothing);
      expect(find.text('Price level'), findsOneWidget);
      expect(find.text('Median household income'), findsOneWidget);
      expect(
          find.text('Rent burden'),
          data.find('RUS', 'rent_burden') == null &&
                  data.find(destination.key, 'rent_burden') == null
              ? findsNothing
              : findsOneWidget);
      expect(find.textContaining('Rank #'), findsWidgets);
      if (destination.key == 'GBR')
        expect(find.textContaining('United Kingdom data'), findsWidgets);
      await tab(tester, 'Your options');
      expect(find.textContaining('100000 RUB'), findsOneWidget);
      if (destination.key == 'RUS') {
        expect(
            find.textContaining('no exchange rate is needed'), findsOneWidget);
      } else {
        expect(find.textContaining('exchange rate for this currency pair'),
            findsOneWidget);
      }

      await tab(tester, 'Economy and costs');
      expect(find.textContaining('Consumption per person'), findsWidgets);
      expect(tester.takeException(), isNull);

      final origin = data.find('RUS', 'PA.NUS.PRVT.PLI');
      final target = data.find(destination.key, 'PA.NUS.PRVT.PLI');
      final indicators = [
        'human_development_index',
        'life_expectancy_at_birth'
      ];
      final present = indicators
          .map((id) =>
              '$id=${data.find(destination.key, id)?.year ?? 'missing'}')
          .join(', ');
      expect(origin, isNotNull);
      expect(target, isNotNull);
      expect(target!.year, origin!.year);
      final ratio = (target.value / origin.value * 100).toStringAsFixed(1);

      expect(find.text('Average income per person'), findsOneWidget);
      debugPrint(
          'AUDIT ${destination.key}: price=${target.value} year=${target.year} vs Russia=${origin.value} ratio=$ratio; $present');
    });
  }
}
