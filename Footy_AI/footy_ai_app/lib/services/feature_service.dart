import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';

/// The server's feature switches (football_summary/features.yaml).
///
/// The app shows an event type only when its switch is on, so turning a
/// feature on or off on the server needs no new APK. Read fresh every time a
/// match screen opens (one small request), so an edit shows on the next visit.
class FeatureFlags {
  const FeatureFlags({required this.visibleEventTypes, this.flags = const {}});

  /// Raw event types (`goal`, `foul`, `yellow_card`, `pass` ...) to list.
  final Set<String> visibleEventTypes;

  /// Every switch by key (`detect_passes`, `passer_name` ...).
  final Map<String, bool> flags;

  /// Used when the server cannot be reached or predates features.yaml: the
  /// server's default switches (features.yaml as shipped: goals and fouls).
  static const fallback = FeatureFlags(visibleEventTypes: {'goal', 'foul'});

  bool shows(String eventType) =>
      visibleEventTypes.contains(eventType.trim().toLowerCase());

  bool isOn(String key) => flags[key] ?? false;

  factory FeatureFlags.fromJson(Map<String, dynamic> json) {
    final types = (json['visible_event_types'] as List<dynamic>? ?? const [])
        .map((type) => type.toString().toLowerCase())
        .toSet();
    final flags = <String, bool>{};
    (json['flags'] as Map<String, dynamic>? ?? const {}).forEach((key, value) {
      if (value is bool) flags[key] = value;
    });
    return FeatureFlags(visibleEventTypes: types, flags: flags);
  }
}

class FeatureService {
  static Future<FeatureFlags> load() async {
    try {
      final response = await http
          .get(
            Uri.parse('${AppConfig.processingApiBaseUrl}/api/features'),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return FeatureFlags.fallback;
      return FeatureFlags.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
    } catch (_) {
      return FeatureFlags.fallback;
    }
  }
}
