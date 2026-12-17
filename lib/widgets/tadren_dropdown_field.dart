import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../theme/app_theme.dart';

class TadrenSelectOption<T> {
  final T value;
  final String label;
  final String? subtitle;
  final Color? leadingColor;
  final IconData? leadingIcon;

  const TadrenSelectOption({
    required this.value,
    required this.label,
    this.subtitle,
    this.leadingColor,
    this.leadingIcon,
  });
}

class _PickedSelectResult<T> {
  final T value;
  const _PickedSelectResult(this.value);
}

Future<T?> showTadrenSelectSheet<T>(
  BuildContext context, {
  required String title,
  required List<TadrenSelectOption<T>> options,
  T? selectedValue,
  ValueChanged<T>? onSelected,
}) async {
  final picked = await _showTadrenSelectSheetResult<T>(
    context,
    title: title,
    options: options,
    selectedValue: selectedValue,
  );
  if (picked != null) {
    onSelected?.call(picked.value);
    return picked.value;
  }
  return null;
}

Future<_PickedSelectResult<T>?> _showTadrenSelectSheetResult<T>(
  BuildContext context, {
  required String title,
  required List<TadrenSelectOption<T>> options,
  T? selectedValue,
}) {
  final c = context.appColors;
  return showModalBottomSheet<_PickedSelectResult<T>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) {
      final maxHeight = MediaQuery.sizeOf(sheetCtx).height * 0.72;
      return Container(
        constraints: BoxConstraints(maxHeight: maxHeight),
        decoration: BoxDecoration(
          color: c.surfaceCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          border: Border(top: BorderSide(color: c.subtleBorder, width: 1)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 10),
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: c.subtleBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 10, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      constraints:
                          const BoxConstraints(minWidth: 44, minHeight: 44),
                      icon: Icon(
                        PhosphorIconsRegular.x,
                        size: 18,
                        color: c.textSecondary,
                      ),
                      onPressed: () => Navigator.pop(sheetCtx),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: c.subtleBorder),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: options.map((opt) {
                      final isSelected = opt.value == selectedValue;
                      return InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          Navigator.pop(
                            sheetCtx,
                            _PickedSelectResult<T>(opt.value),
                          );
                        },
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                            color: isSelected
                                ? c.accentPrimary.withValues(alpha: 0.08)
                                : Colors.transparent,
                            child: Row(
                              children: [
                                if (opt.leadingColor != null) ...[
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: opt.leadingColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                ] else if (opt.leadingIcon != null) ...[
                                  Icon(
                                    opt.leadingIcon,
                                    size: 17,
                                    color: isSelected
                                        ? c.accentPrimary
                                        : c.textSecondary,
                                  ),
                                  const SizedBox(width: 12),
                                ],
                                Expanded(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        opt.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: isSelected
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: isSelected
                                              ? c.accentPrimary
                                              : c.textPrimary,
                                        ),
                                      ),
                                      if (opt.subtitle != null &&
                                          opt.subtitle!.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          opt.subtitle!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: c.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                if (isSelected)
                                  Icon(
                                    PhosphorIconsBold.check,
                                    size: 16,
                                    color: c.accentPrimary,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class TadrenDropdownField<T> extends StatelessWidget {
  final String? labelText;
  final String sheetTitle;
  final String? hintText;
  final IconData? prefixIcon;
  final T? value;
  final List<TadrenSelectOption<T>> options;
  final ValueChanged<T?>? onChanged;
  final FormFieldValidator<T>? validator;

  const TadrenDropdownField({
    super.key,
    this.labelText,
    required this.sheetTitle,
    this.hintText,
    this.prefixIcon,
    required this.value,
    required this.options,
    required this.onChanged,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    TadrenSelectOption<T>? selectedOption;
    for (final opt in options) {
      if (opt.value == value) {
        selectedOption = opt;
        break;
      }
    }

    return FormField<T>(
      initialValue: value,
      validator: validator,
      builder: (state) {
        final effectiveValue = value ?? state.value;
        TadrenSelectOption<T>? effectiveOpt = selectedOption;
        if (effectiveOpt == null) {
          for (final opt in options) {
            if (opt.value == effectiveValue) {
              effectiveOpt = opt;
              break;
            }
          }
        }
        final hasError = state.hasError && state.errorText != null;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (labelText != null && labelText!.isNotEmpty) ...[
              Text(
                labelText!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: c.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
            ],
            Material(
              color: c.surfaceElevated,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onChanged == null || options.isEmpty
                    ? null
                    : () async {
                        FocusScope.of(context).unfocus();
                        final picked = await _showTadrenSelectSheetResult<T>(
                          context,
                          title: sheetTitle,
                          options: options,
                          selectedValue: effectiveValue,
                        );
                        if (picked != null) {
                          state.didChange(picked.value);
                          onChanged!(picked.value);
                        }
                      },
                child: Container(
                  constraints: const BoxConstraints(minHeight: 50),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: hasError ? c.accentPrimary : c.subtleBorder,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      if (effectiveOpt?.leadingColor != null) ...[
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: effectiveOpt!.leadingColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 9),
                      ] else if (prefixIcon != null) ...[
                        Icon(prefixIcon, size: 18, color: c.textSecondary),
                        const SizedBox(width: 9),
                      ],
                      Expanded(
                        child: Text(
                          effectiveOpt?.label ?? hintText ?? 'Select',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: effectiveOpt != null
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: effectiveOpt != null
                                ? c.textPrimary
                                : c.textMuted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        PhosphorIconsRegular.caretUpDown,
                        size: 16,
                        color: c.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (hasError) ...[
              const SizedBox(height: 5),
              Text(
                state.errorText!,
                style: TextStyle(fontSize: 11.5, color: c.accentPrimary),
              ),
            ],
          ],
        );
      },
    );
  }
}
