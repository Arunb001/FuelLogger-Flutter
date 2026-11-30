import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

/// Custom animated sliding pill switcher for toggling between Fuel and Service
/// modes across Upload, Insights, and Logs screens (P8.4).
class ModeToggleBar extends StatelessWidget {
  final bool isService;
  final ValueChanged<bool> onChanged;
  final String fuelLabel;
  final String serviceLabel;

  const ModeToggleBar({
    super.key,
    required this.isService,
    required this.onChanged,
    this.fuelLabel = 'Fuel',
    this.serviceLabel = 'Service',
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final activeColor = isService ? c.costAmber : c.accentPrimary;
    final activeForeground = (isService && context.isDarkTheme)
        ? const Color(0xFF14161C)
        : Colors.white;

    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: c.subtleBorder.withOpacity(context.isDarkTheme ? 0.8 : 1.0),
          width: 0.9,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segmentWidth = constraints.maxWidth / 2;
          return Stack(
            children: [
              AnimatedAlign(
                alignment:
                    isService ? Alignment.centerRight : Alignment.centerLeft,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: Container(
                  width: segmentWidth,
                  height: double.infinity,
                  decoration: BoxDecoration(
                    color: activeColor,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: activeColor.withOpacity(0.28),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: _ToggleSegment(
                      icon: Icons.local_gas_station_rounded,
                      label: fuelLabel,
                      selected: !isService,
                      activeForeground: activeForeground,
                      inactiveForeground: c.textSecondary,
                      onTap: () {
                        if (isService) {
                          HapticFeedback.selectionClick();
                          onChanged(false);
                        }
                      },
                    ),
                  ),
                  Expanded(
                    child: _ToggleSegment(
                      icon: Icons.build_circle_outlined,
                      label: serviceLabel,
                      selected: isService,
                      activeForeground: activeForeground,
                      inactiveForeground: c.textSecondary,
                      onTap: () {
                        if (!isService) {
                          HapticFeedback.selectionClick();
                          onChanged(true);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ToggleSegment extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final Color activeForeground;
  final Color inactiveForeground;
  final VoidCallback onTap;

  const _ToggleSegment({
    required this.icon,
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
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: selected ? 1.06 : 0.96,
                duration: const Duration(milliseconds: 180),
                child: Icon(icon, size: 17, color: fg),
              ),
              const SizedBox(width: 7),
              Flexible(
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 180),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: fg,
                    fontFamily:
                        Theme.of(context).textTheme.bodyMedium?.fontFamily,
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
