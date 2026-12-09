import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import '../../models/fuel_card.dart';
import '../../models/vehicle.dart';
import '../../models/vehicle_insurance.dart';
import '../../models/vehicle_permit.dart';
import '../../models/driving_licence.dart';
import '../../providers/garage_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/tadren_refresh_indicator.dart';
import 'driving_licence_view.dart';
import 'fuel_cards_view.dart';
import 'insurance_view.dart';
import 'permits_view.dart';
import 'pollution_certificate_view.dart';
import 'reports_view.dart';
import 'road_tax_view.dart';
import 'vehicle_fc_view.dart';

/// Utilities Cockpit Glovebox Bay hub linking to [FuelCardsView],
/// [PollutionCertificateView], [InsuranceView], [VehicleFcView],
/// [RoadTaxView], [PermitsView], [DrivingLicenceView], and [ReportsView].
class UtilitiesView extends StatelessWidget {
  const UtilitiesView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final garage = context.watch<GarageProvider>();
    final cards = garage.fuelCards;
    final primaryCard = garage.primaryFuelCard;
    final vehicle = garage.activeVehicle;

    final String cardsStatus;
    final Color cardsBadgeColor;
    final Color cardsIconColor;
    if (cards.isEmpty) {
      cardsStatus = 'ADD CARD';
      cardsBadgeColor = c.textMuted;
      cardsIconColor = c.textMuted;
    } else if (primaryCard != null) {
      cardsStatus = '${cards.length} ${cards.length == 1 ? 'CARD' : 'CARDS'}';
      switch (primaryCard.balanceStatus) {
        case FuelCardStatus.healthy:
          cardsBadgeColor = c.textSecondary;
          cardsIconColor = c.textSecondary;
        case FuelCardStatus.low:
          cardsBadgeColor = c.costAmber;
          cardsIconColor = c.costAmber;
        case FuelCardStatus.critical:
          cardsBadgeColor = c.accentPrimary;
          cardsIconColor = c.accentPrimary;
      }
    } else {
      cardsStatus = '${cards.length} ${cards.length == 1 ? 'CARD' : 'CARDS'}';
      cardsBadgeColor = c.textSecondary;
      cardsIconColor = c.textSecondary;
    }

    final pucStatus = vehicle?.pucStatus() ?? PucStatus.notSet;
    final pucDays = vehicle?.pucRemainingDays();

    final (String pucStatusText, Color pucColor) = switch (pucStatus) {
      PucStatus.valid => ('${pucDays ?? 0}d OK', c.textSecondary),
      PucStatus.expiringSoon => (
          pucDays == 0 ? 'TODAY' : '${pucDays ?? 0}d SOON',
          c.costAmber,
        ),
      PucStatus.expired => ('EXP', c.accentPrimary),
      PucStatus.notSet => ('SET NOW', c.textMuted),
    };

    final policies = garage.insurances;
    final (String insStatusText, Color insColor) = _insuranceBadge(policies, c);

    final fcStatus = vehicle?.fcStatus() ?? FcStatus.notSet;
    final fcDays = vehicle?.fcRemainingDays();
    final (String fcStatusText, Color fcColor) = switch (fcStatus) {
      FcStatus.valid => ('${fcDays ?? 0}d OK', c.textSecondary),
      FcStatus.expiringSoon => (
          fcDays == 0 ? 'TODAY' : '${fcDays ?? 0}d SOON',
          c.costAmber,
        ),
      FcStatus.expired => ('EXP', c.accentPrimary),
      FcStatus.notSet => ('SET NOW', c.textMuted),
    };

    final rtStatus = vehicle?.roadTaxStatus() ?? RoadTaxStatus.notSet;
    final rtDays = vehicle?.roadTaxRemainingDays();
    final (String rtStatusText, Color rtColor) = switch (rtStatus) {
      RoadTaxStatus.valid => ('${rtDays ?? 0}d OK', c.textSecondary),
      RoadTaxStatus.expiringSoon => (
          rtDays == 0 ? 'TODAY' : '${rtDays ?? 0}d SOON',
          c.costAmber,
        ),
      RoadTaxStatus.expired => ('EXP', c.accentPrimary),
      RoadTaxStatus.notSet => ('SET NOW', c.textMuted),
    };

    final permits = garage.permits;
    final (String permitStatusText, Color permitColor) =
        _permitBadge(permits, c);

    final totalLogs = garage.fuelLogs.length + garage.serviceLogs.length;
    final reportsBadge = totalLogs == 0 ? 'READY' : '$totalLogs LOGS';
    final licences = garage.drivingLicences;
    final (String dlStatusText, Color dlColor) =
        _drivingLicenceBadge(licences, c);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Expanded(
              child: Text(
                'Utilities',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 132),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  'GLOVEBOX BAY',
                  maxLines: 1,
                  softWrap: false,
                  style: AppTextStyles.mono(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: c.textMuted,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      body: TadrenRefreshIndicator(
        onRefresh: () => garage.loadGarage(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            100 + MediaQuery.viewPaddingOf(context).bottom,
          ),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Matte-carbon Primary Fuel Card Gauge Strip
                  if (primaryCard != null) ...[
                    _MatteFuelCardGauge(
                      card: primaryCard,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const FuelCardsView(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                  ],

                  // 8-Row Hairline Divided Glovebox List
                  Container(
                    decoration: BoxDecoration(
                      color: c.surfaceCard,
                      borderRadius: BorderRadius.circular(12),
                      border: c.cardBoxBorder,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Column(
                        children: [
                          _GloveboxRow(
                            icon: PhosphorIconsRegular.creditCard,
                            iconColor: cardsIconColor,
                            title: 'Fuel Cards',
                            subtitle: 'Monthly limits & card resets',
                            badgeText: cardsStatus,
                            badgeColor: cardsBadgeColor,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const FuelCardsView(),
                                ),
                              );
                            },
                          ),
                          Divider(height: 1, color: c.subtleBorder),
                          _GloveboxRow(
                            icon: PhosphorIconsRegular.certificate,
                            iconColor: pucStatus == PucStatus.notSet
                                ? c.textMuted
                                : pucColor,
                            title: 'Pollution Certificate',
                            subtitle: 'PUC expiry & 6m renewal',
                            badgeText: pucStatusText,
                            badgeColor: pucColor,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const PollutionCertificateView(),
                                ),
                              );
                            },
                          ),
                          Divider(height: 1, color: c.subtleBorder),
                          _GloveboxRow(
                            icon: PhosphorIconsRegular.shieldCheck,
                            iconColor:
                                policies.isEmpty ? c.textMuted : insColor,
                            title: 'Insurance Policies',
                            subtitle: 'Multi-policy tracker',
                            badgeText: insStatusText,
                            badgeColor: insColor,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const InsuranceView(),
                                ),
                              );
                            },
                          ),
                          Divider(height: 1, color: c.subtleBorder),
                          _GloveboxRow(
                            icon: PhosphorIconsRegular.fileText,
                            iconColor: fcStatus == FcStatus.notSet
                                ? c.textMuted
                                : fcColor,
                            title: 'Vehicle FC',
                            subtitle: 'Fitness validity & alerts',
                            badgeText: fcStatusText,
                            badgeColor: fcColor,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const VehicleFcView(),
                                ),
                              );
                            },
                          ),
                          Divider(height: 1, color: c.subtleBorder),
                          _GloveboxRow(
                            icon: PhosphorIconsRegular.receipt,
                            iconColor: rtStatus == RoadTaxStatus.notSet
                                ? c.textMuted
                                : rtColor,
                            title: 'Road Tax (Commercial)',
                            subtitle: 'Commercial tax validity & alerts',
                            badgeText: rtStatusText,
                            badgeColor: rtColor,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const RoadTaxView(),
                                ),
                              );
                            },
                          ),
                          Divider(height: 1, color: c.subtleBorder),
                          _GloveboxRow(
                            icon: PhosphorIconsRegular.stamp,
                            iconColor:
                                permits.isEmpty ? c.textMuted : permitColor,
                            title: 'Permits (Commercial)',
                            subtitle: 'Route & short-term permits',
                            badgeText: permitStatusText,
                            badgeColor: permitColor,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const PermitsView(),
                                ),
                              );
                            },
                          ),
                          Divider(height: 1, color: c.subtleBorder),
                          _GloveboxRow(
                            icon: PhosphorIconsRegular.identificationCard,
                            iconColor:
                                licences.isEmpty ? c.textMuted : dlColor,
                            title: 'Driving Licence',
                            subtitle: 'Personal & driver licences',
                            badgeText: dlStatusText,
                            badgeColor: dlColor,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const DrivingLicenceView(),
                                ),
                              );
                            },
                          ),
                          Divider(height: 1, color: c.subtleBorder),
                          _GloveboxRow(
                            icon: PhosphorIconsRegular.export,
                            iconColor: c.accentPrimary,
                            title: 'Reports & Data Backup',
                            subtitle: 'PDF summary & CSV transfer',
                            badgeText: reportsBadge,
                            badgeColor: totalLogs == 0
                                ? c.textMuted
                                : c.textSecondary,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const ReportsView(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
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

  (String, Color) _insuranceBadge(
    List<VehicleInsurance> policies,
    AppSemanticColors c,
  ) {
    if (policies.isEmpty) {
      return ('SET NOW', c.textMuted);
    }
    final activePolicies = policies
        .where((p) => p.status() == InsuranceStatus.active)
        .toList();
    if (activePolicies.isNotEmpty) {
      activePolicies.sort((a, b) => a.validTo.compareTo(b.validTo));
      final d = activePolicies.first.remainingDays() ?? 0;
      return ('${d}d OK', c.textSecondary);
    }
    final soon = policies
        .where((p) => p.status() == InsuranceStatus.expiringSoon)
        .toList();
    if (soon.isNotEmpty) {
      final d = soon.first.remainingDays() ?? 0;
      return (d == 0 ? 'TODAY' : '${d}d SOON', c.costAmber);
    }
    final upcoming = policies
        .where((p) => p.status() == InsuranceStatus.upcoming)
        .toList();
    if (upcoming.isNotEmpty) {
      return ('UPCOMING', c.costAmber);
    }
    return ('EXP', c.accentPrimary);
  }

  (String, Color) _drivingLicenceBadge(
    List<DrivingLicence> licences,
    AppSemanticColors c,
  ) {
    if (licences.isEmpty) {
      return ('ADD', c.textMuted);
    }
    final expired = licences
        .where((l) => l.status() == DrivingLicenceStatus.expired)
        .toList();
    if (expired.isNotEmpty) {
      return ('EXP', c.accentPrimary);
    }
    final soon = licences
        .where((l) => l.status() == DrivingLicenceStatus.expiringSoon)
        .toList();
    if (soon.isNotEmpty) {
      soon.sort((a, b) => a.validTo.compareTo(b.validTo));
      final d = soon.first.remainingDays() ?? 0;
      return (d == 0 ? 'TODAY' : '${d}d SOON', c.costAmber);
    }
    final n = licences.length;
    return ('$n ${n == 1 ? 'LICENCE' : 'LICENCES'}', c.textSecondary);
  }

  (String, Color) _permitBadge(
    List<VehiclePermit> permits,
    AppSemanticColors c,
  ) {
    if (permits.isEmpty) {
      return ('SET NOW', c.textMuted);
    }
    final expired = permits
        .where((p) => p.status() == VehiclePermitStatus.expired)
        .toList();
    if (expired.isNotEmpty) {
      return ('EXP', c.accentPrimary);
    }
    final soon = permits
        .where((p) => p.status() == VehiclePermitStatus.expiringSoon)
        .toList();
    if (soon.isNotEmpty) {
      soon.sort((a, b) => a.validTo.compareTo(b.validTo));
      final d = soon.first.remainingDays() ?? 0;
      return (d == 0 ? 'TODAY' : '${d}d SOON', c.costAmber);
    }
    final active = permits
        .where((p) => p.status() == VehiclePermitStatus.active)
        .toList();
    if (active.isNotEmpty) {
      active.sort((a, b) => a.validTo.compareTo(b.validTo));
      final d = active.first.remainingDays() ?? 0;
      return ('${d}d OK', c.textSecondary);
    }
    return ('UPCOMING', c.costAmber);
  }
}

class _MatteFuelCardGauge extends StatelessWidget {
  final FuelCard card;
  final VoidCallback onTap;

  const _MatteFuelCardGauge({
    required this.card,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final isDark = context.isDarkTheme;
    final status = card.balanceStatus;
    final valueColor = switch (status) {
      FuelCardStatus.healthy => c.textPrimary,
      FuelCardStatus.low => c.costAmber,
      FuelCardStatus.critical => c.accentPrimary,
    };
    final progressColor = switch (status) {
      FuelCardStatus.healthy => c.accentPrimary,
      FuelCardStatus.low => c.costAmber,
      FuelCardStatus.critical => c.accentPrimary,
    };
    final pillFg = switch (status) {
      FuelCardStatus.healthy => c.textSecondary,
      FuelCardStatus.low => c.costAmber,
      FuelCardStatus.critical => c.accentPrimary,
    };
    final pillBg = status == FuelCardStatus.healthy
        ? c.surfaceElevated
        : pillFg.withOpacity(0.14);
    final remText = card.cardLimit > 0 && card.remaining <= 0
        ? '₹0'
        : Formatters.currency(
            card.remaining,
            decimals: card.remaining % 1 != 0,
          );
    final usedText =
        card.limitUsed <= 0 ? '₹0' : Formatters.currency(card.limitUsed);

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            gradient: isDark
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [c.surfaceElevated, c.surfaceCard],
                  )
                : null,
            color: isDark ? null : c.surfaceCard,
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
                      'PRIMARY FUEL CARD',
                      style: AppTextStyles.mono(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                        color: c.textMuted,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: pillBg,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      'ACTIVE • RESET ${card.resetDayOrdinal.toUpperCase()}',
                      style: AppTextStyles.mono(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: pillFg,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Text(
                      card.cardName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    remText,
                    style: AppTextStyles.mono(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: valueColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: card.remainingPercent,
                  minHeight: 3,
                  backgroundColor: c.subtleBorder,
                  valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    'USED $usedText',
                    style: AppTextStyles.mono(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: c.textMuted,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'LIMIT ${Formatters.currency(card.cardLimit)} / MO',
                    style: AppTextStyles.mono(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: c.textMuted,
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

class _GloveboxRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String badgeText;
  final Color badgeColor;
  final VoidCallback onTap;

  const _GloveboxRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.badgeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, color: iconColor, size: 20),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: c.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                badgeText,
                maxLines: 1,
                softWrap: false,
                style: AppTextStyles.mono(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: badgeColor,
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                PhosphorIconsRegular.caretRight,
                color: c.textMuted,
                size: 14,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
