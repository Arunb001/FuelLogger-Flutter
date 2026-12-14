import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fuel_logger/config/env_dev.dart';
import 'package:fuel_logger/config/version.dart';
import 'package:fuel_logger/models/app_notification.dart';
import 'package:fuel_logger/models/fuel_log.dart';
import 'package:fuel_logger/models/service_log.dart';
import 'package:fuel_logger/models/telemetry_summary.dart';
import 'package:fuel_logger/models/trip.dart';
import 'package:fuel_logger/models/trip_item.dart';
import 'package:fuel_logger/models/vehicle.dart';
import 'package:fuel_logger/models/vehicle_permit.dart';
import 'package:fuel_logger/providers/auth_provider.dart';
import 'package:fuel_logger/providers/garage_provider.dart';
import 'package:fuel_logger/providers/theme_provider.dart';
import 'package:fuel_logger/services/cache_service.dart';
import 'package:fuel_logger/services/notification_service.dart';
import 'package:fuel_logger/services/telemetry_service.dart';
import 'package:fuel_logger/services/trip_cost_calculator.dart';
import 'package:fuel_logger/theme/app_theme.dart';
import 'package:fuel_logger/views/calculations/calculations_view.dart';
import 'package:fuel_logger/views/calculations/trips_insights_body.dart';
import 'package:fuel_logger/views/logs/logs_view.dart';
import 'package:fuel_logger/views/logs/trip_detail_sheet.dart';
import 'package:fuel_logger/views/upload/trips_upload_body.dart';
import 'package:fuel_logger/views/upload/upload_view.dart';
import 'package:fuel_logger/views/utilities/permits_view.dart';
import 'package:fuel_logger/views/utilities/road_tax_view.dart';
import 'package:fuel_logger/views/utilities/utilities_view.dart';
import 'package:fuel_logger/widgets/mode_toggle_bar.dart';

const bool _dumpShots = bool.fromEnvironment('M11_DUMP_SHOTS');
const String _shotsDir =
    r'C:\Users\arunb\.gemini\antigravity\brain\77ae84a7-6f8b-4704-9bdc-ff81cfe6bb2f\scratch\m11_shots';

Widget _wrapM11({
  required GarageProvider garage,
  ThemeMode themeMode = ThemeMode.dark,
  double textScale = 1.0,
  GlobalKey? repaintKey,
  required Widget child,
}) {
  final app = MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,
    darkTheme: AppTheme.darkTheme,
    themeMode: themeMode,
    builder: (context, widget) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: widget!,
    ),
    home: child,
  );
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
      ChangeNotifierProvider<GarageProvider>.value(value: garage),
      ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider()),
    ],
    child: repaintKey != null
        ? RepaintBoundary(key: repaintKey, child: app)
        : app,
  );
}

String _isoDate(DateTime dt) => DateFormat('yyyy-MM-dd').format(dt);

Future<void> _captureShot(
  WidgetTester tester,
  GlobalKey key,
  String fileName,
) async {
  if (!_dumpShots) return;
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final layer = boundary.debugLayer! as OffsetLayer;
    final image = layer.toImageSync(boundary.paintBounds, pixelRatio: 2.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final dir = Directory(_shotsDir);
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    final file = File('${dir.path}${Platform.pathSeparator}$fileName');
    await file.writeAsBytes(byteData!.buffer.asUint8List(), flush: true);
  });
}

String _fakeJwt(String userId) {
  String enc(Map<String, dynamic> m) =>
      base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  final h = enc({'alg': 'HS256', 'typ': 'JWT'});
  final p = enc({
    'sub': userId,
    'exp': 4102444800,
    'role': 'authenticated',
    'aud': 'authenticated',
  });
  return '$h.$p.sig';
}

void main() {
  setUpAll(() {
    EnvDev.init();
  });

  setUp(() async {
    EnvDev.init();
    SharedPreferences.setMockInitialValues({});
    await CacheService.init();
    TelemetryService.resetForTesting();
  });

  group('Milestone 11 — Models & Business Rules (FEAT-02 & FEAT-03)', () {
    test('AppVersion is bumped cleanly to 3.5.1 (36)', () {
      expect(AppVersion.appVersion, '3.5.1');
      expect(AppVersion.buildNumber, 36);
      expect(AppVersion.display, 'Tadren - 3.5.1 (36)');
    });

    test('Vehicle RoadTaxStatus thresholds (notSet, valid, expiringSoon <=30d, expired) & JSON roundtrip', () {
      expect(Vehicle.roadTaxExpiringSoonDays, 30);
      final now = DateTime(2026, 12, 9);

      final notSet = Vehicle(id: 'v1', userId: 'u1', name: 'Bolero Pickup');
      expect(notSet.roadTaxStatus(now), RoadTaxStatus.notSet);
      expect(notSet.roadTaxRemainingDays(now), isNull);

      final valid = notSet.copyWith(
        roadTaxValidFrom: '2026-01-01',
        roadTaxValidTo: '2027-01-09',
      );
      expect(valid.roadTaxRemainingDays(now), 31);
      expect(valid.roadTaxStatus(now), RoadTaxStatus.valid);

      final boundary30 = notSet.copyWith(
        roadTaxValidFrom: '2026-01-01',
        roadTaxValidTo: '2027-01-08',
      );
      expect(boundary30.roadTaxRemainingDays(now), 30);
      expect(boundary30.roadTaxStatus(now), RoadTaxStatus.expiringSoon);

      final today = notSet.copyWith(roadTaxValidTo: '2026-12-09');
      expect(today.roadTaxRemainingDays(now), 0);
      expect(today.roadTaxStatus(now), RoadTaxStatus.expiringSoon);

      final expired = notSet.copyWith(roadTaxValidTo: '2026-12-04');
      expect(expired.roadTaxRemainingDays(now), -5);
      expect(expired.roadTaxStatus(now), RoadTaxStatus.expired);

      final parsed = Vehicle.fromJson({
        ...valid.toJson(),
        'road_tax_valid_from': '2026-01-01T00:00:00Z',
        'road_tax_valid_to': '2027-01-09T00:00:00Z',
      });
      expect(parsed.roadTaxValidFrom, '2026-01-01');
      expect(parsed.roadTaxValidTo, '2027-01-09');

      final cleared = parsed.copyWith(
        clearRoadTaxValidFrom: true,
        clearRoadTaxValidTo: true,
      );
      expect(cleared.roadTaxStatus(now), RoadTaxStatus.notSet);
      expect(cleared.roadTaxValidFrom, isNull);
    });

    test('VehiclePermit dynamic alert threshold (<15d -> 5d vs >=15d -> 15d) & status lifecycle', () {
      expect(VehiclePermit.shortPermitThresholdDays, 15);
      expect(VehiclePermit.shortPermitAlertDays, 5);
      expect(VehiclePermit.standardPermitAlertDays, 15);
      expect(VehiclePermit.commonPermitTypes, [
        'National Permit',
        'State Permit',
        'Temporary Trip Permit',
      ]);

      // 7-day temporary trip permit: alert threshold MUST be 5 days (not 15d false alarm on day 1).
      const short7d = VehiclePermit(
        id: 'p1',
        userId: 'u1',
        vehicleId: 'v1',
        permitFor: 'Temporary Trip Permit',
        validFrom: '2026-12-01',
        validTo: '2026-12-07',
      );
      expect(short7d.validityDays, 7);
      expect(short7d.isShortPermit, isTrue);
      expect(short7d.alertThresholdDays, 5);
      expect(short7d.status(DateTime(2026, 11, 29)), VehiclePermitStatus.upcoming);
      expect(short7d.status(DateTime(2026, 12, 1)), VehiclePermitStatus.active);
      expect(short7d.remainingDays(DateTime(2026, 12, 1)), 6);
      expect(short7d.status(DateTime(2026, 12, 2)), VehiclePermitStatus.expiringSoon);
      expect(short7d.remainingDays(DateTime(2026, 12, 2)), 5);
      expect(short7d.status(DateTime(2026, 12, 7)), VehiclePermitStatus.expiringSoon);
      expect(short7d.status(DateTime(2026, 12, 8)), VehiclePermitStatus.expired);
      expect(short7d.remainingDays(DateTime(2026, 12, 8)), -1);

      // Exact boundary: 14 days -> short (5d), 15 days -> standard (15d).
      const p14 = VehiclePermit(
        id: 'p14',
        userId: 'u1',
        vehicleId: 'v1',
        permitFor: 'Temporary Trip Permit',
        validFrom: '2026-12-01',
        validTo: '2026-12-14',
      );
      const p15 = VehiclePermit(
        id: 'p15',
        userId: 'u1',
        vehicleId: 'v1',
        permitFor: 'State Permit',
        validFrom: '2026-12-01',
        validTo: '2026-12-15',
      );
      expect(p14.validityDays, 14);
      expect(p14.isShortPermit, isTrue);
      expect(p14.alertThresholdDays, 5);
      expect(p14.status(DateTime(2026, 12, 3)), VehiclePermitStatus.active); // 11d left > 5d
      expect(p14.status(DateTime(2026, 12, 9)), VehiclePermitStatus.expiringSoon); // 5d left

      expect(p15.validityDays, 15);
      expect(p15.isShortPermit, isFalse);
      expect(p15.alertThresholdDays, 15);
      expect(p15.status(DateTime(2026, 12, 1)), VehiclePermitStatus.expiringSoon); // 14d <= 15d

      // Long standard annual permit
      const annual = VehiclePermit(
        id: 'p_ann',
        userId: 'u1',
        vehicleId: 'v1',
        permitFor: 'National Permit',
        validFrom: '2026-01-01',
        validTo: '2026-12-31',
      );
      expect(annual.isShortPermit, isFalse);
      expect(annual.alertThresholdDays, 15);
      expect(annual.status(DateTime(2026, 12, 15)), VehiclePermitStatus.active); // 16d
      expect(annual.status(DateTime(2026, 12, 16)), VehiclePermitStatus.expiringSoon); // 15d

      final insertJson = annual.toInsertJson();
      expect(insertJson.containsKey('id'), isFalse);
      expect(VehiclePermit.fromJson(annual.toJson()).permitFor, 'National Permit');
    });

    test('Trip & TripItem round-trip routeLabel, expense categories & JSON serialization', () {
      expect(TripItem.expenseCategories, [
        'Parking',
        'Food',
        'Stay',
        'Toll',
        'Other',
      ]);
      expect(TripItem.normalizeExpenseCategory('toll'), 'Toll');
      expect(TripItem.normalizeExpenseCategory('custom'), 'Other');

      final trip = Trip(
        id: 't1',
        userId: 'u1',
        vehicleId: 'v1',
        tripName: 'Mysuru Run',
        startLocation: 'Bengaluru',
        isRoundTrip: true,
        startOdometer: 1000,
        endOdometer: 1320,
        status: TripStatus.closed,
        computedUsedFuelCost: 800,
        startedAt: DateTime(2026, 12, 8, 9),
        items: const [
          TripItem(
            id: 'i2',
            tripId: 't1',
            userId: 'u1',
            itemOrder: 1,
            itemType: TripItemType.location,
            title: 'Bengaluru',
          ),
          TripItem(
            id: 'i1',
            tripId: 't1',
            userId: 'u1',
            itemOrder: 0,
            itemType: TripItemType.location,
            title: 'Mysuru',
          ),
        ],
      );
      expect(trip.routeStops, ['Bengaluru', 'Mysuru', 'Bengaluru']);
      expect(trip.routeLabel, 'Bengaluru → Mysuru → Bengaluru');
      expect(trip.distanceKm, 320.0);
      expect(trip.nextItemOrder, 2);

      expect(trip.toDbJson().containsKey('items'), isFalse);
      final roundtrip = Trip.fromJson(trip.toJson());
      expect(roundtrip.items.length, 2);
      expect(roundtrip.routeLabel, 'Bengaluru → Mysuru → Bengaluru');
    });

    test('TripCostCalculator: closed-run overlap excludes unused tank remainder, weighted multi-run, open fallback & manual override', () {
      // Fuel run 1: 1000 -> 1400 (400 km), f1 cost=₹1000/10L (₹100/L), closed by f2 (10L @1400) => 40 km/L, ₹2.50/km
      // Fuel run 2: 1400 -> 1700 (300 km), f2 cost=₹1200/10L (₹120/L), closed by f3 (10L @1700) => 30 km/L, ₹4.00/km
      // Fuel run 3: 1700 -> open, f3 cost=₹1100/10L (₹110/L), avg mileage across closed runs = (40+30)/2 = 35 km/L => est ₹3.1428/km
      final fuelLogs = [
        FuelLog(
          id: 'f1',
          userId: 'u1',
          vehicleId: 'v1',
          runId: 1,
          date: '2026-12-01',
          fuelType: 'Standard petrol',
          fuelCost: 1000,
          litersToFill: 10,
          fromOdometer: 1000,
          fuelFillFlag: 'F',
        ),
        FuelLog(
          id: 'f2',
          userId: 'u1',
          vehicleId: 'v1',
          runId: 2,
          date: '2026-12-03',
          fuelType: 'Standard petrol',
          fuelCost: 1200,
          litersToFill: 10,
          fromOdometer: 1400,
          fuelFillFlag: 'F',
        ),
        FuelLog(
          id: 'f3',
          userId: 'u1',
          vehicleId: 'v1',
          runId: 3,
          date: '2026-12-06',
          fuelType: 'Standard petrol',
          fuelCost: 1100,
          litersToFill: 10,
          fromOdometer: 1700,
          fuelFillFlag: 'F',
        ),
      ];
      const serviceLogs = [
        ServiceLog(
          id: 's1',
          userId: 'u1',
          vehicleId: 'v1',
          serviceDate: '2026-12-04',
          odometer: 1450,
          serviceType: 'Chain Lube',
          totalCost: 1500,
        ),
      ];

      // 1. Single closed-run overlap: [1050, 1250] = 200 km inside f1 [1000, 1400] (₹2.50/km).
      // Linked pump spend is ₹1000, but unused tank remainder (200 km = ₹500) is excluded!
      final singleTrip = Trip(
        id: 't_single',
        userId: 'u1',
        vehicleId: 'v1',
        tripName: 'Half Tank Run',
        startLocation: 'Bengaluru',
        startOdometer: 1050,
        endOdometer: 1250,
        status: TripStatus.closed,
        startedAt: DateTime(2026, 12, 2),
        items: const [
          TripItem(
            id: 'ti1',
            tripId: 't_single',
            userId: 'u1',
            itemOrder: 0,
            itemType: TripItemType.fuel,
            title: 'Standard petrol • 10.00 L',
            fuelLogId: 'f1',
            amount: 1000,
          ),
        ],
      );
      final singleBd = TripCostCalculator.calculate(
        trip: singleTrip,
        vehicleFuelLogs: fuelLogs,
        vehicleServiceLogs: serviceLogs,
      );
      expect(singleBd.tripDistanceKm, 200.0);
      expect(singleBd.linkedFuelPumpSpend, 1000.0);
      expect(singleBd.usedFuelCost, 500.0);
      expect(singleBd.effectiveUsedFuelCost, 500.0);
      expect(singleBd.isEstimated, isFalse);
      expect(singleBd.fuelCostSource, TripFuelCostSource.closedRunExact);
      expect(singleBd.totalTripCost, 500.0);

      // 2. Multi-run weighted overlap: [1200, 1550] = 350 km across f1 (200 km * 2.50 = 500) + f2 (150 km * 4.00 = 600) => 1100.0
      final multiTrip = Trip(
        id: 't_multi',
        userId: 'u1',
        vehicleId: 'v1',
        tripName: 'Cross-Tank Freight',
        startLocation: 'Bengaluru',
        startOdometer: 1200,
        endOdometer: 1550,
        status: TripStatus.closed,
        startedAt: DateTime(2026, 12, 3),
        items: const [
          TripItem(
            id: 'm1',
            tripId: 't_multi',
            userId: 'u1',
            itemOrder: 0,
            itemType: TripItemType.fuel,
            title: 'Fill 1',
            fuelLogId: 'f1',
            amount: 1000,
          ),
          TripItem(
            id: 'm2',
            tripId: 't_multi',
            userId: 'u1',
            itemOrder: 1,
            itemType: TripItemType.fuel,
            title: 'Fill 2',
            fuelLogId: 'f2',
            amount: 1200,
          ),
          TripItem(
            id: 'm3',
            tripId: 't_multi',
            userId: 'u1',
            itemOrder: 2,
            itemType: TripItemType.service,
            title: 'Chain Lube',
            serviceLogId: 's1',
            amount: 1500,
          ),
          TripItem(
            id: 'm4',
            tripId: 't_multi',
            userId: 'u1',
            itemOrder: 3,
            itemType: TripItemType.expense,
            title: 'Highway Stay',
            expenseCategory: 'Stay',
            amount: 2000,
          ),
          TripItem(
            id: 'm5',
            tripId: 't_multi',
            userId: 'u1',
            itemOrder: 4,
            itemType: TripItemType.expense,
            title: 'NICE Toll',
            expenseCategory: 'Toll',
            amount: 150,
          ),
        ],
      );
      final multiBd = TripCostCalculator.calculate(
        trip: multiTrip,
        vehicleFuelLogs: fuelLogs,
        vehicleServiceLogs: serviceLogs,
      );
      expect(multiBd.tripDistanceKm, 350.0);
      expect(multiBd.usedFuelCost, 1100.0);
      expect(multiBd.isEstimated, isFalse);
      expect(multiBd.fuelCostSource, TripFuelCostSource.closedRunExact);
      expect(multiBd.serviceCost, 1500.0);
      expect(multiBd.expensesCost, 2150.0);
      expect(multiBd.linkedFuelPumpSpend, 2200.0);
      // Total = Effective Used Fuel (1100) + Service (1500) + Expenses (2150) = 4750 (pump spend excluded)
      expect(multiBd.totalTripCost, 4750.0);

      // 3. Manual override precedence on top of multiTrip
      final overrideBd = TripCostCalculator.calculate(
        trip: multiTrip,
        vehicleFuelLogs: fuelLogs,
        vehicleServiceLogs: serviceLogs,
        usedFuelCostOverride: 950.0,
      );
      expect(overrideBd.usedFuelCost, 1100.0);
      expect(overrideBd.effectiveUsedFuelCost, 950.0);
      expect(overrideBd.isManualOverride, isTrue);
      expect(overrideBd.isEstimated, isFalse);
      expect(overrideBd.fuelCostSource, TripFuelCostSource.manualOverride);
      expect(overrideBd.totalTripCost, 950.0 + 1500.0 + 2150.0);

      // 4. Priority 2 open/unclosed tank estimated fallback flagged usedFuelIsEstimated == true
      final openTankTrip = Trip(
        id: 't_open_tank',
        userId: 'u1',
        vehicleId: 'v1',
        tripName: 'Open Fill Trip',
        startLocation: 'Hub',
        startOdometer: 1700,
        endOdometer: 1840,
        status: TripStatus.closed,
        startedAt: DateTime(2026, 12, 7),
        items: const [
          TripItem(
            id: 'o1',
            tripId: 't_open_tank',
            userId: 'u1',
            itemOrder: 0,
            itemType: TripItemType.fuel,
            title: 'Fill 3',
            fuelLogId: 'f3',
            amount: 1100,
          ),
        ],
      );
      final openTankBd = TripCostCalculator.calculate(
        trip: openTankTrip,
        vehicleFuelLogs: fuelLogs,
        vehicleServiceLogs: serviceLogs,
      );
      expect(openTankBd.tripDistanceKm, 140.0);
      expect(openTankBd.isEstimated, isTrue);
      expect(openTankBd.computedIsEstimated, isTrue);
      expect(openTankBd.fuelCostSource, TripFuelCostSource.openRunEstimated);
      // 140 km * (₹110/L / 35 km/L) = ₹440.00
      expect(openTankBd.effectiveUsedFuelCost, 440.0);

      // 5. No linked fuel log falls back to vehicle summary average
      final unlinkedTrip = Trip(
        id: 't_unlinked',
        userId: 'u1',
        vehicleId: 'v1',
        tripName: 'Unlinked Trip',
        startLocation: 'Hub',
        startOdometer: 1700,
        endOdometer: 1800,
        status: TripStatus.closed,
        startedAt: DateTime(2026, 12, 7),
      );
      final unlinkedBd = TripCostCalculator.calculate(
        trip: unlinkedTrip,
        vehicleFuelLogs: fuelLogs,
        vehicleSummary: TelemetrySummary(
          avgMileage: 35,
          latestAvgMileage: 30,
          bestMileage: 40,
          lowestMileage: 30,
          totalDistance: 700,
          totalFuelCost: 2200,
          totalLiters: 20,
          latestOdometer: 1700,
          nextSno: 4,
          lastSno: 3,
          isCycleOpen: false,
          byFuelType: {},
        ),
      );
      expect(unlinkedBd.isEstimated, isTrue);
      expect(
        unlinkedBd.fuelCostSource,
        TripFuelCostSource.vehicleSummaryEstimated,
      );
      expect(unlinkedBd.effectiveUsedFuelCost, greaterThan(0));
    });

    test('GarageProvider 1-trip log uniqueness, open-tank auto-recalculation, Road Tax & Permit CRUD + Telemetry', () async {
      final events = <(String, Map<String, Object>)>[];
      TelemetryService.testEventSink = (name, params) => events.add((name, params));

      await CacheService.saveCachedVehicles([
        Vehicle(id: 'local_v1', userId: '', name: 'Ashok Leyland Dost', isActive: true),
      ]);
      await CacheService.saveCachedLogs('local_v1', [
        FuelLog(
          id: 'fuel_open_1',
          userId: '',
          vehicleId: 'local_v1',
          runId: 1,
          date: '2026-12-01',
          fuelType: 'Standard petrol',
          fuelCost: 1000,
          litersToFill: 10,
          fromOdometer: 1000,
          fuelFillFlag: 'F',
        ),
      ]);
      await CacheService.saveCachedServiceLogs('local_v1', [
        const ServiceLog(
          id: 'svc_1',
          userId: '',
          vehicleId: 'local_v1',
          serviceDate: '2026-12-02',
          odometer: 1100,
          serviceType: 'Oil Change',
          totalCost: 900,
        ),
      ]);

      final garage = GarageProvider();

      // Road Tax CRUD validation
      expect(
        await garage.updateVehicleRoadTax(
          roadTaxValidFrom: '2026-12-20',
          roadTaxValidTo: '2026-12-01',
        ),
        isFalse,
      );
      expect(
        await garage.updateVehicleRoadTax(
          roadTaxValidFrom: '2026-01-01',
          roadTaxValidTo: '2027-01-01',
        ),
        isTrue,
      );
      expect(garage.activeVehicle?.roadTaxValidTo, '2027-01-01');

      // Permits CRUD (short vs standard)
      expect(
        await garage.addVehiclePermit(
          permitFor: 'Temporary Trip Permit',
          validFrom: '2026-12-08',
          validTo: '2026-12-14',
        ),
        isTrue,
      );
      expect(garage.permits.length, 1);
      expect(garage.permits.first.isShortPermit, isTrue);

      // Start Trip A, link fuel_open_1 & svc_1, add expense, close trip
      expect(
        await garage.startTrip(
          tripName: 'Chennai Haul',
          startLocation: 'Bengaluru',
          startOdometer: 1050,
          isRoundTrip: true,
        ),
        isTrue,
      );
      final tripAId = garage.openTripForActiveVehicle!.id;
      expect(
        await garage.addTripLocation(tripId: tripAId, locationName: 'Chennai'),
        isTrue,
      );
      expect(
        await garage.addFuelLogToTrip(
          tripId: tripAId,
          fuelLog: garage.fuelLogs.first,
        ),
        isTrue,
      );
      expect(
        await garage.addServiceLogToTrip(
          tripId: tripAId,
          serviceLog: garage.serviceLogs.first,
        ),
        isTrue,
      );
      expect(
        await garage.addTripExpense(
          tripId: tripAId,
          expenseName: 'Fastag Toll',
          expenseCategory: 'Toll',
          amount: 320,
        ),
        isTrue,
      );
      expect(
        await garage.closeTrip(tripAId, endOdometer: 1250),
        isTrue,
      );
      final closedA = garage.tripById(tripAId)!;
      expect(closedA.isClosed, isTrue);
      // fuel_open_1 has no closing full fill yet, so estimated flag must be true
      expect(closedA.usedFuelIsEstimated, isTrue);

      // Start Trip B and attempt to double-link fuel_open_1 & svc_1 => MUST fail & populate lastTripError
      expect(
        await garage.startTrip(
          tripName: 'Coimbatore Haul',
          startLocation: 'Bengaluru',
          startOdometer: 1260,
        ),
        isTrue,
      );
      final tripBId = garage.openTripForActiveVehicle!.id;

      final dupFuelOk = await garage.addFuelLogToTrip(
        tripId: tripBId,
        fuelLog: garage.fuelLogs.first,
      );
      expect(dupFuelOk, isFalse);
      expect(garage.lastTripError, contains('Chennai Haul'));

      final dupSvcOk = await garage.addServiceLogToTrip(
        tripId: tripBId,
        serviceLog: garage.serviceLogs.first,
      );
      expect(dupSvcOk, isFalse);
      expect(garage.lastTripError, contains('Chennai Haul'));

      // Also verify startTrip(initialItems) enforces 1-trip uniqueness
      final dupStartOk = await garage.startTrip(
        tripName: 'Blocked Start',
        startLocation: 'Hub',
        startOdometer: 1300,
        initialItems: [
          TripItem(
            id: '',
            tripId: '',
            userId: '',
            itemOrder: 0,
            itemType: TripItemType.fuel,
            title: 'Dup',
            fuelLogId: garage.fuelLogs.first.id,
          ),
        ],
      );
      expect(dupStartOk, isFalse);
      expect(garage.lastTripError, contains('already linked'));

      // Add closing full fill at 1400 km (10L @ ₹1000) => fuel_open_1 closes (40 km/L, ₹2.50/km)
      // and closed Trip A auto-recalculates from estimated to exact ₹500.00!
      expect(
        await garage.addFuelLog(
          runId: 2,
          date: '2026-12-05',
          fuelType: 'Standard petrol',
          fuelCost: 1000,
          litersToFill: 10,
          fromOdometer: 1400,
          fuelFillFlag: 'F',
        ),
        isTrue,
      );
      final recalculatedA = garage.tripById(tripAId)!;
      expect(recalculatedA.usedFuelIsEstimated, isFalse);
      expect(recalculatedA.computedUsedFuelCost, 500.0);

      // Verify sanitized Telemetry events emitted
      expect(
        events.map((e) => e.$1).toList(),
        containsAll(['road_tax_updated', 'permit_added', 'trip_started', 'trip_closed']),
      );
    });

    test('NotificationService Milestone 11 triggers roadTaxDue (2011/2012) & permitDue (2013/2014)', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      // Guest mode (empty userId) safely no-ops without throwing
      final guestVehicle = Vehicle(
        id: 'local_v1',
        userId: '',
        name: 'Guest Truck',
        roadTaxValidTo: _isoDate(DateTime.now().add(const Duration(days: 5))),
      );
      await NotificationService.evaluateRoadTaxForVehicle(guestVehicle);
      expect(NotificationService.getInboxItems(), isEmpty);

      // Mock flutter_local_notifications channel to inspect OS notification IDs 2011..2014
      const channel = MethodChannel('dexterous.com/flutter/local_notifications');
      final recordedCalls = <(String, dynamic)>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        recordedCalls.add((call.method, call.arguments));
        if (call.method == 'initialize') return true;
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      await Supabase.initialize(
        url: 'https://127.0.0.1',
        anonKey: 'test-anon-key',
        authOptions: const FlutterAuthClientOptions(
          autoRefreshToken: false,
          localStorage: EmptyLocalStorage(),
        ),
      );
      try {
        const testUid = 'm11_notif_user';
        await Supabase.instance.client.auth.setInitialSession(
          jsonEncode({
            'access_token': _fakeJwt(testUid),
            'token_type': 'bearer',
            'expires_in': 99999999,
            'expires_at': 4102444800,
            'refresh_token': 'rt',
            'user': {
              'id': testUid,
              'aud': 'authenticated',
              'role': 'authenticated',
              'email': 'qa@tadren.dev',
              'app_metadata': <String, dynamic>{},
              'user_metadata': <String, dynamic>{},
              'created_at': '2026-01-01T00:00:00Z',
            },
          }),
        );

        final now = DateTime.now();

        // 1. Expiring-soon Road Tax (<= 30d) -> OS id 2011 (_idRoadTaxAlert), inbox AppNotificationType.roadTaxDue
        final rtSoonVehicle = Vehicle(
          id: 'v_rt_1',
          userId: testUid,
          name: 'Tata Ace',
          roadTaxValidFrom: _isoDate(now.subtract(const Duration(days: 340))),
          roadTaxValidTo: _isoDate(now.add(const Duration(days: 12))),
        );
        await NotificationService.evaluateRoadTaxForVehicle(rtSoonVehicle);

        // 2. Valid future Road Tax (> 30d) -> schedules OS id 2012 (_idRoadTaxReminder)
        final rtValidVehicle = Vehicle(
          id: 'v_rt_2',
          userId: testUid,
          name: 'Tata 407',
          roadTaxValidFrom: _isoDate(now.subtract(const Duration(days: 30))),
          roadTaxValidTo: _isoDate(now.add(const Duration(days: 90))),
        );
        await NotificationService.evaluateRoadTaxForVehicle(rtValidVehicle);

        // 3. Expiring-soon Short Permit (<15d span -> <=5d window) -> OS id 2013 (_idPermitAlert), inbox AppNotificationType.permitDue
        final shortExpiringPermit = VehiclePermit(
          id: 'perm_short',
          userId: testUid,
          vehicleId: 'v_rt_1',
          permitFor: 'Temporary Trip Permit',
          validFrom: _isoDate(now.subtract(const Duration(days: 3))),
          validTo: _isoDate(now.add(const Duration(days: 3))),
        );
        await NotificationService.evaluatePermitsForVehicle(
          rtSoonVehicle,
          [shortExpiringPermit],
        );

        // 4. Active Standard Permit (>15d left) -> schedules OS id 2014 (_idPermitReminder)
        final activeStandardPermit = VehiclePermit(
          id: 'perm_std',
          userId: testUid,
          vehicleId: 'v_rt_2',
          permitFor: 'National Permit',
          validFrom: _isoDate(now.subtract(const Duration(days: 10))),
          validTo: _isoDate(now.add(const Duration(days: 60))),
        );
        await NotificationService.evaluatePermitsForVehicle(
          rtValidVehicle,
          [activeStandardPermit],
        );

        final inbox = NotificationService.getInboxItems();
        expect(
          inbox.any(
            (i) =>
                i.type == AppNotificationType.roadTaxDue &&
                i.routePayload == 'road_tax',
          ),
          isTrue,
        );
        expect(
          inbox.any(
            (i) =>
                i.type == AppNotificationType.permitDue &&
                i.routePayload == 'permits',
          ),
          isTrue,
        );

        final shownIds = recordedCalls
            .where((c) => c.$1 == 'show' && c.$2 is Map)
            .map((c) => (c.$2 as Map)['id'])
            .toList();
        final scheduledIds = recordedCalls
            .where((c) => c.$1 == 'zonedSchedule' && c.$2 is Map)
            .map((c) => (c.$2 as Map)['id'])
            .toList();

        expect(shownIds, containsAll([2011, 2013]));
        expect(scheduledIds, containsAll([2012, 2014]));
      } finally {
        if (Supabase.instance.isInitialized) {
          await Supabase.instance.dispose();
        }
      }
    });
  });

  group('Milestone 11 — Widget, 360dp / 1.3x Overflow & Dark/Light Parity', () {
    testWidgets('UtilitiesView renders Road Tax (Commercial) & Permits (Commercial) below Vehicle FC without overflow in Dark & Light at 360dp / 1.3x',
        (tester) async {
      final now = DateTime.now();
      await CacheService.saveCachedVehicles([
        Vehicle(
          id: 'v1',
          userId: '',
          name: 'Tata Ace Gold',
          isActive: true,
          fcValidTo: _isoDate(now.add(const Duration(days: 45))),
          roadTaxValidFrom: _isoDate(now.subtract(const Duration(days: 300))),
          roadTaxValidTo: _isoDate(now.add(const Duration(days: 12))),
        ),
      ]);
      await CacheService.saveCachedPermits('v1', [
        VehiclePermit(
          id: 'p1',
          userId: '',
          vehicleId: 'v1',
          permitFor: 'Temporary Trip Permit',
          validFrom: _isoDate(now.subtract(const Duration(days: 3))),
          validTo: _isoDate(now.add(const Duration(days: 4))),
        ),
      ]);
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final mode in [ThemeMode.dark, ThemeMode.light]) {
        await tester.pumpWidget(
          _wrapM11(
            garage: garage,
            themeMode: mode,
            textScale: 1.3,
            child: const UtilitiesView(),
          ),
        );
        await tester.pump();

        expect(find.text('Vehicle FC'), findsOneWidget);
        expect(find.text('Road Tax (Commercial)'), findsOneWidget);
        expect(find.text('Permits (Commercial)'), findsOneWidget);
        expect(find.text('12 days Left'), findsOneWidget);
        expect(find.text('4 days Left'), findsOneWidget);

        final fcY = tester.getTopLeft(find.text('Vehicle FC')).dy;
        final rtY = tester.getTopLeft(find.text('Road Tax (Commercial)')).dy;
        final permY = tester.getTopLeft(find.text('Permits (Commercial)')).dy;
        final dlY = tester.getTopLeft(find.text('Driving Licence')).dy;
        expect(fcY < rtY, isTrue);
        expect(rtY < permY, isTrue);
        expect(permY < dlY, isTrue);
        expect(tester.takeException(), isNull);
      }

      // Render crisp 1.0x Dark verification screenshot
      final shotKey = GlobalKey();
      await tester.pumpWidget(
        _wrapM11(
          garage: garage,
          themeMode: ThemeMode.dark,
          textScale: 1.0,
          repaintKey: shotKey,
          child: const UtilitiesView(),
        ),
      );
      await _captureShot(tester, shotKey, 'utilities_dark.png');

      // Tap rows to verify navigation to RoadTaxView & PermitsView
      await tester.tap(find.text('Road Tax (Commercial)'));
      await tester.pumpAndSettle();
      expect(find.byType(RoadTaxView), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Permits (Commercial)'));
      await tester.pumpAndSettle();
      expect(find.byType(PermitsView), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('RoadTaxView renders valid/expiring/expired/notSet states, zero renewal presets, Save & Clear cleanly at 360dp / 1.3x',
        (tester) async {
      final now = DateTime.now();
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final states = [
        ('NOT SET', null, null),
        ('VALID', _isoDate(now.subtract(const Duration(days: 10))), _isoDate(now.add(const Duration(days: 90)))),
        ('EXPIRING SOON', _isoDate(now.subtract(const Duration(days: 300))), _isoDate(now.add(const Duration(days: 10)))),
        ('EXPIRED', _isoDate(now.subtract(const Duration(days: 400))), _isoDate(now.subtract(const Duration(days: 5)))),
      ];

      for (final (pill, from, to) in states) {
        await CacheService.saveCachedVehicles([
          Vehicle(
            id: 'v1',
            userId: '',
            name: 'Bolero Pickup',
            isActive: true,
            roadTaxValidFrom: from,
            roadTaxValidTo: to,
          ),
        ]);
        final garage = GarageProvider();

        for (final mode in [ThemeMode.dark, ThemeMode.light]) {
          await tester.pumpWidget(
            _wrapM11(
              garage: garage,
              themeMode: mode,
              textScale: 1.3,
              child: RoadTaxView(key: ValueKey('rt_${pill}_${mode.name}')),
            ),
          );
          await tester.pump();

          expect(find.text('Road Tax (Commercial)'), findsOneWidget);
          expect(find.text(pill), findsOneWidget);
          // Zero renewal presets
          for (final preset in ['1 Yr', '2 Yr', '5 Yr', '15 Yr', '6 Months']) {
            expect(find.text(preset), findsNothing);
          }
          expect(tester.takeException(), isNull);
        }
      }

      // Render dark verification PNG for expiring soon road tax at 360x780
      await CacheService.saveCachedVehicles([
        Vehicle(
          id: 'v1',
          userId: '',
          name: 'Bolero Pickup',
          isActive: true,
          roadTaxValidFrom: _isoDate(now.subtract(const Duration(days: 350))),
          roadTaxValidTo: _isoDate(now.add(const Duration(days: 15))),
        ),
      ]);
      final garage = GarageProvider();
      final shotKey = GlobalKey();
      await tester.pumpWidget(
        _wrapM11(
          garage: garage,
          themeMode: ThemeMode.dark,
          textScale: 1.0,
          repaintKey: shotKey,
          child: const RoadTaxView(key: ValueKey('rt_shot')),
        ),
      );
      await _captureShot(tester, shotKey, 'road_tax_dark.png');

      // Test Clear & Save interactions
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      expect(garage.activeVehicle?.roadTaxValidFrom, isNull);
      expect(garage.activeVehicle?.roadTaxValidTo, isNull);
      expect(find.text('NOT SET'), findsOneWidget);

      // Pick Valid To via CompactDateField & Save Road Tax
      await tester.tap(find.widgetWithText(TextFormField, 'Valid To'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Road Tax'));
      await tester.pumpAndSettle();
      expect(garage.activeVehicle?.roadTaxValidTo, _isoDate(now));
      expect(tester.takeException(), isNull);
    });

    testWidgets('PermitsView renders multiple permits with 5d vs 15d alert labels & Add Permit sheet chips at 360dp / 1.3x',
        (tester) async {
      final now = DateTime.now();
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Eicher Pro 2049', isActive: true),
      ]);
      await CacheService.saveCachedPermits('v1', [
        VehiclePermit(
          id: 'p_short',
          userId: '',
          vehicleId: 'v1',
          permitFor: 'Temporary Trip Permit',
          validFrom: _isoDate(now.subtract(const Duration(days: 3))),
          validTo: _isoDate(now.add(const Duration(days: 3))),
        ),
        VehiclePermit(
          id: 'p_std',
          userId: '',
          vehicleId: 'v1',
          permitFor: 'National Permit',
          validFrom: _isoDate(now.subtract(const Duration(days: 30))),
          validTo: _isoDate(now.add(const Duration(days: 120))),
        ),
      ]);
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final mode in [ThemeMode.dark, ThemeMode.light]) {
        await tester.pumpWidget(
          _wrapM11(
            garage: garage,
            themeMode: mode,
            textScale: 1.3,
            child: const PermitsView(),
          ),
        );
        await tester.pump();

        expect(find.text('Permits (Commercial)'), findsOneWidget);
        expect(find.text('<15d -> 5d alert'), findsWidgets);
        expect(find.text('15d alert'), findsOneWidget);
        expect(find.text('Temporary Trip Permit'), findsOneWidget);
        expect(find.text('National Permit'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      // Render Swiss Light verification screenshot at 360x780
      final shotKey = GlobalKey();
      await tester.pumpWidget(
        _wrapM11(
          garage: garage,
          themeMode: ThemeMode.light,
          textScale: 1.0,
          repaintKey: shotKey,
          child: const PermitsView(),
        ),
      );
      await _captureShot(tester, shotKey, 'permits_light.png');

      // Open Add Commercial Permit bottom sheet at 360dp / 1.3x
      await tester.pumpWidget(
        _wrapM11(
          garage: garage,
          themeMode: ThemeMode.light,
          textScale: 1.3,
          child: const PermitsView(),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Add Commercial Permit'));
      await tester.pumpAndSettle();

      expect(find.text('Add Commercial Permit'), findsNWidgets(2));
      for (final chip in [
        'National Permit',
        'State Permit',
        'Temporary Trip Permit',
      ]) {
        expect(find.widgetWithText(ChoiceChip, chip), findsOneWidget);
      }

      await tester.tap(find.widgetWithText(ChoiceChip, 'State Permit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Permit'));
      await tester.pumpAndSettle();

      expect(garage.permits.length, 3);
      expect(garage.permits.any((p) => p.permitFor == 'State Permit'), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('UploadView (Fuel | Service | Trips): Fuel keeps Mark Fill-Up visible; Trips workflow, 1-trip uniqueness UI & close sheet at 360dp / 1.3x',
        (tester) async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Dost Strong', isActive: true),
      ]);
      await CacheService.saveCachedLogs('v1', [
        FuelLog(
          id: 'f_taken',
          userId: '',
          vehicleId: 'v1',
          runId: 1,
          date: '2026-12-01',
          fuelType: 'Standard petrol',
          fuelCost: 900,
          litersToFill: 9.0,
          fromOdometer: 1000,
          fuelFillFlag: 'F',
        ),
        FuelLog(
          id: 'f_free',
          userId: '',
          vehicleId: 'v1',
          runId: 2,
          date: '2026-12-05',
          fuelType: 'Standard petrol',
          fuelCost: 1000,
          litersToFill: 10.0,
          fromOdometer: 1360,
          fuelFillFlag: 'F',
        ),
      ]);
      await CacheService.saveCachedServiceLogs('v1', [
        const ServiceLog(
          id: 's_taken',
          userId: '',
          vehicleId: 'v1',
          serviceDate: '2026-12-02',
          odometer: 1100,
          serviceType: 'Brake Check',
          totalCost: 450,
        ),
        const ServiceLog(
          id: 's_free',
          userId: '',
          vehicleId: 'v1',
          serviceDate: '2026-12-06',
          odometer: 1380,
          serviceType: 'Wheel Alignment',
          totalCost: 850,
        ),
      ]);
      await CacheService.saveCachedTrips('v1', [
        Trip(
          id: 'trip_other',
          userId: '',
          vehicleId: 'v1',
          tripName: 'Earlier Trip',
          startLocation: 'Salem',
          startOdometer: 1000,
          endOdometer: 1200,
          status: TripStatus.closed,
          startedAt: DateTime(2026, 12, 1),
          items: const [
            TripItem(
              id: 'ti_f',
              tripId: 'trip_other',
              userId: '',
              itemOrder: 0,
              itemType: TripItemType.fuel,
              title: 'Fill #1',
              fuelLogId: 'f_taken',
              amount: 900,
            ),
            TripItem(
              id: 'ti_s',
              tripId: 'trip_other',
              userId: '',
              itemOrder: 1,
              itemType: TripItemType.service,
              title: 'Brake Check',
              serviceLogId: 's_taken',
              amount: 450,
            ),
          ],
        ),
      ]);
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      // 1. Verify Fuel mode keeps Mark Fill-Up visible at 360x780 in Dark & Light
      for (final mode in [ThemeMode.dark, ThemeMode.light]) {
        await tester.pumpWidget(
          _wrapM11(
            garage: garage,
            themeMode: mode,
            child: const Scaffold(
              body: UploadView(isModalSheet: true),
            ),
          ),
        );
        await tester.pump();
        expect(find.byWidgetPredicate((w) => w is CockpitSegmentedBar), findsOneWidget);
        expect(find.text('Fuel'), findsOneWidget);
        expect(find.text('Service'), findsOneWidget);
        expect(find.text('Trips'), findsOneWidget);
        expect(find.byKey(const Key('keypad_1')), findsOneWidget);
        expect(find.text('Mark Fill-Up'), findsOneWidget);
        expect(
          tester.getBottomRight(find.text('Mark Fill-Up')).dy,
          lessThanOrEqualTo(780.0),
        );
        expect(tester.takeException(), isNull);
      }

      // 2. Switch to Trips mode at 360dp / 1.3x
      await tester.pumpWidget(
        _wrapM11(
          garage: garage,
          themeMode: ThemeMode.dark,
          textScale: 1.3,
          child: const Scaffold(
            body: UploadView(isModalSheet: true),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Trips'));
      await tester.pumpAndSettle();

      expect(find.byType(TripsUploadBody), findsOneWidget);
      expect(find.byKey(const Key('keypad_1')), findsNothing);
      // Start Odometer prefilled from latest known odometer (1380)
      final odoField = tester.widget<TextFormField>(
        find.byKey(const Key('trip_start_odometer_field')),
      );
      expect(odoField.controller?.text, '1380');

      // Start an open Round Trip
      await tester.enterText(
        find.byKey(const Key('trip_name_field')),
        'Mysuru Commercial Loop',
      );
      await tester.enterText(
        find.byKey(const Key('trip_start_location_field')),
        'Bengaluru',
      );
      await tester.tap(find.byKey(const Key('trip_round_trip_switch')));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('start_trip_cta_btn')));
      await tester.tap(find.byKey(const Key('start_trip_cta_btn')));
      await tester.pumpAndSettle();

      expect(garage.openTripForActiveVehicle, isNotNull);
      expect(find.text('Mysuru Commercial Loop'), findsOneWidget);

      // + Location: add Mysuru, then Return to Bengaluru chip
      await tester.tap(find.byKey(const Key('trip_add_location_btn')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('trip_location_name_input')),
        'Mysuru',
      );
      await tester.tap(find.byKey(const Key('save_trip_location_btn')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('trip_add_location_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('return_to_start_chip')), findsOneWidget);
      await tester.tap(find.byKey(const Key('return_to_start_chip')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('save_trip_location_btn')));
      await tester.pumpAndSettle();
      expect(
        garage.openTripForActiveVehicle?.routeLabel,
        'Bengaluru → Mysuru → Bengaluru',
      );

      // + Fuel: verifies f_taken shows "Linked to Earlier Trip" disabled badge, links f_free
      await tester.tap(find.byKey(const Key('trip_add_fuel_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Linked to Earlier Trip'), findsOneWidget);
      await tester.tap(find.text('#2 • Standard petrol • 10 L'));
      await tester.pumpAndSettle();
      expect(garage.openTripForActiveVehicle?.linkedFuelLogIds, contains('f_free'));

      // Clear snackbar before tapping lower grid buttons
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();

      // + Service: verifies s_taken shows "Linked to Earlier Trip" disabled badge, links s_free
      await tester.ensureVisible(find.byKey(const Key('trip_add_service_btn')));
      await tester.tap(find.byKey(const Key('trip_add_service_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Linked to Earlier Trip'), findsOneWidget);
      await tester.tap(find.text('Wheel Alignment'));
      await tester.pumpAndSettle();
      expect(
        garage.openTripForActiveVehicle?.linkedServiceLogIds,
        contains('s_free'),
      );

      // Clear snackbar before tapping + Expense
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();

      // + Expense: verify all 5 chips & add Toll ₹240
      await tester.ensureVisible(find.byKey(const Key('trip_add_expense_btn')));
      await tester.tap(find.byKey(const Key('trip_add_expense_btn')));
      await tester.pumpAndSettle();
      for (final cat in ['Parking', 'Food', 'Stay', 'Toll', 'Other']) {
        expect(find.widgetWithText(ChoiceChip, cat), findsOneWidget);
      }
      await tester.tap(find.widgetWithText(ChoiceChip, 'Toll'));
      await tester.pump();
      await tester.enterText(
        find.byKey(const Key('trip_expense_name_input')),
        'NICE Road Toll',
      );
      await tester.enterText(
        find.byKey(const Key('trip_expense_amount_input')),
        '240',
      );
      await tester.tap(find.byKey(const Key('save_trip_expense_btn')));
      await tester.pumpAndSettle();
      expect(garage.openTripForActiveVehicle?.expensesCost, 240.0);

      // Render Dark verification PNG of populated open trip inside UploadView -> Trips
      final shotKey = GlobalKey();
      await tester.pumpWidget(
        _wrapM11(
          garage: garage,
          themeMode: ThemeMode.dark,
          textScale: 1.0,
          repaintKey: shotKey,
          child: const Scaffold(
            body: UploadView(isModalSheet: true, initialModeIndex: 2),
          ),
        ),
      );
      await _captureShot(tester, shotKey, 'upload_trips_dark.png');

      // Switch back to 1.3x and End & Close Trip
      await tester.pumpWidget(
        _wrapM11(
          garage: garage,
          themeMode: ThemeMode.dark,
          textScale: 1.3,
          child: const Scaffold(
            body: UploadView(isModalSheet: true, initialModeIndex: 2),
          ),
        ),
      );
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('end_close_trip_btn')));
      await tester.tap(find.byKey(const Key('end_close_trip_btn')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('close_trip_end_odo_input')),
        '1660',
      );
      await tester.pumpAndSettle();
      expect(find.text('280 km'), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirm_close_trip_btn')));
      await tester.pumpAndSettle();

      expect(garage.openTripForActiveVehicle, isNull);
      final closedTrip = garage.trips.firstWhere(
        (t) => t.tripName == 'Mysuru Commercial Loop',
      );
      expect(closedTrip.isClosed, isTrue);
      expect(closedTrip.distanceKm, 280.0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('LogsView (All | Fuel | Service | Trips) renders Trip cards & opens TripDetailSheet cleanly at 360dp / 1.3x',
        (tester) async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Dost Strong', isActive: true),
      ]);
      await CacheService.saveCachedLogs('v1', [
        FuelLog(
          id: 'f1',
          userId: '',
          vehicleId: 'v1',
          runId: 1,
          date: '2026-12-01',
          fuelType: 'Standard petrol',
          fuelCost: 1000,
          litersToFill: 10,
          fromOdometer: 1000,
          fuelFillFlag: 'F',
        ),
        FuelLog(
          id: 'f2',
          userId: '',
          vehicleId: 'v1',
          runId: 2,
          date: '2026-12-05',
          fuelType: 'Standard petrol',
          fuelCost: 1000,
          litersToFill: 10,
          fromOdometer: 1400,
          fuelFillFlag: 'F',
        ),
      ]);
      await CacheService.saveCachedServiceLogs('v1', [
        const ServiceLog(
          id: 's1',
          userId: '',
          vehicleId: 'v1',
          serviceDate: '2026-12-03',
          odometer: 1200,
          serviceType: 'Oil Change',
          totalCost: 850,
        ),
      ]);
      await CacheService.saveCachedTrips('v1', [
        Trip(
          id: 't_closed',
          userId: '',
          vehicleId: 'v1',
          tripName: 'Bengaluru - Mysuru Round',
          startLocation: 'Bengaluru',
          isRoundTrip: true,
          startOdometer: 1050,
          endOdometer: 1350,
          status: TripStatus.closed,
          computedUsedFuelCost: 750,
          startedAt: DateTime(2026, 12, 4, 8),
          endedAt: DateTime(2026, 12, 4, 20),
          items: const [
            TripItem(
              id: 'i1',
              tripId: 't_closed',
              userId: '',
              itemOrder: 0,
              itemType: TripItemType.location,
              title: 'Mysuru',
            ),
            TripItem(
              id: 'i2',
              tripId: 't_closed',
              userId: '',
              itemOrder: 1,
              itemType: TripItemType.location,
              title: 'Bengaluru',
            ),
            TripItem(
              id: 'i3',
              tripId: 't_closed',
              userId: '',
              itemOrder: 2,
              itemType: TripItemType.fuel,
              title: 'Fill #1',
              fuelLogId: 'f1',
              amount: 1000,
            ),
            TripItem(
              id: 'i4',
              tripId: 't_closed',
              userId: '',
              itemOrder: 3,
              itemType: TripItemType.service,
              title: 'Oil Change',
              serviceLogId: 's1',
              amount: 850,
            ),
            TripItem(
              id: 'i5',
              tripId: 't_closed',
              userId: '',
              itemOrder: 4,
              itemType: TripItemType.expense,
              title: 'Highway Toll',
              expenseCategory: 'Toll',
              amount: 220,
            ),
          ],
        ),
        Trip(
          id: 't_open',
          userId: '',
          vehicleId: 'v1',
          tripName: 'Hosur Dispatch',
          startLocation: 'Bengaluru',
          startOdometer: 1410,
          status: TripStatus.open,
          startedAt: DateTime(2026, 12, 7, 10),
          items: const [
            TripItem(
              id: 'i6',
              tripId: 't_open',
              userId: '',
              itemOrder: 0,
              itemType: TripItemType.expense,
              title: 'Breakfast',
              expenseCategory: 'Food',
              amount: 180,
            ),
          ],
        ),
      ]);
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final mode in [ThemeMode.dark, ThemeMode.light]) {
        await tester.pumpWidget(
          _wrapM11(
            garage: garage,
            themeMode: mode,
            textScale: 1.3,
            child: LogsView(key: ValueKey('logs_${mode.name}')),
          ),
        );
        await tester.pump();

        expect(find.text('All'), findsOneWidget);
        expect(find.text('Fuel'), findsOneWidget);
        expect(find.text('Service'), findsOneWidget);
        expect(find.text('Trips'), findsOneWidget);

        // Both Trips appear in All tab
        expect(find.text('Bengaluru - Mysuru Round'), findsOneWidget);
        expect(find.text('Hosur Dispatch'), findsOneWidget);
        expect(find.text('OPEN'), findsNWidgets(2)); // badge + OPEN distance
        expect(find.text('CLOSED'), findsOneWidget);
        expect(find.text('Bengaluru → Mysuru → Bengaluru'), findsOneWidget);
        expect(find.text('Fuel 1'), findsOneWidget);
        expect(find.text('Svc 1'), findsOneWidget);
        expect(find.text('Exp 1'), findsWidgets);
        expect(tester.takeException(), isNull);

        // Switch to Trips filter
        await tester.tap(find.text('Trips'));
        await tester.pumpAndSettle();
        expect(find.text('Bengaluru - Mysuru Round'), findsOneWidget);
        expect(find.text('Hosur Dispatch'), findsOneWidget);
        expect(find.text('#2 '), findsNothing);
        expect(tester.takeException(), isNull);
      }

      // Render Swiss Light PNG on Marks -> Trips
      final shotKey = GlobalKey();
      final filterNotif = ValueNotifier<int>(3);
      addTearDown(filterNotif.dispose);
      await tester.pumpWidget(
        _wrapM11(
          garage: garage,
          themeMode: ThemeMode.light,
          textScale: 1.0,
          repaintKey: shotKey,
          child: LogsView(filterNotifier: filterNotif),
        ),
      );
      await _captureShot(tester, shotKey, 'logs_trips_light.png');

      // Tap closed trip card -> TripDetailSheet opens & Reopen works cleanly
      await tester.tap(find.text('Bengaluru - Mysuru Round'));
      await tester.pumpAndSettle();
      expect(find.byType(TripDetailSheet), findsOneWidget);
      expect(find.byKey(const Key('trip_detail_reopen_btn')), findsOneWidget);
      await tester.tap(find.byKey(const Key('trip_detail_reopen_btn')));
      await tester.pumpAndSettle();
      expect(garage.tripById('t_closed')?.isOpen, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('CalculationsView (Fuel | Service | Trips) renders Trips KPIs, fl_chart PieChart & Top-Cost Trips in Dark & Light at 360dp / 1.3x',
        (tester) async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Dost Strong', isActive: true),
      ]);
      await CacheService.saveCachedLogs('v1', [
        FuelLog(
          id: 'f1',
          userId: '',
          vehicleId: 'v1',
          runId: 1,
          date: '2026-12-01',
          fuelType: 'Standard petrol',
          fuelCost: 1000,
          litersToFill: 10,
          fromOdometer: 1000,
          fuelFillFlag: 'F',
        ),
        FuelLog(
          id: 'f2',
          userId: '',
          vehicleId: 'v1',
          runId: 2,
          date: '2026-12-05',
          fuelType: 'Standard petrol',
          fuelCost: 1000,
          litersToFill: 10,
          fromOdometer: 1400,
          fuelFillFlag: 'F',
        ),
      ]);
      await CacheService.saveCachedServiceLogs('v1', [
        const ServiceLog(
          id: 's1',
          userId: '',
          vehicleId: 'v1',
          serviceDate: '2026-12-03',
          odometer: 1200,
          serviceType: 'Oil Change',
          totalCost: 900,
        ),
      ]);
      await CacheService.saveCachedTrips('v1', [
        Trip(
          id: 't1',
          userId: '',
          vehicleId: 'v1',
          tripName: 'Coastal Freight',
          startLocation: 'Bengaluru',
          startOdometer: 1050,
          endOdometer: 1350,
          status: TripStatus.closed,
          computedUsedFuelCost: 750,
          startedAt: DateTime(2026, 12, 4),
          items: const [
            TripItem(
              id: 'i1',
              tripId: 't1',
              userId: '',
              itemOrder: 0,
              itemType: TripItemType.location,
              title: 'Mangaluru',
            ),
            TripItem(
              id: 'i2',
              tripId: 't1',
              userId: '',
              itemOrder: 1,
              itemType: TripItemType.fuel,
              title: 'Fill #1',
              fuelLogId: 'f1',
              amount: 1000,
            ),
            TripItem(
              id: 'i3',
              tripId: 't1',
              userId: '',
              itemOrder: 2,
              itemType: TripItemType.service,
              title: 'Oil Change',
              serviceLogId: 's1',
              amount: 900,
            ),
            TripItem(
              id: 'i4',
              tripId: 't1',
              userId: '',
              itemOrder: 3,
              itemType: TripItemType.expense,
              title: 'Hotel Stay',
              expenseCategory: 'Stay',
              amount: 1800,
            ),
            TripItem(
              id: 'i5',
              tripId: 't1',
              userId: '',
              itemOrder: 4,
              itemType: TripItemType.expense,
              title: 'Meals',
              expenseCategory: 'Food',
              amount: 450,
            ),
            TripItem(
              id: 'i6',
              tripId: 't1',
              userId: '',
              itemOrder: 5,
              itemType: TripItemType.expense,
              title: 'Toll',
              expenseCategory: 'Toll',
              amount: 200,
            ),
          ],
        ),
      ]);
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final mode in [ThemeMode.dark, ThemeMode.light]) {
        await tester.pumpWidget(
          _wrapM11(
            garage: garage,
            themeMode: mode,
            textScale: 1.3,
            child: CalculationsView(key: ValueKey('calc_${mode.name}')),
          ),
        );
        await tester.pump();
        await tester.tap(find.text('Trips'));
        await tester.pumpAndSettle();

        expect(find.byType(TripsInsightsBody), findsOneWidget);
        expect(find.text('TOTAL TRIPS'), findsOneWidget);
        expect(find.text('TOTAL TRIP DISTANCE'), findsOneWidget);
        expect(find.text('TOTAL TRIP SPEND'), findsOneWidget);
        expect(find.text('AVG COST / TRIP'), findsOneWidget);
        expect(find.text('AVG TRIP COST / KM'), findsOneWidget);
        expect(find.byType(PieChart), findsOneWidget);
        expect(find.text('Used Fuel'), findsOneWidget);
        expect(find.text('Service'), findsNWidgets(2)); // segment + mix row
        expect(find.text('Stay'), findsOneWidget);
        expect(find.text('Food'), findsOneWidget);
        expect(find.text('Parking / Toll / Other'), findsOneWidget);
        expect(find.text('TOP-COST TRIPS'), findsOneWidget);
        expect(find.text('Coastal Freight'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      // Render Dark PNG of Insights -> Trips
      final shotKey = GlobalKey();
      await tester.pumpWidget(
        _wrapM11(
          garage: garage,
          themeMode: ThemeMode.dark,
          textScale: 1.0,
          repaintKey: shotKey,
          child: const CalculationsView(),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Trips'));
      await tester.pumpAndSettle();
      await _captureShot(tester, shotKey, 'insights_trips_dark.png');

      // Tap Top-Cost Trip -> opens TripDetailSheet
      await tester.ensureVisible(find.text('Coastal Freight'));
      await tester.tap(find.text('Coastal Freight'));
      await tester.pumpAndSettle();
      expect(find.byType(TripDetailSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Scope Lock: Zero pump/odometer photo upload UI (image_picker) anywhere in app',
        (tester) async {
      final pubspecText = File('pubspec.yaml').readAsStringSync();
      expect(pubspecText.contains('image_picker'), isFalse);

      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Dost Strong', isActive: true),
      ]);
      final garage = GarageProvider();

      for (final modeIndex in [0, 1, 2]) {
        await tester.pumpWidget(
          _wrapM11(
            garage: garage,
            child: Scaffold(
              body: UploadView(isModalSheet: true, initialModeIndex: modeIndex),
            ),
          ),
        );
        await tester.pump();
        expect(find.byIcon(PhosphorIconsRegular.camera), findsNothing);
        expect(find.byIcon(PhosphorIconsRegular.image), findsNothing);
        expect(find.byIcon(Icons.camera_alt), findsNothing);
        expect(find.byIcon(Icons.photo_camera), findsNothing);
        expect(find.textContaining('Photo'), findsNothing);
        expect(find.textContaining('Receipt Image'), findsNothing);
      }
    });
  });
}
