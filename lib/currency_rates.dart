import 'dart:convert';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'financial_models.dart';

/// Rates are retrieved at runtime; only an on-device, last-valid cache is kept.
class CurrencyRateService {
  static final endpoint = Uri.https('open.er-api.com', '/v6/latest/USD');
  // Only enabled explicitly in a local debug build with adb reverse.
  static final requestEndpoint = !kDebugMode ||
          const String.fromEnvironment('WHATIF_DEV_RATES_URL').isEmpty
      ? endpoint
      : Uri.parse(const String.fromEnvironment('WHATIF_DEV_RATES_URL'));
  static const cacheKey = 'whatif_exchange_rate_api_usd_v1';
  static const supported = {
    'RUB',
    'UYU',
    'MNT',
    'AUD',
    'USD',
    'GBP',
    'ZAR',
    'PLN',
    'NZD',
    'CAD',
    'CNY'
  };
  final http.Client client;
  final Future<SharedPreferences> Function() preferences;
  final DateTime Function() clock;
  final bool disabled;
  CurrencyRateService(
      {http.Client? client,
      Future<SharedPreferences> Function()? preferences,
      DateTime Function()? clock,
      this.disabled = false})
      : client = client ?? http.Client(),
        preferences = preferences ?? SharedPreferences.getInstance,
        clock = clock ?? DateTime.now;

  CurrencyRates? parse(String body, {required bool fromCache}) {
    try {
      final data = jsonDecode(body) as Map<String, dynamic>;
      if (data['result'] != 'success' || data['base_code'] != 'USD')
        return null;
      final update = data['time_last_update_unix'],
          next = data['time_next_update_unix'];
      if (update is! int || next is! int || update <= 0 || next <= update)
        return null;
      final updated =
          DateTime.fromMillisecondsSinceEpoch(update * 1000, isUtc: true);
      final now = clock().toUtc();
      if (updated.isAfter(now.add(const Duration(minutes: 5)))) return null;
      final rawRates = data['rates'];
      if (rawRates is! Map<String, dynamic>) return null;
      final rates = <String, double>{};
      for (final code in rawRates.keys) {
        if (!RegExp(r'^[A-Z]{3}$').hasMatch(code)) continue;
        final value = rawRates[code];
        if (value is num && value.isFinite && value > 0)
          rates[code] = value.toDouble();
      }
      if (rates['USD'] != 1.0) return null;
      final rawFetched = data['_cached_at'];
      final fetched =
          rawFetched is String ? DateTime.tryParse(rawFetched)?.toUtc() : now;
      if (fetched == null ||
          fetched.isAfter(now.add(const Duration(minutes: 5)))) return null;
      return CurrencyRates(
          perUsd: rates,
          updatedAt: updated,
          nextUpdateAt:
              DateTime.fromMillisecondsSinceEpoch(next * 1000, isUtc: true),
          fetchedAt: fetched,
          fromCache: fromCache);
    } catch (_) {
      return null;
    }
  }

  Future<CurrencyRates?> load() async {
    if (disabled) return null;
    SharedPreferences? prefs;
    CurrencyRates? cached;
    try {
      prefs = await preferences();
      final stored = prefs.getString(cacheKey);
      if (stored != null) cached = parse(stored, fromCache: true);
    } catch (_) {/* Storage failures must not block an online request. */}
    final now = clock().toUtc();
    if (cached != null &&
        (now.difference(cached.fetchedAt) < const Duration(hours: 1) ||
            (now.isBefore(cached.nextUpdateAt) &&
                now.difference(cached.fetchedAt) < const Duration(hours: 12))))
      return cached;
    try {
      final response = await client.get(requestEndpoint, headers: {
        'Accept': 'application/json'
      }).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return cached;
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      decoded['_cached_at'] = now.toIso8601String();
      final encoded = jsonEncode(decoded);
      final fresh = parse(encoded, fromCache: false);
      if (fresh == null) return cached;
      if (cached != null && fresh.updatedAt.isBefore(cached.updatedAt))
        return cached;
      try {
        await prefs?.setString(cacheKey, encoded);
      } catch (_) {/* Fresh response remains usable. */}
      return fresh;
    } catch (_) {
      return cached;
    }
  }
}
