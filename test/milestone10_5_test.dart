import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_logger/config/env_dev.dart';
import 'package:fuel_logger/config/version.dart';
import 'package:fuel_logger/models/driving_licence.dart';
import 'package:fuel_logger/models/fuel_log.dart';
import 'package:fuel_logger/models/service_log.dart';
import 'package:fuel_logger/models/vehicle.dart';
import 'package:fuel_logger/providers/auth_provider.dart';
import 'package:fuel_logger/providers/garage_provider.dart';
import 'package:fuel_logger/providers/theme_provider.dart';
import 'package:fuel_logger/services/cache_service.dart';
import 'package:fuel_logger/services/telemetry_service.dart';
import 'package:fuel_logger/theme/app_theme.dart';
import 'package:fuel_logger/views/calculations/calculations_view.dart';
import 'package:fuel_logger/views/home/home_view.dart';
import 'package:fuel_logger/views/logs/logs_view.dart';
import 'package:fuel_logger/views/shell/main_shell.dart';
import 'package:fuel_logger/views/utilities/driving_licence_view.dart';
import 'package:fuel_logger/views/utilities/insurance_view.dart';
import 'package:fuel_logger/views/utilities/pollution_certificate_view.dart';
import 'package:fuel_logger/views/utilities/utilities_view.dart';
import 'package:fuel_logger/widgets/fuel_type_manager_dialog.dart';
import 'package:fuel_logger/widgets/service_editor.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrapM105({
  required GarageProvider garage,
  ThemeMode themeMode = ThemeMode.dark,
  double textScale = 1.0,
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
  setUpAll(() {
    EnvDev.init();
  });

  setUp(() async {
    EnvDev.init();
    SharedPreferences.setMockInitialValues({});
    await CacheService.init();
    TelemetryService.resetForTesting();
  });

  group('Milestone 10.5 — QA Fixes, Floating Nav, Driving Licence & Telemetry', () {
    test('UI-03: Swiss Light contrast tokens & dedicated inputBorder lock', () {
      expect(AppSemanticColors.light.costAmber, const Color(0xFF8A5200));
      expect(AppSemanticColors.light.textMuted, const Color(0xFF6B6B70));
      expect(AppSemanticColors.light.inputBorder, const Color(0xFF85857F));
      expect(AppSemanticColors.dark.inputBorder, const Color(0xFF6E7385));
      expect(AppSemanticColors.black.inputBorder, const Color(0xFF6A6A76));
      expect(AppSemanticColors.black.cardBorder, Colors.transparent);

      final lightInput = AppTheme.lightTheme.inputDecorationTheme.enabledBorder
          as OutlineInputBorder;
      final darkInput = AppTheme.darkTheme.inputDecorationTheme.enabledBorder
          as OutlineInputBorder;
      final blackInput = AppTheme.blackTheme.inputDecorationTheme.enabledBorder
          as OutlineInputBorder;
      expect(lightInput.borderSide.color, const Color(0xFF85857F));
      expect(darkInput.borderSide.color, const Color(0xFF6E7385));
      expect(blackInput.borderSide.color, const Color(0xFF6A6A76));
    });

    test('BUG-02: Retired fuel & service types do not resurrect on refresh', () async {
      final garage = GarageProvider();
      final fuelLogs = [
        FuelLog(
          id: 'l1',
          userId: '',
          vehicleId: 'local_primary',
          runId: 1,
          date: '2026-12-01',
          fuelType: 'Standard / Unleaded',
          fuelCost: 500,
          litersToFill: 5,
          fromOdometer: 1000,
        ),
        FuelLog(
          id: 'l2',
          userId: '',
          vehicleId: 'local_primary',
          runId: 2,
          date: '2026-12-05',
          fuelType: 'XP95',
          fuelCost: 600,
          litersToFill: 5.5,
          fromOdometer: 1200,
        ),
      ];

      await garage.syncFuelTypesWithCloudAndLogs(fuelLogs);
      expect(garage.fuelTypes, containsAll(['Standard / Unleaded', 'XP95']));

      garage.removeCustomFuelType('XP95');
      expect(garage.fuelTypes, isNot(contains('XP95')));

      // Refresh / resync must keep retired XP95 out of active pickers.
      await garage.syncFuelTypesWithCloudAndLogs(fuelLogs);
      expect(garage.fuelTypes, ['Standard / Unleaded']);

      // Service types follow the exact same retirement persistence rule.
      final serviceLogs = [
        const ServiceLog(
          id: 's1',
          userId: '',
          vehicleId: 'local_primary',
          serviceDate: '2026-12-01',
          odometer: 1100,
          serviceType: 'Periodic Service',
          totalCost: 1500,
        ),
        const ServiceLog(
          id: 's2',
          userId: '',
          vehicleId: 'local_primary',
          serviceDate: '2026-12-04',
          odometer: 1150,
          serviceType: 'Brake Pad',
          totalCost: 850,
        ),
      ];

      await garage.syncServiceTypesWithCloudAndLogs(serviceLogs);
      expect(
        garage.serviceTypes,
        containsAll(['Periodic Service', 'Brake Pad']),
      );

      final removed = garage.removeCustomServiceType('Brake Pad');
      expect(removed, isTrue);
      expect(garage.serviceTypes, isNot(contains('Brake Pad')));

      await garage.syncServiceTypesWithCloudAndLogs(serviceLogs);
      expect(garage.serviceTypes, ['Periodic Service']);
    });

    testWidgets(
      'BUG-02: Deleting used fuel type prompts safely & Marks Edit preserves retired grade',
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
            date: '2026-12-05',
            fuelType: 'XP95',
            fuelCost: 600,
            litersToFill: 5.5,
            fromOdometer: 1200,
          ),
        ]);
        await CacheService.saveCachedFuelTypes(['Standard / Unleaded', 'XP95']);
        final garage = GarageProvider();

        await tester.pumpWidget(
          _wrapM105(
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

        await tester.tap(find.byTooltip('Delete XP95'));
        await tester.pumpAndSettle();

        expect(find.text('Remove "XP95"?'), findsOneWidget);
        expect(
          find.textContaining('Past entries in Marks & Insights are kept safely'),
          findsOneWidget,
        );
        await tester.tap(find.text('Remove'));
        await tester.pumpAndSettle();

        expect(garage.fuelTypes, ['Standard / Unleaded']);

        // Close dialog and inspect Edit Fill-Up on Marks for retired XP95 log.
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();

        await tester.pumpWidget(
          _wrapM105(garage: garage, child: const LogsView()),
        );
        await tester.pump();

        expect(find.text('#1 • XP95'), findsOneWidget);
        expect(find.textContaining('XP95'), findsWidgets);
        await tester.tap(find.textContaining('#1').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Edit Entry'));
        await tester.pumpAndSettle();

        // Retired 'XP95' remains selected cleanly inside Edit dialog dropdown.
        expect(find.text('Edit Entry #1'), findsOneWidget);
        expect(find.text('XP95'), findsWidgets);

        await tester.tap(find.text('Save Changes'));
        await tester.pumpAndSettle();
        expect(garage.fuelLogs.first.fuelType, 'XP95');
      },
    );

    testWidgets(
      'UI-01: MainShell renders detached floating capsule nav & clears scroll padding',
      (tester) async {
        await CacheService.saveCachedVehicles([
          Vehicle(id: 'v1', userId: '', name: 'Bike', isActive: true),
        ]);
        final garage = GarageProvider();

        for (final mode in [ThemeMode.dark, ThemeMode.light]) {
          tester.view.physicalSize = const Size(360, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(
            _wrapM105(garage: garage, themeMode: mode, child: const MainShell()),
          );
          await tester.pump();

          final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
          expect(scaffold.extendBody, isTrue);
          expect(find.byKey(const Key('floating_capsule_nav_bar')), findsOneWidget);
          expect(find.byKey(const Key('floating_nav_log_btn')), findsOneWidget);
          expect(find.text('Home'), findsOneWidget);
          expect(find.text('Insights'), findsOneWidget);
          expect(find.text('History'), findsOneWidget);
          expect(find.text('Utilities'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }

        // Scrollable clearance across views
        for (final view in const <Widget>[
          HomeView(),
          CalculationsView(),
          UtilitiesView(),
        ]) {
          await tester.pumpWidget(_wrapM105(garage: garage, child: view));
          await tester.pump();
          final sv = tester.widget<SingleChildScrollView>(
            find.byType(SingleChildScrollView).first,
          );
          final pad = sv.padding! as EdgeInsets;
          expect(pad.bottom, greaterThanOrEqualTo(96));
        }
      },
    );

    testWidgets(
      'BUG-03 & UI-02: Two-column date fields do not clip at 1.0x/1.3x and PUC labels stay untruncated',
      (tester) async {
        await CacheService.saveCachedVehicles([
          Vehicle(id: 'v1', userId: '', name: 'Interceptor 350', isActive: true),
        ]);
        final garage = GarageProvider();

        // Check PUC labels first
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          _wrapM105(garage: garage, child: const PollutionCertificateView()),
        );
        await tester.pump();
        expect(find.text('PUC Certificate'), findsOneWidget);
        expect(find.text('PUC Expiry Date'), findsOneWidget);
        expect(find.text('Pollution Certificate'), findsNothing);
        expect(find.text('PUC Expiry Date (YYYY-MM-DD)'), findsNothing);

        // Check Insurance Add sheet at both 1.0x and 1.3x scale on 360dp width
        for (final scale in [1.0, 1.3]) {
          await tester.pumpWidget(
            _wrapM105(
              garage: garage,
              textScale: scale,
              child: const InsuranceView(),
            ),
          );
          await tester.pump();
          await tester.tap(find.text('Add Insurance'));
          await tester.pumpAndSettle();

          expect(find.text('Valid From *'), findsOneWidget);
          expect(find.text('Valid To *'), findsOneWidget);
          expect(tester.takeException(), isNull);

          Navigator.of(tester.element(find.text('Valid From *'))).pop();
          await tester.pumpAndSettle();
        }

        // Check ServiceFormBody at 1.0x and 1.3x inside 360dp container
        for (final scale in [1.0, 1.3]) {
          await tester.pumpWidget(
            _wrapM105(
              garage: garage,
              textScale: scale,
              child: const Scaffold(
                body: SingleChildScrollView(
                  padding: EdgeInsets.all(16),
                  child: ServiceFormBody(),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(find.text('Service Date *'), findsOneWidget);
          expect(find.text('Next Due Date'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );

    test('FEAT-01: DrivingLicence validity thresholds & user-scoped cache work across vehicle switches', () async {
      final now = DateTime(2026, 12, 7);

      const upcoming = DrivingLicence(
        id: 'd1',
        userId: 'u1',
        licenceNo: 'TN01 20270001',
        validFrom: '2026-12-20',
        validTo: '2031-12-19',
      );
      expect(upcoming.status(now), DrivingLicenceStatus.upcoming);

      const active = DrivingLicence(
        id: 'd2',
        userId: 'u1',
        licenceNo: 'TN01 20210002',
        validFrom: '2021-01-01',
        validTo: '2030-01-15',
      );
      expect(active.status(now), DrivingLicenceStatus.active);

      const soon = DrivingLicence(
        id: 'd3',
        userId: 'u1',
        licenceNo: 'TN01 20210003',
        remark: 'Driver Ravi',
        validFrom: '2021-12-20',
        validTo: '2026-12-25',
      );
      expect(soon.status(now), DrivingLicenceStatus.expiringSoon);
      expect(soon.remainingDays(now), 18);

      const expired = DrivingLicence(
        id: 'd4',
        userId: 'u1',
        licenceNo: 'TN01 20200004',
        validFrom: '2020-01-01',
        validTo: '2026-12-01',
      );
      expect(expired.status(now), DrivingLicenceStatus.expired);
      expect(expired.remainingDays(now), -6);

      // Verify vehicle switch does not lose user-scoped licences
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Bike', isActive: true),
        Vehicle(id: 'v2', userId: '', name: 'Car'),
      ]);
      final garage = GarageProvider();
      final ok = await garage.addDrivingLicence(
        licenceNo: 'KA05 2022001234',
        remark: 'Personal • LMV',
        validFrom: '2022-01-01',
        validTo: '2042-01-01',
      );
      expect(ok, isTrue);
      expect(garage.drivingLicences.length, 1);

      await garage.switchVehicle(garage.vehicles.last);
      expect(garage.activeVehicleName, 'Car');
      expect(garage.drivingLicences.length, 1);
      expect(garage.drivingLicences.first.licenceNo, 'KA05 2022001234');
    });

    testWidgets(
      'FEAT-01: Utilities shows Driving Licence row & DrivingLicenceView creates/deletes cleanly',
      (tester) async {
        await CacheService.saveCachedVehicles([
          Vehicle(id: 'v1', userId: '', name: 'Bike', isActive: true),
        ]);
        final garage = GarageProvider();

        await tester.pumpWidget(
          _wrapM105(garage: garage, child: const UtilitiesView()),
        );
        await tester.pump();
        expect(find.text('Driving Licence'), findsOneWidget);
        expect(find.text('Personal & driver licences'), findsOneWidget);
        expect(find.text('ADD'), findsOneWidget);

        await tester.pumpWidget(
          _wrapM105(garage: garage, child: const DrivingLicenceView()),
        );
        await tester.pump();
        expect(find.text('No Driving Licences Added'), findsOneWidget);

        await tester.tap(find.text('Add Driving Licence'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Licence No. *'),
          'TN09 2020009999',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Remark (Optional)'),
          'Arun • LMV',
        );
        await tester.tap(find.text('Save Driving Licence'));
        await tester.pumpAndSettle();

        expect(garage.drivingLicences.length, 1);
        expect(find.text('TN09 2020009999'), findsOneWidget);
        expect(find.text('Arun • LMV'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    test('TELEM-01: TelemetryService sanitizes events without PII & guards init gracefully', () async {
      final events = <(String, Map<String, Object>)>[];
      TelemetryService.testEventSink = (name, params) => events.add((name, params));

      // Headless unit test without Android Firebase plugins must never throw
      final inited = await TelemetryService.init(
        flavor: 'dev',
        appVersion: AppVersion.appVersion,
        buildNumber: AppVersion.buildNumber,
      );
      expect(inited, isFalse);

      final clean = TelemetryService.sanitizeParameters({
        'is_partial': true,
        'has_fuel_card': false,
        'rows_count': 12,
        'skip_null': null,
        'format': 'pdf',
      });
      expect(clean, {
        'is_partial': 1,
        'has_fuel_card': 0,
        'rows_count': 12,
        'format': 'pdf',
      });

      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'Bike', isActive: true),
      ]);
      final garage = GarageProvider();

      await garage.addFuelLog(
        runId: 1,
        date: '2026-12-07',
        fuelType: 'Standard petrol',
        fuelCost: 500,
        litersToFill: 5,
        fromOdometer: 1000,
      );
      await garage.addServiceLog(
        serviceDate: '2026-12-07',
        odometer: 1050,
        serviceType: 'Oil Change',
        totalCost: 800,
      );
      await garage.addDrivingLicence(
        licenceNo: 'TN01 20260001',
        validFrom: '2026-01-01',
        validTo: '2046-01-01',
      );

      expect(events.map((e) => e.$1).toList(), [
        'fuel_logged',
        'service_logged',
        'driving_licence_added',
      ]);
      expect(events[0].$2, {'is_partial': 0, 'has_fuel_card': 0});
      expect(events[1].$2, {'service_type': 'Oil Change'});
      expect(events[2].$2, {'total_licences': 1});
    });
  });
}
