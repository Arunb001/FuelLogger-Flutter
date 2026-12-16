import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import '../../models/fuel_log.dart';
import '../../models/service_log.dart';
import '../../models/trip.dart';
import '../../providers/garage_provider.dart';
import '../../services/report_service.dart';
import '../../services/telemetry_service.dart';
import '../../services/trip_cost_calculator.dart';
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
  bool _includeFuel = true;
  bool _includeService = true;
  bool _includeTrips = true;
  ReportFormat _format = ReportFormat.pdf;
  DateTime _customFrom = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _customTo = DateTime.now();
  bool _isGenerating = false;

  int get _selectedCategoryCount =>
      (_includeFuel ? 1 : 0) +
      (_includeService ? 1 : 0) +
      (_includeTrips ? 1 : 0);

  void _toggleCategory({
    required bool isCurrentlySelected,
    required VoidCallback applyToggle,
  }) {
    if (isCurrentlySelected && _selectedCategoryCount <= 1) {
      HapticFeedback.heavyImpact();
      showCustomSnackBar(
        context,
        'Select at least one category to export.',
        isError: true,
      );
      return;
    }
    HapticFeedback.selectionClick();
    setState(applyToggle);
  }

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
        TelemetryService.logEvent(
          'report_exported',
          {'format': 'csv', 'scope': 'backup'},
        );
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
    List<FuelLog> fuelLogs,
    List<ServiceLog> serviceLogs,
    List<Trip> trips,
  ) async {
    if (_isGenerating) return;
    final hasData = (_includeFuel && fuelLogs.isNotEmpty) ||
        (_includeService && serviceLogs.isNotEmpty) ||
        (_includeTrips && trips.isNotEmpty);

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
    final scopeParts = <String>[
      if (_includeFuel) 'fuel',
      if (_includeService) 'service',
      if (_includeTrips) 'trips',
    ];
    final scopeSlug = scopeParts.join('_');

    try {
      final Uint8List bytes;
      final String ext;
      final String mime;

      final tripBreakdownsById = _includeTrips
          ? <String, TripCostBreakdown>{
              for (final trip in trips) trip.id: garage.tripCostBreakdown(trip),
            }
          : null;

      if (_format == ReportFormat.csv) {
        final csvStr = ReportService.generateCsv(
          includeFuel: _includeFuel,
          includeService: _includeService,
          includeTrips: _includeTrips,
          fuelLogs: fuelLogs,
          serviceLogs: serviceLogs,
          trips: trips,
          vehicle: garage.activeVehicle,
          tripBreakdownsById: tripBreakdownsById,
        );
        bytes = Uint8List.fromList(utf8.encode(csvStr));
        ext = 'csv';
        mime = 'text/csv';
      } else {
        bytes = await ReportService.generatePdf(
          vehicleName: garage.activeVehicleName,
          range: range,
          includeFuel: _includeFuel,
          includeService: _includeService,
          includeTrips: _includeTrips,
          fuelLogs: fuelLogs,
          serviceLogs: serviceLogs,
          trips: trips,
          tripBreakdownsById: tripBreakdownsById,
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
        TelemetryService.logEvent(
          'report_exported',
          {'format': ext, 'scope': scopeSlug},
        );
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
    final filteredTrips = ReportService.filterTrips(
      garage.trips,
      from: range.from,
      to: range.to,
    );

    final activeMatchParts = <String>[
      if (_includeFuel) '${filteredFuel.length} fuel',
      if (_includeService) '${filteredService.length} service',
      if (_includeTrips)
        '${filteredTrips.length} ${filteredTrips.length == 1 ? 'trip' : 'trips'}',
    ];
    final String matchPreview = '${activeMatchParts.join(' + ')} matched';

    return Scaffold(
      appBar: AppBar(
        title: const VehicleAppBarTitle(title: 'Reports'),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            16,
            14,
            16,
            100 + MediaQuery.viewPaddingOf(context).bottom,
          ),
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
                                color: c.textSecondary, size: 20),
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
                                color: c.accentPrimary,
                              ),
                              label: Text(
                                'Download CSV',
                                style: TextStyle(
                                  color: c.accentPrimary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: c.accentPrimary),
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
                          '1. DURATION',
                          style: AppTextStyles.sectionHeader(c),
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
                          '2. DATA INCLUDED',
                          style: AppTextStyles.sectionHeader(c),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilterChip(
                              label: const Text('Fuel'),
                              selected: _includeFuel,
                              onSelected: (_) => _toggleCategory(
                                isCurrentlySelected: _includeFuel,
                                applyToggle: () => _includeFuel = !_includeFuel,
                              ),
                            ),
                            FilterChip(
                              label: const Text('Service'),
                              selected: _includeService,
                              onSelected: (_) => _toggleCategory(
                                isCurrentlySelected: _includeService,
                                applyToggle: () =>
                                    _includeService = !_includeService,
                              ),
                            ),
                            FilterChip(
                              label: const Text('Trips'),
                              selected: _includeTrips,
                              onSelected: (_) => _toggleCategory(
                                isCurrentlySelected: _includeTrips,
                                applyToggle: () =>
                                    _includeTrips = !_includeTrips,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        Text(
                          '3. DOCUMENT TYPE',
                          style: AppTextStyles.sectionHeader(c),
                        ),
                        const SizedBox(height: 8),
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: _FormatChipCard(
                                  icon: PhosphorIconsRegular.filePdf,
                                  label: 'PDF Report (.pdf)',
                                  selected: _format == ReportFormat.pdf,
                                  accent: c.accentPrimary,
                                  onTap: () => setState(
                                      () => _format = ReportFormat.pdf),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _FormatChipCard(
                                  icon: PhosphorIconsRegular.fileCsv,
                                  label: 'CSV Sheet (.csv)',
                                  selected: _format == ReportFormat.csv,
                                  accent: c.accentPrimary,
                                  onTap: () => setState(
                                      () => _format = ReportFormat.csv),
                                ),
                              ),
                            ],
                          ),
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
                                  size: 16, color: c.textMuted),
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
                                    filteredTrips,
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
              ],
            ),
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
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? accent.withOpacity(0.10) : c.surfaceElevated,
          borderRadius: BorderRadius.circular(12),
          border: selected
              ? Border.all(color: accent, width: 1.2)
              : c.cardBoxBorder,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: selected ? accent : c.textSecondary),
            const SizedBox(width: 5),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? accent : c.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
