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
import '../../widgets/vehicle_appbar_title.dart';

class CalculationsView extends StatefulWidget {
  const CalculationsView({super.key});

  @override
  State<CalculationsView> createState() => _CalculationsViewState();
}

class _CalculationsViewState extends State<CalculationsView> {
  bool _isServiceMode = false;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final garage = context.watch<GarageProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const VehicleAppBarTitle(title: 'Insights'),
      ),
      body: RefreshIndicator(
        onRefresh: () => garage.loadGarage(),
        color: c.accentPrimary,
        backgroundColor: c.surfaceCard,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ModeToggleBar(
                    height: 34,
                    isService: _isServiceMode,
                    onChanged: (val) => setState(() => _isServiceMode = val),
                  ),
                  const SizedBox(height: 14),
                  if (_isServiceMode)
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
    final latestMStr = Formatters.mileage(summary.latestAvgMileage);
    final costPerKmVal = summary.totalDistance > 0
        ? (summary.totalFuelCost / summary.totalDistance)
        : 0.0;
    final costPerKmStr = costPerKmVal > 0
        ? '₹${costPerKmVal.toStringAsFixed(2)} / km'
        : '--';
    final bestMStr = Formatters.mileage(summary.bestMileage);
    final lowMStr = Formatters.mileage(summary.lowestMileage);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'OVERALL TELEMETRY',
          style: AppTextStyles.sectionHeader(c),
        ),
        const SizedBox(height: 8),
        _SpecHairlineGrid(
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
                valueColor: c.mileageGreen,
              ),
            ],
            [
              _SpecCell(
                label: 'TOTAL SPEND',
                value: costStr,
                valueColor: c.costAmber,
              ),
              _SpecCell(
                label: 'TOTAL FUEL VOLUME',
                value: volStr,
                valueColor: c.textPrimary,
              ),
            ],
            [
              _SpecCell(
                label: 'LATEST MILEAGE',
                value: latestMStr,
                valueColor: c.mileageGreen,
              ),
              _SpecCell(
                label: 'RUNNING COST',
                value: costPerKmStr,
                valueColor: c.textPrimary,
              ),
            ],
            [
              _SpecCell(
                label: 'BEST MILEAGE',
                value: bestMStr,
                valueColor: c.mileageGreen,
              ),
              _SpecCell(
                label: 'LOWEST MILEAGE',
                value: lowMStr,
                valueColor: c.costAmber,
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        if (summary.byFuelType.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  'FUEL GRADE COMPARISON',
                  style: AppTextStyles.sectionHeader(c),
                ),
              ),
              InkWell(
                key: const Key('insights_customize_fuel_colors_btn'),
                borderRadius: BorderRadius.circular(14),
                onTap: () => showManageFuelTypesDialog(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: c.surfaceElevated,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: c.subtleBorder, width: 1),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        PhosphorIconsRegular.palette,
                        size: 13,
                        color: c.textSecondary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Colors',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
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
        const SizedBox(height: 18),
        Text(
          'BREAKDOWN BY FUEL GRADE',
          style: AppTextStyles.sectionHeader(c),
        ),
        const SizedBox(height: 8),
        if (summary.byFuelType.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            decoration: BoxDecoration(
              color: c.surfaceCard,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.subtleBorder),
            ),
            child: Center(
              child: Text(
                'No fill-up logs recorded for ${garage.activeVehicleName} yet.',
                style: TextStyle(color: c.textSecondary, fontSize: 13),
              ),
            ),
          )
        else ...[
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
                border: Border.all(color: c.subtleBorder, width: 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 13, 14, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => showFuelColorPickerDialog(
                                context,
                                fuelType: ftName,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(2),
                                child: Container(
                                  width: 9,
                                  height: 9,
                                  decoration: BoxDecoration(
                                    color: fuelColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: c.subtleBorder,
                                      width: 0.75,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                ftName,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: c.textPrimary,
                                ),
                              ),
                            ),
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
                          valueColor: c.mileageGreen,
                        ),
                      ],
                      [
                        _SpecCell(
                          label: 'FUEL COST',
                          value: fCost,
                          valueColor: c.costAmber,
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
                          valueColor: c.mileageGreen,
                        ),
                        _SpecCell(
                          label: 'LOWEST MILEAGE',
                          value: fLow,
                          valueColor: c.costAmber,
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
        border: Border.all(color: c.subtleBorder, width: 1),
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
                padding: EdgeInsets.only(bottom: i == entries.length - 1 ? 0 : 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Tooltip(
                          message: 'Customize $name color',
                          child: InkWell(
                            key: Key('fuel_grade_dot_$name'),
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => showFuelColorPickerDialog(
                              context,
                              fuelType: name,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(0, 2, 7, 2),
                              child: Container(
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
                            ),
                          ),
                        ),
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
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 4.5,
                        backgroundColor: c.surfaceElevated,
                        valueColor: AlwaysStoppedAnimation<Color>(fuelColor),
                      ),
                    ),
                  ],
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
          rows: [
            [
              _SpecCell(
                label: 'TOTAL SERVICE COST',
                value: Formatters.currency(summary.totalCost),
                valueColor: c.costAmber,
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
                valueColor: c.mileageGreen,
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
                            : c.mileageGreen),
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
                        : c.mileageGreen),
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
              border: Border.all(color: c.subtleBorder),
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
                border: Border.all(color: c.subtleBorder, width: 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          typeName,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        '${data.count} ${data.count == 1 ? 'visit' : 'visits'} • ${(sharePct * 100).round()}%',
                        style: AppTextStyles.mono(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: c.textSecondary,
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
                      valueColor: AlwaysStoppedAnimation<Color>(c.costAmber),
                    ),
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      Text(
                        'Total: ${Formatters.currency(data.cost)}',
                        style: AppTextStyles.mono(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: c.costAmber,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'Avg: ${Formatters.currency(perVisit)}',
                        style: AppTextStyles.mono(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: c.textSecondary,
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

  const _SpecHairlineGrid({
    required this.rows,
    this.embedded = false,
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
                          Text(
                            rows[r][col].label,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: c.textSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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
        border: Border.all(color: c.subtleBorder, width: 1),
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
          border: Border.all(color: c.subtleBorder),
        ),
        child: Row(
          children: [
            Icon(
              PhosphorIconsRegular.chartBar,
              color: c.costAmber,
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
        border: Border.all(color: c.subtleBorder),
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
                        return Text(
                          val >= 1000
                              ? '₹${(val / 1000).toStringAsFixed(1)}k'
                              : '₹${val.toInt()}',
                          style: AppTextStyles.mono(
                            color: c.textMuted,
                            fontSize: 10,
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
                          child: Text(
                            Formatters.compactDate(recent[idx].serviceDate),
                            style: AppTextStyles.mono(
                              color: c.textMuted,
                              fontSize: 9.5,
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
                        color: c.costAmber,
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
