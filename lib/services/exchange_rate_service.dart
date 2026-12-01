import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Keeps the USD -> PHP rate. Tries the internet on startup and remembers the
/// last good value, so the app still works offline.
class ExchangeRateService {
  static const defaultRate = 63.0;
  static const _rateKey = 'usd_php_rate';
  static const _updatedKey = 'usd_php_updated';

  Future<double> savedRate() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble(_rateKey) ?? defaultRate;
  }

  Future<DateTime?> savedUpdated() async {
    final prefs = await SharedPreferences.getInstance();
    final text = prefs.getString(_updatedKey);
    return text == null ? null : DateTime.tryParse(text);
  }

  /// Returns the new rate, or null if the request failed (no internet etc.).
  Future<double?> fetchAndSave() async {
    try {
      final response = await http
          .get(Uri.parse('https://open.er-api.com/v6/latest/USD'))
          .timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return null;

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final rates = data['rates'] as Map<String, dynamic>;
      final rate = (rates['PHP'] as num?)?.toDouble();
      if (rate == null || rate <= 0) return null;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_rateKey, rate);
      await prefs.setString(_updatedKey, DateTime.now().toIso8601String());
      return rate;
    } catch (_) {
      return null;
    }
  }
}
