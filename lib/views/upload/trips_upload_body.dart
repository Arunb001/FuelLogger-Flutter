import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import '../../models/fuel_log.dart';
import '../../models/service_log.dart';
import '../../models/trip.dart';
import '../../models/trip_item.dart';
import '../../providers/garage_provider.dart';
import '../../services/trip_cost_calculator.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/compact_date_field.dart';
import '../../widgets/custom_snackbar.dart';

/// Formats non-negative rupee amounts cleanly, returning `₹0` instead of `₹--`.
String formatTripCurrency(double value, {bool decimals = false}) {
  if (value <= 0) return '₹0';
  final hasDecimals = decimals && (value % 1 != 0);
  return Formatters.currency(value, decimals: hasDecimals);
}

/// Resolves the highest known odometer reading across fuel, service, and trip logs.
double latestVehicleOdometer(GarageProvider garage) {
  var latest = garage.summary.latestOdometer;
  for (final l in garage.fuelLogs) {
    if (l.fromOdometer > latest) latest = l.fromOdometer;
    if (l.toOdometer > latest) latest = l.toOdometer;
  }
  for (final s in garage.serviceLogs) {
    if (s.odometer > latest) latest = s.odometer;
  }
  for (final t in garage.trips) {
    if (t.startOdometer > latest) latest = t.startOdometer;
    final end = t.endOdometer;
    if (end != null && end > latest) latest = end;
  }
  return latest;
}

String _formatOdoSeed(double odo) {
  if (odo <= 0) return '';
  return odo % 1 == 0 ? odo.toStringAsFixed(0) : odo.toStringAsFixed(1);
}

DateTime _resolveTripStartedAt(String dateStr, {DateTime? existingLocal}) {
  final parsed = DateTime.tryParse(dateStr.trim());
  final now = DateTime.now();
  if (parsed == null) return existingLocal ?? now;
  if (existingLocal != null) {
    return DateTime(
      parsed.year,
      parsed.month,
      parsed.day,
      existingLocal.hour,
      existingLocal.minute,
      existingLocal.second,
    );
  }
  final isToday = parsed.year == now.year &&
      parsed.month == now.month &&
      parsed.day == now.day;
  if (isToday) return now;
  return DateTime(parsed.year, parsed.month, parsed.day, 12, 0);
}

Future<void> _pickTripDateIntoController(
  BuildContext context,
  TextEditingController ctrl, {
  VoidCallback? onPicked,
}) async {
  final now = DateTime.now();
  final initial = DateTime.tryParse(ctrl.text.trim()) ?? now;
  final picked = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(2000),
    lastDate: DateTime(2100),
  );
  if (picked != null) {
    ctrl.text = DateFormat('yyyy-MM-dd').format(picked);
    onPicked?.call();
  }
}

/// Builds a human-readable share summary for a trip's equal-split breakdown.
String buildTripSplitSummaryText(Trip trip, TripCostBreakdown breakdown) {
  final route =
      trip.routeLabel.isEmpty ? trip.startLocation : trip.routeLabel;
  final lines = <String>[
    '${trip.tripName} ($route)',
    'Total Trip: ${formatTripCurrency(breakdown.totalTripCost, decimals: true)}',
  ];
  if (breakdown.isSplitEnabled) {
    lines.add(
      'Split Total (${breakdown.splitCount} people): ${formatTripCurrency(breakdown.splitTotal, decimals: true)}',
    );
    lines.add(
      'Per Person Share: ${formatTripCurrency(breakdown.perPersonShare, decimals: true)}',
    );
    lines.add(
      'Your Unsplit Cost: ${formatTripCurrency(breakdown.yourUnsplitCost, decimals: true)}',
    );
  } else {
    lines.add('Split: Off');
  }
  return lines.join('\n');
}

/// Returns the semantic icon for a [TripExpenseCategory] label.
IconData tripExpenseCategoryIcon(String? category) {
  switch (TripItem.normalizeExpenseCategory(category)) {
    case 'Parking':
      return PhosphorIconsRegular.car;
    case 'Food':
      return PhosphorIconsRegular.forkKnife;
    case 'Stay':
      return PhosphorIconsRegular.bed;
    case 'Toll':
      return PhosphorIconsRegular.ticket;
    default:
      return PhosphorIconsRegular.tag;
  }
}

/// Interactive Trips Cost Builder inside `+ Log -> Trips`.
class TripsUploadBody extends StatefulWidget {
  final VoidCallback? onTripClosed;

  const TripsUploadBody({
    super.key,
    this.onTripClosed,
  });

  @override
  State<TripsUploadBody> createState() => _TripsUploadBodyState();
}

class _TripsUploadBodyState extends State<TripsUploadBody> {
  final _startFormKey = GlobalKey<FormState>();
  final _tripNameCtrl = TextEditingController();
  final _startLocationCtrl = TextEditingController();
  final _startOdoCtrl = TextEditingController();
  final _tripDateCtrl = TextEditingController(
    text: DateFormat('yyyy-MM-dd').format(DateTime.now()),
  );

  bool _isRoundTrip = false;
  bool _isStarting = false;
  String? _syncedVehicleId;
  bool _userEditedStartOdo = false;
  String? _inlineError;

  @override
  void initState() {
    super.initState();
    _syncSeedOdometer(context.read<GarageProvider>(), force: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final garage = context.watch<GarageProvider>();
    final activeId = garage.activeVehicle?.id;
    if (activeId != _syncedVehicleId) {
      _userEditedStartOdo = false;
      _inlineError = null;
      _syncSeedOdometer(garage, force: true);
    } else if (!_userEditedStartOdo && _startOdoCtrl.text.trim().isEmpty) {
      _syncSeedOdometer(garage, force: false);
    }
  }

  void _syncSeedOdometer(GarageProvider garage, {required bool force}) {
    _syncedVehicleId = garage.activeVehicle?.id;
    if (!force && _userEditedStartOdo) return;
    final seed = _formatOdoSeed(latestVehicleOdometer(garage));
    if (seed.isNotEmpty || force) {
      _startOdoCtrl.text = seed;
    }
  }

  @override
  void dispose() {
    _tripNameCtrl.dispose();
    _startLocationCtrl.dispose();
    _startOdoCtrl.dispose();
    _tripDateCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleStartTrip(GarageProvider garage) async {
    if (!_startFormKey.currentState!.validate()) return;
    final startOdo = double.tryParse(_startOdoCtrl.text.trim()) ?? -1;
    if (startOdo < 0) return;

    FocusScope.of(context).unfocus();
    HapticFeedback.lightImpact();
    setState(() {
      _isStarting = true;
      _inlineError = null;
    });

    final name = _tripNameCtrl.text.trim();
    final ok = await garage.startTrip(
      tripName: name,
      startLocation: _startLocationCtrl.text.trim(),
      startOdometer: startOdo,
      isRoundTrip: _isRoundTrip,
      startedAt: _resolveTripStartedAt(_tripDateCtrl.text),
    );

    if (!mounted) return;
    setState(() => _isStarting = false);

    if (ok) {
      _tripNameCtrl.clear();
      _startLocationCtrl.clear();
      _tripDateCtrl.text = DateFormat('yyyy-MM-dd').format(DateTime.now());
      _userEditedStartOdo = false;
      _isRoundTrip = false;
      showCustomSnackBar(context, 'Trip "$name" started!');
    } else {
      final err = garage.lastTripError ?? 'Failed to start trip.';
      setState(() => _inlineError = err);
      showCustomSnackBar(context, err, isError: true);
    }
  }

  Future<void> _runGuardedAction(
    Future<void> Function() action, {
    GarageProvider? garage,
  }) async {
    setState(() => _inlineError = null);
    await action();
    if (!mounted) return;
    final err = garage?.lastTripError;
    if (err != null && err.isNotEmpty) {
      setState(() => _inlineError = err);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final garage = context.watch<GarageProvider>();
    final activeVehicle = garage.activeVehicle;

    if (activeVehicle == null) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: c.surfaceCard,
          borderRadius: BorderRadius.circular(12),
          border: c.cardBoxBorder,
        ),
        child: Column(
          children: [
            Icon(PhosphorIconsRegular.mapTrifold, size: 32, color: c.textMuted),
            const SizedBox(height: 10),
            Text(
              'No Active Vehicle',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Add or select a vehicle in Garage to track trip costs.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: c.textSecondary),
            ),
          ],
        ),
      );
    }

    final openTrip = garage.openTripForActiveVehicle;
    if (openTrip == null) {
      return _buildStartTripCard(context, c, garage);
    }

    final breakdown = garage.tripCostBreakdown(openTrip);
    final items = openTrip.sortedItems;
    final cleanStart = openTrip.startLocation.trim();
    final locItems = openTrip.locationItems;
    final hasDestStop = locItems.any(
      (i) => i.title.trim().toLowerCase() != cleanStart.toLowerCase(),
    );
    final lastLocIsReturn = locItems.isNotEmpty &&
        locItems.last.title.trim().toLowerCase() == cleanStart.toLowerCase();
    final hasProjectedEnd = openTrip.isRoundTrip &&
        cleanStart.isNotEmpty &&
        hasDestStop &&
        !lastLocIsReturn;
    final timelineCount = items.length + 1 + (hasProjectedEnd ? 1 : 0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_inlineError != null) ...[
          _TripErrorBanner(
            message: _inlineError!,
            onDismiss: () {
              garage.clearTripError();
              setState(() => _inlineError = null);
            },
          ),
          const SizedBox(height: 10),
        ],
        _OpenTripHeaderCard(
          trip: openTrip,
          breakdown: breakdown,
          onEdit: () => showEditTripDetailsSheet(context, openTrip),
          onDelete: () async {
            final deleted = await confirmDeleteTrip(context, openTrip);
            if (deleted && mounted) {
              _userEditedStartOdo = false;
              _syncSeedOdometer(garage, force: true);
            }
          },
        ),
        const SizedBox(height: 12),
        Text('ADD TO TRIP', style: AppTextStyles.sectionHeader(c)),
        const SizedBox(height: 8),
        TripAddActionsGrid(
          trip: openTrip,
          onError: (msg) {
            if (mounted) setState(() => _inlineError = msg);
          },
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(
                'TRIP TIMELINE ($timelineCount)',
                style: AppTextStyles.sectionHeader(c),
              ),
            ),
            if (openTrip.isRoundTrip)
              Text(
                'ROUND TRIP',
                style: AppTextStyles.mono(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: c.distanceBlue,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        TripTimelineSection(
          trip: openTrip,
          garage: garage,
          onEditItem: (item) {
            if (item.isLocation) {
              _runGuardedAction(
                () => showAddTripLocationSheet(
                  context,
                  openTrip,
                  existing: item,
                ),
                garage: garage,
              );
            } else if (item.isExpense) {
              _runGuardedAction(
                () => showAddTripExpenseSheet(
                  context,
                  openTrip,
                  existing: item,
                ),
                garage: garage,
              );
            }
          },
          onDeleteItem: (item) => _runGuardedAction(
            () => confirmDeleteTripItem(context, openTrip, item),
            garage: garage,
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 48,
          child: ElevatedButton.icon(
            key: const Key('end_close_trip_btn'),
            onPressed: () async {
              final closed = await showCloseTripSheet(context, openTrip);
              if (closed && mounted) {
                _userEditedStartOdo = false;
                _syncSeedOdometer(garage, force: true);
                widget.onTripClosed?.call();
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: c.accentPrimary,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: const StadiumBorder(),
            ),
            icon: const Icon(
              PhosphorIconsRegular.flagCheckered,
              size: 18,
              color: Colors.white,
            ),
            label: const Text(
              'End & Close Trip',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
      ],
    );
  }

  Widget _buildStartTripCard(
    BuildContext context,
    AppSemanticColors c,
    GarageProvider garage,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: c.cardBoxBorder,
      ),
      child: Form(
        key: _startFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_inlineError != null) ...[
              _TripErrorBanner(
                message: _inlineError!,
                onDismiss: () {
                  garage.clearTripError();
                  setState(() => _inlineError = null);
                },
              ),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                Icon(
                  PhosphorIconsRegular.mapTrifold,
                  size: 18,
                  color: c.distanceBlue,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Start New Trip',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Track stops, linked fuel & service runs, and trip expenses without unused tank remainder.',
              style: TextStyle(
                fontSize: 12,
                color: c.textSecondary,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const Key('trip_name_field'),
              controller: _tripNameCtrl,
              scrollPadding: const EdgeInsets.only(bottom: 120),
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Trip Name *',
                hintText: 'e.g. Mysore Weekend Run',
                prefixIcon: Icon(PhosphorIconsRegular.path, size: 18),
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Trip name is required'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('trip_start_location_field'),
              controller: _startLocationCtrl,
              scrollPadding: const EdgeInsets.only(bottom: 120),
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Start Location (Point A) *',
                hintText: 'e.g. Bengaluru',
                prefixIcon: Icon(PhosphorIconsRegular.mapPin, size: 18),
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Start location is required'
                  : null,
            ),
            const SizedBox(height: 12),
            ResponsiveTwoFieldRow(
              gap: 10,
              left: TextFormField(
                key: const Key('trip_start_odometer_field'),
                controller: _startOdoCtrl,
                scrollPadding: const EdgeInsets.only(bottom: 120),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                ],
                onChanged: (_) => _userEditedStartOdo = true,
                decoration: const InputDecoration(
                  labelText: 'Start Odometer (km) *',
                  hintText: 'e.g. 14200',
                  prefixIcon: Icon(PhosphorIconsRegular.gauge, size: 18),
                ),
                validator: (v) {
                  final val = double.tryParse((v ?? '').trim());
                  if (val == null || val < 0) {
                    return 'Enter a valid start odometer';
                  }
                  return null;
                },
              ),
              right: CompactDateField(
                key: const Key('trip_start_date_field'),
                controller: _tripDateCtrl,
                labelText: 'Trip Date *',
                useStandardFieldStyle: true,
                onTap: () => _pickTripDateIntoController(
                  context,
                  _tripDateCtrl,
                  onPicked: () {
                    if (mounted) setState(() {});
                  },
                ),
                validator: (v) =>
                    DateTime.tryParse((v ?? '').trim()) == null
                        ? 'Select trip date'
                        : null,
              ),
            ),
            const SizedBox(height: 10),
            _RoundTripSwitchRow(
              switchKey: const Key('trip_round_trip_switch'),
              value: _isRoundTrip,
              subtitle: 'Enables 1-tap return to Point A',
              onChanged: (val) => setState(() => _isRoundTrip = val),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 48,
              child: ElevatedButton.icon(
                key: const Key('start_trip_cta_btn'),
                onPressed: _isStarting ? null : () => _handleStartTrip(garage),
                style: ElevatedButton.styleFrom(
                  backgroundColor: c.accentPrimary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: const StadiumBorder(),
                ),
                icon: _isStarting
                    ? const SizedBox.shrink()
                    : const Icon(
                        PhosphorIconsBold.check,
                        size: 17,
                        color: Colors.white,
                      ),
                label: _isStarting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Start Trip',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundTripSwitchRow extends StatelessWidget {
  final Key switchKey;
  final bool value;
  final String? subtitle;
  final ValueChanged<bool> onChanged;

  const _RoundTripSwitchRow({
    required this.switchKey,
    required this.value,
    this.subtitle,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final isDark = context.isDarkTheme;
    final borderColor = value
        ? c.accentPrimary.withValues(alpha: 0.65)
        : (isDark ? const Color(0xFF474C5E) : c.inputBorder);

    return Material(
      color: c.surfaceElevated,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          HapticFeedback.selectionClick();
          onChanged(!value);
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: borderColor, width: 1),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Round Trip',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: c.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Switch(
                key: switchKey,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                value: value,
                activeThumbColor: Colors.white,
                activeTrackColor: c.accentPrimary,
                inactiveThumbColor: isDark
                    ? const Color(0xFFE6E8F2)
                    : const Color(0xFF3E3E44),
                inactiveTrackColor: isDark
                    ? const Color(0xFF2D3140)
                    : const Color(0xFFD4D4CC),
                trackOutlineColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.selected)) {
                    return c.accentPrimary;
                  }
                  return isDark
                      ? const Color(0xFF9196A8)
                      : const Color(0xFF63636A);
                }),
                trackOutlineWidth: const WidgetStatePropertyAll(1.4),
                onChanged: (val) {
                  HapticFeedback.selectionClick();
                  onChanged(val);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TripErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback onDismiss;

  const _TripErrorBanner({
    required this.message,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: c.accentPrimary.withOpacity(0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.accentPrimary.withOpacity(0.55), width: 1),
      ),
      child: Row(
        children: [
          Icon(
            PhosphorIconsRegular.warningCircle,
            size: 16,
            color: c.accentPrimary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
              ),
            ),
          ),
          IconButton(
            onPressed: onDismiss,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            icon: Icon(
              PhosphorIconsRegular.x,
              size: 15,
              color: c.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Crisp `OPEN` / `CLOSED` status badge shared across Trip surfaces.
class TripStatusPill extends StatelessWidget {
  final bool isOpen;

  const TripStatusPill({super.key, required this.isOpen});

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final fg = isOpen ? c.mileageGreen : c.textSecondary;
    final bg = isOpen ? c.mileageGreen.withOpacity(0.14) : c.surfaceElevated;
    final border = isOpen ? c.mileageGreen.withOpacity(0.45) : c.subtleBorder;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5.5,
            height: 5.5,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            isOpen ? 'OPEN' : 'CLOSED',
            maxLines: 1,
            softWrap: false,
            style: AppTextStyles.mono(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _OpenTripHeaderCard extends StatefulWidget {
  final Trip trip;
  final TripCostBreakdown breakdown;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _OpenTripHeaderCard({
    required this.trip,
    required this.breakdown,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  State<_OpenTripHeaderCard> createState() => _OpenTripHeaderCardState();
}

class _OpenTripHeaderCardState extends State<_OpenTripHeaderCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final trip = widget.trip;
    final breakdown = widget.breakdown;
    final usedFuelStr = breakdown.effectiveUsedFuelCost > 0
        ? formatTripCurrency(breakdown.effectiveUsedFuelCost, decimals: true)
        : (trip.endOdometer == null ? 'On close' : '₹0');

    final String usedFuelLabel =
        breakdown.isEstimated ? 'Used Fuel (Est)' : 'Used Fuel';
    final String summaryHint = breakdown.isSplitEnabled
        ? 'Split ÷${breakdown.splitCount} • ${formatTripCurrency(breakdown.perPersonShare, decimals: true)}/ea'
        : (breakdown.tripDistanceKm > 0
            ? Formatters.km(breakdown.tripDistanceKm, forceDecimal: false)
            : 'Tap for breakdown');

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 12),
      decoration: BoxDecoration(
        color: c.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: c.cardBoxBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const TripStatusPill(isOpen: true),
                    if (trip.isRoundTrip)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: c.distanceBlue.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'ROUND TRIP',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.mono(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: c.distanceBlue,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit trip details',
                onPressed: widget.onEdit,
                padding: EdgeInsets.zero,
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: Icon(
                  PhosphorIconsRegular.pencilSimple,
                  size: 17,
                  color: c.textSecondary,
                ),
              ),
              IconButton(
                tooltip: 'Delete trip',
                onPressed: widget.onDelete,
                padding: EdgeInsets.zero,
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: Icon(
                  PhosphorIconsRegular.trashSimple,
                  size: 17,
                  color: c.accentPrimary,
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  trip.tripName,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      PhosphorIconsRegular.path,
                      size: 14,
                      color: c.distanceBlue,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        trip.routeLabel.isEmpty
                            ? trip.startLocation
                            : trip.routeLabel,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Started ${Formatters.compactDate(trip.startedAt.toLocal().toIso8601String())} • Start ${Formatters.odometer(trip.startOdometer)}',
                  style: AppTextStyles.mono(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: c.textMuted,
                  ),
                ),
                const SizedBox(height: 10),
                Material(
                  color: c.surfaceElevated,
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    key: const Key('open_trip_total_bar'),
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _expanded = !_expanded);
                    },
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: c.subtleBorder, width: 1),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'TOTAL',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.75,
                                        color: c.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      summaryHint,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.mono(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w500,
                                        color: breakdown.isSplitEnabled
                                            ? c.distanceBlue
                                            : c.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                formatTripCurrency(
                                  breakdown.totalTripCost,
                                  decimals: true,
                                ),
                                style: AppTextStyles.mono(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: c.textPrimary,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                _expanded
                                    ? PhosphorIconsRegular.caretUp
                                    : PhosphorIconsRegular.caretDown,
                                size: 15,
                                color: c.textSecondary,
                              ),
                            ],
                          ),
                          if (_expanded) ...[
                            Divider(height: 14, color: c.subtleBorder),
                            _OpenBreakdownRow(
                              label: usedFuelLabel,
                              value: usedFuelStr,
                              valueColor: breakdown.isEstimated
                                  ? c.costAmber
                                  : c.textPrimary,
                            ),
                            _OpenBreakdownRow(
                              label: 'Service',
                              value: formatTripCurrency(
                                breakdown.serviceCost,
                                decimals: true,
                              ),
                            ),
                            _OpenBreakdownRow(
                              label: 'Expenses',
                              value: formatTripCurrency(
                                breakdown.expensesCost,
                                decimals: true,
                              ),
                            ),
                            _OpenBreakdownRow(
                              label: 'Split',
                              value: breakdown.isSplitEnabled
                                  ? '÷${breakdown.splitCount} • ${formatTripCurrency(breakdown.perPersonShare, decimals: true)}/ea'
                                  : 'Off',
                              valueColor: breakdown.isSplitEnabled
                                  ? c.distanceBlue
                                  : c.textMuted,
                            ),
                            if (breakdown.isSplitEnabled &&
                                breakdown.yourUnsplitCost > 0)
                              _OpenBreakdownRow(
                                label: 'Your Unsplit',
                                value: formatTripCurrency(
                                  breakdown.yourUnsplitCost,
                                  decimals: true,
                                ),
                                valueColor: c.textSecondary,
                              ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OpenBreakdownRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _OpenBreakdownRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: c.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: AppTextStyles.mono(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: valueColor ?? c.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared 2x2 Cockpit cost grid for `Used Fuel`, `Service`, `Expenses`, `Total`.
class TripCostSummaryGrid extends StatelessWidget {
  final Trip trip;
  final TripCostBreakdown breakdown;
  final bool embedded;

  const TripCostSummaryGrid({
    super.key,
    required this.trip,
    required this.breakdown,
    this.embedded = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final usedFuelStr = breakdown.effectiveUsedFuelCost > 0
        ? formatTripCurrency(breakdown.effectiveUsedFuelCost, decimals: true)
        : (trip.endOdometer == null ? 'On close' : '₹0');

    final String? usedFuelSub;
    if (breakdown.isManualOverride) {
      usedFuelSub = 'Manual override';
    } else if (breakdown.isEstimated) {
      usedFuelSub = breakdown.appliedCostPerKm != null &&
              breakdown.appliedCostPerKm! > 0
          ? 'Est • ₹${breakdown.appliedCostPerKm!.toStringAsFixed(2)}/km'
          : 'Estimated';
    } else if (breakdown.fuelCostSource == TripFuelCostSource.closedRunExact &&
        breakdown.appliedCostPerKm != null) {
      usedFuelSub = 'Exact • ₹${breakdown.appliedCostPerKm!.toStringAsFixed(2)}/km';
    } else if (breakdown.linkedFuelPumpSpend > 0) {
      usedFuelSub = 'Pump ref ${formatTripCurrency(breakdown.linkedFuelPumpSpend)}';
    } else {
      usedFuelSub = null;
    }

    final serviceCount = trip.serviceItems.length;
    final expenseCount = trip.expenseItems.length;
    final totalSub = breakdown.tripDistanceKm > 0
        ? Formatters.km(breakdown.tripDistanceKm, forceDecimal: false)
        : (trip.isOpen ? 'Trip open' : '0 km');

    final grid = Column(
      children: [
        Divider(height: 1, thickness: 1, color: c.subtleBorder),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _TripMetricCell(
                  label: breakdown.isEstimated ? 'USED FUEL (EST)' : 'USED FUEL',
                  value: usedFuelStr,
                  subtitle: usedFuelSub,
                  valueColor: breakdown.isEstimated ? c.costAmber : c.textPrimary,
                ),
              ),
              VerticalDivider(width: 1, thickness: 1, color: c.subtleBorder),
              Expanded(
                child: _TripMetricCell(
                  label: 'SERVICE',
                  value: formatTripCurrency(breakdown.serviceCost, decimals: true),
                  subtitle: serviceCount > 0
                      ? '$serviceCount ${serviceCount == 1 ? 'log' : 'logs'}'
                      : null,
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
                child: _TripMetricCell(
                  label: 'EXPENSES',
                  value:
                      formatTripCurrency(breakdown.expensesCost, decimals: true),
                  subtitle: expenseCount > 0
                      ? '$expenseCount ${expenseCount == 1 ? 'item' : 'items'}'
                      : null,
                  valueColor: c.textPrimary,
                ),
              ),
              VerticalDivider(width: 1, thickness: 1, color: c.subtleBorder),
              Expanded(
                child: _TripMetricCell(
                  label: 'TOTAL',
                  value: formatTripCurrency(
                    breakdown.totalTripCost,
                    decimals: true,
                  ),
                  subtitle: totalSub,
                  valueColor: c.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    if (embedded) return grid;

    return Container(
      decoration: BoxDecoration(
        color: c.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: c.cardBoxBorder,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: grid,
      ),
    );
  }
}

class _TripMetricCell extends StatelessWidget {
  final String label;
  final String value;
  final String? subtitle;
  final Color valueColor;

  const _TripMetricCell({
    required this.label,
    required this.value,
    this.subtitle,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
              color: c.textSecondary,
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AppTextStyles.mono(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: valueColor,
              ),
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.mono(
                fontSize: 10,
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

/// 1-strip `+ Add` action dock (`Stop`, `Fuel`, `Service`, `Expense`, `Split`).
class TripAddActionsGrid extends StatelessWidget {
  final Trip trip;
  final ValueChanged<String>? onError;

  const TripAddActionsGrid({
    super.key,
    required this.trip,
    this.onError,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _TripAddActionButton(
              key: const Key('trip_add_location_btn'),
              tooltip: 'Add Stop',
              icon: PhosphorIconsRegular.mapPin,
              label: 'Stop',
              tint: c.distanceBlue,
              onTap: () => showAddTripLocationSheet(
                context,
                trip,
                onError: onError,
              ),
            ),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: _TripAddActionButton(
              key: const Key('trip_add_fuel_btn'),
              tooltip: 'Link Fuel Log',
              icon: PhosphorIconsRegular.gasPump,
              label: 'Fuel',
              tint: c.accentPrimary,
              onTap: () => showLinkFuelToTripSheet(
                context,
                trip,
                onError: onError,
              ),
            ),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: _TripAddActionButton(
              key: const Key('trip_add_service_btn'),
              tooltip: 'Link Service Log',
              icon: PhosphorIconsRegular.wrench,
              label: 'Service',
              tint: c.costAmber,
              onTap: () => showLinkServiceToTripSheet(
                context,
                trip,
                onError: onError,
              ),
            ),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: _TripAddActionButton(
              key: const Key('trip_add_expense_btn'),
              tooltip: 'Add Expense',
              icon: PhosphorIconsRegular.receipt,
              label: 'Expense',
              tint: c.mileageGreen,
              onTap: () => showAddTripExpenseSheet(
                context,
                trip,
                onError: onError,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TripAddActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String tooltip;
  final Color tint;
  final VoidCallback onTap;

  const _TripAddActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.tint,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: c.surfaceCard,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 50),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: c.isBorderless ? c.subtleBorder : c.cardBorder,
                width: 1,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 17, color: tint),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Chronological timeline of Point A followed by [TripItem] cards.
class TripTimelineSection extends StatelessWidget {
  final Trip trip;
  final GarageProvider garage;
  final ValueChanged<TripItem>? onEditItem;
  final ValueChanged<TripItem>? onDeleteItem;
  final bool showItemActions;

  const TripTimelineSection({
    super.key,
    required this.trip,
    required this.garage,
    this.onEditItem,
    this.onDeleteItem,
    this.showItemActions = true,
  });

  FuelLog? _findFuelLog(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final l in garage.fuelLogs) {
      if (l.id == id) return l;
    }
    return null;
  }

  ServiceLog? _findServiceLog(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final s in garage.serviceLogs) {
      if (s.id == id) return s;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final items = trip.sortedItems;
    final cleanStart = trip.startLocation.trim();
    final locItems = trip.locationItems;
    final hasDestStop = locItems.any(
      (i) => i.title.trim().toLowerCase() != cleanStart.toLowerCase(),
    );
    final lastLocIsReturn = locItems.isNotEmpty &&
        locItems.last.title.trim().toLowerCase() == cleanStart.toLowerCase();
    final showProjectedEnd = trip.isRoundTrip &&
        cleanStart.isNotEmpty &&
        hasDestStop &&
        !lastLocIsReturn;
    final closingReturnItemId =
        (trip.isRoundTrip && cleanStart.isNotEmpty && lastLocIsReturn)
            ? locItems.last.id
            : null;

    return Column(
      children: [
        _TripTimelineRow(
          isFirst: true,
          isLast: items.isEmpty && !showProjectedEnd,
          dotColor: c.distanceBlue,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: c.surfaceCard,
              borderRadius: BorderRadius.circular(11),
              border: c.cardBoxBorder,
            ),
            child: Row(
              children: [
                Icon(
                  PhosphorIconsRegular.mapPin,
                  size: 16,
                  color: c.distanceBlue,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'START • POINT A',
                        style: AppTextStyles.mono(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: c.distanceBlue,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        trip.startLocation,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  Formatters.odometer(trip.startOdometer),
                  style: AppTextStyles.mono(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: c.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
        for (var i = 0; i < items.length; i++)
          _TripTimelineRow(
            isFirst: false,
            isLast: !showProjectedEnd && i == items.length - 1,
            dotColor: _dotColorFor(items[i], c),
            child: _TripItemTile(
              trip: trip,
              item: items[i],
              stopNumber: _locationOrdinal(items, i),
              isClosingReturn: items[i].id == closingReturnItemId,
              linkedFuel: _findFuelLog(items[i].fuelLogId),
              linkedService: _findServiceLog(items[i].serviceLogId),
              showActions: showItemActions,
              onEdit: onEditItem != null ? () => onEditItem!(items[i]) : null,
              onDelete:
                  onDeleteItem != null ? () => onDeleteItem!(items[i]) : null,
            ),
          ),
        if (showProjectedEnd)
          _TripTimelineRow(
            isFirst: false,
            isLast: true,
            dotColor: c.distanceBlue,
            child: _ProjectedReturnStopTile(trip: trip),
          ),
      ],
    );
  }

  int _locationOrdinal(List<TripItem> items, int idx) {
    var count = 0;
    for (var i = 0; i <= idx; i++) {
      if (items[i].isLocation) count++;
    }
    return count;
  }

  Color _dotColorFor(TripItem item, AppSemanticColors c) {
    switch (item.itemType) {
      case TripItemType.location:
        return c.distanceBlue;
      case TripItemType.fuel:
        return c.accentPrimary;
      case TripItemType.service:
        return c.costAmber;
      case TripItemType.expense:
        return c.mileageGreen;
    }
  }
}

class _TripTimelineRow extends StatelessWidget {
  final bool isFirst;
  final bool isLast;
  final Color dotColor;
  final Widget child;

  const _TripTimelineRow({
    required this.isFirst,
    required this.isLast,
    required this.dotColor,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 16,
            child: Column(
              children: [
                SizedBox(
                  height: 15,
                  child: isFirst
                      ? null
                      : VerticalDivider(
                          width: 1,
                          thickness: 1,
                          color: c.subtleBorder,
                        ),
                ),
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: c.canvasBg, width: 1.5),
                  ),
                ),
                Expanded(
                  child: isLast
                      ? const SizedBox.shrink()
                      : VerticalDivider(
                          width: 1,
                          thickness: 1,
                          color: c.subtleBorder,
                        ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProjectedReturnStopTile extends StatelessWidget {
  final Trip trip;

  const _ProjectedReturnStopTile({required this.trip});

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final cleanStart = trip.startLocation.trim();
    return Container(
      key: const Key('trip_projected_end_stop'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.surfaceCard,
        borderRadius: BorderRadius.circular(11),
        border: c.cardBoxBorder,
      ),
      child: Row(
        children: [
          Icon(
            PhosphorIconsRegular.flagCheckered,
            size: 16,
            color: c.distanceBlue,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'END • $cleanStart',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.mono(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: c.distanceBlue,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  cleanStart,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  trip.endOdometer != null
                      ? 'Returned to Point A'
                      : 'Auto return to Point A on close',
                  style: AppTextStyles.mono(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    color: c.textMuted,
                  ),
                ),
              ],
            ),
          ),
          if (trip.endOdometer != null) ...[
            const SizedBox(width: 8),
            Text(
              Formatters.odometer(trip.endOdometer!),
              style: AppTextStyles.mono(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: c.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TripItemTile extends StatelessWidget {
  final Trip trip;
  final TripItem item;
  final int stopNumber;
  final bool isClosingReturn;
  final FuelLog? linkedFuel;
  final ServiceLog? linkedService;
  final bool showActions;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const _TripItemTile({
    required this.trip,
    required this.item,
    required this.stopNumber,
    this.isClosingReturn = false,
    this.linkedFuel,
    this.linkedService,
    required this.showActions,
    this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;

    final IconData icon;
    final Color tint;
    final String badgeText;
    final String? subtitle;
    final String? amountText;
    final String? amountTag;

    switch (item.itemType) {
      case TripItemType.location:
        icon = isClosingReturn
            ? PhosphorIconsRegular.flagCheckered
            : PhosphorIconsRegular.mapPin;
        tint = c.distanceBlue;
        final isReturn = item.title.trim().toLowerCase() ==
            trip.startLocation.trim().toLowerCase();
        badgeText = isClosingReturn
            ? 'END • ${trip.startLocation.trim()}'
            : (isReturn ? 'RETURN STOP' : 'STOP #$stopNumber');
        subtitle = isReturn ? 'Returned to Point A' : null;
        amountText = (isClosingReturn && trip.endOdometer != null)
            ? Formatters.odometer(trip.endOdometer!)
            : null;
        amountTag = null;
        break;
      case TripItemType.fuel:
        icon = PhosphorIconsRegular.gasPump;
        tint = c.accentPrimary;
        badgeText = 'FUEL LOG';
        final f = linkedFuel;
        if (f != null) {
          final mil = (!f.isPartial && f.calculatedMileage > 0)
              ? ' • ${Formatters.mileage(f.calculatedMileage)}'
              : (f.isPartial ? ' • Partial' : ' • Open tank');
          subtitle =
              '${Formatters.compactDate(f.date)} • ODO ${Formatters.odometer(f.fromOdometer)}$mil';
          amountText = formatTripCurrency(f.fuelCost, decimals: true);
        } else {
          subtitle = 'Linked fill-up';
          amountText = formatTripCurrency(item.amount, decimals: true);
        }
        amountTag = 'PUMP REF';
        break;
      case TripItemType.service:
        icon = PhosphorIconsRegular.wrench;
        tint = c.costAmber;
        badgeText = 'SERVICE LOG';
        final s = linkedService;
        subtitle = s != null
            ? '${s.serviceType} • ${Formatters.compactDate(s.serviceDate)} • ${Formatters.odometer(s.odometer)}'
            : 'Linked service';
        amountText = formatTripCurrency(
          s?.totalCost ?? item.amount,
          decimals: true,
        );
        amountTag = null;
        break;
      case TripItemType.expense:
        final cat =
            TripItem.normalizeExpenseCategory(item.expenseCategory) ?? 'Other';
        icon = tripExpenseCategoryIcon(cat);
        tint = c.mileageGreen;
        badgeText = cat.toUpperCase();
        subtitle = null;
        amountText = formatTripCurrency(item.amount, decimals: true);
        amountTag = null;
        break;
    }

    final canEdit = showActions && (item.isLocation || item.isExpense);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.surfaceCard,
        borderRadius: BorderRadius.circular(11),
        border: c.cardBoxBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15.5, color: tint),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  badgeText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.mono(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: tint,
                  ),
                ),
              ),
              if (amountText != null) ...[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      amountText,
                      style: AppTextStyles.mono(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: item.isFuel ? c.textSecondary : c.textPrimary,
                      ),
                    ),
                    if (amountTag != null)
                      Text(
                        amountTag,
                        style: AppTextStyles.mono(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w600,
                          color: c.textMuted,
                        ),
                      ),
                  ],
                ),
              ],
              if (canEdit && onEdit != null) ...[
                const SizedBox(width: 2),
                IconButton(
                  tooltip: 'Edit item',
                  onPressed: onEdit,
                  visualDensity: VisualDensity.compact,
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 44, minHeight: 44),
                  icon: Icon(
                    PhosphorIconsRegular.pencilSimple,
                    size: 16,
                    color: c.textSecondary,
                  ),
                ),
              ],
              if (showActions && onDelete != null) ...[
                IconButton(
                  tooltip: item.isFuel || item.isService
                      ? 'Unlink from trip'
                      : 'Delete item',
                  onPressed: onDelete,
                  visualDensity: VisualDensity.compact,
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 44, minHeight: 44),
                  icon: Icon(
                    PhosphorIconsRegular.trashSimple,
                    size: 16,
                    color: c.accentPrimary,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 3),
          Text(
            item.title,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: c.textPrimary,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 3),
            Text(
              subtitle,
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

/// Modal sheet for adding or editing a sequential location stop on [trip].
Future<void> showAddTripLocationSheet(
  BuildContext context,
  Trip trip, {
  TripItem? existing,
  ValueChanged<String>? onError,
}) async {
  final c = context.appColors;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: c.canvasBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _TripLocationModalSheet(
      parentContext: context,
      trip: trip,
      existing: existing,
      onError: onError,
    ),
  );
}

class _TripLocationModalSheet extends StatefulWidget {
  final BuildContext parentContext;
  final Trip trip;
  final TripItem? existing;
  final ValueChanged<String>? onError;

  const _TripLocationModalSheet({
    required this.parentContext,
    required this.trip,
    this.existing,
    this.onError,
  });

  @override
  State<_TripLocationModalSheet> createState() =>
      _TripLocationModalSheetState();
}

class _TripLocationModalSheetState extends State<_TripLocationModalSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _locCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _locCtrl = TextEditingController(text: widget.existing?.title ?? '');
  }

  @override
  void dispose() {
    _locCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final startLoc = widget.trip.startLocation.trim();
    final alreadyEndedAtStart = widget.trip.locationItems.isNotEmpty &&
        widget.trip.locationItems.last.title.trim().toLowerCase() ==
            startLoc.toLowerCase();
    final chipMaxW = (MediaQuery.sizeOf(context).width - 116).clamp(160.0, 320.0);

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 18 + bottomInset),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: c.subtleBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Text(
                  widget.existing == null ? 'Add Location Stop' : 'Edit Location',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const Key('trip_location_name_input'),
                  controller: _locCtrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Location Name *',
                    hintText: 'e.g. Mysuru, Wayanad',
                    prefixIcon: Icon(PhosphorIconsRegular.mapPin, size: 18),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Enter a location name'
                      : null,
                ),
                if (startLoc.isNotEmpty && widget.existing == null) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ActionChip(
                        key: const Key('return_to_start_chip'),
                        avatar: Icon(
                          PhosphorIconsRegular.arrowCounterClockwise,
                          size: 15,
                          color: c.distanceBlue,
                        ),
                        label: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: chipMaxW),
                          child: Text(
                            widget.trip.isRoundTrip && !alreadyEndedAtStart
                                ? 'Return to $startLoc • Round Trip'
                                : 'Return to $startLoc',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                        backgroundColor: c.surfaceElevated,
                        side: BorderSide(
                          color: widget.trip.isRoundTrip
                              ? c.distanceBlue
                              : c.subtleBorder,
                          width: 1,
                        ),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          _locCtrl.text = startLoc;
                          _locCtrl.selection = TextSelection.collapsed(
                            offset: startLoc.length,
                          );
                          setState(() {});
                        },
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  key: const Key('save_trip_location_btn'),
                  onPressed: _saving
                      ? null
                      : () async {
                          if (!_formKey.currentState!.validate()) return;
                          setState(() => _saving = true);
                          HapticFeedback.lightImpact();

                          final garage = context.read<GarageProvider>();
                          final cleanLoc = _locCtrl.text.trim();
                          final bool ok;
                          if (widget.existing == null) {
                            ok = await garage.addTripLocation(
                              tripId: widget.trip.id,
                              locationName: cleanLoc,
                            );
                          } else {
                            ok = await garage.updateTripItem(
                              widget.trip.id,
                              widget.existing!.id,
                              {'title': cleanLoc},
                            );
                          }

                          if (mounted) {
                            Navigator.pop(context);
                          }
                          if (widget.parentContext.mounted) {
                            if (ok) {
                              showCustomSnackBar(
                                widget.parentContext,
                                widget.existing == null
                                    ? 'Stop "$cleanLoc" added!'
                                    : 'Location updated!',
                              );
                            } else {
                              final err = garage.lastTripError ??
                                  'Failed to save location.';
                              widget.onError?.call(err);
                              showCustomSnackBar(
                                widget.parentContext,
                                err,
                                isError: true,
                              );
                            }
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: c.accentPrimary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: Icon(
                    _saving
                        ? PhosphorIconsRegular.clock
                        : PhosphorIconsBold.check,
                    size: 17,
                    color: Colors.white,
                  ),
                  label: Text(
                    _saving
                        ? 'Saving...'
                        : (widget.existing == null
                            ? 'Add Stop'
                            : 'Update Stop'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Modal picker sheet linking one of active vehicle's [FuelLog]s with 1-trip exclusivity.
Future<void> showLinkFuelToTripSheet(
  BuildContext context,
  Trip trip, {
  ValueChanged<String>? onError,
}) async {
  final c = context.appColors;
  var linkingId = '';
  String? modalError;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: c.canvasBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetCtx) {
      return StatefulBuilder(
        builder: (modalCtx, setModalState) {
          final garage = modalCtx.watch<GarageProvider>();
          final logs = garage.fuelLogs;
          final maxH = MediaQuery.sizeOf(modalCtx).height * 0.78;

          return ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxH),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: c.subtleBorder,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Text(
                      'Link Fuel Fill-Up',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Each fuel log can be linked to at most 1 trip.',
                      style: TextStyle(fontSize: 12, color: c.textSecondary),
                    ),
                    if (modalError != null) ...[
                      const SizedBox(height: 10),
                      _TripErrorBanner(
                        message: modalError!,
                        onDismiss: () => setModalState(() => modalError = null),
                      ),
                    ],
                    const SizedBox(height: 12),
                    if (logs.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        child: Column(
                          children: [
                            Icon(
                              PhosphorIconsRegular.gasPump,
                              size: 32,
                              color: c.textMuted,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'No fuel logs recorded for ${garage.activeVehicleName} yet.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: logs.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (_, idx) {
                            final log = logs[idx];
                            final linkedTripName =
                                garage.tripNameForFuelLog(log.id);
                            final isLinked = garage.isFuelLogLinked(log.id);
                            final isBusy = linkingId == log.id;

                            return _LogPickerCard(
                              disabled: isLinked || linkingId.isNotEmpty,
                              badgeText: isLinked
                                  ? 'Linked to ${linkedTripName ?? 'another trip'}'
                                  : null,
                              leadingIcon: PhosphorIconsRegular.gasPump,
                              leadingTint: c.accentPrimary,
                              title:
                                  '#${log.runId} • ${log.fuelType} • ${Formatters.liters(log.litersToFill)}',
                              subtitle:
                                  '${Formatters.compactDate(log.date)} • ODO ${Formatters.odometer(log.fromOdometer)}${log.calculatedMileage > 0 ? ' • ${Formatters.mileage(log.calculatedMileage)}' : (log.isPartial ? ' • Partial' : '')}',
                              trailingValue: formatTripCurrency(
                                log.fuelCost,
                                decimals: true,
                              ),
                              isLoading: isBusy,
                              onTap: isLinked || linkingId.isNotEmpty
                                  ? null
                                  : () async {
                                      setModalState(() {
                                        linkingId = log.id;
                                        modalError = null;
                                      });
                                      HapticFeedback.selectionClick();
                                      final ok = await garage.addFuelLogToTrip(
                                        tripId: trip.id,
                                        fuelLog: log,
                                      );
                                      if (!modalCtx.mounted) return;
                                      if (ok) {
                                        Navigator.pop(modalCtx);
                                        if (context.mounted) {
                                          showCustomSnackBar(
                                            context,
                                            'Entry #${log.runId} linked to trip!',
                                          );
                                        }
                                      } else {
                                        final err = garage.lastTripError ??
                                            'Unable to link fuel log.';
                                        setModalState(() {
                                          linkingId = '';
                                          modalError = err;
                                        });
                                        onError?.call(err);
                                        if (context.mounted) {
                                          showCustomSnackBar(
                                            context,
                                            err,
                                            isError: true,
                                          );
                                        }
                                      }
                                    },
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

/// Modal picker sheet linking one of active vehicle's [ServiceLog]s with 1-trip exclusivity.
Future<void> showLinkServiceToTripSheet(
  BuildContext context,
  Trip trip, {
  ValueChanged<String>? onError,
}) async {
  final c = context.appColors;
  var linkingId = '';
  String? modalError;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: c.canvasBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetCtx) {
      return StatefulBuilder(
        builder: (modalCtx, setModalState) {
          final garage = modalCtx.watch<GarageProvider>();
          final logs = garage.serviceLogs;
          final maxH = MediaQuery.sizeOf(modalCtx).height * 0.78;

          return ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxH),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: c.subtleBorder,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Text(
                      'Link Service Record',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Each service log can be linked to at most 1 trip.',
                      style: TextStyle(fontSize: 12, color: c.textSecondary),
                    ),
                    if (modalError != null) ...[
                      const SizedBox(height: 10),
                      _TripErrorBanner(
                        message: modalError!,
                        onDismiss: () => setModalState(() => modalError = null),
                      ),
                    ],
                    const SizedBox(height: 12),
                    if (logs.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 28),
                        child: Column(
                          children: [
                            Icon(
                              PhosphorIconsRegular.wrench,
                              size: 32,
                              color: c.textMuted,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'No service records logged for ${garage.activeVehicleName} yet.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: logs.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (_, idx) {
                            final log = logs[idx];
                            final linkedTripName =
                                garage.tripNameForServiceLog(log.id);
                            final isLinked = garage.isServiceLogLinked(log.id);
                            final isBusy = linkingId == log.id;
                            final displayTitle = (log.serviceName != null &&
                                    log.serviceName!.trim().isNotEmpty)
                                ? '${log.serviceType} — ${log.serviceName!.trim()}'
                                : log.serviceType;

                            return _LogPickerCard(
                              disabled: isLinked || linkingId.isNotEmpty,
                              badgeText: isLinked
                                  ? 'Linked to ${linkedTripName ?? 'another trip'}'
                                  : null,
                              leadingIcon: PhosphorIconsRegular.wrench,
                              leadingTint: c.costAmber,
                              title: displayTitle,
                              subtitle:
                                  '${Formatters.compactDate(log.serviceDate)} • ODO ${Formatters.odometer(log.odometer)}',
                              trailingValue: formatTripCurrency(
                                log.totalCost,
                                decimals: true,
                              ),
                              isLoading: isBusy,
                              onTap: isLinked || linkingId.isNotEmpty
                                  ? null
                                  : () async {
                                      setModalState(() {
                                        linkingId = log.id;
                                        modalError = null;
                                      });
                                      HapticFeedback.selectionClick();
                                      final ok =
                                          await garage.addServiceLogToTrip(
                                        tripId: trip.id,
                                        serviceLog: log,
                                      );
                                      if (!modalCtx.mounted) return;
                                      if (ok) {
                                        Navigator.pop(modalCtx);
                                        if (context.mounted) {
                                          showCustomSnackBar(
                                            context,
                                            'Service record linked to trip!',
                                          );
                                        }
                                      } else {
                                        final err = garage.lastTripError ??
                                            'Unable to link service log.';
                                        setModalState(() {
                                          linkingId = '';
                                          modalError = err;
                                        });
                                        onError?.call(err);
                                        if (context.mounted) {
                                          showCustomSnackBar(
                                            context,
                                            err,
                                            isError: true,
                                          );
                                        }
                                      }
                                    },
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

class _LogPickerCard extends StatelessWidget {
  final bool disabled;
  final String? badgeText;
  final IconData leadingIcon;
  final Color leadingTint;
  final String title;
  final String subtitle;
  final String trailingValue;
  final bool isLoading;
  final VoidCallback? onTap;

  const _LogPickerCard({
    required this.disabled,
    this.badgeText,
    required this.leadingIcon,
    required this.leadingTint,
    required this.title,
    required this.subtitle,
    required this.trailingValue,
    required this.isLoading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Opacity(
      opacity: disabled ? 0.62 : 1.0,
      child: Material(
        color: disabled ? c.surfaceElevated : c.surfaceCard,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              border: c.cardBoxBorder,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(leadingIcon, size: 16, color: leadingTint),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (isLoading)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      Text(
                        trailingValue,
                        style: AppTextStyles.mono(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.mono(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    color: c.textMuted,
                  ),
                ),
                if (badgeText != null) ...[
                  const SizedBox(height: 7),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: c.costAmber.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: c.costAmber.withOpacity(0.45),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      badgeText!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: c.costAmber,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Modal sheet for adding or editing a categorized trip expense.
Future<void> showAddTripExpenseSheet(
  BuildContext context,
  Trip trip, {
  TripItem? existing,
  ValueChanged<String>? onError,
}) async {
  final c = context.appColors;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: c.canvasBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _TripExpenseModalSheet(
      parentContext: context,
      trip: trip,
      existing: existing,
      onError: onError,
    ),
  );
}

class _TripExpenseModalSheet extends StatefulWidget {
  final BuildContext parentContext;
  final Trip trip;
  final TripItem? existing;
  final ValueChanged<String>? onError;

  const _TripExpenseModalSheet({
    required this.parentContext,
    required this.trip,
    this.existing,
    this.onError,
  });

  @override
  State<_TripExpenseModalSheet> createState() =>
      _TripExpenseModalSheetState();
}

class _TripExpenseModalSheetState extends State<_TripExpenseModalSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _amountCtrl;
  late String _selectedCategory;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameCtrl = TextEditingController(text: existing?.title ?? '');
    _amountCtrl = TextEditingController(
      text: existing != null
          ? (existing.amount % 1 == 0
              ? existing.amount.toStringAsFixed(0)
              : existing.amount.toStringAsFixed(2))
          : '',
    );
    _selectedCategory =
        TripItem.normalizeExpenseCategory(existing?.expenseCategory) ??
            TripItem.expenseCategories.first;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 18 + bottomInset),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: c.subtleBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Text(
                  widget.existing == null ? 'Add Trip Expense' : 'Edit Expense',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'CATEGORY',
                  style: AppTextStyles.sectionHeader(c),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: TripItem.expenseCategories.map((cat) {
                    final selected = _selectedCategory == cat;
                    return ChoiceChip(
                      avatar: Icon(
                        tripExpenseCategoryIcon(cat),
                        size: 14,
                        color: selected ? Colors.white : c.textSecondary,
                      ),
                      label: Text(
                        cat,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected ? Colors.white : c.textPrimary,
                        ),
                      ),
                      selected: selected,
                      selectedColor: c.accentPrimary,
                      backgroundColor: c.surfaceElevated,
                      side: BorderSide(
                        color: selected ? c.accentPrimary : c.subtleBorder,
                        width: 1,
                      ),
                      showCheckmark: false,
                      onSelected: (_) {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedCategory = cat);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const Key('trip_expense_name_input'),
                  controller: _nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Expense Name *',
                    hintText: 'e.g. NICE Road Toll, Highway Lunch',
                    prefixIcon: Icon(PhosphorIconsRegular.receipt, size: 18),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Expense name is required'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('trip_expense_amount_input'),
                  controller: _amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'^\d*\.?\d*'),
                    ),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Price (₹) *',
                    hintText: 'e.g. 240',
                    prefixIcon: Icon(PhosphorIconsRegular.coins, size: 18),
                  ),
                  validator: (v) {
                    final amt = double.tryParse((v ?? '').trim());
                    if (amt == null || amt <= 0) {
                      return 'Enter a valid amount';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  key: const Key('save_trip_expense_btn'),
                  onPressed: _saving
                      ? null
                      : () async {
                          if (!_formKey.currentState!.validate()) return;
                          setState(() => _saving = true);
                          HapticFeedback.lightImpact();

                          final garage = context.read<GarageProvider>();
                          final cleanName = _nameCtrl.text.trim();
                          final price = double.parse(_amountCtrl.text.trim());
                          final bool ok;
                          if (widget.existing == null) {
                            ok = await garage.addTripExpense(
                              tripId: widget.trip.id,
                              expenseName: cleanName,
                              expenseCategory: _selectedCategory,
                              amount: price,
                            );
                          } else {
                            ok = await garage.updateTripItem(
                              widget.trip.id,
                              widget.existing!.id,
                              {
                                'title': cleanName,
                                'expense_category': _selectedCategory,
                                'amount': double.parse(
                                  price.toStringAsFixed(2),
                                ),
                              },
                            );
                          }

                          if (mounted) {
                            Navigator.pop(context);
                          }
                          if (widget.parentContext.mounted) {
                            if (ok) {
                              showCustomSnackBar(
                                widget.parentContext,
                                widget.existing == null
                                    ? 'Expense added!'
                                    : 'Expense updated!',
                              );
                            } else {
                              final err = garage.lastTripError ??
                                  'Failed to save expense.';
                              widget.onError?.call(err);
                              showCustomSnackBar(
                                widget.parentContext,
                                err,
                                isError: true,
                              );
                            }
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: c.accentPrimary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: Icon(
                    _saving
                        ? PhosphorIconsRegular.clock
                        : PhosphorIconsBold.check,
                    size: 17,
                    color: Colors.white,
                  ),
                  label: Text(
                    _saving
                        ? 'Saving...'
                        : (widget.existing == null
                            ? 'Add Expense'
                            : 'Update Expense'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Modal sheet to close [trip] (or update End Odometer / Override Used Fuel Cost).
Future<bool> showCloseTripSheet(
  BuildContext context,
  Trip trip, {
  bool isEditingClosed = false,
}) async {
  final c = context.appColors;
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: c.canvasBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _CloseTripModalSheet(
      parentContext: context,
      trip: trip,
      isEditingClosed: isEditingClosed,
    ),
  );
  return result ?? false;
}

class _CloseTripModalSheet extends StatefulWidget {
  final BuildContext parentContext;
  final Trip trip;
  final bool isEditingClosed;

  const _CloseTripModalSheet({
    required this.parentContext,
    required this.trip,
    required this.isEditingClosed,
  });

  @override
  State<_CloseTripModalSheet> createState() => _CloseTripModalSheetState();
}

class _CloseTripModalSheetState extends State<_CloseTripModalSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _endOdoCtrl;
  late final TextEditingController _overrideCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final garage = widget.parentContext.read<GarageProvider>();
    final latest = latestVehicleOdometer(garage);
    final seedEnd = widget.trip.endOdometer ??
        (latest >= widget.trip.startOdometer ? latest : null);
    _endOdoCtrl = TextEditingController(
      text: seedEnd != null ? _formatOdoSeed(seedEnd) : '',
    );
    _overrideCtrl = TextEditingController(
      text: widget.trip.usedFuelCostOverride != null
          ? (widget.trip.usedFuelCostOverride! % 1 == 0
              ? widget.trip.usedFuelCostOverride!.toStringAsFixed(0)
              : widget.trip.usedFuelCostOverride!.toStringAsFixed(2))
          : '',
    );
  }

  @override
  void dispose() {
    _endOdoCtrl.dispose();
    _overrideCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final garage = context.read<GarageProvider>();
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final parsedEnd = double.tryParse(_endOdoCtrl.text.trim());
    final validEnd =
        (parsedEnd != null && parsedEnd >= widget.trip.startOdometer)
            ? parsedEnd
            : null;
    final rawOverride = _overrideCtrl.text.trim();
    final parsedOverride =
        rawOverride.isEmpty ? null : double.tryParse(rawOverride);

    final preview = TripCostCalculator.calculate(
      trip: widget.trip,
      vehicleFuelLogs: garage.fuelLogs,
      vehicleServiceLogs: garage.serviceLogs,
      vehicleSummary: garage.summary,
      endOdometerOverride: validEnd,
      usedFuelCostOverride: (parsedOverride != null && parsedOverride >= 0)
          ? parsedOverride
          : null,
      clearUsedFuelCostOverride: rawOverride.isEmpty,
    );

    final (String badgeLabel, Color badgeColor, String helperText) =
        switch (preview.fuelCostSource) {
      TripFuelCostSource.manualOverride => (
          'MANUAL OVERRIDE',
          c.distanceBlue,
          'Using custom used-fuel override amount',
        ),
      TripFuelCostSource.closedRunExact => (
          'EXACT RUN OVERLAP',
          c.mileageGreen,
          'Derived from closed fuel cycle (${preview.appliedCostPerKm != null ? '₹${preview.appliedCostPerKm!.toStringAsFixed(2)}/km' : 'exact'}) — unused tank remainder excluded',
        ),
      TripFuelCostSource.openRunEstimated => (
          'ESTIMATED • OPEN TANK',
          c.costAmber,
          'Estimated using open fill rate — auto-updates when next full tank closes',
        ),
      TripFuelCostSource.vehicleSummaryEstimated => (
          'ESTIMATED • AVG RATE',
          c.costAmber,
          'No closed fuel run linked yet — using vehicle average fuel cost/km',
        ),
      TripFuelCostSource.none => (
          validEnd == null ? 'ENTER END ODO' : 'ZERO DISTANCE',
          c.textSecondary,
          validEnd == null
              ? 'Enter end odometer (>= ${Formatters.odometer(widget.trip.startOdometer)}) to calculate used fuel'
              : '0 km covered between start and end odometer',
        ),
    };

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 18 + bottomInset),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: c.subtleBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Text(
                  widget.isEditingClosed
                      ? 'Update Trip Settlement'
                      : 'End & Close Trip',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${widget.trip.tripName} • Start ${Formatters.odometer(widget.trip.startOdometer)}',
                  style: AppTextStyles.mono(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: c.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const Key('close_trip_end_odo_input'),
                  controller: _endOdoCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'^\d*\.?\d*'),
                    ),
                  ],
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'End Odometer (km) *',
                    hintText:
                        'Must be >= ${_formatOdoSeed(widget.trip.startOdometer)}',
                    prefixIcon: const Icon(PhosphorIconsRegular.gauge, size: 18),
                  ),
                  validator: (v) {
                    final end = double.tryParse((v ?? '').trim());
                    if (end == null) {
                      return 'Enter end odometer';
                    }
                    if (end < widget.trip.startOdometer) {
                      return 'Must be >= ${Formatters.odometer(widget.trip.startOdometer)}';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('close_trip_fuel_override_input'),
                  controller: _overrideCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'^\d*\.?\d*'),
                    ),
                  ],
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Override Used Fuel Cost (Optional)',
                    hintText: 'Leave blank to use auto-calculated fuel',
                    prefixIcon: const Icon(
                      PhosphorIconsRegular.gasPump,
                      size: 18,
                    ),
                    suffixIcon: rawOverride.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear override',
                            constraints: const BoxConstraints(
                              minWidth: 44,
                              minHeight: 44,
                            ),
                            onPressed: () {
                              _overrideCtrl.clear();
                              setState(() {});
                            },
                            icon: Icon(
                              PhosphorIconsRegular.x,
                              size: 16,
                              color: c.textSecondary,
                            ),
                          )
                        : null,
                  ),
                  validator: (v) {
                    final raw = (v ?? '').trim();
                    if (raw.isEmpty) return null;
                    final val = double.tryParse(raw);
                    if (val == null || val < 0) {
                      return 'Enter a non-negative amount';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.surfaceCard,
                    borderRadius: BorderRadius.circular(12),
                    border: c.cardBoxBorder,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: badgeColor.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: badgeColor.withOpacity(0.45),
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                badgeLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.mono(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  color: badgeColor,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            validEnd != null
                                ? Formatters.km(
                                    preview.tripDistanceKm,
                                    forceDecimal: false,
                                  )
                                : '-- km',
                            style: AppTextStyles.mono(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: c.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        helperText,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: c.textSecondary,
                          height: 1.35,
                        ),
                      ),
                      Divider(height: 16, color: c.subtleBorder),
                      _ClosePreviewRow(
                        label: 'Used Fuel',
                        value: formatTripCurrency(
                          preview.effectiveUsedFuelCost,
                          decimals: true,
                        ),
                        valueColor:
                            preview.isEstimated ? c.costAmber : c.textPrimary,
                      ),
                      _ClosePreviewRow(
                        label: 'Service + Expenses',
                        value: formatTripCurrency(
                          preview.serviceCost + preview.expensesCost,
                          decimals: true,
                        ),
                        valueColor: c.textPrimary,
                      ),
                      Divider(height: 12, color: c.subtleBorder),
                      _ClosePreviewRow(
                        label: 'Total Trip Cost',
                        value: formatTripCurrency(
                          preview.totalTripCost,
                          decimals: true,
                        ),
                        valueColor: c.textPrimary,
                        bold: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  key: const Key('confirm_close_trip_btn'),
                  onPressed: _saving
                      ? null
                      : () async {
                          if (!_formKey.currentState!.validate()) return;
                          setState(() => _saving = true);
                          HapticFeedback.lightImpact();

                          final endOdo = double.parse(_endOdoCtrl.text.trim());
                          final overrideStr = _overrideCtrl.text.trim();
                          final overrideVal = overrideStr.isEmpty
                              ? null
                              : double.parse(overrideStr);

                          final bool ok;
                          if (widget.isEditingClosed) {
                            ok = await garage.updateTripDetails(
                              widget.trip.id,
                              endOdometer: endOdo,
                              usedFuelCostOverride: overrideVal,
                              clearUsedFuelCostOverride: overrideStr.isEmpty,
                            );
                          } else {
                            ok = await garage.closeTrip(
                              widget.trip.id,
                              endOdometer: endOdo,
                              usedFuelCostOverride: overrideVal,
                              clearUsedFuelCostOverride: overrideStr.isEmpty,
                            );
                          }

                          if (mounted) {
                            Navigator.pop(context, ok);
                          }
                          if (widget.parentContext.mounted) {
                            if (ok) {
                              showCustomSnackBar(
                                widget.parentContext,
                                widget.isEditingClosed
                                    ? 'Trip settlement updated!'
                                    : 'Trip closed • Total ${formatTripCurrency(preview.totalTripCost, decimals: true)}',
                              );
                            } else {
                              showCustomSnackBar(
                                widget.parentContext,
                                garage.lastTripError ??
                                    'Failed to save trip settlement.',
                                isError: true,
                              );
                            }
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: c.accentPrimary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: Icon(
                    _saving
                        ? PhosphorIconsRegular.clock
                        : PhosphorIconsRegular.flagCheckered,
                    size: 17,
                    color: Colors.white,
                  ),
                  label: Text(
                    _saving
                        ? 'Saving...'
                        : (widget.isEditingClosed
                            ? 'Save Changes'
                            : 'Confirm & Close Trip'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ClosePreviewRow extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;
  final bool bold;

  const _ClosePreviewRow({
    required this.label,
    required this.value,
    required this.valueColor,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: bold ? 13.5 : 12.5,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                color: bold ? c.textPrimary : c.textSecondary,
              ),
            ),
          ),
          Text(
            value,
            style: AppTextStyles.mono(
              fontSize: bold ? 15 : 12.5,
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// Modal sheet for editing trip header details (`tripName`, `startLocation`, `startOdometer`, `startedAt`, `isRoundTrip`).
Future<void> showEditTripDetailsSheet(BuildContext context, Trip trip) async {
  final c = context.appColors;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: c.canvasBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _EditTripDetailsModalSheet(
      parentContext: context,
      trip: trip,
    ),
  );
}

class _EditTripDetailsModalSheet extends StatefulWidget {
  final BuildContext parentContext;
  final Trip trip;

  const _EditTripDetailsModalSheet({
    required this.parentContext,
    required this.trip,
  });

  @override
  State<_EditTripDetailsModalSheet> createState() =>
      _EditTripDetailsModalSheetState();
}

class _EditTripDetailsModalSheetState
    extends State<_EditTripDetailsModalSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _startLocCtrl;
  late final TextEditingController _startOdoCtrl;
  late final TextEditingController _dateCtrl;
  late bool _roundTrip;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.trip.tripName);
    _startLocCtrl = TextEditingController(text: widget.trip.startLocation);
    _startOdoCtrl =
        TextEditingController(text: _formatOdoSeed(widget.trip.startOdometer));
    _dateCtrl = TextEditingController(
      text: DateFormat('yyyy-MM-dd').format(widget.trip.startedAt.toLocal()),
    );
    _roundTrip = widget.trip.isRoundTrip;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _startLocCtrl.dispose();
    _startOdoCtrl.dispose();
    _dateCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 28 + bottomInset),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: c.subtleBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Text(
                  'Edit Trip Info',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _nameCtrl,
                  scrollPadding: const EdgeInsets.only(bottom: 120),
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Trip Name *',
                    prefixIcon: Icon(PhosphorIconsRegular.path, size: 18),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Trip name is required'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _startLocCtrl,
                  scrollPadding: const EdgeInsets.only(bottom: 120),
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Start Location (Point A) *',
                    prefixIcon: Icon(PhosphorIconsRegular.mapPin, size: 18),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Start location is required'
                      : null,
                ),
                const SizedBox(height: 12),
                ResponsiveTwoFieldRow(
                  gap: 10,
                  left: TextFormField(
                    controller: _startOdoCtrl,
                    scrollPadding: const EdgeInsets.only(bottom: 120),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                        RegExp(r'^\d*\.?\d*'),
                      ),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Start Odometer (km) *',
                      prefixIcon: Icon(PhosphorIconsRegular.gauge, size: 18),
                    ),
                    validator: (v) {
                      final odo = double.tryParse((v ?? '').trim());
                      if (odo == null || odo < 0) {
                        return 'Enter a valid odometer';
                      }
                      if (widget.trip.endOdometer != null &&
                          odo > widget.trip.endOdometer!) {
                        return 'Must be <= End ODO (${Formatters.odometer(widget.trip.endOdometer!)})';
                      }
                      return null;
                    },
                  ),
                  right: CompactDateField(
                    key: const Key('edit_trip_date_field'),
                    controller: _dateCtrl,
                    labelText: 'Trip Date *',
                    useStandardFieldStyle: true,
                    onTap: () => _pickTripDateIntoController(
                      context,
                      _dateCtrl,
                      onPicked: () {
                        if (mounted) setState(() {});
                      },
                    ),
                    validator: (v) =>
                        DateTime.tryParse((v ?? '').trim()) == null
                            ? 'Select trip date'
                            : null,
                  ),
                ),
                const SizedBox(height: 12),
                _RoundTripSwitchRow(
                  switchKey: const Key('edit_trip_round_trip_switch'),
                  value: _roundTrip,
                  subtitle: 'Auto-adds return stop to Point A',
                  onChanged: (v) => setState(() => _roundTrip = v),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: _saving
                        ? null
                        : () async {
                            if (!_formKey.currentState!.validate()) return;
                            setState(() => _saving = true);
                            final garage = context.read<GarageProvider>();
                            final nextStartedAt = _resolveTripStartedAt(
                              _dateCtrl.text,
                              existingLocal: widget.trip.startedAt.toLocal(),
                            );
                            final ok = await garage.updateTripDetails(
                              widget.trip.id,
                              tripName: _nameCtrl.text.trim(),
                              startLocation: _startLocCtrl.text.trim(),
                              startOdometer:
                                  double.parse(_startOdoCtrl.text.trim()),
                              isRoundTrip: _roundTrip,
                              startedAt: nextStartedAt,
                            );
                            if (mounted) Navigator.pop(context);
                            if (widget.parentContext.mounted) {
                              showCustomSnackBar(
                                widget.parentContext,
                                ok
                                    ? 'Trip updated!'
                                    : (garage.lastTripError ??
                                        'Failed to update trip.'),
                                isError: !ok,
                              );
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: c.accentPrimary,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(
                      PhosphorIconsBold.check,
                      size: 17,
                      color: Colors.white,
                    ),
                    label: Text(
                      _saving ? 'Saving...' : 'Save Changes',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared modal bottom sheet to configure equal cost split (`÷ N`) across
/// Whole Trip Cost or Selected Items (`Used Fuel`, `Service`, and Expenses).
Future<bool> showTripSplitSheet(BuildContext context, Trip trip) async {
  final c = context.appColors;
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: c.canvasBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _TripSplitModalSheet(
      parentContext: context,
      trip: trip,
    ),
  );
  return result ?? false;
}

class _TripSplitModalSheet extends StatefulWidget {
  final BuildContext parentContext;
  final Trip trip;

  const _TripSplitModalSheet({
    required this.parentContext,
    required this.trip,
  });

  @override
  State<_TripSplitModalSheet> createState() => _TripSplitModalSheetState();
}

class _TripSplitModalSheetState extends State<_TripSplitModalSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _peopleCtrl;
  late String _splitMode;
  late int _peopleCount;
  late bool _includeFuel;
  late bool _includeService;
  late Set<String> _selectedExpenseIds;
  bool _saving = false;
  bool _copied = false;

  @override
  void initState() {
    super.initState();
    final t = widget.trip;
    _splitMode = t.isSplitEnabled
        ? Trip.normalizeSplitMode(t.splitMode)
        : Trip.splitModeWhole;
    _peopleCount = Trip.clampSplitCount(t.splitCount);
    _peopleCtrl = TextEditingController(text: '$_peopleCount');
    _includeFuel = t.splitIncludeFuel;
    _includeService = t.serviceItems.isEmpty ? false : t.splitIncludeService;
    _selectedExpenseIds = {
      for (final item in t.expenseItems)
        if (item.isSplit) item.id,
    };
  }

  @override
  void dispose() {
    _peopleCtrl.dispose();
    super.dispose();
  }

  void _setQuickPeople(int count) {
    HapticFeedback.selectionClick();
    final safe = Trip.clampSplitCount(count);
    setState(() {
      _peopleCount = safe;
      _peopleCtrl.value = TextEditingValue(
        text: '$safe',
        selection: TextSelection.collapsed(offset: '$safe'.length),
      );
      _copied = false;
    });
  }

  Future<void> _saveSplit(
    GarageProvider garage,
    Trip currentTrip, {
    required String targetMode,
    required bool hasFuelRow,
    required bool hasServiceRow,
  }) async {
    if (targetMode != Trip.splitModeNone && !_formKey.currentState!.validate()) {
      return;
    }
    setState(() => _saving = true);
    HapticFeedback.lightImpact();

    final parsedCount = int.tryParse(_peopleCtrl.text.trim()) ?? _peopleCount;
    final safeCount = Trip.clampSplitCount(parsedCount);
    final ok = await garage.updateTripSplit(
      currentTrip.id,
      splitMode: targetMode,
      splitCount: safeCount,
      splitIncludeFuel: hasFuelRow && _includeFuel,
      splitIncludeService: hasServiceRow && _includeService,
      splitItemIds:
          targetMode == Trip.splitModeSelected ? _selectedExpenseIds : null,
    );

    if (mounted) {
      Navigator.pop(context, ok);
    }
    if (widget.parentContext.mounted) {
      if (ok) {
        final msg = targetMode == Trip.splitModeNone
            ? 'Trip split turned off.'
            : 'Split saved (÷$safeCount)';
        showCustomSnackBar(widget.parentContext, msg);
      } else {
        showCustomSnackBar(
          widget.parentContext,
          garage.lastTripError ?? 'Failed to save split settings.',
          isError: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final garage = context.watch<GarageProvider>();
    final currentTrip = garage.tripById(widget.trip.id) ?? widget.trip;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final parsedTyped = int.tryParse(_peopleCtrl.text.trim());
    final effectiveCount = (parsedTyped != null && parsedTyped >= 2 && parsedTyped <= 99)
        ? parsedTyped
        : _peopleCount;

    final previewItems = currentTrip.items.map((item) {
      if (!item.isExpense) return item;
      return item.copyWith(isSplit: _selectedExpenseIds.contains(item.id));
    }).toList();
    final previewTrip = currentTrip.copyWith(
      splitMode: _splitMode,
      splitCount: effectiveCount,
      splitIncludeFuel: _includeFuel,
      splitIncludeService: _includeService,
      items: previewItems,
    );
    final preview = TripCostCalculator.calculate(
      trip: previewTrip,
      vehicleFuelLogs: garage.fuelLogs,
      vehicleServiceLogs: garage.serviceLogs,
      vehicleSummary: garage.summary,
    );
    final hasFuelRow =
        currentTrip.fuelItems.isNotEmpty || preview.effectiveUsedFuelCost > 0;
    final hasServiceRow =
        currentTrip.serviceItems.isNotEmpty || preview.serviceCost > 0;

    final expenses = currentTrip.expenseItems;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 24 + bottomInset),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: c.subtleBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Icon(
                      PhosphorIconsRegular.usersThree,
                      size: 20,
                      color: c.distanceBlue,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Split Trip Cost',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Equal split across people for "${currentTrip.tripName}".',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: c.textSecondary),
                ),
                const SizedBox(height: 14),
                Text(
                  'PEOPLE COUNT (N)',
                  style: AppTextStyles.sectionHeader(c),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final n in [2, 3, 4]) ...[
                      Expanded(
                        child: _SplitSelectPill(
                          key: Key('split_count_chip_$n'),
                          label: '$n',
                          selected: effectiveCount == n,
                          onTap: () => _setQuickPeople(n),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        key: const Key('split_people_input'),
                        controller: _peopleCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(2),
                        ],
                        onChanged: (val) {
                          final parsed = int.tryParse(val.trim());
                          setState(() {
                            if (parsed != null && parsed >= 2 && parsed <= 99) {
                              _peopleCount = parsed;
                            }
                            _copied = false;
                          });
                        },
                        style: AppTextStyles.mono(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Custom',
                          hintText: '2–99',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 12,
                          ),
                        ),
                        validator: (v) {
                          final n = int.tryParse((v ?? '').trim());
                          if (n == null || n < 2 || n > 99) {
                            return 'Enter 2–99';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'WHAT TO SPLIT',
                  style: AppTextStyles.sectionHeader(c),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _SplitSelectPill(
                        key: const Key('split_mode_whole'),
                        label: 'Whole Trip Cost',
                        selected: _splitMode == Trip.splitModeWhole,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _splitMode = Trip.splitModeWhole;
                            _copied = false;
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _SplitSelectPill(
                        key: const Key('split_mode_selected'),
                        label: 'Select Items',
                        selected: _splitMode == Trip.splitModeSelected,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _splitMode = Trip.splitModeSelected;
                            _copied = false;
                          });
                        },
                      ),
                    ),
                  ],
                ),
                if (_splitMode == Trip.splitModeSelected) ...[
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                      color: c.surfaceCard,
                      borderRadius: BorderRadius.circular(12),
                      border: c.cardBoxBorder,
                    ),
                    child: Column(
                      children: [
                        if (hasFuelRow)
                          _SplitCheckboxRow(
                            key: const Key('split_include_fuel_checkbox'),
                            title: preview.isEstimated
                                ? 'Used Fuel (Est)'
                                : 'Used Fuel',
                            amountText: formatTripCurrency(
                              preview.effectiveUsedFuelCost,
                              decimals: true,
                            ),
                            value: _includeFuel,
                            onChanged: (v) => setState(() {
                              _includeFuel = v;
                              _copied = false;
                            }),
                          ),
                        if (hasServiceRow) ...[
                          if (hasFuelRow) Divider(height: 1, color: c.subtleBorder),
                          _SplitCheckboxRow(
                            key: const Key('split_include_service_checkbox'),
                            title: 'Service',
                            amountText: formatTripCurrency(
                              preview.serviceCost,
                              decimals: true,
                            ),
                            value: _includeService,
                            onChanged: (v) => setState(() {
                              _includeService = v;
                              _copied = false;
                            }),
                          ),
                        ],
                        for (int idx = 0; idx < expenses.length; idx++) ...[
                          if (hasFuelRow || hasServiceRow || idx > 0)
                            Divider(height: 1, color: c.subtleBorder),
                          _SplitCheckboxRow(
                            key: Key('split_expense_checkbox_${expenses[idx].id}'),
                            title: expenses[idx].title,
                            subtitle: TripItem.normalizeExpenseCategory(
                                  expenses[idx].expenseCategory,
                                ) ??
                                'Expense',
                            amountText: formatTripCurrency(
                              expenses[idx].amount,
                              decimals: true,
                            ),
                            value: _selectedExpenseIds.contains(expenses[idx].id),
                            onChanged: (v) {
                              setState(() {
                                if (v) {
                                  _selectedExpenseIds.add(expenses[idx].id);
                                } else {
                                  _selectedExpenseIds.remove(expenses[idx].id);
                                }
                                _copied = false;
                              });
                            },
                          ),
                        ],
                        if (!hasFuelRow && !hasServiceRow && expenses.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            child: Text(
                              'No fuel, service, or itemized expenses on this trip yet.',
                              style: TextStyle(
                                fontSize: 12,
                                color: c.textMuted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.surfaceCard,
                    borderRadius: BorderRadius.circular(12),
                    border: c.cardBoxBorder,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ClosePreviewRow(
                        label: 'Split Total',
                        value: formatTripCurrency(
                          preview.splitTotal,
                          decimals: true,
                        ),
                        valueColor: c.textPrimary,
                      ),
                      _ClosePreviewRow(
                        label: 'Per Person Share (÷ $effectiveCount)',
                        value: formatTripCurrency(
                          preview.perPersonShare,
                          decimals: true,
                        ),
                        valueColor: c.distanceBlue,
                        bold: true,
                      ),
                      _ClosePreviewRow(
                        label: 'Your Unsplit Cost',
                        value: formatTripCurrency(
                          preview.yourUnsplitCost,
                          decimals: true,
                        ),
                        valueColor: preview.yourUnsplitCost > 0
                            ? c.textPrimary
                            : c.textSecondary,
                      ),
                      Divider(height: 16, color: c.subtleBorder),
                      SizedBox(
                        height: 44,
                        child: OutlinedButton.icon(
                          key: const Key('copy_split_summary_btn'),
                          onPressed: () async {
                            final text = buildTripSplitSummaryText(
                              previewTrip,
                              preview,
                            );
                            await Clipboard.setData(ClipboardData(text: text));
                            HapticFeedback.selectionClick();
                            if (mounted) {
                              setState(() => _copied = true);
                              showCustomSnackBar(
                                context,
                                'Split summary copied!',
                              );
                            }
                          },
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: c.subtleBorder, width: 1),
                          ),
                          icon: Icon(
                            _copied
                                ? PhosphorIconsBold.check
                                : PhosphorIconsRegular.copy,
                            size: 16,
                            color: _copied ? c.mileageGreen : c.textPrimary,
                          ),
                          label: Text(
                            _copied
                                ? 'Copied Split Summary'
                                : 'Copy Split Summary',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _copied ? c.mileageGreen : c.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    key: const Key('save_trip_split_btn'),
                    onPressed: _saving
                        ? null
                        : () => _saveSplit(
                              garage,
                              currentTrip,
                              targetMode: _splitMode,
                              hasFuelRow: hasFuelRow,
                              hasServiceRow: hasServiceRow,
                            ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: c.accentPrimary,
                      foregroundColor: Colors.white,
                    ),
                    icon: Icon(
                      _saving
                          ? PhosphorIconsRegular.clock
                          : PhosphorIconsBold.check,
                      size: 17,
                      color: Colors.white,
                    ),
                    label: Text(
                      _saving ? 'Saving...' : 'Save Split',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 44,
                  child: OutlinedButton(
                    key: const Key('trip_split_turn_off_btn'),
                    onPressed: _saving
                        ? null
                        : () => _saveSplit(
                              garage,
                              currentTrip,
                              targetMode: Trip.splitModeNone,
                              hasFuelRow: hasFuelRow,
                              hasServiceRow: hasServiceRow,
                            ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: currentTrip.isSplitEnabled
                            ? c.accentPrimary.withValues(alpha: 0.5)
                            : c.subtleBorder,
                        width: 1,
                      ),
                    ),
                    child: Text(
                      'Turn Off Split',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: currentTrip.isSplitEnabled
                            ? c.accentPrimary
                            : c.textSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SplitSelectPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SplitSelectPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Material(
      color: selected
          ? c.accentPrimary.withValues(alpha: 0.16)
          : c.surfaceElevated,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? c.accentPrimary : c.subtleBorder,
              width: 1,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected ? c.textPrimary : c.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SplitCheckboxRow extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String amountText;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SplitCheckboxRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.amountText,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onChanged(!value);
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              Checkbox(
                value: value,
                activeColor: c.accentPrimary,
                checkColor: Colors.white,
                onChanged: (v) {
                  HapticFeedback.selectionClick();
                  onChanged(v ?? false);
                },
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: c.textMuted,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                amountText,
                style: AppTextStyles.mono(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
  }
}

/// Confirmation dialog to delete a single [TripItem] from [trip].
Future<bool> confirmDeleteTripItem(
  BuildContext context,
  Trip trip,
  TripItem item,
) async {
  final c = context.appColors;
  final isLink = item.isFuel || item.isService;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: c.surfaceCard,
      title: Text(
        isLink ? 'Unlink from Trip?' : 'Delete Trip Item?',
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      content: Text(
        isLink
            ? 'Unlink "${item.title}" from "${trip.tripName}"? Your underlying log record will stay intact.'
            : 'Remove "${item.title}" from "${trip.tripName}"?',
        style: TextStyle(fontSize: 13, color: c.textSecondary),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: ElevatedButton.styleFrom(
            backgroundColor: c.accentPrimary,
            foregroundColor: Colors.white,
          ),
          child: Text(isLink ? 'Unlink' : 'Delete'),
        ),
      ],
    ),
  );

  if (ok != true || !context.mounted) return false;
  final garage = context.read<GarageProvider>();
  final deleted = await garage.deleteTripItem(trip.id, item.id);
  if (context.mounted) {
    showCustomSnackBar(
      context,
      deleted
          ? (isLink ? 'Log unlinked from trip.' : 'Item removed from trip.')
          : (garage.lastTripError ?? 'Failed to remove trip item.'),
      isError: !deleted,
    );
  }
  return deleted;
}

/// Confirmation dialog to permanently delete [trip].
Future<bool> confirmDeleteTrip(BuildContext context, Trip trip) async {
  final c = context.appColors;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: c.surfaceCard,
      title: Row(
        children: [
          Icon(
            PhosphorIconsRegular.trashSimple,
            color: c.accentPrimary,
            size: 20,
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Delete Trip?',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      content: Text(
        'Delete "${trip.tripName}" (${trip.items.length} items)? Linked fuel & service logs are kept safely in Marks.',
        style: TextStyle(fontSize: 13, color: c.textSecondary),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: ElevatedButton.styleFrom(
            backgroundColor: c.accentPrimary,
            foregroundColor: Colors.white,
          ),
          child: const Text('Delete'),
        ),
      ],
    ),
  );

  if (ok != true || !context.mounted) return false;
  final garage = context.read<GarageProvider>();
  final deleted = await garage.deleteTrip(trip.id);
  if (context.mounted) {
    showCustomSnackBar(
      context,
      deleted
          ? 'Trip "${trip.tripName}" deleted.'
          : (garage.lastTripError ?? 'Failed to delete trip.'),
      isError: !deleted,
    );
  }
  return deleted;
}
