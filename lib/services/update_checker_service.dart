import 'dart:async';
import '../models/app_update_config.dart';
import 'cache_service.dart';
import 'supabase_service.dart';

enum UpdateRequirement {
  upToDate,
  optionalUpdate,
  forceUpdate,
}

class UpdateCheckResult {
  final UpdateRequirement requirement;
  final AppUpdateConfig? config;
  final int installedBuild;

  const UpdateCheckResult({
    required this.requirement,
    required this.installedBuild,
    this.config,
  });

  bool get needsPrompt => requirement != UpdateRequirement.upToDate;
  bool get isForce => requirement == UpdateRequirement.forceUpdate;
}

/// Evaluates installed build versions against `public.app_config` in Supabase.
class UpdateCheckerService {
  /// Returns [UpdateRequirement.forceUpdate] when [installedBuild] falls below
  /// [config.effectiveMinSupportedBuild] (critical update or > 2 versions behind),
  /// [UpdateRequirement.optionalUpdate] when 1-2 versions behind, and
  /// [UpdateRequirement.upToDate] otherwise.
  static UpdateRequirement evaluate(int installedBuild, AppUpdateConfig config) {
    if (config.latestBuild <= 0) return UpdateRequirement.upToDate;

    final minBuild = config.effectiveMinSupportedBuild;
    if (installedBuild < minBuild) {
      return UpdateRequirement.forceUpdate;
    }
    if (installedBuild < config.latestBuild) {
      return UpdateRequirement.optionalUpdate;
    }
    return UpdateRequirement.upToDate;
  }

  /// Checks `public.app_config` with a short timeout and safe offline handling.
  /// Offline users are never blocked unless an earlier cached check already flagged a forced update.
  static Future<UpdateCheckResult> checkForUpdate({
    required int installedBuild,
    String platform = 'android',
  }) async {
    try {
      final res = await SupabaseService.client
          .from('app_config')
          .select()
          .eq('platform', platform)
          .maybeSingle()
          .timeout(const Duration(seconds: 4));

      if (res != null) {
        final config = AppUpdateConfig.fromJson(res);
        await CacheService.saveCachedUpdateConfig(config);
        return UpdateCheckResult(
          requirement: evaluate(installedBuild, config),
          installedBuild: installedBuild,
          config: config,
        );
      }
    } catch (_) {
      final cached = CacheService.getCachedUpdateConfig();
      if (cached != null &&
          evaluate(installedBuild, cached) == UpdateRequirement.forceUpdate) {
        return UpdateCheckResult(
          requirement: UpdateRequirement.forceUpdate,
          installedBuild: installedBuild,
          config: cached,
        );
      }
    }

    return UpdateCheckResult(
      requirement: UpdateRequirement.upToDate,
      installedBuild: installedBuild,
    );
  }
}
