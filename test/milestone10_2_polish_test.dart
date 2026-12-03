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
import 'package:fuel_logger/views/settings/settings_view.dart';
import 'package:fuel_logger/views/shell/main_shell.dart';
import 'package:fuel_logger/widgets/metric_tile.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrapM102({
  required GarageProvider garage,
  ThemeMode themeMode = ThemeMode.dark,
  required Widget child,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
      ChangeNotifierProvider<GarageProvider>.value(value: garage),
      ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider()),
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

  group('Milestone 10.2 — Vehicle Color Graph, Fuel Preset Bars & Layout Symmetry', () {
    testWidgets(
      'Home binds active vehicle pill border/dot & sparkline to active colorKey while + Log stays Signal Red',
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
            fuelCost: 1000,
            litersToFill: 10.0,
            fromOdometer: 1000,
            fuelFillFlag: 'F',
          ),
          FuelLog(
            id: 'l2',
            userId: '',
            vehicleId: 'v1',
            runId: 2,
            date: '$ym-02',
            fuelType: 'Standard petrol',
            fuelCost: 1050,
            litersToFill: 10.0,
            fromOdometer: 1320,
            fuelFillFlag: 'F',
          ),
          FuelLog(
            id: 'l3',
            userId: '',
            vehicleId: 'v1',
            runId: 3,
            date: '$ym-03',
            fuelType: 'Standard petrol',
            fuelCost: 1413,
            litersToFill: 10.0,
            fromOdometer: 1650,
            fuelFillFlag: 'F',
          ),
        ]);
        await CacheService.saveCachedLogs('v2', [
          FuelLog(
            id: 'l21',
            userId: '',
            vehicleId: 'v2',
            runId: 1,
            date: '$ym-01',
            fuelType: 'Standard petrol',
            fuelCost: 1500,
            litersToFill: 15.0,
            fromOdometer: 10000,
            fuelFillFlag: 'F',
          ),
          FuelLog(
            id: 'l22',
            userId: '',
            vehicleId: 'v2',
            runId: 2,
            date: '$ym-02',
            fuelType: 'Standard petrol',
            fuelCost: 1500,
            litersToFill: 15.0,
            fromOdometer: 10220,
            fuelFillFlag: 'F',
          ),
          FuelLog(
            id: 'l23',
            userId: '',
            vehicleId: 'v2',
            runId: 3,
            date: '$ym-03',
            fuelType: 'Standard petrol',
            fuelCost: 1500,
            litersToFill: 15.0,
            fromOdometer: 10450,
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
            lastResetAt: now,
          ),
        ]);
        await CacheService.saveCachedServiceLogs('v1', [
          ServiceLog(
            id: 's1',
            userId: '',
            vehicleId: 'v1',
            serviceDate: '$ym-02',
            odometer: 1500,
            serviceType: 'General Repair',
            serviceName: 'Oil & Chain Kit',
            totalCost: 1450,
            nextDueKm: 4500,
          ),
        ]);

        final garage = GarageProvider();

        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          _wrapM102(
            garage: garage,
            themeMode: ThemeMode.dark,
            child: const MainShell(),
          ),
        );
        await tester.pump();

        // Sparkline stroke matches active vehicle's custom #FF4D00 hex.
        final lineChart = tester.widget<LineChart>(
          find.descendant(
            of: find.byType(HomeView),
            matching: find.byType(LineChart),
          ),
        );
        expect(lineChart.data.lineBarsData.first.color, const Color(0xFFFF4D00));

        // Active vehicle pill border uses active vehicle color (#FF4D00).
        final activePillContainer = tester.widget<AnimatedContainer>(
          find.ancestor(
            of: find.text('Interceptor 350'),
            matching: find.byType(AnimatedContainer),
          ),
        );
        final pillDecoration =
            activePillContainer.decoration as BoxDecoration;
        expect(
          pillDecoration.border?.top.color,
          const Color(0xFFFF4D00),
        );

        // + Log primary CTA remains locked to Signal Red (#E63946 Dark).
        final logContainer = tester.widget<Container>(
          find
              .ancestor(
                of: find.byIcon(PhosphorIconsBold.plus),
                matching: find.byType(Container),
              )
              .first,
        );
        final logDec = logContainer.decoration as BoxDecoration;
        expect(logDec.color, AppSemanticColors.dark.accentPrimary);

        // Switching vehicle updates graph color dynamically, keeping + Log Signal Red.
        await garage.switchVehicle(garage.vehicles[1]);
        await tester.pumpAndSettle();
        final nextChart = tester.widget<LineChart>(
          find.descendant(
            of: find.byType(HomeView),
            matching: find.byType(LineChart),
          ),
        );
        expect(
          nextChart.data.lineBarsData.first.color,
          AppTheme.vehiclePrimaryColors['blue'],
        );
        expect(
          (tester
                  .widget<Container>(
                    find
                        .ancestor(
                          of: find.byIcon(PhosphorIconsBold.plus),
                          matching: find.byType(Container),
                        )
                        .first,
                  )
                  .decoration as BoxDecoration)
              .color,
          AppSemanticColors.dark.accentPrimary,
        );
      },
    );

    testWidgets(
      'All 4 Home MetricTiles share equal height, Recent Fuel & Latest Service cards match geometry, and MONTH SPEND totals current month',
      (tester) async {
        final now = DateTime.now();
        final ym = DateFormat('yyyy-MM').format(now);
        final monAbbr = DateFormat('MMM').format(now).toUpperCase();

        await CacheService.saveCachedVehicles([
          Vehicle(id: 'v1', userId: '', name: 'Duke 390', isActive: true),
        ]);
        await CacheService.saveCachedLogs('v1', [
          FuelLog(
            id: 'l1',
            userId: '',
            vehicleId: 'v1',
            runId: 10,
            date: '$ym-01',
            fuelType: 'XP95',
            fuelCost: 1000,
            litersToFill: 9.0,
            fromOdometer: 3200,
            fuelFillFlag: 'F',
          ),
          FuelLog(
            id: 'l2',
            userId: '',
            vehicleId: 'v1',
            runId: 11,
            date: '$ym-02',
            fuelType: 'XP95',
            fuelCost: 2463,
            litersToFill: 20.0,
            fromOdometer: 3868,
            fuelFillFlag: 'F',
          ),
        ]);
        await CacheService.saveCachedLogs('v2', [
          FuelLog(
            id: 'l21',
            userId: '',
            vehicleId: 'v2',
            runId: 1,
            date: '$ym-01',
            fuelType: 'Standard petrol',
            fuelCost: 1500,
            litersToFill: 15.0,
            fromOdometer: 10000,
            fuelFillFlag: 'F',
          ),
          FuelLog(
            id: 'l22',
            userId: '',
            vehicleId: 'v2',
            runId: 2,
            date: '$ym-02',
            fuelType: 'Standard petrol',
            fuelCost: 1500,
            litersToFill: 15.0,
            fromOdometer: 10220,
            fuelFillFlag: 'F',
          ),
          FuelLog(
            id: 'l23',
            userId: '',
            vehicleId: 'v2',
            runId: 3,
            date: '$ym-03',
            fuelType: 'Standard petrol',
            fuelCost: 1500,
            litersToFill: 15.0,
            fromOdometer: 10450,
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
            lastResetAt: now,
          ),
        ]);
        await CacheService.saveCachedServiceLogs('v1', [
          ServiceLog(
            id: 's1',
            userId: '',
            vehicleId: 'v1',
            serviceDate: '$ym-02',
            odometer: 3868,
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
            _wrapM102(garage: garage, themeMode: mode, child: const HomeView()),
          );

          expect(find.text('MONTH SPEND'), findsOneWidget);
          expect(find.text('₹3,463'), findsOneWidget);
          expect(find.text('2 FILLS • $monAbbr'), findsOneWidget);
          expect(find.text('RECENT FUEL LOG (#11)'), findsOneWidget);
          expect(find.text('LATEST SERVICE'), findsOneWidget);

          final tiles = find.byType(MetricTile);
          expect(tiles, findsNWidgets(4));
          final h0 = tester.getSize(tiles.at(0)).height;
          final h1 = tester.getSize(tiles.at(1)).height;
          final h2 = tester.getSize(tiles.at(2)).height;
          final h3 = tester.getSize(tiles.at(3)).height;
          expect(h0, greaterThanOrEqualTo(102.0));
          expect(h0, equals(h1));
          expect(h2, equals(h3));
          expect(h0, equals(h2));

          final fuelCardH =
              tester.getSize(find.byKey(const Key('home_recent_fuel_card'))).height;
          final svcCardH = tester
              .getSize(find.byKey(const Key('home_latest_service_card')))
              .height;
          expect(fuelCardH, greaterThanOrEqualTo(82.0));
          expect(fuelCardH, equals(svcCardH));
        }
      },
    );

    testWidgets(
      'CalculationsView binds FUEL GRADE COMPARISON bars & dots dynamically to user preset colors',
      (tester) async {
        await CacheService.saveCachedVehicles([
          Vehicle(id: 'v1', userId: '', name: 'Bike', isActive: true),
        ]);
        await CacheService.setFuelColorHex('XP95', '#00D084');
        await CacheService.setFuelColorHex('Standard petrol', '#3B82F6');

        await CacheService.saveCachedLogs('v1', [
          FuelLog(
            id: 'l1',
            userId: '',
            vehicleId: 'v1',
            runId: 1,
            date: '2026-11-01',
            fuelType: 'XP95',
            fuelCost: 1000,
            litersToFill: 10.0,
            fromOdometer: 1000,
            fuelFillFlag: 'F',
          ),
          FuelLog(
            id: 'l2',
            userId: '',
            vehicleId: 'v1',
            runId: 2,
            date: '2026-11-10',
            fuelType: 'XP95',
            fuelCost: 1000,
            litersToFill: 10.0,
            fromOdometer: 1350,
            fuelFillFlag: 'F',
          ),
          FuelLog(
            id: 'l3',
            userId: '',
            vehicleId: 'v1',
            runId: 3,
            date: '2026-11-20',
            fuelType: 'Standard petrol',
            fuelCost: 1000,
            litersToFill: 10.0,
            fromOdometer: 1650,
            fuelFillFlag: 'F',
          ),
        ]);

        final garage = GarageProvider();
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          _wrapM102(garage: garage, child: const CalculationsView()),
        );
        await tester.pump();

        expect(find.text('FUEL GRADE COMPARISON'), findsOneWidget);
        expect(find.byKey(const Key('insights_customize_fuel_colors_btn')), findsOneWidget);
        expect(find.byKey(const Key('fuel_grade_dot_XP95')), findsOneWidget);

        // Find progress indicators inside FUEL GRADE COMPARISON card and verify preset colors.
        final bars = tester
            .widgetList<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
            .toList();
        expect(
          (bars[0].valueColor as AlwaysStoppedAnimation<Color>).value,
          const Color(0xFF00D084),
        );
        expect(
          (bars[1].valueColor as AlwaysStoppedAnimation<Color>).value,
          const Color(0xFF3B82F6),
        );

        // Updating fuel color via GarageProvider live-updates the bar color.
        await garage.updateFuelTypeColor('XP95', '#EC4899');
        await tester.pump();
        final updatedBars = tester
            .widgetList<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
            .toList();
        expect(
          (updatedBars[0].valueColor as AlwaysStoppedAnimation<Color>).value,
          const Color(0xFFEC4899),
        );

        // Tapping Colors opens Manage Fuel Types dialog cleanly.
        await tester.tap(find.byKey(const Key('insights_customize_fuel_colors_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Manage Fuel Types'), findsOneWidget);
      },
    );

    testWidgets(
      'SettingsView enforces uniform 58dp row height across bottom card & persists custom hex vehicle color',
      (tester) async {
        await CacheService.saveCachedVehicles([
          Vehicle(id: 'v1', userId: '', name: 'Interceptor 350', isActive: true),
        ]);
        final garage = GarageProvider();

        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          _wrapM102(garage: garage, child: const SettingsView()),
        );
        await tester.pump();

        expect(find.text('TADREN ${AppVersion.appVersion}'), findsOneWidget);

        final r1 = tester.getSize(find.byKey(const Key('settings_row_notifications'))).height;
        final r2 = tester.getSize(find.byKey(const Key('settings_row_account'))).height;
        final r3 = tester.getSize(find.byKey(const Key('settings_row_guide'))).height;
        final r4 = tester.getSize(find.byKey(const Key('settings_row_support'))).height;
        expect(r1, equals(58.0));
        expect(r2, equals(58.0));
        expect(r3, equals(58.0));
        expect(r4, equals(58.0));

        // Open custom vehicle color dialog & apply custom hex color.
        await tester.tap(find.byKey(const Key('settings_custom_vehicle_color_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Vehicle Color'), findsOneWidget);
        await tester.enterText(find.byType(TextField), '2563EB');
        await tester.tap(find.text('Apply'));
        await tester.pumpAndSettle();
        expect(garage.activeVehicle?.colorKey, '#2563EB');
      },
    );
  });
}
