import 'cloud_helper.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:what_if/main.dart';
import 'package:what_if/app_data.dart';
import 'package:what_if/currency_rates.dart';

late AppData testData;

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.pumpAndSettle();
  await Scrollable.ensureVisible(tester.element(finder),alignment:0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> loadApp(WidgetTester tester) async {
  await tester.pumpWidget(MediaQuery(
      data: MediaQueryData.fromView(tester.view)
          .copyWith(disableAnimations: true),
      child: WhatIfApp(
          initialData: testData,
          rateService: CurrencyRateService(disabled: true))));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Get started'));
  await tester.pumpAndSettle();
}

Future<void> firstStep(WidgetTester tester,
    {bool current = false, bool assess = false}) async {
  await tester.enterText(
      find.widgetWithText(TextFormField, 'Age (years)'), '30');
  if (current) {
    await chooseWorld(tester,'Australia',current:true);
    if (assess) await tapVisible(tester, find.byType(Switch));
  }
  await chooseWorld(tester,'United States');
  await tapVisible(tester, find.text('Continue'));
}

Future<void> incomeStep(WidgetTester tester) async {
  await tester.enterText(find.widgetWithText(TextFormField, 'Income'), '24000');
  await tapVisible(tester, find.widgetWithText(ChoiceChip, 'USD'));
  await tapVisible(tester, find.text('Continue'));
}

Future<void> destinationStep(WidgetTester tester) async {
  await tapVisible(tester, find.text('See your results'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    testData = await AppData.load();
  });
  testWidgets('world search selects Germany and Japan and defaults to EUR', (tester) async {
    await loadApp(tester);
    await tester.enterText(find.widgetWithText(TextFormField,'Age (years)'), '31');
    await chooseWorld(tester,'Germany',current:true);
    await chooseWorld(tester,'Japan');
    await tapVisible(tester,find.text('Continue'));
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip,'EUR')).selected,isTrue);
    await tester.enterText(find.widgetWithText(TextFormField,'Income'),'3000');
    await tapVisible(tester,find.text('Continue'));
    await destinationStep(tester);
    await tab(tester,'Your options');
    expect(find.text('Purchasing power'),findsOneWidget);
    await tab(tester,'Economy and costs');
    expect(find.text('Unemployment'),findsOneWidget);
  });

  testWidgets('destination works without current country and edits keep input',
      (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadApp(tester);
    expect(
        tester
            .widget<ChoiceChip>(
                find.widgetWithText(ChoiceChip, 'Not specified'))
            .selected,
        isTrue);
    await firstStep(tester);
    await incomeStep(tester);
    await destinationStep(tester);
    expect(
        find.textContaining(
            'If you suddenly found yourself in the United States'),
        findsOneWidget);
    await tab(tester,'Economy and costs');
    expect(find.text('Price level'), findsOneWidget);
    await tapVisible(tester, find.byTooltip('Edit my details'));
    await tapVisible(tester,find.text('Back'));
    expect(
        tester
            .widget<TextFormField>(
                find.widgetWithText(TextFormField, 'Age (years)'))
            .controller!
            .text,
        '30');
    expect(
        tester
            .widget<ChoiceChip>(
                find.widgetWithText(ChoiceChip, 'Not specified'))
            .selected,
        isTrue);
    await tapVisible(tester, find.text('Continue'));
    expect(
        tester
            .widget<TextFormField>(find.widgetWithText(TextFormField, 'Income'))
            .controller!
            .text,
        '24000');
  });

  testWidgets('required fields are validated at the relevant step',
      (tester) async {
    tester.view.physicalSize = const Size(700, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadApp(tester);
    await tapVisible(tester, find.text('Continue'));
    expect(
        find.text('You must be 18 or older to use the app.'), findsOneWidget);
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Age (years)'), '17');
    await tapVisible(tester, find.text('Continue'));
    expect(
        find.text('You must be 18 or older to use the app.'), findsOneWidget);
    expect(find.text('Choose a destination country'), findsOneWidget);
    await firstStep(tester);
    await tapVisible(tester, find.text('Continue'));
    expect(find.text('Enter an amount greater than zero'), findsOneWidget);
    await incomeStep(tester);
    await tapVisible(tester, find.text('See your results'));
    await tab(tester,'Economy and costs');
    expect(find.text('Price level'), findsOneWidget);
  });

  testWidgets('current country enables comparison and optional assessment',
      (tester) async {
    tester.view.physicalSize = const Size(700, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadApp(tester);
    await firstStep(tester, current: true, assess: true);
    await incomeStep(tester);
    await destinationStep(tester);
    await tab(tester,'Economy and costs');
    expect(find.text('Price level'), findsOneWidget);
    expect(find.text('CURRENT'), findsOneWidget);
    expect(find.text('DESTINATION'), findsOneWidget);
  });

  testWidgets('household income shows a comparable median and housing data',
      (tester) async {
    tester.view.physicalSize = const Size(700, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadApp(tester);
    await firstStep(tester);
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Income'), '51760');
    await tapVisible(tester, find.widgetWithText(ChoiceChip, 'USD'));
    await tapVisible(tester, find.text('Per year'));
    await tapVisible(tester,
        find.text('This is the total take-home income of my household'));
    await tapVisible(tester, find.text('Continue'));
    await destinationStep(tester);
    await tab(tester,'Your options');
    expect(find.textContaining('Around the local median'), findsOneWidget);
    await tab(tester,'Economy and costs');
    expect(find.text('Median household income'), findsOneWidget);
    expect(find.text('Rent burden'), findsOneWidget);
    expect(find.text('Consumption per person'), findsOneWidget);
  });

  testWidgets('language changes preserve values and translate results',
      (tester) async {
    tester.view.physicalSize = const Size(700, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadApp(tester);
    await firstStep(tester);
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Income'), '24000');
    await tapVisible(tester, find.widgetWithText(ChoiceChip, 'USD'));
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Русский').last);
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<TextFormField>(find.widgetWithText(TextFormField, 'Доход'))
            .controller!
            .text,
        '24000');
    await tapVisible(tester, find.text('Продолжить'));
    await tapVisible(tester, find.text('Посмотреть результат'));
    expect(find.textContaining('Если бы вы вдруг оказались в США'),
        findsOneWidget);
    await tester.tap(find.text('Русский'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English').last);
    await tester.pumpAndSettle();
    expect(
        find.textContaining(
            'If you suddenly found yourself in the United States'),
        findsOneWidget);
  });
}
