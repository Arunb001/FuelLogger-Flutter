import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/vehicle.dart';
import '../providers/garage_provider.dart';
import '../theme/app_theme.dart';
import 'custom_snackbar.dart';

/// Shared top-left AppBar title displaying `[title] • [Active Vehicle ▾]`
/// with an inline switcher modal across all vehicle-dependent pages (P8.1).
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

    final vColor = AppTheme.vehiclePrimaryColors[active.colorKey] ?? c.accentPrimary;
    final vIcon = AppTheme.vehicleIcons[active.iconKey] ?? Icons.directions_car_rounded;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: c.textPrimary,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            '•',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: c.textMuted,
            ),
          ),
        ),
        Flexible(
          child: Material(
            color: c.surfaceElevated,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => _showVehiclePicker(context, garage, vehicles, active),
              child: Container(
                constraints: const BoxConstraints(minHeight: 34, maxWidth: 185),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: context.isDarkTheme
                        ? vColor.withOpacity(0.28)
                        : c.subtleBorder,
                    width: 0.9,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(vIcon, size: 15, color: vColor),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        active.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 16,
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

  Future<void> _showVehiclePicker(
    BuildContext context,
    GarageProvider garage,
    List<Vehicle> vehicles,
    Vehicle active,
  ) async {
    HapticFeedback.selectionClick();
    final c = context.appColors;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
                          fontWeight: FontWeight.w800,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetCtx);
                        _showQuickAddDialog(context, garage);
                      },
                      icon: const Icon(Icons.add_rounded, size: 18),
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
                      final color = AppTheme.vehiclePrimaryColors[v.colorKey] ??
                          c.accentPrimary;
                      final icon = AppTheme.vehicleIcons[v.iconKey] ??
                          Icons.directions_car_rounded;

                      return Material(
                        color: isSelected
                            ? color.withOpacity(0.12)
                            : c.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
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
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSelected
                                    ? color.withOpacity(0.55)
                                    : c.subtleBorder,
                                width: isSelected ? 1.3 : 0.8,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: color.withOpacity(0.16),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(icon, size: 19, color: color),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    v.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: isSelected
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                ),
                                if (isSelected)
                                  Icon(
                                    Icons.check_circle_rounded,
                                    color: color,
                                    size: 20,
                                  ),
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

  Future<void> _showQuickAddDialog(
    BuildContext context,
    GarageProvider garage,
  ) async {
    final c = context.appColors;
    final ctrl = TextEditingController();
    final createdName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surfaceCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Add Vehicle',
          style: TextStyle(fontWeight: FontWeight.bold, color: c.textPrimary),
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
