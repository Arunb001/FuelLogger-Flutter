import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../models/fuel_log.dart';
import '../services/telemetry_engine.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class MileageTrendCard extends StatelessWidget {
  final List<FuelLog> logs;
  final String title;
  final int maxPoints;
  final double chartHeight;
  final Color? lineColor;

  const MileageTrendCard({
    super.key,
    required this.logs,
    this.title = 'Recent Mileage Trend',
    this.maxPoints = 10,
    this.chartHeight = 148,
    this.lineColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final ascLogs = List<FuelLog>.from(logs);
    TelemetryEngine.sortAscending(ascLogs);

    final valid = ascLogs
        .where((l) => !l.isPartial && l.calculatedMileage > 0)
        .toList();
    final recent = valid.length > maxPoints
        ? valid.sublist(valid.length - maxPoints)
        : valid;

    if (recent.length < 2) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: c.surfaceCard,
          borderRadius: BorderRadius.circular(12),
          border: c.cardBoxBorder,
        ),
        child: Row(
          children: [
            Icon(
              PhosphorIconsRegular.chartLineUp,
              color: c.accentPrimary,
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Log at least 2 full-tank cycles to visualize mileage trends.',
                    style: TextStyle(fontSize: 12, color: c.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    double minY = recent.first.calculatedMileage;
    double maxY = recent.first.calculatedMileage;
    double sumY = 0;
    for (final r in recent) {
      minY = math.min(minY, r.calculatedMileage);
      maxY = math.max(maxY, r.calculatedMileage);
      sumY += r.calculatedMileage;
    }
    final avgY = sumY / recent.length;
    final paddingY = math.max(1.5, (maxY - minY) * 0.25);
    final chartMinY = math.max(0.0, minY - paddingY);
    final chartMaxY = maxY + paddingY;

    final spots = <FlSpot>[
      for (int i = 0; i < recent.length; i++)
        FlSpot(i.toDouble(), recent[i].calculatedMileage),
    ];

    final latest = recent.last;
    final activeLine = lineColor ?? c.accentPrimary;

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
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title.toUpperCase(),
                      style: AppTextStyles.sectionHeader(c),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Last ${recent.length} cycles • AVG ${avgY.toStringAsFixed(1)} km/l',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.mono(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: c.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: c.surfaceElevated,
                  borderRadius: BorderRadius.circular(8),
                  border: c.cardBoxBorder,
                ),
                child: Text(
                  Formatters.mileage(latest.calculatedMileage),
                  style: AppTextStyles.mono(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: c.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: chartHeight,
            child: LineChart(
              LineChartData(
                minY: chartMinY,
                maxY: chartMaxY,
                extraLinesData: ExtraLinesData(
                  horizontalLines: [
                    HorizontalLine(
                      y: avgY,
                      color: c.textMuted.withOpacity(0.55),
                      strokeWidth: 1,
                      dashArray: [4, 4],
                    ),
                  ],
                ),
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 34,
                      interval: math
                          .max(1.0, ((chartMaxY - chartMinY) / 3).ceilToDouble()),
                      getTitlesWidget: (val, meta) {
                        if (val == meta.min || val == meta.max) {
                          return const SizedBox.shrink();
                        }
                        return Text(
                          val.toStringAsFixed(0),
                          style: AppTextStyles.mono(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            color: c.textMuted,
                          ),
                        );
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: math.max(1, (recent.length / 4).floorToDouble()),
                      getTitlesWidget: (val, _) {
                        final idx = val.round();
                        if (idx < 0 || idx >= recent.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            '#${recent[idx].runId}',
                            style: AppTextStyles.mono(
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                              color: c.textMuted,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => c.surfaceElevated,
                    getTooltipItems: (touchedSpots) {
                      return touchedSpots.map((spot) {
                        final idx = spot.x.round().clamp(0, recent.length - 1);
                        final row = recent[idx];
                        return LineTooltipItem(
                          '#${row.runId}\n${row.calculatedMileage.toStringAsFixed(2)} km/L',
                          AppTextStyles.mono(
                            color: c.textPrimary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        );
                      }).toList();
                    },
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    curveSmoothness: 0.25,
                    color: activeLine,
                    barWidth: 2.5,
                    isStrokeCapRound: true,
                    dotData: FlDotData(
                      show: true,
                      checkToShowDot: (spot, bar) =>
                          spot.x == bar.spots.last.x,
                      getDotPainter: (spot, _, __, idx) => FlDotCirclePainter(
                        radius: 4.5,
                        color: activeLine,
                        strokeWidth: 2,
                        strokeColor: c.surfaceCard,
                      ),
                    ),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          activeLine.withOpacity(0.14),
                          activeLine.withOpacity(0.0),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
