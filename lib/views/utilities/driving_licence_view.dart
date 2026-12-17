import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import '../../models/driving_licence.dart';
import '../../providers/garage_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/compact_date_field.dart';
import '../../widgets/custom_snackbar.dart';
import '../../widgets/tadren_refresh_indicator.dart';

/// User-scoped Driving Licence manager (personal & driver fleet licences).
class DrivingLicenceView extends StatefulWidget {
  const DrivingLicenceView({super.key});

  @override
  State<DrivingLicenceView> createState() => _DrivingLicenceViewState();
}

class _DrivingLicenceViewState extends State<DrivingLicenceView> {
  static const MethodChannel _securityChannel =
      MethodChannel('com.fuellogger.app/security');

  @override
  void initState() {
    super.initState();
    _setSecureFlag(true);
  }

  @override
  void dispose() {
    _setSecureFlag(false);
    super.dispose();
  }

  Future<void> _setSecureFlag(bool enabled) async {
    try {
      await _securityChannel.invokeMethod<void>(
        'setSecureFlag',
        {'enabled': enabled},
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final garage = context.watch<GarageProvider>();
    final licences = garage.drivingLicences;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Driving Licence'),
      ),
      body: TadrenRefreshIndicator(
        onRefresh: () => garage.loadGarage(),
        child: licences.isEmpty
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
                              PhosphorIconsRegular.identificationCard,
                              size: 32,
                              color: c.textMuted,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No Driving Licences Added',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: c.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Track personal or driver fleet licences with validity dates and 30-day renewal reminders.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: c.textSecondary,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 18),
                            ElevatedButton.icon(
                              onPressed: () => _showLicenceEditor(context),
                              icon: const Icon(
                                PhosphorIconsRegular.plus,
                                size: 17,
                              ),
                              label: const Text('Add Driving Licence'),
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
                      itemCount: licences.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (_, idx) {
                        final item = licences[idx];
                        return Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 760),
                            child: _DrivingLicenceCard(
                              licence: item,
                              onEdit: () =>
                                  _showLicenceEditor(context, existing: item),
                              onDelete: () =>
                                  _confirmDeleteLicence(context, garage, item),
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
                            onPressed: () => _showLicenceEditor(context),
                            icon: const Icon(
                              PhosphorIconsRegular.plus,
                              size: 18,
                            ),
                            label: const Text('Add Driving Licence'),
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

  Future<void> _confirmDeleteLicence(
    BuildContext context,
    GarageProvider garage,
    DrivingLicence licence,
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
          'Delete Driving Licence?',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Remove "${licence.licenceNo}" (${Formatters.shortDate(licence.validFrom)} - ${Formatters.shortDate(licence.validTo)})?',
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
      final deleted = await garage.deleteDrivingLicence(licence.id);
      if (context.mounted) {
        showCustomSnackBar(
          context,
          deleted ? 'Driving licence deleted' : 'Could not delete licence',
          isError: !deleted,
        );
      }
    }
  }

  Future<void> _showLicenceEditor(
    BuildContext context, {
    DrivingLicence? existing,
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
      builder: (_) => _DrivingLicenceEditorSheet(existing: existing),
    );
  }
}

class _DrivingLicenceEditorSheet extends StatefulWidget {
  final DrivingLicence? existing;

  const _DrivingLicenceEditorSheet({this.existing});

  @override
  State<_DrivingLicenceEditorSheet> createState() =>
      _DrivingLicenceEditorSheetState();
}

class _DrivingLicenceEditorSheetState extends State<_DrivingLicenceEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _noCtrl;
  late final TextEditingController _remarkCtrl;
  late final TextEditingController _fromCtrl;
  late final TextEditingController _toCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final today = DateTime.now();
    final defaultEnd = DateTime(today.year + 5, today.month, today.day)
        .subtract(const Duration(days: 1));
    _noCtrl = TextEditingController(text: existing?.licenceNo ?? '');
    _remarkCtrl = TextEditingController(text: existing?.remark ?? '');
    _fromCtrl = TextEditingController(
      text: existing?.validFrom ?? DateFormat('yyyy-MM-dd').format(today),
    );
    _toCtrl = TextEditingController(
      text: existing?.validTo ?? DateFormat('yyyy-MM-dd').format(defaultEnd),
    );
  }

  @override
  void dispose() {
    _noCtrl.dispose();
    _remarkCtrl.dispose();
    _fromCtrl.dispose();
    _toCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate(TextEditingController ctrl) async {
    final initial = DateTime.tryParse(ctrl.text.trim()) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1990),
      lastDate: DateTime(2065),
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
    final cleanRemark = _remarkCtrl.text.trim();
    final existing = widget.existing;
    final bool ok;
    if (existing == null) {
      ok = await garage.addDrivingLicence(
        licenceNo: _noCtrl.text.trim(),
        remark: cleanRemark.isEmpty ? null : cleanRemark,
        validFrom: _fromCtrl.text.trim(),
        validTo: _toCtrl.text.trim(),
      );
    } else {
      ok = await garage.updateDrivingLicence(
        existing.id,
        {
          'licence_no': _noCtrl.text.trim(),
          'remark': cleanRemark.isEmpty ? null : cleanRemark,
          'valid_from': _fromCtrl.text.trim(),
          'valid_to': _toCtrl.text.trim(),
        },
      );
    }

    if (!mounted) return;
    Navigator.pop(context);
    showCustomSnackBar(
      context,
      ok
          ? (existing == null
              ? 'Driving licence added!'
              : 'Driving licence updated!')
          : 'Failed to save driving licence',
      isError: !ok,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final existing = widget.existing;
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
                      ? 'Add Driving Licence'
                      : 'Edit Driving Licence',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _noCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Licence No. *',
                    hintText: 'e.g. TN01 20210012345',
                    prefixIcon: Icon(
                      PhosphorIconsRegular.identificationCard,
                      size: 19,
                    ),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Enter licence number'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _remarkCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Remark (Optional)',
                    hintText: 'e.g. Personal • LMV + MCWG, Driver Ravi',
                    prefixIcon: Icon(
                      PhosphorIconsRegular.note,
                      size: 18,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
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
                        : (existing == null
                            ? 'Save Driving Licence'
                            : 'Update Driving Licence'),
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

class _DrivingLicenceCard extends StatelessWidget {
  final DrivingLicence licence;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _DrivingLicenceCard({
    required this.licence,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final st = licence.status();
    final days = licence.remainingDays();

    final (String badgeText, Color badgeColor) = switch (st) {
      DrivingLicenceStatus.active => (
          'Active • ${days ?? 0}d left',
          c.textSecondary,
        ),
      DrivingLicenceStatus.expiringSoon => (
          days == 0 ? 'Expires Today' : 'Expiring in ${days ?? 0}d',
          c.costAmber,
        ),
      DrivingLicenceStatus.expired => (
          'Expired ${(days ?? 0).abs()}d ago',
          c.accentPrimary,
        ),
      DrivingLicenceStatus.upcoming => ('Upcoming', c.costAmber),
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
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: st == DrivingLicenceStatus.active
                          ? c.surfaceElevated
                          : badgeColor.withOpacity(0.14),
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
                    tooltip: 'Edit licence',
                    visualDensity: VisualDensity.compact,
                    onPressed: onEdit,
                    icon: Icon(
                      PhosphorIconsRegular.pencilSimple,
                      size: 18,
                      color: c.textSecondary,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Delete licence',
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
                licence.licenceNo,
                style: AppTextStyles.mono(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: c.textPrimary,
                ),
              ),
              if (licence.remark != null && licence.remark!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  licence.remark!,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: c.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _LicenceDateBlock(
                      label: 'Valid From',
                      value: Formatters.shortDate(licence.validFrom),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _LicenceDateBlock(
                      label: 'Valid To',
                      value: Formatters.shortDate(licence.validTo),
                      highlightColor: st == DrivingLicenceStatus.expired ||
                              st == DrivingLicenceStatus.expiringSoon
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

class _LicenceDateBlock extends StatelessWidget {
  final String label;
  final String value;
  final Color? highlightColor;

  const _LicenceDateBlock({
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
