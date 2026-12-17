/// Pollution Certificate (PUC) validity state for a vehicle.
enum PucStatus {
  notSet,
  valid,
  expiringSoon,
  expired,
}

/// Fitness Certificate (FC) validity state for a vehicle.
enum FcStatus {
  notSet,
  valid,
  expiringSoon,
  expired,
}

/// Road Tax (Commercial) validity state for a vehicle.
enum RoadTaxStatus {
  notSet,
  valid,
  expiringSoon,
  expired,
}

class Vehicle {
  static const List<int> pucRenewalOptions = [3, 6, 12];
  static const int pucExpiringSoonDays = 15;
  static const List<int> fcRenewalOptions = [12, 24, 60, 180];
  static const int fcExpiringSoonDays = 30;
  static const int roadTaxExpiringSoonDays = 30;

  final String id;
  final String userId;
  final String name;
  final bool isActive;
  final String iconKey;
  final String colorKey;
  final String? pucExpiryDate;
  final int pucRenewalMonths;
  final String? fcValidFrom;
  final String? fcValidTo;
  final int? fcRenewalMonths;
  final String? roadTaxValidFrom;
  final String? roadTaxValidTo;
  final bool isCommercial;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Vehicle({
    required this.id,
    required this.userId,
    required this.name,
    this.isActive = false,
    this.iconKey = 'bike',
    this.colorKey = 'red',
    this.pucExpiryDate,
    this.pucRenewalMonths = 6,
    this.fcValidFrom,
    this.fcValidTo,
    this.fcRenewalMonths,
    this.roadTaxValidFrom,
    this.roadTaxValidTo,
    this.isCommercial = false,
    this.createdAt,
    this.updatedAt,
  });

  static String? _cleanDateStr(dynamic raw) {
    if (raw == null) return null;
    final trimmed = raw.toString().trim();
    if (trimmed.isEmpty) return null;
    return trimmed.split('T').first;
  }

  factory Vehicle.fromJson(Map<String, dynamic> json) {
    final parsedMonths = (json['puc_renewal_months'] as num?)?.toInt() ??
        int.tryParse(json['puc_renewal_months']?.toString() ?? '') ??
        6;
    final parsedFcMonths = (json['fc_renewal_months'] as num?)?.toInt() ??
        int.tryParse(json['fc_renewal_months']?.toString() ?? '');
    return Vehicle(
      id: json['id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'My Vehicle',
      isActive: json['is_active'] == true,
      iconKey: json['icon_key']?.toString() ?? 'bike',
      colorKey: json['color_key']?.toString() ?? 'red',
      pucExpiryDate: _cleanDateStr(json['puc_expiry_date']),
      pucRenewalMonths: parsedMonths > 0 ? parsedMonths : 6,
      fcValidFrom: _cleanDateStr(json['fc_valid_from']),
      fcValidTo: _cleanDateStr(json['fc_valid_to']),
      fcRenewalMonths:
          (parsedFcMonths != null && parsedFcMonths > 0) ? parsedFcMonths : null,
      roadTaxValidFrom: _cleanDateStr(json['road_tax_valid_from']),
      roadTaxValidTo: _cleanDateStr(json['road_tax_valid_to']),
      isCommercial: json['is_commercial'] == true,
      createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at'].toString()) : null,
      updatedAt: json['updated_at'] != null ? DateTime.tryParse(json['updated_at'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'name': name,
      'is_active': isActive,
      'icon_key': iconKey,
      'color_key': colorKey,
      'puc_expiry_date': pucExpiryDate,
      'puc_renewal_months': pucRenewalMonths,
      'fc_valid_from': fcValidFrom,
      'fc_valid_to': fcValidTo,
      'fc_renewal_months': fcRenewalMonths,
      'road_tax_valid_from': roadTaxValidFrom,
      'road_tax_valid_to': roadTaxValidTo,
      'is_commercial': isCommercial,
    };
  }

  static DateTime? _parseDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    return DateTime.tryParse(raw.trim());
  }

  static int? _daysUntil(DateTime? target, [DateTime? now]) {
    if (target == null) return null;
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final day = DateTime(target.year, target.month, target.day);
    return day.difference(today).inDays;
  }

  DateTime? get pucExpiryDateTime => _parseDate(pucExpiryDate);
  DateTime? get fcValidFromDateTime => _parseDate(fcValidFrom);
  DateTime? get fcValidToDateTime => _parseDate(fcValidTo);
  DateTime? get roadTaxValidFromDateTime => _parseDate(roadTaxValidFrom);
  DateTime? get roadTaxValidToDateTime => _parseDate(roadTaxValidTo);

  /// Calendar days remaining until [pucExpiryDate] (negative when expired).
  int? pucRemainingDays([DateTime? now]) => _daysUntil(pucExpiryDateTime, now);

  PucStatus pucStatus([DateTime? now]) {
    final days = pucRemainingDays(now);
    if (days == null) return PucStatus.notSet;
    if (days < 0) return PucStatus.expired;
    if (days <= pucExpiringSoonDays) return PucStatus.expiringSoon;
    return PucStatus.valid;
  }

  /// Calendar days remaining until [fcValidTo] (negative when expired).
  int? fcRemainingDays([DateTime? now]) => _daysUntil(fcValidToDateTime, now);

  FcStatus fcStatus([DateTime? now]) {
    final days = fcRemainingDays(now);
    if (days == null) return FcStatus.notSet;
    if (days < 0) return FcStatus.expired;
    if (days <= fcExpiringSoonDays) return FcStatus.expiringSoon;
    return FcStatus.valid;
  }

  /// Calendar days remaining until [roadTaxValidTo] (negative when expired).
  int? roadTaxRemainingDays([DateTime? now]) =>
      _daysUntil(roadTaxValidToDateTime, now);

  RoadTaxStatus roadTaxStatus([DateTime? now]) {
    final days = roadTaxRemainingDays(now);
    if (days == null) return RoadTaxStatus.notSet;
    if (days < 0) return RoadTaxStatus.expired;
    if (days <= roadTaxExpiringSoonDays) return RoadTaxStatus.expiringSoon;
    return RoadTaxStatus.valid;
  }

  static DateTime _nextExpiryFrom(
    DateTime? current,
    int months, {
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final DateTime base;
    if (current != null) {
      final currentDay = DateTime(current.year, current.month, current.day);
      base = currentDay.isBefore(today) ? today : currentDay;
    } else {
      base = today;
    }
    return addMonthsClamped(base, months);
  }

  /// Computes next PUC expiry date from current expiry (if still valid) or today,
  /// clamping day-of-month for shorter target months.
  DateTime computeNextPucExpiry({DateTime? now, int? overrideMonths}) {
    final months = (overrideMonths ?? pucRenewalMonths) > 0
        ? (overrideMonths ?? pucRenewalMonths)
        : 6;
    return _nextExpiryFrom(pucExpiryDateTime, months, now: now);
  }

  /// Computes next FC expiry date from current [fcValidTo] (if still valid) or today.
  DateTime computeNextFcExpiry({DateTime? now, int? overrideMonths}) {
    final months = (overrideMonths ?? fcRenewalMonths ?? 12) > 0
        ? (overrideMonths ?? fcRenewalMonths ?? 12)
        : 12;
    return _nextExpiryFrom(fcValidToDateTime, months, now: now);
  }

  static DateTime addMonthsClamped(DateTime date, int months) {
    final totalMonths = (date.year * 12 + (date.month - 1)) + months;
    final targetYear = totalMonths ~/ 12;
    final targetMonth = (totalMonths % 12) + 1;
    final lastDay = DateTime(targetYear, targetMonth + 1, 0).day;
    final clampedDay = date.day > lastDay ? lastDay : date.day;
    return DateTime(targetYear, targetMonth, clampedDay);
  }

  Vehicle copyWith({
    String? id,
    String? userId,
    String? name,
    bool? isActive,
    String? iconKey,
    String? colorKey,
    String? pucExpiryDate,
    bool clearPucExpiryDate = false,
    int? pucRenewalMonths,
    String? fcValidFrom,
    bool clearFcValidFrom = false,
    String? fcValidTo,
    bool clearFcValidTo = false,
    int? fcRenewalMonths,
    bool clearFcRenewalMonths = false,
    String? roadTaxValidFrom,
    bool clearRoadTaxValidFrom = false,
    String? roadTaxValidTo,
    bool clearRoadTaxValidTo = false,
    bool? isCommercial,
  }) {
    return Vehicle(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      isActive: isActive ?? this.isActive,
      iconKey: iconKey ?? this.iconKey,
      colorKey: colorKey ?? this.colorKey,
      pucExpiryDate: clearPucExpiryDate ? null : (pucExpiryDate ?? this.pucExpiryDate),
      pucRenewalMonths: pucRenewalMonths ?? this.pucRenewalMonths,
      fcValidFrom: clearFcValidFrom ? null : (fcValidFrom ?? this.fcValidFrom),
      fcValidTo: clearFcValidTo ? null : (fcValidTo ?? this.fcValidTo),
      fcRenewalMonths:
          clearFcRenewalMonths ? null : (fcRenewalMonths ?? this.fcRenewalMonths),
      roadTaxValidFrom: clearRoadTaxValidFrom
          ? null
          : (roadTaxValidFrom ?? this.roadTaxValidFrom),
      roadTaxValidTo: clearRoadTaxValidTo
          ? null
          : (roadTaxValidTo ?? this.roadTaxValidTo),
      isCommercial: isCommercial ?? this.isCommercial,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
