import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import '../../models/vehicle_insurance.dart';
import '../../providers/garage_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/custom_snackbar.dart';
import '../../widgets/vehicle_appbar_title.dart';

/// Multi-policy vehicle insurance tracker (F11 / P8.6).
class InsuranceView extends StatelessWidget {
  const InsuranceView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final garage = context.watch<GarageProvider>();
    final policies = garage.insurances;
    final vehicleName = garage.activeVehicleName;

    return Scaffold(
      appBar: AppBar(
        title: const VehicleAppBarTitle(title: 'Insurance'),
      ),
      body: RefreshIndicator(
        onRefresh: () => garage.loadGarage(),
        color: c.accentPrimary,
        backgroundColor: c.surfaceCard,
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
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: c.distanceBlue.withOpacity(0.14),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                PhosphorIconsRegular.shieldCheck,
                                size: 32,
                                color: c.distanceBlue,
                              ),
                            ),
                            const SizedBox(height: 14),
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
                      itemCount: policies.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (_, idx) {
                        final policy = policies[idx];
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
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
              backgroundColor: Colors.red.shade900,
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
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: fromCtrl,
                                readOnly: true,
                                onTap: () =>
                                    pickDate(modalCtx, fromCtrl, setModalState),
                                decoration: const InputDecoration(
                                  labelText: 'Valid From *',
                                  prefixIcon: Icon(
                                    PhosphorIconsRegular.calendar,
                                    size: 18,
                                  ),
                                ),
                                validator: (v) =>
                                    DateTime.tryParse((v ?? '').trim()) == null
                                        ? 'Required'
                                        : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: toCtrl,
                                readOnly: true,
                                onTap: () =>
                                    pickDate(modalCtx, toCtrl, setModalState),
                                decoration: const InputDecoration(
                                  labelText: 'Valid To *',
                                  prefixIcon: Icon(
                                    PhosphorIconsRegular.calendar,
                                    size: 18,
                                  ),
                                ),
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
                          ],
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
          c.mileageGreen,
        ),
      InsuranceStatus.expiringSoon => (
          days == 0 ? 'Expires Today' : 'Expiring in ${days ?? 0}d',
          c.costAmber,
        ),
      InsuranceStatus.expired => (
          'Expired ${(days ?? 0).abs()}d ago',
          c.accentPrimary,
        ),
      InsuranceStatus.upcoming => ('Upcoming', c.distanceBlue),
    };

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: badgeColor.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      badgeText,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: badgeColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Edit policy',
                    visualDensity: VisualDensity.compact,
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
