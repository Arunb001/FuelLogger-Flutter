import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import '../../models/vehicle.dart';
import '../../providers/garage_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/custom_snackbar.dart';
import '../../widgets/vehicle_appbar_title.dart';

/// Per-vehicle Fitness Certificate (FC) tracker (F12 / P8.7).
class VehicleFcView extends StatefulWidget {
  const VehicleFcView({super.key});

  @override
  State<VehicleFcView> createState() => _VehicleFcViewState();
}

class _VehicleFcViewState extends State<VehicleFcView> {
  final _validFromCtrl = TextEditingController();
  final _validToCtrl = TextEditingController();
  int? _renewalMonths;
  String? _syncedVehicleId;
  bool _isSaving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final active = context.watch<GarageProvider>().activeVehicle;
    if (active != null && active.id != _syncedVehicleId) {
      _syncFromVehicle(active);
    }
  }

  void _syncFromVehicle(Vehicle active) {
    _syncedVehicleId = active.id;
    _validFromCtrl.text = active.fcValidFrom ?? '';
    _validToCtrl.text = active.fcValidTo ?? '';
    _renewalMonths = Vehicle.fcRenewalOptions.contains(active.fcRenewalMonths)
        ? active.fcRenewalMonths
        : null;
  }

  @override
  void dispose() {
    _validFromCtrl.dispose();
    _validToCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate(TextEditingController ctrl) async {
    final initial = DateTime.tryParse(ctrl.text.trim()) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2005),
      lastDate: DateTime(2050),
    );
    if (picked != null) {
      setState(() {
        ctrl.text = DateFormat('yyyy-MM-dd').format(picked);
      });
    }
  }

  String _formatRenewalLabel(int months) {
    final years = months ~/ 12;
    return '$years Yr';
  }

  Future<void> _saveFc({bool showToast = true}) async {
    if (_isSaving) return;
    final garage = context.read<GarageProvider>();
    final active = garage.activeVehicle;
    if (active == null) return;

    final fromStr =
        _validFromCtrl.text.trim().isEmpty ? null : _validFromCtrl.text.trim();
    final toStr =
        _validToCtrl.text.trim().isEmpty ? null : _validToCtrl.text.trim();

    if (fromStr != null && toStr != null) {
      final start = DateTime.tryParse(fromStr);
      final end = DateTime.tryParse(toStr);
      if (start != null && end != null && end.isBefore(start)) {
        showCustomSnackBar(
          context,
          'Valid To date cannot be before Valid From date.',
          isError: true,
        );
        return;
      }
    }

    setState(() => _isSaving = true);
    HapticFeedback.lightImpact();

    final ok = await garage.updateVehicleFc(
      vehicleId: active.id,
      fcValidFrom: fromStr,
      fcValidTo: toStr,
      fcRenewalMonths: _renewalMonths,
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (showToast) {
      showCustomSnackBar(
        context,
        ok
            ? 'Vehicle FC updated for ${active.name}'
            : 'Failed to save Vehicle FC details',
        isError: !ok,
      );
    }
  }

  Future<void> _renewFc() async {
    final months = _renewalMonths;
    if (_isSaving || months == null) return;
    final garage = context.read<GarageProvider>();
    final active = garage.activeVehicle;
    if (active == null) return;

    setState(() => _isSaving = true);
    HapticFeedback.mediumImpact();

    final ok = await garage.renewVehicleFcToday(
      vehicleId: active.id,
      renewalMonths: months,
    );

    if (!mounted) return;
    final updated = garage.activeVehicle;
    setState(() {
      _isSaving = false;
      if (ok && updated != null) {
        _syncFromVehicle(updated);
      }
    });

    showCustomSnackBar(
      context,
      ok
          ? 'Vehicle FC renewed for ${_formatRenewalLabel(months)}!'
          : 'Failed to renew Vehicle FC',
      isError: !ok,
    );
  }

  Future<void> _clearFc() async {
    setState(() {
      _validFromCtrl.clear();
      _validToCtrl.clear();
      _renewalMonths = null;
    });
    await _saveFc(showToast: true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final garage = context.watch<GarageProvider>();
    final vehicle = garage.activeVehicle;

    final previewVehicle = (vehicle ??
            Vehicle(id: '', userId: '', name: 'My Vehicle', isActive: true))
        .copyWith(
      fcValidFrom:
          _validFromCtrl.text.trim().isEmpty ? null : _validFromCtrl.text.trim(),
      clearFcValidFrom: _validFromCtrl.text.trim().isEmpty,
      fcValidTo:
          _validToCtrl.text.trim().isEmpty ? null : _validToCtrl.text.trim(),
      clearFcValidTo: _validToCtrl.text.trim().isEmpty,
      fcRenewalMonths: _renewalMonths,
      clearFcRenewalMonths: _renewalMonths == null,
    );

    final status = previewVehicle.fcStatus();
    final remDays = previewVehicle.fcRemainingDays();

    final (
      String statusTitle,
      String statusSubtitle,
      Color statusColor,
      IconData statusIcon,
    ) = switch (status) {
      FcStatus.valid => (
          'Valid (${remDays ?? 0} days left)',
          'Valid until ${Formatters.shortDate(previewVehicle.fcValidTo!)}',
          c.mileageGreen,
          PhosphorIconsRegular.checkCircle,
        ),
      FcStatus.expiringSoon => (
          remDays == 0 ? 'Expires Today' : 'Expiring Soon ($remDays days left)',
          'Fitness Certificate due on ${Formatters.shortDate(previewVehicle.fcValidTo!)}',
          c.costAmber,
          PhosphorIconsRegular.warningCircle,
        ),
      FcStatus.expired => (
          'Expired (${(remDays ?? 0).abs()} days ago)',
          'Expired on ${Formatters.shortDate(previewVehicle.fcValidTo!)} — renewal required.',
          c.accentPrimary,
          PhosphorIconsRegular.warningCircle,
        ),
      FcStatus.notSet => (
          'Vehicle FC Not Set',
          'Set Valid To date to track Fitness Certificate renewal alerts.',
          c.textMuted,
          PhosphorIconsRegular.checkCircle,
        ),
    };

    final nextRenewPreview = _renewalMonths != null
        ? DateFormat('d MMM yyyy').format(
            previewVehicle.computeNextFcExpiry(overrideMonths: _renewalMonths),
          )
        : null;

    return Scaffold(
      appBar: AppBar(
        title: const VehicleAppBarTitle(title: 'Vehicle FC'),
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
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: statusColor.withOpacity(0.45)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: statusColor.withOpacity(0.16),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(statusIcon, color: statusColor, size: 24),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                statusTitle,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: statusColor,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                statusSubtitle,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: c.textSecondary,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Fitness Certificate Validity',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 14),

                          TextFormField(
                            controller: _validFromCtrl,
                            readOnly: true,
                            onTap: () => _pickDate(_validFromCtrl),
                            decoration: InputDecoration(
                              labelText: 'Valid From (Optional)',
                              hintText: 'Select issue or start date',
                              prefixIcon: const Icon(
                                PhosphorIconsRegular.calendar,
                                size: 18,
                              ),
                              suffixIcon: _validFromCtrl.text.isNotEmpty
                                  ? IconButton(
                                      tooltip: 'Clear Valid From',
                                      icon: const Icon(PhosphorIconsRegular.xCircle, size: 18),
                                      onPressed: () {
                                        setState(() => _validFromCtrl.clear());
                                      },
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 12),

                          TextFormField(
                            controller: _validToCtrl,
                            readOnly: true,
                            onTap: () => _pickDate(_validToCtrl),
                            decoration: InputDecoration(
                              labelText: 'Valid To',
                              hintText: 'Select FC expiry date',
                              prefixIcon: const Icon(
                                PhosphorIconsRegular.calendar,
                                size: 18,
                              ),
                              suffixIcon: _validToCtrl.text.isNotEmpty
                                  ? IconButton(
                                      tooltip: 'Clear Valid To',
                                      icon: const Icon(PhosphorIconsRegular.xCircle, size: 18),
                                      onPressed: () {
                                        setState(() => _validToCtrl.clear());
                                      },
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 16),

                          Text(
                            'Renewal Frequency (Optional)',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: c.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: Vehicle.fcRenewalOptions.map((months) {
                              final selected = _renewalMonths == months;
                              return ChoiceChip(
                                label: Text(_formatRenewalLabel(months)),
                                selected: selected,
                                selectedColor: c.distanceBlue.withOpacity(0.18),
                                side: BorderSide(
                                  color: selected
                                      ? c.distanceBlue
                                      : c.subtleBorder,
                                ),
                                labelStyle: TextStyle(
                                  fontWeight: selected
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: selected
                                      ? c.distanceBlue
                                      : c.textPrimary,
                                ),
                                onSelected: (_) {
                                  HapticFeedback.selectionClick();
                                  setState(() {
                                    _renewalMonths = selected ? null : months;
                                  });
                                },
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 18),

                          if (_renewalMonths != null &&
                              nextRenewPreview != null) ...[
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: _isSaving ? null : _renewFc,
                                icon: Icon(
                                  PhosphorIconsRegular.arrowsClockwise,
                                  size: 18,
                                  color: c.mileageGreen,
                                ),
                                label: Text(
                                  'Renew FC (+${_formatRenewalLabel(_renewalMonths!)}) -> $nextRenewPreview',
                                  style: TextStyle(
                                    color: c.mileageGreen,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(
                                    color: c.mileageGreen.withOpacity(0.65),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 13,
                                    horizontal: 12,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],

                          Row(
                            children: [
                              if (vehicle?.fcValidTo != null ||
                                  vehicle?.fcValidFrom != null) ...[
                                OutlinedButton(
                                  onPressed: _isSaving ? null : _clearFc,
                                  child: const Text('Clear'),
                                ),
                                const SizedBox(width: 10),
                              ],
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: _isSaving ? null : () => _saveFc(),
                                  icon: Icon(
                                    _isSaving
                                        ? PhosphorIconsRegular.clock
                                        : PhosphorIconsBold.check,
                                    size: 17,
                                  ),
                                  label: Text(
                                    _isSaving
                                        ? 'Saving...'
                                        : 'Save FC Details',
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: c.accentPrimary,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                  ),
                                ),
                              ),
                            ],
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
}
