import 'dart:convert';

class ComparableValues {
  final int year;
  final double first, second;
  const ComparableValues(this.year, this.first, this.second);
}

class ComparisonPoint {
  final int year;
  final double value;
  const ComparisonPoint(this.year, this.value);
}

class CountryRank {
  final int rank, count;
  final String direction, method;
  const CountryRank(this.rank, this.count, this.direction, this.method);
}

/// Read-only country series. Only explicitly comparable metrics share a scale.
class ComparisonData {
  final Map<String, dynamic> metrics, series, ranks, estimates;
  const ComparisonData(this.metrics, this.series,
      [this.ranks = const {}, this.estimates = const {}]);

  factory ComparisonData.parse(String json, [String? rankJson]) {
    final data = jsonDecode(json) as Map<String, dynamic>;
    final rankData =
        rankJson == null ? null : jsonDecode(rankJson) as Map<String, dynamic>;
    return ComparisonData(
        data['metrics'] as Map<String, dynamic>,
        data['series'] as Map<String, dynamic>,
        (rankData?['ranks'] as Map<String, dynamic>?) ?? const {},
        data['estimates'] as Map<String, dynamic>? ?? const {});
  }

  Map? estimate(String id, String code) => estimates[id]?[code] as Map?;
  ComparisonPoint? display(String id, String code) {
    final actual = latest(id, code);
    if (actual != null) return actual;
    final e = estimate(id, code);
    return e == null
        ? null
        : ComparisonPoint(e['year'] as int, (e['value'] as num).toDouble());
  }

  ComparisonPoint? latest(String metric, String country) {
    final values = series[metric] is Map ? series[metric][country] : null;
    if (values is! Map) return null;
    final years = values.keys
        .map((k) => int.tryParse(k.toString()))
        .whereType<int>()
        .where((y) => values[y.toString()] is num)
        .toList()
      ..sort((a, b) => b.compareTo(a));
    if (years.isEmpty) return null;
    return ComparisonPoint(
        years.first, (values[years.first.toString()] as num).toDouble());
  }

  CountryRank? rank(String metric, String country, int year) {
    final countries = ranks[metric];
    final years = countries is Map ? countries[country] : null;
    final entry = years is Map ? years[year.toString()] : null;
    if (entry is! Map || entry['rank'] is! num || entry['count'] is! num)
      return null;
    return CountryRank(
        (entry['rank'] as num).toInt(),
        (entry['count'] as num).toInt(),
        entry['direction'] as String,
        entry['method'] as String);
  }

  ComparableValues? common(String metric, String first, String second) {
    final meta = metrics[metric];
    if (meta is! Map ||
        !['same_year', 'same_period'].contains(meta['comparison'])) {
      return null;
    }
    final values = series[metric];
    if (values is! Map || values[first] is! Map || values[second] is! Map) {
      return null;
    }
    final a = values[first] as Map, b = values[second] as Map;
    final years = a.keys
        .where((key) => b.containsKey(key) && a[key] is num && b[key] is num)
        .map((key) => int.tryParse(key.toString()))
        .whereType<int>()
        .toList()
      ..sort((a, b) => b.compareTo(a));
    if (years.isEmpty) return null;
    final year = years.first;
    return ComparableValues(year, (a[year.toString()] as num).toDouble(),
        (b[year.toString()] as num).toDouble());
  }
}
