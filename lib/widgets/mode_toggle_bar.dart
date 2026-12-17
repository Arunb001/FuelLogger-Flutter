import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../theme/app_theme.dart';

/// Cockpit segmented bar supporting 2 or more segments with 1px hairline
/// borders and crisp active thumb animation.
class CockpitSegmentedBar<T> extends StatelessWidget {
  final T value;
  final List<CockpitSegment<T>> segments;
  final ValueChanged<T> onChanged;
  final double height;

  const CockpitSegmentedBar({
    super.key,
    required this.value,
    required this.segments,
    required this.onChanged,
    this.height = 44,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final activeIdx = segments.indexWhere((s) => s.value == value).clamp(0, segments.length - 1);
    final activeSeg = segments[activeIdx];
    final activeBg = activeSeg.activeColor ?? c.accentPrimary;
    final isDark = context.isDarkTheme;
    final defaultActiveFg = (activeBg == c.costAmber && isDark)
        ? const Color(0xFF0B0B0C)
        : Colors.white;

    final alignmentX = segments.length <= 1
        ? 0.0
        : -1.0 + (2.0 * activeIdx / (segments.length - 1));

    return SizedBox(
      height: height,
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: c.surfaceElevated,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.subtleBorder, width: 1),
              ),
            ),
          ),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(3.5),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final segWidth = constraints.maxWidth / segments.length;
                  return AnimatedAlign(
                    alignment: Alignment(alignmentX, 0),
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    child: Container(
                      width: segWidth,
                      height: double.infinity,
                      decoration: BoxDecoration(
                        color: activeBg,
                        borderRadius: BorderRadius.circular(7.5),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3.5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final seg in segments)
                    Expanded(
                      child: _SegmentTile(
                        icon: seg.icon,
                        label: seg.label,
                        selected: seg.value == value,
                        activeForeground:
                            seg.activeForeground ?? defaultActiveFg,
                        inactiveForeground: c.textSecondary,
                        onTap: () {
                          if (seg.value != value) {
                            HapticFeedback.selectionClick();
                            onChanged(seg.value);
                          }
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CockpitSegment<T> {
  final T value;
  final String label;
  final IconData? icon;
  final Color? activeColor;
  final Color? activeForeground;

  const CockpitSegment({
    required this.value,
    required this.label,
    this.icon,
    this.activeColor,
    this.activeForeground,
  });
}

/// Custom animated sliding pill switcher for toggling between Fuel and Service
/// modes across Upload, Insights, and Logs screens.
class ModeToggleBar extends StatelessWidget {
  final bool isService;
  final ValueChanged<bool> onChanged;
  final String fuelLabel;
  final String serviceLabel;
  final double height;
  final bool showIcons;

  const ModeToggleBar({
    super.key,
    required this.isService,
    required this.onChanged,
    this.fuelLabel = 'Fuel',
    this.serviceLabel = 'Service',
    this.height = 44,
    this.showIcons = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return CockpitSegmentedBar<bool>(
      value: isService,
      onChanged: onChanged,
      height: height,
      segments: [
        CockpitSegment<bool>(
          value: false,
          label: fuelLabel,
          icon: showIcons ? PhosphorIconsRegular.gasPump : null,
          activeColor: c.accentPrimary,
        ),
        CockpitSegment<bool>(
          value: true,
          label: serviceLabel,
          icon: showIcons ? PhosphorIconsRegular.wrench : null,
          activeColor: c.costAmber,
        ),
      ],
    );
  }
}

class _SegmentTile extends StatelessWidget {
  final IconData? icon;
  final String label;
  final bool selected;
  final Color activeForeground;
  final Color inactiveForeground;
  final VoidCallback onTap;

  const _SegmentTile({
    this.icon,
    required this.label,
    required this.selected,
    required this.activeForeground,
    required this.inactiveForeground,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? activeForeground : inactiveForeground;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: fg),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 160),
                  style: TextStyle(
                    fontFamily: AppTextStyles.displayFontFamily,
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: fg,
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
