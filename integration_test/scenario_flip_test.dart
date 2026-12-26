// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:what_if/scenario_card.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Android: picture card animates to the back and returns', (tester) async {
    var learned = false;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: StatefulBuilder(builder: (context, update) => ScenarioCard(
      countryCode: 'USA', image: 'assets/usa_scenario.png', heading: 'If you suddenly found yourself in the United States…',
      scenario: 'YOUR SCENARIO', assumption: 'Your income stays the same.', russian: false,
      hintDismissed: learned, onLearned: () => update(() => learned = true),
    ))))));
    await tester.pumpAndSettle();
    expect(find.byTooltip('About this picture'), findsOneWidget);
    final originalSize = tester.getSize(find.byKey(const ValueKey('scenario-front')));
    await tester.tap(find.byKey(const ValueKey('scenario-flip')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('scenario-back')), findsOneWidget);
    expect(tester.getSize(find.byKey(const ValueKey('scenario-back'))), originalSize);
    expect(find.textContaining('Statue of Liberty'), findsOneWidget);
    expect(find.byTooltip('Back to scenario'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('scenario-flip')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('scenario-front')), findsOneWidget);
    expect(tester.getSize(find.byKey(const ValueKey('scenario-front'))), originalSize);
    expect(find.text('About this picture'), findsNothing);
    expect(find.byTooltip('About this picture'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('scenario-flip')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('scenario-back')), findsOneWidget);
  });
}
