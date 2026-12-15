import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fuel_logger/config/env.dart';
import 'package:fuel_logger/config/env_dev.dart';
import 'package:fuel_logger/config/env_prod.dart';
import 'package:fuel_logger/config/version.dart';
import 'package:fuel_logger/models/driving_licence.dart';
import 'package:fuel_logger/models/fuel_card.dart';
import 'package:fuel_logger/models/fuel_log.dart';
import 'package:fuel_logger/models/service_log.dart';
import 'package:fuel_logger/models/trip.dart';
import 'package:fuel_logger/models/trip_item.dart';
import 'package:fuel_logger/models/vehicle.dart';
import 'package:fuel_logger/models/vehicle_insurance.dart';
import 'package:fuel_logger/models/vehicle_permit.dart';
import 'package:fuel_logger/providers/auth_provider.dart';
import 'package:fuel_logger/providers/garage_provider.dart';
import 'package:fuel_logger/providers/theme_provider.dart';
import 'package:fuel_logger/services/cache_service.dart';
import 'package:fuel_logger/services/csv_service.dart';
import 'package:fuel_logger/services/report_service.dart';
import 'package:fuel_logger/services/telemetry_service.dart';
import 'package:fuel_logger/services/trip_cost_calculator.dart';
import 'package:fuel_logger/theme/app_theme.dart';
import 'package:fuel_logger/utils/formatters.dart';
import 'package:fuel_logger/views/auth/login_view.dart';
import 'package:fuel_logger/views/settings/user_guide_sheet.dart';
import 'package:fuel_logger/views/upload/upload_view.dart';
import 'package:fuel_logger/views/utilities/fuel_cards_view.dart';
import 'package:fuel_logger/views/utilities/insurance_view.dart';
import 'package:fuel_logger/views/utilities/reports_view.dart';
import 'package:fuel_logger/views/utilities/utilities_view.dart';

const bool _dumpShots = bool.fromEnvironment('M12_DUMP_SHOTS');
const String _shotsDir =
    r'C:\Users\arunb\.gemini\antigravity\brain\0294bb12-3ba7-4b1a-b94b-d9bc4f2c3401';

String _isoDate(DateTime dt) => DateFormat('yyyy-MM-dd').format(dt);

Widget _wrapM12({
  required GarageProvider garage,
  AuthProvider? auth,
  ThemeMode themeMode = ThemeMode.dark,
  double textScale = 1.0,
  GlobalKey? repaintKey,
  required Widget child,
}) {
  final app = MaterialApp(
    key: ValueKey<ThemeMode>(themeMode),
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
      ChangeNotifierProvider<AuthProvider>.value(value: auth ?? AuthProvider()),
    ],
    child: repaintKey != null
        ? RepaintBoundary(key: repaintKey, child: app)
        : app,
  );
}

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

Future<void> _loadBundledFonts() async {
  Future<void> loadFamily(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final p in paths) {
      final bytes = File(p).readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }

  await loadFamily('SpaceGrotesk', [
    'assets/fonts/SpaceGrotesk-Regular.ttf',
    'assets/fonts/SpaceGrotesk-Medium.ttf',
    'assets/fonts/SpaceGrotesk-SemiBold.ttf',
    'assets/fonts/SpaceGrotesk-Bold.ttf',
  ]);
  await loadFamily('JetBrainsMono', [
    'assets/fonts/JetBrainsMono-Regular.ttf',
    'assets/fonts/JetBrainsMono-Medium.ttf',
    'assets/fonts/JetBrainsMono-Bold.ttf',
  ]);
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadBundledFonts();
    EnvDev.init();
  });

  setUp(() async {
    EnvDev.init();
    SharedPreferences.setMockInitialValues({});
    await CacheService.init();
    TelemetryService.resetForTesting();
  });

  group('Milestone 12 Unit Tests — Formatters, Over-Limit, Trips Reports & PROD Isolation', () {
    test('AppVersion is bumped cleanly to 3.5.2 (37)', () {
      expect(AppVersion.appVersion, '3.5.2');
      expect(AppVersion.buildNumber, 37);
      expect(AppVersion.display, 'Tadren - 3.5.2 (37)');
    });

    test('UX-12.2: Formatters.signedCurrency handles negative, zero, positive & NaN cleanly', () {
      expect(Formatters.signedCurrency(-450), '-₹450');
      expect(Formatters.signedCurrency(-450.5, decimals: true), '-₹450.50');
      expect(Formatters.signedCurrency(-1450.25, decimals: true), '-₹1,450.25');
      expect(Formatters.signedCurrency(0), '₹0');
      expect(Formatters.signedCurrency(-0.001, decimals: true), '₹0');
      expect(Formatters.signedCurrency(450), '₹450');
      expect(Formatters.signedCurrency(double.nan), '₹0');
      // Existing Formatters.currency remains unchanged for <= 0
      expect(Formatters.currency(0), '₹--');
      expect(Formatters.currency(-450), '₹--');
    });

    test('UX-12.2: FuelCard.allowOverlimit controls remaining clamping, isOverLimit & JSON roundtrip', () {
      final now = DateTime(2026, 12, 14);
      final strictCard = FuelCard(
        id: 'c1',
        userId: 'u1',
        cardName: 'HPCL Strict',
        cardLimit: 5000,
        limitUsed: 5450,
        allowOverlimit: false,
        lastResetAt: now,
      );
      expect(strictCard.allowOverlimit, isFalse);
      expect(strictCard.remaining, 0.0);
      expect(strictCard.usagePercent, 1.0);
      expect(strictCard.remainingPercent, 0.0);
      expect(strictCard.isOverLimit, isTrue);

      final strictExact = strictCard.copyWith(limitUsed: 5000);
      expect(strictExact.remaining, 0.0);
      expect(strictExact.isOverLimit, isTrue);

      final overlimitCard = strictCard.copyWith(allowOverlimit: true);
      expect(overlimitCard.allowOverlimit, isTrue);
      expect(overlimitCard.remaining, -450.0);
      expect(overlimitCard.usagePercent, 1.0);
      expect(overlimitCard.remainingPercent, 0.0);
      expect(overlimitCard.isOverLimit, isTrue);

      final overlimitExact = overlimitCard.copyWith(limitUsed: 5000);
      expect(overlimitExact.remaining, 0.0);
      expect(overlimitExact.isOverLimit, isFalse);

      final json = overlimitCard.toJson();
      expect(json['allow_overlimit'], isTrue);
      final insertJson = overlimitCard.toInsertJson();
      expect(insertJson['allow_overlimit'], isTrue);
      expect(insertJson.containsKey('id'), isFalse);

      final parsed = FuelCard.fromJson(json);
      expect(parsed.allowOverlimit, isTrue);
      expect(parsed.remaining, -450.0);

      final parsedDefault = FuelCard.fromJson({
        'id': 'c2',
        'user_id': 'u1',
        'card_name': 'Shell',
        'card_limit': 3000,
        'limit_used': 500,
        'last_reset_at': now.toIso8601String(),
      });
      expect(parsedDefault.allowOverlimit, isFalse);
    });

    test('UX-12.2: GarageProvider enforces !allowOverlimit on add/updateFuelLog and permits when enabled', () async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'local_v1', userId: '', name: 'Duke 390', isActive: true),
      ]);
      await CacheService.saveCachedFuelCards([
        FuelCard(
          id: 'card_local_1',
          userId: '',
          cardName: 'BPCL Card',
          cardLimit: 1000,
          limitUsed: 700,
          isPrimary: true,
          allowOverlimit: false,
          lastResetAt: DateTime.now(),
        ),
      ]);

      final garage = GarageProvider();
      expect(garage.wouldExceedFuelCardLimit('card_local_1', 350), isTrue);
      expect(garage.wouldExceedFuelCardLimit('card_local_1', 300), isFalse);

      // Blocked when allowOverlimit is false
      final blocked = await garage.addFuelLog(
        runId: 1,
        date: '2026-12-14',
        fuelType: 'Standard petrol',
        fuelCost: 450,
        litersToFill: 4.5,
        fromOdometer: 1200,
        fuelCardId: 'card_local_1',
      );
      expect(blocked, isFalse);
      expect(garage.lastFuelCardError, isNotNull);
      expect(garage.lastFuelCardError, contains('BPCL Card'));
      expect(garage.fuelLogs, isEmpty);

      // Allowed exact up to limit (700 + 200 = 900 <= 1000)
      final allowedWithin = await garage.addFuelLog(
        runId: 1,
        date: '2026-12-14',
        fuelType: 'Standard petrol',
        fuelCost: 200,
        litersToFill: 2.0,
        fromOdometer: 1200,
        fuelCardId: 'card_local_1',
      );
      expect(allowedWithin, isTrue);
      expect(garage.fuelLogs.length, 1);
      expect(garage.fuelCardById('card_local_1')!.limitUsed, 900.0);

      // Updating cost past limit still blocked while !allowOverlimit
      final logId = garage.fuelLogs.first.id;
      final blockedUpdate = await garage.updateFuelLog(logId, {'fuel_cost': 400.0});
      expect(blockedUpdate, isFalse);
      expect(garage.lastFuelCardError, contains('BPCL Card'));

      // Toggle allowOverlimit ON -> update & additional over-limit add succeed with negative remaining
      final toggled = await garage.setFuelCardOverlimit('card_local_1', true);
      expect(toggled, isTrue);
      expect(garage.wouldExceedFuelCardLimit('card_local_1', 500), isFalse);

      final allowedUpdate = await garage.updateFuelLog(logId, {'fuel_cost': 450.0});
      expect(allowedUpdate, isTrue);
      final updatedCard = garage.fuelCardById('card_local_1')!;
      expect(updatedCard.limitUsed, 1150.0);
      expect(updatedCard.remaining, -150.0);
      expect(updatedCard.isOverLimit, isTrue);
    });

    test('UX-12.3: ReportService.filterTrips, CsvService.exportTripsToCsv escaping & multi-category CSV + PDF', () async {
      final vehicle = Vehicle(id: 'v1', userId: 'u1', name: 'Bolero Pickup');
      final trip1 = Trip(
        id: 't1',
        userId: 'u1',
        vehicleId: 'v1',
        tripName: 'Port, "North" Run',
        startLocation: 'Chennai',
        startOdometer: 10000,
        endOdometer: 10240,
        status: TripStatus.closed,
        computedUsedFuelCost: 1450.0,
        startedAt: DateTime(2026, 12, 5, 8, 30),
        endedAt: DateTime(2026, 12, 5, 18, 0),
        items: const [
          TripItem(
            id: 'ti1',
            tripId: 't1',
            userId: 'u1',
            itemOrder: 1,
            itemType: TripItemType.location,
            title: 'Nellore Hub',
          ),
          TripItem(
            id: 'ti2',
            tripId: 't1',
            userId: 'u1',
            itemOrder: 2,
            itemType: TripItemType.expense,
            title: 'NH16, "FastTag" Toll\nGate',
            expenseCategory: 'Toll',
            amount: 320.0,
          ),
          TripItem(
            id: 'ti3',
            tripId: 't1',
            userId: 'u1',
            itemOrder: 3,
            itemType: TripItemType.service,
            title: 'Coolant Topup',
            serviceLogId: 's1',
            amount: 250.0,
          ),
        ],
      );
      final trip2 = Trip(
        id: 't2',
        userId: 'u1',
        vehicleId: 'v1',
        tripName: 'Open Local Shuttle',
        startLocation: 'Yard',
        startOdometer: 10240,
        status: TripStatus.open,
        computedUsedFuelCost: 420.0,
        usedFuelIsEstimated: true,
        startedAt: DateTime(2026, 12, 12, 9, 0),
      );
      final oldTrip = Trip(
        id: 't_old',
        userId: 'u1',
        vehicleId: 'v1',
        tripName: 'November Haul',
        startLocation: 'Depot',
        startOdometer: 9500,
        endOdometer: 9900,
        status: TripStatus.closed,
        startedAt: DateTime(2026, 11, 20, 10, 0),
      );

      final filteredAll = ReportService.filterTrips(
        [trip1, trip2, oldTrip],
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 31),
      );
      expect(filteredAll.map((t) => t.id).toList(), ['t1', 't2']);

      final filteredClosedOnly = ReportService.filterTrips(
        [trip1, trip2, oldTrip],
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 31),
        includeOpen: false,
      );
      expect(filteredClosedOnly.map((t) => t.id).toList(), ['t1']);

      final breakdowns = <String, TripCostBreakdown>{
        't1': const TripCostBreakdown(
          tripDistanceKm: 240.0,
          usedFuelCost: 1450.0,
          effectiveUsedFuelCost: 1450.0,
          isEstimated: false,
          isManualOverride: false,
          linkedFuelPumpSpend: 0.0,
          serviceCost: 250.0,
          expensesCost: 320.0,
          totalTripCost: 2020.0,
        ),
      };

      final tripsCsv = CsvService.exportTripsToCsv(
        filteredAll,
        vehicle: vehicle,
        breakdownsById: breakdowns,
      );
      expect(tripsCsv, contains('vehicle,trip_name,route,status'));
      expect(tripsCsv, contains('"Port, ""North"" Run"'));
      expect(tripsCsv, contains('Chennai -> Nellore Hub'));
      expect(tripsCsv, contains('"NH16, ""FastTag"" Toll\nGate (Toll: 320.00)"'));
      expect(tripsCsv, contains('Exact'));
      expect(tripsCsv, contains('Estimated'));
      expect(tripsCsv, contains('2020.00'));

      final fuel = [
        FuelLog(
          id: 'f1',
          userId: 'u1',
          vehicleId: 'v1',
          runId: 1,
          date: '2026-12-04',
          fuelType: 'Diesel',
          fuelCost: 1800,
          litersToFill: 20,
          fromOdometer: 10000,
          fuelFillFlag: 'F',
          stationName: 'HPCL',
        ),
      ];
      const service = [
        ServiceLog(
          id: 's1',
          userId: 'u1',
          vehicleId: 'v1',
          serviceDate: '2026-12-05',
          serviceType: 'General Repair',
          serviceName: 'Coolant Topup',
          odometer: 10100,
          totalCost: 250,
        ),
      ];

      final multiCsv = CsvService.exportMultiCategoryReportCsv(
        includeFuel: true,
        includeService: true,
        includeTrips: true,
        fuelLogs: fuel,
        serviceLogs: service,
        trips: filteredAll,
        vehicle: vehicle,
        tripBreakdownsById: breakdowns,
      );
      expect(multiCsv, contains('# FUEL LOGS'));
      expect(multiCsv, contains('# SERVICE LOGS'));
      expect(multiCsv, contains('# TRIPS'));
      expect(multiCsv, contains('"Port, ""North"" Run"'));

      // Multi-page PDF with 28 trips & Unicode sanitization (→, ₹, –)
      final manyTrips = List<Trip>.generate(
        28,
        (i) => Trip(
          id: 'tm_$i',
          userId: 'u1',
          vehicleId: 'v1',
          tripName: 'Trip #${i + 1} – Chennai → Vellore ₹500',
          startLocation: 'Chennai',
          startOdometer: 10000.0 + (i * 50),
          endOdometer: 10045.0 + (i * 50),
          status: TripStatus.closed,
          computedUsedFuelCost: 300.0,
          startedAt: DateTime(2026, 12, 1).add(Duration(hours: i)),
        ),
      );
      final pdfBytes = await ReportService.generatePdf(
        vehicleName: 'Bolero – TN01 ₹',
        range: ReportDateRange(
          from: DateTime(2026, 12, 1),
          to: DateTime(2026, 12, 31),
        ),
        includeFuel: true,
        includeService: true,
        includeTrips: true,
        fuelLogs: fuel,
        serviceLogs: service,
        trips: manyTrips,
      );
      expect(pdfBytes.length, greaterThan(1500));
      expect(utf8.decode(pdfBytes.sublist(0, 5), allowMalformed: true), '%PDF-');
    });

    test('PROD-01 & PROD-02: EnvProd configures isolated PROD endpoints/keys & AuthProvider blocks guest mode when !isDev', () {
      addTearDown(EnvDev.init);

      EnvProd.init();
      expect(AppConfig.isDev, isFalse);
      expect(AppConfig.flavor, 'prod');
      expect(AppConfig.appName, 'Tadren');
      expect(AppConfig.supabaseUrl, contains('hjprefmnofrqyjocihto'));
      expect(AppConfig.supabaseUrl, isNot(contains('qjwuajdcyrdlnjplvtsr')));
      expect(AppConfig.supabaseAnonKey, isNot(contains('GPeXnnny')));
      expect(AppConfig.googleWebClientId, startsWith('376743404421-'));
      expect(AppConfig.googleWebClientId, isNot(contains('m2qcvgn1r17rkefqdl541o7lh8q8fnrn')));

      final auth = AuthProvider();
      auth.continueAsGuest();
      expect(auth.isGuest, isFalse);
      expect(auth.isAuthenticated, isFalse);

      // Verify PROD entry point & Firebase google-services isolation on disk
      final mainDart = File('lib/main.dart').readAsStringSync();
      final mainProdDart = File('lib/main_prod.dart').readAsStringSync();
      final envProdDart = File('lib/config/env_prod.dart').readAsStringSync();
      final googleServices =
          File('android/app/src/prod/google-services.json').readAsStringSync();

      expect(mainDart, contains('main_prod.dart'));
      expect(mainProdDart, contains('EnvProd.init()'));
      expect(envProdDart, contains('hjprefmnofrqyjocihto'));
      expect(envProdDart, isNot(contains('qjwuajdcyrdlnjplvtsr')));
      expect(envProdDart, isNot(contains('GPeXnnny')));
      expect(googleServices, contains('"project_id": "tadren-prod"'));
      expect(googleServices, contains('"package_name": "com.fuellogger.app"'));
    });
  });

  group('Milestone 12 Widget & Visual QA Tests (360dp / 1.3x Dark & Light)', () {
    testWidgets('UX-12.1 & UX-12.2: UtilitiesView days Left badges, lowest Insurance days & _MatteFuelCardGauge over-limit', (tester) async {
      final now = DateTime.now();
      await CacheService.saveCachedVehicles([
        Vehicle(
          id: 'v1',
          userId: '',
          name: 'Tata Ace Gold',
          isActive: true,
          pucExpiryDate: _isoDate(now.add(const Duration(days: 120))),
          fcValidTo: _isoDate(now.add(const Duration(days: 1))),
          roadTaxValidFrom: _isoDate(now.subtract(const Duration(days: 300))),
          roadTaxValidTo: _isoDate(now), // TODAY
        ),
      ]);
      await CacheService.saveCachedInsurances('v1', [
        VehicleInsurance(
          id: 'i_exp',
          userId: '',
          vehicleId: 'v1',
          insuranceName: 'Old Policy',
          validFrom: _isoDate(now.subtract(const Duration(days: 400))),
          validTo: _isoDate(now.subtract(const Duration(days: 10))),
        ),
        VehicleInsurance(
          id: 'i_long',
          userId: '',
          vehicleId: 'v1',
          insuranceName: 'HDFC Renewal',
          validFrom: _isoDate(now),
          validTo: _isoDate(now.add(const Duration(days: 180))),
        ),
        VehicleInsurance(
          id: 'i_soon',
          userId: '',
          vehicleId: 'v1',
          insuranceName: 'ICICI Current',
          validFrom: _isoDate(now.subtract(const Duration(days: 350))),
          validTo: _isoDate(now.add(const Duration(days: 8))),
        ),
      ]);
      await CacheService.saveCachedPermits('v1', [
        VehiclePermit(
          id: 'p_exp',
          userId: '',
          vehicleId: 'v1',
          permitFor: 'State Permit',
          validFrom: _isoDate(now.subtract(const Duration(days: 60))),
          validTo: _isoDate(now.subtract(const Duration(days: 3))),
        ),
      ]);
      await CacheService.saveCachedDrivingLicences([
        DrivingLicence(
          id: 'dl1',
          userId: '',
          licenceNo: 'TN01 20200012345',
          remark: 'Arun',
          validFrom: _isoDate(now.subtract(const Duration(days: 300))),
          validTo: _isoDate(now.add(const Duration(days: 400))),
        ),
      ]);
      await CacheService.saveCachedFuelCards([
        FuelCard(
          id: 'fc1',
          userId: '',
          cardName: 'HPCL Fleet',
          cardLimit: 5000,
          limitUsed: 5450,
          isPrimary: true,
          resetDayOfMonth: 15,
          allowOverlimit: true,
          lastResetAt: now,
        ),
      ]);

      final garage = GarageProvider();

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final mode in [ThemeMode.dark, ThemeMode.light]) {
        final c = mode == ThemeMode.dark
            ? AppSemanticColors.dark
            : AppSemanticColors.light;

        await tester.pumpWidget(
          _wrapM12(
            garage: garage,
            themeMode: mode,
            textScale: 1.3,
            child: const UtilitiesView(),
          ),
        );
        await tester.pump();

        expect(find.text('120 days Left'), findsOneWidget);
        expect(find.text('8 days Left'), findsOneWidget);
        expect(find.text('180 days Left'), findsNothing);
        expect(find.text('1 day Left'), findsOneWidget);
        expect(find.text('TODAY'), findsOneWidget);
        expect(find.text('EXP'), findsOneWidget);

        final pucText = tester.widget<Text>(find.text('120 days Left'));
        expect(pucText.style?.color, c.textSecondary);

        final insText = tester.widget<Text>(find.text('8 days Left'));
        expect(insText.style?.color, c.costAmber);

        final fcText = tester.widget<Text>(find.text('1 day Left'));
        expect(fcText.style?.color, c.costAmber);

        final rtText = tester.widget<Text>(find.text('TODAY'));
        expect(rtText.style?.color, c.costAmber);

        final permText = tester.widget<Text>(find.text('EXP'));
        expect(permText.style?.color, c.accentPrimary);

        // _MatteFuelCardGauge over-limit negative balance & Signal Red pill
        expect(find.text('-₹450'), findsOneWidget);
        expect(find.text('OVER LIMIT • RESET 15TH'), findsOneWidget);
        final remText = tester.widget<Text>(find.text('-₹450'));
        expect(remText.style?.color, c.accentPrimary);
        expect(tester.takeException(), isNull);
      }

      // Render crisp 1.0x Dark visual verification screenshot
      final shotKey = GlobalKey();
      await tester.pumpWidget(
        _wrapM12(
          garage: garage,
          themeMode: ThemeMode.dark,
          textScale: 1.0,
          repaintKey: shotKey,
          child: const UtilitiesView(),
        ),
      );
      await _captureShot(tester, shotKey, 'utilities_m12_dark.png');

      // When all insurance policies are expired, badge displays 'EXP' in accentPrimary
      await CacheService.saveCachedInsurances('v1', [
        VehicleInsurance(
          id: 'i_exp_only',
          userId: '',
          vehicleId: 'v1',
          insuranceName: 'Expired Only',
          validFrom: _isoDate(now.subtract(const Duration(days: 400))),
          validTo: _isoDate(now.subtract(const Duration(days: 5))),
        ),
      ]);
      final garageExpired = GarageProvider();
      await tester.pumpWidget(
        _wrapM12(
          garage: garageExpired,
          themeMode: ThemeMode.dark,
          child: const UtilitiesView(),
        ),
      );
      await tester.pump();
      expect(find.text('EXP'), findsNWidgets(2)); // Insurance + Permits
    });

    testWidgets('UX-12.1: InsuranceView renders _InsuranceStatusBanner and sorts policies soonest-first at 360dp / 1.3x', (tester) async {
      final now = DateTime.now();
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Royal Enfield', isActive: true),
      ]);
      await CacheService.saveCachedInsurances('v1', [
        VehicleInsurance(
          id: 'i_far',
          userId: '',
          vehicleId: 'v1',
          insuranceName: 'Bajaj Allianz Renewal',
          validFrom: _isoDate(now),
          validTo: _isoDate(now.add(const Duration(days: 180))),
        ),
        VehicleInsurance(
          id: 'i_exp',
          userId: '',
          vehicleId: 'v1',
          insuranceName: 'Expired Shield',
          validFrom: _isoDate(now.subtract(const Duration(days: 380))),
          validTo: _isoDate(now.subtract(const Duration(days: 5))),
        ),
        VehicleInsurance(
          id: 'i_soon',
          userId: '',
          vehicleId: 'v1',
          insuranceName: 'ICICI Lombard Current',
          validFrom: _isoDate(now.subtract(const Duration(days: 350))),
          validTo: _isoDate(now.add(const Duration(days: 7))),
        ),
      ]);
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final mode in [ThemeMode.dark, ThemeMode.light]) {
        await tester.pumpWidget(
          _wrapM12(
            garage: garage,
            themeMode: mode,
            textScale: 1.3,
            child: const InsuranceView(),
          ),
        );
        await tester.pump();

        expect(find.text('EXPIRING SOON'), findsOneWidget);
        expect(find.text('7 days Left'), findsOneWidget);
        expect(find.text('ICICI Lombard Current • 7 days Left'), findsOneWidget);
        expect(find.textContaining('Lowest validity across 3 policies'), findsOneWidget);

        final soonY = tester.getTopLeft(find.text('ICICI Lombard Current')).dy;
        final farYTop = tester.getTopLeft(find.text('Bajaj Allianz Renewal')).dy;
        expect(soonY < farYTop, isTrue);

        await tester.scrollUntilVisible(
          find.text('Expired Shield'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        final farYScrolled =
            tester.getTopLeft(find.text('Bajaj Allianz Renewal')).dy;
        final expY = tester.getTopLeft(find.text('Expired Shield')).dy;
        expect(farYScrolled < expY, isTrue);
        expect(tester.takeException(), isNull);
      }

      final shotKey = GlobalKey();
      await tester.pumpWidget(
        _wrapM12(
          garage: garage,
          themeMode: ThemeMode.light,
          textScale: 1.0,
          repaintKey: shotKey,
          child: const InsuranceView(),
        ),
      );
      await _captureShot(tester, shotKey, 'insurance_m12_light.png');

      // Open Add Insurance Policy sheet at 360dp / 1.3x and verify zero overflow
      await tester.pumpWidget(
        _wrapM12(
          garage: garage,
          themeMode: ThemeMode.light,
          textScale: 1.3,
          child: const InsuranceView(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add Insurance Policy'));
      await tester.pumpAndSettle();
      expect(find.text('Insurance Name *'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('UX-12.2: FuelCardsView shows OVER LIMIT pill, -₹450 red text, Allow Over-Limit toggle & editor validation', (tester) async {
      final now = DateTime.now();
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Civic', isActive: true),
      ]);
      await CacheService.saveCachedFuelCards([
        FuelCard(
          id: 'card_1',
          userId: '',
          cardName: 'HPCL Fleet',
          cardLimit: 5000,
          limitUsed: 5450,
          isPrimary: true,
          resetDayOfMonth: 15,
          allowOverlimit: true,
          lastResetAt: now,
        ),
        FuelCard(
          id: 'card_2',
          userId: '',
          cardName: 'BPCL Petro',
          cardLimit: 3000,
          limitUsed: 1750,
          isPrimary: false,
          resetDayOfMonth: 1,
          allowOverlimit: false,
          lastResetAt: now,
        ),
      ]);
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final mode in [ThemeMode.dark, ThemeMode.light]) {
        final c = mode == ThemeMode.dark
            ? AppSemanticColors.dark
            : AppSemanticColors.light;

        await tester.pumpWidget(
          _wrapM12(
            garage: garage,
            themeMode: mode,
            textScale: 1.3,
            child: const FuelCardsView(),
          ),
        );
        await tester.pump();

        expect(find.text('OVER LIMIT'), findsOneWidget);
        expect(find.text('-₹450'), findsOneWidget);
        expect(find.text('₹1,250'), findsOneWidget);
        expect(find.text('Allow Over-Limit'), findsNWidgets(2));
        expect(
          tester.widget<Text>(find.text('-₹450')).style?.color,
          c.accentPrimary,
        );
        expect(tester.takeException(), isNull);
      }

      // Render crisp 1.0x Dark screenshot before mutations
      final shotKey = GlobalKey();
      await tester.pumpWidget(
        _wrapM12(
          garage: garage,
          themeMode: ThemeMode.dark,
          textScale: 1.0,
          repaintKey: shotKey,
          child: const FuelCardsView(),
        ),
      );
      await _captureShot(tester, shotKey, 'fuel_cards_overlimit_dark.png');

      // Re-mount at 360dp / 1.3x so inline toggle & _FuelCardEditorSheet (incl. reset dropdown) are verified at 1.3x
      await tester.pumpWidget(
        _wrapM12(
          garage: garage,
          themeMode: ThemeMode.dark,
          textScale: 1.3,
          child: const FuelCardsView(),
        ),
      );
      await tester.pumpAndSettle();

      // Inline switch toggle on BPCL Petro enables allowOverlimit
      final switches = find.byType(Switch);
      expect(switches, findsNWidgets(2));
      expect(tester.widget<Switch>(switches.last).value, isFalse);
      await tester.tap(switches.last);
      await tester.pumpAndSettle();
      expect(garage.fuelCardById('card_2')!.allowOverlimit, isTrue);

      // Open Add Fuel Card editor sheet & verify Allow Over-Limit guidance/save
      await tester.ensureVisible(find.text('Add Fuel Card'));
      await tester.tap(find.text('Add Fuel Card'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Card Name *'),
        'IOCL XtraRewards',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Monthly Limit (₹) *'),
        '2000',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Already Used (₹)'),
        '2400',
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Already Used exceeds Monthly Limit. Enable Allow Over-Limit below or reduce Already Used.',
        ),
        findsOneWidget,
      );

      // Toggle Allow Over-Limit switch in editor and save
      final editorSwitch = find.widgetWithText(SwitchListTile, 'Allow Over-Limit');
      await tester.ensureVisible(editorSwitch);
      await tester.tap(editorSwitch);
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Already Used exceeds Monthly Limit. Enable Allow Over-Limit below or reduce Already Used.',
        ),
        findsNothing,
      );

      await tester.ensureVisible(find.text('Save Fuel Card'));
      await tester.tap(find.text('Save Fuel Card'));
      await tester.pumpAndSettle();

      final created = garage.fuelCards.firstWhere(
        (c) => c.cardName == 'IOCL XtraRewards',
      );
      expect(created.allowOverlimit, isTrue);
      expect(created.remaining, -400.0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('UX-12.2: UploadView shows negative -₹ balance in selector, blocks !allowOverlimit exceed & allows allowOverlimit', (tester) async {
      final now = DateTime.now();
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Duke', isActive: true),
      ]);
      await CacheService.saveCachedFuelCards([
        FuelCard(
          id: 'card_strict',
          userId: '',
          cardName: 'Strict Card',
          cardLimit: 1000,
          limitUsed: 700,
          isPrimary: true,
          allowOverlimit: false,
          lastResetAt: now,
        ),
        FuelCard(
          id: 'card_flex',
          userId: '',
          cardName: 'Flex Card',
          cardLimit: 1000,
          limitUsed: 1250,
          isPrimary: false,
          allowOverlimit: true,
          lastResetAt: now,
        ),
      ]);
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrapM12(
          garage: garage,
          themeMode: ThemeMode.dark,
          child: const UploadView(),
        ),
      );
      await tester.pumpAndSettle();

      // Open Fuel Card selector & verify -₹250 negative balance on Flex Card
      await tester.tap(find.text('Fuel Card'));
      await tester.pumpAndSettle();
      final flexItemFinder = find.textContaining('Flex Card (-₹250)', findRichText: true);
      expect(flexItemFinder, findsOneWidget);

      // Pick Strict Card (₹300 remaining)
      await tester.tap(find.textContaining('Strict Card (₹300)', findRichText: true));
      await tester.pumpAndSettle();

      // Enter Cost = 500, Litres = 5, Odometer = 1200 via custom cockpit keypad
      await tester.tap(find.byKey(const Key('keypad_5')));
      await tester.tap(find.byKey(const Key('keypad_0')));
      await tester.tap(find.byKey(const Key('keypad_0')));
      await tester.tap(find.text('LITRES (L) *'));
      await tester.pump();
      await tester.tap(find.byKey(const Key('keypad_5')));
      await tester.tap(find.text('ODOMETER (KM) *'));
      await tester.pump();
      await tester.tap(find.byKey(const Key('keypad_1')));
      await tester.tap(find.byKey(const Key('keypad_2')));
      await tester.tap(find.byKey(const Key('keypad_0')));
      await tester.tap(find.byKey(const Key('keypad_0')));
      await tester.pump();

      await tester.tap(find.text('Mark Fill-Up'));
      await tester.pumpAndSettle();

      // Blocked cleanly with error snackbar & no log saved
      expect(
        find.textContaining('Exceeds Strict Card monthly limit'),
        findsOneWidget,
      );
      expect(garage.fuelLogs, isEmpty);
      expect(garage.fuelCardById('card_strict')!.limitUsed, 700.0);

      // Clear floating snackbar before tapping Mark Fill-Up again
      ScaffoldMessenger.of(tester.element(find.byType(UploadView)))
          .hideCurrentSnackBar();
      await tester.pumpAndSettle();

      // Now switch to Flex Card (allowOverlimit: true, currently -₹250) and submit same ₹500 fill-up
      await tester.tap(find.textContaining('Strict Card', findRichText: true).first);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Flex Card (-₹250)', findRichText: true));
      await tester.pumpAndSettle();

      // Selected chip displays -₹250 in Signal Red
      final chipRemText = tester.widget<Text>(find.text('-₹250'));
      expect(chipRemText.style?.color, AppSemanticColors.dark.accentPrimary);

      await tester.tap(find.text('Mark Fill-Up'));
      await tester.pumpAndSettle();

      expect(garage.fuelLogs.length, 1);
      expect(garage.fuelCardById('card_flex')!.limitUsed, 1750.0);
      expect(garage.fuelCardById('card_flex')!.remaining, -750.0);
    });

    testWidgets('UX-12.3: ReportsView multi-select FilterChips (Fuel, Service, Trips) & last-chip guard at 360dp / 1.3x', (tester) async {
      final now = DateTime.now();
      final ym = DateFormat('yyyy-MM').format(now);
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Bolero', isActive: true),
      ]);
      await CacheService.saveCachedLogs('v1', [
        FuelLog(
          id: 'f1',
          userId: '',
          vehicleId: 'v1',
          runId: 1,
          date: '$ym-01',
          fuelType: 'Diesel',
          fuelCost: 1500,
          litersToFill: 15,
          fromOdometer: 1000,
          fuelFillFlag: 'F',
        ),
        FuelLog(
          id: 'f2',
          userId: '',
          vehicleId: 'v1',
          runId: 2,
          date: _isoDate(now),
          fuelType: 'Diesel',
          fuelCost: 1600,
          litersToFill: 16,
          fromOdometer: 1200,
          fuelFillFlag: 'F',
        ),
      ]);
      await CacheService.saveCachedServiceLogs('v1', [
        ServiceLog(
          id: 's1',
          userId: '',
          vehicleId: 'v1',
          serviceDate: _isoDate(now),
          serviceType: 'General Repair',
          odometer: 1250,
          totalCost: 850,
        ),
      ]);
      await CacheService.saveCachedTrips('v1', [
        Trip(
          id: 't1',
          userId: '',
          vehicleId: 'v1',
          tripName: 'Highway Run',
          startLocation: 'City',
          startOdometer: 1000,
          endOdometer: 1200,
          status: TripStatus.closed,
          startedAt: DateTime(now.year, now.month, 1, 9, 0),
        ),
        Trip(
          id: 't2',
          userId: '',
          vehicleId: 'v1',
          tripName: 'Return Run',
          startLocation: 'Hub',
          startOdometer: 1200,
          status: TripStatus.open,
          startedAt: now,
        ),
      ]);
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final mode in [ThemeMode.dark, ThemeMode.light]) {
        await tester.pumpWidget(
          _wrapM12(
            garage: garage,
            themeMode: mode,
            textScale: 1.3,
            child: const ReportsView(),
          ),
        );
        await tester.pump();

        for (final label in ['Fuel', 'Service', 'Trips']) {
          final chip = find.widgetWithText(FilterChip, label);
          expect(chip, findsOneWidget);
          expect(tester.widget<FilterChip>(chip).selected, isTrue);
        }
        expect(find.textContaining('2 fuel + 1 service + 2 trips matched'), findsOneWidget);
        await tester.tap(find.text('From – To'));
        await tester.pumpAndSettle();
        expect(find.textContaining('From '), findsWidgets);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('This Month'));
        await tester.pumpAndSettle();
      }

      // Render Swiss Light verification screenshot
      final shotKey = GlobalKey();
      await tester.pumpWidget(
        _wrapM12(
          garage: garage,
          themeMode: ThemeMode.light,
          textScale: 1.0,
          repaintKey: shotKey,
          child: const ReportsView(),
        ),
      );
      await _captureShot(tester, shotKey, 'reports_m12_light.png');

      // Test toggling Fuel off, Service off, and last-chip guard on Trips
      await tester.tap(find.widgetWithText(FilterChip, 'Fuel'));
      await tester.pumpAndSettle();
      expect(find.textContaining('1 service + 2 trips matched'), findsOneWidget);
      expect(find.textContaining('2 fuel'), findsNothing);

      await tester.tap(find.widgetWithText(FilterChip, 'Service'));
      await tester.pumpAndSettle();
      expect(find.textContaining('2 trips matched'), findsOneWidget);
      expect(find.textContaining('1 service'), findsNothing);

      // Tapping Trips (the last remaining chip) must block and show snackbar
      await tester.tap(find.widgetWithText(FilterChip, 'Trips'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<FilterChip>(find.widgetWithText(FilterChip, 'Trips')).selected,
        isTrue,
      );
      expect(
        find.text('Select at least one category to export.'),
        findsOneWidget,
      );
    });

    testWidgets('UX-12.4: UserGuideSheet renders all 7 v3.5 sections cleanly at 360dp / 1.3x in Dark & Light', (tester) async {
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final mode in [ThemeMode.dark, ThemeMode.light]) {
        await tester.pumpWidget(
          _wrapM12(
            garage: garage,
            themeMode: mode,
            textScale: 1.3,
            child: const Scaffold(body: UserGuideSheet()),
          ),
        );
        await tester.pump();

        expect(find.text('User Guide & FAQs'), findsOneWidget);
        expect(find.text('1. Fuel Cycles (F vs. P)'), findsOneWidget);
        expect(find.text('2. Service Logs & Due Reminders'), findsOneWidget);
        expect(find.text('3. Trips Cost Accounting'), findsOneWidget);
        expect(find.text('4. Utilities Glovebox & Compliance'), findsOneWidget);
        expect(find.text('5. Fuel Cards & Over-Limit Tracking'), findsOneWidget);
        expect(find.text('6. Reports & CSV Import/Export'), findsOneWidget);
        expect(find.text('7. Cloud Sync, Themes & Gesture Refresh'), findsOneWidget);
        expect(find.text('Monthly Resets & Allow Over-Limit Toggle'), findsOneWidget);
        expect(find.textContaining('Allow Over-Limit'), findsNWidgets(2));
        expect(find.textContaining('Tachometer Pull-to-Refresh'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('PROD-01: LoginView hides Continue as Guest (Offline) when AppConfig.isDev == false', (tester) async {
      addTearDown(EnvDev.init);
      final garage = GarageProvider();
      final auth = AuthProvider();

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      // DEV shows guest CTA
      EnvDev.init();
      expect(AppConfig.isDev, isTrue);
      await tester.pumpWidget(
        _wrapM12(garage: garage, auth: auth, child: const LoginView()),
      );
      await tester.pump();
      expect(find.text('Continue as Guest (Offline)'), findsOneWidget);

      // PROD hides guest CTA and keeps auth actions intact
      AppConfig.isDev = false;
      await tester.pumpWidget(
        _wrapM12(garage: garage, auth: auth, child: const LoginView()),
      );
      await tester.pump();
      expect(find.text('Continue as Guest (Offline)'), findsNothing);
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.text('Continue with Email'), findsOneWidget);
      expect(find.text('Create account'), findsOneWidget);
      expect(tester.takeException(), isNull);

      auth.continueAsGuest();
      expect(auth.isGuest, isFalse);
      expect(auth.isAuthenticated, isFalse);
    });
  });
}
