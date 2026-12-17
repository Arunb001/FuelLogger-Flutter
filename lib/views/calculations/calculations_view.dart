import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import '../../models/service_log.dart';
import '../../providers/garage_provider.dart';
import '../../services/cache_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/fuel_type_manager_dialog.dart';
import '../../widgets/mileage_trend_card.dart';
import '../../widgets/mode_toggle_bar.dart';
import '../../widgets/tadren_refresh_indicator.dart';
import '../../widgets/vehicle_appbar_title.dart';
import 'trips_insights_body.dart';

enum _InsightsMode { fuel, service, trips }

class CalculationsView extends StatefulWidget {
  final ValueNotifier<int>? modeNotifier;

  const CalculationsView({
    super.key,
    this.modeNotifier,
  });

  @override
  State<CalculationsView> createState() => _CalculationsViewState();
}

class _CalculationsViewState extends State<CalculationsView> {
  _InsightsMode _mode = _InsightsMode.fuel;

  @override
  void initState() {
    super.initState();
    _syncFromNotifier();
    widget.modeNotifier?.addListener(_onModeNotifierChanged);
  }

  @override
  void didUpdateWidget(covariant CalculationsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.modeNotifier != widget.modeNotifier) {
      oldWidget.modeNotifier?.removeListener(_onModeNotifierChanged);
      _syncFromNotifier();
      widget.modeNotifier?.addListener(_onModeNotifierChanged);
    }
  }

  @override
  void dispose() {
    widget.modeNotifier?.removeListener(_onModeNotifierChanged);
    super.dispose();
  }

  void _syncFromNotifier() {
    final idx = widget.modeNotifier?.value;
    if (idx != null && idx >= 0 && idx < _InsightsMode.values.length) {
      _mode = _InsightsMode.values[idx];
    }
  }

  void _onModeNotifierChanged() {
    final idx = widget.modeNotifier?.value;
    if (!mounted || idx == null || idx < 0 || idx >= _InsightsMode.values.length) {
      return;
    }
    final next = _InsightsMode.values[idx];
    if (_mode != next) {
      setState(() => _mode = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final garage = context.watch<GarageProvider>();
    final tripsFg =
        context.isDarkTheme ? const Color(0xFF0B0B0C) : Colors.white;

    return Scaffold(
      appBar: AppBar(
        title: const VehicleAppBarTitle(title: 'Insights'),
      ),
      body: TadrenRefreshIndicator(
        onRefresh: () => garage.loadGarage(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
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
                  CockpitSegmentedBar<_InsightsMode>(
                    value: _mode,
                    onChanged: (val) {
                      setState(() => _mode = val);
                      widget.modeNotifier?.value = val.index;
                    },
                    segments: [
                      CockpitSegment<_InsightsMode>(
                        value: _InsightsMode.fuel,
                        label: 'Fuel',
                        icon: PhosphorIconsRegular.gasPump,
                        activeColor: c.accentPrimary,
                      ),
                      CockpitSegment<_InsightsMode>(
                        value: _InsightsMode.service,
                        label: 'Service',
                        icon: PhosphorIconsRegular.wrench,
                        activeColor: c.costAmber,
                      ),
                      CockpitSegment<_InsightsMode>(
                        value: _InsightsMode.trips,
                        label: 'Trips',
                        icon: PhosphorIconsRegular.mapTrifold,
                        activeColor: c.distanceBlue,
                        activeForeground: tripsFg,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (_mode == _InsightsMode.trips)
                    TripsInsightsBody(garage: garage)
                  else if (_mode == _InsightsMode.service)
                    _ServiceInsightsSection(garage: garage)
                  else
                    _FuelInsightsSection(garage: garage),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FuelInsightsSection extends StatelessWidget {
  final GarageProvider garage;

  const _FuelInsightsSection({required this.garage});

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final summary = garage.summary;

    final distStr = Formatters.km(summary.totalDistance);
    final avgMStr = Formatters.mileage(summary.avgMileage);
    final costStr = Formatters.currency(summary.totalFuelCost);
    final volStr = Formatters.liters(summary.totalLiters);
    final costPerKmVal = summary.totalDistance > 0
        ? (summary.totalFuelCost / summary.totalDistance)
        : 0.0;
    final costPerKmStr = costPerKmVal > 0
        ? '₹${costPerKmVal.toStringAsFixed(2)} / km'
        : '--';
    final bestMStr = Formatters.mileage(summary.bestMileage);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'OVERALL TELEMETRY',
          style: AppTextStyles.sectionHeader(c),
        ),
        const SizedBox(height: 8),
        _SpecHairlineGrid(
          borderColor: c.accentPrimary,
          rows: [
            [
              _SpecCell(
                label: 'TOTAL DISTANCE',
                value: distStr,
                valueColor: c.textPrimary,
              ),
              _SpecCell(
                label: 'AVG MILEAGE',
                value: avgMStr,
                valueColor: c.textPrimary,
              ),
            ],
            [
              _SpecCell(
                label: 'TOTAL SPEND',
                value: costStr,
                valueColor: c.textPrimary,
              ),
              _SpecCell(
                label: 'RUNNING COST',
                value: costPerKmStr,
                valueColor: c.textPrimary,
              ),
            ],
            [
              _SpecCell(
                label: 'TOTAL FUEL VOLUME',
                value: volStr,
                valueColor: c.textPrimary,
              ),
              _SpecCell(
                label: 'BEST MILEAGE',
                value: bestMStr,
                valueColor: c.textPrimary,
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        if (summary.byFuelType.length > 1) ...[
          Text(
            'FUEL GRADE COMPARISON',
            style: AppTextStyles.sectionHeader(c),
          ),
          const SizedBox(height: 8),
          _FuelGradeComparisonBarCard(
            byFuelType: summary.byFuelType,
            totalSpend: summary.totalFuelCost,
          ),
          const SizedBox(height: 16),
        ],
        MileageTrendCard(
          logs: garage.fuelLogs,
          title: 'Mileage Performance Trend',
          maxPoints: 16,
          chartHeight: 168,
        ),
        if (summary.byFuelType.length > 1) ...[
          const SizedBox(height: 18),
          Text(
            'BREAKDOWN BY FUEL GRADE',
            style: AppTextStyles.sectionHeader(c),
          ),
          const SizedBox(height: 8),
          ...summary.byFuelType.entries.map((entry) {
            final ftName = entry.key;
            final f = entry.value;

            final fDist = Formatters.km(f.distance);
            final fAvg = Formatters.mileage(f.avgMileage);
            final fCost = Formatters.currency(f.totalCost);
            final fVol = Formatters.liters(f.totalLiters);
            final fBest = Formatters.mileage(f.bestMileage);
            final fLow = Formatters.mileage(f.lowestMileage);

            final fuelHex = CacheService.getFuelColorHex(ftName);
            final fuelColor = AppTheme.hexToColor(fuelHex);
            final sharePct = summary.totalFuelCost > 0
                ? (f.totalCost / summary.totalFuelCost).clamp(0.0, 1.0)
                : 0.0;

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: c.surfaceCard,
                borderRadius: BorderRadius.circular(12),
                border: c.cardBoxBorder,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 13, 14, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => showFuelColorPickerDialog(
                            context,
                            fuelType: ftName,
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 44),
                            child: Row(
                              children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: fuelColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: c.subtleBorder,
                                      width: 0.75,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    ftName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${(sharePct * 100).round()}% SPEND',
                                  style: AppTextStyles.mono(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: c.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: LinearProgressIndicator(
                            value: sharePct,
                            minHeight: 3.5,
                            backgroundColor: c.subtleBorder,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(fuelColor),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _SpecHairlineGrid(
                    embedded: true,
                    rows: [
                      [
                        _SpecCell(
                          label: 'DISTANCE DRIVEN',
                          value: fDist,
                          valueColor: c.textPrimary,
                        ),
                        _SpecCell(
                          label: 'AVG MILEAGE',
                          value: fAvg,
                          valueColor: c.textPrimary,
                        ),
                      ],
                      [
                        _SpecCell(
                          label: 'FUEL COST',
                          value: fCost,
                          valueColor: c.textPrimary,
                        ),
                        _SpecCell(
                          label: 'TOTAL VOLUME',
                          value: fVol,
                          valueColor: c.textPrimary,
                        ),
                      ],
                      [
                        _SpecCell(
                          label: 'BEST MILEAGE',
                          value: fBest,
                          valueColor: c.textPrimary,
                        ),
                        _SpecCell(
                          label: 'LOWEST MILEAGE',
                          value: fLow,
                          valueColor: c.textPrimary,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }
}

class _FuelGradeComparisonBarCard extends StatelessWidget {
  final Map<String, dynamic> byFuelType;
  final double totalSpend;

  const _FuelGradeComparisonBarCard({
    required this.byFuelType,
    required this.totalSpend,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final entries = byFuelType.entries.toList()
      ..sort(
        (a, b) => (b.value.avgMileage as double)
            .compareTo(a.value.avgMileage as double),
      );
    double maxAvg = 1;
    for (final e in entries) {
      if ((e.value.avgMileage as double) > maxAvg) {
        maxAvg = e.value.avgMileage as double;
      }
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: c.cardBoxBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (int i = 0; i < entries.length; i++) ...[
            Builder(builder: (_) {
              final name = entries[i].key;
              final avg = entries[i].value.avgMileage as double;
              final ratio = maxAvg > 0 ? (avg / maxAvg).clamp(0.0, 1.0) : 0.0;
              final fuelColor =
                  AppTheme.hexToColor(CacheService.getFuelColorHex(name));
              return Padding(
                padding: EdgeInsets.only(bottom: i == entries.length - 1 ? 0 : 8),
                child: Tooltip(
                  message: 'Customize $name color',
                  child: InkWell(
                    key: Key('fuel_grade_dot_$name'),
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => showFuelColorPickerDialog(
                      context,
                      fuelType: name,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: fuelColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: c.subtleBorder,
                                      width: 0.75,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    name,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: c.textPrimary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  Formatters.mileage(avg),
                                  style: AppTextStyles.mono(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: c.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 7),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(2),
                              child: LinearProgressIndicator(
                                value: ratio,
                                minHeight: 4.5,
                                backgroundColor: c.surfaceElevated,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(fuelColor),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ],
          const SizedBox(height: 10),
          Text(
            'Tap any color dot to customize fuel grade color',
            style: TextStyle(fontSize: 10.5, color: c.textMuted),
          ),
        ],
      ),
    );
  }
}

class _ServiceInsightsSection extends StatelessWidget {
  final GarageProvider garage;

  const _ServiceInsightsSection({required this.garage});

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final logs = garage.serviceLogs;
    final summary = garage.serviceSummary;
    final avgCost = logs.isNotEmpty ? (summary.totalCost / logs.length) : 0.0;

    final nextKmLabel =
        summary.nextDueKm != null ? Formatters.km(summary.nextDueKm!) : '-- km';
    final nextKmSub = summary.remainingKm == null
        ? null
        : (summary.remainingKm! <= 0
            ? 'Overdue ${summary.remainingKm!.abs().round()} km'
            : '${summary.remainingKm!.round()} km left');

    final nextDateLabel =
        (summary.nextDueDate != null && summary.nextDueDate!.isNotEmpty)
            ? Formatters.shortDate(summary.nextDueDate!)
            : '--';
    final nextDateSub = summary.remainingDays == null
        ? null
        : (summary.remainingDays! < 0
            ? 'Overdue ${summary.remainingDays!.abs()}d'
            : (summary.remainingDays == 0
                ? 'Due today'
                : '${summary.remainingDays} days left'));

    final Map<String, ({int count, double cost})> byType = {};
    for (final s in logs) {
      final key = s.serviceType.trim().isEmpty ? 'Other' : s.serviceType.trim();
      final prev = byType[key];
      byType[key] = (
        count: (prev?.count ?? 0) + 1,
        cost: (prev?.cost ?? 0.0) + s.totalCost,
      );
    }
    final sortedTypes = byType.entries.toList()
      ..sort((a, b) => b.value.cost.compareTo(a.value.cost));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'MAINTENANCE TELEMETRY',
          style: AppTextStyles.sectionHeader(c),
        ),
        const SizedBox(height: 8),
        _SpecHairlineGrid(
          borderColor: c.accentPrimary,
          rows: [
            [
              _SpecCell(
                label: 'TOTAL SERVICE COST',
                value: Formatters.currency(summary.totalCost),
                valueColor: c.textPrimary,
              ),
              _SpecCell(
                label: 'LAST SERVICE COST',
                value: Formatters.currency(summary.recentCost),
                valueColor: c.textPrimary,
              ),
            ],
            [
              _SpecCell(
                label: 'TOTAL SERVICES',
                value: '${logs.length}',
                valueColor: c.textPrimary,
              ),
              _SpecCell(
                label: 'AVG / SERVICE',
                value: Formatters.currency(avgCost),
                valueColor: c.textPrimary,
              ),
            ],
            [
              _SpecCell(
                label: 'NEXT DUE KM',
                value: nextKmLabel,
                subtitle: nextKmSub,
                valueColor:
                    (summary.remainingKm != null && summary.remainingKm! <= 0)
                        ? c.accentPrimary
                        : ((summary.remainingKm != null &&
                                summary.remainingKm! <= 500)
                            ? c.costAmber
                            : c.textPrimary),
              ),
              _SpecCell(
                label: 'NEXT DUE DATE',
                value: nextDateLabel,
                subtitle: nextDateSub,
                valueColor: (summary.remainingDays != null &&
                        summary.remainingDays! < 0)
                    ? c.accentPrimary
                    : ((summary.remainingDays != null &&
                            summary.remainingDays! <= 7)
                        ? c.costAmber
                        : c.textPrimary),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        _ServiceCostTrendCard(logs: logs),
        const SizedBox(height: 18),
        Text(
          'BREAKDOWN BY SERVICE TYPE',
          style: AppTextStyles.sectionHeader(c),
        ),
        const SizedBox(height: 8),
        if (sortedTypes.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            decoration: BoxDecoration(
              color: c.surfaceCard,
              borderRadius: BorderRadius.circular(12),
              border: c.cardBoxBorder,
            ),
            child: Center(
              child: Text(
                'No service records logged for ${garage.activeVehicleName} yet.',
                style: TextStyle(color: c.textSecondary, fontSize: 13),
              ),
            ),
          )
        else
          ...sortedTypes.map((entry) {
            final typeName = entry.key;
            final data = entry.value;
            final sharePct = summary.totalCost > 0
                ? (data.cost / summary.totalCost).clamp(0.0, 1.0)
                : 0.0;
            final perVisit = data.count > 0 ? data.cost / data.count : 0.0;

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.surfaceCard,
                borderRadius: BorderRadius.circular(12),
                border: c.cardBoxBorder,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          typeName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 130),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            '${data.count} ${data.count == 1 ? 'visit' : 'visits'} • ${(sharePct * 100).round()}%',
                            style: AppTextStyles.mono(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: c.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: sharePct,
                      minHeight: 4,
                      backgroundColor: c.surfaceElevated,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(c.accentPrimary),
                    ),
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Total: ${Formatters.currency(data.cost)}',
                            style: AppTextStyles.mono(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              'Avg: ${Formatters.currency(perVisit)}',
                              style: AppTextStyles.mono(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: c.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}

class _SpecCell {
  final String label;
  final String value;
  final String? subtitle;
  final Color valueColor;

  const _SpecCell({
    required this.label,
    required this.value,
    this.subtitle,
    required this.valueColor,
  });
}

class _SpecHairlineGrid extends StatelessWidget {
  final List<List<_SpecCell>> rows;
  final bool embedded;
  final Color? borderColor;

  const _SpecHairlineGrid({
    required this.rows,
    this.embedded = false,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;

    final gridColumn = Column(
      children: [
        for (int r = 0; r < rows.length; r++) ...[
          if (embedded || r > 0) Divider(height: 1, thickness: 1, color: c.subtleBorder),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (int col = 0; col < rows[r].length; col++) ...[
                  if (col > 0)
                    VerticalDivider(width: 1, thickness: 1, color: c.subtleBorder),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 11,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              rows[r][col].label,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: c.textSecondary,
                              ),
                              maxLines: 1,
                            ),
                          ),
                          const SizedBox(height: 5),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              rows[r][col].value,
                              style: AppTextStyles.mono(
                                fontSize: 17.5,
                                fontWeight: FontWeight.w700,
                                color: rows[r][col].valueColor,
                              ),
                            ),
                          ),
                          if (rows[r][col].subtitle != null) ...[
                            const SizedBox(height: 3),
                            Text(
                              rows[r][col].subtitle!,
                              style: AppTextStyles.mono(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                                color: c.textMuted,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );

    if (embedded) return gridColumn;

    return Container(
      decoration: BoxDecoration(
        color: c.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: borderColor != null
            ? Border.all(color: borderColor!, width: 1.2)
            : c.cardBoxBorder,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: gridColumn,
      ),
    );
  }
}

class _ServiceCostTrendCard extends StatelessWidget {
  final List<ServiceLog> logs;

  const _ServiceCostTrendCard({required this.logs});

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final ordered = List<ServiceLog>.from(logs.reversed);
    final recent =
        ordered.length > 8 ? ordered.sublist(ordered.length - 8) : ordered;

    if (recent.length < 2) {
      return Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: c.surfaceCard,
          borderRadius: BorderRadius.circular(12),
          border: c.cardBoxBorder,
        ),
        child: Row(
          children: [
            Icon(
              PhosphorIconsRegular.chartBar,
              color: c.accentPrimary,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SERVICE SPEND TREND',
                    style: AppTextStyles.sectionHeader(c),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Log at least 2 service records to visualize maintenance spend.',
                    style: TextStyle(color: c.textSecondary, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    double maxCost = 0;
    for (final s in recent) {
      if (s.totalCost > maxCost) maxCost = s.totalCost;
    }
    final topY = maxCost > 0 ? maxCost * 1.2 : 100.0;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: c.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: c.cardBoxBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Service Spend Trend',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Last ${recent.length} service visits',
            style: AppTextStyles.mono(fontSize: 10.5, color: c.textMuted),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 155,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: topY,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: c.subtleBorder.withOpacity(0.65),
                    strokeWidth: 0.8,
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 44,
                      getTitlesWidget: (val, meta) {
                        if (val <= 0 || val == meta.max) {
                          return const SizedBox.shrink();
                        }
                        return FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            val >= 1000
                                ? '₹${(val / 1000).toStringAsFixed(1)}k'
                                : '₹${val.toInt()}',
                            style: AppTextStyles.mono(
                              color: c.textMuted,
                              fontSize: 10,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (val, _) {
                        final idx = val.toInt();
                        if (idx < 0 || idx >= recent.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              Formatters.compactDate(recent[idx].serviceDate),
                              style: AppTextStyles.mono(
                                color: c.textMuted,
                                fontSize: 9.5,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: List.generate(recent.length, (i) {
                  return BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: recent[i].totalCost,
                        width: 15,
                        color: c.accentPrimary,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
