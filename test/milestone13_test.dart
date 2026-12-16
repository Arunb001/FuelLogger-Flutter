import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fuel_logger/config/env_dev.dart';
import 'package:fuel_logger/config/version.dart';
import 'package:fuel_logger/models/fuel_card.dart';
import 'package:fuel_logger/models/fuel_log.dart';
import 'package:fuel_logger/models/service_log.dart';
import 'package:fuel_logger/models/telemetry_summary.dart';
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
import 'package:fuel_logger/views/calculations/calculations_view.dart';
import 'package:fuel_logger/views/home/home_view.dart';
import 'package:fuel_logger/views/logs/logs_view.dart';
import 'package:fuel_logger/views/logs/trip_detail_sheet.dart';
import 'package:fuel_logger/views/settings/settings_view.dart';
import 'package:fuel_logger/views/upload/upload_view.dart';
import 'package:fuel_logger/views/utilities/utilities_view.dart';
import 'package:fuel_logger/widgets/fuel_type_manager_dialog.dart';

Widget _wrapM13({
  required GarageProvider garage,
  ThemeProvider? theme,
  AuthProvider? auth,
  ThemeMode themeMode = ThemeMode.dark,
  bool blackMode = false,
  double textScale = 1.0,
  required Widget child,
}) {
  final tp = theme ?? ThemeProvider();
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<GarageProvider>.value(value: garage),
      ChangeNotifierProvider<ThemeProvider>.value(value: tp),
      ChangeNotifierProvider<AuthProvider>.value(value: auth ?? AuthProvider()),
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

  group('Milestone 13 — UX Polish, Black Mode, Fuel Rename & Trips Split', () {
    test('Version bumped to 3.5.3+38 and defaultFuelType is Standard / Unleaded', () {
      expect(AppVersion.appVersion, '3.5.3');
      expect(AppVersion.buildNumber, 38);
      expect(AppVersion.display, 'Tadren - 3.5.3 (38)');
      expect(FuelLog.defaultFuelType, 'Standard / Unleaded');
    });

    test('UX-13.1: Dark Slate (#121318) vs Black OLED (#000000) & ThemeProvider persistence', () async {
      expect(
        AppTheme.darkTheme.scaffoldBackgroundColor,
        const Color(0xFF121318),
      );
      expect(
        AppTheme.blackTheme.scaffoldBackgroundColor,
        const Color(0xFF000000),
      );

      final theme = ThemeProvider();
      await theme.setThemeMode(ThemeMode.dark);
      await theme.setBlackMode(true);
      expect(theme.themeMode, ThemeMode.dark);
      expect(theme.isBlackMode, isTrue);
      expect(
        theme.resolvedDarkTheme.scaffoldBackgroundColor,
        const Color(0xFF000000),
      );
      expect(CacheService.getIsBlackMode(), isTrue);

      await theme.setBlackMode(false);
      expect(
        theme.resolvedDarkTheme.scaffoldBackgroundColor,
        const Color(0xFF121318),
      );
      expect(CacheService.getIsBlackMode(), isFalse);
    });

    test('FIX-13.1: NotificationService zone-safe eval lock & rapid switchVehicle', () async {
      final v1 = Vehicle(id: 'v1', userId: '', name: 'Bike A', isActive: true);
      final v2 = Vehicle(id: 'v2', userId: '', name: 'Car B', isActive: false);
      await CacheService.saveCachedVehicles([v1, v2]);
      final garage = GarageProvider();

      // Concurrent evaluations & rapid vehicle switching must never deadlock.
      await Future.wait([
        NotificationService.evaluateTelemetryNotifications(
          vehicle: v1,
          fuelLogs: const [],
          fuelSummary: TelemetrySummary(),
          serviceLogs: const [],
          serviceSummary: const ServiceSummary(),
          allowImmediateOsAlerts: false,
        ),
        NotificationService.evaluateTelemetryNotifications(
          vehicle: v2,
          fuelLogs: const [],
          fuelSummary: TelemetrySummary(),
          serviceLogs: const [],
          serviceSummary: const ServiceSummary(),
          allowImmediateOsAlerts: false,
        ),
      ]);
      await garage.switchVehicle(v2);
      expect(garage.activeVehicle?.id, 'v2');
    });

    test('FEAT-13.1: CacheService.renameFuelTypeInCache cascades logs & preserves hex color', () async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Duke', isActive: true),
      ]);
      await CacheService.saveCachedFuelTypes(['Standard / Unleaded', 'XP95']);
      await CacheService.setFuelColorHex('XP95', '#FF9800');
      await CacheService.saveCachedLogs('v1', [
        FuelLog(
          id: 'l1',
          userId: '',
          vehicleId: 'v1',
          runId: 1,
          date: '2026-12-10',
          fuelType: 'XP95',
          fuelCost: 550,
          litersToFill: 5.0,
          fromOdometer: 1000,
        ),
      ]);

      await CacheService.renameFuelTypeInCache('XP95', 'Shell V-Power');
      final types = CacheService.getCachedFuelTypes();
      final logs = CacheService.getCachedLogs('v1');

      expect(types, ['Standard / Unleaded', 'Shell V-Power']);
      expect(logs.first.fuelType, 'Shell V-Power');
      expect(CacheService.getFuelColorHex('Shell V-Power'), '#FF9800');
    });

    test('FEAT-13.2: TripCostCalculator whole & selected split breakdown', () {
      final wholeTrip = Trip(
        id: 't1',
        userId: '',
        vehicleId: 'v1',
        tripName: 'Weekend Run',
        startLocation: 'Bengaluru',
        startOdometer: 1000,
        endOdometer: 1200,
        status: TripStatus.closed,
        usedFuelCostOverride: 800,
        computedUsedFuelCost: 800,
        startedAt: DateTime(2026, 12, 10),
        splitMode: 'whole',
        splitCount: 4,
        items: const [
          TripItem(
            id: 'i1',
            tripId: 't1',
            userId: '',
            itemOrder: 0,
            itemType: TripItemType.expense,
            title: 'Toll',
            amount: 200,
          ),
        ],
      );
      final whole = TripCostCalculator.calculate(
        trip: wholeTrip,
        vehicleFuelLogs: const [],
        vehicleServiceLogs: const [],
      );
      expect(whole.isSplitEnabled, isTrue);
      expect(whole.splitTotal, 1000);
      expect(whole.perPersonShare, 250);
      expect(whole.yourUnsplitCost, 0);

      final selectedTrip = Trip(
        id: 't2',
        userId: '',
        vehicleId: 'v1',
        tripName: 'Mixed Split',
        startLocation: 'Bengaluru',
        startOdometer: 1200,
        endOdometer: 1300,
        status: TripStatus.closed,
        usedFuelCostOverride: 600,
        computedUsedFuelCost: 600,
        startedAt: DateTime(2026, 12, 11),
        splitMode: 'selected',
        splitCount: 3,
        splitIncludeFuel: true,
        splitIncludeService: false,
        items: const [
          TripItem(
            id: 'i2',
            tripId: 't2',
            userId: '',
            itemOrder: 0,
            itemType: TripItemType.expense,
            title: 'Lunch',
            amount: 300,
            isSplit: true,
          ),
          TripItem(
            id: 'i3',
            tripId: 't2',
            userId: '',
            itemOrder: 1,
            itemType: TripItemType.expense,
            title: 'Personal Coffee',
            amount: 100,
            isSplit: false,
          ),
        ],
      );
      final sel = TripCostCalculator.calculate(
        trip: selectedTrip,
        vehicleFuelLogs: const [],
        vehicleServiceLogs: const [],
      );
      expect(sel.splitTotal, 900);
      expect(sel.perPersonShare, 300);
      expect(sel.yourUnsplitCost, 100);
      expect(sel.yourTotalShare, 400);
    });

    testWidgets('UX-13.1: SettingsView shows Light/Dark/System & Black Mode toggle',
        (tester) async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Duke', isActive: true),
      ]);
      final garage = GarageProvider();
      final theme = ThemeProvider();
      await theme.setThemeMode(ThemeMode.dark);

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrapM13(
          garage: garage,
          theme: theme,
          child: const SettingsView(),
        ),
      );
      await tester.pump();

      expect(find.text('Light'), findsOneWidget);
      expect(find.text('Dark'), findsOneWidget);
      expect(find.text('System'), findsOneWidget);
      expect(find.text('Black Mode'), findsOneWidget);
      expect(find.byKey(const Key('settings_row_black_mode')), findsOneWidget);
      expect(find.byKey(const Key('settings_switch_black_mode')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('FEAT-13.1: ManageFuelTypesDialog renames grade across logs',
        (tester) async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Duke', isActive: true),
      ]);
      await CacheService.saveCachedFuelTypes(['Standard / Unleaded', 'XP95']);
      await CacheService.saveCachedLogs('v1', [
        FuelLog(
          id: 'l1',
          userId: '',
          vehicleId: 'v1',
          runId: 1,
          date: '2026-12-10',
          fuelType: 'XP95',
          fuelCost: 500,
          litersToFill: 5.0,
          fromOdometer: 1000,
        ),
      ]);
      final garage = GarageProvider();

      await tester.pumpWidget(
        _wrapM13(
          garage: garage,
          child: Builder(
            builder: (ctx) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showManageFuelTypesDialog(ctx),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('rename_fuel_1')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).last, 'Power99');
      await tester.tap(find.byKey(const Key('confirm_rename_fuel_btn')));
      await tester.pumpAndSettle();

      expect(garage.fuelTypes, ['Standard / Unleaded', 'Power99']);
      expect(garage.fuelLogs.first.fuelType, 'Power99');
    });

    testWidgets('UX-13.2 & User Request #1: HomeView over-limit, Utilities 2-card, Insights Overall Telemetry red border at 360dp / 1.3x',
        (tester) async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Duke', isActive: true),
      ]);
      await CacheService.saveCachedFuelCards([
        FuelCard(
          id: 'fc1',
          userId: '',
          cardName: 'HPCL Card',
          cardLimit: 2000,
          limitUsed: 2500,
          isPrimary: true,
          lastResetAt: DateTime(2026, 12, 1),
          allowOverlimit: true,
        ),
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
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      // 1. HomeView in Black OLED Mode at 1.3x
      await tester.pumpWidget(
        _wrapM13(
          garage: garage,
          blackMode: true,
          textScale: 1.3,
          child: const Scaffold(body: HomeView()),
        ),
      );
      await tester.pump();
      expect(find.text('DISTANCE'), findsOneWidget);
      expect(find.text('CARD BALANCE'), findsOneWidget);
      expect(find.textContaining('OVER LIMIT'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 2. UtilitiesView 2-group layout at 1.3x Light
      await tester.pumpWidget(
        _wrapM13(
          garage: garage,
          themeMode: ThemeMode.light,
          textScale: 1.3,
          child: const Scaffold(body: UtilitiesView()),
        ),
      );
      await tester.pump();
      expect(find.text('Documents'), findsOneWidget);
      expect(find.text('VEHICLE & FUEL'), findsOneWidget);
      expect(find.text('COMMERCIAL & REPORTS'), findsOneWidget);
      expect(find.text('Reports & CSV Backup'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 3. CalculationsView Fuel Insights Overall Telemetry Signal Red border
      await tester.pumpWidget(
        _wrapM13(
          garage: garage,
          themeMode: ThemeMode.dark,
          textScale: 1.0,
          child: const Scaffold(body: CalculationsView()),
        ),
      );
      await tester.pump();
      expect(find.text('OVERALL TELEMETRY'), findsOneWidget);
      final telemetryGridContainer = tester.widgetList<Container>(find.byType(Container)).where((box) {
        final dec = box.decoration;
        if (dec is BoxDecoration && dec.border is Border) {
          final border = dec.border! as Border;
          return border.top.color == AppSemanticColors.dark.accentPrimary;
        }
        return false;
      });
      expect(telemetryGridContainer, isNotEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('User Request #2: Fuel Edit dialog lets user toggle Full Tank vs Partial Fill & persists isPartial',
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
          fuelFillFlag: 'F',
        ),
      ]);
      final garage = GarageProvider();

      await tester.pumpWidget(
        _wrapM13(garage: garage, child: const LogsView()),
      );
      await tester.pump();

      await tester.tap(find.text('#1 • Standard / Unleaded'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit Entry'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('edit_fuel_fill_type_row')), findsOneWidget);
      expect(find.byKey(const Key('edit_fuel_full_btn')), findsOneWidget);
      expect(find.byKey(const Key('edit_fuel_partial_btn')), findsOneWidget);
      expect(
        tester.getSize(find.byKey(const Key('edit_fuel_partial_btn'))).height,
        greaterThanOrEqualTo(44.0),
      );

      await tester.tap(find.byKey(const Key('edit_fuel_partial_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      expect(garage.fuelLogs.first.isPartial, isTrue);
    });

    testWidgets('FEAT-13.2 & FIX-13.2: TripDetailSheet shows Trip Date, END return stop, Split section & TripSplitSheet',
        (tester) async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Duke', isActive: true),
      ]);
      final trip = Trip(
        id: 't1',
        userId: '',
        vehicleId: 'v1',
        tripName: 'Mysuru Round',
        startLocation: 'Bengaluru',
        isRoundTrip: true,
        startOdometer: 1000,
        endOdometer: 1300,
        status: TripStatus.closed,
        computedUsedFuelCost: 900,
        startedAt: DateTime(2026, 12, 10),
        splitMode: 'whole',
        splitCount: 3,
        items: const [
          TripItem(
            id: 'i1',
            tripId: 't1',
            userId: '',
            itemOrder: 0,
            itemType: TripItemType.location,
            title: 'Mysuru',
          ),
          TripItem(
            id: 'i2',
            tripId: 't1',
            userId: '',
            itemOrder: 1,
            itemType: TripItemType.location,
            title: 'Bengaluru',
          ),
        ],
      );
      await CacheService.saveCachedTrips('v1', [trip]);
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrapM13(
          garage: garage,
          textScale: 1.3,
          child: const Scaffold(
            body: TripDetailSheet(tripId: 't1'),
          ),
        ),
      );
      await tester.pump();

      expect(find.textContaining('Trip Date •'), findsOneWidget);
      expect(find.textContaining('END • Bengaluru'), findsOneWidget);
      expect(find.byKey(const Key('trip_detail_split_section')), findsOneWidget);
      expect(find.byKey(const Key('trip_detail_copy_split_btn')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('FIX-13.2: UploadView Trips tab shows Trip Date picker & 1-strip dock cleanly at 360dp / 1.3x',
        (tester) async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Duke', isActive: true),
      ]);
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrapM13(
          garage: garage,
          textScale: 1.3,
          child: const Scaffold(body: UploadView()),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Trips'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('trip_start_date_field')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
