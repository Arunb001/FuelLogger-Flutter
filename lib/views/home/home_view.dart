import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import '../../config/env.dart';
import '../../models/fuel_card.dart';
import '../../models/fuel_log.dart';
import '../../models/service_log.dart';
import '../../models/telemetry_summary.dart';
import '../../models/trip.dart';
import '../../providers/auth_provider.dart';
import '../../providers/garage_provider.dart';
import '../../services/cache_service.dart';
import '../../services/notification_service.dart';
import '../../services/telemetry_engine.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/metric_tile.dart';
import '../../widgets/tadren_refresh_indicator.dart';
import '../../widgets/user_avatar_widget.dart';
import '../../widgets/vehicle_appbar_title.dart';
import '../notifications/notifications_view.dart';
import '../settings/settings_view.dart';
import '../upload/upload_view.dart';
import '../utilities/fuel_cards_view.dart';

class HomeView extends StatelessWidget {
  final void Function(int tabIndex)? onSwitchTab;
  final VoidCallback? onOpenFuelLogs;
  final VoidCallback? onOpenServiceLogs;
  final VoidCallback? onLogTap;
  final VoidCallback? onOpenNotifications;

  const HomeView({
    super.key,
    this.onSwitchTab,
    this.onOpenFuelLogs,
    this.onOpenServiceLogs,
    this.onLogTap,
    this.onOpenNotifications,
  });

  (String, String?, Color) _serviceDueMeta(
    ServiceSummary s,
    bool noServiceLogs,
    AppSemanticColors c,
  ) {
    final remKm = s.remainingKm;
    final remDays = s.remainingDays;

    if (s.isOverdue) {
      final parts = <String>[];
      if (remKm != null && remKm <= 0) {
        parts.add('${remKm.abs().round()} km past');
      }
      if (remDays != null && remDays < 0) {
        parts.add('${remDays.abs()}d past');
      }
      return (
        'Overdue',
        parts.isNotEmpty ? parts.join(' | ') : 'Service required',
        c.accentPrimary,
      );
    }

    if (remKm != null && remDays != null) {
      final dayLabel = remDays == 0 ? 'Today' : '${remDays}d';
      return (
        '${Formatters.km(remKm.round())} | $dayLabel',
        null,
        s.isDueSoon ? c.costAmber : c.textPrimary,
      );
    }

    if (remKm != null) {
      return (
        Formatters.km(remKm.round()),
        null,
        s.isDueSoon ? c.costAmber : c.textPrimary,
      );
    }

    if (remDays != null) {
      return (
        remDays == 0 ? 'Due today' : '${remDays}d',
        null,
        s.isDueSoon ? c.costAmber : c.textPrimary,
      );
    }

    if (s.nextDueKm != null ||
        (s.nextDueDate != null && s.nextDueDate!.isNotEmpty)) {
      return (
        s.nextDueKm != null
            ? Formatters.km(s.nextDueKm!)
            : Formatters.compactDate(s.nextDueDate!),
        null,
        c.textPrimary,
      );
    }

    return (
      '--',
      noServiceLogs ? 'No service logged' : 'No due target set',
      c.textMuted,
    );
  }

  void _openLogModal(BuildContext context, {bool initialIsService = false}) {
    if (!initialIsService && onLogTap != null) {
      onLogTap!();
      return;
    }
    final c = context.appColors;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: c.canvasBg,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: c.subtleBorder, width: 1),
      ),
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.93,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          child: UploadView(
            initialIsService: initialIsService,
            isModalSheet: true,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final garage = context.watch<GarageProvider>();
    final summary = garage.summary;
    final serviceSummary = garage.serviceSummary;
    final latestLog = garage.fuelLogs.isNotEmpty ? garage.fuelLogs.first : null;
    final latestService =
        garage.serviceLogs.isNotEmpty ? garage.serviceLogs.first : null;
    final latestTrip = garage.trips.isNotEmpty ? garage.trips.first : null;
    final primaryCard = garage.primaryFuelCard;

    final totalKmStr = Formatters.km(summary.totalDistance);
    final validCycles = garage.fuelLogs
        .where((l) => !l.isPartial && l.calculatedMileage > 0)
        .length;

    final String cardValue;
    final String cardSub;
    final Color cardValueColor;
    final Color cardIconColor;
    final Color cardProgressColor;
    double? cardProgress;
    if (primaryCard != null) {
      final bool isOverdrawn = primaryCard.remaining < 0;
      final bool isOverLimit = isOverdrawn ||
          (primaryCard.cardLimit > 0 &&
              primaryCard.limitUsed > primaryCard.cardLimit);
      cardValue = Formatters.signedCurrency(
        primaryCard.remaining,
        decimals: primaryCard.remaining % 1 != 0,
      );
      cardSub = isOverLimit
          ? 'OVER LIMIT • ${primaryCard.cardName}'
          : '${primaryCard.cardName} • of ${Formatters.currency(primaryCard.cardLimit)}';
      final isHealthy =
          !isOverLimit && primaryCard.balanceStatus == FuelCardStatus.healthy;
      cardValueColor = isOverLimit
          ? c.accentPrimary
          : (isHealthy ? c.textPrimary : primaryCard.balanceStatus.color(c));
      cardIconColor = isOverLimit
          ? c.accentPrimary
          : (isHealthy ? c.textMuted : primaryCard.balanceStatus.color(c));
      cardProgressColor = isOverLimit
          ? c.accentPrimary
          : (isHealthy ? c.accentPrimary : primaryCard.balanceStatus.color(c));
      cardProgress = primaryCard.cardLimit > 0
          ? (isOverLimit
              ? primaryCard.usagePercent
              : primaryCard.remainingPercent)
          : (isOverdrawn ? 1.0 : null);
    } else {
      cardValue = '--';
      cardSub = garage.fuelCards.isEmpty
          ? 'Add card in Utilities'
          : 'Set primary in Utilities';
      cardValueColor = c.textMuted;
      cardIconColor = c.textMuted;
      cardProgressColor = c.textMuted;
      cardProgress = null;
    }

    AuthProvider? auth;
    try {
      auth = context.watch<AuthProvider>();
    } on ProviderNotFoundException {
      auth = null;
    }

    final (svcValue, svcSub, svcColor) = _serviceDueMeta(
      serviceSummary,
      garage.serviceLogs.isEmpty,
      c,
    );

    final activeVehicle = garage.activeVehicle;
    final activeVehicleColor = activeVehicle != null
        ? AppTheme.resolveVehicleColor(
            activeVehicle.colorKey,
            fallback: c.accentPrimary,
          )
        : c.accentPrimary;

    final now = DateTime.now();
    final currentMonthAbbr = DateFormat('MMM').format(now).toUpperCase();
    double monthSpendTotal = 0.0;
    int monthFillCount = 0;
    for (final log in garage.fuelLogs) {
      final dt = DateTime.tryParse(log.date);
      if (dt != null && dt.year == now.year && dt.month == now.month) {
        monthSpendTotal += log.fuelCost;
        monthFillCount++;
      }
    }
    final String monthSpendValue;
    final String monthSpendSub;
    final Color monthSpendColor;
    if (garage.fuelLogs.isEmpty) {
      monthSpendValue = '--';
      monthSpendSub = 'NO FILL-UPS YET';
      monthSpendColor = c.textMuted;
    } else {
      monthSpendValue = Formatters.currency(monthSpendTotal);
      monthSpendSub =
          '$monthFillCount ${monthFillCount == 1 ? 'FILL' : 'FILLS'} • $currentMonthAbbr';
      monthSpendColor = monthFillCount > 0 ? c.textPrimary : c.textMuted;
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: Image.asset(
                'assets/logo.png',
                width: 24,
                height: 24,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  width: 24,
                  height: 24,
                  color: c.accentPrimary.withOpacity(0.14),
                  child: Icon(
                    PhosphorIconsRegular.gasPump,
                    color: c.accentPrimary,
                    size: 15,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 7),
            Text(
              'Tadren',
              maxLines: 1,
              style: TextStyle(
                fontFamily: AppTextStyles.displayFontFamily,
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: c.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
            if (AppConfig.isDev) ...[
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: c.costAmber.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: c.costAmber.withOpacity(0.4)),
                ),
                child: Text(
                  'DEV',
                  style: AppTextStyles.mono(
                    color: c.costAmber,
                    fontSize: 8.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
            const SizedBox(width: 6),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: _AppBarVehiclePill(
                    key: const Key('home_appbar_vehicle_pill'),
                    vehicleName: garage.activeVehicleName,
                    color: activeVehicleColor,
                    onTap: () {
                      final active = garage.activeVehicle;
                      if (active != null) {
                        VehicleAppBarTitle.showVehiclePickerSheet(
                          context,
                          garage: garage,
                          vehicles: garage.vehicles,
                          active: active,
                        );
                      }
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
        actions: [
          ValueListenableBuilder<int>(
            valueListenable: NotificationService.inboxVersion,
            builder: (context, _, __) {
              final unread = NotificationService.getUnreadCount();
              return IconButton(
                tooltip: 'Notifications',
                constraints: const BoxConstraints(minWidth: 40, minHeight: 44),
                icon: Badge(
                  isLabelVisible: unread > 0,
                  label: Text(unread > 9 ? '9+' : '$unread'),
                  backgroundColor: c.accentPrimary,
                  child: Icon(
                    unread > 0
                        ? PhosphorIconsRegular.bellRinging
                        : PhosphorIconsRegular.bell,
                    color: c.textSecondary,
                    size: 21,
                  ),
                ),
                onPressed: onOpenNotifications ??
                    () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const NotificationsView(),
                        ),
                      );
                    },
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.only(right: 6, left: 0),
            child: Center(
              child: Tooltip(
                message: 'Account & Settings',
                child: Material(
                  color: Colors.transparent,
                  shape: const CircleBorder(),
                  child: InkWell(
                    key: const Key('home_profile_avatar_btn'),
                    customBorder: const CircleBorder(),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const SettingsView()),
                      );
                    },
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Center(
                        child: UserAvatarWidget(
                          displayName: auth?.displayName ?? 'Guest Rider',
                          avatarUrl: auth?.avatarUrl,
                          isGuest: auth?.isGuest ?? true,
                          size: 32,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: TadrenRefreshIndicator(
        onRefresh: () => garage.loadGarage(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            0,
            4,
            0,
            100 + MediaQuery.viewPaddingOf(context).bottom,
          ),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (serviceSummary.needsBanner) ...[
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _ServiceDueAlertBanner(
                        summary: serviceSummary,
                        onTap: onOpenServiceLogs ?? () => onSwitchTab?.call(2),
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),

                  _HeroTelemetrySection(
                    logs: garage.fuelLogs,
                    summary: summary,
                    latestLog: latestLog,
                    curveColor: activeVehicleColor,
                    onTapChart: () => onSwitchTab?.call(1),
                    onLogTap: () => _openLogModal(context),
                  ),

                  const SizedBox(height: 26),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: MetricTile(
                                  minHeight: 102,
                                  label: 'Distance',
                                  value: totalKmStr,
                                  valueColor: c.textPrimary,
                                  icon: PhosphorIconsRegular.trendUp,
                                  iconColor: c.textMuted,
                                  subtitle: validCycles > 0
                                      ? '$validCycles ${validCycles == 1 ? "FULL CYCLE" : "FULL CYCLES"}'
                                      : '${garage.fuelLogs.length} FILL ENTRIES',
                                  onTap: () => onSwitchTab?.call(1),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: MetricTile(
                                  minHeight: 102,
                                  label: 'Card Balance',
                                  value: cardValue,
                                  subtitle: cardSub.toUpperCase(),
                                  valueColor: cardValueColor,
                                  iconColor: cardIconColor,
                                  icon: PhosphorIconsRegular.creditCard,
                                  progress: cardProgress,
                                  progressColor: cardProgressColor,
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => const FuelCardsView(),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: MetricTile(
                                  minHeight: 102,
                                  label: 'Service Due',
                                  value: svcValue,
                                  subtitle: (svcSub ??
                                          latestService?.serviceType ??
                                          (garage.serviceLogs.isEmpty
                                              ? 'No service logged'
                                              : 'No due target set'))
                                      .toUpperCase(),
                                  valueColor: svcColor,
                                  statusDotColor: (serviceSummary.isOverdue ||
                                          serviceSummary.isDueSoon)
                                      ? svcColor
                                      : null,
                                  icon: (serviceSummary.isOverdue ||
                                          serviceSummary.isDueSoon)
                                      ? null
                                      : PhosphorIconsRegular.wrench,
                                  iconColor: c.textMuted,
                                  onTap: onOpenServiceLogs ??
                                      () => onSwitchTab?.call(2),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: MetricTile(
                                  minHeight: 102,
                                  label: 'Month Spend',
                                  value: monthSpendValue,
                                  subtitle: monthSpendSub,
                                  valueColor: monthSpendColor,
                                  icon: PhosphorIconsRegular.currencyInr,
                                  iconColor: c.textMuted,
                                  onTap: onOpenFuelLogs ??
                                      () => onSwitchTab?.call(2),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),

                        _RecentActivityCard(
                          key: const Key('home_recent_activity_card'),
                          latestFuel: latestLog,
                          latestService: latestService,
                          latestTrip: latestTrip,
                          onViewAll: () => onSwitchTab?.call(2),
                          onLogFirst: () => _openLogModal(context),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AppBarVehiclePill extends StatelessWidget {
  final String vehicleName;
  final Color color;
  final VoidCallback onTap;

  const _AppBarVehiclePill({
    super.key,
    required this.vehicleName,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 36, maxWidth: 145),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: c.surfaceElevated,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color, width: 1.1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6.5,
                height: 6.5,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  vehicleName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                PhosphorIconsRegular.caretDown,
                size: 12,
                color: c.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroTelemetrySection extends StatelessWidget {
  final List<FuelLog> logs;
  final TelemetrySummary summary;
  final FuelLog? latestLog;
  final Color curveColor;
  final VoidCallback onTapChart;
  final VoidCallback onLogTap;

  const _HeroTelemetrySection({
    required this.logs,
    required this.summary,
    required this.latestLog,
    required this.curveColor,
    required this.onTapChart,
    required this.onLogTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final rawSorted = List<FuelLog>.from(logs);
    TelemetryEngine.sortAscending(rawSorted);
    final asc = rawSorted.any((l) => l.calculatedMileage > 0)
        ? rawSorted
        : TelemetryEngine.recalculateCycles(rawSorted);
    final valid = asc
        .where((l) => !l.isPartial && l.calculatedMileage > 0)
        .toList();
    final recent = valid.length > 10
        ? valid.sublist(valid.length - 10)
        : valid;

    final avgVal = summary.avgMileage;
    final heroValue = avgVal > 0 ? avgVal.toStringAsFixed(2) : '--';
    final lastMileage = valid.isNotEmpty
        ? valid.last.calculatedMileage.toStringAsFixed(2)
        : '--';
    final costPerKmVal = summary.totalDistance > 0
        ? (summary.totalFuelCost / summary.totalDistance)
        : 0.0;
    final costPerKm =
        costPerKmVal > 0 ? '₹${costPerKmVal.toStringAsFixed(2)}' : '--';
    final latestOdo = summary.latestOdometer > 0
        ? Formatters.odometer(summary.latestOdometer).toUpperCase()
        : '--';
    final headerText = recent.isNotEmpty
        ? 'AVG MILEAGE • ${recent.length} CYCLES'
        : 'AVG MILEAGE';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          headerText,
                          maxLines: 1,
                          softWrap: false,
                          style: AppTextStyles.sectionHeader(c),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: recent.length >= 2 ? onTapChart : null,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'ODO ',
                          style: AppTextStyles.mono(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: c.textMuted,
                          ),
                        ),
                        Text(
                          latestOdo,
                          style: AppTextStyles.mono(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              heroValue,
                              style: AppTextStyles.mono(
                                fontSize: 44,
                                fontWeight: FontWeight.w700,
                                color: avgVal > 0 ? c.textPrimary : c.textMuted,
                                letterSpacing: -1.8,
                                height: 1.0,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'km/L',
                          style: AppTextStyles.mono(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'LAST ',
                            style: AppTextStyles.mono(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: c.textMuted,
                            ),
                          ),
                          Text(
                            lastMileage,
                            style: AppTextStyles.mono(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: valid.isNotEmpty
                                  ? c.textPrimary
                                  : c.textMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'COST/KM ',
                            style: AppTextStyles.mono(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: c.textMuted,
                            ),
                          ),
                          Text(
                            costPerKm,
                            style: AppTextStyles.mono(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: costPerKmVal > 0
                                  ? c.textSecondary
                                  : c.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (recent.length >= 2)
          _BorderlessSparkline(
            recent: recent,
            avgLine: avgVal > 0 ? avgVal : recent.last.calculatedMileage,
            curveColor: curveColor,
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Material(
              color: c.surfaceCard,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onLogTap,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: c.cardBoxBorder,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        PhosphorIconsRegular.chartLineUp,
                        size: 17,
                        color: curveColor,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Log 2 full-tank cycles to plot efficiency curve',
                          style:
                              TextStyle(fontSize: 12.5, color: c.textSecondary),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Log',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: c.accentPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _BorderlessSparkline extends StatelessWidget {
  final List<FuelLog> recent;
  final double avgLine;
  final Color curveColor;

  const _BorderlessSparkline({
    required this.recent,
    required this.avgLine,
    required this.curveColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    double minY = recent.first.calculatedMileage;
    double maxY = recent.first.calculatedMileage;
    for (final r in recent) {
      minY = math.min(minY, r.calculatedMileage);
      maxY = math.max(maxY, r.calculatedMileage);
    }
    minY = math.min(minY, avgLine);
    maxY = math.max(maxY, avgLine);
    final padY = math.max(1.2, (maxY - minY) * 0.28);
    final chartMinY = math.max(0.0, minY - padY);
    final chartMaxY = maxY + padY;
    final range = math.max(0.01, chartMaxY - chartMinY);
    const double chartHeight = 76;
    final avgRatio = ((chartMaxY - avgLine) / range).clamp(0.15, 0.80);
    final avgLabelTop = (avgRatio * chartHeight + 3).clamp(0.0, chartHeight - 14);

    final spots = [
      for (int i = 0; i < recent.length; i++)
        FlSpot(i.toDouble(), recent[i].calculatedMileage),
    ];

    return SizedBox(
      height: chartHeight,
      child: Stack(
        children: [
          Positioned.fill(
            right: 8,
            child: LineChart(
              LineChartData(
                minY: chartMinY,
                maxY: chartMaxY,
                clipData: const FlClipData.none(),
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                titlesData: const FlTitlesData(
                  topTitles:
                      AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles:
                      AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles:
                      AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  bottomTitles:
                      AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                extraLinesData: ExtraLinesData(
                  horizontalLines: [
                    HorizontalLine(
                      y: avgLine,
                      color: c.textMuted.withOpacity(0.55),
                      strokeWidth: 1,
                      dashArray: [4, 4],
                    ),
                  ],
                ),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => c.surfaceElevated,
                    getTooltipItems: (touched) => touched.map((s) {
                      final idx = s.x.round().clamp(0, recent.length - 1);
                      final row = recent[idx];
                      return LineTooltipItem(
                        '#${row.runId} • ${row.calculatedMileage.toStringAsFixed(1)} km/L',
                        AppTextStyles.mono(
                          color: c.textPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      );
                    }).toList(),
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    curveSmoothness: 0.28,
                    color: curveColor,
                    barWidth: 2.2,
                    isStrokeCapRound: true,
                    dotData: FlDotData(
                      show: true,
                      checkToShowDot: (spot, bar) =>
                          spot.x == bar.spots.last.x,
                      getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                        radius: 4.0,
                        color: curveColor,
                        strokeWidth: 2,
                        strokeColor: c.canvasBg,
                      ),
                    ),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          curveColor.withOpacity(0.24),
                          curveColor.withOpacity(0.06),
                          curveColor.withOpacity(0.0),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 14,
            top: avgLabelTop,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: c.canvasBg.withOpacity(0.75),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(
                  'AVG ${avgLine.toStringAsFixed(1)}',
                  style: AppTextStyles.mono(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: c.textMuted,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentActivityCard extends StatelessWidget {
  final FuelLog? latestFuel;
  final ServiceLog? latestService;
  final Trip? latestTrip;
  final VoidCallback onViewAll;
  final VoidCallback onLogFirst;

  const _RecentActivityCard({
    super.key,
    required this.latestFuel,
    required this.latestService,
    required this.latestTrip,
    required this.onViewAll,
    required this.onLogFirst,
  });

  DateTime _parseDay(String raw) =>
      DateTime.tryParse(raw.trim()) ?? DateTime.fromMillisecondsSinceEpoch(0);

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;

    final candidates = <({
      DateTime date,
      String header,
      IconData icon,
      Color iconColor,
      String title,
      String details,
      String amount,
    })>[];

    if (latestFuel != null) {
      final log = latestFuel!;
      final fuelColor =
          AppTheme.hexToColor(CacheService.getFuelColorHex(log.fuelType));
      final title =
          (log.stationName != null && log.stationName!.trim().isNotEmpty)
              ? '${log.fuelType} • ${log.stationName!.trim()}'
              : '${log.fuelType} • ${log.isPartial ? 'Partial' : 'Full'}';
      final statusTag = log.calculatedMileage > 0
          ? '${log.calculatedMileage.toStringAsFixed(2)} KM/L'
          : (log.isPartial ? 'PARTIAL' : 'IN TANK');
      final details = [
        Formatters.odometer(log.fromOdometer).toUpperCase(),
        Formatters.compactDate(log.date).toUpperCase(),
        statusTag,
      ].join(' • ');
      candidates.add((
        date: _parseDay(log.date),
        header: 'LATEST FUEL (#${log.runId})',
        icon: PhosphorIconsRegular.gasPump,
        iconColor: fuelColor,
        title: title,
        details: details,
        amount: Formatters.currency(log.fuelCost),
      ));
    }

    if (latestService != null) {
      final svc = latestService!;
      final title = (svc.serviceName != null && svc.serviceName!.isNotEmpty)
          ? svc.serviceName!
          : svc.serviceType;
      final details = <String>[
        Formatters.odometer(svc.odometer).toUpperCase(),
        Formatters.compactDate(svc.serviceDate).toUpperCase(),
        if (svc.nextDueKm != null)
          'NEXT ${Formatters.odometer(svc.nextDueKm!).toUpperCase()}',
        if (svc.serviceCenter != null && svc.serviceCenter!.isNotEmpty)
          svc.serviceCenter!,
      ].join(' • ');
      candidates.add((
        date: _parseDay(svc.serviceDate),
        header: 'LATEST SERVICE',
        icon: PhosphorIconsRegular.wrench,
        iconColor: c.costAmber,
        title: title,
        details: details,
        amount: Formatters.currency(svc.totalCost),
      ));
    }

    if (latestTrip != null) {
      final trip = latestTrip!;
      final tripDate = DateFormat('yyyy-MM-dd').format(trip.startedAt.toLocal());
      final distText = trip.distanceKm > 0
          ? Formatters.km(trip.distanceKm)
          : (trip.isOpen ? 'OPEN' : '0 km');
      candidates.add((
        date: trip.startedAt.toLocal(),
        header: 'LATEST TRIP',
        icon: PhosphorIconsRegular.mapTrifold,
        iconColor: c.distanceBlue,
        title: trip.tripName,
        details: [
          Formatters.compactDate(tripDate).toUpperCase(),
          distText.toUpperCase(),
          '${trip.items.length} ${trip.items.length == 1 ? 'ITEM' : 'ITEMS'}',
        ].join(' • '),
        amount: Formatters.currency(trip.totalTripCost),
      ));
    }

    if (candidates.isEmpty) {
      return Container(
        constraints: const BoxConstraints(minHeight: 82),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: c.surfaceCard,
          borderRadius: BorderRadius.circular(12),
          border: c.cardBoxBorder,
        ),
        child: Row(
          children: [
            Icon(
              PhosphorIconsRegular.gasPump,
              color: c.accentPrimary,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'No activity recorded yet',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Log fuel, service, or trips to track telemetry.',
                    style: TextStyle(fontSize: 11.5, color: c.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: onLogFirst,
              style: ElevatedButton.styleFrom(
                backgroundColor: c.accentPrimary,
                foregroundColor: Colors.white,
                minimumSize: const Size(64, 44),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
              child: const Text(
                'Log',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );
    }

    candidates.sort((a, b) => b.date.compareTo(a.date));
    final latest = candidates.first;

    return Material(
      color: c.surfaceCard,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onViewAll,
        child: Container(
          constraints: const BoxConstraints(minHeight: 82),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: c.cardBoxBorder,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    latest.icon,
                    size: 13,
                    color: latest.iconColor,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          latest.header,
                          maxLines: 1,
                          softWrap: false,
                          style: AppTextStyles.sectionHeader(c),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'See all',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: c.accentPrimary,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    PhosphorIconsRegular.caretRight,
                    size: 13,
                    color: c.accentPrimary,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          latest.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          latest.details,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.mono(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            color: c.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    latest.amount,
                    style: AppTextStyles.mono(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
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

class _ServiceDueAlertBanner extends StatelessWidget {
  final ServiceSummary summary;
  final VoidCallback onTap;

  const _ServiceDueAlertBanner({
    required this.summary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final isOverdue = summary.isOverdue;
    final tint = isOverdue ? c.accentPrimary : c.costAmber;

    final details = <String>[];
    if (summary.remainingKm != null) {
      final rem = summary.remainingKm!;
      details.add(
        rem <= 0
            ? 'Overdue by ${rem.abs().round()} km'
            : '${rem.round()} km remaining',
      );
    }
    if (summary.remainingDays != null) {
      final d = summary.remainingDays!;
      details.add(
        d < 0
            ? 'Overdue by ${d.abs()} days'
            : (d == 0 ? 'Due today' : '$d days left'),
      );
    }

    return Material(
      color: tint.withOpacity(0.10),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: tint.withOpacity(0.55), width: 1),
          ),
          child: Row(
            children: [
              Icon(
                isOverdue
                    ? PhosphorIconsRegular.warningCircle
                    : PhosphorIconsRegular.wrench,
                color: tint,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isOverdue ? 'Service Overdue' : 'Service Due Soon',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: tint,
                      ),
                    ),
                    if (details.isNotEmpty) ...[
                      const SizedBox(height: 1),
                      Text(
                        details.join(' • '),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: c.textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(PhosphorIconsRegular.caretRight, color: tint, size: 17),
            ],
          ),
        ),
      ),
    );
  }
}
