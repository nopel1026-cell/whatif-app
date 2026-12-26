import 'package:flutter_test/flutter_test.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:what_if/country_cloud.dart';

Future<void> chooseWorld(WidgetTester tester, String country,
    {bool current = false}) async {
  final scope = find.byType(CountryCloud).at(current ? 0 : 1);
  final input = find.descendant(of: scope, matching: find.byType(TextField));
  await tester.pumpAndSettle();
  await tester.ensureVisible(input);
  await tester.enterText(input, country);
  await tester.pumpAndSettle();
  final option = find
      .descendant(of: scope, matching: find.widgetWithText(ListTile, country))
      .first;
  await tester.ensureVisible(option);
  await tester.pumpAndSettle();
  await tester.tap(option);
  await tester.pumpAndSettle();
}

Future<void> tab(WidgetTester tester, String title) async {
  final f = find.text(title);
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}
