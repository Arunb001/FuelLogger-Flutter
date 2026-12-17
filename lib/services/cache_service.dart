import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/vehicle.dart';
import '../models/fuel_log.dart';
import '../models/fuel_card.dart';
import '../models/service_log.dart';
import '../models/vehicle_insurance.dart';
import '../models/vehicle_permit.dart';
import '../models/driving_licence.dart';
import '../models/trip.dart';
import '../models/app_update_config.dart';
import '../models/app_notification.dart';
import 'secure_storage_service.dart';
import 'supabase_service.dart';

class CacheService {
  static const String _keyActiveVehicle = 'active_vehicle';
  static const String _keyVehicleIcons = 'vehicle_icons';
  static const String _keyVehicleColors = 'vehicle_colors';
  static const String _keyCachedVehicles = 'cached_vehicles';
  static const String _keyPrefixLogs = 'cached_logs_';
  static const String _keyPrefixServiceLogs = 'cached_service_logs_';
  static const String _keyPrefixInsurances = 'cached_insurances_';
  static const String _keyPrefixPermits = 'cached_permits_';
  static const String _keyPrefixTrips = 'cached_trips_';
  static const String _keyHomeSummary = 'cached_home_summary_';
  static const String _keyFuelTypes = 'cached_fuel_types';
  static const String _keyFuelColors = 'cached_fuel_colors';
  static const String _keyServiceTypes = 'cached_service_types';
  static const String _keyPendingFuelDeletesPrefix =
      'pending_fuel_type_deletes_';
  static const String _keyPendingServiceDeletesPrefix =
      'pending_service_type_deletes_';
  static const String _keyFuelCardsPrefix = 'cached_fuel_cards_';
  static const String _keyDrivingLicencesPrefix = 'cached_driving_licences_';
  static const String _keyUpdateConfig = 'cached_app_update_config';
  static const String _keyThemeMode = 'app_theme_mode';
  static const String _keyBlackMode = 'app_black_mode';
  static const String _keyNotificationsPrefix = 'cached_notifications_';
  static const String _keySeenAnnouncements = 'seen_announcement_ids';
  static const String _keyTriggeredAlertsPrefix = 'triggered_alerts_';
  static const String _keyWelcomeShownPrefix = 'welcome_notif_shown_';
  static const String _keyNotifPrefs = 'notification_preferences';
  static const String _keyNudge25Migrated = 'notif_nudge_25_migrated_v1';
  static const String _keyCustomProfilePrefix = 'custom_user_profile_';

  static const List<String> fuelColorPalette = [
    '#FF9800', // Amber / Orange
    '#E91E63', // Pink
    '#FF5252', // Red
    '#4CAF50', // Green
    '#2196F3', // Blue
    '#9C27B0', // Purple
    '#00BCD4', // Cyan
    '#FFEB3B', // Yellow
    '#607D8B', // Blue Grey
    '#795548', // Brown
  ];

  static SharedPreferences? _prefs;

  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    await SecureStorageService.init(
      prefs: _prefs,
      sensitivePrefixes: const [
        _keyDrivingLicencesPrefix,
        _keyFuelCardsPrefix,
        _keyPrefixInsurances,
        _keyPrefixPermits,
        _keyCustomProfilePrefix,
      ],
    );
    await _migrateFillUpNudgeTo25();
  }

  static Future<void> _migrateFillUpNudgeTo25() async {
    final prefs = _prefs;
    if (prefs == null) return;
    if (prefs.getBool(_keyNudge25Migrated) == true) return;
    final raw = prefs.getString(_keyNotifPrefs);
    if (raw != null && raw.isNotEmpty) {
      try {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        final currentDays = (map['fill_up_nudge_days'] as num?)?.toInt();
        if (currentDays == 14) {
          map['fill_up_nudge_days'] = 25;
          await prefs.setString(_keyNotifPrefs, jsonEncode(map));
        }
      } catch (_) {}
    }
    await prefs.setBool(_keyNudge25Migrated, true);
  }

  static String getActiveVehicle({String defaultName = 'My Vehicle'}) {
    return _prefs?.getString(_keyActiveVehicle) ?? defaultName;
  }

  static String? getSavedActiveVehicleOrNull() {
    final val = _prefs?.getString(_keyActiveVehicle);
    return (val != null && val.trim().isNotEmpty) ? val.trim() : null;
  }

  static Future<void> setActiveVehicle(String name) async {
    await _prefs?.setString(_keyActiveVehicle, name);
  }

  static String getVehicleIcon(String vehicleName) {
    final raw = _prefs?.getString(_keyVehicleIcons);
    if (raw == null) return 'bike';
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return map[vehicleName] ?? 'bike';
    } catch (_) {
      return 'bike';
    }
  }

  static Future<void> setVehicleIcon(String vehicleName, String iconKey) async {
    final raw = _prefs?.getString(_keyVehicleIcons);
    Map<String, dynamic> map = {};
    if (raw != null) {
      try {
        map = jsonDecode(raw) as Map<String, dynamic>;
      } catch (_) {}
    }
    map[vehicleName] = iconKey;
    await _prefs?.setString(_keyVehicleIcons, jsonEncode(map));
  }

  static String getVehicleColor(String vehicleName) {
    final raw = _prefs?.getString(_keyVehicleColors);
    if (raw == null) return 'red';
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return map[vehicleName] ?? 'red';
    } catch (_) {
      return 'red';
    }
  }

  static Future<void> setVehicleColor(String vehicleName, String colorKey) async {
    final raw = _prefs?.getString(_keyVehicleColors);
    Map<String, dynamic> map = {};
    if (raw != null) {
      try {
        map = jsonDecode(raw) as Map<String, dynamic>;
      } catch (_) {}
    }
    map[vehicleName] = colorKey;
    await _prefs?.setString(_keyVehicleColors, jsonEncode(map));
  }

  /// Preserves icon & gradient color selection when a vehicle is renamed.
  static Future<void> migrateVehicleCustomization(String oldName, String newName) async {
    if (oldName == newName || newName.trim().isEmpty) return;
    final icon = getVehicleIcon(oldName);
    final color = getVehicleColor(oldName);
    await setVehicleIcon(newName, icon);
    await setVehicleColor(newName, color);
  }

  // ── Cached Vehicles List ──

  static List<Vehicle> getCachedVehicles() {
    final raw = _prefs?.getString(_keyCachedVehicles);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list.map((item) => Vehicle.fromJson(item as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveCachedVehicles(List<Vehicle> list) async {
    try {
      final jsonList = list.map((v) => v.toJson()).toList();
      await _prefs?.setString(_keyCachedVehicles, jsonEncode(jsonList));
    } catch (_) {}
  }

  // ── Cached Fuel Logs ──

  static List<FuelLog> getCachedLogs(String vehicleId) {
    if (vehicleId.isEmpty) return [];
    final raw = _prefs?.getString('$_keyPrefixLogs$vehicleId');
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list.map((item) => FuelLog.fromJson(item as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveCachedLogs(String vehicleId, List<FuelLog> logs) async {
    if (vehicleId.isEmpty) return;
    try {
      final jsonList = logs.map((log) => log.toJson()).toList();
      await _prefs?.setString('$_keyPrefixLogs$vehicleId', jsonEncode(jsonList));
    } catch (_) {}
  }

  // ── Cached Home Screen Summary ──

  static Map<String, double> getCachedHomeSummary(String vehicleId) {
    if (vehicleId.isEmpty) return {'avgMileage': 0.0, 'totalDistance': 0.0};
    final raw = _prefs?.getString('$_keyHomeSummary$vehicleId');
    if (raw == null) return {'avgMileage': 0.0, 'totalDistance': 0.0};
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return {
        'avgMileage': (map['avgMileage'] as num?)?.toDouble() ?? 0.0,
        'totalDistance': (map['totalDistance'] as num?)?.toDouble() ?? 0.0,
      };
    } catch (_) {
      return {'avgMileage': 0.0, 'totalDistance': 0.0};
    }
  }

  static Future<void> saveCachedHomeSummary(String vehicleId, double avgMileage, double totalDistance) async {
    if (vehicleId.isEmpty) return;
    try {
      await _prefs?.setString('$_keyHomeSummary$vehicleId', jsonEncode({
        'avgMileage': avgMileage,
        'totalDistance': totalDistance,
      }));
    } catch (_) {}
  }

  // ── Cached Fuel Types ──

  static String _fuelTypesKey([String? userId]) {
    final uid = userId ?? SupabaseService.userId;
    return uid.isNotEmpty ? '${_keyFuelTypes}_$uid' : _keyFuelTypes;
  }

  static String _fuelColorsKey([String? userId]) {
    final uid = userId ?? SupabaseService.userId;
    return uid.isNotEmpty ? '${_keyFuelColors}_$uid' : _keyFuelColors;
  }

  static void _migrateLegacyStandardFuelColorSync([String? userId]) {
    final key = _fuelColorsKey(userId);
    final raw = _prefs?.getString(key);
    if (raw == null || raw.isEmpty) return;
    try {
      final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final legacy = map['standard petrol'];
      const canonicalKey = 'standard / unleaded';
      if (legacy != null) {
        if (!map.containsKey(canonicalKey)) {
          map[canonicalKey] = legacy;
        }
        map.remove('standard petrol');
        _prefs?.setString(key, jsonEncode(map));
      }
    } catch (_) {}
  }

  static List<String> getCachedFuelTypes([String? userId]) {
    _migrateLegacyStandardFuelColorSync(userId);
    final key = _fuelTypesKey(userId);
    final list = _prefs?.getStringList(key);
    if (list != null && list.isNotEmpty) {
      final migrated = <String>[];
      final seenLower = <String>{};
      var didMigrate = false;
      for (final raw in list) {
        final clean = raw.trim();
        if (clean.isEmpty) {
          didMigrate = true;
          continue;
        }
        final lower = clean.toLowerCase();
        final normalized =
            (lower == 'standard petrol' || lower == 'standard / unleaded')
                ? FuelLog.defaultFuelType
                : clean;
        if (normalized != raw) {
          didMigrate = true;
        }
        if (seenLower.add(normalized.toLowerCase())) {
          migrated.add(normalized);
        } else {
          didMigrate = true;
        }
      }
      if (migrated.isNotEmpty) {
        if (didMigrate) {
          _prefs?.setStringList(key, migrated);
        }
        return migrated;
      }
    }
    // New user default: strictly ONE type "Standard / Unleaded"
    return [FuelLog.defaultFuelType];
  }

  static bool hasCachedFuelTypes([String? userId]) =>
      _prefs?.containsKey(_fuelTypesKey(userId)) ?? false;

  static Future<void> saveCachedFuelTypes(List<String> types, [String? userId]) async {
    final key = _fuelTypesKey(userId);
    await _prefs?.setStringList(key, types);
  }

  /// Renames [oldName] -> [newName] across cached fuel types, custom fuel color
  /// hex mappings, and all locally cached vehicle fuel logs for [userId].
  static Future<void> renameFuelTypeInCache(
    String oldName,
    String newName, [
    String? userId,
  ]) async {
    final oldClean = oldName.trim();
    final newClean = newName.trim();
    if (oldClean.isEmpty || newClean.isEmpty) return;

    final oldLower = oldClean.toLowerCase();
    final newLower = newClean.toLowerCase();

    // 1. Preserve custom (or default/hash) color hex under the new key.
    final preservedHex = getFuelColorHex(oldClean, userId);
    final colorKey = _fuelColorsKey(userId);
    final rawColors = _prefs?.getString(colorKey);
    Map<String, dynamic> colorMap = {};
    if (rawColors != null && rawColors.isNotEmpty) {
      try {
        colorMap = Map<String, dynamic>.from(jsonDecode(rawColors) as Map);
      } catch (_) {}
    }
    if (oldLower != newLower) {
      colorMap.remove(oldLower);
    }
    colorMap[newLower] = preservedHex;
    await _prefs?.setString(colorKey, jsonEncode(colorMap));

    // 2. Update cached fuel types list in place (deduping case-insensitively).
    final currentTypes = getCachedFuelTypes(userId);
    final updatedTypes = <String>[];
    final seenLower = <String>{};
    for (final item in currentTypes) {
      final candidate =
          item.trim().toLowerCase() == oldLower ? newClean : item.trim();
      if (candidate.isNotEmpty && seenLower.add(candidate.toLowerCase())) {
        updatedTypes.add(candidate);
      }
    }
    if (!seenLower.contains(newLower)) {
      updatedTypes.add(newClean);
    }
    await saveCachedFuelTypes(updatedTypes, userId);
    await removePendingFuelTypeDelete(newClean, userId);

    // 3. Update all cached vehicle logs across vehicles for this user.
    final vehicleIds = <String>{
      'local_primary',
      for (final v in getCachedVehicles())
        if (v.id.isNotEmpty) v.id,
    };
    final keys = _prefs?.getKeys() ?? const <String>{};
    for (final k in keys) {
      if (k.startsWith(_keyPrefixLogs)) {
        final vid = k.substring(_keyPrefixLogs.length);
        if (vid.isNotEmpty) vehicleIds.add(vid);
      }
    }
    final scopedUid = (userId ?? SupabaseService.userId).trim();
    for (final vid in vehicleIds) {
      final logs = getCachedLogs(vid);
      if (logs.isEmpty) continue;
      var changed = false;
      final updatedLogs = logs.map((log) {
        final sameUser =
            scopedUid.isEmpty || log.userId.isEmpty || log.userId == scopedUid;
        if (sameUser &&
            log.fuelType.trim().toLowerCase() == oldLower &&
            log.fuelType != newClean) {
          changed = true;
          return log.copyWith(fuelType: newClean);
        }
        return log;
      }).toList();
      if (changed) {
        await saveCachedLogs(vid, updatedLogs);
      }
    }
  }

  static String _scopedKey(String prefix, [String? userId]) {
    final uid = (userId ?? SupabaseService.userId).trim();
    return uid.isEmpty ? '${prefix}guest' : '$prefix$uid';
  }

  static List<String> _getStringQueue(String key) {
    final list = _prefs?.getStringList(key) ?? const [];
    final out = <String>[];
    final seen = <String>{};
    for (final raw in list) {
      final clean = raw.trim();
      if (clean.isNotEmpty && seen.add(clean.toLowerCase())) {
        out.add(clean);
      }
    }
    return out;
  }

  static Future<void> _updateStringQueue(
    String key,
    String item, {
    required bool add,
  }) async {
    final clean = item.trim();
    if (clean.isEmpty) return;
    final list = _getStringQueue(key)
      ..removeWhere((e) => e.toLowerCase() == clean.toLowerCase());
    if (add) {
      list.add(clean);
    }
    await _prefs?.setStringList(key, list);
  }

  static List<String> getPendingFuelTypeDeletes([String? userId]) =>
      _getStringQueue(_scopedKey(_keyPendingFuelDeletesPrefix, userId));

  static Future<void> addPendingFuelTypeDelete(String name, [String? userId]) =>
      _updateStringQueue(
        _scopedKey(_keyPendingFuelDeletesPrefix, userId),
        name,
        add: true,
      );

  static Future<void> removePendingFuelTypeDelete(
    String name, [
    String? userId,
  ]) =>
      _updateStringQueue(
        _scopedKey(_keyPendingFuelDeletesPrefix, userId),
        name,
        add: false,
      );

  // ── Cached Service Types (P7.4) ──

  static String _serviceTypesKey([String? userId]) {
    final uid = (userId ?? SupabaseService.userId).trim();
    return uid.isNotEmpty ? '${_keyServiceTypes}_$uid' : _keyServiceTypes;
  }

  static bool hasCachedServiceTypes([String? userId]) =>
      _prefs?.containsKey(_serviceTypesKey(userId)) ?? false;

  static List<String> getPendingServiceTypeDeletes([String? userId]) =>
      _getStringQueue(_scopedKey(_keyPendingServiceDeletesPrefix, userId));

  static Future<void> addPendingServiceTypeDelete(
    String name, [
    String? userId,
  ]) =>
      _updateStringQueue(
        _scopedKey(_keyPendingServiceDeletesPrefix, userId),
        name,
        add: true,
      );

  static Future<void> removePendingServiceTypeDelete(
    String name, [
    String? userId,
  ]) =>
      _updateStringQueue(
        _scopedKey(_keyPendingServiceDeletesPrefix, userId),
        name,
        add: false,
      );

  static List<String> getCachedServiceTypes([String? userId]) {
    final list = _prefs?.getStringList(_serviceTypesKey(userId));
    if (list != null && list.isNotEmpty) {
      final cleaned = <String>[];
      final seen = <String>{};
      for (final raw in list) {
        final t = raw.trim();
        if (t.isNotEmpty && seen.add(t.toLowerCase())) {
          cleaned.add(t);
        }
      }
      if (cleaned.isNotEmpty) return cleaned;
    }
    return [ServiceLog.defaultServiceType];
  }

  static Future<void> saveCachedServiceTypes(List<String> types, [String? userId]) async {
    final cleaned = <String>[];
    final seen = <String>{};
    for (final raw in types) {
      final t = raw.trim();
      if (t.isNotEmpty && seen.add(t.toLowerCase())) {
        cleaned.add(t);
      }
    }
    await _prefs?.setStringList(
      _serviceTypesKey(userId),
      cleaned.isNotEmpty ? cleaned : [ServiceLog.defaultServiceType],
    );
  }

  /// Clears user & vehicle session caches across SharedPreferences & SecureStorage on sign out (M-03).
  static Future<void> clearUserCache({
    String? userId,
    List<String> vehicleIds = const [],
  }) async {
    final prefs = _prefs;
    final uid = (userId ?? SupabaseService.userId).trim();
    if (prefs != null) {
      try {
        await prefs.remove(_keyActiveVehicle);
        await prefs.remove(_keyCachedVehicles);
        await prefs.remove(_keyFuelTypes);
        await prefs.remove(_keyFuelColors);
        await prefs.remove(_keyServiceTypes);

        final keysToDelete = <String>{};
        for (final key in prefs.getKeys()) {
          if (key.startsWith(_keyPrefixLogs) ||
              key.startsWith(_keyPrefixServiceLogs) ||
              key.startsWith(_keyPrefixInsurances) ||
              key.startsWith(_keyPrefixPermits) ||
              key.startsWith(_keyPrefixTrips) ||
              key.startsWith(_keyHomeSummary) ||
              key.startsWith(_keyFuelCardsPrefix) ||
              key.startsWith(_keyDrivingLicencesPrefix) ||
              key.startsWith(_keyCustomProfilePrefix) ||
              key.startsWith(_keyNotificationsPrefix) ||
              key.startsWith(_keyTriggeredAlertsPrefix) ||
              key.startsWith(_keyWelcomeShownPrefix) ||
              key.startsWith(_keyPendingFuelDeletesPrefix) ||
              key.startsWith(_keyPendingServiceDeletesPrefix)) {
            if (uid.isEmpty ||
                key.endsWith(uid) ||
                key.endsWith('guest') ||
                vehicleIds.any((vid) => vid.isNotEmpty && key.endsWith(vid))) {
              keysToDelete.add(key);
            }
          }
        }
        for (final vid in vehicleIds.where((id) => id.isNotEmpty)) {
          keysToDelete.addAll([
            '$_keyPrefixLogs$vid',
            '$_keyPrefixServiceLogs$vid',
            '$_keyPrefixInsurances$vid',
            '$_keyPrefixPermits$vid',
            '$_keyPrefixTrips$vid',
          ]);
        }
        for (final k in keysToDelete) {
          await prefs.remove(k);
        }
      } catch (_) {}
    }
    try {
      await SecureStorageService.deleteByPrefixes(const [
        _keyDrivingLicencesPrefix,
        _keyFuelCardsPrefix,
        _keyPrefixInsurances,
        _keyPrefixPermits,
        _keyCustomProfilePrefix,
      ]);
    } catch (_) {}
  }

  // ── Cached Fuel Cards (F9) ──

  static String _fuelCardsKey([String? userId]) {
    final uid = (userId ?? SupabaseService.userId).trim();
    return uid.isEmpty ? '${_keyFuelCardsPrefix}guest' : '$_keyFuelCardsPrefix$uid';
  }

  static List<FuelCard> getCachedFuelCards([String? userId]) {
    final raw = SecureStorageService.readSync(_fuelCardsKey(userId));
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => FuelCard.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveCachedFuelCards(List<FuelCard> cards, [String? userId]) async {
    try {
      final list = cards.map((c) => c.toJson()).toList();
      await SecureStorageService.write(_fuelCardsKey(userId), jsonEncode(list));
    } catch (_) {}
  }

  // ── Cached Update Config (F8) ──

  static AppUpdateConfig? getCachedUpdateConfig() {
    final raw = _prefs?.getString(_keyUpdateConfig);
    if (raw == null || raw.isEmpty) return null;
    try {
      return AppUpdateConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveCachedUpdateConfig(AppUpdateConfig config) async {
    try {
      await _prefs?.setString(_keyUpdateConfig, jsonEncode(config.toJson()));
    } catch (_) {}
  }

  // ── Theme Preference (F2) ──

  static String getSavedThemeMode() {
    return _prefs?.getString(_keyThemeMode) ?? 'system';
  }

  static Future<void> saveThemeMode(String mode) async {
    await _prefs?.setString(_keyThemeMode, mode);
  }

  static bool getIsBlackMode() {
    return _prefs?.getBool(_keyBlackMode) ?? false;
  }

  static Future<void> saveIsBlackMode(bool enabled) async {
    await _prefs?.setBool(_keyBlackMode, enabled);
  }

  // ── Service Logs Cache (F5) ──

  static List<ServiceLog> getCachedServiceLogs(String vehicleId) {
    if (vehicleId.isEmpty) return [];
    final raw = _prefs?.getString('$_keyPrefixServiceLogs$vehicleId');
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => ServiceLog.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveCachedServiceLogs(
      String vehicleId, List<ServiceLog> logs) async {
    if (vehicleId.isEmpty) return;
    final list = logs.map((l) => l.toJson()).toList();
    await _prefs?.setString('$_keyPrefixServiceLogs$vehicleId', jsonEncode(list));
  }

  // ── Vehicle Insurance Policies Cache (F11) ──

  static List<VehicleInsurance> getCachedInsurances(String vehicleId) {
    if (vehicleId.isEmpty) return [];
    final raw = SecureStorageService.readSync('$_keyPrefixInsurances$vehicleId');
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => VehicleInsurance.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveCachedInsurances(
      String vehicleId, List<VehicleInsurance> policies) async {
    if (vehicleId.isEmpty) return;
    final list = policies.map((p) => p.toJson()).toList();
    await SecureStorageService.write(
      '$_keyPrefixInsurances$vehicleId',
      jsonEncode(list),
    );
  }

  // ── Commercial Vehicle Permits Cache (M11 FEAT-02) ──

  static List<VehiclePermit> getCachedPermits(String vehicleId) {
    if (vehicleId.isEmpty) return [];
    final raw = SecureStorageService.readSync('$_keyPrefixPermits$vehicleId');
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => VehiclePermit.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveCachedPermits(
      String vehicleId, List<VehiclePermit> permits) async {
    if (vehicleId.isEmpty) return;
    try {
      final list = permits.map((p) => p.toJson()).toList();
      await SecureStorageService.write(
        '$_keyPrefixPermits$vehicleId',
        jsonEncode(list),
      );
    } catch (_) {}
  }

  // ── Trips & Trip Items Cache (M11 FEAT-03) ──

  static List<Trip> getCachedTrips(String vehicleId) {
    if (vehicleId.isEmpty) return [];
    final raw = _prefs?.getString('$_keyPrefixTrips$vehicleId');
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => Trip.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveCachedTrips(
      String vehicleId, List<Trip> trips) async {
    if (vehicleId.isEmpty) return;
    try {
      final list = trips.map((t) => t.toJson()).toList();
      await _prefs?.setString('$_keyPrefixTrips$vehicleId', jsonEncode(list));
    } catch (_) {}
  }

  // ── User-Scoped Driving Licences Cache (M10.5 FEAT-01) ──

  static List<DrivingLicence> getCachedDrivingLicences([String? userId]) {
    final raw = SecureStorageService.readSync(
      _scopedKey(_keyDrivingLicencesPrefix, userId),
    );
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => DrivingLicence.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveCachedDrivingLicences(
    List<DrivingLicence> licences, [
    String? userId,
  ]) async {
    try {
      final list = licences.map((l) => l.toJson()).toList();
      await SecureStorageService.write(
        _scopedKey(_keyDrivingLicencesPrefix, userId),
        jsonEncode(list),
      );
    } catch (_) {}
  }

  // ── Notifications & Announcements Cache (F6) ──

  static String _notifKey(String? userId) {
    final uid = (userId ?? SupabaseService.userId).trim();
    return uid.isEmpty
        ? '${_keyNotificationsPrefix}guest'
        : '$_keyNotificationsPrefix$uid';
  }

  static List<AppNotificationItem> getCachedNotifications([String? userId]) {
    final raw = _prefs?.getString(_notifKey(userId));
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      final items = list
          .map((e) => AppNotificationItem.fromJson(e as Map<String, dynamic>))
          .toList();
      items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return items;
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveCachedNotifications(
      List<AppNotificationItem> items, [String? userId]) async {
    final trimmed = items.take(50).map((i) => i.toJson()).toList();
    await _prefs?.setString(_notifKey(userId), jsonEncode(trimmed));
  }

  static Set<String> getSeenAnnouncementIds() {
    final list = _prefs?.getStringList(_keySeenAnnouncements) ?? const [];
    return list.toSet();
  }

  static Future<void> markAnnouncementSeen(String announcementId) async {
    final clean = announcementId.trim();
    if (clean.isEmpty) return;
    final current = getSeenAnnouncementIds();
    if (current.add(clean)) {
      await _prefs?.setStringList(_keySeenAnnouncements, current.toList());
    }
  }

  static Set<String> getTriggeredAlertKeys([String? userId]) {
    final uid = (userId ?? SupabaseService.userId).trim();
    final key = uid.isEmpty
        ? '${_keyTriggeredAlertsPrefix}guest'
        : '$_keyTriggeredAlertsPrefix$uid';
    return (_prefs?.getStringList(key) ?? const []).toSet();
  }

  static Future<void> addTriggeredAlertKey(String alertKey, [String? userId]) async {
    final clean = alertKey.trim();
    if (clean.isEmpty) return;
    final uid = (userId ?? SupabaseService.userId).trim();
    final key = uid.isEmpty
        ? '${_keyTriggeredAlertsPrefix}guest'
        : '$_keyTriggeredAlertsPrefix$uid';
    final current = getTriggeredAlertKeys(userId);
    if (current.add(clean)) {
      final list = current.toList();
      if (list.length > 200) {
        list.removeRange(0, list.length - 200);
      }
      await _prefs?.setStringList(key, list);
    }
  }

  static bool wasWelcomeNotificationShown([String? userId]) {
    final uid = (userId ?? SupabaseService.userId).trim();
    if (uid.isEmpty) return true;
    return _prefs?.getBool('$_keyWelcomeShownPrefix$uid') ?? false;
  }

  static Future<void> markWelcomeNotificationShown([String? userId]) async {
    final uid = (userId ?? SupabaseService.userId).trim();
    if (uid.isEmpty) return;
    await _prefs?.setBool('$_keyWelcomeShownPrefix$uid', true);
  }

  static NotificationPreferences getNotificationPreferences() {
    final raw = _prefs?.getString(_keyNotifPrefs);
    if (raw == null || raw.isEmpty) return const NotificationPreferences();
    try {
      return NotificationPreferences.fromJson(
          jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const NotificationPreferences();
    }
  }

  static Future<void> saveNotificationPreferences(
      NotificationPreferences prefs) async {
    await _prefs?.setString(_keyNotifPrefs, jsonEncode(prefs.toJson()));
  }

  // ── Cached Fuel Colors ──

  static String getFuelColorHex(String fuelName, [String? userId]) {
    final clean = fuelName.toLowerCase().trim();
    final key = _fuelColorsKey(userId);
    final raw = _prefs?.getString(key);
    if (raw != null) {
      try {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        if (map.containsKey(clean)) {
          return map[clean].toString();
        }
        if (clean == 'standard / unleaded' &&
            map.containsKey('standard petrol')) {
          return map['standard petrol'].toString();
        }
        if (clean == 'standard petrol' &&
            map.containsKey('standard / unleaded')) {
          return map['standard / unleaded'].toString();
        }
      } catch (_) {}
    }

    // Default color mappings matching the original Python app
    if (clean.contains('xp95')) return '#FF9800';
    if (clean.contains('xp100')) return '#E91E63';
    if (clean.contains('diesel')) return '#4CAF50';
    if (clean.contains('power')) return '#2196F3';
    if (clean.contains('unleaded') || clean.contains('standard') || clean.contains('petrol')) return '#FF5252';

    // Hash-based deterministic fallback from palette
    final hash = clean.codeUnits.fold(0, (acc, c) => acc + c);
    return fuelColorPalette[hash % fuelColorPalette.length];
  }

  static Future<void> setFuelColorHex(String fuelName, String hexColor, [String? userId]) async {
    final clean = fuelName.toLowerCase().trim();
    final key = _fuelColorsKey(userId);
    final raw = _prefs?.getString(key);
    Map<String, dynamic> map = {};
    if (raw != null) {
      try {
        map = jsonDecode(raw) as Map<String, dynamic>;
      } catch (_) {}
    }
    map[clean] = hexColor;
    await _prefs?.setString(key, jsonEncode(map));
  }

  // ── Cached Custom User Profile (M10.3) ──

  static String _profileKey([String? userId]) {
    final uid = (userId ?? SupabaseService.userId).trim();
    return uid.isEmpty
        ? '${_keyCustomProfilePrefix}guest'
        : '$_keyCustomProfilePrefix$uid';
  }

  static Map<String, String?> getCachedUserProfile([String? userId]) {
    final raw = SecureStorageService.readSync(_profileKey(userId));
    if (raw == null || raw.isEmpty) {
      return {'customName': null, 'customAvatarUrl': null};
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final name = map['customName']?.toString().trim();
      final url = map['customAvatarUrl']?.toString().trim();
      return {
        'customName': (name != null && name.isNotEmpty) ? name : null,
        'customAvatarUrl': (url != null && url.isNotEmpty) ? url : null,
      };
    } catch (_) {
      return {'customName': null, 'customAvatarUrl': null};
    }
  }

  static Future<void> saveCachedUserProfile({
    String? customName,
    String? customAvatarUrl,
    String? userId,
  }) async {
    final cleanName =
        (customName != null && customName.trim().isNotEmpty)
            ? customName.trim()
            : null;
    final cleanUrl =
        (customAvatarUrl != null && customAvatarUrl.trim().isNotEmpty)
            ? customAvatarUrl.trim()
            : null;
    await SecureStorageService.write(
      _profileKey(userId),
      jsonEncode({
        'customName': cleanName,
        'customAvatarUrl': cleanUrl,
      }),
    );
  }

  static Future<void> clearCachedUserProfile([String? userId]) async {
    await SecureStorageService.delete(_profileKey(userId));
  }
}
