/// Validity state of a personal or driver licence record.
enum DrivingLicenceStatus {
  upcoming,
  active,
  expiringSoon,
  expired,
}

/// User-scoped Driving Licence record persisted in `public.driving_licences`.
class DrivingLicence {
  static const int expiringSoonDays = 30;

  final String id;
  final String userId;
  final String licenceNo;
  final String? remark;
  final String validFrom;
  final String validTo;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const DrivingLicence({
    required this.id,
    required this.userId,
    required this.licenceNo,
    this.remark,
    required this.validFrom,
    required this.validTo,
    this.createdAt,
    this.updatedAt,
  });

  static String _cleanDate(dynamic raw) {
    final s = raw?.toString().trim() ?? '';
    return s.isEmpty ? '' : s.split('T').first;
  }

  factory DrivingLicence.fromJson(Map<String, dynamic> json) {
    final rawRemark = json['remark']?.toString().trim();
    return DrivingLicence(
      id: json['id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      licenceNo: (json['licence_no']?.toString() ?? '').trim(),
      remark: (rawRemark != null && rawRemark.isNotEmpty) ? rawRemark : null,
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
    final cleanRemark = remark?.trim();
    return {
      if (id.isNotEmpty) 'id': id,
      'user_id': userId,
      'licence_no': licenceNo.trim(),
      'remark': (cleanRemark != null && cleanRemark.isNotEmpty)
          ? cleanRemark
          : null,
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

  DrivingLicenceStatus status([DateTime? now]) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final start = validFromDateTime;
    if (start != null) {
      final startDay = DateTime(start.year, start.month, start.day);
      if (today.isBefore(startDay)) {
        return DrivingLicenceStatus.upcoming;
      }
    }
    final days = remainingDays(ref);
    if (days == null) return DrivingLicenceStatus.active;
    if (days < 0) return DrivingLicenceStatus.expired;
    if (days <= expiringSoonDays) return DrivingLicenceStatus.expiringSoon;
    return DrivingLicenceStatus.active;
  }

  DrivingLicence copyWith({
    String? id,
    String? userId,
    String? licenceNo,
    String? remark,
    bool clearRemark = false,
    String? validFrom,
    String? validTo,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return DrivingLicence(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      licenceNo: licenceNo ?? this.licenceNo,
      remark: clearRemark ? null : (remark ?? this.remark),
      validFrom: validFrom ?? this.validFrom,
      validTo: validTo ?? this.validTo,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
