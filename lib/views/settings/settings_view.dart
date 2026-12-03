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
import '../../theme/app_theme.dart';
import '../../widgets/custom_snackbar.dart';
import '../../widgets/fuel_type_manager_dialog.dart';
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
              child: Padding(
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
                      activeColor: Colors.white,
                      activeTrackColor: c.accentPrimary,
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
                        activeColor: Colors.white,
                        activeTrackColor: c.accentPrimary,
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
                        activeColor: Colors.white,
                        activeTrackColor: c.accentPrimary,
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
                        activeColor: Colors.white,
                        activeTrackColor: c.accentPrimary,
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

  void _showAccountSheet(AuthProvider auth) {
    final c = context.appColors;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        side: BorderSide(color: c.subtleBorder, width: 1),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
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
                Text('ACCOUNT', style: AppTextStyles.sectionHeader(c)),
                const SizedBox(height: 8),
                Text(
                  auth.userEmail,
                  style: AppTextStyles.mono(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 18),
                if (!auth.isGuest) ...[
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(sheetCtx);
                      _showSetPasswordDialog();
                    },
                    icon: Icon(
                      PhosphorIconsRegular.key,
                      size: 16,
                      color: c.textPrimary,
                    ),
                    label: const Text('Set Password'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(sheetCtx);
                    _showSignOutDialog();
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
                    padding: const EdgeInsets.symmetric(vertical: 13),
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
        title: const Text('Settings & Garage'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                'TADREN ${AppVersion.appVersion}',
                style: AppTextStyles.mono(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                  color: c.textMuted,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. THEME MODE (Cockpit | Swiss Light | System)
                Text('THEME MODE', style: AppTextStyles.sectionHeader(c)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _ThemeOptionTile(
                        icon: PhosphorIconsRegular.moon,
                        label: 'Cockpit',
                        selected: themeProv.themeMode == ThemeMode.dark,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          themeProv.setThemeMode(ThemeMode.dark);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ThemeOptionTile(
                        icon: PhosphorIconsRegular.sun,
                        label: 'Swiss Light',
                        selected: themeProv.themeMode == ThemeMode.light,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          themeProv.setThemeMode(ThemeMode.light);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ThemeOptionTile(
                        icon: PhosphorIconsRegular.gear,
                        label: 'System',
                        selected: themeProv.themeMode == ThemeMode.system,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          themeProv.setThemeMode(ThemeMode.system);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // 2. Compact Auto-Saving VEHICLE CUSTOMIZATION Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: c.surfaceCard,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.subtleBorder, width: 1),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'VEHICLE CUSTOMIZATION',
                              style: AppTextStyles.sectionHeader(c),
                            ),
                          ),
                          InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: _showAddVehicleDialog,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                              child: Text(
                                '+ Add Vehicle',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: c.mileageGreen,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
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
                                    value: garage.vehicles.any((v) =>
                                            v.id == garage.activeVehicle?.id)
                                        ? garage.activeVehicle!.id
                                        : garage.vehicles.first.id,
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      contentPadding: EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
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
                                            fontWeight: v.id ==
                                                    garage.activeVehicle?.id
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: c.textPrimary,
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                    onChanged: (selectedId) async {
                                      if (selectedId == null ||
                                          selectedId ==
                                              garage.activeVehicle?.id) {
                                        return;
                                      }
                                      final chosen =
                                          garage.vehicles.firstWhere(
                                        (v) => v.id == selectedId,
                                      );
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
                          const SizedBox(width: 6),
                          IconButton(
                            tooltip: 'Rename Vehicle',
                            visualDensity: VisualDensity.compact,
                            onPressed: _showRenameVehicleDialog,
                            icon: Icon(
                              PhosphorIconsRegular.pencilSimple,
                              size: 18,
                              color: c.textSecondary,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Delete Vehicle',
                            visualDensity: VisualDensity.compact,
                            onPressed: _showDeleteVehicleDialog,
                            icon: Icon(
                              PhosphorIconsRegular.trashSimple,
                              size: 18,
                              color: c.accentPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  ...AppTheme.vehiclePrimaryColors.entries
                                      .map((e) {
                                    final isSel = e.key == _selectedColor;
                                    return GestureDetector(
                                      onTap: () => _autoSaveCustomization(
                                        iconKey: _selectedIcon,
                                        colorKey: e.key,
                                      ),
                                      child: Container(
                                        margin: const EdgeInsets.only(right: 6),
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
                                    );
                                  }),
                                  if (!AppTheme.vehiclePrimaryColors
                                      .containsKey(_selectedColor))
                                    GestureDetector(
                                      onTap: () => showVehicleColorPickerDialog(
                                        context,
                                        currentColorKey: _selectedColor,
                                        onColorSelected: (newKey) =>
                                            _autoSaveCustomization(
                                          iconKey: _selectedIcon,
                                          colorKey: newKey,
                                        ),
                                      ),
                                      child: Container(
                                        margin: const EdgeInsets.only(right: 6),
                                        width: 19,
                                        height: 19,
                                        decoration: BoxDecoration(
                                          color: AppTheme.resolveVehicleColor(
                                            _selectedColor,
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
                                  Tooltip(
                                    message: 'Custom vehicle color',
                                    child: InkWell(
                                      key: const Key(
                                        'settings_custom_vehicle_color_btn',
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () => showVehicleColorPickerDialog(
                                        context,
                                        currentColorKey: _selectedColor,
                                        onColorSelected: (newKey) =>
                                            _autoSaveCustomization(
                                          iconKey: _selectedIcon,
                                          colorKey: newKey,
                                        ),
                                      ),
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
                                            width: 14,
                                            height: 14,
                                            decoration: BoxDecoration(
                                              color: c.surfaceElevated,
                                              shape: BoxShape.circle,
                                            ),
                                            child: Icon(
                                              PhosphorIconsBold.plus,
                                              size: 9,
                                              color: c.textPrimary,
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
                              final isSel = e.key == _selectedIcon;
                              return InkWell(
                                borderRadius: BorderRadius.circular(6),
                                onTap: () => _autoSaveCustomization(
                                  iconKey: e.key,
                                  colorKey: _selectedColor,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 3.5,
                                    vertical: 4,
                                  ),
                                  child: Icon(
                                    e.value,
                                    size: 17.5,
                                    color:
                                        isSel ? c.accentPrimary : c.textMuted,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 3. Single Consolidated Hairline-Divided Bottom Card
                Material(
                  color: c.surfaceCard,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: c.subtleBorder, width: 1),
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
                            height: 30,
                            child: Transform.scale(
                              scale: 0.85,
                              alignment: Alignment.centerRight,
                              child: Switch(
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                value: _notifPrefs.enabled,
                                activeColor: Colors.white,
                                activeTrackColor: c.accentPrimary,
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
                          key: const Key('settings_row_account'),
                          onTap: () => _showAccountSheet(auth),
                          title: 'Account',
                          subtitle: auth.userEmail,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                PhosphorIconsRegular.user,
                                size: 18,
                                color: c.textSecondary,
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                PhosphorIconsRegular.caretRight,
                                size: 14,
                                color: c.textMuted,
                              ),
                            ],
                          ),
                        ),
                        Divider(height: 1, color: c.subtleBorder),
                        _SettingsActionRow(
                          key: const Key('settings_row_guide'),
                          onTap: () => UserGuideSheet.show(context),
                          title: 'User Guide',
                          trailing: Icon(
                            PhosphorIconsRegular.caretRight,
                            size: 14,
                            color: c.textMuted,
                          ),
                        ),
                        Divider(height: 1, color: c.subtleBorder),
                        _SettingsActionRow(
                          key: const Key('settings_row_support'),
                          onTap: _launchSupportEmail,
                          title: 'Developer Support',
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                AppVersion.display,
                                style: AppTextStyles.mono(
                                  fontSize: 11,
                                  color: c.textMuted,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                PhosphorIconsRegular.caretRight,
                                size: 14,
                                color: c.textMuted,
                              ),
                            ],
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
                      maxLines: 1,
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
                        maxLines: 1,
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

class _ThemeOptionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeOptionTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? c.surfaceElevated : c.surfaceCard,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? c.accentPrimary : c.subtleBorder,
            width: selected ? 1.2 : 1.0,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected ? c.textPrimary : c.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
