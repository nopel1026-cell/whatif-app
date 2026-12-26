import 'expense_model.dart';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'comparison_data.dart';

class Country {
  final String iso3, name, currency, english;
  final bool destination;
  const Country(this.iso3, this.name, this.currency, this.destination,
      [this.english = '']);
  factory Country.fromJson(Map<String, dynamic> json) => Country(
      json['iso3'] as String,
      json['name'] as String,
      json['currency'] as String,
      json['destination'] != false,
      json['en'] as String? ?? '');
}

class Indicator {
  final String country, name, source, unit;
  final int year;
  final double value;
  const Indicator(
      this.country, this.name, this.source, this.unit, this.year, this.value);
  factory Indicator.fromJson(Map<String, dynamic> json) => Indicator(
      json['country_iso3'] as String,
      json['indicator'] as String,
      json['source'] as String,
      json['unit'] as String,
      json['year'] as int,
      (json['value'] as num).toDouble());
}

class AppData {
  final List<Country> countries;
  final List<Indicator> indicators;
  final ComparisonData? comparisons;
  final PriceBook prices;
  const AppData(this.countries, this.indicators,
      {this.comparisons, this.prices = const PriceBook({})});
  static Future<AppData> load() async {
    final countryJson =
        jsonDecode(await rootBundle.loadString('assets/countries.json'))
            as List<dynamic>;
    final indicatorJson =
        jsonDecode(await rootBundle.loadString('assets/indicators.json'))
            as Map<String, dynamic>;
    final household = jsonDecode(
            await rootBundle.loadString('assets/household_benchmarks.json'))
        as Map<String, dynamic>;
    final comparisons = ComparisonData.parse(
        await rootBundle.loadString('assets/country_comparisons.json'),
        await rootBundle.loadString('assets/country_ranks.json'));
    return AppData(
        countryJson
            .map((e) => Country.fromJson(e as Map<String, dynamic>))
            .toList(),
        [
          ...(indicatorJson['observations'] as List<dynamic>)
              .map((e) => Indicator.fromJson(e as Map<String, dynamic>)),
          ...(household['observations'] as List<dynamic>)
              .map((e) => Indicator.fromJson(e as Map<String, dynamic>)),
        ],
        prices: PriceBook.parse(
            await rootBundle.loadString('assets/prices_snapshot.json')),
        comparisons: comparisons);
  }

  Country country(String code) => countries.firstWhere((c) => c.iso3 == code);
  Indicator? find(String code, String indicator) {
    for (final i in indicators) {
      if (i.country == code && i.name == indicator) return i;
    }
    return null;
  }
}
