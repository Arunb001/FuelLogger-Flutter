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
import '../auth/login_view.dart';
import 'user_guide_sheet.dart';

class SettingsView extends StatefulWidget {
  const SettingsView({super.key});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  final _renameController = TextEditingController();
  final _addVehicleController = TextEditingController();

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
    _renameController.text = garage.activeVehicleName;
    _selectedIcon = garage.activeVehicle?.iconKey ?? 'bike';
    _selectedColor = garage.activeVehicle?.colorKey ?? 'red';
  }

  @override
  void dispose() {
    _renameController.dispose();
    _addVehicleController.dispose();
    super.dispose();
  }

  Future<void> _saveCustomization() async {
    final garage = context.read<GarageProvider>();
    final newName = _renameController.text.trim();

    if (newName.isNotEmpty) {
      await garage.renameActiveVehicle(newName);
    }

    await garage.updateCustomization(
      iconKey: _selectedIcon,
      colorKey: _selectedColor,
    );

    if (mounted) {
      _renameController.text = garage.activeVehicleName;
      showCustomSnackBar(context, 'Vehicle customization saved!');
    }
  }

  Future<void> _addNewVehicle() async {
    final garage = context.read<GarageProvider>();
    final name = _addVehicleController.text.trim();
    if (name.isEmpty) return;

    final ok = await garage.addVehicle(name);
    if (!mounted) return;

    if (ok) {
      _addVehicleController.clear();
      _renameController.text = garage.activeVehicleName;
      setState(() {
        _selectedIcon = garage.activeVehicle?.iconKey ?? 'bike';
        _selectedColor = garage.activeVehicle?.colorKey ?? 'red';
      });
      showCustomSnackBar(context, 'New vehicle \'$name\' created!');
    } else {
      showCustomSnackBar(context, 'Failed to create vehicle.', isError: true);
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
                  _renameController.text = garage.activeVehicleName;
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
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Theme Mode (Cockpit | Swiss Light | System)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: c.surfaceCard,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.subtleBorder, width: 1),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            PhosphorIconsRegular.sun,
                            color: c.distanceBlue,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Theme Mode',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: c.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _ThemeOptionTile(
                              mode: ThemeMode.system,
                              label: 'System',
                              selected:
                                  themeProv.themeMode == ThemeMode.system,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                themeProv.setThemeMode(ThemeMode.system);
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _ThemeOptionTile(
                              mode: ThemeMode.light,
                              label: 'Swiss Light',
                              selected: themeProv.themeMode == ThemeMode.light,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                themeProv.setThemeMode(ThemeMode.light);
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _ThemeOptionTile(
                              mode: ThemeMode.dark,
                              label: 'Cockpit',
                              selected: themeProv.themeMode == ThemeMode.dark,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                themeProv.setThemeMode(ThemeMode.dark);
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // 2. Vehicle Customization
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: c.surfaceCard,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.subtleBorder, width: 1),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            PhosphorIconsRegular.slidersHorizontal,
                            color: c.accentPrimary,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Vehicle Customization',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: c.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (garage.vehicles.isNotEmpty) ...[
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: garage.vehicles.any(
                                  (v) => v.id == garage.activeVehicle?.id)
                              ? garage.activeVehicle!.id
                              : garage.vehicles.first.id,
                          decoration: const InputDecoration(
                            labelText: 'Select Vehicle',
                            prefixIcon:
                                Icon(PhosphorIconsRegular.car, size: 18),
                          ),
                          items: garage.vehicles.map((v) {
                            final vIcon = AppTheme.vehicleIcons[v.iconKey] ??
                                PhosphorIconsRegular.motorcycle;
                            final vColor =
                                AppTheme.vehiclePrimaryColors[v.colorKey] ??
                                    c.accentPrimary;
                            return DropdownMenuItem<String>(
                              value: v.id,
                              child: Row(
                                children: [
                                  Icon(vIcon, size: 17, color: vColor),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      v.name,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontWeight: v.id ==
                                                garage.activeVehicle?.id
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: (selectedId) async {
                            if (selectedId == null ||
                                selectedId == garage.activeVehicle?.id) {
                              return;
                            }
                            final chosen = garage.vehicles.firstWhere(
                              (v) => v.id == selectedId,
                            );
                            HapticFeedback.selectionClick();
                            await garage.switchVehicle(chosen);
                            if (mounted) {
                              setState(() => _syncVehicleFields(garage));
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                      ],
                      TextField(
                        controller: _renameController,
                        decoration: const InputDecoration(
                          labelText: 'Vehicle Nickname',
                          prefixIcon: Icon(
                            PhosphorIconsRegular.pencilSimple,
                            size: 18,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Vehicle Type Icon',
                        style: TextStyle(fontSize: 12, color: c.textSecondary),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: AppTheme.vehicleIcons.entries.map((e) {
                          final isSel = e.key == _selectedIcon;
                          return ChoiceChip(
                            label: Icon(
                              e.value,
                              size: 19,
                              color: isSel ? Colors.white : c.textSecondary,
                            ),
                            selected: isSel,
                            selectedColor: c.accentPrimary,
                            backgroundColor: c.surfaceElevated,
                            onSelected: (_) =>
                                setState(() => _selectedIcon = e.key),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Vehicle Marker Color',
                        style: TextStyle(fontSize: 12, color: c.textSecondary),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: AppTheme.vehiclePrimaryColors.entries.map((e) {
                          final isSel = e.key == _selectedColor;
                          return GestureDetector(
                            onTap: () =>
                                setState(() => _selectedColor = e.key),
                            child: Container(
                              margin: const EdgeInsets.only(right: 10),
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: e.value,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isSel
                                      ? c.textPrimary
                                      : Colors.transparent,
                                  width: 2.2,
                                ),
                              ),
                              child: isSel
                                  ? const Icon(
                                      PhosphorIconsBold.check,
                                      size: 14,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _saveCustomization,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: c.accentPrimary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                        ),
                        child: const Center(
                          child: Text(
                            'Save Customization',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                            ),
                          ),
                        ),
                      ),
                      Divider(color: c.subtleBorder, height: 26),
                      Text(
                        'Add New Vehicle',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _addVehicleController,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                labelText: 'New Vehicle Name',
                                hintText: 'e.g. KTM Duke 390',
                                prefixIcon: Icon(
                                  PhosphorIconsRegular.plusCircle,
                                  size: 18,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton(
                            onPressed: _addNewVehicle,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: c.mileageGreen,
                              foregroundColor: context.isDarkTheme
                                  ? const Color(0xFF0B0B0C)
                                  : Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                            ),
                            child: const Text(
                              'Create',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: c.accentPrimary.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: c.accentPrimary.withOpacity(0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Delete Current Vehicle',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: c.accentPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Remove \'${garage.activeVehicleName}\' permanently',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: c.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            OutlinedButton(
                              onPressed: _showDeleteVehicleDialog,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: c.accentPrimary,
                                side: BorderSide(color: c.accentPrimary),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                              ),
                              child: const Text(
                                'Delete',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // 3. Notifications & Reminders
                Material(
                  color: c.surfaceCard,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: c.subtleBorder, width: 1),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              PhosphorIconsRegular.bellRinging,
                              color: c.mileageGreen,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Notifications & Reminders',
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: c.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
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
                            await NotificationService.applyPreferences(next);
                          },
                        ),
                        if (_notifPrefs.enabled) ...[
                          Divider(color: c.subtleBorder, height: 10),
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
                              final next =
                                  _notifPrefs.copyWith(fillUpNudge: val);
                              setState(() => _notifPrefs = next);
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
                              await NotificationService.applyPreferences(next);
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // 4. Account
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: c.surfaceCard,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.subtleBorder, width: 1),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            PhosphorIconsRegular.user,
                            color: c.distanceBlue,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Account',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: c.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Email: ${auth.userEmail}',
                        style: AppTextStyles.mono(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: c.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          if (!auth.isGuest)
                            OutlinedButton.icon(
                              onPressed: _showSetPasswordDialog,
                              icon: Icon(
                                PhosphorIconsRegular.key,
                                size: 16,
                                color: c.textPrimary,
                              ),
                              label: const Text('Set Password'),
                            ),
                          ElevatedButton.icon(
                            onPressed: _showSignOutDialog,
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
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // 5. User Guide & FAQs
                Material(
                  color: c.surfaceCard,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => UserGuideSheet.show(context),
                    child: Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.subtleBorder, width: 1),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: c.mileageGreen.withOpacity(0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              PhosphorIconsRegular.bookOpenText,
                              color: c.mileageGreen,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 13),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'User Guide & FAQs',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: c.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Rules for full/half tanks, odometer, edits & CSV',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: c.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            PhosphorIconsRegular.caretRight,
                            size: 15,
                            color: c.textMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // 6. Developer Support
                Material(
                  color: c.surfaceCard,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _launchSupportEmail,
                    child: Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.subtleBorder, width: 1),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: c.costAmber.withOpacity(0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              PhosphorIconsRegular.envelope,
                              color: c.costAmber,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 13),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Developer Support',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: c.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'arunbaalajiabs@gmail.com',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: c.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _launchSupportEmail,
                            icon: Icon(
                              PhosphorIconsRegular.arrowSquareOut,
                              size: 14,
                              color: c.accentPrimary,
                            ),
                            label: Text(
                              'Email',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: c.accentPrimary,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(
                                color: c.accentPrimary.withOpacity(0.5),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 7,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),

                Center(
                  child: Text(
                    AppVersion.display,
                    style: AppTextStyles.mono(
                      fontSize: 12,
                      color: c.textMuted,
                      fontWeight: FontWeight.w500,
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

class _ThemeOptionTile extends StatelessWidget {
  final ThemeMode mode;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeOptionTile({
    required this.mode,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final activeBorder = c.accentPrimary;

    return InkWell(
      borderRadius: BorderRadius.circular(11),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
        decoration: BoxDecoration(
          color: selected
              ? activeBorder.withOpacity(0.10)
              : c.surfaceElevated,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: selected ? activeBorder : c.subtleBorder,
            width: selected ? 1.4 : 1.0,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ThemeMiniPreview(mode: mode),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected) ...[
                  Icon(
                    PhosphorIconsRegular.checkCircle,
                    size: 13.5,
                    color: activeBorder,
                  ),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: selected ? activeBorder : c.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeMiniPreview extends StatelessWidget {
  final ThemeMode mode;

  const _ThemeMiniPreview({required this.mode});

  @override
  Widget build(BuildContext context) {
    if (mode == ThemeMode.system) {
      return Container(
        width: 44,
        height: 28,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: context.appColors.subtleBorder),
        ),
        child: Row(
          children: [
            Expanded(
              child: Container(
                color: const Color(0xFFF4F4F0),
                alignment: Alignment.center,
                child: Container(
                  width: 9,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD62839),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Container(
                color: const Color(0xFF0B0B0C),
                alignment: Alignment.center,
                child: Container(
                  width: 9,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE63946),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final isLightPreview = mode == ThemeMode.light;
    final bg =
        isLightPreview ? const Color(0xFFF4F4F0) : const Color(0xFF0B0B0C);
    final card = isLightPreview ? Colors.white : const Color(0xFF151517);
    final accent =
        isLightPreview ? const Color(0xFFD62839) : const Color(0xFFE63946);
    final lineBorder =
        isLightPreview ? const Color(0xFFDCDCD8) : const Color(0xFF262629);

    return Container(
      width: 44,
      height: 28,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: context.appColors.subtleBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(3),
                border: Border.all(color: lineBorder, width: 0.7),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
