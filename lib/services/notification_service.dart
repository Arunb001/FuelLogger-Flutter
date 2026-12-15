import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import 'package:workmanager/workmanager.dart';
import '../models/app_notification.dart';
import '../models/fuel_log.dart';
import '../models/service_log.dart';
import '../models/telemetry_summary.dart';
import '../models/vehicle.dart';
import '../models/vehicle_insurance.dart';
import '../models/vehicle_permit.dart';
import '../models/driving_licence.dart';
import '../utils/formatters.dart';
import 'cache_service.dart';
import 'supabase_service.dart';

const String _bgSyncUniqueName = 'fuel_logger_periodic_notification_sync';
const String _bgSyncTaskName = 'fuel_logger_notification_sync_task';

@pragma('vm:entry-point')
void notificationWorkmanagerCallback() {
  Workmanager().executeTask((taskName, inputData) async {
    try {
      await CacheService.init();
      final prefs = CacheService.getNotificationPreferences();
      if (!prefs.enabled) return true;

      await NotificationService.initPluginOnly();

      // Re-initialize Supabase inside background isolate if credentials provided.
      final url = inputData?['supabaseUrl']?.toString() ?? '';
      final anonKey = inputData?['supabaseAnonKey']?.toString() ?? '';
      bool hasSupabase = false;
      try {
        // Check if Supabase is already initialized in this isolate
        Supabase.instance.client;
        hasSupabase = true;
      } catch (_) {
        if (url.isNotEmpty && anonKey.isNotEmpty) {
          try {
            await Supabase.initialize(url: url, anonKey: anonKey);
            hasSupabase = true;
          } catch (_) {}
        }
      }

      if (hasSupabase && prefs.wishesAndTips) {
        await NotificationService.syncRemoteAnnouncements();
      }
      return true;
    } catch (e) {
      debugPrint('Workmanager notification task error: $e');
      return true;
    }
  });
}

class NotificationService {
  NotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static bool _initialized = false;
  static bool _tzInitialized = false;
  static String? _pendingInitialPayload;
  static final Set<String> _sessionShownKeys = <String>{};
  static Completer<void>? _evalLockTail;

  @visibleForTesting
  static void resetSessionDedupeForTest() {
    _sessionShownKeys.clear();
    _evalLockTail = null;
  }

  static String _sessionKey(String uid, String alertKey) => '$uid::$alertKey';

  static Future<T> _withEvalLock<T>(Future<T> Function() action) async {
    final prev = _evalLockTail;
    final next = Completer<void>();
    _evalLockTail = next;
    if (prev != null) {
      await prev.future.catchError((_) {});
    }
    try {
      return await action();
    } finally {
      if (!next.isCompleted) {
        Zone.root.run(() => next.complete());
      }
      if (identical(_evalLockTail, next)) {
        _evalLockTail = null;
      }
    }
  }

  static final StreamController<String?> _tapController =
      StreamController<String?>.broadcast();

  static final ValueNotifier<int> inboxVersion = ValueNotifier<int>(0);

  static Stream<String?> get onNotificationTap => _tapController.stream;

  static const String _reminderChannelId = 'fuel_logger_reminders';
  static const String _reminderChannelName = 'Service & Fill-Up Reminders';
  static const String _updatesChannelId = 'fuel_logger_updates';
  static const String _updatesChannelName = 'Milestones & Wishes';

  static const int _idWelcome = 1001;
  static const int _idFillNudge = 1002;
  static const int _idServiceReminder = 2001;
  static const int _idServiceDueAlert = 2002;
  static const int _idPucAlert = 2003;
  static const int _idPucReminder = 2004;
  static const int _idInsuranceAlert = 2005;
  static const int _idInsuranceReminder = 2006;
  static const int _idFcAlert = 2007;
  static const int _idFcReminder = 2008;
  static const int _idDrivingLicenceAlert = 2009;
  static const int _idDrivingLicenceReminder = 2010;
  static const int _idRoadTaxAlert = 2011;
  static const int _idRoadTaxReminder = 2012;
  static const int _idPermitAlert = 2013;
  static const int _idPermitReminder = 2014;

  static String? consumePendingInitialPayload() {
    final p = _pendingInitialPayload;
    _pendingInitialPayload = null;
    return p;
  }

  static void _ensureTimezones() {
    if (!_tzInitialized) {
      tz_data.initializeTimeZones();
      _tzInitialized = true;
    }
  }

  static Future<void> initPluginOnly() async {
    if (_initialized) return;
    _ensureTimezones();

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: androidSettings);

    await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        _tapController.add(response.payload);
      },
    );

    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp == true) {
      _pendingInitialPayload = launchDetails?.notificationResponse?.payload;
    }

    _initialized = true;
  }

  static Future<void> init({
    required String supabaseUrl,
    required String supabaseAnonKey,
  }) async {
    try {
      await initPluginOnly();
      await Workmanager().initialize(notificationWorkmanagerCallback);
      await Workmanager().registerPeriodicTask(
        _bgSyncUniqueName,
        _bgSyncTaskName,
        frequency: const Duration(hours: 12),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
        constraints: Constraints(networkType: NetworkType.connected),
        inputData: {
          'supabaseUrl': supabaseUrl,
          'supabaseAnonKey': supabaseAnonKey,
        },
      );
    } catch (e) {
      debugPrint('NotificationService.init error: $e');
    }
  }

  static Future<bool> requestPermissionIfNeeded() async {
    try {
      await initPluginOnly();
      final androidImpl =
          _plugin.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      if (androidImpl == null) return true;
      final already = await androidImpl.areNotificationsEnabled() ?? true;
      if (already) return true;
      return await androidImpl.requestNotificationsPermission() ?? false;
    } catch (_) {
      return false;
    }
  }

  static NotificationDetails _details({required bool isReminder}) {
    final android = AndroidNotificationDetails(
      isReminder ? _reminderChannelId : _updatesChannelId,
      isReminder ? _reminderChannelName : _updatesChannelName,
      channelDescription: isReminder
          ? 'Reminders for scheduled vehicle maintenance and overdue fill-up check-ins.'
          : 'Mileage milestones, seasonal wishes, and Tadren announcements.',
      importance: isReminder ? Importance.high : Importance.defaultImportance,
      priority: isReminder ? Priority.high : Priority.defaultPriority,
      icon: '@mipmap/ic_launcher',
    );
    return NotificationDetails(android: android);
  }

  static Future<void> _recordInInbox({
    required String id,
    required String title,
    required String body,
    required AppNotificationType type,
    String? routePayload,
    String? vehicleId,
  }) async {
    final uid = SupabaseService.userId;
    final items = CacheService.getCachedNotifications(uid);
    if (items.any((e) => e.id == id)) return;

    items.insert(
      0,
      AppNotificationItem(
        id: id,
        title: title,
        body: body,
        type: type,
        createdAt: DateTime.now(),
        routePayload: routePayload,
        vehicleId: vehicleId,
      ),
    );
    await CacheService.saveCachedNotifications(items, uid);
    inboxVersion.value++;
  }

  static int getUnreadCount() {
    final items = CacheService.getCachedNotifications(SupabaseService.userId);
    return items.where((e) => !e.isRead).length;
  }

  static List<AppNotificationItem> getInboxItems() {
    return CacheService.getCachedNotifications(SupabaseService.userId);
  }

  static Future<void> markAllRead() async {
    final uid = SupabaseService.userId;
    final updated = CacheService.getCachedNotifications(uid)
        .map((e) => e.copyWith(isRead: true))
        .toList();
    await CacheService.saveCachedNotifications(updated, uid);
    inboxVersion.value++;
  }

  static Future<void> markRead(String id) async {
    final uid = SupabaseService.userId;
    final updated = CacheService.getCachedNotifications(uid)
        .map((e) => e.id == id ? e.copyWith(isRead: true) : e)
        .toList();
    await CacheService.saveCachedNotifications(updated, uid);
    inboxVersion.value++;
  }

  static Future<void> clearInbox() async {
    final uid = SupabaseService.userId;
    await CacheService.saveCachedNotifications([], uid);
    inboxVersion.value++;
  }

  static Future<void> _showNow({
    required int osId,
    required String inboxId,
    required String title,
    required String body,
    required AppNotificationType type,
    bool isReminder = false,
    String? payload,
    String? vehicleId,
  }) async {
    await _recordInInbox(
      id: inboxId,
      title: title,
      body: body,
      type: type,
      routePayload: payload,
      vehicleId: vehicleId,
    );

    final prefs = CacheService.getNotificationPreferences();
    if (!prefs.enabled) return;

    try {
      await initPluginOnly();
      await _plugin.show(
        id: osId,
        title: title,
        body: body,
        notificationDetails: _details(isReminder: isReminder),
        payload: payload,
      );
    } catch (e) {
      debugPrint('NotificationService._showNow error: $e');
    }
  }

  /// Inserts [key] synchronously into [triggered] & [_sessionShownKeys] before
  /// recording into the Bell Inbox and optionally displaying an immediate OS alert.
  static Future<void> _emitAlertOnce({
    required String uid,
    required Set<String> triggered,
    required String key,
    required int osId,
    required String title,
    required String body,
    required AppNotificationType type,
    required bool allowImmediateOsAlerts,
    bool isReminder = false,
    String? payload,
    String? vehicleId,
  }) async {
    final sessionKey = _sessionKey(uid, key);
    if (triggered.contains(key) || _sessionShownKeys.contains(sessionKey)) {
      return;
    }
    triggered.add(key);
    _sessionShownKeys.add(sessionKey);
    await CacheService.addTriggeredAlertKey(key, uid);

    if (allowImmediateOsAlerts) {
      await _showNow(
        osId: osId,
        inboxId: key,
        title: title,
        body: body,
        type: type,
        isReminder: isReminder,
        payload: payload,
        vehicleId: vehicleId,
      );
    } else {
      await _recordInInbox(
        id: key,
        title: title,
        body: body,
        type: type,
        routePayload: payload,
        vehicleId: vehicleId,
      );
    }
  }

  static Future<void> _scheduleInexact({
    required int osId,
    required String title,
    required String body,
    required DateTime whenLocal,
    bool isReminder = true,
    String? payload,
  }) async {
    final prefs = CacheService.getNotificationPreferences();
    if (!prefs.enabled) return;
    if (!whenLocal.isAfter(DateTime.now().add(const Duration(minutes: 1)))) {
      return;
    }

    try {
      await initPluginOnly();
      _ensureTimezones();
      final scheduled = tz.TZDateTime.from(whenLocal, tz.local);
      await _plugin.zonedSchedule(
        id: osId,
        title: title,
        body: body,
        scheduledDate: scheduled,
        notificationDetails: _details(isReminder: isReminder),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: payload,
      );
    } catch (e) {
      debugPrint('NotificationService._scheduleInexact error: $e');
    }
  }

  /// Sends a one-time welcome notification when the user first enters MainShell.
  static Future<void> maybeSendWelcome() async {
    final uid = SupabaseService.userId;
    if (uid.isEmpty || CacheService.wasWelcomeNotificationShown(uid)) return;
    await CacheService.markWelcomeNotificationShown(uid);

    const title = 'Welcome to Tadren';
    const body =
        'Track fill-ups, monitor service intervals, and view efficiency trends in one place.';
    await _showNow(
      osId: _idWelcome,
      inboxId: 'welcome_$uid',
      title: title,
      body: body,
      type: AppNotificationType.welcome,
      isReminder: false,
      payload: 'home',
    );
  }

  /// Evaluates telemetry, service due states, fill-up nudges, and km milestones.
  static Future<void> evaluateTelemetryNotifications({
    required Vehicle vehicle,
    required List<FuelLog> fuelLogs,
    required TelemetrySummary fuelSummary,
    required List<ServiceLog> serviceLogs,
    required ServiceSummary serviceSummary,
    List<VehicleInsurance> insurances = const [],
    List<VehiclePermit> permits = const [],
    bool allowImmediateOsAlerts = true,
  }) async {
    final uid = SupabaseService.userId;
    if (uid.isEmpty) return;

    return _withEvalLock(() async {
      final prefs = CacheService.getNotificationPreferences();
      if (!prefs.enabled) {
        try {
          await _plugin.cancelAll();
        } catch (_) {}
        return;
      }

      final triggered = CacheService.getTriggeredAlertKeys(uid);

      // 1. Service Due / Overdue Check
      if (prefs.serviceDueReminders && serviceLogs.isNotEmpty) {
        await _evaluateServiceReminders(
          uid: uid,
          vehicle: vehicle,
          serviceSummary: serviceSummary,
          triggered: triggered,
          allowImmediateOsAlerts: allowImmediateOsAlerts,
        );
      } else {
        try {
          await _plugin.cancel(id: _idServiceReminder);
        } catch (_) {}
      }

      // 1b. Pollution Certificate (PUC), Insurance, FC, Road Tax & Permit Checks
      if (prefs.serviceDueReminders) {
        await _evaluatePucReminders(
          uid: uid,
          vehicle: vehicle,
          triggered: triggered,
          allowImmediateOsAlerts: allowImmediateOsAlerts,
        );
        await _evaluateInsuranceReminders(
          uid: uid,
          vehicle: vehicle,
          policies: insurances,
          triggered: triggered,
          allowImmediateOsAlerts: allowImmediateOsAlerts,
        );
        await _evaluateFcReminders(
          uid: uid,
          vehicle: vehicle,
          triggered: triggered,
          allowImmediateOsAlerts: allowImmediateOsAlerts,
        );
        await _evaluateRoadTaxReminders(
          uid: uid,
          vehicle: vehicle,
          triggered: triggered,
          allowImmediateOsAlerts: allowImmediateOsAlerts,
        );
        await _evaluatePermitReminders(
          uid: uid,
          vehicle: vehicle,
          permits: permits,
          triggered: triggered,
          allowImmediateOsAlerts: allowImmediateOsAlerts,
        );
      } else {
        try {
          await _plugin.cancel(id: _idPucReminder);
          await _plugin.cancel(id: _idInsuranceReminder);
          await _plugin.cancel(id: _idFcReminder);
          await _plugin.cancel(id: _idRoadTaxReminder);
          await _plugin.cancel(id: _idPermitReminder);
        } catch (_) {}
      }

      // 2. Fill-Up Check-In Nudge
      if (prefs.fillUpNudge && fuelLogs.isNotEmpty) {
        await _evaluateFillUpNudge(
          uid: uid,
          vehicle: vehicle,
          latestLog: fuelLogs.first,
          nudgeDays: prefs.fillUpNudgeDays,
          triggered: triggered,
          allowImmediateOsAlerts: allowImmediateOsAlerts,
        );
      } else {
        try {
          await _plugin.cancel(id: _idFillNudge);
        } catch (_) {}
      }

      // 3. Distance Milestones
      if (prefs.milestones && fuelSummary.totalDistance > 0) {
        await _evaluateMilestones(
          uid: uid,
          vehicle: vehicle,
          totalDistance: fuelSummary.totalDistance,
          triggered: triggered,
          allowImmediateOsAlerts: allowImmediateOsAlerts,
        );
      }
    });
  }

  /// Immediately re-evaluates PUC expiry alerts after user saves/renews PUC details.
  static Future<void> evaluatePucForVehicle(
    Vehicle vehicle, {
    bool allowImmediateOsAlerts = true,
  }) async {
    final uid = SupabaseService.userId;
    if (uid.isEmpty) return;
    return _withEvalLock(() async {
      final prefs = CacheService.getNotificationPreferences();
      if (!prefs.enabled || !prefs.serviceDueReminders) {
        try {
          await _plugin.cancel(id: _idPucReminder);
        } catch (_) {}
        return;
      }
      final triggered = CacheService.getTriggeredAlertKeys(uid);
      await _evaluatePucReminders(
        uid: uid,
        vehicle: vehicle,
        triggered: triggered,
        allowImmediateOsAlerts: allowImmediateOsAlerts,
      );
    });
  }

  static Future<void> _evaluatePucReminders({
    required String uid,
    required Vehicle vehicle,
    required Set<String> triggered,
    required bool allowImmediateOsAlerts,
  }) async {
    final status = vehicle.pucStatus();
    final days = vehicle.pucRemainingDays();
    final expiryStr = vehicle.pucExpiryDate;

    try {
      await _plugin.cancel(id: _idPucReminder);
    } catch (_) {}

    if (status == PucStatus.notSet || expiryStr == null || days == null) {
      return;
    }

    if (status == PucStatus.expired) {
      final key = 'puc_expired_${vehicle.id}_$expiryStr';
      await _emitAlertOnce(
        uid: uid,
        triggered: triggered,
        key: key,
        osId: _idPucAlert,
        title: '${vehicle.name}: PUC Expired',
        body:
            'Pollution Certificate expired on ${Formatters.shortDate(expiryStr)}. Renew at the earliest.',
        type: AppNotificationType.pucDue,
        allowImmediateOsAlerts: allowImmediateOsAlerts,
        isReminder: true,
        payload: 'puc',
        vehicleId: vehicle.id,
      );
      return;
    }

    if (status == PucStatus.expiringSoon) {
      final key = 'puc_soon_${vehicle.id}_$expiryStr';
      await _emitAlertOnce(
        uid: uid,
        triggered: triggered,
        key: key,
        osId: _idPucAlert,
        title: '${vehicle.name}: PUC Expiring Soon',
        body: days == 0
            ? 'Pollution Certificate expires today (${Formatters.shortDate(expiryStr)}).'
            : 'Pollution Certificate expires in $days days (${Formatters.shortDate(expiryStr)}).',
        type: AppNotificationType.pucDue,
        allowImmediateOsAlerts: allowImmediateOsAlerts,
        isReminder: true,
        payload: 'puc',
        vehicleId: vehicle.id,
      );
      return;
    }

    final expiry = vehicle.pucExpiryDateTime;
    if (expiry != null) {
      final target = DateTime(expiry.year, expiry.month, expiry.day, 9)
          .subtract(const Duration(days: Vehicle.pucExpiringSoonDays));
      if (target.isAfter(DateTime.now())) {
        await _scheduleInexact(
          osId: _idPucReminder,
          title: '${vehicle.name}: PUC Renewal Reminder',
          body:
              'Pollution Certificate expires on ${Formatters.shortDate(expiryStr)}.',
          whenLocal: target,
          isReminder: true,
          payload: 'puc',
        );
      }
    }
  }

  /// Immediately re-evaluates Insurance expiry alerts after adding/updating policies.
  static Future<void> evaluateInsuranceForVehicle(
    Vehicle vehicle,
    List<VehicleInsurance> policies, {
    bool allowImmediateOsAlerts = true,
  }) async {
    final uid = SupabaseService.userId;
    if (uid.isEmpty) return;
    return _withEvalLock(() async {
      final prefs = CacheService.getNotificationPreferences();
      if (!prefs.enabled || !prefs.serviceDueReminders) {
        try {
          await _plugin.cancel(id: _idInsuranceReminder);
        } catch (_) {}
        return;
      }
      final triggered = CacheService.getTriggeredAlertKeys(uid);
      await _evaluateInsuranceReminders(
        uid: uid,
        vehicle: vehicle,
        policies: policies,
        triggered: triggered,
        allowImmediateOsAlerts: allowImmediateOsAlerts,
      );
    });
  }

  static Future<void> _evaluateInsuranceReminders({
    required String uid,
    required Vehicle vehicle,
    required List<VehicleInsurance> policies,
    required Set<String> triggered,
    required bool allowImmediateOsAlerts,
  }) async {
    try {
      await _plugin.cancel(id: _idInsuranceReminder);
    } catch (_) {}

    if (policies.isEmpty) return;

    // Alert only when no upcoming/active replacement covers renewal window, or surface nearest expiring/expired policy
    final hasFutureActive = policies.any((p) {
      final st = p.status();
      return st == InsuranceStatus.active || st == InsuranceStatus.upcoming;
    });

    VehicleInsurance? nearestUpcomingReminder;
    for (final p in policies) {
      final st = p.status();
      final days = p.remainingDays();
      if (days == null) continue;

      if (st == InsuranceStatus.expired && !hasFutureActive) {
        final key = 'ins_expired_${p.id}_${p.validTo}';
        await _emitAlertOnce(
          uid: uid,
          triggered: triggered,
          key: key,
          osId: _idInsuranceAlert,
          title: '${vehicle.name}: Insurance Expired',
          body:
              '${p.insuranceName} expired on ${Formatters.shortDate(p.validTo)}. Renew immediately.',
          type: AppNotificationType.insuranceDue,
          allowImmediateOsAlerts: allowImmediateOsAlerts,
          isReminder: true,
          payload: 'insurance',
          vehicleId: vehicle.id,
        );
      } else if (st == InsuranceStatus.expiringSoon && !hasFutureActive) {
        final key = 'ins_soon_${p.id}_${p.validTo}';
        await _emitAlertOnce(
          uid: uid,
          triggered: triggered,
          key: key,
          osId: _idInsuranceAlert,
          title: '${vehicle.name}: Insurance Expiring Soon',
          body: days == 0
              ? '${p.insuranceName} expires today (${Formatters.shortDate(p.validTo)}).'
              : '${p.insuranceName} expires in $days days (${Formatters.shortDate(p.validTo)}).',
          type: AppNotificationType.insuranceDue,
          allowImmediateOsAlerts: allowImmediateOsAlerts,
          isReminder: true,
          payload: 'insurance',
          vehicleId: vehicle.id,
        );
      } else if (st == InsuranceStatus.active) {
        if (nearestUpcomingReminder == null ||
            p.validTo.compareTo(nearestUpcomingReminder.validTo) < 0) {
          nearestUpcomingReminder = p;
        }
      }
    }

    if (nearestUpcomingReminder != null) {
      final end = nearestUpcomingReminder.validToDateTime;
      if (end != null) {
        final target = DateTime(end.year, end.month, end.day, 9)
            .subtract(const Duration(days: VehicleInsurance.expiringSoonDays));
        if (target.isAfter(DateTime.now())) {
          await _scheduleInexact(
            osId: _idInsuranceReminder,
            title: '${vehicle.name}: Insurance Renewal Reminder',
            body:
                '${nearestUpcomingReminder.insuranceName} expires on ${Formatters.shortDate(nearestUpcomingReminder.validTo)}.',
            whenLocal: target,
            isReminder: true,
            payload: 'insurance',
          );
        }
      }
    }
  }

  /// Evaluates user-scoped Driving Licence expiry alerts (<= 30 days).
  static Future<void> evaluateDrivingLicences(
    List<DrivingLicence> licences, {
    bool allowImmediateOsAlerts = true,
  }) async {
    final uid = SupabaseService.userId;
    if (uid.isEmpty) return;
    return _withEvalLock(() async {
      final prefs = CacheService.getNotificationPreferences();
      if (!prefs.enabled || !prefs.serviceDueReminders) {
        try {
          await _plugin.cancel(id: _idDrivingLicenceReminder);
        } catch (_) {}
        return;
      }
      final triggered = CacheService.getTriggeredAlertKeys(uid);
      await _evaluateDrivingLicences(
        uid: uid,
        licences: licences,
        triggered: triggered,
        allowImmediateOsAlerts: allowImmediateOsAlerts,
      );
    });
  }

  static Future<void> _evaluateDrivingLicences({
    required String uid,
    required List<DrivingLicence> licences,
    required Set<String> triggered,
    required bool allowImmediateOsAlerts,
  }) async {
    try {
      await _plugin.cancel(id: _idDrivingLicenceReminder);
    } catch (_) {}

    if (licences.isEmpty) return;

    DrivingLicence? nearestUpcomingReminder;
    for (final dl in licences) {
      final st = dl.status();
      final days = dl.remainingDays();
      if (days == null) continue;
      final label = (dl.remark != null && dl.remark!.trim().isNotEmpty)
          ? '${dl.licenceNo} (${dl.remark!.trim()})'
          : dl.licenceNo;

      if (st == DrivingLicenceStatus.expired) {
        final key = 'dl_expired_${dl.id}_${dl.validTo}';
        await _emitAlertOnce(
          uid: uid,
          triggered: triggered,
          key: key,
          osId: _idDrivingLicenceAlert,
          title: 'Driving Licence Expired',
          body:
              '$label expired on ${Formatters.shortDate(dl.validTo)}. Renew at the earliest.',
          type: AppNotificationType.drivingLicenceDue,
          allowImmediateOsAlerts: allowImmediateOsAlerts,
          isReminder: true,
          payload: 'driving_licence',
        );
      } else if (st == DrivingLicenceStatus.expiringSoon) {
        final key = 'dl_soon_${dl.id}_${dl.validTo}';
        await _emitAlertOnce(
          uid: uid,
          triggered: triggered,
          key: key,
          osId: _idDrivingLicenceAlert,
          title: 'Driving Licence Expiring Soon',
          body: days == 0
              ? '$label expires today (${Formatters.shortDate(dl.validTo)}).'
              : '$label expires in $days days (${Formatters.shortDate(dl.validTo)}).',
          type: AppNotificationType.drivingLicenceDue,
          allowImmediateOsAlerts: allowImmediateOsAlerts,
          isReminder: true,
          payload: 'driving_licence',
        );
      } else if (st == DrivingLicenceStatus.active) {
        if (nearestUpcomingReminder == null ||
            dl.validTo.compareTo(nearestUpcomingReminder.validTo) < 0) {
          nearestUpcomingReminder = dl;
        }
      }
    }

    if (nearestUpcomingReminder != null) {
      final end = nearestUpcomingReminder.validToDateTime;
      if (end != null) {
        final target = DateTime(end.year, end.month, end.day, 9).subtract(
          const Duration(days: DrivingLicence.expiringSoonDays),
        );
        if (target.isAfter(DateTime.now())) {
          final label = (nearestUpcomingReminder.remark != null &&
                  nearestUpcomingReminder.remark!.trim().isNotEmpty)
              ? '${nearestUpcomingReminder.licenceNo} (${nearestUpcomingReminder.remark!.trim()})'
              : nearestUpcomingReminder.licenceNo;
          await _scheduleInexact(
            osId: _idDrivingLicenceReminder,
            title: 'Driving Licence Renewal Reminder',
            body:
                '$label expires on ${Formatters.shortDate(nearestUpcomingReminder.validTo)}.',
            whenLocal: target,
            isReminder: true,
            payload: 'driving_licence',
          );
        }
      }
    }
  }

  /// Immediately re-evaluates Vehicle FC alerts after saving/renewing FC dates.
  static Future<void> evaluateFcForVehicle(
    Vehicle vehicle, {
    bool allowImmediateOsAlerts = true,
  }) async {
    final uid = SupabaseService.userId;
    if (uid.isEmpty) return;
    return _withEvalLock(() async {
      final prefs = CacheService.getNotificationPreferences();
      if (!prefs.enabled || !prefs.serviceDueReminders) {
        try {
          await _plugin.cancel(id: _idFcReminder);
        } catch (_) {}
        return;
      }
      final triggered = CacheService.getTriggeredAlertKeys(uid);
      await _evaluateFcReminders(
        uid: uid,
        vehicle: vehicle,
        triggered: triggered,
        allowImmediateOsAlerts: allowImmediateOsAlerts,
      );
    });
  }

  static Future<void> _evaluateFcReminders({
    required String uid,
    required Vehicle vehicle,
    required Set<String> triggered,
    required bool allowImmediateOsAlerts,
  }) async {
    final status = vehicle.fcStatus();
    final days = vehicle.fcRemainingDays();
    final validToStr = vehicle.fcValidTo;

    try {
      await _plugin.cancel(id: _idFcReminder);
    } catch (_) {}

    if (status == FcStatus.notSet || validToStr == null || days == null) {
      return;
    }

    if (status == FcStatus.expired) {
      final key = 'fc_expired_${vehicle.id}_$validToStr';
      await _emitAlertOnce(
        uid: uid,
        triggered: triggered,
        key: key,
        osId: _idFcAlert,
        title: '${vehicle.name}: Vehicle FC Expired',
        body:
            'Fitness Certificate expired on ${Formatters.shortDate(validToStr)}. Renew at the earliest.',
        type: AppNotificationType.fcDue,
        allowImmediateOsAlerts: allowImmediateOsAlerts,
        isReminder: true,
        payload: 'fc',
        vehicleId: vehicle.id,
      );
      return;
    }

    if (status == FcStatus.expiringSoon) {
      final key = 'fc_soon_${vehicle.id}_$validToStr';
      await _emitAlertOnce(
        uid: uid,
        triggered: triggered,
        key: key,
        osId: _idFcAlert,
        title: '${vehicle.name}: Vehicle FC Expiring Soon',
        body: days == 0
            ? 'Fitness Certificate expires today (${Formatters.shortDate(validToStr)}).'
            : 'Fitness Certificate expires in $days days (${Formatters.shortDate(validToStr)}).',
        type: AppNotificationType.fcDue,
        allowImmediateOsAlerts: allowImmediateOsAlerts,
        isReminder: true,
        payload: 'fc',
        vehicleId: vehicle.id,
      );
      return;
    }

    final expiry = vehicle.fcValidToDateTime;
    if (expiry != null) {
      final target = DateTime(expiry.year, expiry.month, expiry.day, 9)
          .subtract(const Duration(days: Vehicle.fcExpiringSoonDays));
      if (target.isAfter(DateTime.now())) {
        await _scheduleInexact(
          osId: _idFcReminder,
          title: '${vehicle.name}: Vehicle FC Renewal Reminder',
          body:
              'Fitness Certificate expires on ${Formatters.shortDate(validToStr)}.',
          whenLocal: target,
          isReminder: true,
          payload: 'fc',
        );
      }
    }
  }

  /// Immediately re-evaluates Commercial Road Tax alerts after saving/clearing dates.
  static Future<void> evaluateRoadTaxForVehicle(
    Vehicle vehicle, {
    bool allowImmediateOsAlerts = true,
  }) async {
    final uid = SupabaseService.userId;
    if (uid.isEmpty) return;
    return _withEvalLock(() async {
      final prefs = CacheService.getNotificationPreferences();
      if (!prefs.enabled || !prefs.serviceDueReminders) {
        try {
          await _plugin.cancel(id: _idRoadTaxReminder);
        } catch (_) {}
        return;
      }
      final triggered = CacheService.getTriggeredAlertKeys(uid);
      await _evaluateRoadTaxReminders(
        uid: uid,
        vehicle: vehicle,
        triggered: triggered,
        allowImmediateOsAlerts: allowImmediateOsAlerts,
      );
    });
  }

  static Future<void> _evaluateRoadTaxReminders({
    required String uid,
    required Vehicle vehicle,
    required Set<String> triggered,
    required bool allowImmediateOsAlerts,
  }) async {
    final status = vehicle.roadTaxStatus();
    final days = vehicle.roadTaxRemainingDays();
    final validToStr = vehicle.roadTaxValidTo;

    try {
      await _plugin.cancel(id: _idRoadTaxReminder);
    } catch (_) {}

    if (status == RoadTaxStatus.notSet || validToStr == null || days == null) {
      return;
    }

    if (status == RoadTaxStatus.expired) {
      final key = 'road_tax_expired_${vehicle.id}_$validToStr';
      await _emitAlertOnce(
        uid: uid,
        triggered: triggered,
        key: key,
        osId: _idRoadTaxAlert,
        title: '${vehicle.name}: Road Tax Expired',
        body:
            'Commercial Road Tax expired on ${Formatters.shortDate(validToStr)}. Renew at the earliest.',
        type: AppNotificationType.roadTaxDue,
        allowImmediateOsAlerts: allowImmediateOsAlerts,
        isReminder: true,
        payload: 'road_tax',
        vehicleId: vehicle.id,
      );
      return;
    }

    if (status == RoadTaxStatus.expiringSoon) {
      final key = 'road_tax_soon_${vehicle.id}_$validToStr';
      await _emitAlertOnce(
        uid: uid,
        triggered: triggered,
        key: key,
        osId: _idRoadTaxAlert,
        title: '${vehicle.name}: Road Tax Expiring Soon',
        body: days == 0
            ? 'Commercial Road Tax expires today (${Formatters.shortDate(validToStr)}).'
            : 'Commercial Road Tax expires in $days days (${Formatters.shortDate(validToStr)}).',
        type: AppNotificationType.roadTaxDue,
        allowImmediateOsAlerts: allowImmediateOsAlerts,
        isReminder: true,
        payload: 'road_tax',
        vehicleId: vehicle.id,
      );
      return;
    }

    final expiry = vehicle.roadTaxValidToDateTime;
    if (expiry != null) {
      final target = DateTime(expiry.year, expiry.month, expiry.day, 9)
          .subtract(const Duration(days: Vehicle.roadTaxExpiringSoonDays));
      if (target.isAfter(DateTime.now())) {
        await _scheduleInexact(
          osId: _idRoadTaxReminder,
          title: '${vehicle.name}: Road Tax Renewal Reminder',
          body:
              'Commercial Road Tax expires on ${Formatters.shortDate(validToStr)}.',
          whenLocal: target,
          isReminder: true,
          payload: 'road_tax',
        );
      }
    }
  }

  /// Immediately re-evaluates Commercial Permit expiry alerts (5d short / 15d standard threshold).
  static Future<void> evaluatePermitsForVehicle(
    Vehicle vehicle,
    List<VehiclePermit> permits, {
    bool allowImmediateOsAlerts = true,
  }) async {
    final uid = SupabaseService.userId;
    if (uid.isEmpty) return;
    return _withEvalLock(() async {
      final prefs = CacheService.getNotificationPreferences();
      if (!prefs.enabled || !prefs.serviceDueReminders) {
        try {
          await _plugin.cancel(id: _idPermitReminder);
        } catch (_) {}
        return;
      }
      final triggered = CacheService.getTriggeredAlertKeys(uid);
      await _evaluatePermitReminders(
        uid: uid,
        vehicle: vehicle,
        permits: permits,
        triggered: triggered,
        allowImmediateOsAlerts: allowImmediateOsAlerts,
      );
    });
  }

  static Future<void> _evaluatePermitReminders({
    required String uid,
    required Vehicle vehicle,
    required List<VehiclePermit> permits,
    required Set<String> triggered,
    required bool allowImmediateOsAlerts,
  }) async {
    try {
      await _plugin.cancel(id: _idPermitReminder);
    } catch (_) {}

    if (permits.isEmpty) return;

    VehiclePermit? nearestReminderPermit;
    DateTime? nearestReminderAt;

    for (final p in permits) {
      final st = p.status();
      final days = p.remainingDays();
      if (days == null) continue;
      final label = p.permitFor.trim().isNotEmpty
          ? p.permitFor.trim()
          : 'Commercial Permit';

      if (st == VehiclePermitStatus.expired) {
        final key = 'permit_expired_${p.id}_${p.validTo}';
        await _emitAlertOnce(
          uid: uid,
          triggered: triggered,
          key: key,
          osId: _idPermitAlert,
          title: '${vehicle.name}: Permit Expired',
          body:
              '$label expired on ${Formatters.shortDate(p.validTo)}. Renew at the earliest.',
          type: AppNotificationType.permitDue,
          allowImmediateOsAlerts: allowImmediateOsAlerts,
          isReminder: true,
          payload: 'permits',
          vehicleId: vehicle.id,
        );
      } else if (st == VehiclePermitStatus.expiringSoon) {
        final key = 'permit_soon_${p.id}_${p.validTo}_${p.alertThresholdDays}';
        await _emitAlertOnce(
          uid: uid,
          triggered: triggered,
          key: key,
          osId: _idPermitAlert,
          title: '${vehicle.name}: Permit Expiring Soon',
          body: days == 0
              ? '$label expires today (${Formatters.shortDate(p.validTo)}).'
              : '$label expires in $days days (${Formatters.shortDate(p.validTo)}).',
          type: AppNotificationType.permitDue,
          allowImmediateOsAlerts: allowImmediateOsAlerts,
          isReminder: true,
          payload: 'permits',
          vehicleId: vehicle.id,
        );
      } else if (st == VehiclePermitStatus.active ||
          st == VehiclePermitStatus.upcoming) {
        final end = p.validToDateTime;
        if (end != null) {
          final target = DateTime(end.year, end.month, end.day, 9)
              .subtract(Duration(days: p.alertThresholdDays));
          if (target.isAfter(DateTime.now()) &&
              (nearestReminderAt == null || target.isBefore(nearestReminderAt))) {
            nearestReminderAt = target;
            nearestReminderPermit = p;
          }
        }
      }
    }

    if (nearestReminderPermit != null && nearestReminderAt != null) {
      final label = nearestReminderPermit.permitFor.trim().isNotEmpty
          ? nearestReminderPermit.permitFor.trim()
          : 'Commercial Permit';
      await _scheduleInexact(
        osId: _idPermitReminder,
        title: '${vehicle.name}: Permit Renewal Reminder',
        body:
            '$label expires on ${Formatters.shortDate(nearestReminderPermit.validTo)}.',
        whenLocal: nearestReminderAt,
        isReminder: true,
        payload: 'permits',
      );
    }
  }

  static Future<void> _evaluateServiceReminders({
    required String uid,
    required Vehicle vehicle,
    required ServiceSummary serviceSummary,
    required Set<String> triggered,
    required bool allowImmediateOsAlerts,
  }) async {
    if (serviceSummary.isOverdue) {
      final key =
          'svc_overdue_${vehicle.id}_${serviceSummary.nextDueKm ?? ""}_${serviceSummary.nextDueDate ?? ""}';
      await _emitAlertOnce(
        uid: uid,
        triggered: triggered,
        key: key,
        osId: _idServiceDueAlert,
        title: '${vehicle.name}: Service Overdue',
        body:
            'Scheduled maintenance target has passed. Tap to log or update your next service.',
        type: AppNotificationType.serviceOverdue,
        allowImmediateOsAlerts: allowImmediateOsAlerts,
        isReminder: true,
        payload: 'service',
        vehicleId: vehicle.id,
      );
      return;
    }

    if (serviceSummary.isDueSoon) {
      final key =
          'svc_due_${vehicle.id}_${serviceSummary.nextDueKm ?? ""}_${serviceSummary.nextDueDate ?? ""}';
      final parts = <String>[];
      if (serviceSummary.remainingKm != null) {
        parts.add('${serviceSummary.remainingKm!.round()} km left');
      }
      if (serviceSummary.remainingDays != null) {
        parts.add('${serviceSummary.remainingDays} days left');
      }
      final detail = parts.isNotEmpty ? parts.join(' / ') : 'coming up soon';
      await _emitAlertOnce(
        uid: uid,
        triggered: triggered,
        key: key,
        osId: _idServiceDueAlert,
        title: '${vehicle.name}: Service Due Soon',
        body: 'Next maintenance ($detail). Plan your service visit.',
        type: AppNotificationType.serviceDue,
        allowImmediateOsAlerts: allowImmediateOsAlerts,
        isReminder: true,
        payload: 'service',
        vehicleId: vehicle.id,
      );
    }

    // Schedule upcoming date-based reminder at 09:00 AM (7 days ahead if possible)
    if (serviceSummary.nextDueDate != null &&
        serviceSummary.nextDueDate!.isNotEmpty) {
      final due = DateTime.tryParse(serviceSummary.nextDueDate!);
      if (due != null) {
        final sevenDaysBefore = DateTime(due.year, due.month, due.day, 9)
            .subtract(const Duration(days: 7));
        final onDueDay = DateTime(due.year, due.month, due.day, 9);
        final now = DateTime.now();
        final target =
            sevenDaysBefore.isAfter(now) ? sevenDaysBefore : onDueDay;
        if (target.isAfter(now)) {
          await _scheduleInexact(
            osId: _idServiceReminder,
            title: '${vehicle.name}: Upcoming Service Reminder',
            body:
                'Scheduled service is due around ${serviceSummary.nextDueDate}.',
            whenLocal: target,
            isReminder: true,
            payload: 'service',
          );
        }
      }
    }
  }

  static Future<void> _evaluateFillUpNudge({
    required String uid,
    required Vehicle vehicle,
    required FuelLog latestLog,
    required int nudgeDays,
    required Set<String> triggered,
    required bool allowImmediateOsAlerts,
  }) async {
    final lastDate = DateTime.tryParse(latestLog.date.split(' ').first);
    if (lastDate == null) return;

    final now = DateTime.now();
    final targetDate =
        DateTime(lastDate.year, lastDate.month, lastDate.day, 18)
            .add(Duration(days: nudgeDays));

    try {
      await _plugin.cancel(id: _idFillNudge);
    } catch (_) {}

    if (now.isAfter(targetDate)) {
      final key = 'fill_nudge_${vehicle.id}_${latestLog.id}_$nudgeDays';
      await _emitAlertOnce(
        uid: uid,
        triggered: triggered,
        key: key,
        osId: _idFillNudge,
        title: 'Time to log a fill-up?',
        body:
            'No fuel log recorded for ${vehicle.name} in over $nudgeDays days.',
        type: AppNotificationType.fillUpNudge,
        allowImmediateOsAlerts: allowImmediateOsAlerts,
        isReminder: true,
        payload: 'upload',
        vehicleId: vehicle.id,
      );
    } else {
      await _scheduleInexact(
        osId: _idFillNudge,
        title: 'Time to log a fill-up?',
        body:
            'It has been $nudgeDays days since ${vehicle.name}\'s last recorded fill-up.',
        whenLocal: targetDate,
        isReminder: true,
        payload: 'upload',
      );
    }
  }

  static Future<void> _evaluateMilestones({
    required String uid,
    required Vehicle vehicle,
    required double totalDistance,
    required Set<String> triggered,
    required bool allowImmediateOsAlerts,
  }) async {
    const thresholds = [1000, 5000, 10000, 25000, 50000, 100000];
    int? highestReached;
    for (final m in thresholds) {
      if (totalDistance >= m) highestReached = m;
    }
    if (highestReached == null) return;

    final key = 'milestone_km_${vehicle.id}_$highestReached';
    final osId = 3000 + (key.hashCode & 0x0FFF);
    await _emitAlertOnce(
      uid: uid,
      triggered: triggered,
      key: key,
      osId: osId,
      title: 'Distance Milestone: $highestReached km!',
      body:
          '${vehicle.name} has crossed $highestReached km of tracked distance in Tadren.',
      type: AppNotificationType.milestone,
      allowImmediateOsAlerts: allowImmediateOsAlerts,
      isReminder: false,
      payload: 'home',
      vehicleId: vehicle.id,
    );
  }

  /// Syncs remote announcements / festival wishes from Supabase `app_announcements`.
  static Future<void> syncRemoteAnnouncements() async {
    final prefs = CacheService.getNotificationPreferences();
    if (!prefs.enabled || !prefs.wishesAndTips) return;

    final announcements = await SupabaseService.getActiveAnnouncements();
    if (announcements.isEmpty) return;

    final seen = CacheService.getSeenAnnouncementIds();
    final now = DateTime.now();

    for (final item in announcements) {
      if (seen.contains(item.id) || !item.isDeliverableAt(now)) continue;
      await CacheService.markAnnouncementSeen(item.id);

      final osId = 4000 + (item.id.hashCode & 0x0FFF);
      final sched = item.scheduledFor?.toLocal();
      if (sched != null && sched.isAfter(now.add(const Duration(minutes: 1)))) {
        await _scheduleInexact(
          osId: osId,
          title: item.title,
          body: item.body,
          whenLocal: sched,
          isReminder: false,
          payload: 'notifications',
        );
      } else {
        await _showNow(
          osId: osId,
          inboxId: 'ann_${item.id}',
          title: item.title,
          body: item.body,
          type: AppNotificationType.announcement,
          isReminder: false,
          payload: 'notifications',
        );
      }
    }
  }

  /// Re-applies preferences immediately after user edits Settings toggles.
  static Future<void> applyPreferences(NotificationPreferences prefs) async {
    await CacheService.saveNotificationPreferences(prefs);
    if (!prefs.enabled) {
      await _plugin.cancelAll();
    } else {
      await requestPermissionIfNeeded();
    }
  }
}
