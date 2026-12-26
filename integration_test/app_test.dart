// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:what_if/app_data.dart';
import 'package:what_if/main.dart';
import 'package:what_if/currency_rates.dart';

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  for (var i = 0; i < 4; i++) {
    final center = tester.getCenter(finder);
    final height = tester.getSize(find.byType(Scaffold).first).height;
    if (center.dy >= 90 && center.dy < height - 90) break;
    await tester.drag(find.byType(ListView).first, Offset(0, center.dy >= height - 90 ? -220 : 220));
    await tester.pumpAndSettle();
  }
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> completeJourney(WidgetTester tester) async {
  await tapVisible(tester, find.text('Continue'));
  await tapVisible(tester, find.text('Continue'));
  await tapVisible(tester, find.text('See your results'));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Android: guided journey and three comparison scenarios', (tester) async {
    final data = await AppData.load();
    await tester.pumpWidget(MediaQuery(data: MediaQueryData.fromView(tester.view).copyWith(disableAnimations: true), child: WhatIfApp(initialData: data, rateService: CurrencyRateService(disabled: true))));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('What If...'), findsOneWidget);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Not specified')).selected, isTrue);
    await tester.enterText(find.widgetWithText(TextFormField, 'Age (years)'), '30');
    await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    await tapVisible(tester, find.text('United States').last);
    await tapVisible(tester, find.text('Continue'));
    await tester.enterText(find.widgetWithText(TextFormField, 'Income'), '24000');
    await SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    await tapVisible(tester, find.text('Continue'));
    await tapVisible(tester, find.text('See your results'));
    expect(find.textContaining('If you suddenly found yourself in the United States'), findsOneWidget);
    expect(find.text('Price levels'), findsOneWidget);

    await tapVisible(tester, find.text('Edit my details'));
    expect(tester.widget<TextFormField>(find.widgetWithText(TextFormField, 'Age (years)')).controller!.text, '30');
    await tapVisible(tester, find.text('Australia'));
    await completeJourney(tester);
    expect(find.text('Price levels'), findsOneWidget);
    expect(find.text('Income in your current country'), findsNothing);

    await tapVisible(tester, find.text('Edit my details'));
    await tapVisible(tester, find.byType(Switch));
    await completeJourney(tester);
    expect(find.text('Price levels'), findsOneWidget);
    expect(find.text('Income in your current country'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
