import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../theme/app_theme.dart';

/// Live state descriptor for [KeyboardInputHud], used by forms to sync active
/// field label, typed preview, and focus navigation cleanly via [ValueNotifier].
class KeyboardHudData {
  final String label;
  final String value;
  final String placeholder;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final VoidCallback onDone;

  const KeyboardHudData({
    required this.label,
    required this.value,
    this.placeholder = 'Enter value',
    this.onPrev,
    this.onNext,
    required this.onDone,
  });
}

/// Floating HUD pinned directly above the system keyboard when typing in modal
/// forms so the active field label and live typed text stay clearly visible.
class KeyboardInputHud extends StatelessWidget {
  final String label;
  final String value;
  final String placeholder;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final VoidCallback onDone;

  const KeyboardInputHud({
    super.key,
    required this.label,
    required this.value,
    this.placeholder = 'Enter value',
    this.onPrev,
    this.onNext,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final hasValue = value.isNotEmpty;

    return Container(
      key: const Key('keyboard_input_hud'),
      margin: const EdgeInsets.fromLTRB(10, 4, 10, 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: c.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.subtleBorder, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(context.isDarkTheme ? 0.55 : 0.12),
            blurRadius: 12,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: c.accentPrimary.withOpacity(0.14),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              label.toUpperCase(),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
                color: c.accentPrimary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              hasValue ? value : placeholder,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: hasValue
                  ? AppTextStyles.mono(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    )
                  : TextStyle(
                      fontSize: 13,
                      color: c.textMuted,
                    ),
            ),
          ),
          if (onPrev != null || onNext != null) ...[
            _HudIconBtn(
              key: const Key('keyboard_hud_prev_btn'),
              icon: PhosphorIconsRegular.caretLeft,
              tooltip: 'Previous field',
              onTap: onPrev,
            ),
            const SizedBox(width: 2),
            _HudIconBtn(
              key: const Key('keyboard_hud_next_btn'),
              icon: PhosphorIconsRegular.caretRight,
              tooltip: 'Next field',
              onTap: onNext,
            ),
            const SizedBox(width: 6),
          ],
          Material(
            color: Colors.transparent,
            child: InkWell(
              key: const Key('keyboard_hud_done_btn'),
              onTap: onDone,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: c.accentPrimary.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Done',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: c.accentPrimary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HudIconBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  const _HudIconBtn({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final enabled = onTap != null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(7),
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 28,
            height: 28,
            child: Icon(
              icon,
              size: 15,
              color: enabled ? c.textPrimary : c.textMuted.withOpacity(0.45),
            ),
          ),
        ),
      ),
    );
  }
}
