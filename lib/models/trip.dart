import 'trip_item.dart';

/// Lifecycle status of a [Trip] record.
enum TripStatus {
  open('open'),
  closed('closed');

  final String key;

  const TripStatus(this.key);

  static TripStatus fromKey(dynamic raw) {
    final s = raw?.toString().trim().toLowerCase() ?? '';
    return s == 'closed' ? TripStatus.closed : TripStatus.open;
  }
}

/// Vehicle-scoped trip accounting record persisted in `public.trips`.
class Trip {
  static const String splitModeNone = 'none';
  static const String splitModeWhole = 'whole';
  static const String splitModeSelected = 'selected';

  static String normalizeSplitMode(dynamic raw) {
    final s = raw?.toString().trim().toLowerCase() ?? '';
    if (s == splitModeWhole) return splitModeWhole;
    if (s == splitModeSelected) return splitModeSelected;
    return splitModeNone;
  }

  static int clampSplitCount(int count) {
    if (count < 2) return 2;
    if (count > 99) return 99;
    return count;
  }

  final String id;
  final String userId;
  final String vehicleId;
  final String tripName;
  final String startLocation;
  final bool isRoundTrip;
  final double startOdometer;
  final double? endOdometer;
  final TripStatus status;
  final double? usedFuelCostOverride;
  final double? computedUsedFuelCost;
  final bool usedFuelIsEstimated;
  final String splitMode;
  final int splitCount;
  final bool splitIncludeFuel;
  final bool splitIncludeService;
  final DateTime startedAt;
  final DateTime? endedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final List<TripItem> items;

  const Trip({
    required this.id,
    required this.userId,
    required this.vehicleId,
    required this.tripName,
    required this.startLocation,
    this.isRoundTrip = false,
    required this.startOdometer,
    this.endOdometer,
    this.status = TripStatus.open,
    this.usedFuelCostOverride,
    this.computedUsedFuelCost,
    this.usedFuelIsEstimated = false,
    this.splitMode = splitModeNone,
    int splitCount = 2,
    this.splitIncludeFuel = true,
    this.splitIncludeService = true,
    required this.startedAt,
    this.endedAt,
    this.createdAt,
    this.updatedAt,
    this.items = const [],
  }) : splitCount = splitCount < 2 ? 2 : (splitCount > 99 ? 99 : splitCount);

  bool get isOpen => status == TripStatus.open;
  bool get isClosed => status == TripStatus.closed;
  bool get hasUsedFuelOverride => usedFuelCostOverride != null;
  bool get isWholeSplit => normalizeSplitMode(splitMode) == splitModeWhole;
  bool get isSelectedSplit => normalizeSplitMode(splitMode) == splitModeSelected;
  bool get isSplitEnabled => isWholeSplit || isSelectedSplit;

  /// Effective used fuel cost honoring manual override before computed fuel cost.
  double get effectiveUsedFuelCost =>
      usedFuelCostOverride ?? computedUsedFuelCost ?? 0.0;

  /// Distance covered (`endOdometer - startOdometer`) or `0.0` while open.
  double get distanceKm {
    final end = endOdometer;
    if (end == null || end < startOdometer) return 0.0;
    return double.parse((end - startOdometer).toStringAsFixed(1));
  }

  List<TripItem> get sortedItems {
    final copy = List<TripItem>.from(items);
    copy.sort((a, b) {
      final orderCmp = a.itemOrder.compareTo(b.itemOrder);
      if (orderCmp != 0) return orderCmp;
      if (a.createdAt != null && b.createdAt != null) {
        return a.createdAt!.compareTo(b.createdAt!);
      }
      return 0;
    });
    return copy;
  }

  List<TripItem> get locationItems =>
      sortedItems.where((i) => i.isLocation).toList();

  List<TripItem> get fuelItems => sortedItems.where((i) => i.isFuel).toList();

  List<TripItem> get serviceItems =>
      sortedItems.where((i) => i.isService).toList();

  List<TripItem> get expenseItems =>
      sortedItems.where((i) => i.isExpense).toList();

  Set<String> get linkedFuelLogIds => items
      .where((i) => i.isFuel && i.fuelLogId != null && i.fuelLogId!.isNotEmpty)
      .map((i) => i.fuelLogId!)
      .toSet();

  Set<String> get linkedServiceLogIds => items
      .where((i) =>
          i.isService && i.serviceLogId != null && i.serviceLogId!.isNotEmpty)
      .map((i) => i.serviceLogId!)
      .toSet();

  /// Total pump spend across linked fuel logs (reference only; excluded from [totalTripCost]).
  double get linkedFuelPumpSpend => double.parse(
        fuelItems
            .fold<double>(0.0, (sum, item) => sum + item.amount)
            .toStringAsFixed(2),
      );

  double get serviceCost => double.parse(
        serviceItems
            .fold<double>(0.0, (sum, item) => sum + item.amount)
            .toStringAsFixed(2),
      );

  double get expensesCost => double.parse(
        expenseItems
            .fold<double>(0.0, (sum, item) => sum + item.amount)
            .toStringAsFixed(2),
      );

  Map<String, double> get expenseCategoryTotals {
    final map = <String, double>{
      for (final category in TripItem.expenseCategories) category: 0.0,
    };
    for (final item in expenseItems) {
      final key =
          TripItem.normalizeExpenseCategory(item.expenseCategory) ?? 'Other';
      map[key] = double.parse(
        ((map[key] ?? 0.0) + item.amount).toStringAsFixed(2),
      );
    }
    return map;
  }

  /// Total trip spend (`effectiveUsedFuelCost + serviceCost + expensesCost`).
  double get totalTripCost => double.parse(
        (effectiveUsedFuelCost + serviceCost + expensesCost)
            .toStringAsFixed(2),
      );

  /// Ordered route stops starting with [startLocation] followed by destination items.
  List<String> get routeStops {
    final stops = <String>[];
    final start = startLocation.trim();
    if (start.isNotEmpty) {
      stops.add(start);
    }
    for (final item in locationItems) {
      final stop = item.title.trim();
      if (stop.isNotEmpty) {
        stops.add(stop);
      }
    }
    return stops;
  }

  /// Compact display route (`A → B → A`).
  String get routeLabel => routeStops.join(' → ');

  int get nextItemOrder {
    if (items.isEmpty) return 0;
    var maxOrder = items.first.itemOrder;
    for (final item in items) {
      if (item.itemOrder > maxOrder) maxOrder = item.itemOrder;
    }
    return maxOrder + 1;
  }

  static double? _parseNullableDouble(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw.toString().trim());
  }

  static int? _parseNullableInt(dynamic raw) {
    if (raw == null) return null;
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return int.tryParse(raw.toString().trim());
  }

  static bool _parseBool(dynamic raw, [bool fallback = false]) {
    if (raw == null) return fallback;
    if (raw is bool) return raw;
    final s = raw.toString().trim().toLowerCase();
    if (s == 'true' || s == '1') return true;
    if (s == 'false' || s == '0') return false;
    return fallback;
  }

  factory Trip.fromJson(Map<String, dynamic> json) {
    final rawItems = json['trip_items'] ?? json['items'];
    final parsedItems = <TripItem>[];
    if (rawItems is List) {
      for (final raw in rawItems) {
        if (raw is Map<String, dynamic>) {
          parsedItems.add(TripItem.fromJson(raw));
        } else if (raw is Map) {
          parsedItems.add(
            TripItem.fromJson(Map<String, dynamic>.from(raw)),
          );
        }
      }
      parsedItems.sort((a, b) => a.itemOrder.compareTo(b.itemOrder));
    }

    return Trip(
      id: json['id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      vehicleId: json['vehicle_id']?.toString() ?? '',
      tripName: (json['trip_name']?.toString() ?? '').trim(),
      startLocation: (json['start_location']?.toString() ?? '').trim(),
      isRoundTrip: json['is_round_trip'] == true,
      startOdometer: _parseNullableDouble(json['start_odometer']) ?? 0.0,
      endOdometer: _parseNullableDouble(json['end_odometer']),
      status: TripStatus.fromKey(json['status']),
      usedFuelCostOverride:
          _parseNullableDouble(json['used_fuel_cost_override']),
      computedUsedFuelCost:
          _parseNullableDouble(json['computed_used_fuel_cost']),
      usedFuelIsEstimated: json['used_fuel_is_estimated'] == true,
      splitMode: normalizeSplitMode(json['split_mode']),
      splitCount: clampSplitCount(_parseNullableInt(json['split_count']) ?? 2),
      splitIncludeFuel: _parseBool(json['split_include_fuel'], true),
      splitIncludeService: _parseBool(json['split_include_service'], true),
      startedAt: json['started_at'] != null
          ? (DateTime.tryParse(json['started_at'].toString()) ?? DateTime.now())
          : DateTime.now(),
      endedAt: json['ended_at'] != null
          ? DateTime.tryParse(json['ended_at'].toString())
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())
          : null,
      items: parsedItems,
    );
  }

  /// Serializes only columns stored directly on `public.trips`.
  Map<String, dynamic> toDbJson() {
    return {
      if (id.isNotEmpty) 'id': id,
      'user_id': userId,
      'vehicle_id': vehicleId,
      'trip_name': tripName.trim(),
      'start_location': startLocation.trim(),
      'is_round_trip': isRoundTrip,
      'start_odometer': double.parse(startOdometer.toStringAsFixed(1)),
      'end_odometer': endOdometer != null
          ? double.parse(endOdometer!.toStringAsFixed(1))
          : null,
      'status': status.key,
      'used_fuel_cost_override': usedFuelCostOverride != null
          ? double.parse(usedFuelCostOverride!.toStringAsFixed(2))
          : null,
      'computed_used_fuel_cost': computedUsedFuelCost != null
          ? double.parse(computedUsedFuelCost!.toStringAsFixed(2))
          : null,
      'used_fuel_is_estimated': usedFuelIsEstimated,
      'split_mode': normalizeSplitMode(splitMode),
      'split_count': clampSplitCount(splitCount),
      'split_include_fuel': splitIncludeFuel,
      'split_include_service': splitIncludeService,
      'started_at': startedAt.toUtc().toIso8601String(),
      'ended_at': endedAt?.toUtc().toIso8601String(),
    };
  }

  Map<String, dynamic> toInsertJson() {
    final map = toDbJson();
    map.remove('id');
    return map;
  }

  /// Serializes header + nested [items] for local JSON cache persistence.
  Map<String, dynamic> toJson() {
    return {
      ...toDbJson(),
      if (createdAt != null) 'created_at': createdAt!.toUtc().toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toUtc().toIso8601String(),
      'items': sortedItems.map((i) => i.toJson()).toList(),
    };
  }

  Trip copyWith({
    String? id,
    String? userId,
    String? vehicleId,
    String? tripName,
    String? startLocation,
    bool? isRoundTrip,
    double? startOdometer,
    double? endOdometer,
    bool clearEndOdometer = false,
    TripStatus? status,
    double? usedFuelCostOverride,
    bool clearUsedFuelCostOverride = false,
    double? computedUsedFuelCost,
    bool clearComputedUsedFuelCost = false,
    bool? usedFuelIsEstimated,
    String? splitMode,
    int? splitCount,
    bool? splitIncludeFuel,
    bool? splitIncludeService,
    DateTime? startedAt,
    DateTime? endedAt,
    bool clearEndedAt = false,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<TripItem>? items,
  }) {
    return Trip(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      vehicleId: vehicleId ?? this.vehicleId,
      tripName: tripName ?? this.tripName,
      startLocation: startLocation ?? this.startLocation,
      isRoundTrip: isRoundTrip ?? this.isRoundTrip,
      startOdometer: startOdometer ?? this.startOdometer,
      endOdometer: clearEndOdometer ? null : (endOdometer ?? this.endOdometer),
      status: status ?? this.status,
      usedFuelCostOverride: clearUsedFuelCostOverride
          ? null
          : (usedFuelCostOverride ?? this.usedFuelCostOverride),
      computedUsedFuelCost: clearComputedUsedFuelCost
          ? null
          : (computedUsedFuelCost ?? this.computedUsedFuelCost),
      usedFuelIsEstimated: usedFuelIsEstimated ?? this.usedFuelIsEstimated,
      splitMode: splitMode != null
          ? normalizeSplitMode(splitMode)
          : this.splitMode,
      splitCount: splitCount != null
          ? clampSplitCount(splitCount)
          : this.splitCount,
      splitIncludeFuel: splitIncludeFuel ?? this.splitIncludeFuel,
      splitIncludeService: splitIncludeService ?? this.splitIncludeService,
      startedAt: startedAt ?? this.startedAt,
      endedAt: clearEndedAt ? null : (endedAt ?? this.endedAt),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      items: items ?? this.items,
    );
  }
}
