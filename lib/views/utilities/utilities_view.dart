import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import '../../models/fuel_card.dart';
import '../../models/vehicle.dart';
import '../../models/vehicle_insurance.dart';
import '../../providers/garage_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import 'fuel_cards_view.dart';
import 'insurance_view.dart';
import 'pollution_certificate_view.dart';
import 'reports_view.dart';
import 'vehicle_fc_view.dart';

/// Utilities Cockpit Glovebox Bay hub linking to [FuelCardsView],
/// [PollutionCertificateView], [InsuranceView], [VehicleFcView], and [ReportsView].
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
    if (cards.isEmpty) {
      cardsStatus = 'Not configured';
      cardsBadgeColor = c.textMuted;
    } else if (primaryCard != null) {
      final remStr = primaryCard.cardLimit > 0 && primaryCard.remaining <= 0
          ? '₹0'
          : Formatters.currency(
              primaryCard.remaining,
              decimals: primaryCard.remaining % 1 != 0,
            );
      cardsStatus =
          '${cards.length} ${cards.length == 1 ? 'card' : 'cards'} • ${primaryCard.cardName} $remStr left';
      cardsBadgeColor = primaryCard.balanceStatus.color(c);
    } else {
      cardsStatus =
          '${cards.length} ${cards.length == 1 ? 'card' : 'cards'} • No primary set';
      cardsBadgeColor = c.distanceBlue;
    }

    final pucStatus = vehicle?.pucStatus() ?? PucStatus.notSet;
    final pucDays = vehicle?.pucRemainingDays();
    final vLabel = vehicle?.name ?? 'My Vehicle';

    final (String pucStatusText, Color pucColor) = switch (pucStatus) {
      PucStatus.valid => ('$vLabel: ${pucDays ?? 0} days left', c.mileageGreen),
      PucStatus.expiringSoon => (
          pucDays == 0 ? '$vLabel: Expires today' : '$vLabel: $pucDays days left',
          c.costAmber,
        ),
      PucStatus.expired => (
          '$vLabel: Expired ${(pucDays ?? 0).abs()}d ago',
          c.accentPrimary,
        ),
      PucStatus.notSet => ('$vLabel: Not set', c.textMuted),
    };

    final policies = garage.insurances;
    final (String insStatusText, Color insColor) = _insuranceBadge(
      vLabel,
      policies,
      c,
    );

    final fcStatus = vehicle?.fcStatus() ?? FcStatus.notSet;
    final fcDays = vehicle?.fcRemainingDays();
    final (String fcStatusText, Color fcColor) = switch (fcStatus) {
      FcStatus.valid => ('$vLabel: ${fcDays ?? 0} days left', c.mileageGreen),
      FcStatus.expiringSoon => (
          fcDays == 0 ? '$vLabel: Expires today' : '$vLabel: $fcDays days left',
          c.costAmber,
        ),
      FcStatus.expired => (
          '$vLabel: Expired ${(fcDays ?? 0).abs()}d ago',
          c.accentPrimary,
        ),
      FcStatus.notSet => ('$vLabel: Not set', c.textMuted),
    };

    final totalLogs = garage.fuelLogs.length + garage.serviceLogs.length;
    final reportsBadge = totalLogs == 0
        ? '$vLabel: Ready for CSV / PDF'
        : '$vLabel: $totalLogs records • CSV / PDF';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Utilities'),
      ),
      body: RefreshIndicator(
        onRefresh: () => garage.loadGarage(),
        color: c.accentPrimary,
        backgroundColor: c.surfaceCard,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'GLOVEBOX BAY',
                    style: AppTextStyles.sectionHeader(c),
                  ),
                  const SizedBox(height: 10),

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

                  // 5-Row Hairline Divided Glovebox List
                  Container(
                    decoration: BoxDecoration(
                      color: c.surfaceCard,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.subtleBorder, width: 1),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Column(
                        children: [
                          _GloveboxRow(
                            icon: PhosphorIconsRegular.creditCard,
                            iconColor: primaryCard != null
                                ? primaryCard.balanceStatus.color(c)
                                : c.accentPrimary,
                            title: 'Fuel Cards',
                            subtitle: 'Manage monthly limits & auto-resets',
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
                                ? c.distanceBlue
                                : pucColor,
                            title: 'Pollution Certificate',
                            subtitle: 'Track vehicle PUC expiry & renewal cycle',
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
                                policies.isEmpty ? c.distanceBlue : insColor,
                            title: 'Insurance',
                            subtitle: 'Manage motor policies & renewal deadlines',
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
                            icon: PhosphorIconsRegular.checkCircle,
                            iconColor: fcStatus == FcStatus.notSet
                                ? c.costAmber
                                : fcColor,
                            title: 'Vehicle FC',
                            subtitle:
                                'Track Fitness Certificate validity & renewals',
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
                            icon: PhosphorIconsRegular.filePdf,
                            iconColor: c.mileageGreen,
                            title: 'Reports',
                            subtitle:
                                'CSV backups & monthly Fuel / Service PDF reports',
                            badgeText: reportsBadge,
                            badgeColor:
                                totalLogs == 0 ? c.textMuted : c.mileageGreen,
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
    String vLabel,
    List<VehicleInsurance> policies,
    AppSemanticColors c,
  ) {
    if (policies.isEmpty) {
      return ('$vLabel: Not set', c.textMuted);
    }
    final activePolicies = policies
        .where((p) => p.status() == InsuranceStatus.active)
        .toList();
    if (activePolicies.isNotEmpty) {
      activePolicies.sort((a, b) => a.validTo.compareTo(b.validTo));
      final d = activePolicies.first.remainingDays() ?? 0;
      return ('$vLabel: ${policies.length} policy • ${d}d left', c.mileageGreen);
    }
    final soon = policies
        .where((p) => p.status() == InsuranceStatus.expiringSoon)
        .toList();
    if (soon.isNotEmpty) {
      final d = soon.first.remainingDays() ?? 0;
      return (
        d == 0 ? '$vLabel: Expires today' : '$vLabel: Expiring in ${d}d',
        c.costAmber,
      );
    }
    final upcoming = policies
        .where((p) => p.status() == InsuranceStatus.upcoming)
        .toList();
    if (upcoming.isNotEmpty) {
      return ('$vLabel: ${policies.length} upcoming', c.distanceBlue);
    }
    final d = policies.first.remainingDays() ?? 0;
    return ('$vLabel: Expired ${d.abs()}d ago', c.accentPrimary);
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
    final statusColor = card.balanceStatus.color(c);
    final remText = card.cardLimit > 0 && card.remaining <= 0
        ? '₹0'
        : Formatters.currency(
            card.remaining,
            decimals: card.remaining % 1 != 0,
          );

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1D1D22), Color(0xFF111114)],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: statusColor.withOpacity(0.45),
              width: 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    PhosphorIconsRegular.creditCard,
                    size: 16,
                    color: Color(0xFF9A9AA0),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      card.cardName.toUpperCase(),
                      style: AppTextStyles.mono(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                        color: const Color(0xFFF4F4F2),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      'PRIMARY',
                      style: AppTextStyles.mono(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: statusColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    remText,
                    style: AppTextStyles.mono(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: statusColor,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'left of ${Formatters.currency(card.cardLimit)} • resets ${card.resetDayOrdinal}',
                      style: AppTextStyles.mono(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF9A9AA0),
                      ),
                      overflow: TextOverflow.ellipsis,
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
                  backgroundColor: const Color(0xFF2B2B31),
                  valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                ),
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
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: c.surfaceElevated,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.subtleBorder, width: 1),
              ),
              child: Icon(icon, color: iconColor, size: 19),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: c.textSecondary),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: badgeColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          badgeText,
                          style: AppTextStyles.mono(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: badgeColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              PhosphorIconsRegular.caretRight,
              color: c.textMuted,
              size: 16,
            ),
          ],
        ),
      ),
    );
  }
}
