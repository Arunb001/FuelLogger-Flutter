import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../theme/app_theme.dart';

/// Circular user profile avatar used on Home (`size: 32`) and Account & Settings (`size: 52`).
/// Renders custom uploaded avatar / Google profile photo, or falls back crisply to
/// initial letter badge or guest user glyph with restrained Obsidian / Swiss Light framing.
class UserAvatarWidget extends StatelessWidget {
  final String displayName;
  final String? avatarUrl;
  final double size;
  final bool isGuest;
  final VoidCallback? onTap;
  final String? tooltip;

  const UserAvatarWidget({
    super.key,
    required this.displayName,
    this.avatarUrl,
    this.size = 32,
    this.isGuest = false,
    this.onTap,
    this.tooltip,
  });

  String _initialLetter() {
    final clean = displayName.trim();
    if (clean.isEmpty) return 'T';
    return clean.substring(0, 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final cleanUrl = avatarUrl?.trim() ?? '';
    final hasNetworkPhoto = cleanUrl.startsWith('http');

    final Widget fallback = Center(
      child: isGuest && (displayName.trim().isEmpty || displayName == 'Guest Rider')
          ? Icon(
              PhosphorIconsRegular.user,
              size: size * 0.48,
              color: c.textSecondary,
            )
          : Text(
              _initialLetter(),
              style: TextStyle(
                fontFamily: AppTextStyles.displayFontFamily,
                fontSize: size * 0.44,
                fontWeight: FontWeight.w700,
                color: c.textPrimary,
                height: 1.0,
              ),
            ),
    );

    final Widget avatar = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.surfaceElevated,
        shape: BoxShape.circle,
        border: Border.all(
          color: c.accentPrimary.withOpacity(hasNetworkPhoto ? 0.65 : 0.8),
          width: size >= 44 ? 1.5 : 1.1,
        ),
      ),
      child: ClipOval(
        child: hasNetworkPhoto
            ? Image.network(
                cleanUrl,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => fallback,
              )
            : fallback,
      ),
    );

    if (onTap == null) return avatar;

    final clickable = Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: avatar,
      ),
    );

    return tooltip != null ? Tooltip(message: tooltip!, child: clickable) : clickable;
  }
}
