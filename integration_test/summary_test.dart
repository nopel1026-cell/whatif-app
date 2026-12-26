// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:what_if/app_data.dart';
import 'package:what_if/country_summary.dart';

void main(){
 IntegrationTestWidgetsFlutterBinding.ensureInitialized();
 testWidgets('Phone: paired indicators flip and return',(tester)async{
 final data=await AppData.load();
 await tester.pumpWidget(MaterialApp(home:Scaffold(body:SafeArea(child:SingleChildScrollView(child:CountrySummary(data:data,target:data.country('ZAF'),origin:data.country('CHN'),russian:true,name:(c)=>c.name))))));
 await tester.pumpAndSettle();
 final card=find.byKey(const ValueKey('VC.IHR.PSRC.P5'));
 await tester.ensureVisible(card);
 await tester.pumpAndSettle();
 expect(find.text('Умышленные убийства'),findsOneWidget);
 await tester.tap(card);
 await tester.pumpAndSettle();
 expect(find.textContaining('Число жертв умышленных убийств'),findsOneWidget);
 await tester.tap(card);
 await tester.pumpAndSettle();
 expect(find.textContaining('43,72'),findsOneWidget);
 });
}
