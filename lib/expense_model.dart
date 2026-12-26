import 'dart:math' as math;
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
    'car_rental_day': 45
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
        daily = price('car_rental_day');
    final multiplier = factor == null || !factor.isFinite
        ? null
        : (0.65 + 0.35 * factor).clamp(0.78, 1.60);
    double? vehicle(double base, double minimum) {
      if (multiplier == null || usd == null || usd <= 0) return null;
      final converted = math.max(minimum, base * multiplier) * usd;
      return converted.isFinite && converted > 0 ? converted : null;
    }

    final month = price('car_rental_month');
    if (month == null && direct.contains('car_rental_day'))
      direct.add('car_rental_month');
    return ExpenseQuote(
        center,
        outside,
        fuel,
        daily,
        month ?? (daily == null ? null : daily * 30),
        vehicle(24000, 18500),
        vehicle(13500, 8500),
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
  final double? center, outside, fuel, daily, monthly, newCar, usedCar;
  final Set<String> direct;
  final String source;
  final bool thirtyDays;
  const ExpenseQuote(
      this.center,
      this.outside,
      this.fuel,
      this.daily,
      this.monthly,
      this.newCar,
      this.usedCar,
      this.direct,
      this.source,
      this.thirtyDays);
}

class CarAffordability {
  final double incomeMonths;
  const CarAffordability._(this.incomeMonths);
  static CarAffordability? calculate(double? price, double? income) {
    if (price == null ||
        income == null ||
        !price.isFinite ||
        !income.isFinite ||
        price <= 0 ||
        income <= 0) return null;
    final ratio = price / income;
    if (!(ratio / 0.25).isFinite) return null;
    return CarAffordability._(ratio);
  }

  int get monthsToBuy => (incomeMonths / 0.25).ceil();
  double get coveredByOneMonth => (1 / incomeMonths).clamp(0.0, 1.0);
}

/// Country-level references. Direct observations are already in local currency.
class DailyCosts {
  final double? groceries, meal, ticket, pass;
  final String network;
  final Map row;
  final Set<String> observed;
  const DailyCosts(this.groceries, this.meal, this.ticket, this.pass,
      this.network, this.row, this.observed);

  int? meals(double? income) {
    if (meal == null || income == null || income <= 0 || !income.isFinite)
      return null;
    final count = income * .1 / meal!;
    return count.isFinite ? count.floor() : null;
  }

  int? get cheaperFrom {
    if (ticket == null || pass == null) return null;
    final ratio = pass! / ticket!;
    if (!ratio.isFinite) return null;
    final nearest = ratio.round();
    return ((ratio - nearest).abs() < 1e-9 ? nearest : ratio.floor()) + 1;
  }

  static DailyCosts calculate(
      Map? remote, Map? local, String currency, double? fx, double? general) {
    bool matches(Map? m) => currency.isNotEmpty && m?['currency'] == currency;
    final row = <String, dynamic>{};
    if (matches(local)) row.addAll(Map<String, dynamic>.from(local!));
    if (matches(remote)) {
      if (remote!['fare_city'] != null &&
          remote['fare_city'] != row['fare_city'])
        row.removeWhere((k, _) =>
            k.startsWith('fare_') ||
            k.startsWith('transit_pass') ||
            k.startsWith('transit_single'));
      for (final entry in remote.entries) {
        if (entry.key is! String) continue;
        if (entry.key == 'food_pli' && entry.value is! num) continue;
        if (entry.key == 'transit_tier' &&
            ![
              'full_network',
              'informal_only',
              'no_public_transit',
              'local_network'
            ].contains(entry.value)) continue;
        if (entry.value is num &&
            (!(entry.value as num).isFinite || entry.value <= 0)) continue;
        if (entry.value != null) row[entry.key] = entry.value;
      }
    }
    final direct = <String>{};
    double? positive(dynamic v) =>
        v is num && v.isFinite && v > 0 ? v.toDouble() : null;
    double? cost(String key, double? usd) {
      final amount = positive(row[key]);
      if (amount != null) {
        direct.add(key);
        return amount;
      }
      return usd == null || fx == null ? null : positive(usd * fx);
    }

    final food = positive(row['food_pli']);
    if (row['fare_currency'] != null && row['fare_currency'] != currency) {
      row.removeWhere((id, _) =>
          id.startsWith('fare_') ||
          id.startsWith('transit_pass') ||
          id.startsWith('transit_single'));
    }
    if (row['meal_currency'] != null && row['meal_currency'] != currency)
      row.remove('casual_meal');
    if (row['monthly_groceries'] == null)
      row['monthly_groceries'] = row['groceries_month'];
    if (row['casual_meal'] == null)
      row['casual_meal'] = row['meal_inexpensive'];
    final home = cost(
        'monthly_groceries', food == null ? null : 385 * (.25 + .75 * food));
    final meal =
        cost('casual_meal', food == null ? null : 18 * (.15 + .85 * food));
    final recorded = row['transit_tier']?.toString() ?? 'unknown';
    final evidence = positive(row['transit_pass_month']) != null ||
        positive(row['transit_single_ticket']) != null;
    final level = (recorded == 'no_public_transit' && evidence) ||
            (recorded == 'informal_only' &&
                positive(row['transit_pass_month']) != null)
        ? 'local_network'
        : recorded;
    final full = level == 'full_network';
    final localOnly = level == 'informal_only';
    final fare = cost(
        'transit_single_ticket',
        general == null
            ? null
            : full
                ? 2.75 * general
                : localOnly
                    ? 1.20 * general
                    : null);
    final pass = cost(
        'transit_pass_month', general != null && full ? 78 * general : null);
    return DailyCosts(home, meal, fare, pass, level, row, direct);
  }
}
