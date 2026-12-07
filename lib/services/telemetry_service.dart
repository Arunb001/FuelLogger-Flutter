import 'dart:async';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Privacy-safe wrapper around Firebase Crashlytics & Firebase Analytics.
///
/// Guards initialization gracefully when platform Firebase bindings or
/// `google-services.json` are unavailable (such as headless widget tests),
/// and coerces event parameters strictly to Analytics-safe `String` / `num`
/// values without collecting PII.
class TelemetryService {
  TelemetryService._();

  static bool _initialized = false;

  /// Optional test hook invoked on every [logEvent] call (even before [init]).
  @visibleForTesting
  static void Function(String name, Map<String, Object> params)? testEventSink;

  /// Optional test override to bypass native Firebase initialization checks.
  @visibleForTesting
  static bool disableFirebaseCallsForTest = false;

  static bool get isInitialized => _initialized;

  @visibleForTesting
  static void resetForTesting() {
    _initialized = false;
    testEventSink = null;
    disableFirebaseCallsForTest = false;
  }

  /// Initializes Firebase Core, Crashlytics fatal handlers, and Analytics context.
  static Future<bool> init({
    required String flavor,
    required String appVersion,
    int? buildNumber,
  }) async {
    if (disableFirebaseCallsForTest) return false;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      final crashlytics = FirebaseCrashlytics.instance;
      await crashlytics.setCrashlyticsCollectionEnabled(!kIsWeb);

      FlutterError.onError = (FlutterErrorDetails details) {
        FlutterError.presentError(details);
        crashlytics.recordFlutterFatalError(details);
      };

      PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
        crashlytics.recordError(error, stack, fatal: true);
        return true;
      };

      final versionLabel =
          buildNumber != null ? '$appVersion+$buildNumber' : appVersion;
      await crashlytics.setCustomKey('app_flavor', flavor);
      await crashlytics.setCustomKey('app_version', versionLabel);

      await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(true);
      await FirebaseAnalytics.instance.setUserProperty(
        name: 'app_flavor',
        value: flavor,
      );

      _initialized = true;
      return true;
    } catch (e) {
      _initialized = false;
      debugPrint('TelemetryService.init skipped: $e');
      return false;
    }
  }

  /// Updates safe non-PII vehicle count context in Crashlytics.
  static Future<void> updateVehicleCount(int count) async {
    if (!_initialized || disableFirebaseCallsForTest) return;
    try {
      await FirebaseCrashlytics.instance.setCustomKey(
        'vehicle_count',
        count < 0 ? 0 : count,
      );
    } catch (_) {}
  }

  /// Records a handled or non-fatal exception safely when telemetry is active.
  static Future<void> recordError(
    Object error,
    StackTrace? stack, {
    String? reason,
    bool fatal = false,
  }) async {
    if (!_initialized || disableFirebaseCallsForTest) return;
    try {
      await FirebaseCrashlytics.instance.recordError(
        error,
        stack,
        reason: reason,
        fatal: fatal,
      );
    } catch (_) {}
  }

  /// Sanitizes arbitrary maps into Firebase Analytics-compatible `String`/`num` pairs.
  @visibleForTesting
  static Map<String, Object> sanitizeParameters(
    Map<String, Object?>? raw,
  ) {
    final out = <String, Object>{};
    if (raw == null || raw.isEmpty) return out;
    for (final entry in raw.entries) {
      final cleanKey = entry.key.trim().replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '_');
      if (cleanKey.isEmpty) continue;
      final boundedKey =
          cleanKey.length > 40 ? cleanKey.substring(0, 40) : cleanKey;

      final val = entry.value;
      if (val == null) continue;
      if (val is bool) {
        out[boundedKey] = val ? 1 : 0;
      } else if (val is int || val is double) {
        out[boundedKey] = val;
      } else {
        final s = val.toString().trim();
        out[boundedKey] = s.length > 100 ? s.substring(0, 100) : s;
      }
    }
    return out;
  }

  /// Logs a privacy-safe feature usage event without blocking UI interactions.
  static Future<void> logEvent(
    String name, [
    Map<String, Object?>? parameters,
  ]) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) return;
    final sanitized = sanitizeParameters(parameters);

    testEventSink?.call(cleanName, sanitized);

    if (!_initialized || disableFirebaseCallsForTest) return;
    try {
      await FirebaseAnalytics.instance.logEvent(
        name: cleanName,
        parameters: sanitized.isEmpty ? null : sanitized,
      );
    } catch (e) {
      debugPrint('TelemetryService.logEvent($cleanName) ignored: $e');
    }
  }
}
