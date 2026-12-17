import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fuel_logger/config/env_dev.dart';
import 'package:fuel_logger/config/version.dart';
import 'package:fuel_logger/models/app_notification.dart';
import 'package:fuel_logger/models/driving_licence.dart';
import 'package:fuel_logger/models/fuel_card.dart';
import 'package:fuel_logger/models/fuel_log.dart';
import 'package:fuel_logger/models/vehicle.dart';
import 'package:fuel_logger/providers/auth_provider.dart';
import 'package:fuel_logger/providers/garage_provider.dart';
import 'package:fuel_logger/providers/theme_provider.dart';
import 'package:fuel_logger/services/cache_service.dart';
import 'package:fuel_logger/services/csv_service.dart';
import 'package:fuel_logger/services/notification_service.dart';
import 'package:fuel_logger/theme/app_theme.dart';
import 'package:fuel_logger/views/shell/main_shell.dart';
import 'package:fuel_logger/views/upload/upload_view.dart';
import 'package:fuel_logger/widgets/compact_date_field.dart';
import 'package:fuel_logger/widgets/tadren_dropdown_field.dart';

Widget _wrapM15({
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

  group('Milestone 15 — DEV UX Polish & Full Security Lock-Down (v3.6.1+40)', () {
    test('Version bumped to 3.6.1 (40) & FEAT-15.1 fillUpNudgeDays 25-day default + migration', () async {
      expect(AppVersion.appVersion, '3.6.1');
      expect(AppVersion.buildNumber, 40);
      expect(AppVersion.display, 'Tadren - 3.6.1 (40)');

      const defaults = NotificationPreferences();
      expect(defaults.fillUpNudgeDays, 25);
      expect(NotificationPreferences.fromJson(const {}).fillUpNudgeDays, 25);

      // Simulate legacy saved 14-day preference and verify 1-time upgrade to 25
      SharedPreferences.setMockInitialValues({
        'notification_preferences': '{"enabled":true,"fill_up_nudge_days":14}',
      });
      await CacheService.init();
      expect(CacheService.getNotificationPreferences().fillUpNudgeDays, 25);

      // Custom non-14 user value (e.g. 30) is preserved
      SharedPreferences.setMockInitialValues({
        'notification_preferences': '{"enabled":true,"fill_up_nudge_days":30}',
      });
      await CacheService.init();
      expect(CacheService.getNotificationPreferences().fillUpNudgeDays, 30);
    });

    test('M-04 CsvService escapes spreadsheet formula injection prefixes cleanly', () async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Duke', isActive: true),
      ]);
      final csv = CsvService.exportLogsToCsv([
        FuelLog(
          id: 'l1',
          userId: '',
          vehicleId: 'v1',
          runId: 1,
          date: '2026-12-15',
          fuelType: 'Standard / Unleaded',
          fuelCost: 500,
          litersToFill: 5,
          fromOdometer: 1000,
          stationName: '=HYPERLINK("http://evil")',
          remark: '+CMD|calc',
        ),
      ]);
      expect(csv, contains("'=HYPERLINK("));
      expect(csv, contains("'+CMD|calc"));
    });

    test('M-03 CacheService.clearUserCache wipes user & vehicle scoped keys', () async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: 'u1', name: 'Duke', isActive: true),
      ]);
      await CacheService.saveCachedFuelCards([
        FuelCard(
          id: 'fc1',
          userId: 'u1',
          cardName: 'HPCL',
          cardLimit: 2000,
          lastResetAt: DateTime(2026, 12, 1),
        ),
      ], 'u1');
      await CacheService.saveCachedDrivingLicences([
        const DrivingLicence(
          id: 'dl1',
          userId: 'u1',
          licenceNo: 'KA01-2020-1234',
          validFrom: '2020-01-01',
          validTo: '2040-01-01',
        ),
      ], 'u1');
      await CacheService.saveCachedLogs('v1', [
        FuelLog(
          id: 'l1',
          userId: 'u1',
          vehicleId: 'v1',
          runId: 1,
          date: '2026-12-15',
          fuelType: 'Standard / Unleaded',
          fuelCost: 500,
          litersToFill: 5,
          fromOdometer: 1000,
        ),
      ]);

      await CacheService.clearUserCache(userId: 'u1', vehicleIds: const ['v1']);
      expect(CacheService.getCachedVehicles(), isEmpty);
      expect(CacheService.getCachedFuelCards('u1'), isEmpty);
      expect(CacheService.getCachedDrivingLicences('u1'), isEmpty);
      expect(CacheService.getCachedLogs('v1'), isEmpty);
    });

    testWidgets('UI-15.1: TadrenDropdownField opens modern sheet picker & selects nullable values',
        (tester) async {
      String? pickedValue = 'c1';
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (ctx, setState) => Padding(
                padding: const EdgeInsets.all(16),
                child: TadrenDropdownField<String?>(
                  labelText: 'Fuel Card',
                  sheetTitle: 'Select Fuel Card',
                  value: pickedValue,
                  options: const [
                    TadrenSelectOption<String?>(value: null, label: 'None'),
                    TadrenSelectOption<String?>(value: 'c1', label: 'HPCL Card'),
                  ],
                  onChanged: (val) => setState(() => pickedValue = val),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('HPCL Card'), findsOneWidget);
      await tester.tap(find.text('HPCL Card'));
      await tester.pumpAndSettle();

      expect(find.text('Select Fuel Card'), findsOneWidget);
      await tester.tap(find.text('None'));
      await tester.pumpAndSettle();
      expect(pickedValue, isNull);
    });

    testWidgets('FIX-15.1 & UI-15.4: Home Fuel Spend & Distance always open Insights Fuel tab',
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
          date: '2026-10-01',
          fuelType: 'Standard / Unleaded',
          fuelCost: 1200,
          litersToFill: 11.0,
          fromOdometer: 1000,
        ),
      ]);
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_wrapM15(garage: garage, child: const MainShell()));
      await tester.pump();

      // Home shows all-time Fuel Spend tile
      expect(find.text('FUEL SPEND'), findsOneWidget);
      expect(find.text('1 FILL • ALL TIME'), findsOneWidget);
      expect(find.text('MONTH SPEND'), findsNothing);

      // Switch Insights to Service, return Home, tap Distance -> forces Insights -> Fuel
      await tester.tap(find.text('Insights'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Service'));
      await tester.pumpAndSettle();
      expect(find.text('MAINTENANCE TELEMETRY'), findsOneWidget);

      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('DISTANCE'));
      await tester.pumpAndSettle();
      expect(find.text('OVERALL TELEMETRY'), findsOneWidget);
      expect(find.text('MAINTENANCE TELEMETRY'), findsNothing);
    });

    testWidgets('UI-15.2 & UI-15.3: UploadView pill capsules & Trips standard date style at 360dp / 1.3x',
        (tester) async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Duke', isActive: true),
      ]);
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrapM15(
          garage: garage,
          textScale: 1.3,
          child: const Scaffold(body: UploadView()),
        ),
      );
      await tester.pump();
      expect(find.text('Full Tank'), findsOneWidget);
      expect(find.text('Partial'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Trips'));
      await tester.pumpAndSettle();
      final dateField = tester.widget<CompactDateField>(
        find.byKey(const Key('trip_start_date_field')),
      );
      expect(dateField.useStandardFieldStyle, isTrue);
      expect(tester.takeException(), isNull);
    });
  });
}
