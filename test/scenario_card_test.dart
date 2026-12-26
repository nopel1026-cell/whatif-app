// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:what_if/scenario_card.dart';

void main() {
  test('every available destination has descriptions in both languages', () {
    expect(scenarioDescriptions.keys.toSet(), {'RUS','USA','GBR','URY','ZAF','POL','NZL','CAN','CHN','MNG'});
    for (final description in scenarioDescriptions.values) {
      expect(description.$1, isNotEmpty);
      expect(description.$2, isNotEmpty);
    }
  });

  testWidgets('Russian description and reduced-motion controls', (tester) async {
    var learned = false;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: MediaQuery(
      data: const MediaQueryData(disableAnimations: true),
      child: StatefulBuilder(builder: (context, update) => ScenarioCard(
        countryCode: 'RUS', image: 'assets/russia_scenario.png', heading: 'Если бы вы вдруг оказались в России…',
        scenario: 'ВАШ СЦЕНАРИЙ', assumption: 'Доход сохранён.', russian: true,
        hintDismissed: learned, onLearned: () => update(() => learned = true),
      )),
    ))));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Об этой картинке'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('scenario-flip')));
    await tester.pumpAndSettle();
    expect(find.textContaining('храма Василия Блаженного'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('scenario-flip')));
    await tester.pumpAndSettle();
    expect(learned, isTrue);
    expect(find.byTooltip('Об этой картинке'), findsOneWidget);
  });

  testWidgets('the front keeps the original card dimensions', (tester) async {
    const heading = 'If you suddenly found yourself in the United States…';
    const scenario = 'YOUR SCENARIO';
    const assumption = 'This estimate assumes you keep your current income after moving. We do not predict your future salary.';
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Align(alignment: Alignment.topLeft, child: SizedBox(width: 300, child: Container(
      key: const ValueKey('original-card'),
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      child: const Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(scenario, style: TextStyle(color: Color(0xffe1f5e5), fontWeight: FontWeight.w700, letterSpacing: 1)),
        SizedBox(height: 10),
        Text(heading, style: TextStyle(fontFamily: 'Fredoka', color: Colors.white, fontSize: 29, height: 1.18, fontWeight: FontWeight.w700)),
        SizedBox(height: 14),
        Text(assumption, style: TextStyle(height: 1.5, color: Colors.white)),
      ]),
    ))))));
    final originalSize = tester.getSize(find.byKey(const ValueKey('original-card')));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Align(alignment: Alignment.topLeft, child: SizedBox(width: 300, child: ScenarioCard(
      countryCode: 'USA', image: 'assets/usa_scenario.png', heading: heading, scenario: scenario,
      assumption: assumption, russian: false, hintDismissed: false, onLearned: () {},
    ))))));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(const ValueKey('scenario-front'))), originalSize);
    await tester.tap(find.byKey(const ValueKey('scenario-flip')));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(const ValueKey('scenario-back'))), originalSize);
  });

  testWidgets('descriptions fit on standard-width cards in both languages', (tester) async {
    for (final code in scenarioDescriptions.keys) {
      for (final russian in [false, true]) {
        await tester.pumpWidget(MaterialApp(home: Scaffold(body: Align(alignment: Alignment.topLeft, child: SizedBox(width: 300, child: ScenarioCard(
          key: ValueKey('$code:$russian'), countryCode: code, image: 'assets/usa_scenario.png',
          heading: russian ? 'Если бы вы вдруг оказались в стране…' : 'If you suddenly found yourself in this country…',
          scenario: russian ? 'ВАШ СЦЕНАРИЙ' : 'YOUR SCENARIO',
          assumption: russian ? 'Расчёт предполагает, что после переезда вы сохраняете текущий доход. Мы не прогнозируем вашу будущую зарплату.' : 'This estimate assumes you keep your current income after moving. We do not predict your future salary.',
          russian: russian, hintDismissed: false, onLearned: () {},
        ))))));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('scenario-flip')));
        await tester.pumpAndSettle();
        final scrollable = find.descendant(of: find.byKey(const ValueKey('scenario-back')), matching: find.byType(Scrollable));
        expect(tester.state<ScrollableState>(scrollable).position.maxScrollExtent, 0, reason: '$code, russian=$russian');
      }
    }
  });
}
