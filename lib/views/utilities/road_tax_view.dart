import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import '../../models/vehicle.dart';
import '../../providers/garage_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/compact_date_field.dart';
import '../../widgets/custom_snackbar.dart';
import '../../widgets/tadren_refresh_indicator.dart';
import '../../widgets/vehicle_appbar_title.dart';

/// Per-vehicle Commercial Road Tax validity tracker (M11 FEAT-02).
class RoadTaxView extends StatefulWidget {
  const RoadTaxView({super.key});

  @override
  State<RoadTaxView> createState() => _RoadTaxViewState();
}

class _RoadTaxViewState extends State<RoadTaxView> {
  final _validFromCtrl = TextEditingController();
  final _validToCtrl = TextEditingController();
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
    _validFromCtrl.text = active.roadTaxValidFrom ?? '';
    _validToCtrl.text = active.roadTaxValidTo ?? '';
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
    if (picked != null && mounted) {
      setState(() {
        ctrl.text = DateFormat('yyyy-MM-dd').format(picked);
      });
    }
  }

  Future<void> _saveRoadTax({bool showToast = true}) async {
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

    final ok = await garage.updateVehicleRoadTax(
      vehicleId: active.id,
      roadTaxValidFrom: fromStr,
      roadTaxValidTo: toStr,
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (showToast) {
      final cleared = fromStr == null && toStr == null;
      showCustomSnackBar(
        context,
        ok
            ? (cleared
                ? 'Road Tax cleared for ${active.name}'
                : 'Road Tax updated for ${active.name}')
            : 'Failed to save Road Tax details',
        isError: !ok,
      );
    }
  }

  Future<void> _clearRoadTax() async {
    setState(() {
      _validFromCtrl.clear();
      _validToCtrl.clear();
    });
    final active = context.read<GarageProvider>().activeVehicle;
    if (active?.roadTaxValidFrom != null || active?.roadTaxValidTo != null) {
      await _saveRoadTax(showToast: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final garage = context.watch<GarageProvider>();
    final vehicle = garage.activeVehicle;

    final fromTrim = _validFromCtrl.text.trim();
    final toTrim = _validToCtrl.text.trim();

    final previewVehicle = (vehicle ??
            Vehicle(id: '', userId: '', name: 'My Vehicle', isActive: true))
        .copyWith(
      roadTaxValidFrom: fromTrim.isEmpty ? null : fromTrim,
      clearRoadTaxValidFrom: fromTrim.isEmpty,
      roadTaxValidTo: toTrim.isEmpty ? null : toTrim,
      clearRoadTaxValidTo: toTrim.isEmpty,
    );

    final status = previewVehicle.roadTaxStatus();
    final remDays = previewVehicle.roadTaxRemainingDays();

    final (
      String pillLabel,
      String statusTitle,
      String statusSubtitle,
      Color statusColor,
      Color pillColor,
      IconData statusIcon,
    ) = switch (status) {
      RoadTaxStatus.valid => (
          'VALID',
          'Valid (${remDays ?? 0} days left)',
          'Valid until ${Formatters.shortDate(previewVehicle.roadTaxValidTo!)}',
          c.textPrimary,
          c.textSecondary,
          PhosphorIconsRegular.checkCircle,
        ),
      RoadTaxStatus.expiringSoon => (
          'EXPIRING SOON',
          remDays == 0
              ? 'Expires Today'
              : 'Expiring Soon (${remDays ?? 0} days left)',
          'Commercial road tax due on ${Formatters.shortDate(previewVehicle.roadTaxValidTo!)}',
          c.costAmber,
          c.costAmber,
          PhosphorIconsRegular.warningCircle,
        ),
      RoadTaxStatus.expired => (
          'EXPIRED',
          'Expired (${(remDays ?? 0).abs()} days ago)',
          'Expired on ${Formatters.shortDate(previewVehicle.roadTaxValidTo!)} — renewal required.',
          c.accentPrimary,
          c.accentPrimary,
          PhosphorIconsRegular.warningCircle,
        ),
      RoadTaxStatus.notSet => (
          'NOT SET',
          'Road Tax Not Set',
          'Set Valid From & Valid To dates to track 30-day commercial road tax alerts.',
          c.textMuted,
          c.textMuted,
          PhosphorIconsRegular.receipt,
        ),
    };

    final hasAnyValue = vehicle?.roadTaxValidTo != null ||
        vehicle?.roadTaxValidFrom != null ||
        fromTrim.isNotEmpty ||
        toTrim.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const VehicleAppBarTitle(title: 'Road Tax (Commercial)'),
      ),
      body: TadrenRefreshIndicator(
        onRefresh: () async {
          await garage.loadGarage();
          if (!mounted) return;
          final refreshed = context.read<GarageProvider>().activeVehicle;
          if (refreshed != null) {
            setState(() => _syncFromVehicle(refreshed));
          }
        },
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
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: c.surfaceCard,
                      borderRadius: BorderRadius.circular(12),
                      border: (status == RoadTaxStatus.expiringSoon ||
                              status == RoadTaxStatus.expired)
                          ? Border.all(
                              color: statusColor.withOpacity(0.55),
                              width: 1,
                            )
                          : c.cardBoxBorder,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(statusIcon, color: statusColor, size: 24),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: (status == RoadTaxStatus.valid ||
                                          status == RoadTaxStatus.notSet)
                                      ? c.surfaceElevated
                                      : pillColor.withOpacity(0.14),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  pillLabel,
                                  style: AppTextStyles.mono(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: pillColor,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                statusTitle,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: status == RoadTaxStatus.notSet
                                      ? c.textPrimary
                                      : statusColor,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                statusSubtitle,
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
                            'Commercial Road Tax Validity',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          ResponsiveTwoFieldRow(
                            gap: 10,
                            left: CompactDateField(
                              controller: _validFromCtrl,
                              labelText: 'Valid From',
                              hintText: 'Optional',
                              onTap: () => _pickDate(_validFromCtrl),
                              onClear: () =>
                                  setState(() => _validFromCtrl.clear()),
                            ),
                            right: CompactDateField(
                              controller: _validToCtrl,
                              labelText: 'Valid To',
                              hintText: 'Expiry date',
                              onTap: () => _pickDate(_validToCtrl),
                              onClear: () =>
                                  setState(() => _validToCtrl.clear()),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Expiry reminders alert ${Vehicle.roadTaxExpiringSoonDays} days before the Valid To date.',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: c.textMuted,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              if (hasAnyValue) ...[
                                OutlinedButton(
                                  onPressed: _isSaving || vehicle == null
                                      ? null
                                      : _clearRoadTax,
                                  child: const Text('Clear'),
                                ),
                                const SizedBox(width: 10),
                              ],
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: _isSaving || vehicle == null
                                      ? null
                                      : () => _saveRoadTax(),
                                  icon: Icon(
                                    _isSaving
                                        ? PhosphorIconsRegular.clock
                                        : PhosphorIconsBold.check,
                                    size: 17,
                                  ),
                                  label: Text(
                                    _isSaving ? 'Saving...' : 'Save Road Tax',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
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
