import 'dart:math' as math;

/// A provider's single USD-based snapshot. It contains no personal details.
class CurrencyRates {
  final Map<String, double> perUsd;
  final DateTime updatedAt, nextUpdateAt, fetchedAt;
  final bool fromCache;
  const CurrencyRates({required this.perUsd, required this.updatedAt, required this.nextUpdateAt, required this.fetchedAt, required this.fromCache});

  double? convert(double amount, String from, String to) {
    if (!amount.isFinite || amount <= 0) return null;
    if (from == to) return amount;
    final source = perUsd[from], destination = perUsd[to];
    if (source == null || destination == null || source <= 0 || destination <= 0) return null;
    final result = amount / source * destination;
    return result.isFinite && result > 0 ? result : null;
  }

  bool isStale(DateTime now, {Duration maxAge = const Duration(days: 3)}) =>
      now.toUtc().difference(updatedAt.toUtc()) > maxAge;
}

class PriceLevel {
  final String country;
  final double value;
  final int year;
  const PriceLevel(this.country, this.value, this.year);
  double? relativeTo(PriceLevel other) =>
      year == other.year && value.isFinite && other.value.isFinite && value > 0 && other.value > 0 ? value / other.value * 100 : null;
}

class MedianIncome {
  final String country, currency;
  final double annualEquivalised;
  final int year;
  const MedianIncome(this.country, this.currency, this.annualEquivalised, this.year);

  /// Illustrative tolerance, not a percentile or a socioeconomic class.
  String? compare({required double annualNetHouseholdIncome, required int people, required String incomeCurrency, required int currentYear, required bool afterTax, required bool coversWholeHousehold}) {
    if (!afterTax || !coversWholeHousehold || currency != incomeCurrency || year > currentYear || currentYear - year > 3 || people < 1 || !annualEquivalised.isFinite || annualEquivalised <= 0 || !annualNetHouseholdIncome.isFinite || annualNetHouseholdIncome <= 0) return null;
    final ratio = annualNetHouseholdIncome / math.sqrt(people) / annualEquivalised;
    if (ratio < .9) return 'below';
    if (ratio > 1.1) return 'above';
    return 'around';
  }
}

class RentEstimate {
  final String country, city, currency;
  final String? dwellingType;
  final int? bedrooms;
  final double monthly;
  final DateTime observedAt;
  const RentEstimate({required this.country, required this.city, required this.currency, required this.monthly, required this.observedAt, this.dwellingType, this.bedrooms});
}

class HouseholdExpenses {
  final String country, city, currency;
  final double monthly;
  final DateTime observedAt;
  const HouseholdExpenses({required this.country, required this.city, required this.currency, required this.monthly, required this.observedAt});
}
