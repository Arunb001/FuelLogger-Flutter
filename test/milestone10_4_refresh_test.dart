import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_logger/config/env_dev.dart';
import 'package:fuel_logger/models/vehicle.dart';
import 'package:fuel_logger/providers/auth_provider.dart';
import 'package:fuel_logger/providers/garage_provider.dart';
import 'package:fuel_logger/providers/theme_provider.dart';
import 'package:fuel_logger/services/cache_service.dart';
import 'package:fuel_logger/theme/app_theme.dart';
import 'package:fuel_logger/views/calculations/calculations_view.dart';
import 'package:fuel_logger/views/home/home_view.dart';
import 'package:fuel_logger/views/logs/logs_view.dart';
import 'package:fuel_logger/views/utilities/fuel_cards_view.dart';
import 'package:fuel_logger/views/utilities/insurance_view.dart';
import 'package:fuel_logger/views/utilities/pollution_certificate_view.dart';
import 'package:fuel_logger/views/utilities/utilities_view.dart';
import 'package:fuel_logger/views/utilities/vehicle_fc_view.dart';
import 'package:fuel_logger/widgets/tadren_refresh_indicator.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrapM104({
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

  group('Milestone 10.4 — Signal-Red R1 Tachometer Pull-to-Refresh', () {
    testWidgets(
      'ClampingScrollPhysics: Pull arc progression (PULL RPM -> RELEASE -> haptic once), SYNCING guard & smooth collapse',
      (tester) async {
        final haptics = <String?>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (MethodCall call) async {
            if (call.method == 'HapticFeedback.vibrate') {
              haptics.add(call.arguments as String?);
            }
            return null;
          },
        );
        addTearDown(() {
          tester.binding.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        int refreshCalls = 0;
        Completer<void>? pendingRefresh;

        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: ThemeMode.dark,
            home: Scaffold(
              body: TadrenRefreshIndicator(
                onRefresh: () {
                  refreshCalls++;
                  pendingRefresh = Completer<void>();
                  return pendingRefresh!.future;
                },
                child: ListView(
                  physics: const ClampingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  children: const [
                    SizedBox(height: 200, child: Center(child: Text('Top Item'))),
                  ],
                ),
              ),
            ),
          ),
        );

        expect(find.text('PULL RPM'), findsNothing);
        expect(find.text('SYNCING'), findsNothing);

        // Partial downward pull (~48dp * 0.65 = 31.2dp < 84dp): reveals PULL RPM
        final gesture = await tester.startGesture(const Offset(180, 300));
        await gesture.moveBy(const Offset(0, 60));
        await tester.pump();
        expect(find.text('PULL RPM'), findsOneWidget);
        expect(find.text('RELEASE'), findsNothing);
        expect(haptics, isEmpty);
        expect(refreshCalls, 0);

        // Exceed threshold (>= 84dp pull travel): RELEASE + one-shot mediumImpact
        await gesture.moveBy(const Offset(0, 120));
        await tester.pump();
        expect(find.text('RELEASE'), findsOneWidget);
        expect(haptics, ['HapticFeedbackType.mediumImpact']);

        // Extra drag past threshold does NOT duplicate haptic
        await gesture.moveBy(const Offset(0, 40));
        await tester.pump();
        expect(haptics.length, 1);

        // Release finger -> enters SYNCING
        await gesture.up();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(refreshCalls, 1);
        expect(find.text('SYNCING'), findsOneWidget);
        expect(find.byType(CustomPaint), findsWidgets);

        // Attempting a second pull while already syncing is ignored safely
        await tester.drag(find.text('Top Item'), const Offset(0, 160));
        await tester.pump();
        expect(refreshCalls, 1);

        // Complete refresh -> smoothly collapses tray
        pendingRefresh!.complete();
        await tester.pumpAndSettle();
        expect(find.text('SYNCING'), findsNothing);
        expect(find.text('PULL RPM'), findsNothing);
      },
    );

    testWidgets(
      'BouncingScrollPhysics: short pull cancels cleanly and threshold pull triggers SYNCING',
      (tester) async {
        int calls = 0;
        Completer<void>? gate;

        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: ThemeMode.light,
            home: Scaffold(
              body: TadrenRefreshIndicator(
                onRefresh: () {
                  calls++;
                  gate = Completer<void>();
                  return gate!.future;
                },
                child: const SingleChildScrollView(
                  physics: BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  child: SizedBox(
                    height: 300,
                    child: Center(child: Text('Swiss Content')),
                  ),
                ),
              ),
            ),
          ),
        );

        // Incomplete pull cancels back to idle cleanly
        final shortPull = await tester.startGesture(const Offset(180, 260));
        await shortPull.moveBy(const Offset(0, 50));
        await tester.pump();
        expect(find.text('PULL RPM'), findsOneWidget);
        await shortPull.up();
        await tester.pumpAndSettle();
        expect(calls, 0);
        expect(find.text('PULL RPM'), findsNothing);

        // Full pull crosses threshold cleanly on BouncingScrollPhysics
        final fullPull = await tester.startGesture(const Offset(180, 260));
        await fullPull.moveBy(const Offset(0, 220));
        await tester.pump();
        expect(find.text('RELEASE'), findsOneWidget);
        await fullPull.up();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(calls, 1);
        expect(find.text('SYNCING'), findsOneWidget);

        gate!.complete();
        await tester.pumpAndSettle();
        expect(find.text('SYNCING'), findsNothing);
      },
    );

    testWidgets(
      'All 8 views use TadrenRefreshIndicator (zero stock RefreshIndicator) & horizontal pill strip stays isolated on HomeView',
      (tester) async {
        await CacheService.saveCachedVehicles([
          Vehicle(
            id: 'v1',
            userId: '',
            name: 'Interceptor 350',
            isActive: true,
            colorKey: '#3B82F6',
          ),
          Vehicle(
            id: 'v2',
            userId: '',
            name: 'City ZX',
            isActive: false,
            colorKey: 'blue',
          ),
        ]);
        final garage = GarageProvider();

        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        for (final mode in [ThemeMode.dark, ThemeMode.light]) {
          final views = <Widget>[
            const HomeView(),
            const CalculationsView(),
            const LogsView(),
            const UtilitiesView(),
            const FuelCardsView(),
            const InsuranceView(),
            const PollutionCertificateView(),
            const VehicleFcView(),
          ];

          for (final view in views) {
            await tester.pumpWidget(
              _wrapM104(garage: garage, themeMode: mode, child: view),
            );
            await tester.pump();
            expect(find.byType(TadrenRefreshIndicator), findsOneWidget);
            expect(find.byType(RefreshIndicator), findsNothing);
          }
        }

        // Verify horizontal swipe on HomeView vehicle strip does NOT trigger vertical tachometer
        await tester.pumpWidget(
          _wrapM104(garage: garage, themeMode: ThemeMode.dark, child: const HomeView()),
        );
        await tester.pump();
        await tester.drag(find.text('Interceptor 350'), const Offset(-100, 0));
        await tester.pump();
        expect(find.text('PULL RPM'), findsNothing);
        expect(find.text('SYNCING'), findsNothing);
      },
    );
  });
}
