import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../theme/app_theme.dart';

/// Non-clipping tabular date picker input for narrow two-column form rows.
class CompactDateField extends StatelessWidget {
  final TextEditingController controller;
  final String labelText;
  final String? hintText;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  final FormFieldValidator<String>? validator;
  final bool useStandardFieldStyle;

  const CompactDateField({
    super.key,
    required this.controller,
    required this.labelText,
    required this.onTap,
    this.hintText,
    this.onClear,
    this.validator,
    this.useStandardFieldStyle = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final hasValue = controller.text.trim().isNotEmpty;

    return TextFormField(
      controller: controller,
      readOnly: true,
      onTap: onTap,
      style: useStandardFieldStyle
          ? TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w500,
              color: c.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            )
          : AppTextStyles.mono(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
            ),
      validator: validator,
      decoration: InputDecoration(
        labelText: labelText,
        hintText: hintText,
        isDense: !useStandardFieldStyle,
        contentPadding: useStandardFieldStyle
            ? const EdgeInsets.symmetric(horizontal: 14, vertical: 13)
            : const EdgeInsets.fromLTRB(10, 14, 4, 14),
        prefixIcon: useStandardFieldStyle
            ? Icon(
                PhosphorIconsRegular.calendar,
                size: 18,
                color: c.textSecondary,
              )
            : null,
        suffixIconConstraints: useStandardFieldStyle
            ? null
            : const BoxConstraints(
                minWidth: 30,
                minHeight: 34,
              ),
        suffixIcon: (onClear != null && hasValue)
            ? GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onClear,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Icon(
                    PhosphorIconsRegular.xCircle,
                    size: 16,
                    color: c.textSecondary,
                  ),
                ),
              )
            : (useStandardFieldStyle
                ? null
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Icon(
                      PhosphorIconsRegular.calendar,
                      size: 15,
                      color: c.textSecondary,
                    ),
                  )),
      ),
    );
  }
}

/// Renders two form fields side-by-side at normal scales and automatically
/// stacks them vertically on very narrow screens or large accessibility scales
/// (`> 1.22x`) so `YYYY-MM-DD` values never clip.
class ResponsiveTwoFieldRow extends StatelessWidget {
  final Widget left;
  final Widget right;
  final double gap;
  final double minRowWidth;

  const ResponsiveTwoFieldRow({
    super.key,
    required this.left,
    required this.right,
    this.gap = 10,
    this.minRowWidth = 280,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaledSize = MediaQuery.textScalerOf(context).scale(14.0);
        final shouldStack =
            constraints.maxWidth < minRowWidth || scaledSize > 17.2;
        if (shouldStack) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              left,
              SizedBox(height: gap),
              right,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: left),
            SizedBox(width: gap),
            Expanded(child: right),
          ],
        );
      },
    );
  }
}
