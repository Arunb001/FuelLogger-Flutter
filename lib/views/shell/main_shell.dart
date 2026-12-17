import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import '../../providers/garage_provider.dart';
import '../../services/notification_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/update_dialog.dart';
import '../calculations/calculations_view.dart';
import '../home/home_view.dart';
import '../logs/logs_view.dart';
import '../notifications/notifications_view.dart';
import '../upload/upload_view.dart';
import '../utilities/driving_licence_view.dart';
import '../utilities/insurance_view.dart';
import '../utilities/permits_view.dart';
import '../utilities/pollution_certificate_view.dart';
import '../utilities/reports_view.dart';
import '../utilities/road_tax_view.dart';
import '../utilities/utilities_view.dart';
import '../utilities/vehicle_fc_view.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _currentIndex = 0;
  bool _logPressed = false;
  DateTime? _lastBackAt;
  final ValueNotifier<bool> _logsServiceModeNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<int> _logsFilterNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> _insightsModeNotifier = ValueNotifier<int>(0);
  StreamSubscription<String?>? _notifSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _notifSub =
        NotificationService.onNotificationTap.listen(_handleNotificationPayload);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      context.read<GarageProvider>().loadGarage();
      UpdateDialog.checkAndShow(context);
      await NotificationService.requestPermissionIfNeeded();
      await NotificationService.maybeSendWelcome();
      final pending = NotificationService.consumePendingInitialPayload();
      if (pending != null && mounted) {
        _handleNotificationPayload(pending);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notifSub?.cancel();
    _logsServiceModeNotifier.dispose();
    _logsFilterNotifier.dispose();
    _insightsModeNotifier.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      UpdateDialog.checkAndShow(context, respectCooldown: true);
    }
  }

  void _handleNotificationPayload(String? payload) {
    if (!mounted || payload == null) return;
    switch (payload) {
      case 'service':
        _openLogsTab(serviceMode: true);
        break;
      case 'upload':
        _openLogFillUp();
        break;
      case 'logs':
        _openLogsTab(serviceMode: false);
        break;
      case 'trips':
        _openLogsTab(filterIndex: 3);
        break;
      case 'trip_log':
        _openLogFillUp(initialModeIndex: 2);
        break;
      case 'insights':
        _openInsightsTab(0);
        break;
      case 'utilities':
        _selectTab(3);
        break;
      case 'puc':
        _selectTab(3);
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const PollutionCertificateView()),
        );
        break;
      case 'insurance':
        _selectTab(3);
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const InsuranceView()),
        );
        break;
      case 'fc':
        _selectTab(3);
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const VehicleFcView()),
        );
        break;
      case 'road_tax':
        _selectTab(3);
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const RoadTaxView()),
        );
        break;
      case 'permits':
        _selectTab(3);
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const PermitsView()),
        );
        break;
      case 'driving_licence':
        _selectTab(3);
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const DrivingLicenceView()),
        );
        break;
      case 'reports':
        _selectTab(3);
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ReportsView()),
        );
        break;
      case 'notifications':
        _openNotifications();
        break;
      case 'home':
        _selectTab(0);
        break;
    }
  }

  void _openLogsTab({bool serviceMode = false, int? filterIndex}) {
    final targetIndex = filterIndex ?? (serviceMode ? 2 : 0);
    _logsFilterNotifier.value = targetIndex;
    _logsServiceModeNotifier.value = targetIndex == 2;
    _selectTab(2);
  }

  void _openInsightsTab(int modeIndex) {
    _insightsModeNotifier.value = modeIndex;
    _selectTab(1);
  }

  void _openNotifications() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            NotificationsView(onNavigatePayload: _handleNotificationPayload),
      ),
    );
  }

  void _selectTab(int idx) {
    if (_currentIndex == idx) return;
    HapticFeedback.selectionClick();
    setState(() => _currentIndex = idx);
  }

  Future<void> _openLogFillUp({
    bool initialIsService = false,
    int? initialModeIndex,
  }) async {
    HapticFeedback.lightImpact();
    final c = context.appColors;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: c.canvasBg,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: c.subtleBorder, width: 1),
      ),
      builder: (sheetCtx) {
        return FractionallySizedBox(
          heightFactor: 0.93,
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
            child: UploadView(
              initialIsService: initialIsService,
              initialModeIndex: initialModeIndex,
              isModalSheet: true,
            ),
          ),
        );
      },
    );
  }

  void _handlePopAttempt(bool didPop, Object? result) {
    if (didPop) return;
    if (_currentIndex != 0) {
      _selectTab(0);
      return;
    }
    final now = DateTime.now();
    if (_lastBackAt == null ||
        now.difference(_lastBackAt!) > const Duration(seconds: 2)) {
      _lastBackAt = now;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text('Press back again to exit'),
            duration: Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }
    SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final pages = [
      HomeView(
        onSwitchTab: _selectTab,
        onOpenFuelInsights: () => _openInsightsTab(0),
        onOpenFuelLogs: () => _openLogsTab(filterIndex: 1),
        onOpenServiceLogs: () => _openLogsTab(filterIndex: 2),
        onLogTap: () => _openLogFillUp(initialIsService: false),
        onOpenNotifications: _openNotifications,
      ),
      CalculationsView(modeNotifier: _insightsModeNotifier),
      LogsView(
        serviceModeNotifier: _logsServiceModeNotifier,
        filterNotifier: _logsFilterNotifier,
      ),
      const UtilitiesView(),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 720;

        final Widget shellScaffold = isWide
            ? Scaffold(
                body: Row(
                  children: [
                    NavigationRail(
                      backgroundColor: c.navBarBg,
                      selectedIndex: _currentIndex,
                      onDestinationSelected: _selectTab,
                      labelType: NavigationRailLabelType.all,
                      leading: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: FloatingActionButton.extended(
                          elevation: 0,
                          backgroundColor: c.accentPrimary,
                          foregroundColor: Colors.white,
                          onPressed: () => _openLogFillUp(),
                          icon: const Icon(PhosphorIconsBold.plus),
                          label: const Text('Log'),
                        ),
                      ),
                      destinations: const [
                        NavigationRailDestination(
                          icon: Icon(PhosphorIconsRegular.house),
                          selectedIcon: Icon(PhosphorIconsBold.house),
                          label: Text('Home'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(PhosphorIconsRegular.chartLineUp),
                          selectedIcon: Icon(PhosphorIconsBold.chartLineUp),
                          label: Text('Insights'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(PhosphorIconsRegular.listBullets),
                          selectedIcon: Icon(PhosphorIconsBold.listBullets),
                          label: Text('History'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(PhosphorIconsRegular.wrench),
                          selectedIcon: Icon(PhosphorIconsBold.wrench),
                          label: Text('Utilities'),
                        ),
                      ],
                    ),
                    VerticalDivider(width: 1, color: c.subtleBorder),
                    Expanded(
                      child: IndexedStack(index: _currentIndex, children: pages),
                    ),
                  ],
                ),
              )
            : Scaffold(
                extendBody: true,
                body: IndexedStack(index: _currentIndex, children: pages),
                bottomNavigationBar: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Container(
                      key: const Key('floating_capsule_nav_bar'),
                      height: 64,
                      decoration: BoxDecoration(
                        color: context.isDarkTheme
                            ? const Color(0xFF18191E).withOpacity(0.94)
                            : const Color(0xFFFFFFFF).withOpacity(0.95),
                        borderRadius: BorderRadius.circular(34),
                        border: Border.all(
                          color: context.isDarkTheme
                              ? const Color(0xFF262830)
                              : c.subtleBorder,
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(
                              context.isDarkTheme ? 0.52 : 0.10,
                            ),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(34),
                        child: Material(
                          type: MaterialType.transparency,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _NavItem(
                                    icon: PhosphorIconsRegular.house,
                                    activeIcon: PhosphorIconsBold.house,
                                    label: 'Home',
                                    selected: _currentIndex == 0,
                                    onTap: () => _selectTab(0),
                                  ),
                                ),
                                Expanded(
                                  child: _NavItem(
                                    icon: PhosphorIconsRegular.chartLineUp,
                                    activeIcon: PhosphorIconsBold.chartLineUp,
                                    label: 'Insights',
                                    selected: _currentIndex == 1,
                                    onTap: () => _selectTab(1),
                                  ),
                                ),
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 6),
                                  child: Semantics(
                                    button: true,
                                    label: 'Log fill-up or service',
                                    child: Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        key: const Key('floating_nav_log_btn'),
                                        borderRadius: BorderRadius.circular(20),
                                        onTapDown: (_) =>
                                            setState(() => _logPressed = true),
                                        onTapUp: (_) =>
                                            setState(() => _logPressed = false),
                                        onTapCancel: () =>
                                            setState(() => _logPressed = false),
                                        onTap: () => _openLogFillUp(),
                                        child: AnimatedScale(
                                          scale: _logPressed ? 0.94 : 1.0,
                                          duration:
                                              const Duration(milliseconds: 110),
                                          curve: Curves.easeOut,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 15,
                                              vertical: 10,
                                            ),
                                            decoration: BoxDecoration(
                                              color: c.accentPrimary,
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                            ),
                                            child: const Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  PhosphorIconsBold.plus,
                                                  color: Colors.white,
                                                  size: 15,
                                                ),
                                                SizedBox(width: 5),
                                                Text(
                                                  'Log',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: _NavItem(
                                    icon: PhosphorIconsRegular.listBullets,
                                    activeIcon: PhosphorIconsBold.listBullets,
                                    label: 'History',
                                    selected: _currentIndex == 2,
                                    onTap: () => _selectTab(2),
                                  ),
                                ),
                                Expanded(
                                  child: _NavItem(
                                    icon: PhosphorIconsRegular.wrench,
                                    activeIcon: PhosphorIconsBold.wrench,
                                    label: 'Utilities',
                                    selected: _currentIndex == 3,
                                    onTap: () => _selectTab(3),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: _handlePopAttempt,
          child: shellScaffold,
        );
      },
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final color = selected ? c.accentPrimary : c.textMuted;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                selected ? activeIcon : icon,
                color: color,
                size: 21,
              ),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 160),
                  style: TextStyle(
                    fontFamily: AppTextStyles.displayFontFamily,
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: color,
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
