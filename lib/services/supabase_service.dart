import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../config/env.dart';
import '../models/vehicle.dart';
import '../models/fuel_log.dart';
import '../models/fuel_card.dart';
import '../models/service_log.dart';
import '../models/vehicle_insurance.dart';
import '../models/vehicle_permit.dart';
import '../models/driving_licence.dart';
import '../models/trip.dart';
import '../models/trip_item.dart';
import '../models/app_notification.dart';
import 'cache_service.dart';

class SupabaseService {
  static SupabaseClient get client => Supabase.instance.client;

  static User? get currentUser {
    try {
      return client.auth.currentUser;
    } catch (_) {
      return null;
    }
  }

  static Session? get currentSession {
    try {
      return client.auth.currentSession;
    } catch (_) {
      return null;
    }
  }

  static bool get hasValidSession => currentSession != null;
  static bool get isAuthenticated => currentUser != null && hasValidSession;
  static String get userEmail => currentUser?.email ?? 'guest@fuellogger.app';
  static String get userId => currentUser?.id ?? '';

  // ── Authentication ──

  static Future<AuthResponse> signInWithPassword({
    required String email,
    required String password,
  }) async {
    return await client.auth.signInWithPassword(
      email: email.trim(),
      password: password.trim(),
    );
  }

  static String get authRedirectUrl =>
      AppConfig.isDev ? 'com.fuellogger.app.dev://auth' : 'fuellogger://auth';

  static Future<AuthResponse> signUpWithPassword({
    required String email,
    required String password,
  }) async {
    return await client.auth.signUp(
      email: email.trim(),
      password: password.trim(),
      emailRedirectTo: authRedirectUrl,
    );
  }

  static Future<AuthResponse?> signInWithGoogleNative() async {
    try {
      final GoogleSignIn googleSignIn = GoogleSignIn(
        serverClientId: AppConfig.googleWebClientId,
        scopes: ['email', 'profile'],
      );

      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
      if (googleUser == null) {
        return null; // User cancelled the sign-in sheet
      }

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final idToken = googleAuth.idToken;
      final accessToken = googleAuth.accessToken;

      if (idToken != null) {
        return await client.auth.signInWithIdToken(
          provider: OAuthProvider.google,
          idToken: idToken,
          accessToken: accessToken,
        );
      }
    } catch (e) {
      // If native sign-in fails, fall back to Supabase Web OAuth using the flavor redirect URL
      try {
        await client.auth.signInWithOAuth(
          OAuthProvider.google,
          redirectTo: authRedirectUrl,
        );
        return null;
      } catch (_) {
        rethrow;
      }
    }
    return null;
  }

  static Future<void> resetPassword(String email) async {
    await client.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: authRedirectUrl,
    );
  }

  static Future<UserResponse> updatePassword(String newPassword) async {
    return await client.auth.updateUser(
      UserAttributes(password: newPassword.trim()),
    );
  }

  static Future<void> signOut() async {
    try {
      final GoogleSignIn googleSignIn = GoogleSignIn();
      if (await googleSignIn.isSignedIn()) {
        await googleSignIn.signOut();
      }
    } catch (_) {}
    await client.auth.signOut();
  }

  // ── Vehicles CRUD ──

  static Future<List<Vehicle>> getVehicles() async {
    // 1. Try fetching from Supabase if authenticated with valid session
    if (isAuthenticated) {
      try {
        final res = await client
            .from('vehicles')
            .select()
            .order('created_at', ascending: true);

        final priorCached = {
          for (final item in CacheService.getCachedVehicles()) item.id: item,
        };
        final List<Vehicle> vehicles = (res as List).map((x) {
          final v = Vehicle.fromJson(x);
          final icon = CacheService.getVehicleIcon(v.name);
          final color = CacheService.getVehicleColor(v.name);
          final hasCloudPuc = x is Map && x.containsKey('puc_expiry_date');
          final hasCloudRoadTax = x is Map &&
              (x.containsKey('road_tax_valid_from') ||
                  x.containsKey('road_tax_valid_to'));
          final prior = priorCached[v.id];
          return v.copyWith(
            iconKey: icon,
            colorKey: color,
            pucExpiryDate:
                (!hasCloudPuc && prior != null) ? prior.pucExpiryDate : null,
            pucRenewalMonths:
                (!hasCloudPuc && prior != null) ? prior.pucRenewalMonths : null,
            roadTaxValidFrom: (!hasCloudRoadTax && prior != null)
                ? prior.roadTaxValidFrom
                : null,
            roadTaxValidTo: (!hasCloudRoadTax && prior != null)
                ? prior.roadTaxValidTo
                : null,
          );
        }).toList();

        if (vehicles.isNotEmpty) {
          await CacheService.saveCachedVehicles(vehicles);
          return vehicles;
        }

        // If authenticated user has 0 vehicles in cloud (new user), auto-provision initial vehicle
        final initial = await addVehicle('My Vehicle');
        if (initial != null) {
          await setActiveVehicle(initial.id);
          return [initial.copyWith(isActive: true)];
        }
      } catch (_) {
        // Network or offline error: fallback to locally cached vehicles
        final localCached = CacheService.getCachedVehicles();
        if (localCached.isNotEmpty) {
          return localCached;
        }
      }
    }

    // 2. Fallback to locally cached vehicles
    final cached = CacheService.getCachedVehicles();
    if (cached.isNotEmpty) {
      return cached;
    }

    // 3. Fallback: create default initial vehicle and cache it
    final defaultVehicle = Vehicle(
      id: 'local_primary',
      userId: userId,
      name: 'My Vehicle',
      iconKey: 'bike',
      colorKey: 'red',
    );
    await CacheService.saveCachedVehicles([defaultVehicle]);
    return [defaultVehicle];
  }

  static Future<Vehicle?> addVehicle(String name) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) return null;

    if (isAuthenticated) {
      try {
        final res = await client.from('vehicles').insert({
          'user_id': userId,
          'name': cleanName,
          'is_active': false,
        }).select().single();
        final v = Vehicle.fromJson(res);
        final cached = CacheService.getCachedVehicles();
        cached.add(v);
        await CacheService.saveCachedVehicles(cached);
        return v;
      } catch (_) {}
    }

    // Offline / Guest / Local fallback
    final localVehicle = Vehicle(
      id: 'local_${DateTime.now().millisecondsSinceEpoch}',
      userId: userId,
      name: cleanName,
      iconKey: 'bike',
      colorKey: 'red',
    );
    final cached = CacheService.getCachedVehicles();
    cached.add(localVehicle);
    await CacheService.saveCachedVehicles(cached);
    return localVehicle;
  }

  static Future<bool> renameVehicle(String id, String newName) async {
    final clean = newName.trim();
    if (clean.isEmpty) return false;

    // Update in Supabase if online and cloud ID
    if (isAuthenticated && id.isNotEmpty && !id.startsWith('local_')) {
      try {
        await client
            .from('vehicles')
            .update({
              'name': clean,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            })
            .eq('id', id)
            .eq('user_id', userId);
      } catch (e) {
        debugPrint('SupabaseService.renameVehicle error: $e');
      }
    }

    // Always update in local cache by vehicle id
    final cached = CacheService.getCachedVehicles();
    final idx = cached.indexWhere((v) => v.id == id);
    if (idx != -1) {
      await CacheService.migrateVehicleCustomization(cached[idx].name, clean);
      cached[idx] = cached[idx].copyWith(name: clean);
      await CacheService.saveCachedVehicles(cached);
    }
    return true;
  }

  static Future<bool> deleteVehicle(String id) async {
    if (isAuthenticated && id.isNotEmpty && !id.startsWith('local_')) {
      try {
        await client.from('vehicles').delete().eq('id', id);
      } catch (_) {}
    }

    final cached = CacheService.getCachedVehicles();
    cached.removeWhere((x) => x.id == id);
    await CacheService.saveCachedVehicles(cached);
    return true;
  }

  /// Atomically sets [vehicleId] as active in Supabase via `set_active_vehicle` RPC
  /// and mirrors `isActive` state into local cache.
  static Future<bool> setActiveVehicle(String vehicleId) async {
    if (vehicleId.isEmpty) return false;

    final cached = CacheService.getCachedVehicles();
    if (cached.isNotEmpty) {
      final updated = cached.map((v) => v.copyWith(isActive: v.id == vehicleId)).toList();
      await CacheService.saveCachedVehicles(updated);
    }

    if (isAuthenticated && !vehicleId.startsWith('local_')) {
      try {
        await client.rpc('set_active_vehicle', params: {'p_vehicle_id': vehicleId});
        return true;
      } catch (e) {
        debugPrint('SupabaseService.setActiveVehicle RPC error: $e');
        return false;
      }
    }
    return true;
  }

  /// Updates a vehicle's Pollution Certificate (PUC) expiry date and renewal cycle.
  static Future<bool> updateVehiclePuc(
    String vehicleId, {
    String? pucExpiryDate,
    required int pucRenewalMonths,
  }) async {
    if (vehicleId.isEmpty) return false;
    final cleanExpiry = (pucExpiryDate != null && pucExpiryDate.trim().isNotEmpty)
        ? pucExpiryDate.trim()
        : null;
    final safeMonths = pucRenewalMonths > 0 ? pucRenewalMonths : 6;

    if (isAuthenticated && !vehicleId.startsWith('local_')) {
      try {
        await client
            .from('vehicles')
            .update({
              'puc_expiry_date': cleanExpiry,
              'puc_renewal_months': safeMonths,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            })
            .eq('id', vehicleId)
            .eq('user_id', userId);
      } catch (e) {
        debugPrint('SupabaseService.updateVehiclePuc error: $e');
      }
    }

    final cached = CacheService.getCachedVehicles();
    final idx = cached.indexWhere((v) => v.id == vehicleId);
    if (idx != -1) {
      cached[idx] = cached[idx].copyWith(
        pucExpiryDate: cleanExpiry,
        clearPucExpiryDate: cleanExpiry == null,
        pucRenewalMonths: safeMonths,
      );
      await CacheService.saveCachedVehicles(cached);
    }
    return true;
  }

  /// Updates a vehicle's Fitness Certificate (FC) validity window and optional renewal interval.
  static Future<bool> updateVehicleFc(
    String vehicleId, {
    String? fcValidFrom,
    String? fcValidTo,
    int? fcRenewalMonths,
  }) async {
    if (vehicleId.isEmpty) return false;
    final cleanFrom = (fcValidFrom != null && fcValidFrom.trim().isNotEmpty)
        ? fcValidFrom.trim()
        : null;
    final cleanTo = (fcValidTo != null && fcValidTo.trim().isNotEmpty)
        ? fcValidTo.trim()
        : null;
    final safeMonths =
        (fcRenewalMonths != null && fcRenewalMonths > 0) ? fcRenewalMonths : null;

    if (isAuthenticated && !vehicleId.startsWith('local_')) {
      try {
        await client
            .from('vehicles')
            .update({
              'fc_valid_from': cleanFrom,
              'fc_valid_to': cleanTo,
              'fc_renewal_months': safeMonths,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            })
            .eq('id', vehicleId)
            .eq('user_id', userId);
      } catch (e) {
        debugPrint('SupabaseService.updateVehicleFc error: $e');
        return false;
      }
    }

    final cached = CacheService.getCachedVehicles();
    final idx = cached.indexWhere((v) => v.id == vehicleId);
    if (idx != -1) {
      cached[idx] = cached[idx].copyWith(
        fcValidFrom: cleanFrom,
        clearFcValidFrom: cleanFrom == null,
        fcValidTo: cleanTo,
        clearFcValidTo: cleanTo == null,
        fcRenewalMonths: safeMonths,
        clearFcRenewalMonths: safeMonths == null,
      );
      await CacheService.saveCachedVehicles(cached);
    }
    return true;
  }

  /// Updates a vehicle's Commercial Road Tax validity window.
  static Future<bool> updateVehicleRoadTax(
    String vehicleId, {
    String? roadTaxValidFrom,
    String? roadTaxValidTo,
  }) async {
    if (vehicleId.isEmpty) return false;
    final cleanFrom =
        (roadTaxValidFrom != null && roadTaxValidFrom.trim().isNotEmpty)
            ? roadTaxValidFrom.trim().split('T').first
            : null;
    final cleanTo =
        (roadTaxValidTo != null && roadTaxValidTo.trim().isNotEmpty)
            ? roadTaxValidTo.trim().split('T').first
            : null;

    if (cleanFrom != null && cleanTo != null) {
      final start = DateTime.tryParse(cleanFrom);
      final end = DateTime.tryParse(cleanTo);
      if (start != null && end != null && end.isBefore(start)) {
        return false;
      }
    }

    if (isAuthenticated && !vehicleId.startsWith('local_')) {
      try {
        await client
            .from('vehicles')
            .update({
              'road_tax_valid_from': cleanFrom,
              'road_tax_valid_to': cleanTo,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            })
            .eq('id', vehicleId)
            .eq('user_id', userId);
      } catch (e) {
        debugPrint('SupabaseService.updateVehicleRoadTax error: $e');
        return false;
      }
    }

    final cached = CacheService.getCachedVehicles();
    final idx = cached.indexWhere((v) => v.id == vehicleId);
    if (idx != -1) {
      cached[idx] = cached[idx].copyWith(
        roadTaxValidFrom: cleanFrom,
        clearRoadTaxValidFrom: cleanFrom == null,
        roadTaxValidTo: cleanTo,
        clearRoadTaxValidTo: cleanTo == null,
      );
      await CacheService.saveCachedVehicles(cached);
    }
    return true;
  }

  static Future<bool> updateVehicleCommercial(
    String vehicleId,
    bool isCommercial,
  ) async {
    if (vehicleId.isEmpty) return false;
    if (isAuthenticated && !vehicleId.startsWith('local_')) {
      try {
        await client
            .from('vehicles')
            .update({
              'is_commercial': isCommercial,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            })
            .eq('id', vehicleId)
            .eq('user_id', userId);
      } catch (e) {
        debugPrint('SupabaseService.updateVehicleCommercial error: $e');
        return false;
      }
    }

    final cached = CacheService.getCachedVehicles();
    final idx = cached.indexWhere((v) => v.id == vehicleId);
    if (idx != -1) {
      cached[idx] = cached[idx].copyWith(isCommercial: isCommercial);
      await CacheService.saveCachedVehicles(cached);
    }
    return true;
  }

  // ── Fuel Logs CRUD ──

  static Future<List<FuelLog>> getFuelLogs(String vehicleId) async {
    if (vehicleId.isEmpty) return [];

    if (isAuthenticated && !vehicleId.startsWith('local_')) {
      try {
        final res = await client
            .from('fuel_logs')
            .select()
            .eq('vehicle_id', vehicleId)
            .order('run_id', ascending: false)
            .order('from_odometer', ascending: false);

        final logs = (res as List).map((x) => FuelLog.fromJson(x)).toList();
        await CacheService.saveCachedLogs(vehicleId, logs);
        return logs;
      } catch (_) {}
    }

    // Return locally cached logs
    return CacheService.getCachedLogs(vehicleId);
  }

  static Future<FuelLog?> addFuelLog(FuelLog log) async {
    if (isAuthenticated && log.vehicleId.isNotEmpty && !log.vehicleId.startsWith('local_')) {
      try {
        final res = await client.from('fuel_logs').insert(log.toJson()).select().single();
        final created = FuelLog.fromJson(res);
        final list = CacheService.getCachedLogs(log.vehicleId);
        list.insert(0, created);
        await CacheService.saveCachedLogs(log.vehicleId, list);
        return created;
      } catch (_) {}
    }

    // Local / Offline fallback
    final localLog = FuelLog(
      id: log.id.isNotEmpty ? log.id : 'log_${DateTime.now().millisecondsSinceEpoch}',
      userId: log.userId,
      vehicleId: log.vehicleId,
      runId: log.runId,
      date: log.date,
      fuelType: log.fuelType,
      fuelDensity: log.fuelDensity,
      fuelCost: log.fuelCost,
      litersToFill: log.litersToFill,
      costPerLtr: log.costPerLtr,
      fromOdometer: log.fromOdometer,
      toOdometer: log.toOdometer,
      distanceTraveled: log.distanceTraveled,
      fuelConsumed: log.fuelConsumed,
      calculatedMileage: log.calculatedMileage,
      costPerKm: log.costPerKm,
      fuelFillFlag: log.fuelFillFlag,
      stationName: log.stationName,
      remark: log.remark,
      fuelCardId: log.fuelCardId,
      createdAt: DateTime.now(),
    );

    final list = CacheService.getCachedLogs(log.vehicleId);
    list.insert(0, localLog);
    await CacheService.saveCachedLogs(log.vehicleId, list);
    return localLog;
  }

  static Future<bool> updateFuelLog(String id, String vehicleId, Map<String, dynamic> data) async {
    if (isAuthenticated && id.isNotEmpty && !id.startsWith('log_')) {
      try {
        await client.from('fuel_logs').update(data).eq('id', id);
      } catch (_) {}
    }

    // Update locally cached logs
    final list = CacheService.getCachedLogs(vehicleId);
    final idx = list.indexWhere((x) => x.id == id);
    if (idx != -1) {
      final existing = list[idx];
      final updated = existing.copyWith(
        date: data['date'] != null ? data['date'].toString() : existing.date,
        fuelCost: data['fuel_cost'] != null ? (data['fuel_cost'] as num).toDouble() : existing.fuelCost,
        litersToFill: data['liters_to_fill'] != null ? (data['liters_to_fill'] as num).toDouble() : existing.litersToFill,
        fromOdometer: data['from_odometer'] != null ? (data['from_odometer'] as num).toDouble() : existing.fromOdometer,
        fuelType: data['fuel_type'] != null ? data['fuel_type'].toString() : existing.fuelType,
        fuelDensity: data['fuel_density'] != null ? (data['fuel_density'] as num).toDouble() : existing.fuelDensity,
        fuelFillFlag: data['fuel_fill_flag'] != null ? data['fuel_fill_flag'].toString() : existing.fuelFillFlag,
        stationName: data.containsKey('station_name') ? (data['station_name']?.toString().trim().isNotEmpty == true ? data['station_name'].toString().trim() : null) : existing.stationName,
        clearStationName: data.containsKey('station_name') && (data['station_name'] == null || data['station_name'].toString().trim().isEmpty),
        remark: data.containsKey('remark') ? (data['remark']?.toString().trim().isNotEmpty == true ? data['remark'].toString().trim() : null) : existing.remark,
        clearRemark: data.containsKey('remark') && (data['remark'] == null || data['remark'].toString().trim().isEmpty),
        fuelCardId: data.containsKey('fuel_card_id') ? (data['fuel_card_id']?.toString().trim().isNotEmpty == true ? data['fuel_card_id'].toString().trim() : null) : existing.fuelCardId,
        clearFuelCardId: data.containsKey('fuel_card_id') && (data['fuel_card_id'] == null || data['fuel_card_id'].toString().trim().isEmpty),
      );
      list[idx] = updated;
      await CacheService.saveCachedLogs(vehicleId, list);
    }
    return true;
  }

  static Future<bool> bulkInsertFuelLogs(
    String vehicleId,
    List<FuelLog> logs, {
    bool replaceExisting = false,
  }) async {
    if (vehicleId.isEmpty || logs.isEmpty) return false;

    if (isAuthenticated && !vehicleId.startsWith('local_')) {
      try {
        if (replaceExisting) {
          await client.from('fuel_logs').delete().eq('vehicle_id', vehicleId);
        }

        final payload = logs.map((l) {
          final m = l.toJson();
          m.remove('id'); // let Postgres generate UUIDs
          m['vehicle_id'] = vehicleId;
          m['user_id'] = userId;
          return m;
        }).toList();

        // Batch in chunks of 50
        for (int i = 0; i < payload.length; i += 50) {
          final end = (i + 50 < payload.length) ? i + 50 : payload.length;
          final batch = payload.sublist(i, end);
          await client.from('fuel_logs').insert(batch);
        }

        final fresh = await client
            .from('fuel_logs')
            .select()
            .eq('vehicle_id', vehicleId)
            .order('run_id', ascending: true);
        final freshLogs = (fresh as List).map((x) => FuelLog.fromJson(x)).toList();
        await CacheService.saveCachedLogs(vehicleId, freshLogs);
        return true;
      } catch (_) {}
    }

    // Local / Offline fallback
    List<FuelLog> current = replaceExisting ? [] : CacheService.getCachedLogs(vehicleId);
    final mapped = logs.map((l) {
      return l.copyWith(
        id: 'log_${DateTime.now().millisecondsSinceEpoch}_${l.runId}',
        userId: userId,
        vehicleId: vehicleId,
      );
    }).toList();

    current.addAll(mapped);
    await CacheService.saveCachedLogs(vehicleId, current);
    return true;
  }

  static Future<bool> deleteFuelLog(String id, String vehicleId) async {
    if (isAuthenticated && id.isNotEmpty && !id.startsWith('log_')) {
      try {
        await client.from('fuel_logs').delete().eq('id', id);
      } catch (_) {}
    }

    final list = CacheService.getCachedLogs(vehicleId);
    list.removeWhere((x) => x.id == id);
    await CacheService.saveCachedLogs(vehicleId, list);
    await _clearDeletedLogFromCachedTrips(vehicleId, fuelLogId: id);
    return true;
  }

  /// Asynchronously syncs recalculated forward-linking telemetry (to_odometer,
  /// fuel_consumed, distance_traveled, calculated_mileage, cost_per_km) back to Supabase.
  static Future<void> syncRecalculatedTelemetry(
    String vehicleId,
    List<FuelLog> originalLogs,
    List<FuelLog> recalculatedLogs,
  ) async {
    // 1. Update local offline cache with recalculated logs
    await CacheService.saveCachedLogs(vehicleId, recalculatedLogs);

    // 2. If authenticated and not a local-only vehicle, update changed records in Supabase
    if (isAuthenticated && vehicleId.isNotEmpty && !vehicleId.startsWith('local_')) {
      try {
        final origMap = <String, FuelLog>{};
        for (final o in originalLogs) {
          if (o.id.isNotEmpty) origMap[o.id] = o;
        }

        for (final log in recalculatedLogs) {
          if (log.id.isEmpty || log.id.startsWith('log_')) continue;
          final orig = origMap[log.id];

          final bool needsUpdate = orig == null ||
              orig.toOdometer != log.toOdometer ||
              (orig.distanceTraveled - log.distanceTraveled).abs() > 0.01 ||
              (orig.fuelConsumed - log.fuelConsumed).abs() > 0.01 ||
              (orig.calculatedMileage - log.calculatedMileage).abs() > 0.01 ||
              (orig.costPerKm - log.costPerKm).abs() > 0.01 ||
              (orig.costPerLtr - log.costPerLtr).abs() > 0.01;

          if (needsUpdate) {
            await client.from('fuel_logs').update({
              'to_odometer': log.toOdometer,
              'distance_traveled': log.distanceTraveled,
              'fuel_consumed': log.fuelConsumed,
              'calculated_mileage': log.calculatedMileage,
              'cost_per_km': log.costPerKm,
              'cost_per_ltr': log.costPerLtr,
              'fuel_fill_flag': log.fuelFillFlag,
            }).eq('id', log.id);
          }
        }
      } catch (_) {}
    }
  }

  // ── Fuel Types Cloud CRUD ──

  /// Fetches user fuel types and colors from Supabase (`null` when offline or unauthenticated).
  static Future<List<Map<String, String>>?> getCloudFuelTypes() async {
    if (!isAuthenticated || userId.isEmpty) return null;
    try {
      final res = await client
          .from('fuel_types')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: true);

      final List<Map<String, String>> result = [];
      for (final item in res as List) {
        final name = item['name']?.toString().trim() ?? '';
        final color = item['color']?.toString().trim() ?? '#FF5252';
        if (name.isNotEmpty) {
          result.add({'name': name, 'color': color});
        }
      }
      return result;
    } catch (_) {
      return null;
    }
  }

  /// Adds a fuel type for the current user in Supabase cloud database
  static Future<bool> addCloudFuelType(String name, String color) async {
    final clean = name.trim();
    if (clean.isEmpty || !isAuthenticated || userId.isEmpty) return false;
    try {
      final existing = await client
          .from('fuel_types')
          .select('id')
          .eq('user_id', userId)
          .ilike('name', clean);

      if ((existing as List).isNotEmpty) {
        await client
            .from('fuel_types')
            .update({'color': color})
            .eq('user_id', userId)
            .ilike('name', clean);
        return true;
      }

      await client.from('fuel_types').insert({
        'user_id': userId,
        'name': clean,
        'color': color,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Updates the color of a fuel type in Supabase cloud database
  static Future<bool> updateCloudFuelTypeColor(String name, String hexColor) async {
    final clean = name.trim();
    if (clean.isEmpty || !isAuthenticated || userId.isEmpty) return false;
    try {
      final existing = await client
          .from('fuel_types')
          .select('id')
          .eq('user_id', userId)
          .ilike('name', clean);

      if ((existing as List).isNotEmpty) {
        await client
            .from('fuel_types')
            .update({'color': hexColor})
            .eq('user_id', userId)
            .ilike('name', clean);
        return true;
      }
      // Retired grades intentionally stay out of `fuel_types` so Insights
      // recoloring never resurrects deleted grades into active pickers.
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Deletes a fuel type for the current user in Supabase cloud database
  static Future<bool> deleteCloudFuelType(String name) async {
    final clean = name.trim();
    if (clean.isEmpty || !isAuthenticated || userId.isEmpty) return false;
    try {
      await client
          .from('fuel_types')
          .delete()
          .eq('user_id', userId)
          .ilike('name', clean);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Atomically renames [oldName] -> [newName] in `public.fuel_types` and
  /// cascades across all historical `public.fuel_logs` for the signed-in user.
  static Future<bool> renameCloudFuelType(
    String oldName,
    String newName,
  ) async {
    final oldClean = oldName.trim();
    final newClean = newName.trim();
    if (oldClean.isEmpty || newClean.isEmpty) return false;
    if (!isAuthenticated || userId.isEmpty) return true;

    try {
      if (oldClean.toLowerCase() != newClean.toLowerCase()) {
        final conflict = await client
            .from('fuel_types')
            .select('id')
            .eq('user_id', userId)
            .ilike('name', newClean);
        if ((conflict as List).isNotEmpty) {
          return false;
        }
      }

      final existing = await client
          .from('fuel_types')
          .select('id')
          .eq('user_id', userId)
          .ilike('name', oldClean);

      if ((existing as List).isNotEmpty) {
        await client
            .from('fuel_types')
            .update({'name': newClean})
            .eq('user_id', userId)
            .ilike('name', oldClean);
      } else {
        final hasNew = await client
            .from('fuel_types')
            .select('id')
            .eq('user_id', userId)
            .ilike('name', newClean);
        if ((hasNew as List).isEmpty) {
          final colorHex = CacheService.getFuelColorHex(oldClean, userId);
          await client.from('fuel_types').insert({
            'user_id': userId,
            'name': newClean,
            'color': colorHex,
          });
        }
      }

      await client
          .from('fuel_logs')
          .update({'fuel_type': newClean})
          .eq('user_id', userId)
          .ilike('fuel_type', oldClean);

      return true;
    } catch (e) {
      debugPrint('SupabaseService.renameCloudFuelType error: $e');
      return false;
    }
  }

  // ── Service Types Cloud CRUD (P7.4) ──

  /// Fetches user-configured service types from Supabase (returns null when offline/unavailable).
  static Future<List<String>?> getCloudServiceTypes() async {
    if (!isAuthenticated || userId.isEmpty) return null;
    try {
      final res = await client
          .from('service_types')
          .select('name')
          .eq('user_id', userId)
          .order('created_at', ascending: true);

      final List<String> result = [];
      for (final item in res as List) {
        final name = item['name']?.toString().trim() ?? '';
        if (name.isNotEmpty &&
            !result.any((existing) => existing.toLowerCase() == name.toLowerCase())) {
          result.add(name);
        }
      }
      return result;
    } catch (e) {
      debugPrint('SupabaseService.getCloudServiceTypes error: $e');
      return null;
    }
  }

  static Future<bool> addCloudServiceType(String name) async {
    final clean = name.trim();
    if (clean.isEmpty || !isAuthenticated || userId.isEmpty) return false;
    try {
      final existing = await client
          .from('service_types')
          .select('id')
          .eq('user_id', userId)
          .ilike('name', clean);

      if ((existing as List).isNotEmpty) return true;

      await client.from('service_types').insert({
        'user_id': userId,
        'name': clean,
      });
      return true;
    } catch (e) {
      debugPrint('SupabaseService.addCloudServiceType error: $e');
      return false;
    }
  }

  static Future<bool> deleteCloudServiceType(String name) async {
    final clean = name.trim();
    if (clean.isEmpty || !isAuthenticated || userId.isEmpty) return false;
    try {
      await client
          .from('service_types')
          .delete()
          .eq('user_id', userId)
          .ilike('name', clean);
      return true;
    } catch (e) {
      debugPrint('SupabaseService.deleteCloudServiceType error: $e');
      return false;
    }
  }

  // ── Service Logs Cloud CRUD (F5) ──

  static Future<List<ServiceLog>> getServiceLogs(String vehicleId) async {
    final localCached = CacheService.getCachedServiceLogs(vehicleId);
    if (!isAuthenticated ||
        userId.isEmpty ||
        vehicleId.isEmpty ||
        vehicleId.startsWith('local_')) {
      return localCached;
    }

    try {
      final res = await client
          .from('service_logs')
          .select()
          .eq('vehicle_id', vehicleId)
          .order('service_date', ascending: false);

      final cloud = (res as List)
          .map((e) => ServiceLog.fromJson(e as Map<String, dynamic>))
          .toList();
      await CacheService.saveCachedServiceLogs(vehicleId, cloud);
      return cloud;
    } catch (_) {
      return localCached;
    }
  }

  static Future<ServiceLog?> addServiceLog(ServiceLog log) async {
    if (!isAuthenticated ||
        userId.isEmpty ||
        log.vehicleId.isEmpty ||
        log.vehicleId.startsWith('local_')) {
      final local = log.copyWith(
        id: 'svc_${DateTime.now().millisecondsSinceEpoch}',
        userId: userId,
      );
      final cached = CacheService.getCachedServiceLogs(log.vehicleId);
      cached.insert(0, local);
      await CacheService.saveCachedServiceLogs(log.vehicleId, cached);
      return local;
    }

    try {
      final payload = log.toInsertJson();
      payload['user_id'] = userId;
      final res = await client
          .from('service_logs')
          .insert(payload)
          .select()
          .single();
      final created = ServiceLog.fromJson(res);
      final cached = CacheService.getCachedServiceLogs(log.vehicleId);
      cached.insert(0, created);
      await CacheService.saveCachedServiceLogs(log.vehicleId, cached);
      return created;
    } catch (e) {
      debugPrint('SupabaseService.addServiceLog error: $e');
      return null;
    }
  }

  static Future<bool> updateServiceLog(
      String id, String vehicleId, Map<String, dynamic> data) async {
    final cached = CacheService.getCachedServiceLogs(vehicleId);
    final idx = cached.indexWhere((s) => s.id == id);

    if (!isAuthenticated ||
        vehicleId.startsWith('local_') ||
        id.startsWith('svc_')) {
      if (idx != -1) {
        final merged = cached[idx].toJson()..addAll(data);
        cached[idx] = ServiceLog.fromJson(merged);
        await CacheService.saveCachedServiceLogs(vehicleId, cached);
      }
      return true;
    }

    try {
      await client
          .from('service_logs')
          .update(data)
          .eq('id', id)
          .eq('user_id', userId);
      if (idx != -1) {
        final merged = cached[idx].toJson()..addAll(data);
        cached[idx] = ServiceLog.fromJson(merged);
        await CacheService.saveCachedServiceLogs(vehicleId, cached);
      }
      return true;
    } catch (e) {
      debugPrint('SupabaseService.updateServiceLog error: $e');
      return false;
    }
  }

  static Future<bool> deleteServiceLog(String id, String vehicleId) async {
    final cached = CacheService.getCachedServiceLogs(vehicleId)
      ..removeWhere((s) => s.id == id);

    if (!isAuthenticated ||
        vehicleId.startsWith('local_') ||
        id.startsWith('svc_')) {
      await CacheService.saveCachedServiceLogs(vehicleId, cached);
      await _clearDeletedLogFromCachedTrips(vehicleId, serviceLogId: id);
      return true;
    }

    try {
      await client
          .from('service_logs')
          .delete()
          .eq('id', id)
          .eq('user_id', userId);
      await CacheService.saveCachedServiceLogs(vehicleId, cached);
      await _clearDeletedLogFromCachedTrips(vehicleId, serviceLogId: id);
      return true;
    } catch (e) {
      debugPrint('SupabaseService.deleteServiceLog error: $e');
      return false;
    }
  }

  // ── Fuel Cards CRUD (F9) ──

  static Future<List<FuelCard>> getFuelCards() async {
    final localCached = CacheService.getCachedFuelCards();
    if (!isAuthenticated || userId.isEmpty) {
      return localCached;
    }

    try {
      final res = await client
          .from('fuel_cards')
          .select()
          .eq('user_id', userId)
          .order('is_primary', ascending: false)
          .order('created_at', ascending: true);

      final cloud = (res as List)
          .map((e) => FuelCard.fromJson(e as Map<String, dynamic>))
          .toList();
      await CacheService.saveCachedFuelCards(cloud);
      return cloud;
    } catch (e) {
      debugPrint('SupabaseService.getFuelCards error: $e');
      return localCached;
    }
  }

  static Future<FuelCard?> addFuelCard(FuelCard card) async {
    if (!isAuthenticated || userId.isEmpty) {
      final localId = 'card_${DateTime.now().millisecondsSinceEpoch}';
      final cached = CacheService.getCachedFuelCards();
      final updated = card.isPrimary
          ? cached.map((c) => c.copyWith(isPrimary: false)).toList()
          : List<FuelCard>.from(cached);
      final localCard = card.copyWith(
        id: localId,
        userId: userId,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      updated.add(localCard);
      await CacheService.saveCachedFuelCards(updated);
      return localCard;
    }

    try {
      final payload = card.toInsertJson();
      payload['user_id'] = userId;
      // Insert with is_primary = false first to avoid partial unique index race,
      // then atomically set primary via RPC if requested.
      final wantsPrimary = card.isPrimary;
      payload['is_primary'] = false;

      final res = await client
          .from('fuel_cards')
          .insert(payload)
          .select()
          .single();

      var created = FuelCard.fromJson(res);
      if (wantsPrimary && created.id.isNotEmpty) {
        final ok = await setPrimaryFuelCard(created.id);
        if (ok) {
          created = created.copyWith(isPrimary: true);
        }
      }

      final fresh = await getFuelCards();
      if (fresh.isNotEmpty) {
        return fresh.firstWhere((c) => c.id == created.id, orElse: () => created);
      }
      return created;
    } catch (e) {
      debugPrint('SupabaseService.addFuelCard error: $e');
      return null;
    }
  }

  static Future<bool> updateFuelCard(String id, Map<String, dynamic> data) async {
    final cached = CacheService.getCachedFuelCards();
    final idx = cached.indexWhere((c) => c.id == id);

    void applyCacheUpdate() {
      if (idx == -1) return;
      final existing = cached[idx];
      cached[idx] = existing.copyWith(
        cardName: data['card_name']?.toString() ?? existing.cardName,
        cardLimit: data['card_limit'] != null
            ? (data['card_limit'] as num).toDouble()
            : existing.cardLimit,
        limitUsed: data['limit_used'] != null
            ? (data['limit_used'] as num).toDouble()
            : existing.limitUsed,
        isPrimary: data['is_primary'] != null
            ? (data['is_primary'] == true ||
                data['is_primary']?.toString().toLowerCase() == 'true')
            : existing.isPrimary,
        resetDayOfMonth: data['reset_day_of_month'] != null
            ? (data['reset_day_of_month'] as num).toInt().clamp(1, 31)
            : existing.resetDayOfMonth,
        lastResetAt: data['last_reset_at'] != null
            ? (DateTime.tryParse(data['last_reset_at'].toString()) ?? existing.lastResetAt)
            : existing.lastResetAt,
        allowOverlimit: data['allow_overlimit'] != null
            ? (data['allow_overlimit'] == true ||
                data['allow_overlimit']?.toString().toLowerCase() == 'true')
            : existing.allowOverlimit,
        updatedAt: DateTime.now(),
      );
    }

    if (!isAuthenticated || userId.isEmpty || id.startsWith('card_')) {
      applyCacheUpdate();
      await CacheService.saveCachedFuelCards(cached);
      return true;
    }

    try {
      final payload = Map<String, dynamic>.from(data);
      payload['updated_at'] = DateTime.now().toUtc().toIso8601String();
      await client
          .from('fuel_cards')
          .update(payload)
          .eq('id', id)
          .eq('user_id', userId);
      applyCacheUpdate();
      await CacheService.saveCachedFuelCards(cached);
      return true;
    } catch (e) {
      debugPrint('SupabaseService.updateFuelCard error: $e');
      return false;
    }
  }

  static Future<bool> setPrimaryFuelCard(String cardId) async {
    if (cardId.isEmpty) return false;

    final cached = CacheService.getCachedFuelCards();
    if (cached.isNotEmpty) {
      final updated =
          cached.map((c) => c.copyWith(isPrimary: c.id == cardId)).toList();
      await CacheService.saveCachedFuelCards(updated);
    }

    if (isAuthenticated && userId.isNotEmpty && !cardId.startsWith('card_')) {
      try {
        await client.rpc('set_primary_fuel_card', params: {'p_card_id': cardId});
        return true;
      } catch (e) {
        debugPrint('SupabaseService.setPrimaryFuelCard RPC error: $e');
        return false;
      }
    }
    return true;
  }

  static Future<bool> deleteFuelCard(String id) async {
    final cached = CacheService.getCachedFuelCards()
      ..removeWhere((c) => c.id == id);

    if (!isAuthenticated || userId.isEmpty || id.startsWith('card_')) {
      await CacheService.saveCachedFuelCards(cached);
      return true;
    }

    try {
      await client
          .from('fuel_cards')
          .delete()
          .eq('id', id)
          .eq('user_id', userId);
      await CacheService.saveCachedFuelCards(cached);
      return true;
    } catch (e) {
      debugPrint('SupabaseService.deleteFuelCard error: $e');
      return false;
    }
  }

  // ── App Announcements / Remote Wishes (F6) ──

  static Future<List<AppAnnouncement>> getActiveAnnouncements() async {
    try {
      final res = await client
          .from('app_announcements')
          .select()
          .eq('is_active', true)
          .order('created_at', ascending: false)
          .limit(20);
      return (res as List)
          .map((e) => AppAnnouncement.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  // ── Vehicle Insurance Policies CRUD (F11) ──

  static Future<List<VehicleInsurance>> getVehicleInsurances(
      String vehicleId) async {
    if (vehicleId.isEmpty) return [];
    final localCached = CacheService.getCachedInsurances(vehicleId);

    if (!isAuthenticated || vehicleId.startsWith('local_')) {
      return localCached;
    }

    try {
      final res = await client
          .from('vehicle_insurances')
          .select()
          .eq('vehicle_id', vehicleId)
          .order('valid_to', ascending: false);

      final cloud = (res as List)
          .map((e) => VehicleInsurance.fromJson(e as Map<String, dynamic>))
          .toList();
      await CacheService.saveCachedInsurances(vehicleId, cloud);
      return cloud;
    } catch (e) {
      debugPrint('SupabaseService.getVehicleInsurances error: $e');
      return localCached;
    }
  }

  static Future<VehicleInsurance?> addVehicleInsurance(
      VehicleInsurance policy) async {
    if (!isAuthenticated ||
        userId.isEmpty ||
        policy.vehicleId.isEmpty ||
        policy.vehicleId.startsWith('local_')) {
      final local = policy.copyWith(
        id: 'ins_${DateTime.now().millisecondsSinceEpoch}',
        userId: userId,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      final cached = CacheService.getCachedInsurances(policy.vehicleId);
      cached.insert(0, local);
      await CacheService.saveCachedInsurances(policy.vehicleId, cached);
      return local;
    }

    try {
      final payload = policy.toInsertJson();
      payload['user_id'] = userId;
      final res = await client
          .from('vehicle_insurances')
          .insert(payload)
          .select()
          .single();
      final created = VehicleInsurance.fromJson(res);
      final cached = CacheService.getCachedInsurances(policy.vehicleId);
      cached.insert(0, created);
      await CacheService.saveCachedInsurances(policy.vehicleId, cached);
      return created;
    } catch (e) {
      debugPrint('SupabaseService.addVehicleInsurance error: $e');
      return null;
    }
  }

  static Future<bool> updateVehicleInsurance(
    String id,
    String vehicleId,
    Map<String, dynamic> data,
  ) async {
    final cached = CacheService.getCachedInsurances(vehicleId);
    final idx = cached.indexWhere((p) => p.id == id);

    if (!isAuthenticated ||
        vehicleId.startsWith('local_') ||
        id.startsWith('ins_')) {
      if (idx != -1) {
        final merged = cached[idx].toJson()..addAll(data);
        cached[idx] = VehicleInsurance.fromJson(merged);
        await CacheService.saveCachedInsurances(vehicleId, cached);
      }
      return true;
    }

    try {
      final payload = Map<String, dynamic>.from(data);
      payload['updated_at'] = DateTime.now().toUtc().toIso8601String();
      await client
          .from('vehicle_insurances')
          .update(payload)
          .eq('id', id)
          .eq('user_id', userId);
      if (idx != -1) {
        final merged = cached[idx].toJson()..addAll(data);
        cached[idx] = VehicleInsurance.fromJson(merged);
        await CacheService.saveCachedInsurances(vehicleId, cached);
      }
      return true;
    } catch (e) {
      debugPrint('SupabaseService.updateVehicleInsurance error: $e');
      return false;
    }
  }

  static Future<bool> deleteVehicleInsurance(
      String id, String vehicleId) async {
    final cached = CacheService.getCachedInsurances(vehicleId)
      ..removeWhere((p) => p.id == id);

    if (!isAuthenticated ||
        vehicleId.startsWith('local_') ||
        id.startsWith('ins_')) {
      await CacheService.saveCachedInsurances(vehicleId, cached);
      return true;
    }

    try {
      await client
          .from('vehicle_insurances')
          .delete()
          .eq('id', id)
          .eq('user_id', userId);
      await CacheService.saveCachedInsurances(vehicleId, cached);
      return true;
    } catch (e) {
      debugPrint('SupabaseService.deleteVehicleInsurance error: $e');
      return false;
    }
  }

  // ── Commercial Vehicle Permits CRUD (M11 FEAT-02) ──

  static Future<List<VehiclePermit>> getVehiclePermits(String vehicleId) async {
    if (vehicleId.isEmpty) return [];
    final localCached = CacheService.getCachedPermits(vehicleId);

    if (!isAuthenticated ||
        userId.isEmpty ||
        vehicleId.startsWith('local_')) {
      return localCached;
    }

    try {
      final res = await client
          .from('vehicle_permits')
          .select()
          .eq('vehicle_id', vehicleId)
          .order('valid_to', ascending: false);

      final cloud = (res as List)
          .map((e) => VehiclePermit.fromJson(e as Map<String, dynamic>))
          .toList();
      await CacheService.saveCachedPermits(vehicleId, cloud);
      return cloud;
    } catch (e) {
      debugPrint('SupabaseService.getVehiclePermits error: $e');
      return localCached;
    }
  }

  static Future<VehiclePermit?> addVehiclePermit(VehiclePermit permit) async {
    final cleanFor = permit.permitFor.trim();
    final cleanFrom = permit.validFrom.trim().split('T').first;
    final cleanTo = permit.validTo.trim().split('T').first;
    if (permit.vehicleId.isEmpty ||
        cleanFor.isEmpty ||
        cleanFrom.isEmpty ||
        cleanTo.isEmpty) {
      return null;
    }
    final startDt = DateTime.tryParse(cleanFrom);
    final endDt = DateTime.tryParse(cleanTo);
    if (startDt != null && endDt != null && endDt.isBefore(startDt)) {
      return null;
    }

    final normalized = permit.copyWith(
      permitFor: cleanFor,
      validFrom: cleanFrom,
      validTo: cleanTo,
    );

    if (!isAuthenticated ||
        userId.isEmpty ||
        normalized.vehicleId.startsWith('local_')) {
      final now = DateTime.now();
      final local = normalized.copyWith(
        id: 'perm_${now.microsecondsSinceEpoch}',
        userId: userId,
        createdAt: now,
        updatedAt: now,
      );
      final cached = CacheService.getCachedPermits(normalized.vehicleId);
      cached.insert(0, local);
      await CacheService.saveCachedPermits(normalized.vehicleId, cached);
      return local;
    }

    try {
      final payload = normalized.toInsertJson();
      payload['user_id'] = userId;
      final res = await client
          .from('vehicle_permits')
          .insert(payload)
          .select()
          .single();
      final created = VehiclePermit.fromJson(res);
      final cached = CacheService.getCachedPermits(normalized.vehicleId);
      cached.insert(0, created);
      await CacheService.saveCachedPermits(normalized.vehicleId, cached);
      return created;
    } catch (e) {
      debugPrint('SupabaseService.addVehiclePermit error: $e');
      return null;
    }
  }

  static Future<bool> updateVehiclePermit(
    String id,
    String vehicleId,
    Map<String, dynamic> data,
  ) async {
    if (id.isEmpty || vehicleId.isEmpty) return false;
    final cached = CacheService.getCachedPermits(vehicleId);
    final idx = cached.indexWhere((p) => p.id == id);

    final payload = Map<String, dynamic>.from(data);
    if (payload.containsKey('permit_for')) {
      final cleanFor = payload['permit_for']?.toString().trim() ?? '';
      if (cleanFor.isEmpty) return false;
      payload['permit_for'] = cleanFor;
    }
    if (payload.containsKey('valid_from') && payload['valid_from'] != null) {
      payload['valid_from'] =
          payload['valid_from'].toString().trim().split('T').first;
    }
    if (payload.containsKey('valid_to') && payload['valid_to'] != null) {
      payload['valid_to'] =
          payload['valid_to'].toString().trim().split('T').first;
    }
    if (idx != -1) {
      final merged = cached[idx].toJson()..addAll(payload);
      final candidate = VehiclePermit.fromJson(merged);
      final startDt = candidate.validFromDateTime;
      final endDt = candidate.validToDateTime;
      if (candidate.permitFor.trim().isEmpty ||
          (startDt != null && endDt != null && endDt.isBefore(startDt))) {
        return false;
      }
    }

    if (!isAuthenticated ||
        userId.isEmpty ||
        vehicleId.startsWith('local_') ||
        id.startsWith('perm_')) {
      if (idx != -1) {
        final merged = cached[idx].toJson()..addAll(payload);
        cached[idx] = VehiclePermit.fromJson(merged);
        await CacheService.saveCachedPermits(vehicleId, cached);
      }
      return true;
    }

    try {
      payload['updated_at'] = DateTime.now().toUtc().toIso8601String();
      await client
          .from('vehicle_permits')
          .update(payload)
          .eq('id', id)
          .eq('user_id', userId);
      if (idx != -1) {
        final merged = cached[idx].toJson()..addAll(payload);
        cached[idx] = VehiclePermit.fromJson(merged);
        await CacheService.saveCachedPermits(vehicleId, cached);
      }
      return true;
    } catch (e) {
      debugPrint('SupabaseService.updateVehiclePermit error: $e');
      return false;
    }
  }

  static Future<bool> deleteVehiclePermit(String id, String vehicleId) async {
    if (id.isEmpty || vehicleId.isEmpty) return false;
    final cached = CacheService.getCachedPermits(vehicleId)
      ..removeWhere((p) => p.id == id);

    if (!isAuthenticated ||
        userId.isEmpty ||
        vehicleId.startsWith('local_') ||
        id.startsWith('perm_')) {
      await CacheService.saveCachedPermits(vehicleId, cached);
      return true;
    }

    try {
      await client
          .from('vehicle_permits')
          .delete()
          .eq('id', id)
          .eq('user_id', userId);
      await CacheService.saveCachedPermits(vehicleId, cached);
      return true;
    } catch (e) {
      debugPrint('SupabaseService.deleteVehiclePermit error: $e');
      return false;
    }
  }

  // ── Trips & Trip Items Cloud CRUD (M11 FEAT-03) ──

  static String? lastTripError;

  static bool _isUniqueViolation(Object e) {
    if (e is PostgrestException) {
      if (e.code == '23505') return true;
      final msg = '${e.message} ${e.details ?? ''}'.toLowerCase();
      return msg.contains('duplicate key') ||
          msg.contains('unique') ||
          msg.contains('idx_trip_items_unique_');
    }
    return false;
  }

  static String _uniqueConflictMessage(Object e) {
    final raw = e is PostgrestException
        ? '${e.message} ${e.details ?? ''}'.toLowerCase()
        : e.toString().toLowerCase();
    if (raw.contains('service_log')) {
      return 'This service log is already linked to another trip.';
    }
    if (raw.contains('fuel_log')) {
      return 'This fuel log is already linked to another trip.';
    }
    return 'This log is already linked to another trip.';
  }

  static List<Trip> _allCachedTripsForConflictCheck([String? extraVehicleId]) {
    final seenVehicleIds = <String>{};
    final allTrips = <Trip>[];
    for (final v in CacheService.getCachedVehicles()) {
      if (v.id.isNotEmpty && seenVehicleIds.add(v.id)) {
        allTrips.addAll(CacheService.getCachedTrips(v.id));
      }
    }
    if (extraVehicleId != null &&
        extraVehicleId.isNotEmpty &&
        seenVehicleIds.add(extraVehicleId)) {
      allTrips.addAll(CacheService.getCachedTrips(extraVehicleId));
    }
    if (seenVehicleIds.add('local_primary')) {
      allTrips.addAll(CacheService.getCachedTrips('local_primary'));
    }
    return allTrips;
  }

  static Trip? _findTripConflictForFuelLog(
    String fuelLogId, {
    String? extraVehicleId,
  }) {
    if (fuelLogId.isEmpty) return null;
    for (final trip in _allCachedTripsForConflictCheck(extraVehicleId)) {
      if (trip.linkedFuelLogIds.contains(fuelLogId)) {
        return trip;
      }
    }
    return null;
  }

  static Trip? _findTripConflictForServiceLog(
    String serviceLogId, {
    String? extraVehicleId,
  }) {
    if (serviceLogId.isEmpty) return null;
    for (final trip in _allCachedTripsForConflictCheck(extraVehicleId)) {
      if (trip.linkedServiceLogIds.contains(serviceLogId)) {
        return trip;
      }
    }
    return null;
  }

  static String? _resolveVehicleIdForTrip(String tripId) {
    for (final v in CacheService.getCachedVehicles()) {
      if (CacheService.getCachedTrips(v.id).any((t) => t.id == tripId)) {
        return v.id;
      }
    }
    if (CacheService.getCachedTrips('local_primary')
        .any((t) => t.id == tripId)) {
      return 'local_primary';
    }
    return null;
  }

  static Future<void> _clearDeletedLogFromCachedTrips(
    String vehicleId, {
    String? fuelLogId,
    String? serviceLogId,
  }) async {
    if (vehicleId.isEmpty) return;
    final cached = CacheService.getCachedTrips(vehicleId);
    if (cached.isEmpty) return;
    bool changed = false;
    final updated = cached.map((trip) {
      bool tripChanged = false;
      final newItems = trip.items.map((item) {
        if (fuelLogId != null &&
            fuelLogId.isNotEmpty &&
            item.fuelLogId == fuelLogId) {
          tripChanged = true;
          return item.copyWith(clearFuelLogId: true);
        }
        if (serviceLogId != null &&
            serviceLogId.isNotEmpty &&
            item.serviceLogId == serviceLogId) {
          tripChanged = true;
          return item.copyWith(clearServiceLogId: true);
        }
        return item;
      }).toList();
      if (tripChanged) {
        changed = true;
        return trip.copyWith(items: newItems);
      }
      return trip;
    }).toList();
    if (changed) {
      await CacheService.saveCachedTrips(vehicleId, updated);
    }
  }

  static Future<List<Trip>> getTrips(String vehicleId) async {
    if (vehicleId.isEmpty) return [];
    final localCached = CacheService.getCachedTrips(vehicleId);

    if (!isAuthenticated ||
        userId.isEmpty ||
        vehicleId.startsWith('local_')) {
      return localCached;
    }

    try {
      final res = await client
          .from('trips')
          .select('*, trip_items(*)')
          .eq('vehicle_id', vehicleId)
          .order('started_at', ascending: false);

      final cloud = (res as List)
          .map((e) => Trip.fromJson(e as Map<String, dynamic>))
          .toList();
      await CacheService.saveCachedTrips(vehicleId, cloud);
      return cloud;
    } catch (e) {
      debugPrint('SupabaseService.getTrips error: $e');
      return localCached;
    }
  }

  static Future<Trip?> createTripWithItems(
    Trip trip, {
    List<TripItem> items = const [],
  }) async {
    lastTripError = null;
    final cleanName = trip.tripName.trim();
    final cleanStart = trip.startLocation.trim();
    if (trip.vehicleId.isEmpty ||
        cleanName.isEmpty ||
        cleanStart.isEmpty ||
        trip.startOdometer < 0) {
      lastTripError = 'Trip name, start location, and valid odometer are required.';
      return null;
    }
    if (trip.endOdometer != null && trip.endOdometer! < trip.startOdometer) {
      lastTripError = 'End odometer cannot be less than start odometer.';
      return null;
    }

    final seedItems = items.isNotEmpty ? items : trip.sortedItems;
    final seenFuel = <String>{};
    final seenService = <String>{};
    for (final item in seedItems) {
      if (item.isFuel &&
          item.fuelLogId != null &&
          item.fuelLogId!.trim().isNotEmpty) {
        final fid = item.fuelLogId!.trim();
        if (!seenFuel.add(fid)) {
          lastTripError = 'A fuel log cannot be linked twice in the same trip.';
          return null;
        }
        final conflict = _findTripConflictForFuelLog(
          fid,
          extraVehicleId: trip.vehicleId,
        );
        if (conflict != null) {
          lastTripError =
              'This fuel log is already linked to "${conflict.tripName}".';
          return null;
        }
      }
      if (item.isService &&
          item.serviceLogId != null &&
          item.serviceLogId!.trim().isNotEmpty) {
        final sid = item.serviceLogId!.trim();
        if (!seenService.add(sid)) {
          lastTripError =
              'A service log cannot be linked twice in the same trip.';
          return null;
        }
        final conflict = _findTripConflictForServiceLog(
          sid,
          extraVehicleId: trip.vehicleId,
        );
        if (conflict != null) {
          lastTripError =
              'This service log is already linked to "${conflict.tripName}".';
          return null;
        }
      }
    }

    if (!isAuthenticated ||
        userId.isEmpty ||
        trip.vehicleId.startsWith('local_')) {
      final now = DateTime.now();
      final baseMicros = now.microsecondsSinceEpoch;
      final localTripId =
          (trip.id.isNotEmpty && trip.id.startsWith('trip_'))
              ? trip.id
              : 'trip_$baseMicros';
      final localItems = <TripItem>[];
      for (var i = 0; i < seedItems.length; i++) {
        final raw = seedItems[i];
        localItems.add(
          raw.copyWith(
            id: raw.id.isNotEmpty ? raw.id : 'ti_${baseMicros}_$i',
            tripId: localTripId,
            userId: userId,
            itemOrder: raw.itemOrder >= 0 ? raw.itemOrder : i,
            createdAt: raw.createdAt ?? now,
            updatedAt: now,
          ),
        );
      }
      final localTrip = trip.copyWith(
        id: localTripId,
        userId: userId,
        tripName: cleanName,
        startLocation: cleanStart,
        createdAt: trip.createdAt ?? now,
        updatedAt: now,
        items: localItems,
      );
      final cached = CacheService.getCachedTrips(trip.vehicleId);
      cached.insert(0, localTrip);
      await CacheService.saveCachedTrips(trip.vehicleId, cached);
      return localTrip;
    }

    String? createdTripId;
    try {
      final tripPayload = trip
          .copyWith(tripName: cleanName, startLocation: cleanStart)
          .toInsertJson();
      tripPayload['user_id'] = userId;
      final tripRow = await client
          .from('trips')
          .insert(tripPayload)
          .select()
          .single();
      final createdHeader = Trip.fromJson(tripRow);
      createdTripId = createdHeader.id;

      final createdItems = <TripItem>[];
      if (seedItems.isNotEmpty) {
        final itemPayloads = <Map<String, dynamic>>[];
        for (var i = 0; i < seedItems.length; i++) {
          final normalized = seedItems[i].copyWith(
            tripId: createdHeader.id,
            userId: userId,
            itemOrder:
                seedItems[i].itemOrder >= 0 ? seedItems[i].itemOrder : i,
          );
          final m = normalized.toInsertJson();
          m['user_id'] = userId;
          m['trip_id'] = createdHeader.id;
          itemPayloads.add(m);
        }
        final insertedRows =
            await client.from('trip_items').insert(itemPayloads).select();
        for (final row in insertedRows as List) {
          createdItems.add(TripItem.fromJson(row as Map<String, dynamic>));
        }
        createdItems.sort((a, b) => a.itemOrder.compareTo(b.itemOrder));
      }

      final fullTrip = createdHeader.copyWith(items: createdItems);
      final cached = CacheService.getCachedTrips(trip.vehicleId);
      cached.insert(0, fullTrip);
      await CacheService.saveCachedTrips(trip.vehicleId, cached);
      return fullTrip;
    } catch (e) {
      if (createdTripId != null && createdTripId.isNotEmpty) {
        try {
          await client
              .from('trips')
              .delete()
              .eq('id', createdTripId)
              .eq('user_id', userId);
        } catch (_) {}
      }
      lastTripError = _isUniqueViolation(e)
          ? _uniqueConflictMessage(e)
          : 'Could not create trip.';
      debugPrint('SupabaseService.createTripWithItems error: $e');
      return null;
    }
  }

  static Future<TripItem?> addTripItem(
    TripItem item, {
    String? vehicleId,
  }) async {
    lastTripError = null;
    final cleanTitle = item.title.trim();
    if (item.tripId.isEmpty || cleanTitle.isEmpty || item.amount < 0) {
      lastTripError = 'Valid trip item title and amount are required.';
      return null;
    }

    final resolvedVehicleId =
        (vehicleId != null && vehicleId.isNotEmpty)
            ? vehicleId
            : _resolveVehicleIdForTrip(item.tripId);

    if (item.isFuel) {
      final fid = item.fuelLogId?.trim() ?? '';
      if (fid.isEmpty) {
        lastTripError = 'Fuel log ID is required.';
        return null;
      }
      final conflict = _findTripConflictForFuelLog(
        fid,
        extraVehicleId: resolvedVehicleId,
      );
      if (conflict != null) {
        lastTripError =
            'This fuel log is already linked to "${conflict.tripName}".';
        return null;
      }
    }
    if (item.isService) {
      final sid = item.serviceLogId?.trim() ?? '';
      if (sid.isEmpty) {
        lastTripError = 'Service log ID is required.';
        return null;
      }
      final conflict = _findTripConflictForServiceLog(
        sid,
        extraVehicleId: resolvedVehicleId,
      );
      if (conflict != null) {
        lastTripError =
            'This service log is already linked to "${conflict.tripName}".';
        return null;
      }
    }

    final normalizedCategory = item.isExpense
        ? (TripItem.normalizeExpenseCategory(item.expenseCategory) ?? 'Other')
        : null;

    if (!isAuthenticated ||
        userId.isEmpty ||
        (resolvedVehicleId != null &&
            resolvedVehicleId.startsWith('local_')) ||
        item.tripId.startsWith('trip_')) {
      final now = DateTime.now();
      int resolvedOrder = item.itemOrder;
      if (resolvedVehicleId != null) {
        final cached = CacheService.getCachedTrips(resolvedVehicleId);
        final idx = cached.indexWhere((t) => t.id == item.tripId);
        if (idx != -1 && resolvedOrder < 0) {
          resolvedOrder = cached[idx].nextItemOrder;
        }
      }
      if (resolvedOrder < 0) resolvedOrder = 0;

      final localItem = item.copyWith(
        id: 'ti_${now.microsecondsSinceEpoch}',
        userId: userId,
        itemOrder: resolvedOrder,
        title: cleanTitle,
        expenseCategory: normalizedCategory,
        clearExpenseCategory: !item.isExpense,
        createdAt: now,
        updatedAt: now,
      );

      if (resolvedVehicleId != null) {
        final cached = CacheService.getCachedTrips(resolvedVehicleId);
        final idx = cached.indexWhere((t) => t.id == item.tripId);
        if (idx != -1) {
          final updatedItems = [...cached[idx].sortedItems, localItem]
            ..sort((a, b) => a.itemOrder.compareTo(b.itemOrder));
          cached[idx] = cached[idx].copyWith(items: updatedItems);
          await CacheService.saveCachedTrips(resolvedVehicleId, cached);
        }
      }
      return localItem;
    }

    try {
      final prepared = item.copyWith(
        userId: userId,
        itemOrder: item.itemOrder < 0 ? 0 : item.itemOrder,
        title: cleanTitle,
        expenseCategory: normalizedCategory,
        clearExpenseCategory: !item.isExpense,
      );
      final payload = prepared.toInsertJson();
      payload['user_id'] = userId;
      final res = await client
          .from('trip_items')
          .insert(payload)
          .select()
          .single();
      final created = TripItem.fromJson(res);

      if (resolvedVehicleId != null) {
        final cached = CacheService.getCachedTrips(resolvedVehicleId);
        final idx = cached.indexWhere((t) => t.id == item.tripId);
        if (idx != -1) {
          final updatedItems = [...cached[idx].sortedItems, created]
            ..sort((a, b) => a.itemOrder.compareTo(b.itemOrder));
          cached[idx] = cached[idx].copyWith(items: updatedItems);
          await CacheService.saveCachedTrips(resolvedVehicleId, cached);
        }
      }
      return created;
    } catch (e) {
      lastTripError = _isUniqueViolation(e)
          ? _uniqueConflictMessage(e)
          : 'Could not add item to trip.';
      debugPrint('SupabaseService.addTripItem error: $e');
      return null;
    }
  }

  static Future<bool> updateTripItem(
    String itemId,
    String tripId,
    String vehicleId,
    Map<String, dynamic> data,
  ) async {
    if (itemId.isEmpty || tripId.isEmpty || vehicleId.isEmpty) return false;
    final payload = Map<String, dynamic>.from(data);
    if (payload.containsKey('title')) {
      final cleanTitle = payload['title']?.toString().trim() ?? '';
      if (cleanTitle.isEmpty) return false;
      payload['title'] = cleanTitle;
    }
    if (payload.containsKey('amount') && payload['amount'] is num) {
      final amt = (payload['amount'] as num).toDouble();
      if (amt < 0) return false;
      payload['amount'] = double.parse(amt.toStringAsFixed(2));
    }
    if (payload.containsKey('expense_category') &&
        payload['expense_category'] != null) {
      payload['expense_category'] =
          TripItem.normalizeExpenseCategory(payload['expense_category']);
    }

    final cached = CacheService.getCachedTrips(vehicleId);
    final tripIdx = cached.indexWhere((t) => t.id == tripId);

    void applyCache() {
      if (tripIdx == -1) return;
      final items = List<TripItem>.from(cached[tripIdx].items);
      final itemIdx = items.indexWhere((i) => i.id == itemId);
      if (itemIdx != -1) {
        final merged = items[itemIdx].toJson()..addAll(payload);
        items[itemIdx] = TripItem.fromJson(merged);
        items.sort((a, b) => a.itemOrder.compareTo(b.itemOrder));
        cached[tripIdx] = cached[tripIdx].copyWith(items: items);
      }
    }

    if (!isAuthenticated ||
        userId.isEmpty ||
        vehicleId.startsWith('local_') ||
        tripId.startsWith('trip_') ||
        itemId.startsWith('ti_')) {
      applyCache();
      await CacheService.saveCachedTrips(vehicleId, cached);
      return true;
    }

    try {
      payload['updated_at'] = DateTime.now().toUtc().toIso8601String();
      await client
          .from('trip_items')
          .update(payload)
          .eq('id', itemId)
          .eq('user_id', userId);
      applyCache();
      await CacheService.saveCachedTrips(vehicleId, cached);
      return true;
    } catch (e) {
      lastTripError = _isUniqueViolation(e)
          ? _uniqueConflictMessage(e)
          : 'Could not update trip item.';
      debugPrint('SupabaseService.updateTripItem error: $e');
      return false;
    }
  }

  static Future<bool> deleteTripItem(
    String itemId,
    String tripId,
    String vehicleId,
  ) async {
    if (itemId.isEmpty || tripId.isEmpty || vehicleId.isEmpty) return false;
    final cached = CacheService.getCachedTrips(vehicleId);
    final tripIdx = cached.indexWhere((t) => t.id == tripId);

    void removeFromCache() {
      if (tripIdx == -1) return;
      final remaining = cached[tripIdx]
          .items
          .where((i) => i.id != itemId)
          .toList();
      cached[tripIdx] = cached[tripIdx].copyWith(items: remaining);
    }

    if (!isAuthenticated ||
        userId.isEmpty ||
        vehicleId.startsWith('local_') ||
        tripId.startsWith('trip_') ||
        itemId.startsWith('ti_')) {
      removeFromCache();
      await CacheService.saveCachedTrips(vehicleId, cached);
      return true;
    }

    try {
      await client
          .from('trip_items')
          .delete()
          .eq('id', itemId)
          .eq('user_id', userId);
      removeFromCache();
      await CacheService.saveCachedTrips(vehicleId, cached);
      return true;
    } catch (e) {
      debugPrint('SupabaseService.deleteTripItem error: $e');
      return false;
    }
  }

  static Future<Trip?> closeTrip(
    String tripId,
    String vehicleId, {
    required double endOdometer,
    required double computedUsedFuelCost,
    required bool usedFuelIsEstimated,
    double? usedFuelCostOverride,
    bool clearUsedFuelCostOverride = false,
    DateTime? endedAt,
  }) async {
    lastTripError = null;
    if (tripId.isEmpty || vehicleId.isEmpty) return null;

    final cached = CacheService.getCachedTrips(vehicleId);
    final idx = cached.indexWhere((t) => t.id == tripId);
    if (idx != -1 && endOdometer < cached[idx].startOdometer) {
      lastTripError = 'End odometer cannot be less than start odometer.';
      return null;
    }
    if (usedFuelCostOverride != null && usedFuelCostOverride < 0) {
      lastTripError = 'Used fuel cost override cannot be negative.';
      return null;
    }

    final closeTime = (endedAt ?? DateTime.now()).toUtc();
    final safeEndOdo = double.parse(endOdometer.toStringAsFixed(1));
    final safeComputed = double.parse(
      (computedUsedFuelCost < 0 ? 0.0 : computedUsedFuelCost).toStringAsFixed(2),
    );
    final safeOverride = usedFuelCostOverride != null
        ? double.parse(usedFuelCostOverride.toStringAsFixed(2))
        : null;

    if (!isAuthenticated ||
        userId.isEmpty ||
        vehicleId.startsWith('local_') ||
        tripId.startsWith('trip_')) {
      if (idx == -1) return null;
      final updated = cached[idx].copyWith(
        status: TripStatus.closed,
        endOdometer: safeEndOdo,
        computedUsedFuelCost: safeComputed,
        usedFuelIsEstimated: usedFuelIsEstimated,
        usedFuelCostOverride: safeOverride,
        clearUsedFuelCostOverride:
            clearUsedFuelCostOverride && safeOverride == null,
        endedAt: closeTime,
        updatedAt: DateTime.now(),
      );
      cached[idx] = updated;
      await CacheService.saveCachedTrips(vehicleId, cached);
      return updated;
    }

    try {
      final updateMap = <String, dynamic>{
        'status': TripStatus.closed.key,
        'end_odometer': safeEndOdo,
        'computed_used_fuel_cost': safeComputed,
        'used_fuel_is_estimated': usedFuelIsEstimated,
        'ended_at': closeTime.toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
        if (safeOverride != null)
          'used_fuel_cost_override': safeOverride
        else if (clearUsedFuelCostOverride)
          'used_fuel_cost_override': null,
      };
      final res = await client
          .from('trips')
          .update(updateMap)
          .eq('id', tripId)
          .eq('user_id', userId)
          .select('*, trip_items(*)')
          .single();
      final updated = Trip.fromJson(res);
      if (idx != -1) {
        cached[idx] = updated;
      } else {
        cached.insert(0, updated);
      }
      await CacheService.saveCachedTrips(vehicleId, cached);
      return updated;
    } catch (e) {
      lastTripError = 'Could not close trip.';
      debugPrint('SupabaseService.closeTrip error: $e');
      return null;
    }
  }

  static Future<Trip?> reopenTrip(
    String tripId,
    String vehicleId, {
    bool clearEndOdometer = false,
  }) async {
    lastTripError = null;
    if (tripId.isEmpty || vehicleId.isEmpty) return null;

    final cached = CacheService.getCachedTrips(vehicleId);
    final idx = cached.indexWhere((t) => t.id == tripId);

    if (!isAuthenticated ||
        userId.isEmpty ||
        vehicleId.startsWith('local_') ||
        tripId.startsWith('trip_')) {
      if (idx == -1) return null;
      final updated = cached[idx].copyWith(
        status: TripStatus.open,
        clearEndedAt: true,
        clearEndOdometer: clearEndOdometer,
        updatedAt: DateTime.now(),
      );
      cached[idx] = updated;
      await CacheService.saveCachedTrips(vehicleId, cached);
      return updated;
    }

    try {
      final updateMap = <String, dynamic>{
        'status': TripStatus.open.key,
        'ended_at': null,
        if (clearEndOdometer) 'end_odometer': null,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };
      final res = await client
          .from('trips')
          .update(updateMap)
          .eq('id', tripId)
          .eq('user_id', userId)
          .select('*, trip_items(*)')
          .single();
      final updated = Trip.fromJson(res);
      if (idx != -1) {
        cached[idx] = updated;
      } else {
        cached.insert(0, updated);
      }
      await CacheService.saveCachedTrips(vehicleId, cached);
      return updated;
    } catch (e) {
      lastTripError = 'Could not reopen trip.';
      debugPrint('SupabaseService.reopenTrip error: $e');
      return null;
    }
  }

  static Future<bool> updateTripDetails(
    String tripId,
    String vehicleId,
    Map<String, dynamic> data,
  ) async {
    lastTripError = null;
    if (tripId.isEmpty || vehicleId.isEmpty) return false;

    final payload = Map<String, dynamic>.from(data);
    if (payload.containsKey('trip_name')) {
      final clean = payload['trip_name']?.toString().trim() ?? '';
      if (clean.isEmpty) return false;
      payload['trip_name'] = clean;
    }
    if (payload.containsKey('start_location')) {
      final clean = payload['start_location']?.toString().trim() ?? '';
      if (clean.isEmpty) return false;
      payload['start_location'] = clean;
    }

    final cached = CacheService.getCachedTrips(vehicleId);
    final idx = cached.indexWhere((t) => t.id == tripId);
    if (idx != -1) {
      final merged = cached[idx].toJson()..addAll(payload);
      final candidate = Trip.fromJson(merged);
      if (candidate.startOdometer < 0 ||
          (candidate.endOdometer != null &&
              candidate.endOdometer! < candidate.startOdometer)) {
        lastTripError = 'End odometer cannot be less than start odometer.';
        return false;
      }
    }

    if (!isAuthenticated ||
        userId.isEmpty ||
        vehicleId.startsWith('local_') ||
        tripId.startsWith('trip_')) {
      if (idx != -1) {
        final merged = cached[idx].toJson()..addAll(payload);
        cached[idx] = Trip.fromJson(merged);
        await CacheService.saveCachedTrips(vehicleId, cached);
      }
      return true;
    }

    try {
      payload['updated_at'] = DateTime.now().toUtc().toIso8601String();
      await client
          .from('trips')
          .update(payload)
          .eq('id', tripId)
          .eq('user_id', userId);
      if (idx != -1) {
        final merged = cached[idx].toJson()..addAll(payload);
        cached[idx] = Trip.fromJson(merged);
        await CacheService.saveCachedTrips(vehicleId, cached);
      }
      return true;
    } catch (e) {
      lastTripError = 'Could not update trip details.';
      debugPrint('SupabaseService.updateTripDetails error: $e');
      return false;
    }
  }

  /// Updates equal-split configuration on `public.trips` and optionally
  /// updates per-item `is_split` flags on `public.trip_items`.
  static Future<bool> updateTripSplit(
    String tripId,
    String vehicleId, {
    required String splitMode,
    required int splitCount,
    required bool splitIncludeFuel,
    required bool splitIncludeService,
    Set<String>? splitItemIds,
  }) async {
    lastTripError = null;
    if (tripId.isEmpty || vehicleId.isEmpty) return false;

    final safeMode = Trip.normalizeSplitMode(splitMode);
    final safeCount = Trip.clampSplitCount(splitCount);
    final nowUtcIso = DateTime.now().toUtc().toIso8601String();

    final cached = CacheService.getCachedTrips(vehicleId);
    final idx = cached.indexWhere((t) => t.id == tripId);

    void applyCacheUpdate() {
      if (idx == -1) return;
      final existing = cached[idx];
      final updatedItems = splitItemIds == null
          ? existing.items
          : existing.items
              .map(
                (item) => item.copyWith(
                  isSplit: item.isExpense && splitItemIds.contains(item.id),
                ),
              )
              .toList();
      cached[idx] = existing.copyWith(
        splitMode: safeMode,
        splitCount: safeCount,
        splitIncludeFuel: splitIncludeFuel,
        splitIncludeService: splitIncludeService,
        items: updatedItems,
        updatedAt: DateTime.now(),
      );
    }

    if (!isAuthenticated ||
        userId.isEmpty ||
        vehicleId.startsWith('local_') ||
        tripId.startsWith('trip_')) {
      applyCacheUpdate();
      await CacheService.saveCachedTrips(vehicleId, cached);
      return true;
    }

    try {
      await client
          .from('trips')
          .update({
            'split_mode': safeMode,
            'split_count': safeCount,
            'split_include_fuel': splitIncludeFuel,
            'split_include_service': splitIncludeService,
            'updated_at': nowUtcIso,
          })
          .eq('id', tripId)
          .eq('user_id', userId);

      if (splitItemIds != null) {
        if (idx != -1) {
          final trueIds = <String>[];
          final falseIds = <String>[];
          for (final item in cached[idx].items) {
            if (item.id.isEmpty || item.id.startsWith('ti_')) continue;
            final nextSplit = item.isExpense && splitItemIds.contains(item.id);
            if (item.isSplit != nextSplit) {
              if (nextSplit) {
                trueIds.add(item.id);
              } else {
                falseIds.add(item.id);
              }
            }
          }
          if (trueIds.isNotEmpty) {
            await client
                .from('trip_items')
                .update({'is_split': true, 'updated_at': nowUtcIso})
                .inFilter('id', trueIds)
                .eq('trip_id', tripId)
                .eq('user_id', userId);
          }
          if (falseIds.isNotEmpty) {
            await client
                .from('trip_items')
                .update({'is_split': false, 'updated_at': nowUtcIso})
                .inFilter('id', falseIds)
                .eq('trip_id', tripId)
                .eq('user_id', userId);
          }
        } else {
          await client
              .from('trip_items')
              .update({'is_split': false, 'updated_at': nowUtcIso})
              .eq('trip_id', tripId)
              .eq('user_id', userId);
          final cloudIds = splitItemIds
              .where((id) => id.isNotEmpty && !id.startsWith('ti_'))
              .toList();
          if (cloudIds.isNotEmpty) {
            await client
                .from('trip_items')
                .update({'is_split': true, 'updated_at': nowUtcIso})
                .inFilter('id', cloudIds)
                .eq('trip_id', tripId)
                .eq('user_id', userId);
          }
        }
      }

      applyCacheUpdate();
      await CacheService.saveCachedTrips(vehicleId, cached);
      return true;
    } catch (e) {
      lastTripError = 'Could not update trip split.';
      debugPrint('SupabaseService.updateTripSplit error: $e');
      return false;
    }
  }

  static Future<bool> deleteTrip(String tripId, String vehicleId) async {
    lastTripError = null;
    if (tripId.isEmpty || vehicleId.isEmpty) return false;
    final cached = CacheService.getCachedTrips(vehicleId)
      ..removeWhere((t) => t.id == tripId);

    if (!isAuthenticated ||
        userId.isEmpty ||
        vehicleId.startsWith('local_') ||
        tripId.startsWith('trip_')) {
      await CacheService.saveCachedTrips(vehicleId, cached);
      return true;
    }

    try {
      await client
          .from('trips')
          .delete()
          .eq('id', tripId)
          .eq('user_id', userId);
      await CacheService.saveCachedTrips(vehicleId, cached);
      return true;
    } catch (e) {
      lastTripError = 'Could not delete trip.';
      debugPrint('SupabaseService.deleteTrip error: $e');
      return false;
    }
  }

  // ── User-Scoped Driving Licences Cloud CRUD (M10.5 FEAT-01) ──

  static Future<List<DrivingLicence>> getDrivingLicences() async {
    final uid = userId;
    final localCached = CacheService.getCachedDrivingLicences(uid);
    if (!isAuthenticated || uid.isEmpty) {
      return localCached;
    }

    try {
      final res = await client
          .from('driving_licences')
          .select()
          .eq('user_id', uid)
          .order('valid_to', ascending: false);

      final cloud = (res as List)
          .map((e) => DrivingLicence.fromJson(e as Map<String, dynamic>))
          .toList();
      await CacheService.saveCachedDrivingLicences(cloud, uid);
      return cloud;
    } catch (e) {
      debugPrint('SupabaseService.getDrivingLicences error: $e');
      return localCached;
    }
  }

  static Future<DrivingLicence?> addDrivingLicence(DrivingLicence licence) async {
    final uid = userId;
    if (!isAuthenticated || uid.isEmpty) {
      final local = licence.copyWith(
        id: 'dl_${DateTime.now().millisecondsSinceEpoch}',
        userId: uid,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      final cached = CacheService.getCachedDrivingLicences(uid);
      cached.insert(0, local);
      await CacheService.saveCachedDrivingLicences(cached, uid);
      return local;
    }

    try {
      final payload = licence.toInsertJson();
      payload['user_id'] = uid;
      final res = await client
          .from('driving_licences')
          .insert(payload)
          .select()
          .single();
      final created = DrivingLicence.fromJson(res);
      final cached = CacheService.getCachedDrivingLicences(uid);
      cached.insert(0, created);
      await CacheService.saveCachedDrivingLicences(cached, uid);
      return created;
    } catch (e) {
      debugPrint('SupabaseService.addDrivingLicence error: $e');
      return null;
    }
  }

  static Future<bool> updateDrivingLicence(
    String id,
    Map<String, dynamic> data,
  ) async {
    final uid = userId;
    final cached = CacheService.getCachedDrivingLicences(uid);
    final idx = cached.indexWhere((d) => d.id == id);

    if (!isAuthenticated || uid.isEmpty || id.startsWith('dl_')) {
      if (idx != -1) {
        final merged = cached[idx].toJson()..addAll(data);
        cached[idx] = DrivingLicence.fromJson(merged);
        await CacheService.saveCachedDrivingLicences(cached, uid);
      }
      return true;
    }

    try {
      final payload = Map<String, dynamic>.from(data);
      payload['updated_at'] = DateTime.now().toUtc().toIso8601String();
      await client
          .from('driving_licences')
          .update(payload)
          .eq('id', id)
          .eq('user_id', uid);
      if (idx != -1) {
        final merged = cached[idx].toJson()..addAll(data);
        cached[idx] = DrivingLicence.fromJson(merged);
        await CacheService.saveCachedDrivingLicences(cached, uid);
      }
      return true;
    } catch (e) {
      debugPrint('SupabaseService.updateDrivingLicence error: $e');
      return false;
    }
  }

  static Future<bool> deleteDrivingLicence(String id) async {
    final uid = userId;
    final cached = CacheService.getCachedDrivingLicences(uid)
      ..removeWhere((d) => d.id == id);

    if (!isAuthenticated || uid.isEmpty || id.startsWith('dl_')) {
      await CacheService.saveCachedDrivingLicences(cached, uid);
      return true;
    }

    try {
      await client
          .from('driving_licences')
          .delete()
          .eq('id', id)
          .eq('user_id', uid);
      await CacheService.saveCachedDrivingLicences(cached, uid);
      return true;
    } catch (e) {
      debugPrint('SupabaseService.deleteDrivingLicence error: $e');
      return false;
    }
  }

  // ── User Profile & Avatar Storage (M10.3) ──

  /// Center-crops & downscales any user-selected image to `<= 256x256` JPEG
  /// (~18–35 KB) so Storage usage stays minimal across 10,000+ accounts.
  static Uint8List? compressAndCropAvatar(Uint8List rawBytes) {
    try {
      final decoded = img.decodeImage(rawBytes);
      if (decoded == null) return null;
      final oriented = img.bakeOrientation(decoded);
      final side = math.min(oriented.width, oriented.height);
      final offsetX = ((oriented.width - side) / 2).floor();
      final offsetY = ((oriented.height - side) / 2).floor();
      final squared = img.copyCrop(
        oriented,
        x: offsetX,
        y: offsetY,
        width: side,
        height: side,
      );
      final resized = side > 256
          ? img.copyResize(
              squared,
              width: 256,
              height: 256,
              interpolation: img.Interpolation.average,
            )
          : squared;
      final jpg = img.encodeJpg(resized, quality: 82);
      return Uint8List.fromList(jpg);
    } catch (e) {
      debugPrint('SupabaseService.compressAndCropAvatar error: $e');
      return null;
    }
  }

  static Future<Map<String, String?>> getUserProfile() async {
    final uid = userId;
    final cached = CacheService.getCachedUserProfile(uid);
    if (!isAuthenticated || uid.isEmpty) {
      return cached;
    }
    try {
      final res = await client
          .from('user_profiles')
          .select('custom_name, custom_avatar_url')
          .eq('user_id', uid)
          .maybeSingle();
      if (res == null) {
        await CacheService.clearCachedUserProfile(uid);
        return {'customName': null, 'customAvatarUrl': null};
      }
      final name = res['custom_name']?.toString().trim();
      final rawUrl = res['custom_avatar_url']?.toString().trim();
      final resolvedUrl = await _resolveAvatarDisplayUrl(rawUrl);
      await CacheService.saveCachedUserProfile(
        customName: name,
        customAvatarUrl: resolvedUrl,
        userId: uid,
      );
      return {
        'customName': (name != null && name.isNotEmpty) ? name : null,
        'customAvatarUrl':
            (resolvedUrl != null && resolvedUrl.isNotEmpty) ? resolvedUrl : null,
      };
    } catch (e) {
      debugPrint('SupabaseService.getUserProfile error: $e');
      return cached;
    }
  }

  static Future<String?> _resolveAvatarDisplayUrl(String? rawUrl) async {
    final clean = rawUrl?.trim();
    if (clean == null || clean.isEmpty) return null;
    String? storagePath;
    if (clean.startsWith('storage://avatars/')) {
      storagePath = clean.substring('storage://avatars/'.length).split('?').first;
    } else if (clean.contains('/storage/v1/object/public/avatars/')) {
      storagePath = clean
          .split('/storage/v1/object/public/avatars/')
          .last
          .split('?')
          .first;
    }
    if (storagePath == null || storagePath.isEmpty) return clean;
    try {
      return await client.storage
          .from('avatars')
          .createSignedUrl(storagePath, 86400);
    } catch (e) {
      debugPrint('SupabaseService._resolveAvatarDisplayUrl error: $e');
      return null;
    }
  }

  static Future<String?> uploadAvatarJpeg(Uint8List jpegBytes) async {
    final uid = userId;
    if (!isAuthenticated || uid.isEmpty) return null;
    try {
      final path = '$uid.jpg';
      await client.storage.from('avatars').uploadBinary(
            path,
            jpegBytes,
            fileOptions: const FileOptions(
              contentType: 'image/jpeg',
              upsert: true,
            ),
          );
      return 'storage://avatars/$path';
    } catch (e) {
      debugPrint('SupabaseService.uploadAvatarJpeg error: $e');
      return null;
    }
  }

  static Future<bool> saveUserProfile({
    String? customName,
    String? customAvatarUrl,
  }) async {
    final uid = userId;
    final cleanName =
        (customName != null && customName.trim().isNotEmpty)
            ? customName.trim()
            : null;
    final cleanUrl =
        (customAvatarUrl != null && customAvatarUrl.trim().isNotEmpty)
            ? customAvatarUrl.trim()
            : null;

    await CacheService.saveCachedUserProfile(
      customName: cleanName,
      customAvatarUrl: cleanUrl,
      userId: uid,
    );

    if (!isAuthenticated || uid.isEmpty) {
      return true;
    }

    try {
      await client.from('user_profiles').upsert({
        'user_id': uid,
        'custom_name': cleanName,
        'custom_avatar_url': cleanUrl,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
      return true;
    } catch (e) {
      debugPrint('SupabaseService.saveUserProfile error: $e');
      return false;
    }
  }

  static Future<bool> resetUserProfile() async {
    final uid = userId;
    await CacheService.clearCachedUserProfile(uid);

    if (!isAuthenticated || uid.isEmpty) {
      return true;
    }

    try {
      try {
        await client.storage.from('avatars').remove(['$uid.jpg']);
      } catch (_) {}
      await client.from('user_profiles').delete().eq('user_id', uid);
      return true;
    } catch (e) {
      debugPrint('SupabaseService.resetUserProfile error: $e');
      return false;
    }
  }
}
