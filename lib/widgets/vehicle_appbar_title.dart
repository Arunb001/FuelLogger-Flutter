import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import '../models/vehicle.dart';
import '../providers/garage_provider.dart';
import '../theme/app_theme.dart';
import 'custom_snackbar.dart';
import 'fuel_type_manager_dialog.dart';

/// Shared top-left AppBar title displaying `[title] • [Active Vehicle ▾]`
/// with an inline Cockpit vehicle switcher sheet across all vehicle-dependent pages.
class VehicleAppBarTitle extends StatelessWidget {
  final String title;
  final ValueChanged<Vehicle>? onSwitched;

  const VehicleAppBarTitle({
    super.key,
    required this.title,
    this.onSwitched,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final garage = context.watch<GarageProvider>();
    final active = garage.activeVehicle;
    final vehicles = garage.vehicles;

    if (active == null) {
      return Text(title);
    }

    final vColor = AppTheme.resolveVehicleColor(
      active.colorKey,
      fallback: c.accentPrimary,
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppTextStyles.displayFontFamily,
              fontSize: title.length > 15 ? 16 : 18,
              fontWeight: FontWeight.w700,
              color: c.textPrimary,
              letterSpacing: -0.25,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            '•',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: c.textMuted,
            ),
          ),
        ),
        Flexible(
          child: Material(
            color: c.surfaceCard,
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => showVehiclePickerSheet(
                context,
                garage: garage,
                vehicles: vehicles,
                active: active,
                onSwitched: onSwitched,
              ),
              child: Container(
                constraints: const BoxConstraints(minHeight: 30, maxWidth: 180),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: c.subtleBorder, width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6.5,
                      height: 6.5,
                      decoration: BoxDecoration(
                        color: vColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        active.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Icon(
                      PhosphorIconsRegular.caretDown,
                      size: 12,
                      color: c.textSecondary,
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

  static Future<void> showVehiclePickerSheet(
    BuildContext context, {
    required GarageProvider garage,
    required List<Vehicle> vehicles,
    required Vehicle active,
    ValueChanged<Vehicle>? onSwitched,
  }) async {
    HapticFeedback.selectionClick();
    final c = context.appColors;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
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
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Select Active Vehicle',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetCtx);
                        _showQuickAddDialog(context, garage, onSwitched: onSwitched);
                      },
                      icon: const Icon(PhosphorIconsRegular.plus, size: 16),
                      label: const Text('Add Vehicle'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: vehicles.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) {
                      final v = vehicles[idx];
                      final isSelected = v.id == active.id;
                      final color = AppTheme.resolveVehicleColor(
                        v.colorKey,
                        fallback: c.accentPrimary,
                      );
                      final icon = AppTheme.vehicleIcons[v.iconKey] ??
                          PhosphorIconsRegular.car;

                      return Material(
                        color: isSelected
                            ? c.surfaceElevated
                            : c.surfaceCard,
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () async {
                            HapticFeedback.selectionClick();
                            Navigator.pop(sheetCtx);
                            if (v.id != active.id) {
                              await garage.switchVehicle(v);
                              onSwitched?.call(v);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected
                                    ? c.accentPrimary
                                    : c.subtleBorder,
                                width: 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: color,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Icon(icon, size: 19, color: c.textSecondary),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    v.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                ),
                                if (isSelected) ...[
                                  InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: () {
                                      Navigator.pop(sheetCtx);
                                      showVehicleColorPickerDialog(
                                        context,
                                        currentColorKey: v.colorKey,
                                        onColorSelected: (newKey) => garage
                                            .updateCustomization(colorKey: newKey),
                                      );
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: Icon(
                                        PhosphorIconsRegular.palette,
                                        size: 16,
                                        color: c.textSecondary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Icon(
                                    PhosphorIconsRegular.checkCircle,
                                    color: c.accentPrimary,
                                    size: 18,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static Future<void> _showQuickAddDialog(
    BuildContext context,
    GarageProvider garage, {
    ValueChanged<Vehicle>? onSwitched,
  }) async {
    final c = context.appColors;
    final ctrl = TextEditingController();
    final createdName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surfaceCard,
        title: Text(
          'Add Vehicle',
          style: TextStyle(fontWeight: FontWeight.w700, color: c.textPrimary),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Vehicle Name',
            hintText: 'e.g. Honda City, Royal Enfield',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final clean = ctrl.text.trim();
              if (clean.isEmpty) return;
              Navigator.pop(ctx, clean);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (createdName != null && context.mounted) {
      final ok = await garage.addVehicle(createdName);
      if (context.mounted) {
        if (ok) {
          if (garage.activeVehicle != null) {
            onSwitched?.call(garage.activeVehicle!);
          }
          showCustomSnackBar(context, 'Added "$createdName"');
        } else {
          showCustomSnackBar(context, 'Could not add vehicle', isError: true);
        }
      }
    }
  }
}
