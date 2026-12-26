// Browser-only smoke entrypoint for the country indicators panel.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:what_if/app_data.dart';
import 'package:what_if/country_summary.dart';
import 'dart:js_interop';

@JS('document.title')
external set status(JSString s);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final data = await AppData.load();
  FlutterError.onError = (e) => status = e.exceptionAsString().toJS;
  runApp(MaterialApp(
      home: Scaffold(
          body: SingleChildScrollView(
    child: CountrySummary(
        data: data,
        target: data.country('ZAF'),
        origin: data.country('CHN'),
        russian: false,
        name: (c) => c.iso3),
  ))));
  Future<void> settle() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    await WidgetsBinding.instance.endOfFrame;
  }

  Element find(bool Function(Widget) match) {
    final all = <Element>[];
    void visit(Element e) {
      if (match(e.widget)) all.add(e);
      e.visitChildren(visit);
    }

    visit(WidgetsBinding.instance.rootElement!);
    return all.single;
  }

  await settle();
  final card = find((w) => w.key == const ValueKey('PA.NUS.PRVT.PLI'));
  (card.widget as InkWell).onTap!();
  await settle();
  final close = find((w) =>
      w is TextButton && w.child is Text && (w.child as Text).data == 'Close');
  (close.widget as TextButton).onPressed!();
  await settle();
  status = 'COUNTRY_COMPARISON_CHROME_PASS'.toJS;
}
