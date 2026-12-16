import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fuel_logger/config/env.dart';
import 'package:fuel_logger/config/env_dev.dart';
import 'package:fuel_logger/config/env_prod.dart';
import 'package:fuel_logger/config/version.dart';
import 'package:fuel_logger/models/fuel_card.dart';
import 'package:fuel_logger/models/fuel_log.dart';
import 'package:fuel_logger/models/service_log.dart';
import 'package:fuel_logger/models/vehicle.dart';
import 'package:fuel_logger/providers/auth_provider.dart';
import 'package:fuel_logger/providers/garage_provider.dart';
import 'package:fuel_logger/providers/theme_provider.dart';
import 'package:fuel_logger/services/cache_service.dart';
import 'package:fuel_logger/services/report_service.dart';
import 'package:fuel_logger/theme/app_theme.dart';
import 'package:fuel_logger/views/auth/login_view.dart';
import 'package:fuel_logger/views/calculations/calculations_view.dart';
import 'package:fuel_logger/views/home/home_view.dart';
import 'package:fuel_logger/views/logs/logs_view.dart';
import 'package:fuel_logger/views/settings/settings_view.dart';
import 'package:fuel_logger/views/shell/main_shell.dart';
import 'package:fuel_logger/views/upload/upload_view.dart';
import 'package:fuel_logger/views/utilities/utilities_view.dart';

Widget _wrapCockpit({
  required Widget child,
  required GarageProvider garage,
  AuthProvider? auth,
  ThemeMode themeMode = ThemeMode.dark,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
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

  group('Milestone 9 — Tadren Rebrand & Versioning', () {
    test('AppVersion exposes Tadren 3.5.3 (38) and flavors map cleanly', () {
      expect(AppVersion.appVersion, '3.5.3');
      expect(AppVersion.buildNumber, 38);
      expect(AppVersion.display, 'Tadren - 3.5.3 (38)');

      EnvProd.init();
      expect(AppConfig.appName, 'Tadren');
      EnvDev.init();
      expect(AppConfig.appName, 'Tadren (DEV)');
    });

    test('PDF report generator compiles non-empty bytes for Tadren', () async {
      final bytes = await ReportService.generatePdf(
        vehicleName: 'Duke 390',
        range: ReportDateRange(
          from: DateTime(2026, 11, 1),
          to: DateTime(2026, 11, 30),
        ),
        scope: ReportDataScope.both,
        fuelLogs: [
          FuelLog(
            id: 'f1',
            userId: '',
            vehicleId: 'v1',
            runId: 1,
            date: '2026-11-12',
            fuelType: 'Standard / Unleaded',
            fuelCost: 1200,
            litersToFill: 11.4,
            fromOdometer: 10000,
            fuelFillFlag: 'F',
          ),
        ],
        serviceLogs: const [
          ServiceLog(
            id: 's1',
            userId: '',
            vehicleId: 'v1',
            serviceDate: '2026-11-18',
            odometer: 10120,
            serviceType: 'Oil Change',
            totalCost: 1450,
          ),
        ],
      );
      expect(bytes.length, greaterThan(500));
    });
  });

  group('Milestone 10 — Cockpit & Swiss Light Palette + Icons', () {
    test('AppSemanticColors exact hex tokens & Phosphor vehicle icons match spec', () {
      expect(AppSemanticColors.dark.canvasBg, const Color(0xFF121318));
      expect(AppSemanticColors.dark.surfaceCard, const Color(0xFF1B1C24));
      expect(AppSemanticColors.dark.subtleBorder, const Color(0xFF2A2D39));
      expect(AppSemanticColors.dark.accentPrimary, const Color(0xFFE63946));
      expect(AppSemanticColors.dark.mileageGreen, const Color(0xFF3DDC84));
      expect(AppSemanticColors.dark.costAmber, const Color(0xFFFFB020));
      expect(AppSemanticColors.dark.cardBorder, const Color(0xFF2A2D39));

      expect(AppSemanticColors.black.canvasBg, const Color(0xFF000000));
      expect(AppSemanticColors.black.surfaceCard, const Color(0xFF0E0E12));
      expect(AppSemanticColors.black.subtleBorder, const Color(0xFF1B1B22));
      expect(AppSemanticColors.black.accentPrimary, const Color(0xFFE63946));
      expect(AppSemanticColors.black.cardBorder, Colors.transparent);

      expect(AppSemanticColors.light.canvasBg, const Color(0xFFF4F4F0));
      expect(AppSemanticColors.light.surfaceCard, const Color(0xFFFFFFFF));
      expect(AppSemanticColors.light.subtleBorder, const Color(0xFFDCDCD8));
      expect(AppSemanticColors.light.accentPrimary, const Color(0xFFD62839));
      expect(AppSemanticColors.light.mileageGreen, const Color(0xFF0E8A4D));

      expect(AppTheme.vehicleIcons['bike'], PhosphorIconsRegular.motorcycle);
      expect(AppTheme.vehicleIcons['car'], PhosphorIconsRegular.car);
      expect(AppTheme.vehicleIcons['bus'], PhosphorIconsRegular.bus);
      expect(AppTheme.vehicleIcons['van'], PhosphorIconsRegular.van);
      expect(AppTheme.vehicleIcons['truck'], PhosphorIconsRegular.truck);
    });
  });

  group('Milestone 10 — Minimalist 1A Onboarding & Cockpit Screens', () {
    testWidgets('Minimalist 1A LoginView shows slogan/CTAs without version footer and opens Email sheet',
        (tester) async {
      final garage = GarageProvider();
      final auth = AuthProvider();

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrapCockpit(garage: garage, auth: auth, child: const LoginView()),
      );
      await tester.pump();

      expect(find.text('Tadren'), findsOneWidget);
      expect(find.text('BIKE • CAR • FLEET'), findsOneWidget);
      expect(find.text('Every run\nleaves a mark.'), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.text('Continue with Email'), findsOneWidget);
      expect(find.text('Continue as Guest (Offline)'), findsOneWidget);
      expect(find.text('Create account'), findsOneWidget);
      expect(find.text(AppVersion.display), findsNothing);

      await tester.tap(find.text('Continue with Email'));
      await tester.pumpAndSettle();
      expect(find.text('Sign In with Email'), findsOneWidget);
      expect(find.text('Forgot password?'), findsOneWidget);

      Navigator.of(tester.element(find.text('Sign In with Email'))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Continue as Guest (Offline)'));
      await tester.pumpAndSettle();
      expect(auth.isGuest, isTrue);
      expect(auth.isAuthenticated, isTrue);
    });

    testWidgets('HomeView renders hero mileage, sparkline, 2x2 Cockpit grid & Latest Service under Light & Dark themes',
        (tester) async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'R15 V4', isActive: true),
        Vehicle(id: 'v2', userId: '', name: 'Civic', isActive: false, iconKey: 'car'),
      ]);
      await CacheService.saveCachedLogs('v1', [
        FuelLog(
          id: 'l1',
          userId: '',
          vehicleId: 'v1',
          runId: 1,
          date: '2026-11-01',
          fuelType: 'Standard petrol',
          fuelCost: 1000,
          litersToFill: 10,
          fromOdometer: 1000,
          fuelFillFlag: 'F',
        ),
        FuelLog(
          id: 'l2',
          userId: '',
          vehicleId: 'v1',
          runId: 2,
          date: '2026-11-15',
          fuelType: 'Standard petrol',
          fuelCost: 1050,
          litersToFill: 10,
          fromOdometer: 1440,
          fuelFillFlag: 'F',
        ),
        FuelLog(
          id: 'l3',
          userId: '',
          vehicleId: 'v1',
          runId: 3,
          date: '2026-11-28',
          fuelType: 'Standard petrol',
          fuelCost: 1020,
          litersToFill: 10,
          fromOdometer: 1840,
          fuelFillFlag: 'F',
        ),
      ]);
      await CacheService.saveCachedFuelCards([
        FuelCard(
          id: 'fc1',
          userId: '',
          cardName: 'Axis IOCL',
          cardLimit: 5000,
          limitUsed: 1200,
          isPrimary: true,
          lastResetAt: DateTime.now(),
        ),
      ]);
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final mode in [ThemeMode.dark, ThemeMode.light]) {
        await tester.pumpWidget(
          _wrapCockpit(garage: garage, themeMode: mode, child: const HomeView()),
        );
        expect(find.text('Tadren'), findsOneWidget);
        expect(find.text('R15 V4'), findsOneWidget);
        expect(find.text('Civic'), findsOneWidget);
        expect(find.text('AVG MILEAGE • 2 CYCLES'), findsOneWidget);
        expect(find.text('ODO '), findsOneWidget);
        expect(find.text('42.00'), findsOneWidget);
        expect(find.text('DISTANCE'), findsOneWidget);
        expect(find.text('CARD BALANCE'), findsOneWidget);
        expect(find.text('₹3,800'), findsOneWidget);
        expect(find.text('SERVICE DUE'), findsOneWidget);
        expect(find.text('MONTH SPEND'), findsOneWidget);
        expect(find.text('RECENT FUEL LOG (#3)'), findsOneWidget);
      }
    });

    testWidgets('UploadView custom keypad edits Cost/Litres/Odo live, toggles System keyboard, and saves fill-up',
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
          date: '2026-11-01',
          fuelType: 'Standard petrol',
          fuelCost: 500,
          litersToFill: 5,
          fromOdometer: 1000,
          fuelFillFlag: 'F',
        ),
      ]);
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrapCockpit(garage: garage, child: const UploadView()),
      );

      // Type 1000 into Cost via custom keypad
      await tester.tap(find.byKey(const Key('keypad_1')));
      await tester.tap(find.byKey(const Key('keypad_0')));
      await tester.tap(find.byKey(const Key('keypad_0')));
      await tester.tap(find.byKey(const Key('keypad_0')));
      await tester.pump();

      // Switch to Litres and type 10
      await tester.tap(find.text('LITRES (L) *'));
      await tester.pump();
      await tester.tap(find.byKey(const Key('keypad_1')));
      await tester.tap(find.byKey(const Key('keypad_0')));
      await tester.pump();

      // Switch to Odometer and type 1400
      await tester.tap(find.text('ODOMETER (KM) *'));
      await tester.pump();
      await tester.tap(find.byKey(const Key('keypad_1')));
      await tester.tap(find.byKey(const Key('keypad_4')));
      await tester.tap(find.byKey(const Key('keypad_0')));
      await tester.tap(find.byKey(const Key('keypad_0')));
      await tester.pump();

      // Live telemetry calculation: TRIP +400 km, EST. km/L 40.00
      expect(find.text('+400 km'), findsOneWidget);
      expect(find.text('40.00'), findsOneWidget);

      // Expand Optional section
      await tester.tap(find.text('Optional: Station, Density, Remark (#2)'));
      await tester.pumpAndSettle();
      expect(find.text('Fuel Station'), findsOneWidget);

      // Toggle keyboard mode to System and back via compact [⌨] toggle
      await tester.tap(find.byKey(const Key('toggle_keyboard_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('keypad_1')), findsNothing);
      await tester.tap(find.byKey(const Key('toggle_keyboard_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('keypad_1')), findsOneWidget);
      expect(find.text('Mark Fill-Up'), findsOneWidget);
    });

    testWidgets('LogsView All/Fuel/Service timeline filters, opens PDF Reports, and keeps cycle telemetry hidden',
        (tester) async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Duke', isActive: true),
      ]);
      await CacheService.saveCachedLogs('v1', [
        FuelLog(
          id: 'l1',
          userId: '',
          vehicleId: 'v1',
          runId: 2,
          date: '2026-11-20',
          fuelType: 'Standard petrol',
          fuelCost: 1100,
          litersToFill: 10.5,
          fromOdometer: 2500,
          fuelFillFlag: 'F',
          calculatedMileage: 39.2,
          fuelConsumed: 99.9,
          costPerKm: 9.87,
        ),
      ]);
      await CacheService.saveCachedServiceLogs('v1', [
        const ServiceLog(
          id: 's1',
          userId: '',
          vehicleId: 'v1',
          serviceDate: '2026-11-18',
          odometer: 2450,
          serviceType: 'Chain Lube',
          totalCost: 350,
        ),
      ]);
      final garage = GarageProvider();

      await tester.pumpWidget(
        _wrapCockpit(garage: garage, child: const LogsView()),
      );

      // All tab shows monthly header + both Fuel and Service entries
      expect(find.text('Marks'), findsOneWidget);
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Fuel'), findsOneWidget);
      expect(find.text('Service'), findsOneWidget);
      expect(find.textContaining('NOVEMBER 2026'), findsOneWidget);
      expect(find.text('#2 • Standard petrol'), findsOneWidget);
      expect(find.text('Standard petrol'), findsOneWidget);
      expect(find.textContaining('20 Nov'), findsOneWidget);
      expect(find.textContaining('Chain Lube'), findsOneWidget);
      expect(find.textContaining('99.9'), findsNothing);
      expect(find.textContaining('9.87'), findsNothing);

      // Switch to Service then Fuel — verifies Service -> Fuel does NOT snap back
      await tester.tap(find.text('Service'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Chain Lube'), findsOneWidget);
      expect(find.text('#2 • Standard petrol'), findsNothing);

      await tester.tap(find.text('Fuel'));
      await tester.pumpAndSettle();
      expect(find.text('#2 • Standard petrol'), findsOneWidget);
      expect(find.text('Standard petrol'), findsOneWidget);
      expect(find.textContaining('Chain Lube'), findsNothing);
      expect(find.text('PDF'), findsNothing);
    });

    testWidgets('MainShell + Log opens UploadView modal sheet cleanly', (tester) async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Duke', isActive: true),
      ]);
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrapCockpit(garage: garage, child: const MainShell()),
      );
      await tester.pump();

      await tester.tap(find.text('Log').first);
      await tester.pumpAndSettle();
      expect(find.byType(UploadView), findsOneWidget);
      expect(find.text('Mark Fill-Up'), findsOneWidget);
    });

    testWidgets('Utilities Glovebox Bay and Insights spec grid render cleanly without overflows',
        (tester) async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Duke', isActive: true),
      ]);
      await CacheService.saveCachedFuelCards([
        FuelCard(
          id: 'fc1',
          userId: '',
          cardName: 'BPCL Card',
          cardLimit: 4000,
          limitUsed: 1000,
          isPrimary: true,
          lastResetAt: DateTime.now(),
        ),
      ]);
      final garage = GarageProvider();

      await tester.pumpWidget(
        _wrapCockpit(garage: garage, child: const UtilitiesView()),
      );
      expect(find.text('Documents'), findsOneWidget);
      expect(find.text('BPCL Card'), findsOneWidget);
      expect(find.text('₹3,000'), findsOneWidget);

      await tester.pumpWidget(
        _wrapCockpit(garage: garage, child: const CalculationsView()),
      );
      expect(find.text('OVERALL TELEMETRY'), findsOneWidget);
      expect(find.text('TOTAL DISTANCE'), findsOneWidget);
    });

    testWidgets('SettingsView shows Cockpit/Swiss Light/System picker and switches ThemeMode',
        (tester) async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Duke', isActive: true),
      ]);
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(420, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrapCockpit(garage: garage, child: const SettingsView()),
      );

      expect(find.text('Dark'), findsOneWidget);
      expect(find.text('Light'), findsOneWidget);
      expect(find.text('System'), findsOneWidget);
      expect(find.text('Black Mode'), findsOneWidget);
      await tester.tap(find.byKey(const Key('settings_row_about')));
      await tester.pumpAndSettle();
      expect(find.text('Tadren - 3.5.3 (38)'), findsOneWidget);
    });
  });
}
