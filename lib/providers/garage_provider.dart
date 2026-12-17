import 'package:flutter/foundation.dart';
import '../models/vehicle.dart';
import '../models/fuel_log.dart';
import '../models/fuel_card.dart';
import '../models/service_log.dart';
import '../models/vehicle_insurance.dart';
import '../models/vehicle_permit.dart';
import '../models/driving_licence.dart';
import '../models/trip.dart';
import '../models/trip_item.dart';
import '../models/telemetry_summary.dart';
import '../services/supabase_service.dart';
import '../services/telemetry_engine.dart';
import '../services/telemetry_service.dart';
import '../services/trip_cost_calculator.dart';
import '../services/cache_service.dart';
import '../services/csv_service.dart';
import '../services/notification_service.dart';
import '../utils/formatters.dart';

class GarageProvider extends ChangeNotifier {
  List<Vehicle> _vehicles = [];
  Vehicle? _activeVehicle;
  List<FuelLog> _fuelLogs = [];
  List<ServiceLog> _serviceLogs = [];
  List<FuelCard> _fuelCards = [];
  List<VehicleInsurance> _insurances = [];
  List<VehiclePermit> _permits = [];
  List<DrivingLicence> _drivingLicences = [];
  List<Trip> _trips = [];
  String? _lastTripError;
  String? _lastFuelCardError;
  String? _lastFuelTypeError;
  final List<Future<void>> _inFlightTypeOps = [];
  TelemetrySummary _summary = TelemetrySummary.empty();
  ServiceSummary _serviceSummary = ServiceSummary.empty();
  bool _isLoading = false;
  String? _loadedUserId;

  List<String> _fuelTypes = CacheService.getCachedFuelTypes();
  List<String> _serviceTypes = CacheService.getCachedServiceTypes();

  GarageProvider() {
    _initFromCache();
  }

  /// Resets in-memory garage and fuel types when signing out or switching accounts
  void resetOnSignOut() {
    _vehicles = [];
    _activeVehicle = null;
    _fuelLogs = [];
    _serviceLogs = [];
    _fuelCards = [];
    _insurances = [];
    _permits = [];
    _drivingLicences = [];
    _trips = [];
    _lastTripError = null;
    _lastFuelCardError = null;
    _lastFuelTypeError = null;
    _summary = TelemetrySummary.empty();
    _serviceSummary = ServiceSummary.empty();
    _fuelTypes = CacheService.getCachedFuelTypes();
    _serviceTypes = CacheService.getCachedServiceTypes();
    _loadedUserId = null;
    _isLoading = false;
    notifyListeners();
  }

  Vehicle _resolveActiveVehicle(List<Vehicle> list, String? savedActiveName) {
    if (savedActiveName != null && savedActiveName.isNotEmpty) {
      for (final v in list) {
        if (v.name.toLowerCase() == savedActiveName.toLowerCase()) {
          return v;
        }
      }
    }
    for (final v in list) {
      if (v.isActive) return v;
    }
    return list.first;
  }

  void _initFromCache() {
    _fuelCards = CacheService.getCachedFuelCards()
        .map((c) => c.needsMonthlyReset()
            ? c.copyWith(limitUsed: 0.0, lastResetAt: DateTime.now())
            : c)
        .toList();
    final cached = CacheService.getCachedVehicles();
    if (cached.isNotEmpty) {
      _vehicles = cached;
      final savedActive = CacheService.getSavedActiveVehicleOrNull();
      _activeVehicle = _resolveActiveVehicle(_vehicles, savedActive);

      // 1. Immediately restore Home Screen metrics from dedicated summary cache
      final homeSummary = CacheService.getCachedHomeSummary(_activeVehicle!.id);
      _summary = TelemetrySummary(
        totalDistance: homeSummary['totalDistance'] ?? 0.0,
        avgMileage: homeSummary['avgMileage'] ?? 0.0,
        totalFuelCost: 0.0,
        totalLiters: 0.0,
        bestMileage: 0.0,
        lowestMileage: 0.0,
        latestAvgMileage: 0.0,
        latestDistance: 0.0,
        latestOdometer: 0.0,
        nextSno: 1,
        lastSno: 1,
        isCycleOpen: false,
        byFuelType: {},
      );

      final cachedLogs = CacheService.getCachedLogs(_activeVehicle!.id);
      if (cachedLogs.isNotEmpty) {
        final sorted = List<FuelLog>.from(cachedLogs);
        TelemetryEngine.sortDescending(sorted);
        _fuelLogs = sorted;
        _summary = TelemetryEngine.computeSummary(cachedLogs);
      }

      final cachedServices = CacheService.getCachedServiceLogs(_activeVehicle!.id);
      if (cachedServices.isNotEmpty) {
        _serviceLogs = _sortServiceLogsDesc(cachedServices);
        _serviceSummary = ServiceSummary.compute(
            _serviceLogs, _summary.latestOdometer);
      }
      final cachedInsurances = CacheService.getCachedInsurances(_activeVehicle!.id);
      if (cachedInsurances.isNotEmpty) {
        _insurances = _sortInsurances(cachedInsurances);
      }
      final cachedPermits = CacheService.getCachedPermits(_activeVehicle!.id);
      if (cachedPermits.isNotEmpty) {
        _permits = _sortPermits(cachedPermits);
      }
      final cachedTrips = CacheService.getCachedTrips(_activeVehicle!.id);
      if (cachedTrips.isNotEmpty) {
        _trips = _sortTrips(cachedTrips);
      }
    }
    _drivingLicences = _sortDrivingLicences(
      CacheService.getCachedDrivingLicences(),
    );
    _fuelTypes = CacheService.getCachedFuelTypes();
    _serviceTypes = CacheService.getCachedServiceTypes();
  }

  List<VehicleInsurance> _sortInsurances(List<VehicleInsurance> items) {
    final sorted = List<VehicleInsurance>.from(items);
    sorted.sort((a, b) => b.validTo.compareTo(a.validTo));
    return sorted;
  }

  List<VehiclePermit> _sortPermits(List<VehiclePermit> items) {
    final sorted = List<VehiclePermit>.from(items);
    sorted.sort((a, b) => b.validTo.compareTo(a.validTo));
    return sorted;
  }

  List<Trip> _sortTrips(List<Trip> items) {
    final sorted = List<Trip>.from(items);
    sorted.sort((a, b) {
      final cmp = b.startedAt.compareTo(a.startedAt);
      if (cmp != 0) return cmp;
      if (a.createdAt != null && b.createdAt != null) {
        return b.createdAt!.compareTo(a.createdAt!);
      }
      return 0;
    });
    return sorted;
  }

  List<DrivingLicence> _sortDrivingLicences(List<DrivingLicence> items) {
    final sorted = List<DrivingLicence>.from(items);
    sorted.sort((a, b) => b.validTo.compareTo(a.validTo));
    return sorted;
  }

  List<ServiceLog> _sortServiceLogsDesc(List<ServiceLog> items) {
    final sorted = List<ServiceLog>.from(items);
    sorted.sort((a, b) {
      final d = b.serviceDate.compareTo(a.serviceDate);
      if (d != 0) return d;
      return b.odometer.compareTo(a.odometer);
    });
    return sorted;
  }

  List<Vehicle> get vehicles => _vehicles;
  Vehicle? get activeVehicle => _activeVehicle;
  String get activeVehicleName => _activeVehicle?.name ?? 'My Vehicle';
  List<FuelLog> get fuelLogs => _fuelLogs;
  List<ServiceLog> get serviceLogs => _serviceLogs;
  List<FuelCard> get fuelCards => _fuelCards;
  List<VehicleInsurance> get insurances => _insurances;
  List<VehiclePermit> get permits => _permits;
  List<DrivingLicence> get drivingLicences => _drivingLicences;
  List<Trip> get trips => _trips;
  String? get lastTripError => _lastTripError;
  String? get lastFuelCardError => _lastFuelCardError;
  String? get lastFuelTypeError => _lastFuelTypeError;

  void clearTripError() {
    _lastTripError = null;
  }

  void clearFuelCardError() {
    _lastFuelCardError = null;
  }

  void clearFuelTypeError() {
    _lastFuelTypeError = null;
  }

  Trip? get openTripForActiveVehicle {
    for (final t in _trips) {
      if (t.isOpen) return t;
    }
    return null;
  }

  Trip? tripById(String id) {
    if (id.isEmpty) return null;
    for (final t in _trips) {
      if (t.id == id) return t;
    }
    return null;
  }

  Set<String> get linkedFuelLogIds {
    final ids = <String>{};
    for (final t in _trips) {
      ids.addAll(t.linkedFuelLogIds);
    }
    return ids;
  }

  Set<String> get linkedServiceLogIds {
    final ids = <String>{};
    for (final t in _trips) {
      ids.addAll(t.linkedServiceLogIds);
    }
    return ids;
  }

  String? tripNameForFuelLog(String fuelLogId) {
    if (fuelLogId.isEmpty) return null;
    for (final t in _trips) {
      if (t.linkedFuelLogIds.contains(fuelLogId)) {
        return t.tripName;
      }
    }
    return null;
  }

  String? tripNameForServiceLog(String serviceLogId) {
    if (serviceLogId.isEmpty) return null;
    for (final t in _trips) {
      if (t.linkedServiceLogIds.contains(serviceLogId)) {
        return t.tripName;
      }
    }
    return null;
  }

  bool isFuelLogLinked(String fuelLogId) =>
      fuelLogId.isNotEmpty && linkedFuelLogIds.contains(fuelLogId);

  bool isServiceLogLinked(String serviceLogId) =>
      serviceLogId.isNotEmpty && linkedServiceLogIds.contains(serviceLogId);

  TripCostBreakdown tripCostBreakdown(Trip trip) {
    return TripCostCalculator.calculate(
      trip: trip,
      vehicleFuelLogs: _fuelLogs,
      vehicleServiceLogs: _serviceLogs,
      vehicleSummary: _summary,
    );
  }
  FuelCard? get primaryFuelCard {
    for (final c in _fuelCards) {
      if (c.isPrimary) return c;
    }
    return null;
  }

  FuelCard? fuelCardById(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final c in _fuelCards) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Returns `true` if charging [additionalSpend] to [cardId] would push
  /// `limitUsed` past `cardLimit` while `allowOverlimit` is disabled.
  bool wouldExceedFuelCardLimit(String? cardId, double additionalSpend) {
    if (cardId == null || cardId.trim().isEmpty || additionalSpend <= 0) {
      return false;
    }
    final card = fuelCardById(cardId.trim());
    if (card == null || card.allowOverlimit || card.cardLimit <= 0) {
      return false;
    }
    final projected =
        double.parse((card.limitUsed + additionalSpend).toStringAsFixed(2));
    final limit = double.parse(card.cardLimit.toStringAsFixed(2));
    return projected > limit;
  }

  String _buildOverLimitMessage(FuelCard card) {
    final remStr = Formatters.signedCurrency(
      card.remaining,
      decimals: card.remaining % 1 != 0,
    );
    final limitStr = Formatters.currency(card.cardLimit);
    return '${card.cardName} only has $remStr remaining (monthly limit $limitStr). Enable Allow Over-Limit on the card or pick another card.';
  }

  TelemetrySummary get summary => _summary;
  ServiceSummary get serviceSummary => _serviceSummary;
  bool get isLoading => _isLoading;
  List<String> get fuelTypes => _fuelTypes;
  List<String> get serviceTypes => _serviceTypes;
  bool get canAddVehicle => true;

  Future<void> loadGarage() async {
    final currentUid = SupabaseService.userId;
    if (_loadedUserId != null && _loadedUserId != currentUid) {
      resetOnSignOut();
    }
    _loadedUserId = currentUid;

    // Refresh fuel & service types from cache
    _fuelTypes = CacheService.getCachedFuelTypes();
    _serviceTypes = CacheService.getCachedServiceTypes();

    // Only show loading indicator if we don't already have cached vehicles
    if (_vehicles.isEmpty) {
      _isLoading = true;
      notifyListeners();
    }

    try {
      final cloudVehicles = await SupabaseService.getVehicles();

      if (cloudVehicles.isNotEmpty) {
        final savedActiveName = CacheService.getSavedActiveVehicleOrNull();
        final resolved = _resolveActiveVehicle(cloudVehicles, savedActiveName);
        final bool dbNeedsSync = !resolved.isActive || cloudVehicles.where((v) => v.isActive).length != 1;
        _vehicles = cloudVehicles.map((v) => v.copyWith(isActive: v.id == resolved.id)).toList();
        _activeVehicle = _vehicles.firstWhere((v) => v.id == resolved.id, orElse: () => resolved);
        await CacheService.setActiveVehicle(_activeVehicle!.name);
        await CacheService.saveCachedVehicles(_vehicles);
        if (dbNeedsSync && _activeVehicle!.id.isNotEmpty) {
          SupabaseService.setActiveVehicle(_activeVehicle!.id);
        }
      } else if (_vehicles.isEmpty) {
        final def = Vehicle(
          id: 'local_primary',
          userId: SupabaseService.userId,
          name: 'My Vehicle',
          isActive: true,
          iconKey: 'bike',
          colorKey: 'red',
        );
        _vehicles = [def];
        _activeVehicle = def;
        await CacheService.saveCachedVehicles(_vehicles);
      }

      await _loadLogsForActiveVehicle();
      await _loadFuelCardsAndResetIfNeeded();
      await _loadDrivingLicences();
      TelemetryService.updateVehicleCount(_vehicles.length);
      NotificationService.syncRemoteAnnouncements();
    } catch (_) {
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> switchVehicle(Vehicle v) async {
    _vehicles = _vehicles.map((item) => item.copyWith(isActive: item.id == v.id)).toList();
    _activeVehicle = v.copyWith(isActive: true);
    await CacheService.setActiveVehicle(v.name);
    await CacheService.saveCachedVehicles(_vehicles);
    SupabaseService.setActiveVehicle(v.id);

    // Instant 0ms switch using cached logs & service records
    final cachedLogs = CacheService.getCachedLogs(v.id);
    if (cachedLogs.isNotEmpty) {
      final sorted = List<FuelLog>.from(cachedLogs);
      TelemetryEngine.sortDescending(sorted);
      _fuelLogs = sorted;
      _summary = TelemetryEngine.computeSummary(cachedLogs);
    } else {
      _fuelLogs = [];
      _summary = TelemetrySummary.empty();
    }

    final cachedServices = CacheService.getCachedServiceLogs(v.id);
    if (cachedServices.isNotEmpty) {
      _serviceLogs = _sortServiceLogsDesc(cachedServices);
      _serviceSummary =
          ServiceSummary.compute(_serviceLogs, _summary.latestOdometer);
    } else {
      _serviceLogs = [];
      _serviceSummary = ServiceSummary.empty();
    }

    final cachedInsurances = CacheService.getCachedInsurances(v.id);
    _insurances = cachedInsurances.isNotEmpty
        ? _sortInsurances(cachedInsurances)
        : [];
    final cachedPermits = CacheService.getCachedPermits(v.id);
    _permits = cachedPermits.isNotEmpty ? _sortPermits(cachedPermits) : [];
    final cachedTrips = CacheService.getCachedTrips(v.id);
    _trips = cachedTrips.isNotEmpty ? _sortTrips(cachedTrips) : [];
    notifyListeners();

    // Revalidate with cloud (suppress immediate OS chimes while switching vehicles)
    await _loadLogsForActiveVehicle(allowImmediateOsAlerts: false);
  }

  Future<void> _loadLogsForActiveVehicle({
    bool allowImmediateOsAlerts = true,
  }) async {
    if (_activeVehicle == null) {
      _fuelLogs = [];
      _serviceLogs = [];
      _insurances = [];
      _permits = [];
      _trips = [];
      _summary = TelemetrySummary.empty();
      _serviceSummary = ServiceSummary.empty();
      notifyListeners();
      return;
    }

    final vehicleId =
        _activeVehicle!.id.isNotEmpty ? _activeVehicle!.id : 'local_primary';
    final rawLogs = await SupabaseService.getFuelLogs(vehicleId);
    final rawServices = await SupabaseService.getServiceLogs(vehicleId);
    final rawInsurances = await SupabaseService.getVehicleInsurances(vehicleId);
    final rawPermits = await SupabaseService.getVehiclePermits(vehicleId);
    final rawTrips = await SupabaseService.getTrips(vehicleId);
    _serviceLogs = _sortServiceLogsDesc(rawServices);
    _insurances = _sortInsurances(rawInsurances);
    _permits = _sortPermits(rawPermits);
    _trips = _sortTrips(rawTrips);

    if (rawLogs.isEmpty) {
      _fuelLogs = [];
      _summary = TelemetrySummary.empty();
      _serviceSummary = ServiceSummary.compute(_serviceLogs, 0.0);
      await _recalculateTripsIfNeeded(vehicleId, const []);
      CacheService.saveCachedHomeSummary(vehicleId, 0.0, 0.0);
      CacheService.saveCachedLogs(vehicleId, []);
      await syncFuelTypesWithCloudAndLogs([]);
      await syncServiceTypesWithCloudAndLogs(_serviceLogs);
      await NotificationService.evaluateTelemetryNotifications(
        vehicle: _activeVehicle!,
        fuelLogs: _fuelLogs,
        fuelSummary: _summary,
        serviceLogs: _serviceLogs,
        serviceSummary: _serviceSummary,
        insurances: _insurances,
        permits: _permits,
        allowImmediateOsAlerts: allowImmediateOsAlerts,
      );
      notifyListeners();
      return;
    }

    // Compute forward-linking cycle telemetry (to_odometer, fuel_consumed, distance, mileage)
    final recalculated = TelemetryEngine.recalculateCycles(rawLogs);
    _summary = TelemetryEngine.computeSummary(recalculated);
    _serviceSummary =
        ServiceSummary.compute(_serviceLogs, _summary.latestOdometer);
    await _recalculateTripsIfNeeded(vehicleId, recalculated);

    // Synchronize user fuel & service types from cloud DB and actual logs
    await syncFuelTypesWithCloudAndLogs(rawLogs);
    await syncServiceTypesWithCloudAndLogs(_serviceLogs);

    // Save home screen summary cache
    CacheService.saveCachedHomeSummary(
        vehicleId, _summary.avgMileage, _summary.totalDistance);

    // Asynchronously sync to_odometer and recalculated fields back to Supabase DB
    SupabaseService.syncRecalculatedTelemetry(vehicleId, rawLogs, recalculated);

    // Sort reverse-chronological (latest run first)
    TelemetryEngine.sortDescending(recalculated);
    _fuelLogs = recalculated;

    await NotificationService.evaluateTelemetryNotifications(
      vehicle: _activeVehicle!,
      fuelLogs: _fuelLogs,
      fuelSummary: _summary,
      serviceLogs: _serviceLogs,
      serviceSummary: _serviceSummary,
      insurances: _insurances,
      permits: _permits,
      allowImmediateOsAlerts: allowImmediateOsAlerts,
    );
    notifyListeners();
  }

  Future<void> _recalculateTripsIfNeeded(
    String vehicleId,
    List<FuelLog> recalculatedLogs,
  ) async {
    if (_trips.isEmpty) return;
    bool anyChanged = false;
    final updatedTrips = List<Trip>.from(_trips);

    for (var i = 0; i < updatedTrips.length; i++) {
      final trip = updatedTrips[i];
      final hasDistance =
          trip.endOdometer != null && trip.endOdometer! > trip.startOdometer;
      if (!hasDistance || trip.linkedFuelLogIds.isEmpty) continue;

      final recalced = TripCostCalculator.recalculateTrip(
        trip,
        vehicleFuelLogs: recalculatedLogs,
        vehicleServiceLogs: _serviceLogs,
        vehicleSummary: _summary,
      );

      final oldCost = trip.computedUsedFuelCost;
      final newCost = recalced.computedUsedFuelCost;
      final bool costChanged = (oldCost == null && newCost != null) ||
          (oldCost != null && newCost == null) ||
          (oldCost != null &&
              newCost != null &&
              (oldCost - newCost).abs() > 0.01);
      final bool estChanged =
          trip.usedFuelIsEstimated != recalced.usedFuelIsEstimated;

      if (costChanged || estChanged) {
        anyChanged = true;
        updatedTrips[i] = recalced;
        await SupabaseService.updateTripDetails(trip.id, vehicleId, {
          'computed_used_fuel_cost': recalced.computedUsedFuelCost,
          'used_fuel_is_estimated': recalced.usedFuelIsEstimated,
        });
      }
    }

    if (anyChanged) {
      _trips = _sortTrips(updatedTrips);
      await CacheService.saveCachedTrips(vehicleId, _trips);
    }
  }

  Future<bool> addVehicle(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return false;

    final created = await SupabaseService.addVehicle(clean);
    if (created != null) {
      final exists = _vehicles.any((v) => v.id == created.id);
      if (!exists) {
        _vehicles.add(created);
      }
      await switchVehicle(created);
      TelemetryService.updateVehicleCount(_vehicles.length);
      TelemetryService.logEvent(
        'vehicle_added',
        {'total_vehicles': _vehicles.length},
      );
      return true;
    }
    return false;
  }

  Future<bool> renameActiveVehicle(String newName) async {
    final clean = newName.trim();
    if (_activeVehicle == null || clean.isEmpty) return false;

    final oldName = _activeVehicle!.name;
    final vehicleId = _activeVehicle!.id.isNotEmpty ? _activeVehicle!.id : 'local_primary';

    // Update in Supabase / Cache service
    await SupabaseService.renameVehicle(vehicleId, clean);
    await CacheService.migrateVehicleCustomization(oldName, clean);

    // Update in-memory state & save full vehicle list cache
    final idx = _vehicles.indexWhere((v) => v.id == vehicleId || v.name == oldName);
    final updated = _activeVehicle!.copyWith(name: clean);
    if (idx != -1) {
      _vehicles[idx] = updated;
    } else {
      _vehicles.add(updated);
    }
    _activeVehicle = updated;
    await CacheService.setActiveVehicle(clean);
    await CacheService.saveCachedVehicles(_vehicles);
    notifyListeners();
    return true;
  }

  Future<void> updateCustomization({String? iconKey, String? colorKey}) async {
    if (_activeVehicle == null) return;
    if (iconKey != null) {
      await CacheService.setVehicleIcon(_activeVehicle!.name, iconKey);
      _activeVehicle = _activeVehicle!.copyWith(iconKey: iconKey);
    }
    if (colorKey != null) {
      await CacheService.setVehicleColor(_activeVehicle!.name, colorKey);
      _activeVehicle = _activeVehicle!.copyWith(colorKey: colorKey);
    }
    final idx = _vehicles.indexWhere((v) => v.id == _activeVehicle!.id);
    if (idx != -1) {
      _vehicles[idx] = _activeVehicle!;
    }
    await CacheService.saveCachedVehicles(_vehicles);
    notifyListeners();
  }

  Future<bool> deleteVehicle(Vehicle v) async {
    if (_vehicles.length <= 1) return false; // Safeguard: keep at least 1 vehicle

    final ok = await SupabaseService.deleteVehicle(v.id);
    if (ok) {
      _vehicles.removeWhere((x) => x.id == v.id);
      if (_activeVehicle?.id == v.id) {
        await switchVehicle(_vehicles.first);
      } else {
        notifyListeners();
      }
      TelemetryService.updateVehicleCount(_vehicles.length);
      return true;
    }
    return false;
  }

  /// Saves per-vehicle Pollution Certificate (PUC) expiry date and renewal cycle.
  Future<bool> updateVehiclePuc({
    String? vehicleId,
    String? pucExpiryDate,
    required int pucRenewalMonths,
  }) async {
    final targetId = (vehicleId != null && vehicleId.isNotEmpty)
        ? vehicleId
        : (_activeVehicle?.id ?? '');
    if (targetId.isEmpty) return false;

    final cleanExpiry = (pucExpiryDate != null && pucExpiryDate.trim().isNotEmpty)
        ? pucExpiryDate.trim()
        : null;
    final safeMonths = pucRenewalMonths > 0 ? pucRenewalMonths : 6;

    final ok = await SupabaseService.updateVehiclePuc(
      targetId,
      pucExpiryDate: cleanExpiry,
      pucRenewalMonths: safeMonths,
    );
    if (!ok) return false;

    Vehicle? updatedVehicle;
    _vehicles = _vehicles.map((v) {
      if (v.id == targetId) {
        updatedVehicle = v.copyWith(
          pucExpiryDate: cleanExpiry,
          clearPucExpiryDate: cleanExpiry == null,
          pucRenewalMonths: safeMonths,
        );
        return updatedVehicle!;
      }
      return v;
    }).toList();

    if (_activeVehicle?.id == targetId && updatedVehicle != null) {
      _activeVehicle = updatedVehicle;
    }
    await CacheService.saveCachedVehicles(_vehicles);

    if (updatedVehicle != null) {
      await NotificationService.evaluatePucForVehicle(updatedVehicle!);
    }
    TelemetryService.logEvent('puc_updated');
    notifyListeners();
    return true;
  }

  /// Calculates next PUC expiry from current expiry (if valid) or today, and saves it.
  Future<bool> renewVehiclePucToday({
    String? vehicleId,
    int? renewalMonths,
    DateTime? now,
  }) async {
    final targetId = (vehicleId != null && vehicleId.isNotEmpty)
        ? vehicleId
        : (_activeVehicle?.id ?? '');
    Vehicle? target;
    for (final v in _vehicles) {
      if (v.id == targetId) {
        target = v;
        break;
      }
    }
    target ??= _activeVehicle;
    if (target == null) return false;

    final safeMonths = renewalMonths ?? target.pucRenewalMonths;
    final nextExpiry = target.computeNextPucExpiry(
      now: now,
      overrideMonths: safeMonths,
    );
    final formatted =
        '${nextExpiry.year.toString().padLeft(4, '0')}-${nextExpiry.month.toString().padLeft(2, '0')}-${nextExpiry.day.toString().padLeft(2, '0')}';

    return updateVehiclePuc(
      vehicleId: target.id,
      pucExpiryDate: formatted,
      pucRenewalMonths: safeMonths,
    );
  }

  /// Saves per-vehicle Fitness Certificate (FC) validity window and optional renewal interval.
  Future<bool> updateVehicleFc({
    String? vehicleId,
    String? fcValidFrom,
    String? fcValidTo,
    int? fcRenewalMonths,
  }) async {
    final targetId = (vehicleId != null && vehicleId.isNotEmpty)
        ? vehicleId
        : (_activeVehicle?.id ?? '');
    if (targetId.isEmpty) return false;

    final cleanFrom = (fcValidFrom != null && fcValidFrom.trim().isNotEmpty)
        ? fcValidFrom.trim()
        : null;
    final cleanTo = (fcValidTo != null && fcValidTo.trim().isNotEmpty)
        ? fcValidTo.trim()
        : null;
    final safeMonths =
        (fcRenewalMonths != null && fcRenewalMonths > 0) ? fcRenewalMonths : null;

    final ok = await SupabaseService.updateVehicleFc(
      targetId,
      fcValidFrom: cleanFrom,
      fcValidTo: cleanTo,
      fcRenewalMonths: safeMonths,
    );
    if (!ok) return false;

    Vehicle? updatedVehicle;
    _vehicles = _vehicles.map((v) {
      if (v.id == targetId) {
        updatedVehicle = v.copyWith(
          fcValidFrom: cleanFrom,
          clearFcValidFrom: cleanFrom == null,
          fcValidTo: cleanTo,
          clearFcValidTo: cleanTo == null,
          fcRenewalMonths: safeMonths,
          clearFcRenewalMonths: safeMonths == null,
        );
        return updatedVehicle!;
      }
      return v;
    }).toList();

    if (_activeVehicle?.id == targetId && updatedVehicle != null) {
      _activeVehicle = updatedVehicle;
    }
    await CacheService.saveCachedVehicles(_vehicles);

    if (updatedVehicle != null) {
      await NotificationService.evaluateFcForVehicle(updatedVehicle!);
    }
    TelemetryService.logEvent('fc_updated');
    notifyListeners();
    return true;
  }

  /// Renews FC validity ending [renewalMonths] after current [fcValidTo] or today.
  Future<bool> renewVehicleFcToday({
    String? vehicleId,
    int? renewalMonths,
    DateTime? now,
  }) async {
    final targetId = (vehicleId != null && vehicleId.isNotEmpty)
        ? vehicleId
        : (_activeVehicle?.id ?? '');
    Vehicle? target;
    for (final v in _vehicles) {
      if (v.id == targetId) {
        target = v;
        break;
      }
    }
    target ??= _activeVehicle;
    if (target == null) return false;

    final safeMonths = renewalMonths ?? target.fcRenewalMonths;
    if (safeMonths == null || safeMonths <= 0) return false;

    final nextExpiry = target.computeNextFcExpiry(
      now: now,
      overrideMonths: safeMonths,
    );
    final ref = now ?? DateTime.now();
    final todayStr =
        '${ref.year.toString().padLeft(4, '0')}-${ref.month.toString().padLeft(2, '0')}-${ref.day.toString().padLeft(2, '0')}';
    final formattedEnd =
        '${nextExpiry.year.toString().padLeft(4, '0')}-${nextExpiry.month.toString().padLeft(2, '0')}-${nextExpiry.day.toString().padLeft(2, '0')}';

    return updateVehicleFc(
      vehicleId: target.id,
      fcValidFrom: target.fcValidFrom ?? todayStr,
      fcValidTo: formattedEnd,
      fcRenewalMonths: safeMonths,
    );
  }

  /// Saves per-vehicle Commercial Road Tax validity window (or clears when null).
  Future<bool> updateVehicleRoadTax({
    String? vehicleId,
    String? roadTaxValidFrom,
    String? roadTaxValidTo,
  }) async {
    final targetId = (vehicleId != null && vehicleId.isNotEmpty)
        ? vehicleId
        : (_activeVehicle?.id ?? '');
    if (targetId.isEmpty) return false;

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

    final ok = await SupabaseService.updateVehicleRoadTax(
      targetId,
      roadTaxValidFrom: cleanFrom,
      roadTaxValidTo: cleanTo,
    );
    if (!ok) return false;

    Vehicle? updatedVehicle;
    _vehicles = _vehicles.map((v) {
      if (v.id == targetId) {
        updatedVehicle = v.copyWith(
          roadTaxValidFrom: cleanFrom,
          clearRoadTaxValidFrom: cleanFrom == null,
          roadTaxValidTo: cleanTo,
          clearRoadTaxValidTo: cleanTo == null,
        );
        return updatedVehicle!;
      }
      return v;
    }).toList();

    if (_activeVehicle?.id == targetId && updatedVehicle != null) {
      _activeVehicle = updatedVehicle;
    }
    await CacheService.saveCachedVehicles(_vehicles);

    if (updatedVehicle != null) {
      await NotificationService.evaluateRoadTaxForVehicle(updatedVehicle!);
    }
    TelemetryService.logEvent(
      'road_tax_updated',
      {'has_dates': cleanTo != null},
    );
    notifyListeners();
    return true;
  }

  /// Persists whether a vehicle is commercial (enabling Road Tax & Permits in Utilities).
  Future<bool> setActiveVehicleCommercial(
    bool isCommercial, {
    String? vehicleId,
  }) async {
    final targetId = (vehicleId != null && vehicleId.isNotEmpty)
        ? vehicleId
        : (_activeVehicle?.id ?? '');
    if (targetId.isEmpty) return false;

    final ok = await SupabaseService.updateVehicleCommercial(
      targetId,
      isCommercial,
    );
    if (!ok) return false;

    Vehicle? updatedVehicle;
    _vehicles = _vehicles.map((v) {
      if (v.id == targetId) {
        updatedVehicle = v.copyWith(isCommercial: isCommercial);
        return updatedVehicle!;
      }
      return v;
    }).toList();

    if (_activeVehicle?.id == targetId && updatedVehicle != null) {
      _activeVehicle = updatedVehicle;
    }
    await CacheService.saveCachedVehicles(_vehicles);
    notifyListeners();
    return true;
  }

  // ── Vehicle Insurance Policies CRUD (F11) ──

  Future<bool> addVehicleInsurance({
    required String insuranceName,
    required String validFrom,
    required String validTo,
  }) async {
    if (_activeVehicle == null) return false;
    final cleanName = insuranceName.trim();
    if (cleanName.isEmpty) return false;
    final vehicleId =
        _activeVehicle!.id.isNotEmpty ? _activeVehicle!.id : 'local_primary';

    final entry = VehicleInsurance(
      id: '',
      userId: SupabaseService.userId,
      vehicleId: vehicleId,
      insuranceName: cleanName,
      validFrom: validFrom.trim(),
      validTo: validTo.trim(),
    );
    final created = await SupabaseService.addVehicleInsurance(entry);
    if (created != null) {
      final fresh = await SupabaseService.getVehicleInsurances(vehicleId);
      _insurances = _sortInsurances(fresh);
      await NotificationService.evaluateInsuranceForVehicle(
          _activeVehicle!, _insurances);
      TelemetryService.logEvent('insurance_added');
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<bool> updateVehicleInsurance(
      String id, Map<String, dynamic> data) async {
    if (_activeVehicle == null) return false;
    final vehicleId =
        _activeVehicle!.id.isNotEmpty ? _activeVehicle!.id : 'local_primary';
    final ok =
        await SupabaseService.updateVehicleInsurance(id, vehicleId, data);
    if (ok) {
      final fresh = await SupabaseService.getVehicleInsurances(vehicleId);
      _insurances = _sortInsurances(fresh);
      await NotificationService.evaluateInsuranceForVehicle(
          _activeVehicle!, _insurances);
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<bool> deleteVehicleInsurance(String id) async {
    if (_activeVehicle == null) return false;
    final vehicleId =
        _activeVehicle!.id.isNotEmpty ? _activeVehicle!.id : 'local_primary';
    final ok = await SupabaseService.deleteVehicleInsurance(id, vehicleId);
    if (ok) {
      _insurances.removeWhere((p) => p.id == id);
      await CacheService.saveCachedInsurances(vehicleId, _insurances);
      await NotificationService.evaluateInsuranceForVehicle(
          _activeVehicle!, _insurances);
      notifyListeners();
      return true;
    }
    return false;
  }

  // ── Commercial Vehicle Permits CRUD (M11 FEAT-02) ──

  Future<bool> addVehiclePermit({
    required String permitFor,
    required String validFrom,
    required String validTo,
  }) async {
    if (_activeVehicle == null) return false;
    final cleanFor = permitFor.trim();
    final cleanFrom = validFrom.trim().split('T').first;
    final cleanTo = validTo.trim().split('T').first;
    if (cleanFor.isEmpty || cleanFrom.isEmpty || cleanTo.isEmpty) {
      return false;
    }
    final startDt = DateTime.tryParse(cleanFrom);
    final endDt = DateTime.tryParse(cleanTo);
    if (startDt != null && endDt != null && endDt.isBefore(startDt)) {
      return false;
    }

    final vehicleId =
        _activeVehicle!.id.isNotEmpty ? _activeVehicle!.id : 'local_primary';
    final entry = VehiclePermit(
      id: '',
      userId: SupabaseService.userId,
      vehicleId: vehicleId,
      permitFor: cleanFor,
      validFrom: cleanFrom,
      validTo: cleanTo,
    );
    final created = await SupabaseService.addVehiclePermit(entry);
    if (created != null) {
      final fresh = await SupabaseService.getVehiclePermits(vehicleId);
      _permits = _sortPermits(fresh);
      await NotificationService.evaluatePermitsForVehicle(
        _activeVehicle!,
        _permits,
      );
      TelemetryService.logEvent(
        'permit_added',
        {'is_short_permit': created.isShortPermit},
      );
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<bool> updateVehiclePermit(
    String id,
    Map<String, dynamic> data,
  ) async {
    if (_activeVehicle == null) return false;
    final vehicleId =
        _activeVehicle!.id.isNotEmpty ? _activeVehicle!.id : 'local_primary';
    final ok = await SupabaseService.updateVehiclePermit(id, vehicleId, data);
    if (ok) {
      final fresh = await SupabaseService.getVehiclePermits(vehicleId);
      _permits = _sortPermits(fresh);
      await NotificationService.evaluatePermitsForVehicle(
        _activeVehicle!,
        _permits,
      );
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<bool> deleteVehiclePermit(String id) async {
    if (_activeVehicle == null) return false;
    final vehicleId =
        _activeVehicle!.id.isNotEmpty ? _activeVehicle!.id : 'local_primary';
    final ok = await SupabaseService.deleteVehiclePermit(id, vehicleId);
    if (ok) {
      _permits.removeWhere((p) => p.id == id);
      await CacheService.saveCachedPermits(vehicleId, _permits);
      await NotificationService.evaluatePermitsForVehicle(
        _activeVehicle!,
        _permits,
      );
      notifyListeners();
      return true;
    }
    return false;
  }

  // ── User-Scoped Driving Licences CRUD (M10.5 FEAT-01) ──

  Future<void> _loadDrivingLicences() async {
    final fetched = await SupabaseService.getDrivingLicences();
    _drivingLicences = _sortDrivingLicences(fetched);
    await NotificationService.evaluateDrivingLicences(_drivingLicences);
  }

  Future<bool> addDrivingLicence({
    required String licenceNo,
    String? remark,
    required String validFrom,
    required String validTo,
  }) async {
    final cleanNo = licenceNo.trim();
    if (cleanNo.isEmpty) return false;
    final cleanRemark =
        (remark != null && remark.trim().isNotEmpty) ? remark.trim() : null;

    final entry = DrivingLicence(
      id: '',
      userId: SupabaseService.userId,
      licenceNo: cleanNo,
      remark: cleanRemark,
      validFrom: validFrom.trim(),
      validTo: validTo.trim(),
    );
    final created = await SupabaseService.addDrivingLicence(entry);
    if (created != null) {
      final fresh = await SupabaseService.getDrivingLicences();
      _drivingLicences = _sortDrivingLicences(fresh);
      await NotificationService.evaluateDrivingLicences(_drivingLicences);
      TelemetryService.logEvent(
        'driving_licence_added',
        {'total_licences': _drivingLicences.length},
      );
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<bool> updateDrivingLicence(
    String id,
    Map<String, dynamic> data,
  ) async {
    final ok = await SupabaseService.updateDrivingLicence(id, data);
    if (ok) {
      final fresh = await SupabaseService.getDrivingLicences();
      _drivingLicences = _sortDrivingLicences(fresh);
      await NotificationService.evaluateDrivingLicences(_drivingLicences);
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<bool> deleteDrivingLicence(String id) async {
    final ok = await SupabaseService.deleteDrivingLicence(id);
    if (ok) {
      _drivingLicences.removeWhere((d) => d.id == id);
      await CacheService.saveCachedDrivingLicences(_drivingLicences);
      await NotificationService.evaluateDrivingLicences(_drivingLicences);
      notifyListeners();
      return true;
    }
    return false;
  }

  // ── Trips & Trip Items CRUD (M11 FEAT-03) ──

  Future<bool> startTrip({
    required String tripName,
    required String startLocation,
    required double startOdometer,
    bool isRoundTrip = false,
    DateTime? startedAt,
    List<TripItem> initialItems = const [],
  }) async {
    _lastTripError = null;
    if (_activeVehicle == null) return false;

    final cleanName = tripName.trim();
    final cleanStart = startLocation.trim();
    if (cleanName.isEmpty || cleanStart.isEmpty || startOdometer < 0) {
      _lastTripError = 'Trip name, start location, and valid odometer are required.';
      return false;
    }

    for (final item in initialItems) {
      if (item.isFuel &&
          item.fuelLogId != null &&
          item.fuelLogId!.trim().isNotEmpty) {
        final conflictName = tripNameForFuelLog(item.fuelLogId!.trim());
        if (conflictName != null) {
          _lastTripError = 'This fuel log is already linked to "$conflictName".';
          return false;
        }
      }
      if (item.isService &&
          item.serviceLogId != null &&
          item.serviceLogId!.trim().isNotEmpty) {
        final conflictName = tripNameForServiceLog(item.serviceLogId!.trim());
        if (conflictName != null) {
          _lastTripError =
              'This service log is already linked to "$conflictName".';
          return false;
        }
      }
    }

    final vehicleId =
        _activeVehicle!.id.isNotEmpty ? _activeVehicle!.id : 'local_primary';
    final entry = Trip(
      id: '',
      userId: SupabaseService.userId,
      vehicleId: vehicleId,
      tripName: cleanName,
      startLocation: cleanStart,
      isRoundTrip: isRoundTrip,
      startOdometer: startOdometer,
      status: TripStatus.open,
      startedAt: startedAt ?? DateTime.now(),
    );

    final created = await SupabaseService.createTripWithItems(
      entry,
      items: initialItems,
    );
    if (created == null) {
      _lastTripError = SupabaseService.lastTripError;
      return false;
    }

    _trips = _sortTrips([created, ..._trips.where((t) => t.id != created.id)]);
    await CacheService.saveCachedTrips(vehicleId, _trips);
    TelemetryService.logEvent(
      'trip_started',
      {'is_round_trip': isRoundTrip},
    );
    notifyListeners();
    return true;
  }

  Future<bool> addTripItem({
    required String tripId,
    required TripItemType itemType,
    required String title,
    String? fuelLogId,
    String? serviceLogId,
    String? expenseCategory,
    double amount = 0.0,
  }) async {
    _lastTripError = null;
    if (_activeVehicle == null) return false;
    final target = tripById(tripId);
    if (target == null) return false;

    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty || amount < 0) {
      _lastTripError = 'Valid item title and non-negative amount are required.';
      return false;
    }

    final cleanFuelId =
        itemType == TripItemType.fuel &&
                fuelLogId != null &&
                fuelLogId.trim().isNotEmpty
            ? fuelLogId.trim()
            : null;
    final cleanServiceId =
        itemType == TripItemType.service &&
                serviceLogId != null &&
                serviceLogId.trim().isNotEmpty
            ? serviceLogId.trim()
            : null;

    if (itemType == TripItemType.fuel) {
      if (cleanFuelId == null) {
        _lastTripError = 'Fuel log selection is required.';
        return false;
      }
      final existingTrip = tripNameForFuelLog(cleanFuelId);
      if (existingTrip != null) {
        _lastTripError = 'This fuel log is already linked to "$existingTrip".';
        return false;
      }
    }
    if (itemType == TripItemType.service) {
      if (cleanServiceId == null) {
        _lastTripError = 'Service log selection is required.';
        return false;
      }
      final existingTrip = tripNameForServiceLog(cleanServiceId);
      if (existingTrip != null) {
        _lastTripError =
            'This service log is already linked to "$existingTrip".';
        return false;
      }
    }

    final vehicleId =
        _activeVehicle!.id.isNotEmpty ? _activeVehicle!.id : 'local_primary';
    final normalizedCategory = itemType == TripItemType.expense
        ? (TripItem.normalizeExpenseCategory(expenseCategory) ?? 'Other')
        : null;

    final item = TripItem(
      id: '',
      tripId: tripId,
      userId: SupabaseService.userId,
      itemOrder: target.nextItemOrder,
      itemType: itemType,
      title: cleanTitle,
      fuelLogId: cleanFuelId,
      serviceLogId: cleanServiceId,
      expenseCategory: normalizedCategory,
      amount: amount,
    );

    final created = await SupabaseService.addTripItem(
      item,
      vehicleId: vehicleId,
    );
    if (created == null) {
      _lastTripError = SupabaseService.lastTripError;
      if (_lastTripError != null &&
          _lastTripError!.toLowerCase().contains('already linked')) {
        _trips = _sortTrips(await SupabaseService.getTrips(vehicleId));
        notifyListeners();
      }
      return false;
    }

    var updatedTrip = target.copyWith(
      items: [...target.sortedItems, created],
    );
    if (updatedTrip.endOdometer != null &&
        updatedTrip.endOdometer! > updatedTrip.startOdometer) {
      final recalced = TripCostCalculator.recalculateTrip(
        updatedTrip,
        vehicleFuelLogs: _fuelLogs,
        vehicleServiceLogs: _serviceLogs,
        vehicleSummary: _summary,
      );
      if (recalced.computedUsedFuelCost != updatedTrip.computedUsedFuelCost ||
          recalced.usedFuelIsEstimated != updatedTrip.usedFuelIsEstimated) {
        updatedTrip = recalced;
        await SupabaseService.updateTripDetails(tripId, vehicleId, {
          'computed_used_fuel_cost': recalced.computedUsedFuelCost,
          'used_fuel_is_estimated': recalced.usedFuelIsEstimated,
        });
      }
    }

    _trips = _sortTrips(
      _trips.map((t) => t.id == tripId ? updatedTrip : t).toList(),
    );
    await CacheService.saveCachedTrips(vehicleId, _trips);
    notifyListeners();
    return true;
  }

  Future<bool> addTripLocation({
    required String tripId,
    required String locationName,
  }) {
    return addTripItem(
      tripId: tripId,
      itemType: TripItemType.location,
      title: locationName,
    );
  }

  Future<bool> addFuelLogToTrip({
    required String tripId,
    required FuelLog fuelLog,
  }) {
    final title =
        '${fuelLog.fuelType} • ${fuelLog.litersToFill.toStringAsFixed(2)} L';
    return addTripItem(
      tripId: tripId,
      itemType: TripItemType.fuel,
      title: title,
      fuelLogId: fuelLog.id,
      amount: fuelLog.fuelCost,
    );
  }

  Future<bool> addServiceLogToTrip({
    required String tripId,
    required ServiceLog serviceLog,
  }) {
    final title = (serviceLog.serviceName != null &&
            serviceLog.serviceName!.trim().isNotEmpty)
        ? serviceLog.serviceName!.trim()
        : serviceLog.serviceType;
    return addTripItem(
      tripId: tripId,
      itemType: TripItemType.service,
      title: title,
      serviceLogId: serviceLog.id,
      amount: serviceLog.totalCost,
    );
  }

  Future<bool> addTripExpense({
    required String tripId,
    required String expenseName,
    required String expenseCategory,
    required double amount,
  }) {
    return addTripItem(
      tripId: tripId,
      itemType: TripItemType.expense,
      title: expenseName,
      expenseCategory: expenseCategory,
      amount: amount,
    );
  }

  Future<bool> updateTripItem(
    String tripId,
    String itemId,
    Map<String, dynamic> data,
  ) async {
    _lastTripError = null;
    if (_activeVehicle == null) return false;
    final target = tripById(tripId);
    if (target == null) return false;

    final vehicleId =
        _activeVehicle!.id.isNotEmpty ? _activeVehicle!.id : 'local_primary';
    final ok = await SupabaseService.updateTripItem(
      itemId,
      tripId,
      vehicleId,
      data,
    );
    if (!ok) {
      _lastTripError = SupabaseService.lastTripError;
      return false;
    }

    final refreshed = CacheService.getCachedTrips(vehicleId);
    if (refreshed.isNotEmpty) {
      _trips = _sortTrips(refreshed);
    }
    final latest = tripById(tripId);
    if (latest != null &&
        latest.endOdometer != null &&
        latest.endOdometer! > latest.startOdometer) {
      final recalced = TripCostCalculator.recalculateTrip(
        latest,
        vehicleFuelLogs: _fuelLogs,
        vehicleServiceLogs: _serviceLogs,
        vehicleSummary: _summary,
      );
      if (recalced.computedUsedFuelCost != latest.computedUsedFuelCost ||
          recalced.usedFuelIsEstimated != latest.usedFuelIsEstimated) {
        await SupabaseService.updateTripDetails(tripId, vehicleId, {
          'computed_used_fuel_cost': recalced.computedUsedFuelCost,
          'used_fuel_is_estimated': recalced.usedFuelIsEstimated,
        });
        _trips = _sortTrips(
          _trips.map((t) => t.id == tripId ? recalced : t).toList(),
        );
        await CacheService.saveCachedTrips(vehicleId, _trips);
      }
    }
    notifyListeners();
    return true;
  }

  Future<bool> deleteTripItem(String tripId, String itemId) async {
    _lastTripError = null;
    if (_activeVehicle == null) return false;
    final target = tripById(tripId);
    if (target == null) return false;

    final vehicleId =
        _activeVehicle!.id.isNotEmpty ? _activeVehicle!.id : 'local_primary';
    final ok = await SupabaseService.deleteTripItem(itemId, tripId, vehicleId);
    if (!ok) return false;

    var updatedTrip = target.copyWith(
      items: target.items.where((i) => i.id != itemId).toList(),
    );
    if (updatedTrip.endOdometer != null &&
        updatedTrip.endOdometer! > updatedTrip.startOdometer) {
      final recalced = TripCostCalculator.recalculateTrip(
        updatedTrip,
        vehicleFuelLogs: _fuelLogs,
        vehicleServiceLogs: _serviceLogs,
        vehicleSummary: _summary,
      );
      if (recalced.computedUsedFuelCost != updatedTrip.computedUsedFuelCost ||
          recalced.usedFuelIsEstimated != updatedTrip.usedFuelIsEstimated) {
        updatedTrip = recalced;
        await SupabaseService.updateTripDetails(tripId, vehicleId, {
          'computed_used_fuel_cost': recalced.computedUsedFuelCost,
          'used_fuel_is_estimated': recalced.usedFuelIsEstimated,
        });
      }
    }

    _trips = _sortTrips(
      _trips.map((t) => t.id == tripId ? updatedTrip : t).toList(),
    );
    await CacheService.saveCachedTrips(vehicleId, _trips);
    notifyListeners();
    return true;
  }

  /// Ensures a round trip with at least one destination stop ends at `startLocation`.
  Future<Trip> _ensureRoundTripEndStopIfNeeded(
    Trip trip,
    String vehicleId,
  ) async {
    final cleanStart = trip.startLocation.trim();
    final locItems = trip.locationItems;
    if (!trip.isRoundTrip || cleanStart.isEmpty || locItems.isEmpty) {
      return trip;
    }
    final lastStop = locItems.last.title.trim();
    if (lastStop.toLowerCase() == cleanStart.toLowerCase()) {
      return trip;
    }
    final returnStop = TripItem(
      id: '',
      tripId: trip.id,
      userId: SupabaseService.userId,
      itemOrder: trip.nextItemOrder,
      itemType: TripItemType.location,
      title: cleanStart,
    );
    final created = await SupabaseService.addTripItem(
      returnStop,
      vehicleId: vehicleId,
    );
    if (created == null) {
      return trip;
    }
    return trip.copyWith(items: [...trip.sortedItems, created]);
  }

  Future<bool> closeTrip(
    String tripId, {
    required double endOdometer,
    double? usedFuelCostOverride,
    bool clearUsedFuelCostOverride = false,
    DateTime? endedAt,
  }) async {
    _lastTripError = null;
    if (_activeVehicle == null) return false;
    final target = tripById(tripId);
    if (target == null) return false;
    if (endOdometer < target.startOdometer) {
      _lastTripError = 'End odometer cannot be less than start odometer.';
      return false;
    }
    if (usedFuelCostOverride != null && usedFuelCostOverride < 0) {
      _lastTripError = 'Used fuel cost override cannot be negative.';
      return false;
    }

    final vehicleId =
        _activeVehicle!.id.isNotEmpty ? _activeVehicle!.id : 'local_primary';
    final preparedTarget = await _ensureRoundTripEndStopIfNeeded(
      target,
      vehicleId,
    );
    final breakdown = TripCostCalculator.calculate(
      trip: preparedTarget,
      vehicleFuelLogs: _fuelLogs,
      vehicleServiceLogs: _serviceLogs,
      vehicleSummary: _summary,
      endOdometerOverride: endOdometer,
      usedFuelCostOverride: usedFuelCostOverride,
      clearUsedFuelCostOverride: clearUsedFuelCostOverride,
    );

    final closed = await SupabaseService.closeTrip(
      tripId,
      vehicleId,
      endOdometer: endOdometer,
      computedUsedFuelCost: breakdown.usedFuelCost,
      usedFuelIsEstimated: breakdown.computedIsEstimated,
      usedFuelCostOverride: usedFuelCostOverride,
      clearUsedFuelCostOverride: clearUsedFuelCostOverride,
      endedAt: endedAt,
    );
    if (closed == null) {
      _lastTripError = SupabaseService.lastTripError;
      return false;
    }

    _trips = _sortTrips(
      _trips.map((t) => t.id == tripId ? closed : t).toList(),
    );
    await CacheService.saveCachedTrips(vehicleId, _trips);
    TelemetryService.logEvent('trip_closed', {
      'items_count': closed.items.length,
      'has_service': closed.serviceItems.isNotEmpty,
      'has_expenses': closed.expenseItems.isNotEmpty,
    });
    notifyListeners();
    return true;
  }

  Future<bool> reopenTrip(
    String tripId, {
    bool clearEndOdometer = false,
  }) async {
    _lastTripError = null;
    if (_activeVehicle == null) return false;
    final target = tripById(tripId);
    if (target == null) return false;

    final vehicleId =
        _activeVehicle!.id.isNotEmpty ? _activeVehicle!.id : 'local_primary';
    final reopened = await SupabaseService.reopenTrip(
      tripId,
      vehicleId,
      clearEndOdometer: clearEndOdometer,
    );
    if (reopened == null) {
      _lastTripError = SupabaseService.lastTripError;
      return false;
    }

    _trips = _sortTrips(
      _trips.map((t) => t.id == tripId ? reopened : t).toList(),
    );
    await CacheService.saveCachedTrips(vehicleId, _trips);
    notifyListeners();
    return true;
  }

  Future<bool> updateTripDetails(
    String tripId, {
    String? tripName,
    String? startLocation,
    bool? isRoundTrip,
    double? startOdometer,
    double? endOdometer,
    bool clearEndOdometer = false,
    double? usedFuelCostOverride,
    bool clearUsedFuelCostOverride = false,
    DateTime? startedAt,
  }) async {
    _lastTripError = null;
    if (_activeVehicle == null) return false;
    final target = tripById(tripId);
    if (target == null) return false;

    final nextName = tripName != null ? tripName.trim() : target.tripName;
    final nextStartLoc =
        startLocation != null ? startLocation.trim() : target.startLocation;
    final nextStartOdo = startOdometer ?? target.startOdometer;
    final nextEndOdo =
        clearEndOdometer ? null : (endOdometer ?? target.endOdometer);
    final nextRoundTrip = isRoundTrip ?? target.isRoundTrip;
    final nextStartedAt = startedAt ?? target.startedAt;

    if (nextName.isEmpty || nextStartLoc.isEmpty || nextStartOdo < 0) {
      _lastTripError = 'Trip name, start location, and valid odometer are required.';
      return false;
    }
    if (nextEndOdo != null && nextEndOdo < nextStartOdo) {
      _lastTripError = 'End odometer cannot be less than start odometer.';
      return false;
    }
    if (usedFuelCostOverride != null && usedFuelCostOverride < 0) {
      _lastTripError = 'Used fuel cost override cannot be negative.';
      return false;
    }

    final previewTrip = target.copyWith(
      tripName: nextName,
      startLocation: nextStartLoc,
      isRoundTrip: nextRoundTrip,
      startOdometer: nextStartOdo,
      endOdometer: nextEndOdo,
      clearEndOdometer: nextEndOdo == null,
      usedFuelCostOverride: usedFuelCostOverride,
      clearUsedFuelCostOverride:
          clearUsedFuelCostOverride && usedFuelCostOverride == null,
      startedAt: nextStartedAt,
    );

    final double? nextComputedFuel;
    final bool nextIsEstimated;
    if (nextEndOdo != null && nextEndOdo > nextStartOdo) {
      final breakdown = TripCostCalculator.calculate(
        trip: previewTrip,
        vehicleFuelLogs: _fuelLogs,
        vehicleServiceLogs: _serviceLogs,
        vehicleSummary: _summary,
        endOdometerOverride: nextEndOdo,
        usedFuelCostOverride: usedFuelCostOverride,
        clearUsedFuelCostOverride: clearUsedFuelCostOverride,
      );
      nextComputedFuel = breakdown.usedFuelCost;
      nextIsEstimated = breakdown.computedIsEstimated;
    } else {
      nextComputedFuel = nextEndOdo == null ? null : 0.0;
      nextIsEstimated = false;
    }

    final payload = <String, dynamic>{
      'trip_name': nextName,
      'start_location': nextStartLoc,
      'is_round_trip': nextRoundTrip,
      'start_odometer': double.parse(nextStartOdo.toStringAsFixed(1)),
      'end_odometer': nextEndOdo != null
          ? double.parse(nextEndOdo.toStringAsFixed(1))
          : null,
      'computed_used_fuel_cost': nextComputedFuel,
      'used_fuel_is_estimated': nextIsEstimated,
    };
    if (startedAt != null) {
      payload['started_at'] = nextStartedAt.toUtc().toIso8601String();
    }
    if (usedFuelCostOverride != null) {
      payload['used_fuel_cost_override'] =
          double.parse(usedFuelCostOverride.toStringAsFixed(2));
    } else if (clearUsedFuelCostOverride) {
      payload['used_fuel_cost_override'] = null;
    }

    final vehicleId =
        _activeVehicle!.id.isNotEmpty ? _activeVehicle!.id : 'local_primary';
    final ok =
        await SupabaseService.updateTripDetails(tripId, vehicleId, payload);
    if (!ok) {
      _lastTripError = SupabaseService.lastTripError;
      return false;
    }

    var updated = previewTrip.copyWith(
      computedUsedFuelCost: nextComputedFuel,
      clearComputedUsedFuelCost: nextComputedFuel == null,
      usedFuelIsEstimated: nextIsEstimated,
      updatedAt: DateTime.now(),
    );
    if (updated.isClosed) {
      updated = await _ensureRoundTripEndStopIfNeeded(updated, vehicleId);
    }
    _trips = _sortTrips(
      _trips.map((t) => t.id == tripId ? updated : t).toList(),
    );
    await CacheService.saveCachedTrips(vehicleId, _trips);
    notifyListeners();
    return true;
  }

  /// Updates equal-split configuration (`splitMode`, `splitCount`,
  /// `splitIncludeFuel`, `splitIncludeService`, and per-expense `splitItemIds`).
  Future<bool> updateTripSplit(
    String tripId, {
    required String splitMode,
    required int splitCount,
    required bool splitIncludeFuel,
    required bool splitIncludeService,
    Set<String>? splitItemIds,
  }) async {
    _lastTripError = null;
    if (_activeVehicle == null) return false;
    final target = tripById(tripId);
    if (target == null) return false;

    final vehicleId =
        _activeVehicle!.id.isNotEmpty ? _activeVehicle!.id : 'local_primary';
    final safeMode = Trip.normalizeSplitMode(splitMode);
    final safeCount = Trip.clampSplitCount(splitCount);

    final ok = await SupabaseService.updateTripSplit(
      tripId,
      vehicleId,
      splitMode: safeMode,
      splitCount: safeCount,
      splitIncludeFuel: splitIncludeFuel,
      splitIncludeService: splitIncludeService,
      splitItemIds: splitItemIds,
    );
    if (!ok) {
      _lastTripError = SupabaseService.lastTripError;
      return false;
    }

    final updatedItems = splitItemIds == null
        ? target.items
        : target.items
            .map(
              (item) => item.copyWith(
                isSplit: item.isExpense && splitItemIds.contains(item.id),
              ),
            )
            .toList();
    final updated = target.copyWith(
      splitMode: safeMode,
      splitCount: safeCount,
      splitIncludeFuel: splitIncludeFuel,
      splitIncludeService: splitIncludeService,
      items: updatedItems,
      updatedAt: DateTime.now(),
    );
    _trips = _sortTrips(
      _trips.map((t) => t.id == tripId ? updated : t).toList(),
    );
    await CacheService.saveCachedTrips(vehicleId, _trips);
    TelemetryService.logEvent('trip_split_updated', {
      'split_mode': safeMode,
      'split_count': safeCount,
    });
    notifyListeners();
    return true;
  }

  Future<bool> deleteTrip(String tripId) async {
    _lastTripError = null;
    if (_activeVehicle == null) return false;
    final vehicleId =
        _activeVehicle!.id.isNotEmpty ? _activeVehicle!.id : 'local_primary';
    final ok = await SupabaseService.deleteTrip(tripId, vehicleId);
    if (!ok) {
      _lastTripError = SupabaseService.lastTripError;
      return false;
    }
    _trips.removeWhere((t) => t.id == tripId);
    await CacheService.saveCachedTrips(vehicleId, _trips);
    notifyListeners();
    return true;
  }

  List<String> get stationSuggestions {
    const defaults = ['IndianOil', 'HPCL', 'BPCL', 'Shell', 'Jio-bp'];
    final seen = <String>{};
    final result = <String>[];
    for (final log in _fuelLogs) {
      final st = log.stationName?.trim();
      if (st != null && st.isNotEmpty && seen.add(st.toLowerCase())) {
        result.add(st);
      }
    }
    for (final d in defaults) {
      if (seen.add(d.toLowerCase())) {
        result.add(d);
      }
    }
    return result;
  }

  Future<bool> addFuelLog({
    required int runId,
    required String date,
    required String fuelType,
    required double fuelCost,
    required double litersToFill,
    required double fromOdometer,
    double fuelDensity = 0.0,
    String fuelFillFlag = 'F',
    String? stationName,
    String? remark,
    String? fuelCardId,
  }) async {
    _lastFuelCardError = null;
    if (_activeVehicle == null) return false;

    final vehicleId = _activeVehicle!.id.isNotEmpty ? _activeVehicle!.id : 'local_primary';

    final double cpl = litersToFill > 0 ? double.parse((fuelCost / litersToFill).toStringAsFixed(2)) : 0.0;
    final cleanStation = (stationName != null && stationName.trim().isNotEmpty) ? stationName.trim() : null;
    final cleanRemark = (remark != null && remark.trim().isNotEmpty) ? remark.trim() : null;
    final cleanCardId = (fuelCardId != null && fuelCardId.trim().isNotEmpty) ? fuelCardId.trim() : null;

    if (cleanCardId != null && wouldExceedFuelCardLimit(cleanCardId, fuelCost)) {
      final card = fuelCardById(cleanCardId);
      if (card != null) {
        _lastFuelCardError = _buildOverLimitMessage(card);
      }
      return false;
    }

    final log = FuelLog(
      id: '',
      userId: SupabaseService.userId,
      vehicleId: vehicleId,
      runId: runId,
      date: date,
      fuelType: fuelType,
      fuelDensity: fuelDensity,
      fuelCost: fuelCost,
      litersToFill: litersToFill,
      costPerLtr: cpl,
      fromOdometer: fromOdometer,
      toOdometer: 0.0,
      distanceTraveled: 0.0,
      fuelConsumed: 0.0,
      calculatedMileage: 0.0,
      costPerKm: 0.0,
      fuelFillFlag: fuelFillFlag,
      stationName: cleanStation,
      remark: cleanRemark,
      fuelCardId: cleanCardId,
    );

    final res = await SupabaseService.addFuelLog(log);
    if (res != null) {
      if (cleanCardId != null) {
        await _adjustFuelCardUsage(cleanCardId, fuelCost);
      }
      await _loadLogsForActiveVehicle();
      TelemetryService.logEvent('fuel_logged', {
        'is_partial': fuelFillFlag != 'F',
        'has_fuel_card': cleanCardId != null,
      });
      return true;
    }
    return false;
  }

  Future<bool> updateFuelLog(String id, Map<String, dynamic> data) async {
    _lastFuelCardError = null;
    final vehicleId = _activeVehicle?.id.isNotEmpty == true ? _activeVehicle!.id : 'local_primary';
    FuelLog? existing;
    for (final l in _fuelLogs) {
      if (l.id == id) {
        existing = l;
        break;
      }
    }

    if (existing != null) {
      final oldCardId = existing.fuelCardId;
      final oldCost = existing.fuelCost;
      final String? newCardId = data.containsKey('fuel_card_id')
          ? (data['fuel_card_id']?.toString().trim().isNotEmpty == true
              ? data['fuel_card_id'].toString().trim()
              : null)
          : oldCardId;
      final double newCost = data['fuel_cost'] != null
          ? (data['fuel_cost'] as num).toDouble()
          : oldCost;

      if (newCardId != null) {
        final double addedSpend =
            oldCardId == newCardId ? (newCost - oldCost) : newCost;
        if (addedSpend > 0.001 &&
            wouldExceedFuelCardLimit(newCardId, addedSpend)) {
          final card = fuelCardById(newCardId);
          if (card != null) {
            _lastFuelCardError = _buildOverLimitMessage(card);
          }
          return false;
        }
      }
    }

    final ok = await SupabaseService.updateFuelLog(id, vehicleId, data);
    if (ok) {
      if (existing != null) {
        final oldCardId = existing.fuelCardId;
        final oldCost = existing.fuelCost;
        final String? newCardId = data.containsKey('fuel_card_id')
            ? (data['fuel_card_id']?.toString().trim().isNotEmpty == true
                ? data['fuel_card_id'].toString().trim()
                : null)
            : oldCardId;
        final double newCost = data['fuel_cost'] != null
            ? (data['fuel_cost'] as num).toDouble()
            : oldCost;

        if (oldCardId == newCardId) {
          if (newCardId != null && (newCost - oldCost).abs() > 0.001) {
            await _adjustFuelCardUsage(newCardId, newCost - oldCost);
          }
        } else {
          if (oldCardId != null) {
            await _adjustFuelCardUsage(oldCardId, -oldCost);
          }
          if (newCardId != null) {
            await _adjustFuelCardUsage(newCardId, newCost);
          }
        }
      }
      await _loadLogsForActiveVehicle();
      return true;
    }
    return false;
  }

  Future<bool> deleteFuelLog(String id) async {
    final vehicleId = _activeVehicle?.id.isNotEmpty == true ? _activeVehicle!.id : 'local_primary';
    FuelLog? existing;
    for (final l in _fuelLogs) {
      if (l.id == id) {
        existing = l;
        break;
      }
    }

    final ok = await SupabaseService.deleteFuelLog(id, vehicleId);
    if (ok) {
      if (existing?.fuelCardId != null) {
        await _adjustFuelCardUsage(existing!.fuelCardId!, -existing.fuelCost);
      }
      await _loadLogsForActiveVehicle();
      return true;
    }
    return false;
  }

  // ── Fuel Cards & Monthly Reset (F9) ──

  Future<void> _loadFuelCardsAndResetIfNeeded() async {
    final fetched = await SupabaseService.getFuelCards();
    final List<FuelCard> resolved = [];
    for (final card in fetched) {
      if (card.needsMonthlyReset()) {
        final now = DateTime.now();
        final resetIso = now.toUtc().toIso8601String();
        await SupabaseService.updateFuelCard(card.id, {
          'limit_used': 0.0,
          'last_reset_at': resetIso,
        });
        resolved.add(card.copyWith(limitUsed: 0.0, lastResetAt: now));
      } else {
        resolved.add(card);
      }
    }
    _fuelCards = resolved;
    await CacheService.saveCachedFuelCards(_fuelCards);
  }

  Future<void> _adjustFuelCardUsage(String? cardId, double delta) async {
    if (cardId == null || cardId.isEmpty || delta.abs() <= 0.001) return;
    final idx = _fuelCards.indexWhere((c) => c.id == cardId);
    if (idx == -1) return;
    final card = _fuelCards[idx];
    final nextUsed = double.parse(
      (card.limitUsed + delta).clamp(0.0, double.infinity).toStringAsFixed(2),
    );
    _fuelCards[idx] = card.copyWith(limitUsed: nextUsed);
    await CacheService.saveCachedFuelCards(_fuelCards);
    await SupabaseService.updateFuelCard(cardId, {'limit_used': nextUsed});
    notifyListeners();
  }

  Future<bool> addFuelCard({
    required String cardName,
    required double cardLimit,
    double limitUsed = 0.0,
    int resetDayOfMonth = 1,
    bool isPrimary = false,
    bool allowOverlimit = false,
  }) async {
    _lastFuelCardError = null;
    final cleanName = cardName.trim();
    if (cleanName.isEmpty || cardLimit < 0) {
      _lastFuelCardError = 'Valid card name and monthly limit are required.';
      return false;
    }

    final shouldBePrimary = _fuelCards.isEmpty ? true : isPrimary;
    final entry = FuelCard(
      id: '',
      userId: SupabaseService.userId,
      cardName: cleanName,
      cardLimit: cardLimit,
      limitUsed: limitUsed.clamp(0.0, double.infinity),
      isPrimary: shouldBePrimary,
      resetDayOfMonth: resetDayOfMonth.clamp(1, 31),
      lastResetAt: DateTime.now(),
      allowOverlimit: allowOverlimit,
    );

    final created = await SupabaseService.addFuelCard(entry);
    if (created != null) {
      await _loadFuelCardsAndResetIfNeeded();
      TelemetryService.logEvent('fuel_card_added');
      notifyListeners();
      return true;
    }
    _lastFuelCardError = 'Failed to save fuel card.';
    return false;
  }

  Future<bool> updateFuelCard(
    String id, {
    required String cardName,
    required double cardLimit,
    required double limitUsed,
    required int resetDayOfMonth,
    required bool isPrimary,
    bool? allowOverlimit,
  }) async {
    _lastFuelCardError = null;
    final cleanName = cardName.trim();
    if (cleanName.isEmpty || cardLimit < 0) {
      _lastFuelCardError = 'Valid card name and monthly limit are required.';
      return false;
    }

    final ok = await SupabaseService.updateFuelCard(id, {
      'card_name': cleanName,
      'card_limit': cardLimit,
      'limit_used': limitUsed.clamp(0.0, double.infinity),
      'reset_day_of_month': resetDayOfMonth.clamp(1, 31),
      if (allowOverlimit != null) 'allow_overlimit': allowOverlimit,
    });
    if (!ok) {
      _lastFuelCardError = 'Failed to update fuel card.';
      return false;
    }

    if (isPrimary) {
      await SupabaseService.setPrimaryFuelCard(id);
    }
    await _loadFuelCardsAndResetIfNeeded();
    notifyListeners();
    return true;
  }

  Future<bool> setFuelCardOverlimit(String id, bool allowOverlimit) async {
    _lastFuelCardError = null;
    final ok = await SupabaseService.updateFuelCard(id, {
      'allow_overlimit': allowOverlimit,
    });
    if (!ok) {
      _lastFuelCardError = 'Failed to update over-limit setting.';
      return false;
    }
    await _loadFuelCardsAndResetIfNeeded();
    notifyListeners();
    return true;
  }

  Future<bool> setPrimaryFuelCard(String id) async {
    final ok = await SupabaseService.setPrimaryFuelCard(id);
    if (ok) {
      _fuelCards = _fuelCards.map((c) => c.copyWith(isPrimary: c.id == id)).toList();
      await CacheService.saveCachedFuelCards(_fuelCards);
      notifyListeners();
    }
    return ok;
  }

  Future<bool> deleteFuelCard(String id) async {
    final wasPrimary = _fuelCards.any((c) => c.id == id && c.isPrimary);
    final ok = await SupabaseService.deleteFuelCard(id);
    if (ok) {
      _fuelCards.removeWhere((c) => c.id == id);
      if (wasPrimary && _fuelCards.isNotEmpty) {
        await setPrimaryFuelCard(_fuelCards.first.id);
      } else {
        await CacheService.saveCachedFuelCards(_fuelCards);
        notifyListeners();
      }
      return true;
    }
    return false;
  }

  // ── Service & Maintenance Logs (F5) ──

  Future<bool> addServiceLog({
    required String serviceDate,
    required double odometer,
    required String serviceType,
    String? serviceName,
    String? serviceCenter,
    required double totalCost,
    double? nextDueKm,
    String? nextDueDate,
    String? notes,
  }) async {
    if (_activeVehicle == null) return false;
    final vehicleId =
        _activeVehicle!.id.isNotEmpty ? _activeVehicle!.id : 'local_primary';

    final entry = ServiceLog(
      id: '',
      userId: SupabaseService.userId,
      vehicleId: vehicleId,
      serviceDate: serviceDate,
      odometer: odometer,
      serviceType: serviceType.trim().isEmpty
          ? ServiceLog.defaultServiceType
          : serviceType.trim(),
      serviceName: serviceName,
      serviceCenter: serviceCenter,
      totalCost: totalCost,
      nextDueKm: nextDueKm,
      nextDueDate: nextDueDate,
      notes: notes,
    );

    final created = await SupabaseService.addServiceLog(entry);
    if (created != null) {
      await _loadLogsForActiveVehicle();
      TelemetryService.logEvent(
        'service_logged',
        {
          'is_custom_type':
              !ServiceLog.commonTypes.contains(entry.serviceType),
        },
      );
      return true;
    }
    return false;
  }

  Future<bool> updateServiceLog(String id, Map<String, dynamic> data) async {
    final vehicleId = _activeVehicle?.id.isNotEmpty == true
        ? _activeVehicle!.id
        : 'local_primary';
    final ok = await SupabaseService.updateServiceLog(id, vehicleId, data);
    if (ok) {
      await _loadLogsForActiveVehicle();
      return true;
    }
    return false;
  }

  Future<bool> deleteServiceLog(String id) async {
    final vehicleId = _activeVehicle?.id.isNotEmpty == true
        ? _activeVehicle!.id
        : 'local_primary';
    final ok = await SupabaseService.deleteServiceLog(id, vehicleId);
    if (ok) {
      await _loadLogsForActiveVehicle();
      return true;
    }
    return false;
  }

  Future<int> importFuelLogsFromCsv(String csvText, {bool replaceExisting = false}) async {
    if (_activeVehicle == null) return 0;
    final vehicleId = _activeVehicle!.id.isNotEmpty ? _activeVehicle!.id : 'local_primary';

    final parsed = CsvService.parseCsv(
      csvText,
      userId: SupabaseService.userId,
      vehicleId: vehicleId,
      startRunId: replaceExisting ? 1 : (_summary.nextSno),
    );

    if (parsed.isEmpty) return 0;

    await SupabaseService.bulkInsertFuelLogs(
      vehicleId,
      parsed,
      replaceExisting: replaceExisting,
    );

    await _loadLogsForActiveVehicle();
    TelemetryService.logEvent(
      'csv_imported',
      {'rows_count': parsed.length},
    );
    return parsed.length;
  }

  String exportFuelLogsToCsv() {
    return CsvService.exportLogsToCsv(_fuelLogs);
  }

  Future<void> _drainInFlightTypeOps() async {
    while (_inFlightTypeOps.isNotEmpty) {
      final batch = List<Future<void>>.from(_inFlightTypeOps);
      _inFlightTypeOps.clear();
      await Future.wait(batch);
    }
  }

  /// Checks whether any cached or loaded fuel log uses [fuelType].
  bool hasFuelTypeHistory(String fuelType) {
    final clean = fuelType.trim().toLowerCase();
    if (clean.isEmpty) return false;
    if (_fuelLogs.any((l) => l.fuelType.trim().toLowerCase() == clean)) {
      return true;
    }
    for (final v in _vehicles) {
      if (CacheService.getCachedLogs(v.id)
          .any((l) => l.fuelType.trim().toLowerCase() == clean)) {
        return true;
      }
    }
    return false;
  }

  /// Checks whether any cached or loaded service log uses [serviceType].
  bool hasServiceTypeHistory(String serviceType) {
    final clean = serviceType.trim().toLowerCase();
    if (clean.isEmpty) return false;
    if (_serviceLogs.any((s) => s.serviceType.trim().toLowerCase() == clean)) {
      return true;
    }
    for (final v in _vehicles) {
      if (CacheService.getCachedServiceLogs(v.id)
          .any((s) => s.serviceType.trim().toLowerCase() == clean)) {
        return true;
      }
    }
    return false;
  }

  /// Synchronizes active fuel types and user-defined colors between Supabase DB, local cache, and vehicle logs.
  ///
  /// Retired/deleted fuel types are never re-inserted from historical [logs] once
  /// active cloud types (or local user customization) already exist.
  Future<void> syncFuelTypesWithCloudAndLogs(List<FuelLog> logs) async {
    final uid = SupabaseService.userId;
    await _drainInFlightTypeOps();

    // Flush any queued offline/race deletes before reading cloud list.
    final pendingDeletes = CacheService.getPendingFuelTypeDeletes(uid);
    final Set<String> remainingPendingLower = {};
    for (final pending in pendingDeletes) {
      final deleted = await SupabaseService.deleteCloudFuelType(pending);
      if (deleted) {
        await CacheService.removePendingFuelTypeDelete(pending, uid);
      } else {
        remainingPendingLower.add(pending.toLowerCase().trim());
      }
    }

    final bool hadSavedLocal = CacheService.hasCachedFuelTypes(uid);

    // 1. Fetch from cloud database (Supabase fuel_types table; null when offline/guest)
    var cloudTypes = await SupabaseService.getCloudFuelTypes();

    // Check if cloud entries are the legacy trigger defaults:
    // (In earlier Supabase setup, trigger on_auth_user_created automatically inserted XP95, XP100, Unleaded, Power)
    if (cloudTypes != null && logs.isEmpty) {
      final legacyTriggerNames = {'xp95', 'xp100', 'unleaded', 'power'};
      final cloudNamesLower =
          cloudTypes.map((c) => c['name']!.toLowerCase().trim()).toSet();
      final bool isLegacyTriggerDefault =
          (cloudNamesLower.length == 4 &&
              cloudNamesLower.containsAll(legacyTriggerNames)) ||
          (cloudNamesLower.contains('unleaded') &&
              cloudNamesLower.contains('power') &&
              cloudNamesLower.length >= 3);

      if (isLegacyTriggerDefault) {
        // Clean legacy trigger fuel types out of the cloud DB for this new user
        for (final item in cloudTypes) {
          await SupabaseService.deleteCloudFuelType(item['name']!);
        }
        cloudTypes = [];
      }
    }

    final List<String> result = [];
    final Set<String> seenLower = {};

    void addUnique(String name) {
      final clean = name.trim();
      final lower = clean.toLowerCase();
      if (clean.isEmpty || remainingPendingLower.contains(lower)) return;
      if (seenLower.add(lower)) {
        result.add(clean);
      }
    }

    String normalizeCanonicalFuel(String raw) {
      final clean = raw.trim();
      final lower = clean.toLowerCase();
      if (lower == 'standard petrol' || lower == 'standard / unleaded') {
        return FuelLog.defaultFuelType;
      }
      return clean;
    }

    if (cloudTypes != null && cloudTypes.isNotEmpty) {
      for (final item in cloudTypes) {
        final rawName = item['name']!;
        final color = item['color']!;
        final name = normalizeCanonicalFuel(rawName);
        if (!remainingPendingLower.contains(name.toLowerCase())) {
          addUnique(name);
          await CacheService.setFuelColorHex(name, color, uid);
        }
      }
    } else if (cloudTypes != null && cloudTypes.isEmpty) {
      // Cloud returned empty rows: seed from logs ONLY for first-time / legacy migration.
      if (hadSavedLocal) {
        for (final c in CacheService.getCachedFuelTypes(uid)) {
          addUnique(normalizeCanonicalFuel(c));
        }
      } else {
        for (final l in logs) {
          final lt = l.fuelType.trim();
          if (lt.isEmpty) continue;
          final name = normalizeCanonicalFuel(lt);
          final lower = name.toLowerCase();
          if (!remainingPendingLower.contains(lower) && seenLower.add(lower)) {
            result.add(name);
            final cHex = CacheService.getFuelColorHex(name, uid);
            await SupabaseService.addCloudFuelType(name, cHex);
            await CacheService.setFuelColorHex(name, cHex, uid);
          }
        }
      }
    } else {
      // Guest or offline (`cloudTypes == null`): respect previously saved active list
      // without resurrecting deleted types from historical logs.
      if (hadSavedLocal) {
        for (final c in CacheService.getCachedFuelTypes(uid)) {
          addUnique(normalizeCanonicalFuel(c));
        }
      } else {
        for (final l in logs) {
          final lt = l.fuelType.trim();
          if (lt.isEmpty) continue;
          addUnique(normalizeCanonicalFuel(lt));
        }
      }
    }

    // For a brand new user with 0 entries, ensure at least ONE default fuel: "Standard / Unleaded"
    if (result.isEmpty) {
      result.add(FuelLog.defaultFuelType);
      await SupabaseService.addCloudFuelType(FuelLog.defaultFuelType, '#FF5252');
      await CacheService.setFuelColorHex(
        FuelLog.defaultFuelType,
        '#FF5252',
        uid,
      );
    }

    _fuelTypes = result;
    await CacheService.saveCachedFuelTypes(_fuelTypes, uid);
    notifyListeners();
  }

  /// Renames [oldName] -> [newName] across cloud `fuel_types`, historical
  /// `fuel_logs` across all vehicles, local cache & colors, active `_fuelLogs`,
  /// and recomputed telemetry summary.
  Future<bool> renameFuelType(String oldName, String newName) async {
    _lastFuelTypeError = null;
    final oldClean = oldName.trim();
    final newClean = newName.trim();
    if (oldClean.isEmpty || newClean.isEmpty) {
      _lastFuelTypeError = 'Fuel type name cannot be empty.';
      return false;
    }
    if (oldClean == newClean) {
      return true;
    }

    final oldLower = oldClean.toLowerCase();
    final newLower = newClean.toLowerCase();
    final duplicate = _fuelTypes.any((existing) {
      final lower = existing.trim().toLowerCase();
      return lower == newLower && lower != oldLower;
    });
    if (duplicate) {
      _lastFuelTypeError = '"$newClean" already exists in fuel types.';
      return false;
    }

    await _drainInFlightTypeOps();
    final uid = SupabaseService.userId;

    final cloudOk =
        await SupabaseService.renameCloudFuelType(oldClean, newClean);
    if (!cloudOk) {
      _lastFuelTypeError =
          'Could not rename "$oldClean". Please check your connection and try again.';
      return false;
    }

    await CacheService.renameFuelTypeInCache(oldClean, newClean, uid);

    final updatedTypes = <String>[];
    final seenLower = <String>{};
    for (final ft in _fuelTypes) {
      final candidate =
          ft.trim().toLowerCase() == oldLower ? newClean : ft.trim();
      if (candidate.isNotEmpty && seenLower.add(candidate.toLowerCase())) {
        updatedTypes.add(candidate);
      }
    }
    if (!seenLower.contains(newLower)) {
      updatedTypes.add(newClean);
    }
    _fuelTypes = updatedTypes;

    var logsChanged = false;
    _fuelLogs = _fuelLogs.map((log) {
      if (log.fuelType.trim().toLowerCase() == oldLower &&
          log.fuelType != newClean) {
        logsChanged = true;
        return log.copyWith(fuelType: newClean);
      }
      return log;
    }).toList();
    if (logsChanged || _fuelLogs.isNotEmpty) {
      _summary = TelemetryEngine.computeSummary(_fuelLogs);
    }

    TelemetryService.logEvent('fuel_type_renamed');
    notifyListeners();
    return true;
  }

  void addCustomFuelType(String name) {
    final clean = name.trim();
    if (clean.isNotEmpty &&
        !_fuelTypes.any((e) => e.toLowerCase() == clean.toLowerCase())) {
      _fuelTypes.insert(0, clean);
      final uid = SupabaseService.userId;
      final colorHex = CacheService.getFuelColorHex(clean, uid);
      CacheService.saveCachedFuelTypes(_fuelTypes, uid);
      final op = () async {
        await CacheService.removePendingFuelTypeDelete(clean, uid);
        await SupabaseService.addCloudFuelType(clean, colorHex);
      }();
      _inFlightTypeOps.add(op);
      notifyListeners();
    }
  }

  void removeCustomFuelType(String name) {
    if (_fuelTypes.length <= 1) return;
    final cleanTarget = name.trim().toLowerCase();
    final idx = _fuelTypes.indexWhere(
      (existing) => existing.trim().toLowerCase() == cleanTarget,
    );
    if (idx == -1) return;

    final removed = _fuelTypes.removeAt(idx);
    final uid = SupabaseService.userId;
    CacheService.saveCachedFuelTypes(_fuelTypes, uid);
    final op = () async {
      await CacheService.addPendingFuelTypeDelete(removed, uid);
      final ok = await SupabaseService.deleteCloudFuelType(removed);
      if (ok) {
        await CacheService.removePendingFuelTypeDelete(removed, uid);
      }
    }();
    _inFlightTypeOps.add(op);
    notifyListeners();
  }

  Future<void> updateFuelTypeColor(String name, String hexColor) async {
    final uid = SupabaseService.userId;
    await CacheService.setFuelColorHex(name, hexColor, uid);
    await SupabaseService.updateCloudFuelTypeColor(name, hexColor);
    notifyListeners();
  }

  // ── Service Types CRUD & Sync (P7.4 / BUG-02) ──

  Future<void> syncServiceTypesWithCloudAndLogs(List<ServiceLog> logs) async {
    final uid = SupabaseService.userId;
    await _drainInFlightTypeOps();

    final pendingDeletes = CacheService.getPendingServiceTypeDeletes(uid);
    final Set<String> remainingPendingLower = {};
    for (final pending in pendingDeletes) {
      final deleted = await SupabaseService.deleteCloudServiceType(pending);
      if (deleted) {
        await CacheService.removePendingServiceTypeDelete(pending, uid);
      } else {
        remainingPendingLower.add(pending.toLowerCase().trim());
      }
    }

    final bool hadSavedLocal = CacheService.hasCachedServiceTypes(uid);
    final cloudTypes = await SupabaseService.getCloudServiceTypes();

    final List<String> result = [];
    final Set<String> seen = {};

    void addUnique(String raw) {
      final clean = raw.trim();
      final lower = clean.toLowerCase();
      if (clean.isEmpty || remainingPendingLower.contains(lower)) return;
      if (seen.add(lower)) {
        result.add(clean);
      }
    }

    if (cloudTypes != null && cloudTypes.isNotEmpty) {
      for (final item in cloudTypes) {
        addUnique(item);
      }
    } else if (hadSavedLocal) {
      for (final item in CacheService.getCachedServiceTypes(uid)) {
        addUnique(item);
      }
    } else {
      for (final s in logs) {
        final t = s.serviceType.trim();
        final lower = t.toLowerCase();
        if (t.isNotEmpty &&
            !remainingPendingLower.contains(lower) &&
            seen.add(lower)) {
          result.add(t);
          await SupabaseService.addCloudServiceType(t);
        }
      }
    }

    if (result.isEmpty) {
      result.add(ServiceLog.defaultServiceType);
      await SupabaseService.addCloudServiceType(ServiceLog.defaultServiceType);
    }

    _serviceTypes = result;
    await CacheService.saveCachedServiceTypes(_serviceTypes, uid);
    notifyListeners();
  }

  bool addCustomServiceType(String name) {
    final clean = name.trim();
    if (clean.isEmpty) return false;
    final duplicate = _serviceTypes.any(
      (existing) => existing.toLowerCase() == clean.toLowerCase(),
    );
    if (duplicate) return false;

    _serviceTypes.add(clean);
    final uid = SupabaseService.userId;
    CacheService.saveCachedServiceTypes(_serviceTypes, uid);
    final op = () async {
      await CacheService.removePendingServiceTypeDelete(clean, uid);
      await SupabaseService.addCloudServiceType(clean);
    }();
    _inFlightTypeOps.add(op);
    notifyListeners();
    return true;
  }

  bool removeCustomServiceType(String name) {
    if (_serviceTypes.length <= 1) return false;
    final idx = _serviceTypes.indexWhere(
      (existing) => existing.toLowerCase() == name.trim().toLowerCase(),
    );
    if (idx == -1) return false;

    final removed = _serviceTypes.removeAt(idx);
    final uid = SupabaseService.userId;
    CacheService.saveCachedServiceTypes(_serviceTypes, uid);
    final op = () async {
      await CacheService.addPendingServiceTypeDelete(removed, uid);
      final ok = await SupabaseService.deleteCloudServiceType(removed);
      if (ok) {
        await CacheService.removePendingServiceTypeDelete(removed, uid);
      }
    }();
    _inFlightTypeOps.add(op);
    notifyListeners();
    return true;
  }
}
