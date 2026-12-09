import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import '../../models/trip.dart';
import '../../providers/garage_provider.dart';
import '../../services/trip_cost_calculator.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/custom_snackbar.dart';
import '../upload/trips_upload_body.dart';

/// Compact Cockpit timeline card for a [Trip] displayed in `Marks -> All` & `Trips`.
class TripTimelineCard extends StatelessWidget {
  final Trip trip;
  final TripCostBreakdown breakdown;
  final VoidCallback onTap;

  const TripTimelineCard({
    super.key,
    required this.trip,
    required this.breakdown,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final hasEndOdo =
        trip.endOdometer != null && trip.endOdometer! >= trip.startOdometer;
    final distanceText = !hasEndOdo
        ? 'OPEN'
        : (breakdown.tripDistanceKm <= 0
            ? '0 km'
            : Formatters.km(breakdown.tripDistanceKm, forceDecimal: false));

    final fuelCount = trip.fuelItems.length;
    final svcCount = trip.serviceItems.length;
    final expCount = trip.expenseItems.length;
    final compactDate = Formatters.compactDate(
      trip.startedAt.toLocal().toIso8601String(),
    );

    return Material(
      color: c.surfaceCard,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: c.cardBoxBorder,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  TripStatusPill(isOpen: trip.isOpen),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      trip.isRoundTrip
                          ? '$compactDate • Round'
                          : compactDate,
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
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 94),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        distanceText,
                        style: AppTextStyles.mono(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: trip.isOpen && !hasEndOdo
                              ? c.mileageGreen
                              : c.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                trip.tripName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Icon(
                    PhosphorIconsRegular.path,
                    size: 13,
                    color: c.distanceBlue,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      trip.routeLabel.isEmpty
                          ? trip.startLocation
                          : trip.routeLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              Divider(height: 12, color: c.subtleBorder),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: (fuelCount == 0 && svcCount == 0 && expCount == 0)
                        ? Text(
                            'ODO ${Formatters.odometer(trip.startOdometer).toUpperCase()}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.mono(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                              color: c.textMuted,
                            ),
                          )
                        : Wrap(
                            spacing: 5,
                            runSpacing: 4,
                            children: [
                              if (fuelCount > 0)
                                _TripCountChip(
                                  label: 'Fuel $fuelCount',
                                  tint: c.accentPrimary,
                                ),
                              if (svcCount > 0)
                                _TripCountChip(
                                  label: 'Svc $svcCount',
                                  tint: c.costAmber,
                                ),
                              if (expCount > 0)
                                _TripCountChip(
                                  label: 'Exp $expCount',
                                  tint: c.mileageGreen,
                                ),
                            ],
                          ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatTripCurrency(
                          breakdown.totalTripCost,
                          decimals: true,
                        ),
                        style: AppTextStyles.mono(
                          fontSize: 13.5,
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
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TripCountChip extends StatelessWidget {
  final String label;
  final Color tint;

  const _TripCountChip({
    required this.label,
    required this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2.5),
      decoration: BoxDecoration(
        color: c.surfaceElevated,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: tint.withOpacity(0.38), width: 0.9),
      ),
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        style: AppTextStyles.mono(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: c.textSecondary,
        ),
      ),
    );
  }
}

/// Interactive detail, edit, reopen, append, close, and delete sheet for a [Trip].
class TripDetailSheet extends StatefulWidget {
  final String tripId;

  const TripDetailSheet({super.key, required this.tripId});

  static Future<void> show(BuildContext context, Trip trip) {
    final c = context.appColors;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: c.canvasBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => TripDetailSheet(tripId: trip.id),
    );
  }

  @override
  State<TripDetailSheet> createState() => _TripDetailSheetState();
}

class _TripDetailSheetState extends State<TripDetailSheet> {
  bool _isReopening = false;
  String? _inlineError;

  Future<void> _handleReopen(GarageProvider garage, Trip trip) async {
    setState(() {
      _isReopening = true;
      _inlineError = null;
    });
    HapticFeedback.selectionClick();
    final ok = await garage.reopenTrip(trip.id);
    if (!mounted) return;
    setState(() => _isReopening = false);
    if (ok) {
      showCustomSnackBar(context, 'Trip "${trip.tripName}" reopened.');
    } else {
      final err = garage.lastTripError ?? 'Failed to reopen trip.';
      setState(() => _inlineError = err);
      showCustomSnackBar(context, err, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final garage = context.watch<GarageProvider>();
    final trip = garage.tripById(widget.tripId);

    if (trip == null) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Trip no longer available',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      );
    }

    final breakdown = garage.tripCostBreakdown(trip);
    final maxH = MediaQuery.sizeOf(context).height * 0.92;
    final startStr = Formatters.shortDate(
      trip.startedAt.toLocal().toIso8601String(),
    );
    final endOdoStr = trip.endOdometer != null
        ? ' → ${Formatters.odometer(trip.endOdometer!)}'
        : ' → Open';

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxH),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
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
              Row(
                children: [
                  TripStatusPill(isOpen: trip.isOpen),
                  if (trip.isRoundTrip) ...[
                    const SizedBox(width: 6),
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
                        style: AppTextStyles.mono(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: c.distanceBlue,
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  IconButton(
                    tooltip: 'Edit trip details',
                    onPressed: () => showEditTripDetailsSheet(context, trip),
                    visualDensity: VisualDensity.compact,
                    constraints:
                        const BoxConstraints(minWidth: 34, minHeight: 34),
                    icon: Icon(
                      PhosphorIconsRegular.pencilSimple,
                      size: 18,
                      color: c.textSecondary,
                    ),
                  ),
                  IconButton(
                    key: const Key('trip_detail_delete_btn'),
                    tooltip: 'Delete trip',
                    onPressed: () async {
                      final deleted = await confirmDeleteTrip(context, trip);
                      if (deleted && context.mounted) {
                        Navigator.pop(context);
                      }
                    },
                    visualDensity: VisualDensity.compact,
                    constraints:
                        const BoxConstraints(minWidth: 34, minHeight: 34),
                    icon: Icon(
                      PhosphorIconsRegular.trashSimple,
                      size: 18,
                      color: c.accentPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                trip.tripName,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(
                    PhosphorIconsRegular.path,
                    size: 14.5,
                    color: c.distanceBlue,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      trip.routeLabel.isEmpty
                          ? trip.startLocation
                          : trip.routeLabel,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '$startStr • ODO ${Formatters.odometer(trip.startOdometer)}$endOdoStr',
                style: AppTextStyles.mono(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: c.textMuted,
                ),
              ),
              if (_inlineError != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: c.accentPrimary.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.accentPrimary.withOpacity(0.5)),
                  ),
                  child: Text(
                    _inlineError!,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                ),
              ],
              if (breakdown.isEstimated || breakdown.isManualOverride) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: (breakdown.isManualOverride
                            ? c.distanceBlue
                            : c.costAmber)
                        .withOpacity(0.10),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: (breakdown.isManualOverride
                              ? c.distanceBlue
                              : c.costAmber)
                          .withOpacity(0.45),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        breakdown.isManualOverride
                            ? PhosphorIconsRegular.info
                            : PhosphorIconsRegular.warningCircle,
                        size: 15,
                        color: breakdown.isManualOverride
                            ? c.distanceBlue
                            : c.costAmber,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          breakdown.isManualOverride
                              ? 'Manual used-fuel cost override is active.'
                              : 'Estimated fuel cost — auto-updates once the linked open fuel tank closes.',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TripCostSummaryGrid(trip: trip, breakdown: breakdown),
              const SizedBox(height: 12),
              if (trip.isOpen)
                SizedBox(
                  height: 44,
                  child: ElevatedButton.icon(
                    key: const Key('trip_detail_close_btn'),
                    onPressed: () => showCloseTripSheet(context, trip),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: c.accentPrimary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: const StadiumBorder(),
                    ),
                    icon: const Icon(
                      PhosphorIconsRegular.flagCheckered,
                      size: 17,
                      color: Colors.white,
                    ),
                    label: const Text(
                      'End & Close Trip',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('trip_detail_reopen_btn'),
                        onPressed: _isReopening
                            ? null
                            : () => _handleReopen(garage, trip),
                        icon: Icon(
                          PhosphorIconsRegular.arrowCounterClockwise,
                          size: 16,
                          color: c.textPrimary,
                        ),
                        label: Text(
                          _isReopening ? 'Reopening...' : 'Reopen Trip',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: c.textPrimary,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 12,
                          ),
                          side: BorderSide(color: c.subtleBorder),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('trip_detail_edit_settlement_btn'),
                        onPressed: () => showCloseTripSheet(
                          context,
                          trip,
                          isEditingClosed: true,
                        ),
                        icon: Icon(
                          PhosphorIconsRegular.gauge,
                          size: 16,
                          color: c.accentPrimary,
                        ),
                        label: Text(
                          'Edit Odo / Fuel',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: c.accentPrimary,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 12,
                          ),
                          side: BorderSide(
                            color: c.accentPrimary.withOpacity(0.55),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 16),
              Text(
                'APPEND ITEM',
                style: AppTextStyles.sectionHeader(c),
              ),
              const SizedBox(height: 8),
              TripAddActionsGrid(
                trip: trip,
                onError: (msg) {
                  if (mounted) setState(() => _inlineError = msg);
                },
              ),
              const SizedBox(height: 16),
              Text(
                'TRIP ITEMS (${trip.sortedItems.length + 1})',
                style: AppTextStyles.sectionHeader(c),
              ),
              const SizedBox(height: 8),
              TripTimelineSection(
                trip: trip,
                garage: garage,
                onEditItem: (item) {
                  if (item.isLocation) {
                    showAddTripLocationSheet(
                      context,
                      trip,
                      existing: item,
                      onError: (msg) {
                        if (mounted) setState(() => _inlineError = msg);
                      },
                    );
                  } else if (item.isExpense) {
                    showAddTripExpenseSheet(
                      context,
                      trip,
                      existing: item,
                      onError: (msg) {
                        if (mounted) setState(() => _inlineError = msg);
                      },
                    );
                  }
                },
                onDeleteItem: (item) =>
                    confirmDeleteTripItem(context, trip, item),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
