import 'package:fl_chart/fl_chart.dart';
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
import 'package:fuel_logger/views/calculations/calculations_view.dart';
import 'package:fuel_logger/views/home/home_view.dart';
import 'package:fuel_logger/views/logs/logs_view.dart';
import 'package:fuel_logger/views/settings/settings_view.dart';
import 'package:fuel_logger/views/shell/main_shell.dart';
import 'package:fuel_logger/views/upload/upload_view.dart';
import 'package:fuel_logger/views/utilities/reports_view.dart';
import 'package:fuel_logger/views/utilities/utilities_view.dart';
import 'package:fuel_logger/widgets/keyboard_input_hud.dart';
import 'package:fuel_logger/widgets/metric_tile.dart';
import 'package:fuel_logger/widgets/mode_toggle_bar.dart';
import 'package:fuel_logger/widgets/user_avatar_widget.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrapM103({
  required GarageProvider garage,
  AuthProvider? auth,
  ThemeMode themeMode = ThemeMode.dark,
  required Widget child,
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

  group('Milestone 10.3 — Pure OLED Obsidian, Marks, Profiles & Keyboard HUD', () {
    test('A2 Darker Pure OLED Obsidian black tokens are borderless while Dark Slate & Swiss Light keep 1px borders', () {
      const dark = AppSemanticColors.dark;
      const black = AppSemanticColors.black;
      const light = AppSemanticColors.light;

      expect(dark.canvasBg, const Color(0xFF121318));
      expect(dark.surfaceCard, const Color(0xFF1B1C24));
      expect(dark.surfaceElevated, const Color(0xFF232530));
      expect(dark.navBarBg, const Color(0xFF15161D));
      expect(dark.cardBorder, const Color(0xFF2A2D39));
      expect(dark.isBorderless, isFalse);

      expect(black.canvasBg, const Color(0xFF000000));
      expect(black.surfaceCard, const Color(0xFF0E0E12));
      expect(black.surfaceElevated, const Color(0xFF17171D));
      expect(black.navBarBg, const Color(0xFF050507));
      expect(black.subtleBorder, const Color(0xFF1B1B22));
      expect(black.textPrimary, const Color(0xFFFFFFFF));
      expect(black.textSecondary, const Color(0xFFB6B6BE));
      expect(black.textMuted, const Color(0xFF84848D));
      expect(black.cardBorder, Colors.transparent);
      expect(black.isBorderless, isTrue);
      expect(black.cardBoxBorder, isNull);
      expect(black.cardBorderSide, BorderSide.none);

      expect(light.canvasBg, const Color(0xFFF4F4F0));
      expect(light.surfaceCard, const Color(0xFFFFFFFF));
      expect(light.cardBorder, const Color(0xFFDCDCD8));
      expect(light.isBorderless, isFalse);
      expect(light.cardBoxBorder, isNotNull);
      expect(light.cardBorderSide.color, const Color(0xFFDCDCD8));

      expect(
        AppTheme.blackTheme.colorScheme.secondary,
        black.accentPrimary,
      );
      expect(
        AppTheme.darkTheme.colorScheme.secondary,
        dark.accentPrimary,
      );
      expect(
        AppTheme.lightTheme.colorScheme.secondary,
        light.accentPrimary,
      );
    });

    testWidgets(
      'Marks (LogsView) fixes Service -> Fuel snap-back bug, removes PDF icon & always shows fuel type + grey mileage',
      (tester) async {
        await CacheService.saveCachedVehicles([
          Vehicle(id: 'v1', userId: '', name: 'Duke 390', isActive: true),
        ]);
        await CacheService.setFuelColorHex('XP95', '#00D084');
        await CacheService.saveCachedLogs('v1', [
          FuelLog(
            id: 'f1',
            userId: '',
            vehicleId: 'v1',
            runId: 10,
            date: '2026-11-10',
            fuelType: 'XP95',
            fuelCost: 1000,
            litersToFill: 10.0,
            fromOdometer: 1000,
            fuelFillFlag: 'F',
            calculatedMileage: 36.2,
            stationName: 'Shell Hebbal',
          ),
          FuelLog(
            id: 'f2',
            userId: '',
            vehicleId: 'v1',
            runId: 11,
            date: '2026-11-20',
            fuelType: 'XP95',
            fuelCost: 1050,
            litersToFill: 9.5,
            fromOdometer: 1350,
            fuelFillFlag: 'F',
          ),
        ]);
        await CacheService.saveCachedServiceLogs('v1', [
          const ServiceLog(
            id: 's1',
            userId: '',
            vehicleId: 'v1',
            serviceDate: '2026-11-15',
            odometer: 1200,
            serviceType: 'Periodic Service',
            serviceName: 'Engine Oil Change',
            totalCost: 2200,
          ),
        ]);

        final garage = GarageProvider();
        final serviceModeNotifier = ValueNotifier<bool>(false);
        final filterNotifier = ValueNotifier<int>(0);

        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        addTearDown(serviceModeNotifier.dispose);
        addTearDown(filterNotifier.dispose);

        await tester.pumpWidget(
          _wrapM103(
            garage: garage,
            child: LogsView(
              serviceModeNotifier: serviceModeNotifier,
              filterNotifier: filterNotifier,
            ),
          ),
        );
        await tester.pump();

        expect(find.text('History'), findsOneWidget);
        expect(find.text('PDF'), findsNothing);
        expect(find.text('#10 • Shell Hebbal'), findsOneWidget);
        expect(find.text('XP95'), findsNWidgets(2));
        expect(find.text('Periodic Service — Engine Oil Change'), findsOneWidget);

        // Grey mileage text (#B8BCC8 in Soft Dark Slate) for In Tank & km/l values.
        final kmText = tester.widget<Text>(find.text('36.20 km/l'));
        expect(kmText.style?.color, AppSemanticColors.dark.textSecondary);
        final inTankText = tester.widget<Text>(find.text('In Tank'));
        expect(inTankText.style?.color, AppSemanticColors.dark.textSecondary);

        // All -> Service
        await tester.tap(find.text('Service'));
        await tester.pumpAndSettle();
        expect(find.text('Periodic Service — Engine Oil Change'), findsOneWidget);
        expect(find.text('#10 • Shell Hebbal'), findsNothing);

        // Critical regression check: Service -> Fuel MUST stay on Fuel (not snap back to All).
        await tester.tap(find.text('Fuel'));
        await tester.pumpAndSettle();
        expect(find.text('#10 • Shell Hebbal'), findsOneWidget);
        expect(find.text('Periodic Service — Engine Oil Change'), findsNothing);
        expect(filterNotifier.value, 1);
        expect(serviceModeNotifier.value, isFalse);

        // Fuel -> All
        await tester.tap(find.text('All'));
        await tester.pumpAndSettle();
        expect(find.text('#10 • Shell Hebbal'), findsOneWidget);
        expect(find.text('Periodic Service — Engine Oil Change'), findsOneWidget);
      },
    );

    testWidgets(
      'HomeView renders top-right UserAvatarWidget, no selected-pill caret, >=26dp graph gap & equal card heights',
      (tester) async {
        final now = DateTime.now();
        final ym = DateFormat('yyyy-MM').format(now);
        await CacheService.saveCachedVehicles([
          Vehicle(
            id: 'v1',
            userId: '',
            name: 'Interceptor 350',
            isActive: true,
            iconKey: 'bike',
            colorKey: '#FF4D00',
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
            runId: 1,
            date: '$ym-01',
            fuelType: 'Standard petrol',
            fuelCost: 900,
            litersToFill: 9.0,
            fromOdometer: 1000,
            calculatedMileage: 38.5,
            fuelFillFlag: 'F',
          ),
          FuelLog(
            id: 'l2',
            userId: '',
            vehicleId: 'v1',
            runId: 2,
            date: '$ym-05',
            fuelType: 'Standard petrol',
            fuelCost: 1000,
            litersToFill: 10.0,
            fromOdometer: 1400,
            calculatedMileage: 40.0,
            fuelFillFlag: 'F',
          ),
        ]);
        await CacheService.saveCachedFuelCards([
          FuelCard(
            id: 'fc1',
            userId: '',
            cardName: 'HDFC',
            cardLimit: 4000,
            limitUsed: 1000,
            isPrimary: true,
            lastResetAt: now,
          ),
        ]);
        await CacheService.saveCachedServiceLogs('v1', [
          ServiceLog(
            id: 's1',
            userId: '',
            vehicleId: 'v1',
            serviceDate: '$ym-03',
            odometer: 1200,
            serviceType: 'Oil Change',
            totalCost: 1200,
            nextDueKm: 4200,
          ),
        ]);

        final garage = GarageProvider();
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          _wrapM103(garage: garage, child: const HomeView()),
        );
        await tester.pump();

        expect(find.byKey(const Key('home_profile_avatar_btn')), findsOneWidget);
        expect(find.byType(UserAvatarWidget), findsOneWidget);
        expect(find.byIcon(PhosphorIconsRegular.gear), findsNothing);
        expect(find.byKey(const Key('home_appbar_vehicle_pill')), findsOneWidget);

        // Tapping AppBar vehicle pill opens VehiclePickerSheet.
        await tester.tap(find.byKey(const Key('home_appbar_vehicle_pill')));
        await tester.pumpAndSettle();
        expect(find.text('Select Active Vehicle'), findsOneWidget);
        Navigator.pop(tester.element(find.text('Select Active Vehicle')));
        await tester.pumpAndSettle();

        // Graph-to-grid gap >= 26dp and all 4 MetricTiles share identical height.
        final chartBottom = tester.getBottomLeft(find.byType(LineChart)).dy;
        final tiles = find.byType(MetricTile);
        expect(tiles, findsNWidgets(4));
        final firstTileTop = tester.getTopLeft(tiles.at(0)).dy;
        expect(firstTileTop - chartBottom, greaterThanOrEqualTo(26.0));

        final h0 = tester.getSize(tiles.at(0)).height;
        final h1 = tester.getSize(tiles.at(1)).height;
        final h2 = tester.getSize(tiles.at(2)).height;
        final h3 = tester.getSize(tiles.at(3)).height;
        expect(h0, equals(h1));
        expect(h2, equals(h3));
        expect(h0, greaterThanOrEqualTo(102.0));
      },
    );

    testWidgets(
      'Account & Settings renders profile card, 2 uniform 58dp rows, Edit Profile & About Tadren modals',
      (tester) async {
        await CacheService.saveCachedVehicles([
          Vehicle(id: 'v1', userId: '', name: 'Duke 390', isActive: true),
        ]);
        final garage = GarageProvider();
        final auth = AuthProvider();

        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          _wrapM103(garage: garage, auth: auth, child: const SettingsView()),
        );
        await tester.pump();

        expect(find.text('Account & Settings'), findsOneWidget);
        expect(find.text('TADREN ${AppVersion.appVersion}'), findsNothing);
        expect(find.byKey(const Key('settings_top_account_card')), findsOneWidget);

        final r1 = tester.getSize(find.byKey(const Key('settings_row_notifications'))).height;
        final r2 = tester.getSize(find.byKey(const Key('settings_row_about'))).height;
        expect(r1, equals(58.0));
        expect(r2, equals(58.0));

        // Open Edit Profile sheet and save a custom display name offline.
        await tester.tap(find.byKey(const Key('settings_top_account_card')));
        await tester.pumpAndSettle();
        expect(find.text('ACCOUNT & PROFILE'), findsOneWidget);
        await tester.enterText(
          find.byKey(const Key('profile_display_name_input')),
          'Rider Alpha',
        );
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(find.text('Rider Alpha'), findsOneWidget);

        // Open About Tadren sheet.
        await tester.ensureVisible(find.byKey(const Key('settings_row_about')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('settings_row_about')));
        await tester.pumpAndSettle();
        expect(find.text('About Tadren'), findsOneWidget);
        expect(find.text(AppVersion.display), findsOneWidget);
        expect(find.text('Every run leaves a mark.'), findsOneWidget);
        expect(find.text('User Guide'), findsOneWidget);
        expect(find.text('Developer Support'), findsOneWidget);
      },
    );

    testWidgets(
      'UploadView modal removes close X, balances Row 2 & displays KeyboardInputHud above simulated keyboard',
      (tester) async {
        await CacheService.saveCachedVehicles([
          Vehicle(id: 'v1', userId: '', name: 'Duke 390', isActive: true),
        ]);
        await CacheService.saveCachedFuelCards([
          FuelCard(
            id: 'fc1',
            userId: '',
            cardName: 'Shell Fleet',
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

        await tester.pumpWidget(
          _wrapM103(
            garage: garage,
            child: const MainShell(),
          ),
        );
        await tester.pump();

        await tester.tap(find.text('Log').first);
        await tester.pumpAndSettle();

        expect(find.byTooltip('Close'), findsNothing);
        expect(
          tester
              .getSize(find.byWidgetPredicate((w) => w is CockpitSegmentedBar))
              .height,
          equals(44.0),
        );
        expect(
          tester.getBottomRight(find.text('Mark Fill-Up')).dy,
          lessThanOrEqualTo(780.0),
        );

        // Equal height Row 2 controls.
        final fullTankH = tester
            .getSize(find.ancestor(of: find.text('Full Tank'), matching: find.byType(Container)).at(1))
            .height;
        final cardChipH = tester
            .getSize(find.ancestor(of: find.text('Fuel Card'), matching: find.byType(Container)).first)
            .height;
        expect(fullTankH, equals(44.0));
        expect(cardChipH, equals(44.0));

        // Simulate system keyboard open while focusing COST / Service inputs (no outer Scaffold consuming viewInsets).
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 780),
              viewInsets: EdgeInsets.only(bottom: 280),
            ),
            child: _wrapM103(
              garage: garage,
              child: const Material(
                child: UploadView(isModalSheet: true),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(KeyboardInputHud), findsOneWidget);
        expect(find.byKey(const Key('keyboard_hud_done_btn')), findsOneWidget);

        // Also check Service mode KeyboardInputHud when viewInsets > 0 & a field is focused.
        await tester.tap(find.text('Service'));
        await tester.pump();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Service Name (Optional)'),
          'Chain Clean',
        );
        await tester.pumpAndSettle();
        expect(find.byType(KeyboardInputHud), findsOneWidget);
        expect(find.text('Chain Clean'), findsWidgets);
      },
    );

    testWidgets(
      'Insights, Utilities & Reports eliminate green telemetry noise and keep symmetric card heights',
      (tester) async {
        final now = DateTime.now();
        final ym = DateFormat('yyyy-MM').format(now);
        await CacheService.saveCachedVehicles([
          Vehicle(
            id: 'v1',
            userId: '',
            name: 'Duke 390',
            isActive: true,
            pucExpiryDate: DateFormat('yyyy-MM-dd').format(now.add(const Duration(days: 90))),
          ),
        ]);
        await CacheService.setFuelColorHex('XP95', '#00D084');
        await CacheService.saveCachedLogs('v1', [
          FuelLog(
            id: 'l1',
            userId: '',
            vehicleId: 'v1',
            runId: 1,
            date: '$ym-01',
            fuelType: 'XP95',
            fuelCost: 1000,
            litersToFill: 10.0,
            fromOdometer: 1000,
            calculatedMileage: 35.0,
            fuelFillFlag: 'F',
          ),
          FuelLog(
            id: 'l2',
            userId: '',
            vehicleId: 'v1',
            runId: 2,
            date: '$ym-10',
            fuelType: 'XP95',
            fuelCost: 1000,
            litersToFill: 10.0,
            fromOdometer: 1350,
            calculatedMileage: 35.0,
            fuelFillFlag: 'F',
          ),
        ]);
        final garage = GarageProvider();

        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        // Insights
        await tester.pumpWidget(
          _wrapM103(garage: garage, child: const CalculationsView()),
        );
        await tester.pump();

        expect(find.byKey(const Key('insights_customize_fuel_colors_btn')), findsNothing);
        expect(
          tester
              .getSize(find.byWidgetPredicate((w) => w is CockpitSegmentedBar))
              .height,
          equals(44.0),
        );
        final avgText = tester.widget<Text>(find.text('35.00 km/l').first);
        expect(avgText.style?.color, AppSemanticColors.dark.textPrimary);

        // Utilities (5 rows >= 60dp + neutral healthy PUC status)
        await tester.pumpWidget(
          _wrapM103(garage: garage, child: const UtilitiesView()),
        );
        await tester.pump();

        final pucBadge = tester.widget<Text>(find.textContaining('days Left'));
        expect(pucBadge.data, endsWith('days Left'));
        expect(pucBadge.style?.color, AppSemanticColors.dark.textSecondary);
        expect(
          tester.getSize(find.ancestor(of: find.text('Fuel Cards'), matching: find.byType(ConstrainedBox)).first).height,
          greaterThanOrEqualTo(60.0),
        );

        // ReportsView: equal format cards & zero mileageGreen text/icons.
        await tester.pumpWidget(
          _wrapM103(garage: garage, child: const ReportsView()),
        );
        await tester.pump();
        final downloadBtnText = tester.widget<Text>(find.text('Download CSV'));
        expect(downloadBtnText.style?.color, AppSemanticColors.dark.accentPrimary);
        final pdfCardH = tester
            .getSize(find.ancestor(of: find.text('PDF Report (.pdf)'), matching: find.byType(AnimatedContainer)).first)
            .height;
        final csvCardH = tester
            .getSize(find.ancestor(of: find.text('CSV Sheet (.csv)'), matching: find.byType(AnimatedContainer)).first)
            .height;
        expect(pdfCardH, equals(csvCardH));
      },
    );
  });
}
