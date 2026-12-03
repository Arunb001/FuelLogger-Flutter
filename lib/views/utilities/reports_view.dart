import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import '../../providers/garage_provider.dart';
import '../../services/report_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/custom_snackbar.dart';
import '../../widgets/vehicle_appbar_title.dart';
import '../logs/csv_import_sheet.dart';

/// Reports & Data Backup hub inside Utilities (F13 / P8.8).
class ReportsView extends StatefulWidget {
  const ReportsView({super.key});

  @override
  State<ReportsView> createState() => _ReportsViewState();
}

class _ReportsViewState extends State<ReportsView> {
  ReportDuration _duration = ReportDuration.thisMonth;
  ReportDataScope _scope = ReportDataScope.both;
  ReportFormat _format = ReportFormat.pdf;
  DateTime _customFrom = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _customTo = DateTime.now();
  bool _isGenerating = false;

  Future<void> _downloadFullBackupCsv(GarageProvider garage) async {
    final csvContent = garage.exportFuelLogsToCsv();
    if (csvContent.isEmpty) {
      showCustomSnackBar(
        context,
        'No fuel logs available to export.',
        isError: true,
      );
      return;
    }

    final safeVehicle =
        garage.activeVehicleName.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final fileName = '${safeVehicle}_fuel_logs.csv';

    try {
      final bytes = Uint8List.fromList(utf8.encode(csvContent));
      final res = await FilePicker.saveFile(
        dialogTitle: 'Download Vehicle Logs (.csv)',
        fileName: fileName,
        bytes: bytes,
        mimeType: 'text/csv',
      );
      if (mounted && res != null) {
        showCustomSnackBar(context, '$fileName downloaded!');
      }
    } catch (e) {
      if (mounted) {
        showCustomSnackBar(context, 'Failed to export CSV: $e', isError: true);
      }
    }
  }

  Future<void> _pickCustomDate({required bool isStart}) async {
    final initial = isStart ? _customFrom : _customTo;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2010),
      lastDate: DateTime(2040),
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _customFrom = picked;
          if (_customTo.isBefore(_customFrom)) {
            _customTo = _customFrom;
          }
        } else {
          _customTo = picked;
          if (_customFrom.isAfter(_customTo)) {
            _customFrom = _customTo;
          }
        }
      });
    }
  }

  Future<void> _generateAndSaveReport(
    GarageProvider garage,
    ReportDateRange range,
    List fuelLogs,
    List serviceLogs,
  ) async {
    if (_isGenerating) return;
    final hasData = switch (_scope) {
      ReportDataScope.fuel => fuelLogs.isNotEmpty,
      ReportDataScope.service => serviceLogs.isNotEmpty,
      ReportDataScope.both => fuelLogs.isNotEmpty || serviceLogs.isNotEmpty,
    };

    if (!hasData) {
      showCustomSnackBar(
        context,
        'No records found for the selected duration.',
        isError: true,
      );
      return;
    }

    setState(() => _isGenerating = true);
    HapticFeedback.mediumImpact();

    final safeVehicle =
        garage.activeVehicleName.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final scopeSlug = switch (_scope) {
      ReportDataScope.fuel => 'fuel',
      ReportDataScope.service => 'service',
      ReportDataScope.both => 'fuel_service',
    };

    try {
      final Uint8List bytes;
      final String ext;
      final String mime;

      final filteredFuel = ReportService.filterFuelLogs(
        garage.fuelLogs,
        range.from,
        range.to,
      );
      final filteredService = ReportService.filterServiceLogs(
        garage.serviceLogs,
        range.from,
        range.to,
      );

      if (_format == ReportFormat.csv) {
        final csvStr = ReportService.generateCsv(
          scope: _scope,
          fuelLogs: filteredFuel,
          serviceLogs: filteredService,
        );
        bytes = Uint8List.fromList(utf8.encode(csvStr));
        ext = 'csv';
        mime = 'text/csv';
      } else {
        bytes = await ReportService.generatePdf(
          vehicleName: garage.activeVehicleName,
          range: range,
          scope: _scope,
          fuelLogs: filteredFuel,
          serviceLogs: filteredService,
        );
        ext = 'pdf';
        mime = 'application/pdf';
      }

      final fileName = '${safeVehicle}_${scopeSlug}_${range.fileSlug}.$ext';
      final saved = await FilePicker.saveFile(
        dialogTitle: 'Save Report ($fileName)',
        fileName: fileName,
        bytes: bytes,
        mimeType: mime,
      );

      if (mounted && saved != null) {
        showCustomSnackBar(context, '$fileName saved!');
      }
    } catch (e) {
      if (mounted) {
        showCustomSnackBar(
          context,
          'Could not generate report: $e',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isGenerating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final garage = context.watch<GarageProvider>();
    final range = ReportService.resolveRange(
      _duration,
      customFrom: _customFrom,
      customTo: _customTo,
    );
    final filteredFuel = ReportService.filterFuelLogs(
      garage.fuelLogs,
      range.from,
      range.to,
    );
    final filteredService = ReportService.filterServiceLogs(
      garage.serviceLogs,
      range.from,
      range.to,
    );

    final String matchPreview = switch (_scope) {
      ReportDataScope.fuel => '${filteredFuel.length} fuel logs matched',
      ReportDataScope.service =>
        '${filteredService.length} service logs matched',
      ReportDataScope.both =>
        '${filteredFuel.length} fuel + ${filteredService.length} service logs matched',
    };

    return Scaffold(
      appBar: AppBar(
        title: const VehicleAppBarTitle(title: 'Reports'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Card 1: Data Backup & CSV Transfer (moved from Settings)
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(PhosphorIconsRegular.export,
                                color: c.distanceBlue, size: 21),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Data Backup & CSV Transfer',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Import fill-up records from CSV or export all fuel logs for "${garage.activeVehicleName}".',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: c.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            ElevatedButton.icon(
                              onPressed: () => CsvImportSheet.show(context),
                              icon: const Icon(
                                PhosphorIconsRegular.uploadSimple,
                                size: 17,
                                color: Colors.white,
                              ),
                              label: const Text(
                                'Import CSV',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: c.accentPrimary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _downloadFullBackupCsv(garage),
                              icon: Icon(
                                PhosphorIconsRegular.download,
                                size: 17,
                                color: c.mileageGreen,
                              ),
                              label: Text(
                                'Download CSV',
                                style: TextStyle(
                                  color: c.mileageGreen,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: c.mileageGreen),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Card 2: Generate Filtered CSV / PDF Report
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(PhosphorIconsRegular.filePdf,
                                color: c.accentPrimary, size: 21),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Generate Report',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        Text(
                          '1. Duration',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: c.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ChoiceChip(
                              label: const Text('This Month'),
                              selected: _duration == ReportDuration.thisMonth,
                              onSelected: (_) => setState(
                                () => _duration = ReportDuration.thisMonth,
                              ),
                            ),
                            ChoiceChip(
                              label: const Text('Last Month'),
                              selected: _duration == ReportDuration.lastMonth,
                              onSelected: (_) => setState(
                                () => _duration = ReportDuration.lastMonth,
                              ),
                            ),
                            ChoiceChip(
                              label: const Text('From – To'),
                              selected: _duration == ReportDuration.customRange,
                              onSelected: (_) => setState(
                                () => _duration = ReportDuration.customRange,
                              ),
                            ),
                          ],
                        ),
                        if (_duration == ReportDuration.customRange) ...[
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () =>
                                      _pickCustomDate(isStart: true),
                                  icon: const Icon(
                                    PhosphorIconsRegular.calendar,
                                    size: 16,
                                  ),
                                  label: Text(
                                    'From ${DateFormat('dd MMM yyyy').format(_customFrom)}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () =>
                                      _pickCustomDate(isStart: false),
                                  icon: const Icon(
                                    PhosphorIconsRegular.calendar,
                                    size: 16,
                                  ),
                                  label: Text(
                                    'To ${DateFormat('dd MMM yyyy').format(_customTo)}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 16),

                        Text(
                          '2. Data Included',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: c.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ChoiceChip(
                              label: const Text('Fuel'),
                              selected: _scope == ReportDataScope.fuel,
                              onSelected: (_) => setState(
                                () => _scope = ReportDataScope.fuel,
                              ),
                            ),
                            ChoiceChip(
                              label: const Text('Service'),
                              selected: _scope == ReportDataScope.service,
                              onSelected: (_) => setState(
                                () => _scope = ReportDataScope.service,
                              ),
                            ),
                            ChoiceChip(
                              label: const Text('Both (Fuel + Service)'),
                              selected: _scope == ReportDataScope.both,
                              onSelected: (_) => setState(
                                () => _scope = ReportDataScope.both,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        Text(
                          '3. Document Type',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: c.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _FormatChipCard(
                                icon: PhosphorIconsRegular.filePdf,
                                label: 'PDF Report (.pdf)',
                                selected: _format == ReportFormat.pdf,
                                accent: c.accentPrimary,
                                onTap: () =>
                                    setState(() => _format = ReportFormat.pdf),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _FormatChipCard(
                                icon: PhosphorIconsRegular.fileCsv,
                                label: 'CSV Sheet (.csv)',
                                selected: _format == ReportFormat.csv,
                                accent: c.mileageGreen,
                                onTap: () =>
                                    setState(() => _format = ReportFormat.csv),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: c.surfaceElevated,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(PhosphorIconsRegular.calendar,
                                  size: 16, color: c.distanceBlue),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${range.formattedSpan} • $matchPreview',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: c.textPrimary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        ElevatedButton.icon(
                          onPressed: _isGenerating
                              ? null
                              : () => _generateAndSaveReport(
                                    garage,
                                    range,
                                    filteredFuel,
                                    filteredService,
                                  ),
                          icon: Icon(
                            _isGenerating
                                ? PhosphorIconsRegular.clock
                                : PhosphorIconsRegular.download,
                            size: 18,
                          ),
                          label: Text(
                            _isGenerating
                                ? 'Preparing Report...'
                                : 'Generate ${_format == ReportFormat.pdf ? 'PDF' : 'CSV'} Report',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: c.accentPrimary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FormatChipCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _FormatChipCard({
    required this.icon,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? accent.withOpacity(0.12) : c.surfaceElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? accent : c.subtleBorder,
            width: selected ? 1.5 : 0.9,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: selected ? accent : c.textSecondary),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? accent : c.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
