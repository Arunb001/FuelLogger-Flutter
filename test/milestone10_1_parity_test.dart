import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_logger/config/env_dev.dart';
import 'package:fuel_logger/config/version.dart';
import 'package:fuel_logger/models/fuel_card.dart';
import 'package:fuel_logger/models/fuel_log.dart';
import 'package:fuel_logger/models/service_log.dart';
import 'package:fuel_logger/models/vehicle.dart';
import 'package:fuel_logger/providers/auth_provider.dart';
import 'package:fuel_logger/providers/garage_provider.dart';
import 'package:fuel_logger/providers/theme_provider.dart';
import 'package:fuel_logger/services/cache_service.dart';
import 'package:fuel_logger/theme/app_theme.dart';
import 'package:fuel_logger/views/auth/login_view.dart';
import 'package:fuel_logger/views/calculations/calculations_view.dart';
import 'package:fuel_logger/views/home/home_view.dart';
import 'package:fuel_logger/views/logs/csv_import_sheet.dart';
import 'package:fuel_logger/views/logs/logs_view.dart';
import 'package:fuel_logger/views/notifications/notifications_view.dart';
import 'package:fuel_logger/views/settings/settings_view.dart';
import 'package:fuel_logger/views/settings/user_guide_sheet.dart';
import 'package:fuel_logger/views/shell/main_shell.dart';
import 'package:fuel_logger/views/upload/upload_view.dart';
import 'package:fuel_logger/views/utilities/fuel_cards_view.dart';
import 'package:fuel_logger/views/utilities/insurance_view.dart';
import 'package:fuel_logger/views/utilities/pollution_certificate_view.dart';
import 'package:fuel_logger/views/utilities/reports_view.dart';
import 'package:fuel_logger/views/utilities/utilities_view.dart';
import 'package:fuel_logger/views/utilities/vehicle_fc_view.dart';
import 'package:fuel_logger/widgets/vehicle_banner.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrapParity({
  required GarageProvider garage,
  AuthProvider? auth,
  ThemeProvider? themeProv,
  ThemeMode themeMode = ThemeMode.dark,
  required Widget child,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<ThemeProvider>.value(
        value: themeProv ?? ThemeProvider(),
      ),
      ChangeNotifierProvider<GarageProvider>.value(value: garage),
      ChangeNotifierProvider<AuthProvider>.value(value: auth ?? AuthProvider()),
    ],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      home: child,
    ),
  );
}

void main() {
  setUpAll(() {
    EnvDev.init();
  });

  setUp(() async {
    EnvDev.init();
    SharedPreferences.setMockInitialValues({});
    await CacheService.init();
  });

  group('Milestone 10.1 — Mockup Parity, Color Discipline & Viewport Tests', () {
    testWidgets(
      'HomeView renders ODO (never ODD), two-column Hero, #runId Last Fill-Up & compact service in Dark & Swiss Light',
      (tester) async {
        await CacheService.saveCachedVehicles([
          Vehicle(
            id: 'v1',
            userId: '',
            name: 'Interceptor 350',
            isActive: true,
            iconKey: 'bike',
            colorKey: 'red',
          ),
          Vehicle(
            id: 'v2',
            userId: '',
            name: 'City ZX',
            isActive: false,
            iconKey: 'car',
            colorKey: 'blue',
          ),
        ]);
        await CacheService.saveCachedLogs('v1', [
          FuelLog(
            id: 'l1',
            userId: '',
            vehicleId: 'v1',
            runId: 10,
            date: '2026-11-01',
            fuelType: 'Standard petrol',
            fuelCost: 900,
            litersToFill: 9.0,
            fromOdometer: 3200,
            fuelFillFlag: 'F',
          ),
          FuelLog(
            id: 'l2',
            userId: '',
            vehicleId: 'v1',
            runId: 11,
            date: '2026-11-12',
            fuelType: 'Standard petrol',
            fuelCost: 1000,
            litersToFill: 10.0,
            fromOdometer: 3540,
            fuelFillFlag: 'F',
          ),
          FuelLog(
            id: 'l3',
            userId: '',
            vehicleId: 'v1',
            runId: 12,
            date: '2026-11-27',
            fuelType: 'Standard petrol',
            fuelCost: 1028,
            litersToFill: 8.78,
            fromOdometer: 3868,
            fuelFillFlag: 'F',
          ),
        ]);
        await CacheService.saveCachedFuelCards([
          FuelCard(
            id: 'fc1',
            userId: '',
            cardName: 'HDFC',
            cardLimit: 4000,
            limitUsed: 1500,
            isPrimary: true,
            resetDayOfMonth: 1,
            lastResetAt: DateTime.now(),
          ),
        ]);
        await CacheService.saveCachedServiceLogs('v1', [
          const ServiceLog(
            id: 's1',
            userId: '',
            vehicleId: 'v1',
            serviceDate: '2026-11-10',
            odometer: 3418,
            serviceType: 'General Repair',
            serviceName: 'Oil & Chain Kit',
            totalCost: 1450,
            nextDueKm: 6868,
          ),
        ]);
        final garage = GarageProvider();

        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        for (final mode in [ThemeMode.dark, ThemeMode.light]) {
          await tester.pumpWidget(
            _wrapParity(
              garage: garage,
              themeMode: mode,
              child: const HomeView(),
            ),
          );

          expect(find.textContaining('ODD'), findsNothing);
          expect(find.text('ODO '), findsOneWidget);
          expect(find.text('3,868 KM'), findsOneWidget);
          expect(find.text('LAST '), findsOneWidget);
          expect(find.text('COST/KM '), findsOneWidget);
          expect(find.text('MONTH SPEND'), findsOneWidget);
          expect(find.byKey(const Key('home_recent_activity_card')), findsOneWidget);
          expect(find.text('LATEST FUEL (#12)'), findsOneWidget);
          expect(find.textContaining('Workshop not specified'), findsNothing);
          expect(find.byKey(const Key('home_appbar_vehicle_pill')), findsOneWidget);
        }
      },
    );

    testWidgets(
      'UploadView modal at 360x780 keeps Mark Fill-Up and keypad 100% visible without scrolling in Dark & Swiss Light',
      (tester) async {
        await CacheService.saveCachedVehicles([
          Vehicle(id: 'v1', userId: '', name: 'Interceptor 350', isActive: true),
        ]);
        await CacheService.saveCachedFuelCards([
          FuelCard(
            id: 'fc1',
            userId: '',
            cardName: 'HDFC Corp',
            cardLimit: 4000,
            limitUsed: 1500,
            isPrimary: true,
            lastResetAt: DateTime.now(),
          ),
        ]);
        await CacheService.saveCachedLogs('v1', [
          FuelLog(
            id: 'l1',
            userId: '',
            vehicleId: 'v1',
            runId: 12,
            date: '2026-11-27',
            fuelType: 'Standard petrol',
            fuelCost: 1000,
            litersToFill: 10.0,
            fromOdometer: 3868,
            fuelFillFlag: 'F',
          ),
        ]);
        final garage = GarageProvider();

        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        for (final mode in [ThemeMode.dark, ThemeMode.light]) {
          await tester.pumpWidget(
            _wrapParity(
              garage: garage,
              themeMode: mode,
              child: const MainShell(),
            ),
          );
          await tester.pump();

          await tester.tap(find.text('Log').first);
          await tester.pumpAndSettle();

          expect(find.byType(UploadView), findsOneWidget);
          expect(find.text('Full Tank'), findsOneWidget);
          expect(find.text('Partial'), findsOneWidget);
          expect(find.text('Fuel Card'), findsOneWidget);
          expect(find.text('COST (₹) *'), findsOneWidget);
          expect(find.text('LITRES (L) *'), findsOneWidget);
          expect(find.text('ODOMETER (KM) *'), findsOneWidget);
          expect(find.byKey(const Key('keypad_1')), findsOneWidget);
          expect(find.byKey(const Key('toggle_keyboard_btn')), findsOneWidget);
          expect(find.text('Mark Fill-Up'), findsOneWidget);
          expect(find.textContaining('ACTIVE:'), findsNothing);

          // Verify Mark Fill-Up fits strictly inside 780px viewport without scrolling.
          final ctaBottom =
              tester.getBottomRight(find.text('Mark Fill-Up')).dy;
          expect(ctaBottom, lessThanOrEqualTo(780.0));

          // Close modal before next mode pass.
          Navigator.of(tester.element(find.byType(UploadView))).pop();
          await tester.pumpAndSettle();
        }
      },
    );

    testWidgets(
      'MainShell uses listBullets for Logs and removes capsule backgrounds on selected nav items',
      (tester) async {
        await CacheService.saveCachedVehicles([
          Vehicle(id: 'v1', userId: '', name: 'Bike', isActive: true),
        ]);
        final garage = GarageProvider();

        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          _wrapParity(garage: garage, child: const MainShell()),
        );
        await tester.pump();

        final bottomNav = find.byType(SafeArea).last;
        expect(
          find.descendant(
            of: bottomNav,
            matching: find.byIcon(PhosphorIconsRegular.listBullets),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: bottomNav,
            matching: find.byIcon(PhosphorIconsRegular.gasPump),
          ),
          findsNothing,
        );

        await tester.tap(find.descendant(of: bottomNav, matching: find.text('History')));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: bottomNav,
            matching: find.byIcon(PhosphorIconsBold.listBullets),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'PollutionCertificateView omits legacy VehicleBanner and secondary sub-pages render in Dark & Swiss Light',
      (tester) async {
        await CacheService.saveCachedVehicles([
          Vehicle(id: 'v1', userId: '', name: 'Interceptor 350', isActive: true),
        ]);
        final garage = GarageProvider();

        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        for (final mode in [ThemeMode.dark, ThemeMode.light]) {
          final views = <Widget>[
            const LoginView(),
            const CalculationsView(),
            const LogsView(),
            const UtilitiesView(),
            const SettingsView(),
            const PollutionCertificateView(),
            const FuelCardsView(),
            const InsuranceView(),
            const VehicleFcView(),
            const ReportsView(),
            const NotificationsView(),
            const Scaffold(body: UserGuideSheet()),
            const Scaffold(body: CsvImportSheet()),
          ];

          for (final view in views) {
            await tester.pumpWidget(
              _wrapParity(garage: garage, themeMode: mode, child: view),
            );
            await tester.pump();
            expect(find.byType(VehicleBanner), findsNothing);
          }
        }

        // Settings auto-saves vehicle icon/color and shows Tadren version in About modal.
        await tester.pumpWidget(
          _wrapParity(
            garage: garage,
            themeMode: ThemeMode.light,
            child: const SettingsView(),
          ),
        );
        expect(find.text('Account & Settings'), findsOneWidget);
        await tester.tap(find.byKey(const Key('settings_row_vehicles')));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(PhosphorIconsRegular.van));
        await tester.pumpAndSettle();
        expect(garage.activeVehicle?.iconKey, 'van');
        Navigator.pop(tester.element(find.text('Add Vehicle')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('settings_row_about')));
        await tester.pumpAndSettle();
        expect(find.text(AppVersion.display), findsOneWidget);
      },
    );
  });
}
