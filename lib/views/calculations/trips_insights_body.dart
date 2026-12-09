import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../models/trip.dart';
import '../../providers/garage_provider.dart';
import '../../services/trip_cost_calculator.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../logs/trip_detail_sheet.dart';
import '../upload/trips_upload_body.dart';

/// Trips KPI summary, `fl_chart` expense-mix donut, and top-cost trips list
/// rendered inside `Insights -> Trips`.
class TripsInsightsBody extends StatelessWidget {
  final GarageProvider garage;

  const TripsInsightsBody({
    super.key,
    required this.garage,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final trips = garage.trips;

    if (trips.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('TRIPS TELEMETRY', style: AppTextStyles.sectionHeader(c)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 18),
            decoration: BoxDecoration(
              color: c.surfaceCard,
              borderRadius: BorderRadius.circular(12),
              border: c.cardBoxBorder,
            ),
            child: Column(
              children: [
                Icon(
                  PhosphorIconsRegular.mapTrifold,
                  size: 36,
                  color: c.textMuted,
                ),
                const SizedBox(height: 10),
                Text(
                  'No trips logged for ${garage.activeVehicleName} yet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Start a trip from + Log → Trips to track true route fuel, service & travel expenses.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: c.textSecondary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final items = <({Trip trip, TripCostBreakdown breakdown})>[];
    var openCount = 0;
    var closedCount = 0;
    var totalDistanceKm = 0.0;
    var totalSpend = 0.0;
    var totalUsedFuel = 0.0;
    var totalService = 0.0;
    var totalStay = 0.0;
    var totalFood = 0.0;
    var totalParkingTollOther = 0.0;
    var distanceTripsCount = 0;

    for (final trip in trips) {
      final b = garage.tripCostBreakdown(trip);
      items.add((trip: trip, breakdown: b));
      if (trip.isOpen) {
        openCount++;
      } else {
        closedCount++;
      }
      if (b.tripDistanceKm > 0) {
        totalDistanceKm += b.tripDistanceKm;
        distanceTripsCount++;
      }
      totalSpend += b.totalTripCost;
      totalUsedFuel += b.effectiveUsedFuelCost;
      totalService += b.serviceCost;
      totalStay += b.categoryTotals['Stay'] ?? 0.0;
      totalFood += b.categoryTotals['Food'] ?? 0.0;
      totalParkingTollOther += (b.categoryTotals['Parking'] ?? 0.0) +
          (b.categoryTotals['Toll'] ?? 0.0) +
          (b.categoryTotals['Other'] ?? 0.0);
    }

    final avgCostPerTrip = trips.isNotEmpty ? (totalSpend / trips.length) : 0.0;
    final avgCostPerKm =
        totalDistanceKm > 0 ? (totalSpend / totalDistanceKm) : 0.0;

    final otherPurple =
        context.isDarkTheme ? const Color(0xFF9D7BFF) : const Color(0xFF6D28D9);
    final mixBuckets = <({String label, double amount, Color color})>[
      (label: 'Used Fuel', amount: totalUsedFuel, color: c.accentPrimary),
      (label: 'Service', amount: totalService, color: c.costAmber),
      (label: 'Stay', amount: totalStay, color: c.distanceBlue),
      (label: 'Food', amount: totalFood, color: c.mileageGreen),
      (
        label: 'Parking / Toll / Other',
        amount: totalParkingTollOther,
        color: otherPurple,
      ),
    ];

    final topTrips = List<({Trip trip, TripCostBreakdown breakdown})>.from(items)
      ..sort((a, b) {
        final cmp = b.breakdown.totalTripCost.compareTo(a.breakdown.totalTripCost);
        if (cmp != 0) return cmp;
        return b.trip.startedAt.compareTo(a.trip.startedAt);
      });
    final topLimited =
        topTrips.length > 5 ? topTrips.sublist(0, 5) : topTrips;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('TRIPS TELEMETRY', style: AppTextStyles.sectionHeader(c)),
        const SizedBox(height: 8),
        _TripsKpiGrid(
          totalTrips: trips.length,
          openCount: openCount,
          closedCount: closedCount,
          totalDistanceKm: totalDistanceKm,
          distanceTripsCount: distanceTripsCount,
          totalSpend: totalSpend,
          avgCostPerTrip: avgCostPerTrip,
          avgCostPerKm: avgCostPerKm,
        ),
        const SizedBox(height: 16),
        Text('TRIP EXPENSE MIX', style: AppTextStyles.sectionHeader(c)),
        const SizedBox(height: 8),
        _TripsExpenseMixCard(
          buckets: mixBuckets,
          totalSpend: totalSpend,
        ),
        const SizedBox(height: 18),
        Text('TOP-COST TRIPS', style: AppTextStyles.sectionHeader(c)),
        const SizedBox(height: 8),
        for (var i = 0; i < topLimited.length; i++) ...[
          _TopTripRowCard(
            rank: i + 1,
            trip: topLimited[i].trip,
            breakdown: topLimited[i].breakdown,
            onTap: () {
              HapticFeedback.selectionClick();
              TripDetailSheet.show(context, topLimited[i].trip);
            },
          ),
          if (i < topLimited.length - 1) const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _TripsKpiGrid extends StatelessWidget {
  final int totalTrips;
  final int openCount;
  final int closedCount;
  final double totalDistanceKm;
  final int distanceTripsCount;
  final double totalSpend;
  final double avgCostPerTrip;
  final double avgCostPerKm;

  const _TripsKpiGrid({
    required this.totalTrips,
    required this.openCount,
    required this.closedCount,
    required this.totalDistanceKm,
    required this.distanceTripsCount,
    required this.totalSpend,
    required this.avgCostPerTrip,
    required this.avgCostPerKm,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final tripStatusSub = openCount > 0
        ? '$openCount open • $closedCount closed'
        : '$closedCount closed';

    return Container(
      decoration: BoxDecoration(
        color: c.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: c.cardBoxBorder,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Column(
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _InsightsSpecCell(
                      label: 'TOTAL TRIPS',
                      value: '$totalTrips',
                      subtitle: tripStatusSub,
                      valueColor: c.textPrimary,
                    ),
                  ),
                  VerticalDivider(width: 1, thickness: 1, color: c.subtleBorder),
                  Expanded(
                    child: _InsightsSpecCell(
                      label: 'TOTAL TRIP DISTANCE',
                      value: totalDistanceKm > 0
                          ? Formatters.km(totalDistanceKm, forceDecimal: false)
                          : '-- km',
                      subtitle: distanceTripsCount > 0
                          ? '$distanceTripsCount ${distanceTripsCount == 1 ? 'trip' : 'trips'} measured'
                          : 'Awaiting closed odometer',
                      valueColor: c.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, thickness: 1, color: c.subtleBorder),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _InsightsSpecCell(
                      label: 'TOTAL TRIP SPEND',
                      value: formatTripCurrency(totalSpend, decimals: true),
                      valueColor: c.textPrimary,
                    ),
                  ),
                  VerticalDivider(width: 1, thickness: 1, color: c.subtleBorder),
                  Expanded(
                    child: _InsightsSpecCell(
                      label: 'AVG COST / TRIP',
                      value: formatTripCurrency(avgCostPerTrip, decimals: true),
                      valueColor: c.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, thickness: 1, color: c.subtleBorder),
            _InsightsSpecCell(
              label: 'AVG TRIP COST / KM',
              value: totalDistanceKm > 0
                  ? '₹${avgCostPerKm.toStringAsFixed(2)} / km'
                  : '--',
              subtitle: totalDistanceKm > 0
                  ? 'Across ${Formatters.km(totalDistanceKm, forceDecimal: false)} logged'
                  : 'Close a trip with end odometer to compute cost/km',
              valueColor: totalDistanceKm > 0 ? c.distanceBlue : c.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _InsightsSpecCell extends StatelessWidget {
  final String label;
  final String value;
  final String? subtitle;
  final Color valueColor;

  const _InsightsSpecCell({
    required this.label,
    required this.value,
    this.subtitle,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: c.textSecondary,
            ),
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AppTextStyles.mono(
                fontSize: 17.5,
                fontWeight: FontWeight.w700,
                color: valueColor,
              ),
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 3),
            Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.mono(
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
                color: c.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TripsExpenseMixCard extends StatelessWidget {
  final List<({String label, double amount, Color color})> buckets;
  final double totalSpend;

  const _TripsExpenseMixCard({
    required this.buckets,
    required this.totalSpend,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final nonZero = buckets.where((b) => b.amount > 0).toList();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: c.cardBoxBorder,
      ),
      child: totalSpend <= 0 || nonZero.isEmpty
          ? Row(
              children: [
                Icon(
                  PhosphorIconsRegular.chartBar,
                  color: c.distanceBlue,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Add fuel, service, or trip expenses to visualize the spend mix.',
                    style: TextStyle(fontSize: 12.5, color: c.textSecondary),
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 152,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      PieChart(
                        PieChartData(
                          centerSpaceRadius: 42,
                          sectionsSpace: 2.5,
                          startDegreeOffset: -90,
                          borderData: FlBorderData(show: false),
                          sections: nonZero
                              .map(
                                (b) => PieChartSectionData(
                                  value: b.amount,
                                  color: b.color,
                                  radius: 20,
                                  showTitle: false,
                                ),
                              )
                              .toList(),
                        ),
                      ),
                      SizedBox(
                        width: 74,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'TOTAL',
                              style: AppTextStyles.mono(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                color: c.textMuted,
                              ),
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                formatTripCurrency(totalSpend),
                                style: AppTextStyles.mono(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: c.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Divider(height: 1, color: c.subtleBorder),
                const SizedBox(height: 12),
                for (var i = 0; i < buckets.length; i++) ...[
                  _ExpenseMixRow(
                    label: buckets[i].label,
                    amount: buckets[i].amount,
                    total: totalSpend,
                    color: buckets[i].color,
                  ),
                  if (i < buckets.length - 1) const SizedBox(height: 10),
                ],
              ],
            ),
    );
  }
}

class _ExpenseMixRow extends StatelessWidget {
  final String label;
  final double amount;
  final double total;
  final Color color;

  const _ExpenseMixRow({
    required this.label,
    required this.amount,
    required this.total,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final ratio = total > 0 ? (amount / total).clamp(0.0, 1.0) : 0.0;
    final pctStr = '${(ratio * 100).round()}%';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: amount > 0 ? c.textPrimary : c.textMuted,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              pctStr,
              style: AppTextStyles.mono(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: c.textSecondary,
              ),
            ),
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 56, maxWidth: 96),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  formatTripCurrency(amount, decimals: true),
                  style: AppTextStyles.mono(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: amount > 0 ? c.textPrimary : c.textMuted,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 3.5,
            backgroundColor: c.surfaceElevated,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

class _TopTripRowCard extends StatelessWidget {
  final int rank;
  final Trip trip;
  final TripCostBreakdown breakdown;
  final VoidCallback onTap;

  const _TopTripRowCard({
    required this.rank,
    required this.trip,
    required this.breakdown,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final distText = trip.endOdometer != null
        ? (breakdown.tripDistanceKm > 0
            ? Formatters.km(breakdown.tripDistanceKm, forceDecimal: false)
            : '0 km')
        : 'OPEN';

    return Material(
      color: c.surfaceCard,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: c.cardBoxBorder,
          ),
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.surfaceElevated,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: c.subtleBorder, width: 1),
                ),
                child: Text(
                  '#$rank',
                  style: AppTextStyles.mono(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: rank == 1 ? c.accentPrimary : c.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            trip.tripName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        TripStatusPill(isOpen: trip.isOpen),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${trip.routeLabel.isEmpty ? trip.startLocation : trip.routeLabel} • $distText',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatTripCurrency(breakdown.totalTripCost, decimals: true),
                    style: AppTextStyles.mono(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                  ),
                  if (breakdown.isEstimated)
                    Text(
                      'est',
                      style: AppTextStyles.mono(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: c.costAmber,
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 4),
              Icon(
                PhosphorIconsRegular.caretRight,
                size: 14,
                color: c.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
