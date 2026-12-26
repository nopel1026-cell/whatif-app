import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:what_if/currency_rates.dart';
import 'package:http/http.dart' as http;
import 'dart:io';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Android: fetch a real rate snapshot without personal data', (tester) async {
    await tester.runAsync(() async {
      try {
        final socket = await SecureSocket.connect('open.er-api.com', 443, timeout: const Duration(seconds: 10), onBadCertificate: (certificate) {
          // Report the issuer, but always reject the untrusted certificate.
          // ignore: avoid_print
          print('Untrusted certificate issuer: ${certificate.issuer}');
          return false;
        });
        await socket.close();
      } catch (_) { /* The following HTTP request records the actual failure. */ }
    });
    final diagnostic = await tester.runAsync(() async {
      try {
        final response = await http.get(CurrencyRateService.endpoint).timeout(const Duration(seconds: 12));
        return 'HTTP ${response.statusCode}, response bytes ${response.bodyBytes.length}';
      } catch (error) { return 'Network error: $error'; }
    });
    // No personal information or rate data is printed.
    // ignore: avoid_print
    print(diagnostic);
    final service = CurrencyRateService();
    addTearDown(service.client.close);
    final rates = await tester.runAsync(service.load);
    expect(rates, isNotNull, reason: 'The device must reach the provider or have a valid saved cache.');
    expect(rates!.perUsd.keys.toSet(), containsAll(CurrencyRateService.supported));
    expect(rates.convert(1, 'RUB', 'USD'), isNotNull);
    expect(rates.convert(1, 'AUD', 'PLN'), isNotNull);
    expect(rates.convert(1, 'USD', 'MNT'), isNotNull);
    expect(rates.updatedAt.isAfter(DateTime.now().toUtc()), isFalse);
  });
}
