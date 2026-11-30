import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:provider/provider.dart';
import '../../providers/garage_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../models/app_notification.dart';
import '../../config/version.dart';
import '../../theme/app_theme.dart';
import '../../widgets/custom_snackbar.dart';
import '../../services/cache_service.dart';
import '../../services/notification_service.dart';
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

    await garage.updateCustomization(iconKey: _selectedIcon, colorKey: _selectedColor);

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
      showCustomSnackBar(context, 'Garage safeguard: You must have at least 1 vehicle.', isError: true);
      return;
    }

    final target = garage.activeVehicle;
    if (target == null) return;

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: c.surfaceCard,
          title: const Text('Delete Vehicle?', style: TextStyle(color: Colors.redAccent)),
          content: Text('Permanently delete \'${target.name}\' and all its fill-up logs? This action cannot be undone.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Cancel', style: TextStyle(color: c.textSecondary))),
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
                backgroundColor: Colors.red.shade900,
                foregroundColor: Colors.white,
              ),
              child: const Text('Delete Permanently', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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
              Icon(Icons.key, color: c.costAmber, size: 22),
              const SizedBox(width: 8),
              const Text('Set Account Password', style: TextStyle(fontWeight: FontWeight.bold)),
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
                decoration: const InputDecoration(labelText: 'New Password', hintText: 'Min 6 characters'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Cancel', style: TextStyle(color: c.textSecondary))),
            ElevatedButton(
              onPressed: () async {
                final pw = pwCtrl.text.trim();
                if (pw.length < 6) {
                  showCustomSnackBar(context, 'Password must be at least 6 characters.', isError: true);
                  return;
                }
                Navigator.pop(ctx);
                final ok = await context.read<AuthProvider>().updatePassword(pw);
                if (mounted) {
                  if (ok) {
                    showCustomSnackBar(context, 'Password updated successfully!');
                  } else {
                    showCustomSnackBar(context, 'Failed to update password.', isError: true);
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: c.accentPrimary,
                foregroundColor: Colors.white,
              ),
              child: const Text('Save Password', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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
          title: const Text('Sign Out?', style: TextStyle(fontWeight: FontWeight.bold)),
          content: const Text('Are you sure you want to sign out of Fuel Logger?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Cancel', style: TextStyle(color: c.textSecondary))),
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
                backgroundColor: Colors.red.shade900,
                foregroundColor: Colors.white,
              ),
              child: const Text('Sign Out', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  Future<void> _launchSupportEmail() async {
    final String subject = Uri.encodeComponent('Fuel Logger: Support & Feedback').replaceAll('+', '%20');
    final Uri emailLaunchUri = Uri.parse('mailto:arunbaalajiabs@gmail.com?subject=$subject');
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
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Theme Mode (Creative Visual Picker without description text — P8.3)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.contrast_rounded, color: c.distanceBlue, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text('Theme Mode', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: c.textPrimary)),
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
                                selected: themeProv.themeMode == ThemeMode.system,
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
                                label: 'Light',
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
                                label: 'Dark',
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
                ),
                const SizedBox(height: 14),

                // 2. Vehicle Customization (Inline Switch + Edit + Add + Delete)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.palette_outlined, color: c.accentPrimary, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text('Vehicle Customization', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: c.textPrimary)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        if (garage.vehicles.isNotEmpty) ...[
                          DropdownButtonFormField<String>(
                            isExpanded: true,
                            value: garage.vehicles.any((v) => v.id == garage.activeVehicle?.id)
                                ? garage.activeVehicle!.id
                                : garage.vehicles.first.id,
                            decoration: const InputDecoration(
                              labelText: 'Select Vehicle',
                              prefixIcon: Icon(Icons.garage_outlined, size: 18),
                            ),
                            items: garage.vehicles.map((v) {
                              final vIcon = AppTheme.vehicleIcons[v.iconKey] ?? Icons.two_wheeler;
                              final vColor = AppTheme.vehiclePrimaryColors[v.colorKey] ?? c.accentPrimary;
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
                                          fontWeight: v.id == garage.activeVehicle?.id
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
                              if (selectedId == null || selectedId == garage.activeVehicle?.id) {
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
                          const SizedBox(height: 14),
                        ],

                        TextField(
                          controller: _renameController,
                          decoration: const InputDecoration(
                            labelText: 'Vehicle Nickname',
                            prefixIcon: Icon(Icons.edit, size: 18),
                          ),
                        ),
                        const SizedBox(height: 16),

                        Text('Vehicle Type Icon', style: TextStyle(fontSize: 12, color: c.textSecondary)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: AppTheme.vehicleIcons.entries.map((e) {
                            final isSel = e.key == _selectedIcon;
                            return ChoiceChip(
                              label: Icon(e.value, size: 20, color: isSel ? Colors.white : c.textSecondary),
                              selected: isSel,
                              selectedColor: c.accentPrimary,
                              backgroundColor: c.surfaceElevated,
                              onSelected: (_) => setState(() => _selectedIcon = e.key),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 14),

                        Text('Theme Gradient Color', style: TextStyle(fontSize: 12, color: c.textSecondary)),
                        const SizedBox(height: 8),
                        Row(
                          children: AppTheme.vehiclePrimaryColors.entries.map((e) {
                            final isSel = e.key == _selectedColor;
                            return GestureDetector(
                              onTap: () => setState(() => _selectedColor = e.key),
                              child: Container(
                                margin: const EdgeInsets.only(right: 10),
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: e.value,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isSel ? c.textPrimary : Colors.transparent,
                                    width: 2.5,
                                  ),
                                ),
                                child: isSel ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 18),

                        ElevatedButton(
                          onPressed: _saveCustomization,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: c.accentPrimary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: const Center(
                            child: Text(
                              'Save Customization',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                          ),
                        ),

                        Divider(color: c.subtleBorder, height: 28),

                        Text(
                          'Add New Vehicle',
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: c.textPrimary),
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
                                  prefixIcon: Icon(Icons.add_circle_outline, size: 18),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            ElevatedButton(
                              onPressed: _addNewVehicle,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: c.mileageGreen,
                                foregroundColor: context.isDarkTheme ? Colors.black : Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                              ),
                              child: Text(
                                'Create',
                                style: TextStyle(
                                  color: context.isDarkTheme ? Colors.black : Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.redAccent.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.redAccent.withOpacity(0.25)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Delete Current Vehicle',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.redAccent,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Remove \'${garage.activeVehicleName}\' permanently',
                                      style: TextStyle(fontSize: 11, color: c.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              OutlinedButton(
                                onPressed: _showDeleteVehicleDialog,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.redAccent,
                                  side: const BorderSide(color: Colors.redAccent),
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                ),
                                child: const Text(
                                  'Delete',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // 3. Notifications & Reminders (F6 — P8.3 omits Inbox button)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.notifications_active_outlined,
                                color: c.mileageGreen, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Notifications & Reminders',
                                style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: c.textPrimary),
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
                          Divider(color: c.subtleBorder, height: 12),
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
                                  serviceDueReminders: val);
                              setState(() => _notifPrefs = next);
                              await NotificationService.applyPreferences(next);
                            },
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                                'Fill-Up Nudge (${_notifPrefs.fillUpNudgeDays}d idle)'),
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
                const SizedBox(height: 14),

                // 4. Account
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.person, color: c.distanceBlue, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text('Account', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: c.textPrimary)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text('Email: ${auth.userEmail}', style: TextStyle(fontSize: 14, color: c.textSecondary)),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            if (!auth.isGuest)
                              ElevatedButton.icon(
                                onPressed: _showSetPasswordDialog,
                                icon: Icon(Icons.key, size: 16, color: c.textPrimary),
                                label: Text('Set Password', style: TextStyle(color: c.textPrimary, fontWeight: FontWeight.bold)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: c.surfaceElevated,
                                  foregroundColor: c.textPrimary,
                                ),
                              ),
                            ElevatedButton.icon(
                              onPressed: _showSignOutDialog,
                              icon: const Icon(Icons.logout, size: 16, color: Colors.white),
                              label: Text(
                                auth.isGuest ? 'Exit Guest Mode' : 'Sign Out',
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red.shade900,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // 5. User Guide & FAQs
                Card(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => UserGuideSheet.show(context),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: c.mileageGreen.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(Icons.menu_book_outlined, color: c.mileageGreen, size: 22),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'User Guide & FAQs',
                                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: c.textPrimary),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Rules for full/half tanks, odometer, edits & CSV',
                                  style: TextStyle(fontSize: 11, color: c.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.arrow_forward_ios, size: 14, color: c.textMuted),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // 6. Developer Support
                Card(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: _launchSupportEmail,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: c.costAmber.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(Icons.mail_outline_rounded, color: c.costAmber, size: 22),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Developer Support',
                                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: c.textPrimary),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'arunbaalajiabs@gmail.com',
                                  style: TextStyle(fontSize: 12, color: c.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          ElevatedButton.icon(
                            onPressed: _launchSupportEmail,
                            icon: const Icon(Icons.send_rounded, size: 14),
                            label: const Text('Email', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: c.accentPrimary.withOpacity(0.14),
                              foregroundColor: c.accentPrimary,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                Center(
                  child: Text(
                    AppVersion.display,
                    style: TextStyle(fontSize: 12, color: c.textMuted, fontWeight: FontWeight.w500),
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
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 190),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? activeBorder.withOpacity(0.11) : c.surfaceElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? activeBorder : c.subtleBorder,
            width: selected ? 1.6 : 0.9,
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
                  Icon(Icons.check_circle_rounded, size: 14, color: activeBorder),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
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
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: context.appColors.subtleBorder),
        ),
        child: Row(
          children: [
            Expanded(
              child: Container(
                color: const Color(0xFFF5F7FB),
                alignment: Alignment.center,
                child: Container(
                  width: 10,
                  height: 6,
                  decoration: BoxDecoration(
                    color: const Color(0xFF12151C).withOpacity(0.25),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Container(
                color: const Color(0xFF111318),
                alignment: Alignment.center,
                child: Container(
                  width: 10,
                  height: 6,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF5252),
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
    final bg = isLightPreview ? const Color(0xFFF5F7FB) : const Color(0xFF111318);
    final card = isLightPreview ? Colors.white : const Color(0xFF191C24);
    final accent = isLightPreview ? const Color(0xFFE53935) : const Color(0xFFFF5252);

    return Container(
      width: 44,
      height: 28,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: context.appColors.subtleBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
