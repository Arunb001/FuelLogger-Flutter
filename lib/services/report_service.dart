import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/fuel_log.dart';
import '../models/service_log.dart';
import '../utils/formatters.dart';
import 'csv_service.dart';

enum ReportDuration {
  thisMonth,
  lastMonth,
  customRange,
}

enum ReportDataScope {
  fuel,
  service,
  both,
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

/// Filters Fuel & Service logs by date range and exports CSV or pure-Dart PDF reports.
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

  static String generateCsv({
    required ReportDataScope scope,
    required List<FuelLog> fuelLogs,
    required List<ServiceLog> serviceLogs,
  }) {
    switch (scope) {
      case ReportDataScope.fuel:
        return CsvService.exportLogsToCsv(fuelLogs);
      case ReportDataScope.service:
        return CsvService.exportServiceLogsToCsv(serviceLogs);
      case ReportDataScope.both:
        return CsvService.exportCombinedReportCsv(fuelLogs, serviceLogs);
    }
  }

  static Future<Uint8List> generatePdf({
    required String vehicleName,
    required ReportDateRange range,
    required ReportDataScope scope,
    required List<FuelLog> fuelLogs,
    required List<ServiceLog> serviceLogs,
  }) async {
    final doc = pw.Document(
      title: 'Fuel Logger Report - $vehicleName',
      author: 'Fuel Logger',
    );

    final includeFuel =
        scope == ReportDataScope.fuel || scope == ReportDataScope.both;
    final includeService =
        scope == ReportDataScope.service || scope == ReportDataScope.both;

    final totalFuelCost =
        fuelLogs.fold<double>(0.0, (sum, l) => sum + l.fuelCost);
    final totalFuelLiters =
        fuelLogs.fold<double>(0.0, (sum, l) => sum + l.litersToFill);
    final totalServiceCost =
        serviceLogs.fold<double>(0.0, (sum, s) => sum + s.totalCost);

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
                  'Fuel Logger Report',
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
              'Vehicle: $vehicleName   |   Period: ${range.formattedSpan}',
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
              'Generated by Fuel Logger',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
            ),
            pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
            ),
          ],
        ),
        build: (context) {
          final widgets = <pw.Widget>[
            _buildSummaryRow(
              includeFuel: includeFuel,
              includeService: includeService,
              fuelCount: fuelLogs.length,
              totalFuelCost: totalFuelCost,
              totalFuelLiters: totalFuelLiters,
              serviceCount: serviceLogs.length,
              totalServiceCost: totalServiceCost,
            ),
            pw.SizedBox(height: 16),
          ];

          if (includeFuel) {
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

          if (includeService) {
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
          l.date,
          l.fuelType,
          (l.stationName ?? '').trim().isEmpty ? '-' : l.stationName!.trim(),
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
          s.serviceDate,
          s.serviceType,
          (s.serviceName ?? '').trim().isEmpty ? '-' : s.serviceName!.trim(),
          '${Formatters.odometer(s.odometer)} km',
          (s.serviceCenter ?? '').trim().isEmpty
              ? '-'
              : s.serviceCenter!.trim(),
          _pdfCurrency(s.totalCost),
        ];
      }).toList(),
    );
  }
}
