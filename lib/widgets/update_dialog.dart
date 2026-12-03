import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/env.dart';
import '../config/version.dart';
import '../services/update_checker_service.dart';
import '../theme/app_theme.dart';

class UpdateDialog {
  static bool _optionalPromptedThisSession = false;
  static bool _checking = false;
  static bool _dialogVisible = false;
  static DateTime? _lastCheckedAt;

  static void resetSessionFlag() {
    _optionalPromptedThisSession = false;
    _lastCheckedAt = null;
  }

  static Future<void> checkAndShow(
    BuildContext context, {
    bool respectCooldown = false,
  }) async {
    if (_checking || _dialogVisible) return;
    if (respectCooldown &&
        _lastCheckedAt != null &&
        DateTime.now().difference(_lastCheckedAt!) < const Duration(minutes: 5)) {
      return;
    }

    _checking = true;
    try {
      final result = await UpdateCheckerService.checkForUpdate(
        installedBuild: AppVersion.buildNumber,
      );
      _lastCheckedAt = DateTime.now();

      if (!result.needsPrompt || result.config == null || !context.mounted) {
        return;
      }
      if (!result.isForce && _optionalPromptedThisSession) {
        return;
      }

      if (!result.isForce) {
        _optionalPromptedThisSession = true;
      }

      _dialogVisible = true;
      try {
        await showDialog<void>(
          context: context,
          barrierDismissible: !result.isForce,
          useRootNavigator: true,
          builder: (ctx) => _UpdatePromptDialog(result: result),
        );
      } finally {
        _dialogVisible = false;
      }
    } finally {
      _checking = false;
    }
  }
}

class _UpdatePromptDialog extends StatelessWidget {
  final UpdateCheckResult result;

  const _UpdatePromptDialog({required this.result});

  Future<void> _openStore(String url) async {
    final playMarketUri = Uri.parse('market://details?id=com.fuellogger.app');
    final webUri = Uri.parse(url);
    try {
      if (await launchUrl(playMarketUri, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {}
    try {
      await launchUrl(webUri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final cfg = result.config!;
    final isForce = result.isForce;
    final accent = isForce ? c.accentPrimary : c.distanceBlue;

    return PopScope(
      canPop: !isForce,
      child: AlertDialog(
        backgroundColor: c.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: c.subtleBorder, width: 1),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: accent.withOpacity(0.14),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: accent.withOpacity(0.3)),
              ),
              child: Icon(
                PhosphorIconsRegular.arrowCircleUp,
                color: accent,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                isForce ? 'Update Required' : cfg.updateTitle,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isForce
                  ? 'This version (Build ${result.installedBuild}) is no longer supported. Please update to v${cfg.latestVersion} (Build ${cfg.latestBuild}) to continue.'
                  : 'Version ${cfg.latestVersion} (Build ${cfg.latestBuild}) is available on Google Play.',
              style: TextStyle(
                fontSize: 13,
                color: c.textSecondary,
                height: 1.4,
              ),
            ),
            if (cfg.updateNotes.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.surfaceElevated,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: c.subtleBorder),
                ),
                child: Text(
                  cfg.updateNotes,
                  style: TextStyle(
                    fontSize: 12,
                    color: c.textSecondary,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (!isForce)
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Later', style: TextStyle(color: c.textMuted)),
            ),
          if (isForce && AppConfig.isDev)
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Bypass (DEV Test)',
                style: TextStyle(color: c.costAmber, fontSize: 12),
              ),
            ),
          ElevatedButton.icon(
            onPressed: () => _openStore(cfg.playStoreUrl),
            icon: const Icon(PhosphorIconsRegular.arrowSquareOut, size: 15),
            label: const Text('Update Now'),
            style: ElevatedButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
