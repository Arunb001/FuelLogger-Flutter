import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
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

/// Utilities 5-option hub linking to [FuelCardsView], [PollutionCertificateView],
/// [InsuranceView], [VehicleFcView], and [ReportsView] (P8.5).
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
      cardsStatus = '${cards.length} ${cards.length == 1 ? 'card' : 'cards'} • No primary set';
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

    final fuelCardAccent = context.isDarkTheme
        ? const Color(0xFFAB47BC)
        : const Color(0xFF8E24AA);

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
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _UtilityHubCard(
                    icon: Icons.credit_card_rounded,
                    iconColor: fuelCardAccent,
                    title: 'Fuel Cards',
                    subtitle: 'Manage monthly card limits & auto-resets',
                    badgeText: cardsStatus,
                    badgeColor: cardsBadgeColor,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const FuelCardsView()),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  _UtilityHubCard(
                    icon: Icons.verified_user_outlined,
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
                          builder: (_) => const PollutionCertificateView(),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  _UtilityHubCard(
                    icon: Icons.shield_outlined,
                    iconColor: policies.isEmpty ? c.distanceBlue : insColor,
                    title: 'Insurance',
                    subtitle: 'Manage motor policies & renewal deadlines',
                    badgeText: insStatusText,
                    badgeColor: insColor,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const InsuranceView()),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  _UtilityHubCard(
                    icon: Icons.assignment_turned_in_outlined,
                    iconColor: fcStatus == FcStatus.notSet
                        ? c.costAmber
                        : fcColor,
                    title: 'Vehicle FC',
                    subtitle: 'Track Fitness Certificate validity & renewals',
                    badgeText: fcStatusText,
                    badgeColor: fcColor,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const VehicleFcView()),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  _UtilityHubCard(
                    icon: Icons.assessment_outlined,
                    iconColor: c.mileageGreen,
                    title: 'Reports',
                    subtitle: 'CSV backups & monthly Fuel / Service PDF reports',
                    badgeText: reportsBadge,
                    badgeColor: totalLogs == 0 ? c.textMuted : c.mileageGreen,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const ReportsView()),
                      );
                    },
                  ),
                  const SizedBox(height: 24),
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
        d == 0
            ? '$vLabel: Expires today'
            : '$vLabel: Expiring in ${d}d',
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

class _UtilityHubCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String badgeText;
  final Color badgeColor;
  final VoidCallback onTap;

  const _UtilityHubCard({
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

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: iconColor, size: 23),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 12.5, color: c.textSecondary),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        badgeText,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: badgeColor,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, color: c.textMuted, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}
