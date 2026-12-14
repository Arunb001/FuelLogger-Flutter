import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import '../../models/vehicle_insurance.dart';
import '../../providers/garage_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/compact_date_field.dart';
import '../../widgets/custom_snackbar.dart';
import '../../widgets/tadren_refresh_indicator.dart';
import '../../widgets/vehicle_appbar_title.dart';

/// Multi-policy vehicle insurance tracker (F11 / P8.6).
class InsuranceView extends StatelessWidget {
  const InsuranceView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final garage = context.watch<GarageProvider>();
    final policies = _sortPoliciesSoonestFirst(garage.insurances);
    final vehicleName = garage.activeVehicleName;

    return Scaffold(
      appBar: AppBar(
        title: const VehicleAppBarTitle(title: 'Insurance'),
      ),
      body: TadrenRefreshIndicator(
        onRefresh: () => garage.loadGarage(),
        child: policies.isEmpty
            ? SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              PhosphorIconsRegular.shieldCheck,
                              size: 32,
                              color: c.textMuted,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No Insurance Policies Added',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: c.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Track Comprehensive, Third-Party, and renewal policies for $vehicleName with expiry reminders.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: c.textSecondary,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 18),
                            ElevatedButton.icon(
                              onPressed: () => _showPolicyEditor(context),
                              icon: const Icon(PhosphorIconsRegular.plus, size: 17),
                              label: const Text('Add Insurance'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: c.accentPrimary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              )
            : Column(
                children: [
                  Expanded(
                    child: ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                      itemCount: policies.length + 1,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (_, idx) {
                        if (idx == 0) {
                          return Align(
                            alignment: Alignment.topCenter,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 760),
                              child: _InsuranceStatusBanner(policies: policies),
                            ),
                          );
                        }
                        final policy = policies[idx - 1];
                        return Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 760),
                            child: _InsurancePolicyCard(
                              policy: policy,
                              onEdit: () =>
                                  _showPolicyEditor(context, existing: policy),
                              onDelete: () =>
                                  _confirmDeletePolicy(context, garage, policy),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () => _showPolicyEditor(context),
                            icon: const Icon(PhosphorIconsRegular.plus, size: 18),
                            label: const Text('Add Insurance Policy'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: c.accentPrimary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Future<void> _confirmDeletePolicy(
    BuildContext context,
    GarageProvider garage,
    VehicleInsurance policy,
  ) async {
    final c = context.appColors;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: c.subtleBorder, width: 1),
        ),
        title: const Text(
          'Delete Insurance Policy?',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Remove "${policy.insuranceName}" (${Formatters.shortDate(policy.validFrom)} - ${Formatters.shortDate(policy.validTo)})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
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
    if (ok == true && context.mounted) {
      final deleted = await garage.deleteVehicleInsurance(policy.id);
      if (context.mounted) {
        showCustomSnackBar(
          context,
          deleted ? 'Insurance policy deleted' : 'Could not delete policy',
          isError: !deleted,
        );
      }
    }
  }

  Future<void> _showPolicyEditor(
    BuildContext context, {
    VehicleInsurance? existing,
  }) async {
    final c = context.appColors;
    final nameCtrl = TextEditingController(text: existing?.insuranceName ?? '');
    final today = DateTime.now();
    final defaultEnd = DateTime(today.year + 1, today.month, today.day)
        .subtract(const Duration(days: 1));
    final fromCtrl = TextEditingController(
      text: existing?.validFrom ?? DateFormat('yyyy-MM-dd').format(today),
    );
    final toCtrl = TextEditingController(
      text: existing?.validTo ?? DateFormat('yyyy-MM-dd').format(defaultEnd),
    );
    final formKey = GlobalKey<FormState>();

    Future<void> pickDate(
      BuildContext sheetCtx,
      TextEditingController ctrl,
      void Function(void Function()) setModalState,
    ) async {
      final initial = DateTime.tryParse(ctrl.text.trim()) ?? DateTime.now();
      final picked = await showDatePicker(
        context: sheetCtx,
        initialDate: initial,
        firstDate: DateTime(2015),
        lastDate: DateTime(2045),
      );
      if (picked != null) {
        setModalState(() {
          ctrl.text = DateFormat('yyyy-MM-dd').format(picked);
        });
      }
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: c.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        side: BorderSide(color: c.subtleBorder, width: 1),
      ),
      builder: (sheetCtx) {
        bool saving = false;
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                MediaQuery.viewInsetsOf(modalCtx).bottom + 20,
              ),
              child: SafeArea(
                top: false,
                child: Form(
                  key: formKey,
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
                          existing == null
                              ? 'Add Insurance Policy'
                              : 'Edit Insurance Policy',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: nameCtrl,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Insurance Name *',
                            hintText: 'e.g. HDFC ERGO Comprehensive',
                            prefixIcon: Icon(PhosphorIconsRegular.shieldCheck, size: 19),
                          ),
                          validator: (v) =>
                              (v == null || v.trim().isEmpty)
                                  ? 'Enter insurance name'
                                  : null,
                        ),
                        const SizedBox(height: 12),
                        ResponsiveTwoFieldRow(
                          gap: 10,
                          left: CompactDateField(
                            controller: fromCtrl,
                            labelText: 'Valid From *',
                            onTap: () =>
                                pickDate(modalCtx, fromCtrl, setModalState),
                            validator: (v) =>
                                DateTime.tryParse((v ?? '').trim()) == null
                                    ? 'Required'
                                    : null,
                          ),
                          right: CompactDateField(
                            controller: toCtrl,
                            labelText: 'Valid To *',
                            onTap: () =>
                                pickDate(modalCtx, toCtrl, setModalState),
                            validator: (v) {
                              final end = DateTime.tryParse((v ?? '').trim());
                              if (end == null) return 'Required';
                              final start =
                                  DateTime.tryParse(fromCtrl.text.trim());
                              if (start != null && end.isBefore(start)) {
                                return 'Must be >= Valid From';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(height: 20),
                        ElevatedButton.icon(
                          onPressed: saving
                              ? null
                              : () async {
                                  if (!formKey.currentState!.validate()) return;
                                  setModalState(() => saving = true);
                                  HapticFeedback.lightImpact();

                                  final garage = context.read<GarageProvider>();
                                  final bool ok;
                                  if (existing == null) {
                                    ok = await garage.addVehicleInsurance(
                                      insuranceName: nameCtrl.text.trim(),
                                      validFrom: fromCtrl.text.trim(),
                                      validTo: toCtrl.text.trim(),
                                    );
                                  } else {
                                    ok = await garage.updateVehicleInsurance(
                                      existing.id,
                                      {
                                        'insurance_name': nameCtrl.text.trim(),
                                        'valid_from': fromCtrl.text.trim(),
                                        'valid_to': toCtrl.text.trim(),
                                      },
                                    );
                                  }

                                  if (modalCtx.mounted) {
                                    Navigator.pop(modalCtx);
                                  }
                                  if (context.mounted) {
                                    showCustomSnackBar(
                                      context,
                                      ok
                                          ? (existing == null
                                              ? 'Insurance policy added!'
                                              : 'Insurance policy updated!')
                                          : 'Failed to save policy',
                                      isError: !ok,
                                    );
                                  }
                                },
                          icon: Icon(
                            saving
                                ? PhosphorIconsRegular.clock
                                : PhosphorIconsBold.check,
                            size: 17,
                          ),
                          label: Text(
                            saving
                                ? 'Saving...'
                                : (existing == null
                                    ? 'Save Insurance Policy'
                                    : 'Update Policy'),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: c.accentPrimary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    nameCtrl.dispose();
    fromCtrl.dispose();
    toCtrl.dispose();
  }

  List<VehicleInsurance> _sortPoliciesSoonestFirst(
    List<VehicleInsurance> items,
  ) {
    final sorted = List<VehicleInsurance>.from(items);
    sorted.sort((a, b) {
      final da = a.remainingDays();
      final db = b.remainingDays();
      final aNonExp = da != null && da >= 0;
      final bNonExp = db != null && db >= 0;
      if (aNonExp != bNonExp) {
        return aNonExp ? -1 : 1;
      }
      if (aNonExp && bNonExp) {
        final cmp = da.compareTo(db);
        if (cmp != 0) return cmp;
        final fromCmp = a.validFrom.compareTo(b.validFrom);
        if (fromCmp != 0) return fromCmp;
        return a.insuranceName.toLowerCase().compareTo(
              b.insuranceName.toLowerCase(),
            );
      }
      if (da != null && db != null) {
        final cmp = db.compareTo(da);
        if (cmp != 0) return cmp;
      }
      return b.validTo.compareTo(a.validTo);
    });
    return sorted;
  }
}

class _InsuranceStatusBanner extends StatelessWidget {
  final List<VehicleInsurance> policies;

  const _InsuranceStatusBanner({required this.policies});

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;

    final nonExpired = policies
        .where((p) => (p.remainingDays() ?? -1) >= 0)
        .toList()
      ..sort((a, b) {
        final cmp = (a.remainingDays() ?? 0).compareTo(b.remainingDays() ?? 0);
        if (cmp != 0) return cmp;
        return a.validFrom.compareTo(b.validFrom);
      });

    final String statusPill;
    final String daysPill;
    final String title;
    final String subtitle;
    final Color accentColor;
    final Color titleColor;
    final IconData icon;
    final bool isHighlighted;
    final bool isNeutralPill;

    if (nonExpired.isNotEmpty) {
      final lead = nonExpired.first;
      final days = lead.remainingDays() ?? 0;
      final isSoon = days <= VehicleInsurance.expiringSoonDays;
      final isUpcoming = !isSoon && lead.status() == InsuranceStatus.upcoming;
      daysPill = days == 0
          ? 'TODAY'
          : '$days ${days == 1 ? 'day' : 'days'} Left';
      statusPill = isSoon
          ? 'EXPIRING SOON'
          : (isUpcoming ? 'UPCOMING' : 'ACTIVE');
      accentColor = (isSoon || isUpcoming) ? c.costAmber : c.textSecondary;
      titleColor = (isSoon || isUpcoming) ? c.costAmber : c.textPrimary;
      icon = isSoon
          ? PhosphorIconsRegular.warningCircle
          : (isUpcoming
              ? PhosphorIconsRegular.clock
              : PhosphorIconsRegular.shieldCheck);
      title = days == 0
          ? '${lead.insuranceName} Expires Today'
          : '${lead.insuranceName} • $daysPill';
      subtitle = isSoon
          ? 'Due on ${Formatters.shortDate(lead.validTo)} • ${policies.length > 1 ? 'Lowest validity across ${policies.length} policies.' : '15d renewal reminder active.'}'
          : isUpcoming
              ? 'Starts ${Formatters.shortDate(lead.validFrom)} • Valid until ${Formatters.shortDate(lead.validTo)}.'
              : 'Valid until ${Formatters.shortDate(lead.validTo)}${policies.length > 1 ? ' • Lowest across ${policies.length} policies.' : '.'}';
      isHighlighted = isSoon;
      isNeutralPill = !isSoon && !isUpcoming;
    } else {
      final expired = List<VehicleInsurance>.from(policies)
        ..sort((a, b) => b.validTo.compareTo(a.validTo));
      final lead = expired.first;
      final days = lead.remainingDays() ?? 0;
      statusPill = 'EXPIRED';
      daysPill = 'EXP';
      accentColor = c.accentPrimary;
      titleColor = c.accentPrimary;
      icon = PhosphorIconsRegular.warningCircle;
      title = expired.length == 1
          ? '${lead.insuranceName} Expired (${days.abs()}d ago)'
          : 'All ${expired.length} Policies Expired';
      subtitle =
          'Latest (${lead.insuranceName}) expired on ${Formatters.shortDate(lead.validTo)} — add or renew a policy.';
      isHighlighted = true;
      isNeutralPill = false;
    }

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: c.surfaceCard,
        borderRadius: BorderRadius.circular(12),
        border: isHighlighted
            ? Border.all(color: accentColor.withOpacity(0.55), width: 1)
            : c.cardBoxBorder,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              icon,
              color: isNeutralPill ? c.textPrimary : accentColor,
              size: 23,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isNeutralPill
                            ? c.surfaceElevated
                            : accentColor.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        statusPill,
                        maxLines: 1,
                        softWrap: false,
                        style: AppTextStyles.mono(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: accentColor,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isNeutralPill
                            ? c.surfaceElevated
                            : accentColor.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        daysPill,
                        maxLines: 1,
                        softWrap: false,
                        style: AppTextStyles.mono(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: isNeutralPill ? c.textPrimary : accentColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: titleColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: c.textSecondary,
                    height: 1.35,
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

class _InsurancePolicyCard extends StatelessWidget {
  final VehicleInsurance policy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _InsurancePolicyCard({
    required this.policy,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final st = policy.status();
    final days = policy.remainingDays();

    final (String badgeText, Color badgeColor) = switch (st) {
      InsuranceStatus.active => (
          'Active • ${days ?? 0}d left',
          c.textSecondary,
        ),
      InsuranceStatus.expiringSoon => (
          days == 0 ? 'Expires Today' : 'Expiring in ${days ?? 0}d',
          c.costAmber,
        ),
      InsuranceStatus.expired => (
          'Expired ${(days ?? 0).abs()}d ago',
          c.accentPrimary,
        ),
      InsuranceStatus.upcoming => ('Upcoming', c.costAmber),
    };

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: st == InsuranceStatus.active
                              ? c.surfaceElevated
                              : badgeColor.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          badgeText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: badgeColor,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: 'Edit policy',
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 34,
                      minHeight: 34,
                    ),
                    padding: EdgeInsets.zero,
                    onPressed: onEdit,
                    icon: Icon(
                      PhosphorIconsRegular.pencilSimple,
                      size: 18,
                      color: c.textSecondary,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Delete policy',
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 34,
                      minHeight: 34,
                    ),
                    padding: EdgeInsets.zero,
                    onPressed: onDelete,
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
                policy.insuranceName,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _DateInfoBlock(
                      label: 'Valid From',
                      value: Formatters.shortDate(policy.validFrom),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _DateInfoBlock(
                      label: 'Valid To',
                      value: Formatters.shortDate(policy.validTo),
                      highlightColor: st == InsuranceStatus.expired ||
                              st == InsuranceStatus.expiringSoon
                          ? badgeColor
                          : null,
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

class _DateInfoBlock extends StatelessWidget {
  final String label;
  final String value;
  final Color? highlightColor;

  const _DateInfoBlock({
    required this.label,
    required this.value,
    this.highlightColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: c.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, color: c.textMuted),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: highlightColor ?? c.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
