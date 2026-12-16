import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../config/version.dart';
import '../../models/app_notification.dart';
import '../../providers/auth_provider.dart';
import '../../providers/garage_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/cache_service.dart';
import '../../services/notification_service.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/custom_snackbar.dart';
import '../../widgets/fuel_type_manager_dialog.dart';
import '../../widgets/user_avatar_widget.dart';
import '../auth/login_view.dart';
import 'user_guide_sheet.dart';

class SettingsView extends StatefulWidget {
  const SettingsView({super.key});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  String _selectedIcon = 'bike';
  String _selectedColor = 'red';
  String? _syncedVehicleId;
  NotificationPreferences _notifPrefs =
      CacheService.getNotificationPreferences();

  @override
  void initState() {
    super.initState();
    final garage = context.read<GarageProvider>();
    _syncVehicleFields(garage);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final garage = context.watch<GarageProvider>();
    final activeId = garage.activeVehicle?.id;
    if (activeId != null && activeId != _syncedVehicleId) {
      _syncVehicleFields(garage);
    }
  }

  void _syncVehicleFields(GarageProvider garage) {
    _syncedVehicleId = garage.activeVehicle?.id;
    _selectedIcon = garage.activeVehicle?.iconKey ?? 'bike';
    _selectedColor = garage.activeVehicle?.colorKey ?? 'red';
  }

  Future<void> _autoSaveCustomization({
    required String iconKey,
    required String colorKey,
  }) async {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedIcon = iconKey;
      _selectedColor = colorKey;
    });
    await context.read<GarageProvider>().updateCustomization(
          iconKey: iconKey,
          colorKey: colorKey,
        );
  }

  Future<void> _showManageVehiclesSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return Consumer<GarageProvider>(
          builder: (ctx, garage, _) {
            final c = ctx.appColors;
            final active = garage.activeVehicle;
            final selectedColor = active?.colorKey ?? _selectedColor;
            final selectedIcon = active?.iconKey ?? _selectedIcon;
            final isCommercial = active?.isCommercial ?? false;
            return SafeArea(
              top: false,
              child: Container(
                padding: EdgeInsets.fromLTRB(
                  18,
                  12,
                  18,
                  20 + MediaQuery.viewInsetsOf(ctx).bottom,
                ),
                decoration: BoxDecoration(
                  color: c.surfaceCard,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(20)),
                  border: Border(
                    top: BorderSide(color: c.subtleBorder, width: 1),
                  ),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 38,
                          height: 4,
                          decoration: BoxDecoration(
                            color: c.subtleBorder,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Vehicles & Garage',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: c.textPrimary,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: _showAddVehicleDialog,
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 44),
                            ),
                            icon: Icon(
                              PhosphorIconsBold.plus,
                              size: 14,
                              color: c.accentPrimary,
                            ),
                            label: Text(
                              'Add Vehicle',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: c.accentPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: garage.vehicles.isNotEmpty
                                ? DropdownButtonFormField<String>(
                                    isExpanded: true,
                                    icon: Icon(
                                      PhosphorIconsRegular.caretDown,
                                      size: 15,
                                      color: c.textSecondary,
                                    ),
                                    value: garage.vehicles
                                            .any((v) => v.id == active?.id)
                                        ? active!.id
                                        : garage.vehicles.first.id,
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      contentPadding: EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 12,
                                      ),
                                    ),
                                    items: garage.vehicles.map((v) {
                                      return DropdownMenuItem<String>(
                                        value: v.id,
                                        child: Text(
                                          v.name,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: v.id == active?.id
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: c.textPrimary,
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                    onChanged: (selectedId) async {
                                      if (selectedId == null ||
                                          selectedId == active?.id) {
                                        return;
                                      }
                                      final chosen = garage.vehicles
                                          .firstWhere((v) => v.id == selectedId);
                                      HapticFeedback.selectionClick();
                                      await garage.switchVehicle(chosen);
                                      if (mounted) {
                                        setState(
                                            () => _syncVehicleFields(garage));
                                      }
                                    },
                                  )
                                : Text(
                                    garage.activeVehicleName,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: c.textPrimary,
                                    ),
                                  ),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            tooltip: 'Rename Vehicle',
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            onPressed: _showRenameVehicleDialog,
                            icon: Icon(
                              PhosphorIconsRegular.pencilSimple,
                              size: 18,
                              color: c.textSecondary,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Delete Vehicle',
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            onPressed: _showDeleteVehicleDialog,
                            icon: Icon(
                              PhosphorIconsRegular.trashSimple,
                              size: 18,
                              color: c.accentPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  ...AppTheme.vehiclePrimaryColors.entries
                                      .map((e) {
                                    final isSel = e.key == selectedColor;
                                    return InkWell(
                                      borderRadius: BorderRadius.circular(14),
                                      onTap: () => _autoSaveCustomization(
                                        iconKey: selectedIcon,
                                        colorKey: e.key,
                                      ),
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          minWidth: 26,
                                          minHeight: 48,
                                        ),
                                        child: Center(
                                          child: Container(
                                            width: 19,
                                            height: 19,
                                            decoration: BoxDecoration(
                                              color: e.value,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: isSel
                                                    ? c.textPrimary
                                                    : Colors.transparent,
                                                width: 2.0,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
                                  if (!AppTheme.vehiclePrimaryColors
                                      .containsKey(selectedColor))
                                    InkWell(
                                      borderRadius: BorderRadius.circular(14),
                                      onTap: () => showVehicleColorPickerDialog(
                                        ctx,
                                        currentColorKey: selectedColor,
                                        onColorSelected: (newKey) =>
                                            _autoSaveCustomization(
                                          iconKey: selectedIcon,
                                          colorKey: newKey,
                                        ),
                                      ),
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          minWidth: 26,
                                          minHeight: 48,
                                        ),
                                        child: Center(
                                          child: Container(
                                            width: 19,
                                            height: 19,
                                            decoration: BoxDecoration(
                                              color:
                                                  AppTheme.resolveVehicleColor(
                                                selectedColor,
                                                fallback: c.accentPrimary,
                                              ),
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: c.textPrimary,
                                                width: 2.0,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  Tooltip(
                                    message: 'Custom vehicle color',
                                    child: InkWell(
                                      key: const Key(
                                        'settings_custom_vehicle_color_btn',
                                      ),
                                      borderRadius: BorderRadius.circular(14),
                                      onTap: () => showVehicleColorPickerDialog(
                                        ctx,
                                        currentColorKey: selectedColor,
                                        onColorSelected: (newKey) =>
                                            _autoSaveCustomization(
                                          iconKey: selectedIcon,
                                          colorKey: newKey,
                                        ),
                                      ),
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          minWidth: 28,
                                          minHeight: 48,
                                        ),
                                        child: Center(
                                          child: Container(
                                            width: 20,
                                            height: 20,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              gradient: const SweepGradient(
                                                colors: [
                                                  Color(0xFFE63946),
                                                  Color(0xFFFFB020),
                                                  Color(0xFF3DDC84),
                                                  Color(0xFF3B82F6),
                                                  Color(0xFFC084FC),
                                                  Color(0xFFE63946),
                                                ],
                                              ),
                                              border: Border.all(
                                                color: c.subtleBorder,
                                                width: 1,
                                              ),
                                            ),
                                            child: Center(
                                              child: Container(
                                                width: 13,
                                                height: 13,
                                                decoration: BoxDecoration(
                                                  color: c.surfaceElevated,
                                                  shape: BoxShape.circle,
                                                ),
                                                child: Icon(
                                                  PhosphorIconsBold.plus,
                                                  size: 8.5,
                                                  color: c.textPrimary,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: AppTheme.vehicleIcons.entries.map((e) {
                              final isSel = e.key == selectedIcon;
                              return InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => _autoSaveCustomization(
                                  iconKey: e.key,
                                  colorKey: selectedColor,
                                ),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minWidth: 26,
                                    minHeight: 48,
                                  ),
                                  child: Center(
                                    child: Icon(
                                      e.value,
                                      size: 18,
                                      color:
                                          isSel ? c.accentPrimary : c.textMuted,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: c.surfaceElevated,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: c.subtleBorder),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Commercial Vehicle',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Shows Road Tax & Permits in Documents',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: c.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Switch(
                              key: const Key('vehicle_commercial_switch'),
                              activeThumbColor: Colors.white,
                              activeTrackColor: c.accentPrimary,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.padded,
                              value: isCommercial,
                              onChanged: (val) async {
                                HapticFeedback.selectionClick();
                                await garage.setActiveVehicleCommercial(val);
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showAddVehicleDialog() async {
    final c = context.appColors;
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: c.subtleBorder, width: 1),
        ),
        title: const Text(
          'Add Vehicle',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Vehicle Name *',
            hintText: 'e.g. KTM Duke 390',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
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

    if (name == null || !mounted) return;
    final garage = context.read<GarageProvider>();
    final ok = await garage.addVehicle(name);
    if (!mounted) return;

    if (ok) {
      setState(() => _syncVehicleFields(garage));
      showCustomSnackBar(context, 'New vehicle \'$name\' created!');
    } else {
      showCustomSnackBar(context, 'Failed to create vehicle.', isError: true);
    }
  }

  Future<void> _showRenameVehicleDialog() async {
    final c = context.appColors;
    final garage = context.read<GarageProvider>();
    final ctrl = TextEditingController(text: garage.activeVehicleName);
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: c.subtleBorder, width: 1),
        ),
        title: const Text(
          'Rename Vehicle',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Vehicle Nickname *',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () {
              final clean = ctrl.text.trim();
              if (clean.isEmpty) return;
              Navigator.pop(ctx, clean);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (newName == null || !mounted) return;
    await garage.renameActiveVehicle(newName);
    if (mounted) {
      showCustomSnackBar(context, 'Vehicle renamed to \'$newName\'');
    }
  }

  void _showDeleteVehicleDialog() {
    final c = context.appColors;
    final garage = context.read<GarageProvider>();
    if (garage.vehicles.length <= 1) {
      showCustomSnackBar(
        context,
        'Garage safeguard: You must have at least 1 vehicle.',
        isError: true,
      );
      return;
    }

    final target = garage.activeVehicle;
    if (target == null) return;

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: c.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: c.subtleBorder, width: 1),
          ),
          title: Text(
            'Delete Vehicle?',
            style: TextStyle(color: c.accentPrimary, fontWeight: FontWeight.w700),
          ),
          content: Text(
            'Permanently delete \'${target.name}\' and all its fill-up logs? This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                final ok = await garage.deleteVehicle(target);
                if (mounted && ok) {
                  setState(() => _syncVehicleFields(garage));
                  showCustomSnackBar(context, 'Vehicle deleted.');
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: c.accentPrimary,
                foregroundColor: Colors.white,
              ),
              child: const Text(
                'Delete Permanently',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showNotificationsSheet() {
    final c = context.appColors;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        side: BorderSide(color: c.subtleBorder, width: 1),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: c.subtleBorder,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Text(
                      'NOTIFICATION PREFERENCES',
                      style: AppTextStyles.sectionHeader(c),
                    ),
                    const SizedBox(height: 10),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Enable Notifications'),
                      subtitle: const Text(
                        'Master switch for reminders, milestones & updates',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: _notifPrefs.enabled,
                      onChanged: (val) async {
                        final next = _notifPrefs.copyWith(enabled: val);
                        setState(() => _notifPrefs = next);
                        setSheetState(() {});
                        await NotificationService.applyPreferences(next);
                      },
                    ),
                    if (_notifPrefs.enabled) ...[
                      Divider(color: c.subtleBorder, height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Service Due Reminders'),
                        subtitle: const Text(
                          'Alert when maintenance or PUC is due soon',
                          style: TextStyle(fontSize: 12),
                        ),
                        value: _notifPrefs.serviceDueReminders,
                        onChanged: (val) async {
                          final next = _notifPrefs.copyWith(
                            serviceDueReminders: val,
                          );
                          setState(() => _notifPrefs = next);
                          setSheetState(() {});
                          await NotificationService.applyPreferences(next);
                        },
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Fill-Up Nudge (${_notifPrefs.fillUpNudgeDays}d idle)',
                        ),
                        subtitle: const Text(
                          'Gentle check-in if no fill-up logged in 2 weeks',
                          style: TextStyle(fontSize: 12),
                        ),
                        value: _notifPrefs.fillUpNudge,
                        onChanged: (val) async {
                          final next = _notifPrefs.copyWith(fillUpNudge: val);
                          setState(() => _notifPrefs = next);
                          setSheetState(() {});
                          await NotificationService.applyPreferences(next);
                        },
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Milestones & Wishes'),
                        subtitle: const Text(
                          'Odometer milestones and occasional festive wishes',
                          style: TextStyle(fontSize: 12),
                        ),
                        value: _notifPrefs.wishesAndTips &&
                            _notifPrefs.milestones,
                        onChanged: (val) async {
                          final next = _notifPrefs.copyWith(
                            wishesAndTips: val,
                            milestones: val,
                          );
                          setState(() => _notifPrefs = next);
                          setSheetState(() {});
                          await NotificationService.applyPreferences(next);
                        },
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showEditProfileSheet() {
    final c = context.appColors;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: c.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        side: BorderSide(color: c.subtleBorder, width: 1),
      ),
      builder: (_) => _ProfileEditorSheet(
        onSetPassword: _showSetPasswordDialog,
        onSignOut: _showSignOutDialog,
      ),
    );
  }

  void _showAboutTadrenSheet() {
    final c = context.appColors;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: c.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        side: BorderSide(color: c.subtleBorder, width: 1),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 18),
                    decoration: BoxDecoration(
                      color: c.subtleBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.asset(
                      'assets/logo.png',
                      width: 68,
                      height: 68,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: 68,
                        height: 68,
                        color: c.surfaceElevated,
                        child: Icon(
                          PhosphorIconsRegular.gasPump,
                          color: c.accentPrimary,
                          size: 32,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Center(
                  child: Text(
                    AppVersion.display,
                    style: AppTextStyles.mono(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Center(
                  child: Text(
                    'Every run leaves a mark.',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: c.accentPrimary,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Precision fuel, mileage cycle, and maintenance cockpit built for riders, daily commuters, and multi-vehicle fleets — fast offline entry with automatic cloud sync.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: c.textSecondary,
                  ),
                ),
                const SizedBox(height: 18),
                Material(
                  color: c.surfaceElevated,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: c.cardBorderSide,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Column(
                      children: [
                        _SettingsActionRow(
                          key: const Key('about_row_guide'),
                          onTap: () {
                            Navigator.pop(sheetCtx);
                            UserGuideSheet.show(context);
                          },
                          title: 'User Guide',
                          trailing: Icon(
                            PhosphorIconsRegular.caretRight,
                            size: 14,
                            color: c.textMuted,
                          ),
                        ),
                        Divider(height: 1, color: c.subtleBorder),
                        _SettingsActionRow(
                          key: const Key('about_row_support'),
                          onTap: () {
                            Navigator.pop(sheetCtx);
                            _launchSupportEmail();
                          },
                          title: 'Developer Support',
                          subtitle: 'arunbaalajiabs@gmail.com',
                          trailing: Icon(
                            PhosphorIconsRegular.caretRight,
                            size: 14,
                            color: c.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showSetPasswordDialog() {
    final c = context.appColors;
    final pwCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: c.surfaceCard,
          title: Row(
            children: [
              Icon(PhosphorIconsRegular.key, color: c.costAmber, size: 20),
              const SizedBox(width: 8),
              const Text(
                'Set Account Password',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Set a password to sign in on any device without checking your email inbox.',
                style: TextStyle(fontSize: 12, color: c.textSecondary),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: pwCtrl,
                obscureText: true,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'New Password',
                  hintText: 'Min 6 characters',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
            ),
            ElevatedButton(
              onPressed: () async {
                final pw = pwCtrl.text.trim();
                if (pw.length < 6) {
                  showCustomSnackBar(
                    context,
                    'Password must be at least 6 characters.',
                    isError: true,
                  );
                  return;
                }
                Navigator.pop(ctx);
                final ok =
                    await context.read<AuthProvider>().updatePassword(pw);
                if (mounted) {
                  if (ok) {
                    showCustomSnackBar(
                      context,
                      'Password updated successfully!',
                    );
                  } else {
                    showCustomSnackBar(
                      context,
                      'Failed to update password.',
                      isError: true,
                    );
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: c.accentPrimary,
                foregroundColor: Colors.white,
              ),
              child: const Text(
                'Save Password',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showSignOutDialog() {
    final c = context.appColors;
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: c.surfaceCard,
          title: const Text(
            'Sign Out?',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          content: const Text('Are you sure you want to sign out of Tadren?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                context.read<GarageProvider>().resetOnSignOut();
                await context.read<AuthProvider>().signOut();
                if (mounted) {
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const LoginView()),
                    (route) => false,
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: c.accentPrimary,
                foregroundColor: Colors.white,
              ),
              child: const Text(
                'Sign Out',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _launchSupportEmail() async {
    final String subject =
        Uri.encodeComponent('Tadren: Support & Feedback').replaceAll('+', '%20');
    final Uri emailLaunchUri =
        Uri.parse('mailto:arunbaalajiabs@gmail.com?subject=$subject');
    try {
      await launchUrl(emailLaunchUri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        showCustomSnackBar(
          context,
          'Could not open mail app. Support email: arunbaalajiabs@gmail.com',
          isError: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final garage = context.watch<GarageProvider>();
    final auth = context.watch<AuthProvider>();
    final themeProv = context.watch<ThemeProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Account & Settings'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 0. Top Account Profile Card
                Material(
                  color: c.surfaceCard,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    key: const Key('settings_top_account_card'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: _showEditProfileSheet,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: c.cardBoxBorder,
                      ),
                      child: Row(
                        children: [
                          UserAvatarWidget(
                            displayName: auth.displayName,
                            avatarUrl: auth.avatarUrl,
                            isGuest: auth.isGuest,
                            size: 52,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  auth.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: c.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  auth.userEmail,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.mono(
                                    fontSize: 11.5,
                                    color: c.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            PhosphorIconsRegular.caretRight,
                            size: 16,
                            color: c.textMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // 1. THEME MODE (Light | Dark | System) + Black Mode
                Text('THEME MODE', style: AppTextStyles.sectionHeader(c)),
                const SizedBox(height: 6),
                Material(
                  color: c.surfaceCard,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: c.cardBorderSide,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 8, 8, 2),
                          child: IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: _ThemeOptionTile(
                                    key: const Key('settings_theme_light'),
                                    icon: PhosphorIconsRegular.sun,
                                    label: 'Light',
                                    selected: themeProv.themeMode ==
                                        ThemeMode.light,
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      themeProv.setThemeMode(ThemeMode.light);
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _ThemeOptionTile(
                                    key: const Key('settings_theme_dark'),
                                    icon: PhosphorIconsRegular.moon,
                                    label: 'Dark',
                                    selected:
                                        themeProv.themeMode == ThemeMode.dark,
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      themeProv.setThemeMode(ThemeMode.dark);
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _ThemeOptionTile(
                                    key: const Key('settings_theme_system'),
                                    icon: PhosphorIconsRegular.gear,
                                    label: 'System',
                                    selected: themeProv.themeMode ==
                                        ThemeMode.system,
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      themeProv.setThemeMode(ThemeMode.system);
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        _BlackModeRow(
                          canUseBlackMode: themeProv.isEffectivelyDark(context),
                          isBlackMode: themeProv.isBlackMode,
                          onToggle: (enabled) {
                            HapticFeedback.selectionClick();
                            themeProv.setBlackMode(enabled);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // 2. Compact Vehicles & Garage Action Row
                Material(
                  color: c.surfaceCard,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: c.cardBorderSide,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: _SettingsActionRow(
                      key: const Key('settings_row_vehicles'),
                      title: 'Vehicles & Garage',
                      subtitle:
                          '${garage.activeVehicleName} • ${garage.vehicles.length} ${garage.vehicles.length == 1 ? 'vehicle' : 'vehicles'}${garage.activeVehicle?.isCommercial == true ? ' • Commercial' : ''}',
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            AppTheme.vehicleIcons[garage.activeVehicle?.iconKey] ??
                                PhosphorIconsRegular.car,
                            size: 18,
                            color: AppTheme.resolveVehicleColor(
                              garage.activeVehicle?.colorKey ?? _selectedColor,
                              fallback: c.accentPrimary,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            PhosphorIconsRegular.caretRight,
                            size: 16,
                            color: c.textMuted,
                          ),
                        ],
                      ),
                      onTap: _showManageVehiclesSheet,
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // 3. Consolidated 2-Row Hairline-Divided Bottom Card
                Material(
                  color: c.surfaceCard,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: c.cardBorderSide,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Column(
                      children: [
                        _SettingsActionRow(
                          key: const Key('settings_row_notifications'),
                          onTap: _showNotificationsSheet,
                          title: 'Notifications & Reminders',
                          trailing: SizedBox(
                            height: 36,
                            child: Transform.scale(
                              scale: 0.85,
                              alignment: Alignment.centerRight,
                              child: Switch(
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                value: _notifPrefs.enabled,
                                onChanged: (val) async {
                                  final next =
                                      _notifPrefs.copyWith(enabled: val);
                                  setState(() => _notifPrefs = next);
                                  await NotificationService.applyPreferences(
                                    next,
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                        Divider(height: 1, color: c.subtleBorder),
                        _SettingsActionRow(
                          key: const Key('settings_row_about'),
                          onTap: _showAboutTadrenSheet,
                          title: 'About Tadren',
                          trailing: Icon(
                            PhosphorIconsRegular.caretRight,
                            size: 14,
                            color: c.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsActionRow extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget trailing;
  final VoidCallback onTap;

  const _SettingsActionRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 58),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.mono(
                          fontSize: 11.5,
                          color: c.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}

class _BlackModeRow extends StatelessWidget {
  final bool canUseBlackMode;
  final bool isBlackMode;
  final ValueChanged<bool> onToggle;

  const _BlackModeRow({
    required this.canUseBlackMode,
    required this.isBlackMode,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final row = InkWell(
      key: const Key('settings_row_black_mode'),
      onTap: canUseBlackMode ? () => onToggle(!isBlackMode) : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 50),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  'Black Mode',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: canUseBlackMode ? c.textPrimary : c.textMuted,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Switch(
                key: const Key('settings_switch_black_mode'),
                materialTapTargetSize: MaterialTapTargetSize.padded,
                value: isBlackMode,
                onChanged: canUseBlackMode ? onToggle : null,
              ),
            ],
          ),
        ),
      ),
    );

    if (canUseBlackMode) return row;
    return Tooltip(
      message: 'Switch to Dark or System dark to use Black Mode',
      triggerMode: TooltipTriggerMode.tap,
      child: row,
    );
  }
}

class _ThemeOptionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeOptionTile({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? c.surfaceElevated : c.canvasBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? c.accentPrimary : c.subtleBorder,
              width: selected ? 1.2 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 19,
                color: selected ? c.accentPrimary : c.textMuted,
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? c.textPrimary : c.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileEditorSheet extends StatefulWidget {
  final VoidCallback onSetPassword;
  final VoidCallback onSignOut;

  const _ProfileEditorSheet({
    required this.onSetPassword,
    required this.onSignOut,
  });

  @override
  State<_ProfileEditorSheet> createState() => _ProfileEditorSheetState();
}

class _ProfileEditorSheetState extends State<_ProfileEditorSheet> {
  late final TextEditingController _nameCtrl;
  Uint8List? _pendingRawPhoto;
  Uint8List? _pendingPreviewBytes;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    _nameCtrl = TextEditingController(
      text: auth.displayName == 'Guest Rider' ? '' : auth.displayName,
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final files = await FilePicker.pickFiles(type: FileType.image);
      if (files.isEmpty) return;
      final raw = await files.first.xFile.readAsBytes();
      if (raw.isEmpty) return;
      final preview = SupabaseService.compressAndCropAvatar(raw);
      if (!mounted) return;
      if (preview == null) {
        showCustomSnackBar(
          context,
          'Could not process selected image.',
          isError: true,
        );
        return;
      }
      setState(() {
        _pendingRawPhoto = raw;
        _pendingPreviewBytes = preview;
      });
    } catch (_) {
      if (mounted) {
        showCustomSnackBar(
          context,
          'Unable to open image picker.',
          isError: true,
        );
      }
    }
  }

  Future<void> _saveProfile() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    final auth = context.read<AuthProvider>();
    final ok = await auth.updateProfile(
      customName: _nameCtrl.text.trim(),
      newAvatarRawBytes: _pendingRawPhoto,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      Navigator.pop(context);
      showCustomSnackBar(context, 'Profile updated!');
    } else {
      showCustomSnackBar(
        context,
        auth.errorMessage.isNotEmpty
            ? auth.errorMessage
            : 'Could not save profile changes.',
        isError: true,
      );
    }
  }

  Future<void> _resetToDefault() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    final auth = context.read<AuthProvider>();
    await auth.resetProfile();
    if (!mounted) return;
    setState(() {
      _saving = false;
      _pendingRawPhoto = null;
      _pendingPreviewBytes = null;
      _nameCtrl.text =
          auth.displayName == 'Guest Rider' ? '' : auth.displayName;
    });
    showCustomSnackBar(context, 'Profile reset to account default.');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final auth = context.watch<AuthProvider>();
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 20 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: c.subtleBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text('ACCOUNT & PROFILE', style: AppTextStyles.sectionHeader(c)),
              const SizedBox(height: 14),
              Row(
                children: [
                  _pendingPreviewBytes != null
                      ? Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: c.accentPrimary,
                              width: 1.5,
                            ),
                            image: DecorationImage(
                              image: MemoryImage(_pendingPreviewBytes!),
                              fit: BoxFit.cover,
                            ),
                          ),
                        )
                      : UserAvatarWidget(
                          displayName: auth.displayName,
                          avatarUrl: auth.avatarUrl,
                          isGuest: auth.isGuest,
                          size: 64,
                        ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          auth.userEmail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.mono(
                            fontSize: 12,
                            color: c.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          key: const Key('profile_change_photo_btn'),
                          onPressed: auth.isGuest || _saving ? null : _pickPhoto,
                          icon: const Icon(
                            PhosphorIconsRegular.camera,
                            size: 15,
                          ),
                          label: Text(
                            auth.isGuest
                                ? 'Sign in to upload photo'
                                : 'Change Photo',
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            minimumSize: const Size(0, 48),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                key: const Key('profile_display_name_input'),
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Display Name',
                  hintText: 'Enter name shown on Home & Settings',
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('profile_reset_default_btn'),
                      onPressed: _saving ? null : _resetToDefault,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 12,
                        ),
                      ),
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Reset to Default'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      key: const Key('profile_save_btn'),
                      onPressed: _saving ? null : _saveProfile,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: c.accentPrimary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 12,
                        ),
                      ),
                      child: Text(
                        _saving ? 'Saving...' : 'Save',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Divider(height: 1, color: c.subtleBorder),
              const SizedBox(height: 14),
              if (!auth.isGuest) ...[
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onSetPassword();
                  },
                  icon: Icon(
                    PhosphorIconsRegular.key,
                    size: 16,
                    color: c.textPrimary,
                  ),
                  label: const Text('Set Password'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  widget.onSignOut();
                },
                icon: const Icon(
                  PhosphorIconsRegular.signOut,
                  size: 16,
                  color: Colors.white,
                ),
                label: Text(
                  auth.isGuest ? 'Exit Guest Mode' : 'Sign Out',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: c.accentPrimary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
