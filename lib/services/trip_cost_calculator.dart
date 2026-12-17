import 'dart:math' as math;
import '../models/fuel_log.dart';
import '../models/service_log.dart';
import '../models/telemetry_summary.dart';
import '../models/trip.dart';
import '../models/trip_item.dart';
import 'telemetry_engine.dart';

/// Source used to derive the trip's used-fuel cost.
enum TripFuelCostSource {
  none,
  closedRunExact,
  openRunEstimated,
  vehicleSummaryEstimated,
  manualOverride,
}

/// Complete accounting breakdown for a [Trip].
class TripCostBreakdown {
  final double tripDistanceKm;
  final double usedFuelCost;
  final double effectiveUsedFuelCost;
  final bool isEstimated;
  final bool computedIsEstimated;
  final bool isManualOverride;
  final TripFuelCostSource fuelCostSource;
  final double linkedFuelPumpSpend;
  final double serviceCost;
  final double expensesCost;
  final double totalTripCost;
  final Map<String, double> categoryTotals;
  final double? appliedCostPerKm;
  final bool isSplitEnabled;
  final int splitCount;
  final double splitTotal;
  final double perPersonShare;
  final double yourUnsplitCost;
  final double yourTotalShare;

  const TripCostBreakdown({
    this.tripDistanceKm = 0.0,
    this.usedFuelCost = 0.0,
    this.effectiveUsedFuelCost = 0.0,
    this.isEstimated = false,
    this.computedIsEstimated = false,
    this.isManualOverride = false,
    this.fuelCostSource = TripFuelCostSource.none,
    this.linkedFuelPumpSpend = 0.0,
    this.serviceCost = 0.0,
    this.expensesCost = 0.0,
    this.totalTripCost = 0.0,
    this.categoryTotals = const {},
    this.appliedCostPerKm,
    this.isSplitEnabled = false,
    this.splitCount = 2,
    this.splitTotal = 0.0,
    this.perPersonShare = 0.0,
    this.yourUnsplitCost = 0.0,
    this.yourTotalShare = 0.0,
  });

  /// Non-zero spend breakdown suitable for charts (`Used Fuel`, `Service`, categories).
  Map<String, double> get fullSpendMix {
    final mix = <String, double>{
      if (effectiveUsedFuelCost > 0) 'Used Fuel': effectiveUsedFuelCost,
      if (serviceCost > 0) 'Service': serviceCost,
    };
    for (final entry in categoryTotals.entries) {
      if (entry.value > 0) {
        mix[entry.key] = double.parse(
          ((mix[entry.key] ?? 0.0) + entry.value).toStringAsFixed(2),
        );
      }
    }
    return mix;
  }
}

/// Calculates true trip fuel consumption cost (excluding unused tank remainder),
/// linked service spend, and itemized expense totals for [Trip] records.
class TripCostCalculator {
  static double _round1(double v) => double.parse(v.toStringAsFixed(1));
  static double _round2(double v) => double.parse(v.toStringAsFixed(2));

  static String _logKey(FuelLog log) => log.id.isNotEmpty
      ? 'id:${log.id}'
      : 'run:${log.runId}:${log.fromOdometer}:${log.date}';

  static List<FuelLog> _resolveTelemetryLogs(List<FuelLog> rawLogs) {
    if (rawLogs.isEmpty) return const [];
    final recalced = TelemetryEngine.recalculateCycles(rawLogs);
    final origByKey = <String, FuelLog>{
      for (final log in rawLogs) _logKey(log): log,
    };
    return recalced.map((r) {
      if (!r.isPartial && r.calculatedMileage > 0 && _closedCostPerKm(r) > 0) {
        return r;
      }
      final orig = origByKey[_logKey(r)];
      if (orig != null &&
          !orig.isPartial &&
          orig.toOdometer > orig.fromOdometer &&
          orig.calculatedMileage > 0 &&
          _closedCostPerKm(orig) > 0) {
        return orig;
      }
      return r;
    }).toList();
  }

  static double _effectiveCostPerLtr(FuelLog log) {
    if (log.costPerLtr > 0) return log.costPerLtr;
    if (log.litersToFill > 0 && log.fuelCost > 0) {
      return log.fuelCost / log.litersToFill;
    }
    return 0.0;
  }

  static double _closedCostPerKm(FuelLog log) {
    if (log.isPartial) return 0.0;
    if (log.costPerKm > 0) return log.costPerKm;
    if (log.calculatedMileage > 0) {
      final cpl = _effectiveCostPerLtr(log);
      if (cpl > 0) return cpl / log.calculatedMileage;
    }
    return 0.0;
  }

  static bool _isClosedRun(FuelLog log) {
    final hasRange = log.toOdometer > log.fromOdometer || log.distanceTraveled > 0;
    return !log.isPartial &&
        hasRange &&
        log.calculatedMileage > 0 &&
        _closedCostPerKm(log) > 0;
  }

  /// Derives vehicle average fuel cost per km from closed runs, falling back
  /// to [vehicleSummary] metrics when closed logs are absent.
  static double resolveVehicleAvgCostPerKm(
    List<FuelLog> vehicleFuelLogs, {
    TelemetrySummary? vehicleSummary,
  }) {
    final logs = _resolveTelemetryLogs(vehicleFuelLogs);
    double weightedSum = 0.0;
    double weightDist = 0.0;
    double simpleSum = 0.0;
    int simpleCount = 0;

    for (final log in logs) {
      if (!_isClosedRun(log)) continue;
      final cpk = _closedCostPerKm(log);
      final dist = log.distanceTraveled > 0
          ? log.distanceTraveled
          : (log.toOdometer - log.fromOdometer);
      if (dist > 0) {
        weightedSum += dist * cpk;
        weightDist += dist;
      }
      simpleSum += cpk;
      simpleCount++;
    }

    if (weightDist > 0) return weightedSum / weightDist;
    if (simpleCount > 0) return simpleSum / simpleCount;

    final summary = vehicleSummary ?? TelemetryEngine.computeSummary(logs);
    if (summary.avgMileage > 0) {
      if (summary.totalLiters > 0 && summary.totalFuelCost > 0) {
        return (summary.totalFuelCost / summary.totalLiters) / summary.avgMileage;
      }
      double cplSum = 0.0;
      int cplCount = 0;
      for (final log in logs) {
        final cpl = _effectiveCostPerLtr(log);
        if (cpl > 0) {
          cplSum += cpl;
          cplCount++;
        }
      }
      if (cplCount > 0) {
        return (cplSum / cplCount) / summary.avgMileage;
      }
    }
    if (summary.totalDistance > 0 && summary.totalFuelCost > 0) {
      return summary.totalFuelCost / summary.totalDistance;
    }
    return 0.0;
  }

  static double _weightedOpenRunCostPerLtr(List<FuelLog> logs) {
    double totalCost = 0.0;
    double totalLiters = 0.0;
    double cplFallbackSum = 0.0;
    int cplFallbackCount = 0;

    for (final log in logs) {
      if (log.litersToFill > 0 && log.fuelCost > 0) {
        totalCost += log.fuelCost;
        totalLiters += log.litersToFill;
      }
      final cpl = _effectiveCostPerLtr(log);
      if (cpl > 0) {
        cplFallbackSum += cpl;
        cplFallbackCount++;
      }
    }

    if (totalLiters > 0 && totalCost > 0) {
      return totalCost / totalLiters;
    }
    if (cplFallbackCount > 0) {
      return cplFallbackSum / cplFallbackCount;
    }
    return 0.0;
  }

  /// Computes full [TripCostBreakdown] for [trip].
  ///
  /// Precedence for used fuel cost:
  /// 1. Manual override (`usedFuelCostOverride`) if provided.
  /// 2. Priority 1: Closed linked full-fill cycles overlapping `[startOdo, endOdo]`
  ///    weighted by closed-run `costPerKm * tripDistanceKm` (excluding unused tank remainder).
  /// 3. Priority 2 (estimated): Open linked fill `tripDistanceKm * (costPerLtr / avgMileage)`
  ///    or vehicle-level average `costPerKm` when no fuel logs are linked.
  static TripCostBreakdown calculate({
    required Trip trip,
    List<FuelLog> vehicleFuelLogs = const [],
    List<ServiceLog> vehicleServiceLogs = const [],
    TelemetrySummary? vehicleSummary,
    double? endOdometerOverride,
    double? usedFuelCostOverride,
    bool clearUsedFuelCostOverride = false,
  }) {
    final resolvedLogs = _resolveTelemetryLogs(vehicleFuelLogs);
    final fuelById = <String, FuelLog>{
      for (final log in resolvedLogs)
        if (log.id.isNotEmpty) log.id: log,
    };
    final serviceById = <String, ServiceLog>{
      for (final log in vehicleServiceLogs)
        if (log.id.isNotEmpty) log.id: log,
    };

    double linkedFuelPumpSpend = 0.0;
    double serviceCost = 0.0;
    double expensesCost = 0.0;
    double selectedExpenseCost = 0.0;
    double unsplitExpenseCost = 0.0;
    final categoryTotals = <String, double>{
      for (final category in TripItem.expenseCategories) category: 0.0,
    };
    final linkedLogs = <FuelLog>[];

    for (final item in trip.sortedItems) {
      if (item.isFuel) {
        final log = item.fuelLogId != null ? fuelById[item.fuelLogId!] : null;
        if (log != null) {
          linkedLogs.add(log);
        }
        linkedFuelPumpSpend += log?.fuelCost ?? item.amount;
      } else if (item.isService) {
        final svc =
            item.serviceLogId != null ? serviceById[item.serviceLogId!] : null;
        serviceCost += svc?.totalCost ?? item.amount;
      } else if (item.isExpense) {
        final category =
            TripItem.normalizeExpenseCategory(item.expenseCategory) ?? 'Other';
        categoryTotals[category] =
            _round2((categoryTotals[category] ?? 0.0) + item.amount);
        expensesCost += item.amount;
        if (item.isSplit) {
          selectedExpenseCost += item.amount;
        } else {
          unsplitExpenseCost += item.amount;
        }
      }
    }

    linkedFuelPumpSpend = _round2(linkedFuelPumpSpend);
    serviceCost = _round2(serviceCost);
    expensesCost = _round2(expensesCost);

    final tripStart = trip.startOdometer;
    final tripEnd = endOdometerOverride ?? trip.endOdometer;
    final double tripDistanceKm =
        (tripEnd != null && tripEnd > tripStart) ? _round1(tripEnd - tripStart) : 0.0;

    final double? manualOverride = clearUsedFuelCostOverride
        ? null
        : (usedFuelCostOverride ?? trip.usedFuelCostOverride);

    double computedUsedFuelCost = 0.0;
    bool computedIsEstimated = false;
    TripFuelCostSource computedSource = TripFuelCostSource.none;
    double? appliedCostPerKm;

    if (tripDistanceKm > 0 && tripEnd != null) {
      final closedLinkedRuns = linkedLogs.where(_isClosedRun).toList();
      final openLinkedFullFills = linkedLogs
          .where((l) => !l.isPartial && !_isClosedRun(l))
          .toList();

      final summary = vehicleSummary ?? TelemetryEngine.computeSummary(resolvedLogs);
      final double vehicleAvgMileage = summary.avgMileage > 0
          ? summary.avgMileage
          : TelemetryEngine.computeSummary(resolvedLogs).avgMileage;
      final double fallbackAvgCostPerKm = resolveVehicleAvgCostPerKm(
        resolvedLogs,
        vehicleSummary: summary,
      );

      if (closedLinkedRuns.isNotEmpty) {
        double totalOverlapKm = 0.0;
        double overlapCostSum = 0.0;
        double closedDistSum = 0.0;
        double closedWeightedCostSum = 0.0;

        for (final run in closedLinkedRuns) {
          final runStart = run.fromOdometer;
          final runEnd = run.toOdometer > run.fromOdometer
              ? run.toOdometer
              : (run.fromOdometer + run.distanceTraveled);
          final overlapStart = math.max(runStart, tripStart);
          final overlapEnd = math.min(runEnd, tripEnd);
          final overlap = math.max(0.0, overlapEnd - overlapStart);
          final cpk = _closedCostPerKm(run);

          if (overlap > 0) {
            totalOverlapKm += overlap;
            overlapCostSum += overlap * cpk;
          }
          final runDist = run.distanceTraveled > 0
              ? run.distanceTraveled
              : math.max(0.0, runEnd - runStart);
          if (runDist > 0) {
            closedDistSum += runDist;
            closedWeightedCostSum += runDist * cpk;
          }
        }

        if (totalOverlapKm > 0) {
          final hasUncoveredTripKm = totalOverlapKm + 0.05 < tripDistanceKm;
          if (openLinkedFullFills.isNotEmpty && hasUncoveredTripKm) {
            final remainingKm = math.max(0.0, tripDistanceKm - totalOverlapKm);
            final openCpl = _weightedOpenRunCostPerLtr(openLinkedFullFills);
            final double openEstCpk = (openCpl > 0 && vehicleAvgMileage > 0)
                ? (openCpl / vehicleAvgMileage)
                : fallbackAvgCostPerKm;
            computedUsedFuelCost =
                _round2(overlapCostSum + (remainingKm * openEstCpk));
            appliedCostPerKm = computedUsedFuelCost / tripDistanceKm;
            computedIsEstimated = true;
            computedSource = TripFuelCostSource.openRunEstimated;
          } else {
            final weightedCpk = overlapCostSum / totalOverlapKm;
            appliedCostPerKm = weightedCpk;
            computedUsedFuelCost = _round2(weightedCpk * tripDistanceKm);
            computedIsEstimated = false;
            computedSource = TripFuelCostSource.closedRunExact;
          }
        } else if (openLinkedFullFills.isEmpty) {
          // Linked closed fill(s) sit adjacent to trip endpoints (e.g. filled at destination).
          final double fallbackClosedCpk = closedDistSum > 0
              ? (closedWeightedCostSum / closedDistSum)
              : (_closedCostPerKm(closedLinkedRuns.first));
          appliedCostPerKm = fallbackClosedCpk;
          computedUsedFuelCost = _round2(fallbackClosedCpk * tripDistanceKm);
          computedIsEstimated = false;
          computedSource = TripFuelCostSource.closedRunExact;
        }
      }

      if (computedSource == TripFuelCostSource.none) {
        if (linkedLogs.isNotEmpty) {
          final linkedCpl = _weightedOpenRunCostPerLtr(linkedLogs);
          final double estCpk = (linkedCpl > 0 && vehicleAvgMileage > 0)
              ? (linkedCpl / vehicleAvgMileage)
              : fallbackAvgCostPerKm;
          appliedCostPerKm = estCpk;
          computedUsedFuelCost = _round2(tripDistanceKm * estCpk);
          computedIsEstimated = true;
          computedSource = (linkedCpl > 0 && vehicleAvgMileage > 0)
              ? TripFuelCostSource.openRunEstimated
              : TripFuelCostSource.vehicleSummaryEstimated;
        } else {
          appliedCostPerKm = fallbackAvgCostPerKm;
          computedUsedFuelCost = _round2(tripDistanceKm * fallbackAvgCostPerKm);
          computedIsEstimated = true;
          computedSource = TripFuelCostSource.vehicleSummaryEstimated;
        }
      }
    }

    final isManualOverride = manualOverride != null;
    final effectiveUsedFuelCost = _round2(manualOverride ?? computedUsedFuelCost);
    final effectiveEstimated = isManualOverride ? false : computedIsEstimated;
    final effectiveSource =
        isManualOverride ? TripFuelCostSource.manualOverride : computedSource;
    final totalTripCost =
        _round2(effectiveUsedFuelCost + serviceCost + expensesCost);

    final safeSplitMode = Trip.normalizeSplitMode(trip.splitMode);
    final safeSplitCount = Trip.clampSplitCount(trip.splitCount);
    final isSplitEnabled = safeSplitMode != Trip.splitModeNone;

    double splitTotal = 0.0;
    double perPersonShare = 0.0;
    double yourUnsplitCost = totalTripCost;
    double yourTotalShare = totalTripCost;

    if (safeSplitMode == Trip.splitModeWhole) {
      splitTotal = totalTripCost;
      perPersonShare = _round2(splitTotal / safeSplitCount);
      yourUnsplitCost = 0.0;
      yourTotalShare = perPersonShare;
    } else if (safeSplitMode == Trip.splitModeSelected) {
      final includeFuel = trip.splitIncludeFuel && effectiveUsedFuelCost > 0;
      final includeService = trip.splitIncludeService && serviceCost > 0;
      splitTotal = _round2(
        (includeFuel ? effectiveUsedFuelCost : 0.0) +
            (includeService ? serviceCost : 0.0) +
            selectedExpenseCost,
      );
      perPersonShare = _round2(splitTotal / safeSplitCount);
      yourUnsplitCost = _round2(
        (!includeFuel ? effectiveUsedFuelCost : 0.0) +
            (!includeService ? serviceCost : 0.0) +
            unsplitExpenseCost,
      );
      yourTotalShare = _round2(perPersonShare + yourUnsplitCost);
    }

    return TripCostBreakdown(
      tripDistanceKm: tripDistanceKm,
      usedFuelCost: computedUsedFuelCost,
      effectiveUsedFuelCost: effectiveUsedFuelCost,
      isEstimated: effectiveEstimated,
      computedIsEstimated: computedIsEstimated,
      isManualOverride: isManualOverride,
      fuelCostSource: effectiveSource,
      linkedFuelPumpSpend: linkedFuelPumpSpend,
      serviceCost: serviceCost,
      expensesCost: expensesCost,
      totalTripCost: totalTripCost,
      categoryTotals: categoryTotals,
      appliedCostPerKm: appliedCostPerKm,
      isSplitEnabled: isSplitEnabled,
      splitCount: safeSplitCount,
      splitTotal: splitTotal,
      perPersonShare: perPersonShare,
      yourUnsplitCost: yourUnsplitCost,
      yourTotalShare: yourTotalShare,
    );
  }

  /// Recomputes [Trip.computedUsedFuelCost] and [Trip.usedFuelIsEstimated]
  /// (e.g., after a closing fuel fill-up updates cycle telemetry).
  static Trip recalculateTrip(
    Trip trip, {
    List<FuelLog> vehicleFuelLogs = const [],
    List<ServiceLog> vehicleServiceLogs = const [],
    TelemetrySummary? vehicleSummary,
  }) {
    final breakdown = calculate(
      trip: trip,
      vehicleFuelLogs: vehicleFuelLogs,
      vehicleServiceLogs: vehicleServiceLogs,
      vehicleSummary: vehicleSummary,
    );
    return trip.copyWith(
      computedUsedFuelCost: breakdown.usedFuelCost,
      usedFuelIsEstimated: breakdown.computedIsEstimated,
    );
  }
}
