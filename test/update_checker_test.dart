import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_logger/models/app_update_config.dart';
import 'package:fuel_logger/services/update_checker_service.dart';

void main() {
  group('AppUpdateConfig & UpdateCheckerService', () {
    test('allows N, N-1, N-2 and forces N-3 when non-critical', () {
      const cfg = AppUpdateConfig(
        latestVersion: '2.17.5',
        latestBuild: 26,
        minSupportedBuild: 24,
        isCritical: false,
      );

      expect(UpdateCheckerService.evaluate(26, cfg), UpdateRequirement.upToDate);
      expect(UpdateCheckerService.evaluate(25, cfg), UpdateRequirement.optionalUpdate);
      expect(UpdateCheckerService.evaluate(24, cfg), UpdateRequirement.optionalUpdate);
      expect(UpdateCheckerService.evaluate(23, cfg), UpdateRequirement.forceUpdate);
    });

    test('forces immediate update when isCritical is true regardless of minSupportedBuild', () {
      const cfg = AppUpdateConfig(
        latestVersion: '2.17.4',
        latestBuild: 25,
        minSupportedBuild: 23,
        isCritical: true,
      );

      expect(UpdateCheckerService.evaluate(25, cfg), UpdateRequirement.upToDate);
      expect(UpdateCheckerService.evaluate(24, cfg), UpdateRequirement.forceUpdate);
      expect(UpdateCheckerService.evaluate(23, cfg), UpdateRequirement.forceUpdate);
    });

    test('defaults minSupportedBuild to latestBuild - 2 when omitted', () {
      const cfg = AppUpdateConfig(
        latestVersion: '3.0.0',
        latestBuild: 28,
        minSupportedBuild: 0,
        isCritical: false,
      );

      expect(cfg.effectiveMinSupportedBuild, 26);
      expect(UpdateCheckerService.evaluate(26, cfg), UpdateRequirement.optionalUpdate);
      expect(UpdateCheckerService.evaluate(25, cfg), UpdateRequirement.forceUpdate);
    });

    test('roundtrips JSON cleanly with defensive defaults', () {
      final parsed = AppUpdateConfig.fromJson({
        'platform': 'android',
        'latest_version': '2.17.3',
        'latest_build': 24,
        'min_supported_build': 22,
        'is_critical': true,
        'update_title': 'Critical Update',
        'update_notes': 'Required fix',
      });

      expect(parsed.isCritical, isTrue);
      expect(parsed.playStoreUrl, contains('com.fuellogger.app'));
      final serialized = AppUpdateConfig.fromJson(parsed.toJson());
      expect(serialized.latestBuild, 24);
      expect(serialized.updateTitle, 'Critical Update');
    });
  });
}
