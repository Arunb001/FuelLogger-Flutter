import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app.dart';
import 'config/env.dart';
import 'config/env_prod.dart';
import 'config/version.dart';
import 'services/cache_service.dart';
import 'services/notification_service.dart';
import 'services/secure_storage_service.dart';
import 'services/telemetry_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Initialize PROD Environment & Firebase Telemetry (PROD flavor isolated)
  EnvProd.init();
  await TelemetryService.init(
    flavor: AppConfig.flavor,
    appVersion: AppVersion.appVersion,
    buildNumber: AppVersion.buildNumber,
  );

  // 2. Initialize Cache, Supabase & Notifications
  await CacheService.init();
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    anonKey: AppConfig.supabaseAnonKey,
    authOptions: FlutterAuthClientOptions(
      localStorage: SecureLocalStorage(),
    ),
  );
  await NotificationService.init(
    supabaseUrl: AppConfig.supabaseUrl,
    supabaseAnonKey: AppConfig.supabaseAnonKey,
  );

  runApp(const FuelLoggerApp());
}
