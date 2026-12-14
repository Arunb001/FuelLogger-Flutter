import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import '../../models/vehicle_permit.dart';
import '../../providers/garage_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/compact_date_field.dart';
import '../../widgets/custom_snackbar.dart';
import '../../widgets/tadren_refresh_indicator.dart';
import '../../widgets/vehicle_appbar_title.dart';

/// Multi-permit commercial vehicle permit tracker (M11 FEAT-02).
class PermitsView extends StatelessWidget {
  const PermitsView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final garage = context.watch<GarageProvider>();
    final permits = garage.permits;
    final vehicleName = garage.activeVehicleName;

    return Scaffold(
      appBar: AppBar(
        title: const VehicleAppBarTitle(title: 'Permits (Commercial)'),
      ),
      body: TadrenRefreshIndicator(
        onRefresh: () => garage.loadGarage(),
        child: permits.isEmpty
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
                              PhosphorIconsRegular.stamp,
                              size: 32,
                              color: c.textMuted,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No Commercial Permits Added',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: c.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Track National, State, and Temporary Trip Permits for $vehicleName. Short permits (<15d) alert 5 days prior; standard permits alert 15 days prior.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: c.textSecondary,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 18),
                            ElevatedButton.icon(
                              onPressed: garage.activeVehicle == null
                                  ? null
                                  : () => _showPermitEditor(context),
                              icon: const Icon(
                                PhosphorIconsRegular.plus,
                                size: 17,
                              ),
                              label: const Text('Add Permit'),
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
                      itemCount: permits.length + 1,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (_, idx) {
                        if (idx == 0) {
                          return Align(
                            alignment: Alignment.topCenter,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 760),
                              child: _PermitsStatusBanner(permits: permits),
                            ),
                          );
                        }
                        final permit = permits[idx - 1];
                        return Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 760),
                            child: _PermitCard(
                              permit: permit,
                              onEdit: () =>
                                  _showPermitEditor(context, existing: permit),
                              onDelete: () =>
                                  _confirmDeletePermit(context, garage, permit),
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
                            onPressed: garage.activeVehicle == null
                                ? null
                                : () => _showPermitEditor(context),
                            icon: const Icon(
                              PhosphorIconsRegular.plus,
                              size: 18,
                            ),
                            label: const Text('Add Commercial Permit'),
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

  Future<void> _confirmDeletePermit(
    BuildContext context,
    GarageProvider garage,
    VehiclePermit permit,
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
          'Delete Commercial Permit?',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Remove "${permit.permitFor}" (${Formatters.shortDate(permit.validFrom)} - ${Formatters.shortDate(permit.validTo)})?',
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
      final deleted = await garage.deleteVehiclePermit(permit.id);
      if (context.mounted) {
        showCustomSnackBar(
          context,
          deleted ? 'Permit deleted' : 'Could not delete permit',
          isError: !deleted,
        );
      }
    }
  }

  Future<void> _showPermitEditor(
    BuildContext context, {
    VehiclePermit? existing,
  }) async {
    final c = context.appColors;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: c.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        side: BorderSide(color: c.subtleBorder, width: 1),
      ),
      builder: (_) => _PermitEditorSheet(existing: existing),
    );
  }
}

class _PermitsStatusBanner extends StatelessWidget {
  final List<VehiclePermit> permits;

  const _PermitsStatusBanner({required this.permits});

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;

    final expired = permits
        .where((p) => p.status() == VehiclePermitStatus.expired)
        .toList()
      ..sort((a, b) => b.validTo.compareTo(a.validTo));
    final soon = permits
        .where((p) => p.status() == VehiclePermitStatus.expiringSoon)
        .toList()
      ..sort((a, b) => a.validTo.compareTo(b.validTo));
    final active = permits
        .where((p) => p.status() == VehiclePermitStatus.active)
        .toList()
      ..sort((a, b) => a.validTo.compareTo(b.validTo));
    final upcoming = permits
        .where((p) => p.status() == VehiclePermitStatus.upcoming)
        .toList()
      ..sort((a, b) => a.validFrom.compareTo(b.validFrom));

    final VehiclePermit lead;
    final VehiclePermitStatus leadStatus;
    if (expired.isNotEmpty) {
      lead = expired.first;
      leadStatus = VehiclePermitStatus.expired;
    } else if (soon.isNotEmpty) {
      lead = soon.first;
      leadStatus = VehiclePermitStatus.expiringSoon;
    } else if (active.isNotEmpty) {
      lead = active.first;
      leadStatus = VehiclePermitStatus.active;
    } else {
      lead = upcoming.first;
      leadStatus = VehiclePermitStatus.upcoming;
    }

    final days = lead.remainingDays();
    final thresholdLabel = lead.isShortPermit ? '<15d -> 5d alert' : '15d alert';

    final (
      String pillLabel,
      String title,
      String subtitle,
      Color accentColor,
      IconData icon,
    ) = switch (leadStatus) {
      VehiclePermitStatus.expired => (
          'EXPIRED',
          expired.length == 1
              ? '${lead.permitFor} Expired (${(days ?? 0).abs()}d ago)'
              : '${expired.length} Permits Expired',
          'Expired on ${Formatters.shortDate(lead.validTo)} — renew or remove expired permit.',
          c.accentPrimary,
          PhosphorIconsRegular.warningCircle,
        ),
      VehiclePermitStatus.expiringSoon => (
          'EXPIRING SOON',
          days == 0
              ? '${lead.permitFor} Expires Today'
              : '${lead.permitFor} • ${days ?? 0}d left',
          'Due on ${Formatters.shortDate(lead.validTo)} • $thresholdLabel window active.',
          c.costAmber,
          PhosphorIconsRegular.warningCircle,
        ),
      VehiclePermitStatus.active => (
          'ACTIVE',
          '${permits.length} ${permits.length == 1 ? 'Permit' : 'Permits'} Active • ${days ?? 0}d left',
          'Next due: ${lead.permitFor} on ${Formatters.shortDate(lead.validTo)}.',
          c.textSecondary,
          PhosphorIconsRegular.checkCircle,
        ),
      VehiclePermitStatus.upcoming => (
          'UPCOMING',
          '${lead.permitFor} Starts ${Formatters.shortDate(lead.validFrom)}',
          'Valid through ${Formatters.shortDate(lead.validTo)} ($thresholdLabel).',
          c.costAmber,
          PhosphorIconsRegular.clock,
        ),
    };

    final isHighlighted = leadStatus == VehiclePermitStatus.expired ||
        leadStatus == VehiclePermitStatus.expiringSoon;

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
              color: leadStatus == VehiclePermitStatus.active
                  ? c.textPrimary
                  : accentColor,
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
                        color: leadStatus == VehiclePermitStatus.active
                            ? c.surfaceElevated
                            : accentColor.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        pillLabel,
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
                        color: c.surfaceElevated,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        thresholdLabel,
                        style: AppTextStyles.mono(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: c.textSecondary,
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
                    color: leadStatus == VehiclePermitStatus.active
                        ? c.textPrimary
                        : accentColor,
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

class _PermitEditorSheet extends StatefulWidget {
  final VehiclePermit? existing;

  const _PermitEditorSheet({this.existing});

  @override
  State<_PermitEditorSheet> createState() => _PermitEditorSheetState();
}

class _PermitEditorSheetState extends State<_PermitEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _permitForCtrl;
  late final TextEditingController _fromCtrl;
  late final TextEditingController _toCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final today = DateTime.now();
    final defaultEnd = DateTime(today.year + 1, today.month, today.day)
        .subtract(const Duration(days: 1));
    _permitForCtrl = TextEditingController(text: existing?.permitFor ?? '');
    _fromCtrl = TextEditingController(
      text: existing?.validFrom ?? DateFormat('yyyy-MM-dd').format(today),
    );
    _toCtrl = TextEditingController(
      text: existing?.validTo ?? DateFormat('yyyy-MM-dd').format(defaultEnd),
    );
  }

  @override
  void dispose() {
    _permitForCtrl.dispose();
    _fromCtrl.dispose();
    _toCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate(TextEditingController ctrl) async {
    final initial = DateTime.tryParse(ctrl.text.trim()) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2015),
      lastDate: DateTime(2045),
    );
    if (picked != null && mounted) {
      setState(() {
        ctrl.text = DateFormat('yyyy-MM-dd').format(picked);
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() => _saving = true);
    HapticFeedback.lightImpact();

    final garage = context.read<GarageProvider>();
    final existing = widget.existing;
    final cleanFor = _permitForCtrl.text.trim();
    final cleanFrom = _fromCtrl.text.trim();
    final cleanTo = _toCtrl.text.trim();

    final bool ok;
    if (existing == null) {
      ok = await garage.addVehiclePermit(
        permitFor: cleanFor,
        validFrom: cleanFrom,
        validTo: cleanTo,
      );
    } else {
      ok = await garage.updateVehiclePermit(
        existing.id,
        {
          'permit_for': cleanFor,
          'valid_from': cleanFrom,
          'valid_to': cleanTo,
        },
      );
    }

    if (!mounted) return;
    Navigator.pop(context);
    showCustomSnackBar(
      context,
      ok
          ? (existing == null ? 'Permit added!' : 'Permit updated!')
          : 'Failed to save permit',
      isError: !ok,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final existing = widget.existing;
    final selectedType = _permitForCtrl.text.trim();

    final previewPermit = VehiclePermit(
      id: existing?.id ?? '',
      userId: '',
      vehicleId: '',
      permitFor: selectedType,
      validFrom: _fromCtrl.text.trim(),
      validTo: _toCtrl.text.trim(),
    );
    final previewDays = previewPermit.validityDays;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SafeArea(
        top: false,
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
                  existing == null
                      ? 'Add Commercial Permit'
                      : 'Edit Commercial Permit',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _permitForCtrl,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Permit For *',
                    hintText: 'e.g. National Permit, KA-MH Route',
                    prefixIcon: Icon(PhosphorIconsRegular.stamp, size: 19),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Enter permit type or route'
                      : null,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: VehiclePermit.commonPermitTypes.map((type) {
                    final selected = selectedType == type;
                    return ChoiceChip(
                      label: Text(type),
                      selected: selected,
                      selectedColor: c.surfaceElevated,
                      side: BorderSide(
                        color: selected ? c.accentPrimary : c.subtleBorder,
                      ),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w600,
                        color: selected ? c.accentPrimary : c.textPrimary,
                      ),
                      onSelected: (_) {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _permitForCtrl.text = type;
                          _permitForCtrl.selection = TextSelection.collapsed(
                            offset: type.length,
                          );
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                ResponsiveTwoFieldRow(
                  gap: 10,
                  left: CompactDateField(
                    controller: _fromCtrl,
                    labelText: 'Valid From *',
                    onTap: () => _pickDate(_fromCtrl),
                    validator: (v) =>
                        DateTime.tryParse((v ?? '').trim()) == null
                            ? 'Required'
                            : null,
                  ),
                  right: CompactDateField(
                    controller: _toCtrl,
                    labelText: 'Valid To *',
                    onTap: () => _pickDate(_toCtrl),
                    validator: (v) {
                      final end = DateTime.tryParse((v ?? '').trim());
                      if (end == null) return 'Required';
                      final start = DateTime.tryParse(_fromCtrl.text.trim());
                      if (start != null && end.isBefore(start)) {
                        return 'Must be >= Valid From';
                      }
                      return null;
                    },
                  ),
                ),
                if (previewDays > 0) ...[
                  const SizedBox(height: 10),
                  Text(
                    previewPermit.isShortPermit
                        ? '$previewDays-day validity (<15d -> 5d alert before expiry)'
                        : '$previewDays-day validity (15d alert before expiry)',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: c.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: _saving ? null : _submit,
                  icon: Icon(
                    _saving
                        ? PhosphorIconsRegular.clock
                        : PhosphorIconsBold.check,
                    size: 17,
                  ),
                  label: Text(
                    _saving
                        ? 'Saving...'
                        : (existing == null ? 'Save Permit' : 'Update Permit'),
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
  }
}

class _PermitCard extends StatelessWidget {
  final VehiclePermit permit;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _PermitCard({
    required this.permit,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final st = permit.status();
    final days = permit.remainingDays();

    final (String badgeText, Color badgeColor) = switch (st) {
      VehiclePermitStatus.active => (
          'ACTIVE • ${days ?? 0}d left',
          c.textSecondary,
        ),
      VehiclePermitStatus.expiringSoon => (
          days == 0
              ? 'EXPIRING SOON • TODAY'
              : 'EXPIRING SOON • ${days ?? 0}d',
          c.costAmber,
        ),
      VehiclePermitStatus.expired => (
          'EXPIRED • ${(days ?? 0).abs()}d ago',
          c.accentPrimary,
        ),
      VehiclePermitStatus.upcoming => ('UPCOMING', c.costAmber),
    };

    final thresholdLabel =
        permit.isShortPermit ? '<15d -> 5d alert' : '15d alert';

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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: st == VehiclePermitStatus.active
                                ? c.surfaceElevated
                                : badgeColor.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            badgeText,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: badgeColor,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: c.surfaceElevated,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            thresholdLabel,
                            style: AppTextStyles.mono(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: c.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'Edit permit',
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
                    tooltip: 'Delete permit',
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
                permit.permitFor,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: c.textPrimary,
                ),
              ),
              if (permit.validityDays > 0) ...[
                const SizedBox(height: 3),
                Text(
                  '${permit.validityDays} ${permit.validityDays == 1 ? 'day' : 'days'} span',
                  style: TextStyle(
                    fontSize: 12,
                    color: c.textMuted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _PermitDateBlock(
                      label: 'Valid From',
                      value: Formatters.shortDate(permit.validFrom),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _PermitDateBlock(
                      label: 'Valid To',
                      value: Formatters.shortDate(permit.validTo),
                      highlightColor: st == VehiclePermitStatus.expired ||
                              st == VehiclePermitStatus.expiringSoon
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

class _PermitDateBlock extends StatelessWidget {
  final String label;
  final String value;
  final Color? highlightColor;

  const _PermitDateBlock({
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
