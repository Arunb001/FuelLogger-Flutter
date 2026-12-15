/// Kind of sequential item inside a [Trip].
enum TripItemType {
  location('location'),
  fuel('fuel'),
  service('service'),
  expense('expense');

  final String key;

  const TripItemType(this.key);

  static TripItemType fromKey(dynamic raw) {
    final s = raw?.toString().trim().toLowerCase() ?? '';
    for (final type in TripItemType.values) {
      if (type.key == s) return type;
    }
    return TripItemType.expense;
  }
}

/// Allowed expense categories matching `public.trip_items.expense_category`.
enum TripExpenseCategory {
  parking('Parking'),
  food('Food'),
  stay('Stay'),
  toll('Toll'),
  other('Other');

  final String label;

  const TripExpenseCategory(this.label);

  static TripExpenseCategory? fromKey(dynamic raw) {
    final s = raw?.toString().trim().toLowerCase() ?? '';
    if (s.isEmpty) return null;
    for (final category in TripExpenseCategory.values) {
      if (category.label.toLowerCase() == s || category.name == s) {
        return category;
      }
    }
    return TripExpenseCategory.other;
  }
}

/// Sequential item belonging to a trip, persisted in `public.trip_items`.
class TripItem {
  static const List<String> expenseCategories = [
    'Parking',
    'Food',
    'Stay',
    'Toll',
    'Other',
  ];

  final String id;
  final String tripId;
  final String userId;
  final int itemOrder;
  final TripItemType itemType;
  final String title;
  final String? fuelLogId;
  final String? serviceLogId;
  final String? expenseCategory;
  final double amount;
  final bool isSplit;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const TripItem({
    required this.id,
    required this.tripId,
    required this.userId,
    required this.itemOrder,
    required this.itemType,
    required this.title,
    this.fuelLogId,
    this.serviceLogId,
    this.expenseCategory,
    this.amount = 0.0,
    this.isSplit = false,
    this.createdAt,
    this.updatedAt,
  });

  bool get isLocation => itemType == TripItemType.location;
  bool get isFuel => itemType == TripItemType.fuel;
  bool get isService => itemType == TripItemType.service;
  bool get isExpense => itemType == TripItemType.expense;

  TripExpenseCategory? get expenseCategoryEnum =>
      TripExpenseCategory.fromKey(expenseCategory);

  static String? _cleanOptionalText(dynamic raw) {
    if (raw == null) return null;
    final trimmed = raw.toString().trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static String? normalizeExpenseCategory(dynamic raw) {
    final cleaned = _cleanOptionalText(raw);
    if (cleaned == null) return null;
    final lower = cleaned.toLowerCase();
    for (final category in expenseCategories) {
      if (category.toLowerCase() == lower) {
        return category;
      }
    }
    return 'Other';
  }

  static double _parseDouble(dynamic raw, [double fallback = 0.0]) {
    if (raw == null) return fallback;
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw.toString().trim()) ?? fallback;
  }

  static int _parseInt(dynamic raw, [int fallback = 0]) {
    if (raw == null) return fallback;
    if (raw is num) return raw.toInt();
    return int.tryParse(raw.toString().trim()) ?? fallback;
  }

  static bool _parseBool(dynamic raw, [bool fallback = false]) {
    if (raw == null) return fallback;
    if (raw is bool) return raw;
    final s = raw.toString().trim().toLowerCase();
    if (s == 'true' || s == '1') return true;
    if (s == 'false' || s == '0') return false;
    return fallback;
  }

  factory TripItem.fromJson(Map<String, dynamic> json) {
    final itemType = TripItemType.fromKey(json['item_type']);
    return TripItem(
      id: json['id']?.toString() ?? '',
      tripId: json['trip_id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      itemOrder: _parseInt(json['item_order']),
      itemType: itemType,
      title: (json['title']?.toString() ?? '').trim(),
      fuelLogId: _cleanOptionalText(json['fuel_log_id']),
      serviceLogId: _cleanOptionalText(json['service_log_id']),
      expenseCategory: itemType == TripItemType.expense
          ? normalizeExpenseCategory(json['expense_category'])
          : null,
      amount: _parseDouble(json['amount']),
      isSplit: _parseBool(json['is_split'], false),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toDbJson() {
    final cleanFuelId =
        itemType == TripItemType.fuel ? _cleanOptionalText(fuelLogId) : null;
    final cleanServiceId = itemType == TripItemType.service
        ? _cleanOptionalText(serviceLogId)
        : null;
    final cleanCategory = itemType == TripItemType.expense
        ? normalizeExpenseCategory(expenseCategory)
        : null;
    return {
      if (id.isNotEmpty) 'id': id,
      'trip_id': tripId,
      'user_id': userId,
      'item_order': itemOrder,
      'item_type': itemType.key,
      'title': title.trim(),
      'fuel_log_id': cleanFuelId,
      'service_log_id': cleanServiceId,
      'expense_category': cleanCategory,
      'amount': double.parse(amount.toStringAsFixed(2)),
      'is_split': isSplit,
    };
  }

  Map<String, dynamic> toInsertJson() {
    final map = toDbJson();
    map.remove('id');
    return map;
  }

  Map<String, dynamic> toJson() {
    return {
      ...toDbJson(),
      if (createdAt != null) 'created_at': createdAt!.toUtc().toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toUtc().toIso8601String(),
    };
  }

  TripItem copyWith({
    String? id,
    String? tripId,
    String? userId,
    int? itemOrder,
    TripItemType? itemType,
    String? title,
    String? fuelLogId,
    bool clearFuelLogId = false,
    String? serviceLogId,
    bool clearServiceLogId = false,
    String? expenseCategory,
    bool clearExpenseCategory = false,
    double? amount,
    bool? isSplit,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return TripItem(
      id: id ?? this.id,
      tripId: tripId ?? this.tripId,
      userId: userId ?? this.userId,
      itemOrder: itemOrder ?? this.itemOrder,
      itemType: itemType ?? this.itemType,
      title: title ?? this.title,
      fuelLogId: clearFuelLogId ? null : (fuelLogId ?? this.fuelLogId),
      serviceLogId:
          clearServiceLogId ? null : (serviceLogId ?? this.serviceLogId),
      expenseCategory: clearExpenseCategory
          ? null
          : (expenseCategory ?? this.expenseCategory),
      amount: amount ?? this.amount,
      isSplit: isSplit ?? this.isSplit,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
