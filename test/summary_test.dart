// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:what_if/app_data.dart';
import 'package:what_if/country_summary.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppData data;
  setUpAll(() async {
    data = await AppData.load();
  });
  testWidgets('destination only has no current country column', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
      child: CountrySummary(
          data: data,
          target: data.country('CAN'),
          origin: null,
          russian: false,
          name: (c) => c.iso3),
    ))));
    await tester.pumpAndSettle();
    expect(find.text('DESTINATION'), findsOneWidget);
    expect(find.text('CURRENT'), findsNothing);
    expect(find.textContaining('Rank #'), findsWidgets);
    expect(find.text('Human development · HDI'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  for (final wide in [false, true]) {
    testWidgets('unified comparison and source sheet wide=$wide',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(wide ? 1024 : 320, 720);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      int selected = 0;
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: SingleChildScrollView(
                  child: StatefulBuilder(
                      builder: (_, update) => CountrySummary(
                          active: selected,
                          onSection: (v) => update(() => selected = v),
                          data: data,
                          target: data.country('GBR'),
                          origin: data.country('RUS'),
                          russian: !wide,
                          name: (c) => c.iso3))))));
      await tester.pumpAndSettle();
      expect(find.text('Country comparison'),
          wide ? findsOneWidget : findsNothing);
      expect(find.text('Общие показатели стран'),
          wide ? findsNothing : findsOneWidget);
      expect(find.text(wide ? 'CURRENT' : 'ТЕКУЩАЯ'), findsOneWidget);
      expect(find.text(wide ? 'DESTINATION' : 'НАЗНАЧЕНИЕ'), findsOneWidget);
      expect(find.textContaining(wide ? 'Rank #' : 'Место #'), findsWidgets);
      await tester.ensureVisible(
          find.text(wide ? 'Economy and costs' : 'Экономика и расходы'));
      await tester
          .tap(find.text(wide ? 'Economy and costs' : 'Экономика и расходы'));
      await tester.pumpAndSettle();
      final title = wide ? 'Price level' : 'Уровень цен';
      final f = find.text(title);
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
      expect(
          find.textContaining(
              wide ? 'The national price level' : 'Национальный уровень цен'),
          findsOneWidget);
      await tester.tap(find.text(wide ? 'Close' : 'Закрыть'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
