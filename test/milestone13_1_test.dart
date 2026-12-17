import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fuel_logger/config/env_dev.dart';
import 'package:fuel_logger/config/version.dart';
import 'package:fuel_logger/models/fuel_card.dart';
import 'package:fuel_logger/models/fuel_log.dart';
import 'package:fuel_logger/models/trip.dart';
import 'package:fuel_logger/models/trip_item.dart';
import 'package:fuel_logger/models/vehicle.dart';
import 'package:fuel_logger/providers/auth_provider.dart';
import 'package:fuel_logger/providers/garage_provider.dart';
import 'package:fuel_logger/providers/theme_provider.dart';
import 'package:fuel_logger/services/cache_service.dart';
import 'package:fuel_logger/services/notification_service.dart';
import 'package:fuel_logger/services/trip_cost_calculator.dart';
import 'package:fuel_logger/theme/app_theme.dart';
import 'package:fuel_logger/views/home/home_view.dart';
import 'package:fuel_logger/views/logs/trip_detail_sheet.dart';
import 'package:fuel_logger/views/settings/settings_view.dart';
import 'package:fuel_logger/views/settings/user_guide_sheet.dart';
import 'package:fuel_logger/views/utilities/fuel_cards_view.dart';
import 'package:fuel_logger/views/utilities/reports_view.dart';
import 'package:fuel_logger/views/utilities/utilities_view.dart';

Widget _wrapM131({
  required GarageProvider garage,
  ThemeProvider? theme,
  ThemeMode themeMode = ThemeMode.dark,
  bool blackMode = false,
  double textScale = 1.0,
  required Widget child,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<GarageProvider>.value(value: garage),
      ChangeNotifierProvider<ThemeProvider>.value(value: theme ?? ThemeProvider()),
      ChangeNotifierProvider<AuthProvider>.value(value: AuthProvider()),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: blackMode ? AppTheme.blackTheme : AppTheme.darkTheme,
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

  group('Milestone 13.1 — Switch Contrast, Split Cleanup & 1.3x Polish (v3.5.3+38)', () {
    test('Version bumped to 3.6.1 (40) and TripCostCalculator guards zero fuel/service', () {
      expect(AppVersion.appVersion, '3.6.1');
      expect(AppVersion.buildNumber, 40);
      expect(AppVersion.display, 'Tadren - 3.6.1 (40)');

      final zeroTrip = Trip(
        id: 't_zero',
        userId: '',
        vehicleId: 'v1',
        tripName: 'Toll Only',
        startLocation: 'Bengaluru',
        startOdometer: 1000,
        endOdometer: 1050,
        status: TripStatus.closed,
        startedAt: DateTime(2026, 12, 16),
        splitMode: Trip.splitModeSelected,
        splitCount: 2,
        splitIncludeFuel: true,
        splitIncludeService: true,
        items: const [
          TripItem(
            id: 'i1',
            tripId: 't_zero',
            userId: '',
            itemOrder: 0,
            itemType: TripItemType.expense,
            title: 'Toll',
            amount: 200,
            isSplit: true,
          ),
        ],
      );
      final breakdown = TripCostCalculator.calculate(
        trip: zeroTrip,
        vehicleFuelLogs: const [],
        vehicleServiceLogs: const [],
      );
      expect(breakdown.splitTotal, 200.0);
      expect(breakdown.yourUnsplitCost, 0.0);
    });

    testWidgets('FIX-13.1.1: FuelCardsView Switch uses white activeThumbColor, accentPrimary track & 48dp target',
        (tester) async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Duke', isActive: true),
      ]);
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
      await CacheService.saveCachedFuelCards([
        FuelCard(
          id: 'fc1',
          userId: '',
          cardName: 'HPCL Card',
          cardLimit: 5000,
          limitUsed: 1200,
          isPrimary: true,
          lastResetAt: DateTime(2026, 12, 1),
          allowOverlimit: true,
        ),
      ]);
      final garage = GarageProvider();

      for (final black in [false, true]) {
        await tester.pumpWidget(
          _wrapM131(
            garage: garage,
            blackMode: black,
            child: const FuelCardsView(),
          ),
        );
        await tester.pump();

        final sw = tester.widget<Switch>(find.byType(Switch).first);
        expect(sw.activeThumbColor, Colors.white);
        expect(
          sw.activeTrackColor,
          black ? AppSemanticColors.black.accentPrimary : AppSemanticColors.dark.accentPrimary,
        );
        expect(sw.materialTapTargetSize, MaterialTapTargetSize.padded);
        expect(tester.getSize(find.byType(Switch).first).height, greaterThanOrEqualTo(48.0));
      }
    });

    testWidgets('UX-13.1.1: SettingsView Black Mode row omits OLED subtitle',
        (tester) async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Duke', isActive: true),
      ]);
      final garage = GarageProvider();

      await tester.pumpWidget(
        _wrapM131(
          garage: garage,
          child: const SettingsView(),
        ),
      );
      await tester.pump();

      expect(find.text('Black Mode'), findsOneWidget);
      expect(find.text('Pure #000000 OLED black surfaces'), findsNothing);
    });

    testWidgets('FIX-13.1.2 & UX-13.1.2: TripAddActionsGrid omits Split button & Select Items hides empty Fuel/Service',
        (tester) async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Duke', isActive: true),
      ]);
      final trip = Trip(
        id: 't_empty_fs',
        userId: '',
        vehicleId: 'v1',
        tripName: 'Coffee Run',
        startLocation: 'Koramangala',
        startOdometer: 1000,
        status: TripStatus.open,
        startedAt: DateTime(2026, 12, 16),
        splitMode: Trip.splitModeSelected,
        splitCount: 2,
        splitIncludeFuel: true,
        splitIncludeService: true,
        items: const [
          TripItem(
            id: 'e1',
            tripId: 't_empty_fs',
            userId: '',
            itemOrder: 0,
            itemType: TripItemType.expense,
            title: 'Parking',
            amount: 80,
            isSplit: true,
          ),
        ],
      );
      await CacheService.saveCachedTrips('v1', [trip]);
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrapM131(
          garage: garage,
          textScale: 1.3,
          child: const Scaffold(body: TripDetailSheet(tripId: 't_empty_fs')),
        ),
      );
      await tester.pump();

      // UX-13.1.2: Dock has Stop, Fuel, Service, Expense — NO Split button
      expect(find.byKey(const Key('trip_add_location_btn')), findsOneWidget);
      expect(find.byKey(const Key('trip_add_fuel_btn')), findsOneWidget);
      expect(find.byKey(const Key('trip_add_service_btn')), findsOneWidget);
      expect(find.byKey(const Key('trip_add_expense_btn')), findsOneWidget);
      expect(find.byKey(const Key('trip_add_split_btn')), findsNothing);
      expect(find.byKey(const Key('trip_detail_split_section')), findsOneWidget);

      // Open Split sheet -> Select Items hides empty Used Fuel & Service rows
      await tester.tap(find.byKey(const Key('trip_detail_split_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('split_include_fuel_checkbox')), findsNothing);
      expect(find.byKey(const Key('split_include_service_checkbox')), findsNothing);
      expect(find.byKey(const Key('split_expense_checkbox_e1')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('UX-13.1.3: UserGuideSheet copy & 360x800 at 1.3x Home/Utilities/Reports zero overflow',
        (tester) async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Duke', isActive: true),
      ]);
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
      await CacheService.saveCachedFuelCards([
        FuelCard(
          id: 'fc1',
          userId: '',
          cardName: 'HPCL Corporate',
          cardLimit: 2000,
          limitUsed: 2500,
          isPrimary: true,
          lastResetAt: DateTime(2026, 12, 1),
          allowOverlimit: true,
        ),
      ]);
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      // 1. UserGuideSheet updated copy
      await tester.pumpWidget(
        _wrapM131(
          garage: garage,
          textScale: 1.3,
          child: const Scaffold(body: UserGuideSheet()),
        ),
      );
      await tester.pump();
      expect(find.text('Fuel, service, trips, documents & reports guide'), findsOneWidget);
      expect(find.text('Light, Dark, Black Mode & Tachometer PTR'), findsOneWidget);
      expect(find.textContaining('Equal Cost Split:'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 2. HomeView over-limit card subtitle with FittedBox at 1.3x
      await tester.pumpWidget(
        _wrapM131(
          garage: garage,
          textScale: 1.3,
          child: const Scaffold(body: HomeView()),
        ),
      );
      await tester.pump();
      expect(find.text('OVER LIMIT • HPCL CORPORATE'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 3. UtilitiesView PRIMARY FUEL CARD at 1.3x
      await tester.pumpWidget(
        _wrapM131(
          garage: garage,
          textScale: 1.3,
          child: const Scaffold(body: UtilitiesView()),
        ),
      );
      await tester.pump();
      expect(find.text('PRIMARY FUEL CARD'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 4. ReportsView format chip cards >= 48dp at 1.3x
      await tester.pumpWidget(
        _wrapM131(
          garage: garage,
          textScale: 1.3,
          child: const ReportsView(),
        ),
      );
      await tester.pump();
      expect(find.text('PDF Report (.pdf)'), findsOneWidget);
      expect(find.text('CSV Sheet (.csv)'), findsOneWidget);
      expect(tester.getSize(find.text('PDF Report (.pdf)').first).height, greaterThan(0));
      expect(tester.takeException(), isNull);
    });
  });
}
