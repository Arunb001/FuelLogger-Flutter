import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/fuel_log.dart';
import '../models/service_log.dart';
import '../models/trip.dart';
import '../models/vehicle.dart';
import '../utils/formatters.dart';
import 'csv_service.dart';
import 'trip_cost_calculator.dart';

enum ReportDuration {
  thisMonth,
  lastMonth,
  customRange,
}

enum ReportDataScope {
  fuel,
  service,
  both,
  trips,
  all,
}

enum ReportFormat {
  csv,
  pdf,
}

class ReportDateRange {
  final DateTime from;
  final DateTime to;

  const ReportDateRange({required this.from, required this.to});

  String get formattedSpan =>
      '${DateFormat('dd MMM yyyy').format(from)} - ${DateFormat('dd MMM yyyy').format(to)}';

  String get fileSlug =>
      '${DateFormat('yyyyMMdd').format(from)}_${DateFormat('yyyyMMdd').format(to)}';
}

/// Filters Fuel, Service & Trip records by date range and exports CSV or pure-Dart PDF reports.
class ReportService {
  static ReportDateRange resolveRange(
    ReportDuration duration, {
    DateTime? customFrom,
    DateTime? customTo,
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    switch (duration) {
      case ReportDuration.thisMonth:
        return ReportDateRange(
          from: DateTime(today.year, today.month, 1),
          to: today,
        );
      case ReportDuration.lastMonth:
        final prevMonthEnd = DateTime(today.year, today.month, 0);
        return ReportDateRange(
          from: DateTime(prevMonthEnd.year, prevMonthEnd.month, 1),
          to: prevMonthEnd,
        );
      case ReportDuration.customRange:
        final startRaw = customFrom ?? DateTime(today.year, today.month, 1);
        final endRaw = customTo ?? today;
        final start = DateTime(startRaw.year, startRaw.month, startRaw.day);
        final end = DateTime(endRaw.year, endRaw.month, endRaw.day);
        if (end.isBefore(start)) {
          return ReportDateRange(from: end, to: start);
        }
        return ReportDateRange(from: start, to: end);
    }
  }

  static DateTime? _parseDay(String raw) {
    final clean = raw.trim().split(' ').first.split('T').first;
    final dt = DateTime.tryParse(clean);
    if (dt == null) return null;
    return DateTime(dt.year, dt.month, dt.day);
  }

  static bool _inRange(String rawDate, DateTime from, DateTime to) {
    final day = _parseDay(rawDate);
    if (day == null) return false;
    return !day.isBefore(from) && !day.isAfter(to);
  }

  static List<FuelLog> filterFuelLogs(
    List<FuelLog> logs,
    DateTime from,
    DateTime to,
  ) {
    return logs.where((l) => _inRange(l.date, from, to)).toList();
  }

  static List<ServiceLog> filterServiceLogs(
    List<ServiceLog> logs,
    DateTime from,
    DateTime to,
  ) {
    return logs.where((l) => _inRange(l.serviceDate, from, to)).toList();
  }

  /// Filters trips inclusively by local [Trip.startedAt] calendar day.
  static List<Trip> filterTrips(
    List<Trip> trips, {
    DateTime? from,
    DateTime? to,
    bool includeOpen = true,
  }) {
    final fromDay =
        from == null ? null : DateTime(from.year, from.month, from.day);
    final toDay = to == null ? null : DateTime(to.year, to.month, to.day);

    return trips.where((t) {
      if (!includeOpen && t.isOpen) return false;
      final localStart = t.startedAt.toLocal();
      final startDay =
          DateTime(localStart.year, localStart.month, localStart.day);
      if (fromDay != null && startDay.isBefore(fromDay)) return false;
      if (toDay != null && startDay.isAfter(toDay)) return false;
      return true;
    }).toList();
  }

  static ({bool fuel, bool service, bool trips}) _resolveCategories({
    ReportDataScope? scope,
    bool? includeFuel,
    bool? includeService,
    bool? includeTrips,
  }) {
    final resolvedFuel = includeFuel ??
        (scope != null &&
            (scope == ReportDataScope.fuel ||
                scope == ReportDataScope.both ||
                scope == ReportDataScope.all));
    final resolvedService = includeService ??
        (scope != null &&
            (scope == ReportDataScope.service ||
                scope == ReportDataScope.both ||
                scope == ReportDataScope.all));
    final resolvedTrips = (includeTrips ?? false) ||
        scope == ReportDataScope.trips ||
        scope == ReportDataScope.all;
    return (fuel: resolvedFuel, service: resolvedService, trips: resolvedTrips);
  }

  static String generateCsv({
    ReportDataScope? scope,
    bool? includeFuel,
    bool? includeService,
    bool includeTrips = false,
    List<FuelLog> fuelLogs = const [],
    List<ServiceLog> serviceLogs = const [],
    List<Trip> trips = const [],
    Vehicle? vehicle,
    Map<String, TripCostBreakdown>? tripBreakdownsById,
  }) {
    final cats = _resolveCategories(
      scope: scope,
      includeFuel: includeFuel,
      includeService: includeService,
      includeTrips: includeTrips,
    );

    final selectedCount =
        (cats.fuel ? 1 : 0) + (cats.service ? 1 : 0) + (cats.trips ? 1 : 0);
    if (selectedCount == 0) return '';

    if (selectedCount == 1) {
      if (cats.fuel) return CsvService.exportLogsToCsv(fuelLogs);
      if (cats.service) return CsvService.exportServiceLogsToCsv(serviceLogs);
      return CsvService.exportTripsToCsv(
        trips,
        vehicle: vehicle,
        breakdownsById: tripBreakdownsById,
      );
    }

    return CsvService.exportMultiCategoryReportCsv(
      includeFuel: cats.fuel,
      includeService: cats.service,
      includeTrips: cats.trips,
      fuelLogs: fuelLogs,
      serviceLogs: serviceLogs,
      trips: trips,
      vehicle: vehicle,
      tripBreakdownsById: tripBreakdownsById,
    );
  }

  static Future<Uint8List> generatePdf({
    required String vehicleName,
    required ReportDateRange range,
    ReportDataScope? scope,
    bool? includeFuel,
    bool? includeService,
    bool includeTrips = false,
    List<FuelLog> fuelLogs = const [],
    List<ServiceLog> serviceLogs = const [],
    List<Trip> trips = const [],
    Map<String, TripCostBreakdown>? tripBreakdownsById,
  }) async {
    final safeVehicle = _pdfSafeText(vehicleName);
    final doc = pw.Document(
      title: 'Tadren Report - $safeVehicle',
      author: 'Tadren',
    );

    final cats = _resolveCategories(
      scope: scope,
      includeFuel: includeFuel,
      includeService: includeService,
      includeTrips: includeTrips,
    );

    final totalFuelCost =
        fuelLogs.fold<double>(0.0, (sum, l) => sum + l.fuelCost);
    final totalFuelLiters =
        fuelLogs.fold<double>(0.0, (sum, l) => sum + l.litersToFill);
    final totalServiceCost =
        serviceLogs.fold<double>(0.0, (sum, s) => sum + s.totalCost);

    var totalTripDistance = 0.0;
    var totalTripUsedFuel = 0.0;
    var totalTripService = 0.0;
    var totalTripExpenses = 0.0;
    var totalTripSpend = 0.0;
    if (cats.trips) {
      for (final trip in trips) {
        final b = tripBreakdownsById?[trip.id];
        totalTripDistance += b?.tripDistanceKm ?? trip.distanceKm;
        totalTripUsedFuel +=
            b?.effectiveUsedFuelCost ?? trip.effectiveUsedFuelCost;
        totalTripService += b?.serviceCost ?? trip.serviceCost;
        totalTripExpenses += b?.expensesCost ?? trip.expensesCost;
        totalTripSpend += b?.totalTripCost ?? trip.totalTripCost;
      }
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Tadren Report',
                  style: const pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.grey900,
                  ),
                ),
                pw.Text(
                  DateFormat('dd MMM yyyy').format(DateTime.now()),
                  style: const pw.TextStyle(
                    fontSize: 10,
                    color: PdfColors.grey700,
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'Vehicle: $safeVehicle   |   Period: ${range.formattedSpan}',
              style: const pw.TextStyle(
                fontSize: 10.5,
                color: PdfColors.grey700,
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Divider(color: PdfColors.grey300, height: 1),
            pw.SizedBox(height: 10),
          ],
        ),
        footer: (context) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Generated by Tadren',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
            ),
            pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
            ),
          ],
        ),
        build: (context) {
          final widgets = <pw.Widget>[];

          if (cats.fuel || cats.service) {
            widgets.add(
              _buildSummaryRow(
                includeFuel: cats.fuel,
                includeService: cats.service,
                fuelCount: fuelLogs.length,
                totalFuelCost: totalFuelCost,
                totalFuelLiters: totalFuelLiters,
                serviceCount: serviceLogs.length,
                totalServiceCost: totalServiceCost,
              ),
            );
            widgets.add(pw.SizedBox(height: 16));
          }

          if (cats.fuel) {
            widgets.add(
              pw.Text(
                'Fuel Logs (${fuelLogs.length})',
                style: const pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.grey900,
                ),
              ),
            );
            widgets.add(pw.SizedBox(height: 8));
            if (fuelLogs.isEmpty) {
              widgets.add(
                pw.Text(
                  'No fuel records found in the selected period.',
                  style: const pw.TextStyle(
                    fontSize: 10,
                    color: PdfColors.grey600,
                  ),
                ),
              );
            } else {
              widgets.add(_buildFuelTable(fuelLogs));
            }
            widgets.add(pw.SizedBox(height: 18));
          }

          if (cats.service) {
            widgets.add(
              pw.Text(
                'Service Logs (${serviceLogs.length})',
                style: const pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.grey900,
                ),
              ),
            );
            widgets.add(pw.SizedBox(height: 8));
            if (serviceLogs.isEmpty) {
              widgets.add(
                pw.Text(
                  'No service records found in the selected period.',
                  style: const pw.TextStyle(
                    fontSize: 10,
                    color: PdfColors.grey600,
                  ),
                ),
              );
            } else {
              widgets.add(_buildServiceTable(serviceLogs));
            }
            widgets.add(pw.SizedBox(height: 18));
          }

          if (cats.trips) {
            widgets.add(
              pw.Text(
                'Trips Summary',
                style: const pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.grey900,
                ),
              ),
            );
            widgets.add(pw.SizedBox(height: 8));
            widgets.addAll(
              _buildTripsSummaryRows(
                totalTrips: trips.length,
                totalDistanceKm: totalTripDistance,
                usedFuelCost: totalTripUsedFuel,
                serviceCost: totalTripService,
                otherExpenses: totalTripExpenses,
                totalTripSpend: totalTripSpend,
              ),
            );
            widgets.add(pw.SizedBox(height: 14));
            widgets.add(
              pw.Text(
                'Trips (${trips.length})',
                style: const pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.grey900,
                ),
              ),
            );
            widgets.add(pw.SizedBox(height: 8));
            if (trips.isEmpty) {
              widgets.add(
                pw.Text(
                  'No trip records found in the selected period.',
                  style: const pw.TextStyle(
                    fontSize: 10,
                    color: PdfColors.grey600,
                  ),
                ),
              );
            } else {
              widgets.add(
                _buildTripsTable(
                  trips,
                  tripBreakdownsById: tripBreakdownsById,
                ),
              );
            }
          }

          return widgets;
        },
      ),
    );

    return doc.save();
  }

  static String _pdfCurrency(double amount) {
    // Use plain ASCII INR prefix so Helvetica PDF built-in font renders cleanly everywhere
    return 'INR ${NumberFormat('#,##0.00').format(amount)}';
  }

  /// Sanitizes Unicode symbols (e.g. `→`, `₹`, `–`) for Helvetica WinAnsi PDF rendering.
  static String _pdfSafeText(String raw) {
    return raw
        .replaceAll('→', '->')
        .replaceAll('–', '-')
        .replaceAll('—', '-')
        .replaceAll('‘', "'")
        .replaceAll('’', "'")
        .replaceAll('“', '"')
        .replaceAll('”', '"')
        .replaceAll('•', '-')
        .replaceAll('₹', 'INR ')
        .replaceAll(RegExp(r'[^\x20-\x7E\xA0-\xFF]'), '?')
        .trim();
  }

  static pw.Widget _buildSummaryRow({
    required bool includeFuel,
    required bool includeService,
    required int fuelCount,
    required double totalFuelCost,
    required double totalFuelLiters,
    required int serviceCount,
    required double totalServiceCost,
  }) {
    final boxes = <pw.Widget>[];
    if (includeFuel) {
      boxes.add(
        _summaryBox('Fuel Spend ($fuelCount)', _pdfCurrency(totalFuelCost)),
      );
      boxes.add(
        _summaryBox('Total Volume', '${totalFuelLiters.toStringAsFixed(2)} L'),
      );
    }
    if (includeService) {
      boxes.add(
        _summaryBox(
          'Service Spend ($serviceCount)',
          _pdfCurrency(totalServiceCost),
        ),
      );
    }
    if (includeFuel && includeService) {
      boxes.add(
        _summaryBox(
          'Combined Spend',
          _pdfCurrency(totalFuelCost + totalServiceCost),
        ),
      );
    }

    return pw.Row(
      children: [
        for (int i = 0; i < boxes.length; i++) ...[
          pw.Expanded(child: boxes[i]),
          if (i < boxes.length - 1) pw.SizedBox(width: 8),
        ],
      ],
    );
  }

  static pw.Widget _summaryBox(String label, String value) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: PdfColors.grey300, width: 0.6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            label,
            style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            value,
            style: const pw.TextStyle(
              fontSize: 11.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.grey900,
            ),
          ),
        ],
      ),
    );
  }

  static List<pw.Widget> _buildTripsSummaryRows({
    required int totalTrips,
    required double totalDistanceKm,
    required double usedFuelCost,
    required double serviceCost,
    required double otherExpenses,
    required double totalTripSpend,
  }) {
    final row1 = [
      _summaryBox('Total Trips', '$totalTrips'),
      _summaryBox(
        'Total Distance',
        '${NumberFormat('#,##0.0').format(totalDistanceKm)} km',
      ),
      _summaryBox('Used Fuel Cost', _pdfCurrency(usedFuelCost)),
    ];
    final row2 = [
      _summaryBox('Service Cost', _pdfCurrency(serviceCost)),
      _summaryBox('Other Expenses', _pdfCurrency(otherExpenses)),
      _summaryBox('Total Trip Spend', _pdfCurrency(totalTripSpend)),
    ];

    pw.Widget buildRow(List<pw.Widget> boxes) => pw.Row(
          children: [
            for (int i = 0; i < boxes.length; i++) ...[
              pw.Expanded(child: boxes[i]),
              if (i < boxes.length - 1) pw.SizedBox(width: 8),
            ],
          ],
        );

    return [
      buildRow(row1),
      pw.SizedBox(height: 8),
      buildRow(row2),
    ];
  }

  static pw.Widget _buildFuelTable(List<FuelLog> logs) {
    final sorted = List<FuelLog>.from(logs)
      ..sort((a, b) => a.runId.compareTo(b.runId));

    return pw.TableHelper.fromTextArray(
      headerStyle: const pw.TextStyle(
        fontSize: 8.5,
        fontWeight: pw.FontWeight.bold,
        color: PdfColors.white,
      ),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey800),
      cellStyle: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey900),
      oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey100),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
      headers: const [
        'Run',
        'Date',
        'Fuel Type',
        'Station',
        'Odometer',
        'Litres',
        'Cost',
        'Fill',
      ],
      data: sorted.map((l) {
        return [
          '#${l.runId}',
          _pdfSafeText(l.date),
          _pdfSafeText(l.fuelType),
          (l.stationName ?? '').trim().isEmpty
              ? '-'
              : _pdfSafeText(l.stationName!),
          Formatters.odometer(l.fromOdometer),
          l.litersToFill.toStringAsFixed(2),
          _pdfCurrency(l.fuelCost),
          l.fuelFillFlag == 'F' ? 'Full' : 'Partial',
        ];
      }).toList(),
    );
  }

  static pw.Widget _buildServiceTable(List<ServiceLog> logs) {
    final sorted = List<ServiceLog>.from(logs)
      ..sort((a, b) => b.serviceDate.compareTo(a.serviceDate));

    return pw.TableHelper.fromTextArray(
      headerStyle: const pw.TextStyle(
        fontSize: 8.5,
        fontWeight: pw.FontWeight.bold,
        color: PdfColors.white,
      ),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey800),
      cellStyle: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey900),
      oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey100),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
      headers: const [
        'Date',
        'Type',
        'Service Name',
        'Odometer',
        'Center',
        'Cost',
      ],
      data: sorted.map((s) {
        return [
          _pdfSafeText(s.serviceDate),
          _pdfSafeText(s.serviceType),
          (s.serviceName ?? '').trim().isEmpty
              ? '-'
              : _pdfSafeText(s.serviceName!),
          '${Formatters.odometer(s.odometer)} km',
          (s.serviceCenter ?? '').trim().isEmpty
              ? '-'
              : _pdfSafeText(s.serviceCenter!),
          _pdfCurrency(s.totalCost),
        ];
      }).toList(),
    );
  }

  static pw.Widget _buildTripsTable(
    List<Trip> trips, {
    Map<String, TripCostBreakdown>? tripBreakdownsById,
  }) {
    final sorted = List<Trip>.from(trips)
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));

    return pw.TableHelper.fromTextArray(
      headerStyle: const pw.TextStyle(
        fontSize: 8,
        fontWeight: pw.FontWeight.bold,
        color: PdfColors.white,
      ),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey800),
      cellStyle: const pw.TextStyle(fontSize: 8, color: PdfColors.grey900),
      oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey100),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      columnWidths: const {
        0: pw.FlexColumnWidth(1.5),
        1: pw.FlexColumnWidth(2.0),
        2: pw.FlexColumnWidth(0.85),
        3: pw.FlexColumnWidth(1.0),
        4: pw.FlexColumnWidth(1.15),
        5: pw.FlexColumnWidth(1.0),
        6: pw.FlexColumnWidth(1.0),
        7: pw.FlexColumnWidth(1.15),
      },
      cellAlignments: const {
        0: pw.Alignment.centerLeft,
        1: pw.Alignment.centerLeft,
        2: pw.Alignment.centerLeft,
        3: pw.Alignment.centerRight,
        4: pw.Alignment.centerRight,
        5: pw.Alignment.centerRight,
        6: pw.Alignment.centerRight,
        7: pw.Alignment.centerRight,
      },
      headers: const [
        'Trip Name',
        'Route',
        'Status',
        'Distance',
        'Used Fuel',
        'Service',
        'Expenses',
        'Total Spend',
      ],
      data: sorted.map((t) {
        final b = tripBreakdownsById?[t.id];
        final distKm = b?.tripDistanceKm ?? t.distanceKm;
        final usedFuel =
            b?.effectiveUsedFuelCost ?? t.effectiveUsedFuelCost;
        final isEst = b?.isEstimated ?? t.usedFuelIsEstimated;
        final serviceCost = b?.serviceCost ?? t.serviceCost;
        final expensesCost = b?.expensesCost ?? t.expensesCost;
        final totalSpend = b?.totalTripCost ?? t.totalTripCost;

        final tripName = t.tripName.trim().isEmpty
            ? 'Untitled Trip'
            : _pdfSafeText(t.tripName);
        final route = t.routeStops.isEmpty
            ? '-'
            : _pdfSafeText(t.routeStops.join(' -> '));
        final distLabel = distKm > 0
            ? '${NumberFormat('#,##0.0').format(distKm)} km'
            : '-';
        final usedFuelLabel = isEst && usedFuel > 0
            ? '${_pdfCurrency(usedFuel)}\n(Est)'
            : _pdfCurrency(usedFuel);

        return [
          tripName,
          route,
          t.isOpen ? 'Open' : 'Closed',
          distLabel,
          usedFuelLabel,
          _pdfCurrency(serviceCost),
          _pdfCurrency(expensesCost),
          _pdfCurrency(totalSpend),
        ];
      }).toList(),
    );
  }
}
