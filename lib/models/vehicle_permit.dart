/// Validity state of a commercial vehicle permit record.
enum VehiclePermitStatus {
  upcoming,
  active,
  expiringSoon,
  expired,
}

/// Vehicle-scoped commercial permit persisted in `public.vehicle_permits`.
class VehiclePermit {
  static const int shortPermitThresholdDays = 15;
  static const int shortPermitAlertDays = 5;
  static const int standardPermitAlertDays = 15;

  static const List<String> commonPermitTypes = [
    'National Permit',
    'State Permit',
    'Temporary Trip Permit',
  ];

  final String id;
  final String userId;
  final String vehicleId;
  final String permitFor;
  final String validFrom;
  final String validTo;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const VehiclePermit({
    required this.id,
    required this.userId,
    required this.vehicleId,
    required this.permitFor,
    required this.validFrom,
    required this.validTo,
    this.createdAt,
    this.updatedAt,
  });

  static String _cleanDate(dynamic raw) {
    final s = raw?.toString().trim() ?? '';
    return s.isEmpty ? '' : s.split('T').first;
  }

  factory VehiclePermit.fromJson(Map<String, dynamic> json) {
    return VehiclePermit(
      id: json['id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      vehicleId: json['vehicle_id']?.toString() ?? '',
      permitFor: (json['permit_for']?.toString() ?? '').trim(),
      validFrom: _cleanDate(json['valid_from']),
      validTo: _cleanDate(json['valid_to']),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id.isNotEmpty) 'id': id,
      'user_id': userId,
      'vehicle_id': vehicleId,
      'permit_for': permitFor.trim(),
      'valid_from': validFrom.trim(),
      'valid_to': validTo.trim(),
    };
  }

  Map<String, dynamic> toInsertJson() {
    final map = toJson();
    map.remove('id');
    return map;
  }

  DateTime? get validFromDateTime =>
      validFrom.trim().isEmpty ? null : DateTime.tryParse(validFrom.trim());

  DateTime? get validToDateTime =>
      validTo.trim().isEmpty ? null : DateTime.tryParse(validTo.trim());

  /// Inclusive permit span in calendar days (`validTo - validFrom + 1`).
  int get validityDays {
    final start = validFromDateTime;
    final end = validToDateTime;
    if (start == null || end == null) return 0;
    final startDay = DateTime(start.year, start.month, start.day);
    final endDay = DateTime(end.year, end.month, end.day);
    final span = endDay.difference(startDay).inDays + 1;
    return span > 0 ? span : 0;
  }

  /// True for short commercial permits lasting strictly under 15 days.
  bool get isShortPermit =>
      validityDays > 0 && validityDays < shortPermitThresholdDays;

  /// Dynamic expiry alert threshold: 5 days for `< 15`-day permits, else 15 days.
  int get alertThresholdDays =>
      isShortPermit ? shortPermitAlertDays : standardPermitAlertDays;

  /// Calendar days remaining until [validTo] (negative when expired).
  int? remainingDays([DateTime? now]) {
    final end = validToDateTime;
    if (end == null) return null;
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final endDay = DateTime(end.year, end.month, end.day);
    return endDay.difference(today).inDays;
  }

  VehiclePermitStatus status([DateTime? now]) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final start = validFromDateTime;
    if (start != null) {
      final startDay = DateTime(start.year, start.month, start.day);
      if (today.isBefore(startDay)) {
        return VehiclePermitStatus.upcoming;
      }
    }
    final days = remainingDays(ref);
    if (days == null) return VehiclePermitStatus.active;
    if (days < 0) return VehiclePermitStatus.expired;
    if (days <= alertThresholdDays) return VehiclePermitStatus.expiringSoon;
    return VehiclePermitStatus.active;
  }

  VehiclePermit copyWith({
    String? id,
    String? userId,
    String? vehicleId,
    String? permitFor,
    String? validFrom,
    String? validTo,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return VehiclePermit(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      vehicleId: vehicleId ?? this.vehicleId,
      permitFor: permitFor ?? this.permitFor,
      validFrom: validFrom ?? this.validFrom,
      validTo: validTo ?? this.validTo,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
