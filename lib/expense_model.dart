import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'comparison_data.dart';
import 'financial_models.dart';

class PriceBook {
  static const endpoint = String.fromEnvironment('WHATIF_PRICES_URL',
      defaultValue:
          'https://raw.githubusercontent.com/nopel1026-cell/whatif-app/main/data/prices_snapshot.json');
  static bool get configured =>
      endpoint.isNotEmpty &&
      !endpoint.contains('<USER>') &&
      !endpoint.contains('<REPO>');
  static const baseline = {
    'rent_center': 1750,
    'rent_outside': 1250,
    'petrol_l': 1.0,
    'car_rental_day': 45,
    'compact_car_buy': 24000
  };
  final Map entries;
  final bool remote;
  const PriceBook(this.entries, {this.remote = false});

  static PriceBook parse(String raw, {bool remote = false}) {
    final json = jsonDecode(raw);
    if (json is! Map || json['version'] != 1 || json['countries'] is! Map)
      throw const FormatException('Invalid price book');
    return PriceBook(json['countries'] as Map, remote: remote);
  }

  static Future<PriceBook> load(
      {String url = endpoint, http.Client? client}) async {
    final uri = Uri.tryParse(url);
    if (!url.contains('<') &&
        uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty) {
      final connection = client ?? http.Client();
      try {
        final response =
            await connection.get(uri).timeout(const Duration(seconds: 6));
        if (response.statusCode == 200)
          return parse(utf8.decode(response.bodyBytes), remote: true);
      } catch (_) {/* Local asset remains available offline. */} finally {
        if (client == null) connection.close();
      }
    }
    return parse(await rootBundle.loadString('assets/prices_snapshot.json'));
  }

  ExpenseQuote quote(String iso, String code, ComparisonData? db,
      CurrencyRates? rates, PriceBook local) {
    const id = 'PA.NUS.PRVT.PLI';
    final point = db?.display(id, iso);
    final usd = code == 'USD' ? 1.0 : rates?.convert(1, 'USD', code);
    final factor = iso == 'USA'
        ? 1.0
        : point == null || point.value <= 0
            ? null
            : point.value / 100;
    final row = entries[iso] ?? local.entries[iso];
    final date = row is Map ? DateTime.tryParse(row['date'].toString()) : null;
    final valid = row is Map &&
        row['currency'] == code &&
        date != null &&
        !date.isAfter(DateTime.now().toUtc()) &&
        row['source'] is String &&
        row['source'].trim().isNotEmpty;
    final direct = <String>{};
    double? price(String key) {
      final v = valid ? row[key] : null;
      if (v is num && v.isFinite && v > 0) {
        direct.add(key);
        return v.toDouble();
      }
      final base = baseline[key];
      if (base == null ||
          factor == null ||
          usd == null ||
          usd <= 0 ||
          base <= 0) return null;
      final result = base * factor * usd;
      return result.isFinite && result > 0 ? result.toDouble() : null;
    }

    final center = price('rent_center'),
        outside = price('rent_outside'),
        fuel = price('petrol_l'),
        daily = price('car_rental_day'),
        car = price('compact_car_buy');
    final month = price('car_rental_month');
    if (month == null && direct.contains('car_rental_day'))
      direct.add('car_rental_month');
    return ExpenseQuote(
        center,
        outside,
        fuel,
        daily,
        month ?? (daily == null ? null : daily * 30),
        car,
        direct,
        direct.isEmpty
            ? ''
            : row['source'].toString() +
                ' · ' +
                date!.toIso8601String().split('T').first,
        month == null);
  }
}

class ExpenseQuote {
  final double? center, outside, fuel, daily, monthly, car;
  final Set<String> direct;
  final String source;
  final bool thirtyDays;
  const ExpenseQuote(this.center, this.outside, this.fuel, this.daily,
      this.monthly, this.car, this.direct, this.source, this.thirtyDays);
  int? months(double net, double rent, double other) {
    final rest = net - rent - other;
    if (car == null || rest <= 0 || !rest.isFinite || !((car! / rest).isFinite))
      return null;
    return (car! / rest).ceil();
  }
}
