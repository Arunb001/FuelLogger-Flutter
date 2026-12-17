import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fuel_logger/config/env_dev.dart';
import 'package:fuel_logger/config/version.dart';
import 'package:fuel_logger/models/fuel_log.dart';
import 'package:fuel_logger/models/service_log.dart';
import 'package:fuel_logger/models/trip.dart';
import 'package:fuel_logger/models/vehicle.dart';
import 'package:fuel_logger/providers/auth_provider.dart';
import 'package:fuel_logger/providers/garage_provider.dart';
import 'package:fuel_logger/providers/theme_provider.dart';
import 'package:fuel_logger/services/cache_service.dart';
import 'package:fuel_logger/services/notification_service.dart';
import 'package:fuel_logger/theme/app_theme.dart';
import 'package:fuel_logger/views/calculations/calculations_view.dart';
import 'package:fuel_logger/views/home/home_view.dart';
import 'package:fuel_logger/views/logs/logs_view.dart';
import 'package:fuel_logger/views/settings/settings_view.dart';
import 'package:fuel_logger/views/shell/main_shell.dart';
import 'package:fuel_logger/views/upload/upload_view.dart';
import 'package:fuel_logger/views/utilities/utilities_view.dart';

Widget _wrapM14({
  required GarageProvider garage,
  ThemeMode themeMode = ThemeMode.dark,
  double textScale = 1.0,
  required Widget child,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<GarageProvider>.value(value: garage),
      ChangeNotifierProvider<ThemeProvider>.value(value: ThemeProvider()),
      ChangeNotifierProvider<AuthProvider>.value(value: AuthProvider()),
    ],
    child: MaterialApp(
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
    ),
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    EnvDev.init();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await CacheService.init();
    NotificationService.resetSessionDedupeForTest();
  });

  group('Milestone 14 — Simple UI Redesign & v3.6.0+39', () {
    test('Version bumped to 3.6.1 (40) and Vehicle.isCommercial serialization', () async {
      expect(AppVersion.appVersion, '3.6.1');
      expect(AppVersion.buildNumber, 40);
      expect(AppVersion.display, 'Tadren - 3.6.1 (40)');

      final vDefault = Vehicle.fromJson(const {
        'id': 'v1',
        'user_id': 'u1',
        'name': 'Duke 390',
      });
      expect(vDefault.isCommercial, isFalse);

      final vComm = Vehicle.fromJson(const {
        'id': 'v2',
        'user_id': 'u1',
        'name': 'Dost Strong',
        'is_commercial': true,
      });
      expect(vComm.isCommercial, isTrue);
      expect(vComm.toJson()['is_commercial'], isTrue);

      await CacheService.saveCachedVehicles([vDefault]);
      final garage = GarageProvider();
      await garage.setActiveVehicleCommercial(true);
      expect(garage.activeVehicle?.isCommercial, isTrue);
    });

    testWidgets('UI-14.1 & UI-14.2: Settings Vehicles & Garage sheet + Commercial gating in Utilities',
        (tester) async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Duke 390', isActive: true),
      ]);
      final garage = GarageProvider();

      // Personal vehicle hides Road Tax & Permits in UtilitiesView
      await tester.pumpWidget(
        _wrapM14(garage: garage, child: const Scaffold(body: UtilitiesView())),
      );
      await tester.pump();
      expect(find.text('REPORTS & BACKUP'), findsOneWidget);
      expect(find.text('Road Tax (Commercial)'), findsNothing);
      expect(find.text('Permits (Commercial)'), findsNothing);

      // SettingsView shows Vehicles & Garage row & opens sheet with Commercial Vehicle switch
      await tester.pumpWidget(
        _wrapM14(garage: garage, child: const SettingsView()),
      );
      await tester.pump();
      expect(find.byKey(const Key('settings_row_vehicles')), findsOneWidget);
      expect(find.text('Vehicles & Garage'), findsOneWidget);

      await tester.tap(find.byKey(const Key('settings_row_vehicles')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('vehicle_commercial_switch')), findsOneWidget);

      await tester.tap(find.byKey(const Key('vehicle_commercial_switch')));
      await tester.pumpAndSettle();
      expect(garage.activeVehicle?.isCommercial, isTrue);

      // After enabling Commercial Vehicle, UtilitiesView shows Road Tax & Permits
      await tester.pumpWidget(
        _wrapM14(garage: garage, child: const Scaffold(body: UtilitiesView())),
      );
      await tester.pump();
      expect(find.text('COMMERCIAL & REPORTS'), findsOneWidget);
      expect(find.text('Road Tax (Commercial)'), findsOneWidget);
      expect(find.text('Permits (Commercial)'), findsOneWidget);
    });

    testWidgets('UI-14.3: UploadView hides single-grade fuel chips & shows More Details',
        (tester) async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Duke', isActive: true),
      ]);
      await CacheService.saveCachedFuelTypes(['Standard / Unleaded']);
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrapM14(garage: garage, child: const Scaffold(body: UploadView())),
      );
      await tester.pump();

      expect(find.byTooltip('Manage Fuel Types'), findsNothing);
      expect(find.textContaining('More Details (Station, Notes, #'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('UI-14.4, UI-14.5 & UI-14.6: Home AppBar switcher + RecentActivityCard, 6-cell Insights, History tab',
        (tester) async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Duke 390', isActive: true),
      ]);
      await CacheService.saveCachedFuelTypes(['Standard / Unleaded']);
      await CacheService.saveCachedLogs('v1', [
        FuelLog(
          id: 'l1',
          userId: '',
          vehicleId: 'v1',
          runId: 1,
          date: '2026-12-10',
          fuelType: 'Standard / Unleaded',
          fuelCost: 500,
          litersToFill: 5.0,
          fromOdometer: 1000,
          calculatedMileage: 40.0,
        ),
      ]);
      await CacheService.saveCachedServiceLogs('v1', [
        const ServiceLog(
          id: 's1',
          userId: '',
          vehicleId: 'v1',
          serviceDate: '2026-12-12',
          odometer: 1100,
          serviceType: 'Chain Lube',
          totalCost: 350,
        ),
      ]);
      await CacheService.saveCachedTrips('v1', [
        Trip(
          id: 't1',
          userId: '',
          vehicleId: 'v1',
          tripName: 'Nandi Run',
          startLocation: 'Bengaluru',
          startOdometer: 1120,
          endOdometer: 1240,
          status: TripStatus.closed,
          startedAt: DateTime(2026, 12, 15),
        ),
      ]);
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      // HomeView: AppBar vehicle pill & single _RecentActivityCard showing latest Trip
      await tester.pumpWidget(
        _wrapM14(
          garage: garage,
          textScale: 1.3,
          child: const Scaffold(body: HomeView()),
        ),
      );
      await tester.pump();
      expect(find.text('Tadren'), findsOneWidget);
      expect(find.byKey(const Key('home_appbar_vehicle_pill')), findsOneWidget);
      expect(find.byKey(const Key('home_recent_activity_card')), findsOneWidget);
      expect(find.text('LATEST TRIP'), findsOneWidget);
      expect(find.text('Nandi Run'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // CalculationsView: 6-cell OVERALL TELEMETRY & hides single-grade Comparison/Breakdown
      await tester.pumpWidget(
        _wrapM14(
          garage: garage,
          textScale: 1.3,
          child: const Scaffold(body: CalculationsView()),
        ),
      );
      await tester.pump();
      expect(find.text('TOTAL DISTANCE'), findsOneWidget);
      expect(find.text('BEST MILEAGE'), findsOneWidget);
      expect(find.text('LATEST MILEAGE'), findsNothing);
      expect(find.text('LOWEST MILEAGE'), findsNothing);
      expect(find.text('FUEL GRADE COMPARISON'), findsNothing);
      expect(find.text('BREAKDOWN BY FUEL GRADE'), findsNothing);
      expect(tester.takeException(), isNull);

      // LogsView & MainShell: History label instead of Marks
      await tester.pumpWidget(
        _wrapM14(garage: garage, child: const LogsView()),
      );
      await tester.pump();
      expect(find.text('History'), findsOneWidget);
      expect(find.text('Marks'), findsNothing);

      await tester.pumpWidget(
        _wrapM14(garage: garage, child: const MainShell()),
      );
      await tester.pump();
      expect(find.text('History'), findsOneWidget);
      expect(find.text('Marks'), findsNothing);
    });
  });
}
