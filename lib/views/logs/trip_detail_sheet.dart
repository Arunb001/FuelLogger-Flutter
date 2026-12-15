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
    final distanceLabel = !hasEndOdo
        ? 'Open'
        : (breakdown.tripDistanceKm <= 0
            ? '0 km'
            : Formatters.km(breakdown.tripDistanceKm, forceDecimal: false));

    final itemCount = trip.items.length;
    final itemsLabel = itemCount == 0
        ? 'No items'
        : '$itemCount ${itemCount == 1 ? 'item' : 'items'}';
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
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: c.cardBoxBorder,
          ),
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
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 112),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        formatTripCurrency(
                          breakdown.totalTripCost,
                          decimals: true,
                        ),
                        style: AppTextStyles.mono(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '$compactDate • $distanceLabel • $itemsLabel',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: c.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TripStatusPill(isOpen: trip.isOpen),
                  if (trip.isRoundTrip)
                    const _CompactTripBadge(label: 'ROUND'),
                  if (breakdown.isEstimated)
                    _CompactTripBadge(
                      label: 'EST',
                      tint: c.costAmber,
                    ),
                  if (breakdown.isSplitEnabled)
                    _TripSplitPill(
                      key: Key('trip_card_split_pill_${trip.id}'),
                      splitCount: breakdown.splitCount,
                      perPersonShare: breakdown.perPersonShare,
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

class _CompactTripBadge extends StatelessWidget {
  final String label;
  final Color? tint;

  const _CompactTripBadge({
    required this.label,
    this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final fg = tint ?? c.distanceBlue;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: fg.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: fg.withValues(alpha: 0.35), width: 1),
      ),
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        style: AppTextStyles.mono(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

class _TripSplitPill extends StatelessWidget {
  final int splitCount;
  final double perPersonShare;

  const _TripSplitPill({
    super.key,
    required this.splitCount,
    required this.perPersonShare,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final shareStr = formatTripCurrency(perPersonShare, decimals: true);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 260),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: c.distanceBlue.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: c.distanceBlue.withValues(alpha: 0.42),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              PhosphorIconsRegular.users,
              size: 11,
              color: c.distanceBlue,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'SPLIT ÷$splitCount • $shareStr/ea',
                  maxLines: 1,
                  softWrap: false,
                  style: AppTextStyles.mono(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: c.distanceBlue,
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
                style: TextButton.styleFrom(minimumSize: const Size(88, 44)),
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
    final cleanStart = trip.startLocation.trim();
    final locItems = trip.locationItems;
    final hasDestStop = locItems.any(
      (i) => i.title.trim().toLowerCase() != cleanStart.toLowerCase(),
    );
    final lastLocIsReturn = locItems.isNotEmpty &&
        locItems.last.title.trim().toLowerCase() == cleanStart.toLowerCase();
    final hasProjectedEnd = trip.isRoundTrip &&
        cleanStart.isNotEmpty &&
        hasDestStop &&
        !lastLocIsReturn;
    final timelineCount =
        trip.sortedItems.length + 1 + (hasProjectedEnd ? 1 : 0);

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
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        TripStatusPill(isOpen: trip.isOpen),
                        if (trip.isRoundTrip)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: c.distanceBlue.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'ROUND TRIP',
                              maxLines: 1,
                              softWrap: false,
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
                  const SizedBox(width: 8),
                  IconButton(
                    key: const Key('trip_detail_edit_btn'),
                    tooltip: 'Edit trip details',
                    onPressed: () => showEditTripDetailsSheet(context, trip),
                    constraints:
                        const BoxConstraints(minWidth: 44, minHeight: 44),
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
                    constraints:
                        const BoxConstraints(minWidth: 44, minHeight: 44),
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
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    PhosphorIconsRegular.calendar,
                    size: 14,
                    color: c.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Trip Date • $startStr',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.mono(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'ODO ${Formatters.odometer(trip.startOdometer)}$endOdoStr',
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
              _TripSplitSection(
                trip: trip,
                breakdown: breakdown,
                onOpenSplitSheet: () => showTripSplitSheet(context, trip),
                onCopySummary: () async {
                  final text = buildTripSplitSummaryText(trip, breakdown);
                  await Clipboard.setData(ClipboardData(text: text));
                  HapticFeedback.selectionClick();
                  if (!context.mounted) return;
                  showCustomSnackBar(context, 'Split summary copied!');
                },
              ),
              const SizedBox(height: 12),
              if (trip.isOpen)
                SizedBox(
                  height: 48,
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
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _isReopening ? 'Reopening...' : 'Reopen Trip',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 46),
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
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Edit Odo / Fuel',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: c.accentPrimary,
                            ),
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 46),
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
                'TRIP ITEMS ($timelineCount)',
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

class _TripSplitSection extends StatelessWidget {
  final Trip trip;
  final TripCostBreakdown breakdown;
  final VoidCallback onOpenSplitSheet;
  final VoidCallback onCopySummary;

  const _TripSplitSection({
    required this.trip,
    required this.breakdown,
    required this.onOpenSplitSheet,
    required this.onCopySummary,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    if (!breakdown.isSplitEnabled) {
      return SizedBox(
        height: 46,
        child: OutlinedButton.icon(
          key: const Key('trip_detail_split_btn'),
          onPressed: onOpenSplitSheet,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(double.infinity, 46),
            side: BorderSide(color: c.subtleBorder),
          ),
          icon: Icon(
            PhosphorIconsRegular.users,
            size: 17,
            color: c.distanceBlue,
          ),
          label: Text(
            'Split Trip Cost',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: c.textPrimary,
            ),
          ),
        ),
      );
    }

    final modeLabel = trip.isWholeSplit ? 'Whole Trip' : 'Selected Items';
    return Container(
      key: const Key('trip_detail_split_section'),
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
              Icon(
                PhosphorIconsRegular.users,
                size: 15,
                color: c.distanceBlue,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'SPLIT TRIP COST',
                    maxLines: 1,
                    style: AppTextStyles.sectionHeader(c),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 155),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: c.distanceBlue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '$modeLabel • ÷ ${trip.splitCount}',
                      maxLines: 1,
                      softWrap: false,
                      style: AppTextStyles.mono(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: c.distanceBlue,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _SplitBreakdownRow(
            label: 'Split Total',
            value: formatTripCurrency(breakdown.splitTotal, decimals: true),
            valueColor: c.textPrimary,
          ),
          _SplitBreakdownRow(
            label: 'Per Person Share (÷ ${trip.splitCount})',
            value: formatTripCurrency(breakdown.perPersonShare, decimals: true),
            valueColor: c.distanceBlue,
            bold: true,
          ),
          _SplitBreakdownRow(
            label: 'Your Unsplit Cost',
            value: formatTripCurrency(
              breakdown.yourUnsplitCost,
              decimals: true,
            ),
            valueColor: breakdown.yourUnsplitCost > 0
                ? c.textPrimary
                : c.textSecondary,
          ),
          if (breakdown.yourUnsplitCost > 0)
            _SplitBreakdownRow(
              label: 'Your Total Share',
              value: formatTripCurrency(
                breakdown.yourTotalShare,
                decimals: true,
              ),
              valueColor: c.textPrimary,
              bold: true,
            ),
          Divider(height: 16, color: c.subtleBorder),
          LayoutBuilder(
            builder: (context, constraints) {
              final splitBtn = OutlinedButton.icon(
                key: const Key('trip_detail_split_btn'),
                onPressed: onOpenSplitSheet,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 46),
                  side: BorderSide(color: c.subtleBorder),
                ),
                icon: Icon(
                  PhosphorIconsRegular.slidersHorizontal,
                  size: 16,
                  color: c.textPrimary,
                ),
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Split Trip Cost',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                  ),
                ),
              );

              final copyBtn = OutlinedButton.icon(
                key: const Key('trip_detail_copy_split_btn'),
                onPressed: onCopySummary,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 46),
                  side: BorderSide(
                    color: c.distanceBlue.withValues(alpha: 0.5),
                  ),
                ),
                icon: Icon(
                  PhosphorIconsRegular.copy,
                  size: 16,
                  color: c.distanceBlue,
                ),
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Copy Split Summary',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: c.distanceBlue,
                    ),
                  ),
                ),
              );

              if (constraints.maxWidth < 360) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: 46, child: splitBtn),
                    const SizedBox(height: 8),
                    SizedBox(height: 46, child: copyBtn),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: SizedBox(height: 46, child: splitBtn)),
                  const SizedBox(width: 8),
                  Expanded(child: SizedBox(height: 46, child: copyBtn)),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SplitBreakdownRow extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;
  final bool bold;

  const _SplitBreakdownRow({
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
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: bold ? 13 : 12.5,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                color: bold ? c.textPrimary : c.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 112),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                value,
                style: AppTextStyles.mono(
                  fontSize: bold ? 14 : 12.5,
                  fontWeight: FontWeight.w700,
                  color: valueColor,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
