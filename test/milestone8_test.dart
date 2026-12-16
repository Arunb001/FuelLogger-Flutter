import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fuel_logger/config/env_dev.dart';
import 'package:fuel_logger/config/version.dart';
import 'package:fuel_logger/models/fuel_log.dart';
import 'package:fuel_logger/models/service_log.dart';
import 'package:fuel_logger/models/vehicle.dart';
import 'package:fuel_logger/models/vehicle_insurance.dart';
import 'package:fuel_logger/providers/auth_provider.dart';
import 'package:fuel_logger/providers/garage_provider.dart';
import 'package:fuel_logger/providers/theme_provider.dart';
import 'package:fuel_logger/services/cache_service.dart';
import 'package:fuel_logger/services/report_service.dart';
import 'package:fuel_logger/theme/app_theme.dart';
import 'package:fuel_logger/views/calculations/calculations_view.dart';
import 'package:fuel_logger/views/home/home_view.dart';
import 'package:fuel_logger/views/settings/settings_view.dart';
import 'package:fuel_logger/views/shell/main_shell.dart';
import 'package:fuel_logger/views/upload/upload_view.dart';
import 'package:fuel_logger/views/utilities/insurance_view.dart';
import 'package:fuel_logger/views/utilities/reports_view.dart';
import 'package:fuel_logger/views/utilities/utilities_view.dart';
import 'package:fuel_logger/views/utilities/vehicle_fc_view.dart';
import 'package:fuel_logger/widgets/mode_toggle_bar.dart';
import 'package:fuel_logger/widgets/vehicle_appbar_title.dart';

Widget _wrapM8({
  required Widget child,
  required GarageProvider garage,
  ThemeMode themeMode = ThemeMode.dark,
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
    SharedPreferences.setMockInitialValues({});
    await CacheService.init();
  });

  group('Milestone 8 Unit Tests — Insurance, Vehicle FC, Service Name & Reports', () {
    test('AppVersion targets 3.6.0 (39)', () {
      expect(AppVersion.appVersion, '3.6.0');
      expect(AppVersion.buildNumber, 39);
      expect(AppVersion.display, 'Tadren - 3.6.0 (39)');
    });

    test('VehicleInsurance status thresholds (upcoming, active, expiringSoon <=15d, expired) work cleanly', () {
      final now = DateTime(2026, 11, 30);

      const upcoming = VehicleInsurance(
        id: 'i1',
        userId: 'u1',
        vehicleId: 'v1',
        insuranceName: 'Future Policy',
        validFrom: '2026-12-10',
        validTo: '2027-12-09',
      );
      expect(upcoming.status(now), InsuranceStatus.upcoming);

      const active = VehicleInsurance(
        id: 'i2',
        userId: 'u1',
        vehicleId: 'v1',
        insuranceName: 'HDFC ERGO',
        validFrom: '2026-01-01',
        validTo: '2027-01-15',
      );
      expect(active.status(now), InsuranceStatus.active);
      expect(active.remainingDays(now), 46);

      const soon = VehicleInsurance(
        id: 'i3',
        userId: 'u1',
        vehicleId: 'v1',
        insuranceName: 'ICICI Lombard',
        validFrom: '2025-12-10',
        validTo: '2026-12-10',
      );
      expect(soon.status(now), InsuranceStatus.expiringSoon);
      expect(soon.remainingDays(now), 10);

      const expired = VehicleInsurance(
        id: 'i4',
        userId: 'u1',
        vehicleId: 'v1',
        insuranceName: 'Old Policy',
        validFrom: '2025-01-01',
        validTo: '2026-11-25',
      );
      expect(expired.status(now), InsuranceStatus.expired);
      expect(expired.remainingDays(now), -5);
    });

    test('Vehicle FC status thresholds (<=30d expiring soon), renewal presets & optional clear work accurately', () {
      final now = DateTime(2026, 11, 30);
      expect(Vehicle.fcRenewalOptions, [12, 24, 60, 180]);

      final v = Vehicle(id: 'v1', userId: 'u1', name: 'Honda City');
      expect(v.fcStatus(now), FcStatus.notSet);

      final valid = v.copyWith(fcValidTo: '2027-03-01', fcRenewalMonths: 24);
      expect(valid.fcStatus(now), FcStatus.valid);
      expect(valid.computeNextFcExpiry(now: now), DateTime(2029, 3, 1));

      final soon = v.copyWith(fcValidTo: '2026-12-20');
      expect(soon.fcStatus(now), FcStatus.expiringSoon);
      expect(soon.fcRemainingDays(now), 20);

      final expired = v.copyWith(fcValidTo: '2026-11-20', fcRenewalMonths: 12);
      expect(expired.fcStatus(now), FcStatus.expired);
      expect(expired.computeNextFcExpiry(now: now), DateTime(2027, 11, 30));

      final cleared = expired.copyWith(
        clearFcValidFrom: true,
        clearFcValidTo: true,
        clearFcRenewalMonths: true,
      );
      expect(cleared.fcStatus(now), FcStatus.notSet);
      expect(cleared.fcRenewalMonths, isNull);
    });

    test('GarageProvider CRUD persists multiple insurance policies, FC dates, and service_name', () async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'local_v1', userId: '', name: 'City', isActive: true),
      ]);
      final garage = GarageProvider();

      expect(
        await garage.addVehicleInsurance(
          insuranceName: 'Tata AIG Zero Dep',
          validFrom: '2026-11-01',
          validTo: '2027-10-31',
        ),
        isTrue,
      );
      expect(
        await garage.addVehicleInsurance(
          insuranceName: 'Old Policy',
          validFrom: '2025-11-01',
          validTo: '2026-10-31',
        ),
        isTrue,
      );
      expect(garage.insurances.length, 2);

      final firstId = garage.insurances.first.id;
      expect(
        await garage.updateVehicleInsurance(firstId, {
          'insurance_name': 'Tata AIG Renewed',
        }),
        isTrue,
      );
      expect(garage.insurances.first.insuranceName, 'Tata AIG Renewed');

      expect(await garage.deleteVehicleInsurance(garage.insurances.last.id), isTrue);
      expect(garage.insurances.length, 1);

      expect(
        await garage.updateVehicleFc(
          fcValidFrom: '2026-01-01',
          fcValidTo: '2028-01-01',
          fcRenewalMonths: 60,
        ),
        isTrue,
      );
      expect(garage.activeVehicle?.fcValidTo, '2028-01-01');
      expect(garage.activeVehicle?.fcRenewalMonths, 60);

      expect(
        await garage.addServiceLog(
          serviceDate: '2026-11-28',
          odometer: 12000,
          serviceType: 'General Repair',
          serviceName: '12,000 km Paid Service',
          totalCost: 2450,
        ),
        isTrue,
      );
      expect(garage.serviceLogs.first.serviceName, '12,000 km Paid Service');
    });

    test('ReportService filters durations, exports privacy-safe CSV, and builds valid PDF bytes', () async {
      final now = DateTime(2026, 11, 30);
      final thisMonth = ReportService.resolveRange(ReportDuration.thisMonth, now: now);
      expect(thisMonth.from, DateTime(2026, 11, 1));
      expect(thisMonth.to, DateTime(2026, 11, 30));

      final lastMonth = ReportService.resolveRange(ReportDuration.lastMonth, now: now);
      expect(lastMonth.from, DateTime(2026, 10, 1));
      expect(lastMonth.to, DateTime(2026, 10, 31));

      final fuels = [
        FuelLog(
          id: 'f1',
          userId: 'u1',
          vehicleId: 'v1',
          runId: 1,
          date: '2026-10-15',
          fuelType: 'Standard petrol',
          fuelCost: 900,
          litersToFill: 9.0,
          fromOdometer: 1000,
        ),
        FuelLog(
          id: 'f2',
          userId: 'u1',
          vehicleId: 'v1',
          runId: 2,
          date: '2026-11-20',
          fuelType: 'XP95',
          stationName: 'IndianOil',
          fuelCost: 1100,
          litersToFill: 10.0,
          fromOdometer: 1350,
        ),
      ];
      const services = [
        ServiceLog(
          id: 's1',
          userId: 'u1',
          vehicleId: 'v1',
          serviceDate: '2026-11-22',
          odometer: 1380,
          serviceType: 'General Repair',
          serviceName: 'Annual Oil Change',
          serviceCenter: 'Authorized Hub',
          totalCost: 1850,
        ),
      ];

      final novFuels = ReportService.filterFuelLogs(fuels, thisMonth.from, thisMonth.to);
      final novServices = ReportService.filterServiceLogs(services, thisMonth.from, thisMonth.to);
      expect(novFuels.length, 1);
      expect(novServices.length, 1);

      final combinedCsv = ReportService.generateCsv(
        scope: ReportDataScope.both,
        fuelLogs: novFuels,
        serviceLogs: novServices,
      );
      expect(combinedCsv, contains('# FUEL LOGS'));
      expect(combinedCsv, contains('# SERVICE LOGS'));
      expect(combinedCsv, contains('Annual Oil Change'));
      expect(combinedCsv, isNot(contains('fuel_consumed')));

      final pdfBytes = await ReportService.generatePdf(
        vehicleName: 'Honda City',
        range: thisMonth,
        scope: ReportDataScope.both,
        fuelLogs: novFuels,
        serviceLogs: novServices,
      );
      expect(pdfBytes.length, greaterThan(500));
      expect(ascii.decode(pdfBytes.take(5).toList()), startsWith('%PDF-'));
    });
  });

  group('Milestone 8 Widget & Navigation Tests', () {
    testWidgets('P8.1 MainShell Back returns non-Home tab to Home first, then warns before exit',
        (tester) async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'local_v1', userId: '', name: 'Bike', isActive: true),
      ]);
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(380, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_wrapM8(garage: garage, child: const MainShell()));
      await tester.pump();

      await tester.tap(find.text('Insights'));
      await tester.pumpAndSettle();
      expect(find.byType(VehicleAppBarTitle), findsOneWidget);

      // 1st system back from Insights jumps back to Home
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('CARD BALANCE'), findsOneWidget);
      expect(find.text('Press back again to exit'), findsNothing);

      // Next system back on Home surfaces 2-tap exit prompt instead of immediate close
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Press back again to exit'), findsOneWidget);
    });

    testWidgets('P8.1 VehicleAppBarTitle switches active vehicle inline', (tester) async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'City', isActive: true, iconKey: 'car'),
        Vehicle(id: 'v2', userId: '', name: 'Duke', isActive: false, iconKey: 'bike'),
      ]);
      final garage = GarageProvider();

      await tester.pumpWidget(_wrapM8(garage: garage, child: const CalculationsView()));
      expect(find.text('Insights'), findsOneWidget);
      expect(find.text('City'), findsOneWidget);

      await tester.tap(find.text('City'));
      await tester.pumpAndSettle();
      expect(find.text('Select Active Vehicle'), findsOneWidget);

      await tester.tap(find.text('Duke'));
      await tester.pumpAndSettle();
      expect(garage.activeVehicleName, 'Duke');
    });

    testWidgets('P8.2 HomeView uses pipe separator, omits extra subtitle, and shows Service Name cleanly',
        (tester) async {
      final dueDate = DateFormat('yyyy-MM-dd')
          .format(DateTime.now().add(const Duration(days: 5)));
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'City', isActive: true),
      ]);
      await CacheService.saveCachedLogs('v1', [
        FuelLog(
          id: 'l1',
          userId: '',
          vehicleId: 'v1',
          runId: 1,
          date: '2026-11-20',
          fuelType: 'Standard petrol',
          fuelCost: 1000,
          litersToFill: 10,
          fromOdometer: 4200,
        ),
      ]);
      await CacheService.saveCachedServiceLogs('v1', [
        ServiceLog(
          id: 's1',
          userId: '',
          vehicleId: 'v1',
          serviceDate: '2026-11-22',
          odometer: 4100,
          serviceType: 'General Repair',
          serviceName: 'Brake Overhaul',
          serviceCenter: 'Apex Motors',
          totalCost: 1900,
          nextDueKm: 4700,
          nextDueDate: dueDate,
        ),
      ]);
      final garage = GarageProvider();

      await tester.pumpWidget(_wrapM8(garage: garage, child: const HomeView()));
      expect(find.text('500 km | 5d'), findsOneWidget);
      expect(find.textContaining('Due at'), findsNothing);
      expect(find.text('Brake Overhaul'), findsOneWidget);
      expect(find.text('See all'), findsOneWidget);
    });

    testWidgets('P8.3 & P8.4 Settings omits subtitle/moved cards and UploadView uses CockpitSegmentedBar + Manage Fuel Types',
        (tester) async {
      await CacheService.saveCachedVehicles([
        Vehicle(id: 'v1', userId: '', name: 'City', isActive: true),
      ]);
      final garage = GarageProvider();

      await tester.pumpWidget(_wrapM8(garage: garage, child: const SettingsView()));
      expect(find.textContaining('follow your phone system theme'), findsNothing);
      expect(find.text('System'), findsOneWidget);
      expect(find.text('Light'), findsOneWidget);
      expect(find.text('Dark'), findsOneWidget);
      expect(find.text('Black Mode'), findsOneWidget);
      expect(find.text('Inbox'), findsNothing);

      await tester.pumpWidget(_wrapM8(garage: garage, child: const UploadView()));
      expect(find.byWidgetPredicate((w) => w is CockpitSegmentedBar), findsOneWidget);
      await tester.tap(find.textContaining('More Details ('));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('upload_single_grade_manage_row')));
      await tester.pumpAndSettle();
      expect(find.text('Manage Fuel Types'), findsOneWidget);
    });

    testWidgets('P8.5–P8.8 Utilities 5-card Hub pushes InsuranceView, VehicleFcView, and ReportsView under Light & Dark themes',
        (tester) async {
      final soonDate = DateFormat('yyyy-MM-dd')
          .format(DateTime.now().add(const Duration(days: 12)));
      await CacheService.saveCachedVehicles([
        Vehicle(
          id: 'v1',
          userId: '',
          name: 'City',
          isActive: true,
          fcValidTo: soonDate,
          fcRenewalMonths: 60,
        ),
      ]);
      final garage = GarageProvider();

      tester.view.physicalSize = const Size(420, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final mode in [ThemeMode.dark, ThemeMode.light]) {
        await tester.pumpWidget(
          _wrapM8(garage: garage, themeMode: mode, child: const UtilitiesView()),
        );
        expect(find.text('Fuel Cards'), findsOneWidget);
        expect(find.text('Pollution Certificate'), findsOneWidget);
        expect(find.text('Insurance Policies'), findsOneWidget);
        expect(find.text('Vehicle FC'), findsOneWidget);
        expect(find.text('Reports & CSV Backup'), findsOneWidget);
      }

      // Open Insurance
      await tester.tap(find.text('Insurance Policies'));
      await tester.pumpAndSettle();
      expect(find.byType(InsuranceView), findsOneWidget);
      expect(find.text('No Insurance Policies Added'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      // Open Vehicle FC
      await tester.tap(find.text('Vehicle FC'));
      await tester.pumpAndSettle();
      expect(find.byType(VehicleFcView), findsOneWidget);
      expect(find.text('1 Yr'), findsOneWidget);
      expect(find.text('2 Yr'), findsOneWidget);
      expect(find.text('5 Yr'), findsOneWidget);
      expect(find.text('15 Yr'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      // Open Reports
      await tester.tap(find.text('Reports & CSV Backup'));
      await tester.pumpAndSettle();
      expect(find.byType(ReportsView), findsOneWidget);
      expect(find.text('Data Backup & CSV Transfer'), findsOneWidget);
      expect(find.text('Generate Report'), findsOneWidget);
      expect(find.text('This Month'), findsOneWidget);
      expect(find.text('Last Month'), findsOneWidget);
      expect(find.text('From – To'), findsOneWidget);
      for (final category in ['Fuel', 'Service', 'Trips']) {
        final chipFinder = find.widgetWithText(FilterChip, category);
        expect(chipFinder, findsOneWidget);
        expect(tester.widget<FilterChip>(chipFinder).selected, isTrue);
      }
    });
  });
}
