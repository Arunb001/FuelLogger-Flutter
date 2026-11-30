/// Validity state of a vehicle insurance policy.
enum InsuranceStatus {
  upcoming,
  active,
  expiringSoon,
  expired,
}

/// Multi-policy vehicle insurance record persisted in `public.vehicle_insurances`.
class VehicleInsurance {
  static const int expiringSoonDays = 15;

  final String id;
  final String userId;
  final String vehicleId;
  final String insuranceName;
  final String validFrom;
  final String validTo;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const VehicleInsurance({
    required this.id,
    required this.userId,
    required this.vehicleId,
    required this.insuranceName,
    required this.validFrom,
    required this.validTo,
    this.createdAt,
    this.updatedAt,
  });

  static String _cleanDate(dynamic raw) {
    final s = raw?.toString().trim() ?? '';
    return s.isEmpty ? '' : s.split('T').first;
  }

  factory VehicleInsurance.fromJson(Map<String, dynamic> json) {
    return VehicleInsurance(
      id: json['id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      vehicleId: json['vehicle_id']?.toString() ?? '',
      insuranceName: (json['insurance_name']?.toString() ?? '').trim(),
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
      'insurance_name': insuranceName.trim(),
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

  /// Calendar days remaining until [validTo] (negative when expired).
  int? remainingDays([DateTime? now]) {
    final end = validToDateTime;
    if (end == null) return null;
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final endDay = DateTime(end.year, end.month, end.day);
    return endDay.difference(today).inDays;
  }

  InsuranceStatus status([DateTime? now]) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final start = validFromDateTime;
    if (start != null) {
      final startDay = DateTime(start.year, start.month, start.day);
      if (today.isBefore(startDay)) {
        return InsuranceStatus.upcoming;
      }
    }
    final days = remainingDays(ref);
    if (days == null) return InsuranceStatus.active;
    if (days < 0) return InsuranceStatus.expired;
    if (days <= expiringSoonDays) return InsuranceStatus.expiringSoon;
    return InsuranceStatus.active;
  }

  VehicleInsurance copyWith({
    String? id,
    String? userId,
    String? vehicleId,
    String? insuranceName,
    String? validFrom,
    String? validTo,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return VehicleInsurance(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      vehicleId: vehicleId ?? this.vehicleId,
      insuranceName: insuranceName ?? this.insuranceName,
      validFrom: validFrom ?? this.validFrom,
      validTo: validTo ?? this.validTo,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
