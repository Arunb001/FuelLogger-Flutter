import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import '../providers/garage_provider.dart';
import '../services/cache_service.dart';
import '../theme/app_theme.dart';
import 'custom_snackbar.dart';

String? _normalizeHexColor(String input) {
  final raw = input.trim().replaceAll('#', '').toUpperCase();
  if (!RegExp(r'^[0-9A-F]{6}$').hasMatch(raw)) return null;
  return '#$raw';
}

/// Shared dialog to manage fuel types and customize each grade's preset color.
/// Callable from both `UploadView` (picker + CRUD) and `Insights` (color edit).
Future<void> showManageFuelTypesDialog(
  BuildContext context, {
  String? selectedFuelType,
  ValueChanged<String>? onSelected,
  VoidCallback? onChanged,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ManageFuelTypesDialog(
      selectedFuelType: selectedFuelType,
      onSelected: onSelected,
      onChanged: onChanged,
    ),
  );
}

class _ManageFuelTypesDialog extends StatefulWidget {
  final String? selectedFuelType;
  final ValueChanged<String>? onSelected;
  final VoidCallback? onChanged;

  const _ManageFuelTypesDialog({
    this.selectedFuelType,
    this.onSelected,
    this.onChanged,
  });

  @override
  State<_ManageFuelTypesDialog> createState() => _ManageFuelTypesDialogState();
}

class _ManageFuelTypesDialogState extends State<_ManageFuelTypesDialog> {
  final _addCtrl = TextEditingController();
  late String? _currentSelection = widget.selectedFuelType;

  @override
  void dispose() {
    _addCtrl.dispose();
    super.dispose();
  }

  Future<void> _openRenameDialog(String oldName) async {
    final renamed = await showDialog<String>(
      context: context,
      builder: (_) => _RenameFuelTypeDialog(oldName: oldName),
    );
    if (!mounted || renamed == null || renamed.trim().isEmpty) return;

    final nextName = renamed.trim();
    if (_currentSelection != null &&
        _currentSelection!.trim().toLowerCase() ==
            oldName.trim().toLowerCase()) {
      _currentSelection = nextName;
      widget.onSelected?.call(nextName);
    }
    widget.onChanged?.call();
    setState(() {});
    showCustomSnackBar(
      context,
      'Renamed "$oldName" → "$nextName" (updates fuel types & past logs).',
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final garage = context.watch<GarageProvider>();
    final types = garage.fuelTypes;

    return AlertDialog(
      backgroundColor: c.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: c.subtleBorder, width: 1),
      ),
      title: const Text(
        'Manage Fuel Types',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _addCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'New Fuel Type',
                        hintText: 'e.g. Shell V-Power',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () {
                      final name = _addCtrl.text.trim();
                      if (name.isEmpty) return;
                      garage.addCustomFuelType(name);
                      _addCtrl.clear();
                      setState(() => _currentSelection = name);
                      widget.onSelected?.call(name);
                      widget.onChanged?.call();
                    },
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(56, 44),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                    child: const Text('Add'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                widget.onSelected != null
                    ? 'Tap a row to select or tap the color dot to customize.'
                    : 'Tap any color dot to customize fuel grade color.',
                style: TextStyle(fontSize: 11.5, color: c.textSecondary),
              ),
              const SizedBox(height: 8),
              for (var index = 0; index < types.length; index++)
                Builder(
                  builder: (context) {
                    final ft = types[index];
                    final colorHex = CacheService.getFuelColorHex(ft);
                    final ftColor = AppTheme.hexToColor(colorHex);
                    final canDelete = types.length > 1;
                    final isSel =
                        _currentSelection != null && ft == _currentSelection;
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      horizontalTitleGap: 8,
                      minLeadingWidth: 28,
                      leading: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => showFuelColorPickerDialog(
                          context,
                          fuelType: ft,
                          onChanged: () {
                            widget.onChanged?.call();
                            if (mounted) setState(() {});
                          },
                        ),
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: ftColor,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: c.subtleBorder,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                      title: Text(
                        ft,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                          color: c.textPrimary,
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            key: Key('rename_fuel_$index'),
                            tooltip: 'Rename fuel grade',
                            padding: EdgeInsets.zero,
                            style: IconButton.styleFrom(
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            constraints: const BoxConstraints(
                              minWidth: 44,
                              minHeight: 44,
                            ),
                            icon: Icon(
                              PhosphorIconsRegular.pencilSimple,
                              color: c.textSecondary,
                              size: 18,
                            ),
                            onPressed: () => _openRenameDialog(ft),
                          ),
                          if (canDelete)
                            IconButton(
                              tooltip: 'Delete $ft',
                              padding: EdgeInsets.zero,
                              style: IconButton.styleFrom(
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 44,
                                minHeight: 44,
                              ),
                              icon: Icon(
                                PhosphorIconsRegular.trashSimple,
                                color: c.accentPrimary,
                                size: 18,
                              ),
                              onPressed: () async {
                                final hasHistory =
                                    garage.hasFuelTypeHistory(ft);
                                if (hasHistory) {
                                  final confirmed = await showDialog<bool>(
                                    context: context,
                                    builder: (confirmCtx) => AlertDialog(
                                      backgroundColor: c.surfaceCard,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                        side: BorderSide(
                                          color: c.subtleBorder,
                                          width: 1,
                                        ),
                                      ),
                                      title: Text('Remove "$ft"?'),
                                      content: const Text(
                                        'This removes it from active fuel pickers only. Past entries in Marks & Insights are kept safely.',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(confirmCtx, false),
                                          child: const Text('Cancel'),
                                        ),
                                        ElevatedButton(
                                          onPressed: () =>
                                              Navigator.pop(confirmCtx, true),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: c.accentPrimary,
                                            foregroundColor: Colors.white,
                                          ),
                                          child: const Text('Remove'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (confirmed != true) return;
                                }
                                garage.removeCustomFuelType(ft);
                                if (_currentSelection != null &&
                                    !garage.fuelTypes
                                        .contains(_currentSelection) &&
                                    garage.fuelTypes.isNotEmpty) {
                                  _currentSelection = garage.fuelTypes.first;
                                  widget.onSelected?.call(_currentSelection!);
                                }
                                widget.onChanged?.call();
                                if (mounted) setState(() {});
                              },
                            )
                          else
                            SizedBox(
                              width: 44,
                              height: 44,
                              child: Center(
                                child: Icon(
                                  PhosphorIconsRegular.lock,
                                  size: 15,
                                  color: c.textMuted,
                                ),
                              ),
                            ),
                        ],
                      ),
                      onTap: () {
                        if (widget.onSelected != null) {
                          FocusScope.of(context).unfocus();
                          _currentSelection = ft;
                          widget.onSelected!(ft);
                          Navigator.pop(context);
                        } else {
                          showFuelColorPickerDialog(
                            context,
                            fuelType: ft,
                            onChanged: () {
                              widget.onChanged?.call();
                              if (mounted) setState(() {});
                            },
                          );
                        }
                      },
                    );
                  },
                ),
              if (types.length <= 1)
                Text(
                  'At least 1 fuel type must remain.',
                  style: TextStyle(fontSize: 11, color: c.textMuted),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            FocusScope.of(context).unfocus();
            Navigator.pop(context);
          },
          child: const Text('Done'),
        ),
      ],
    );
  }
}

class _RenameFuelTypeDialog extends StatefulWidget {
  final String oldName;

  const _RenameFuelTypeDialog({required this.oldName});

  @override
  State<_RenameFuelTypeDialog> createState() => _RenameFuelTypeDialogState();
}

class _RenameFuelTypeDialogState extends State<_RenameFuelTypeDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _ctrl =
      TextEditingController(text: widget.oldName);
  bool _saving = false;
  String? _serverError;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;

    final nextName = _ctrl.text.trim();
    if (nextName == widget.oldName.trim()) {
      Navigator.pop(context);
      return;
    }

    setState(() {
      _saving = true;
      _serverError = null;
    });

    final garage = context.read<GarageProvider>();
    garage.clearFuelTypeError();
    final ok = await garage.renameFuelType(widget.oldName, nextName);
    if (!mounted) return;

    if (ok) {
      Navigator.pop(context, nextName);
    } else {
      setState(() {
        _saving = false;
        _serverError = garage.lastFuelTypeError ??
            'Could not rename "${widget.oldName}". Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final garage = context.read<GarageProvider>();
    final oldLower = widget.oldName.trim().toLowerCase();

    return AlertDialog(
      backgroundColor: c.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: c.subtleBorder, width: 1),
      ),
      title: const Text(
        'Rename Fuel Grade',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Updates this grade and all past fuel logs across your garage.',
                style: TextStyle(fontSize: 12, color: c.textSecondary),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('rename_fuel_input'),
                controller: _ctrl,
                autofocus: true,
                enabled: !_saving,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Fuel Grade Name *',
                  hintText: 'e.g. XP95 / Power',
                  errorText: _serverError,
                  errorMaxLines: 3,
                ),
                onChanged: (_) {
                  if (_serverError != null) {
                    setState(() => _serverError = null);
                  }
                },
                onFieldSubmitted: (_) => _submit(),
                validator: (value) {
                  final clean = (value ?? '').trim();
                  if (clean.isEmpty) {
                    return 'Fuel grade name cannot be empty.';
                  }
                  final lower = clean.toLowerCase();
                  final isDup = garage.fuelTypes.any((existing) {
                    final existingLower = existing.trim().toLowerCase();
                    return existingLower == lower && existingLower != oldLower;
                  });
                  if (isDup) {
                    return '"$clean" already exists in fuel types.';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          style: TextButton.styleFrom(minimumSize: const Size(64, 44)),
          child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
        ),
        ElevatedButton(
          key: const Key('confirm_rename_fuel_btn'),
          onPressed: _saving ? null : _submit,
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(72, 44),
            backgroundColor: c.accentPrimary,
            foregroundColor: Colors.white,
          ),
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Save'),
        ),
      ],
    );
  }
}

/// Color swatch & custom `#RRGGBB` hex dialog for a specific fuel grade preset.
Future<void> showFuelColorPickerDialog(
  BuildContext context, {
  required String fuelType,
  VoidCallback? onChanged,
}) {
  final garage = context.read<GarageProvider>();
  final currentHex = CacheService.getFuelColorHex(fuelType);
  final swatches = <_ColorOption>[
    for (final hex in CacheService.fuelColorPalette)
      _ColorOption(keyValue: hex, color: AppTheme.hexToColor(hex)),
    for (final s in AppTheme.vehicleCustomHexSwatches)
      if (!CacheService.fuelColorPalette
          .any((e) => e.toUpperCase() == s.toUpperCase()))
        _ColorOption(keyValue: s, color: AppTheme.hexToColor(s)),
  ];

  return showDialog<void>(
    context: context,
    builder: (_) => _CustomHexColorDialog(
      title: 'Color for "$fuelType"',
      initialKey: currentHex,
      initialHex: currentHex,
      hintHex: 'E63946',
      presets: swatches,
      onSelected: (value) {
        garage.updateFuelTypeColor(fuelType, value);
        onChanged?.call();
      },
    ),
  );
}

/// Shared swatch & custom `#RRGGBB` hex dialog for customizing a vehicle's
/// colorKey (`'red'`..`'cyan'` or custom `'#RRGGBB'`).
Future<void> showVehicleColorPickerDialog(
  BuildContext context, {
  required String currentColorKey,
  required ValueChanged<String> onColorSelected,
}) {
  final c = context.appColors;
  final currentColor = AppTheme.resolveVehicleColor(
    currentColorKey,
    fallback: c.accentPrimary,
  );
  final initialHex =
      '#${currentColor.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

  final presets = <_ColorOption>[
    for (final entry in AppTheme.vehiclePrimaryColors.entries)
      _ColorOption(keyValue: entry.key, color: entry.value),
    for (final hex in AppTheme.vehicleCustomHexSwatches)
      _ColorOption(keyValue: hex, color: AppTheme.hexToColor(hex)),
  ];

  return showDialog<void>(
    context: context,
    builder: (_) => _CustomHexColorDialog(
      title: 'Vehicle Color',
      sectionLabel: 'CURATED PRESETS',
      initialKey: currentColorKey,
      initialHex: initialHex,
      hintHex: '3B82F6',
      presets: presets,
      onSelected: onColorSelected,
    ),
  );
}

class _ColorOption {
  final String keyValue;
  final Color color;

  const _ColorOption({required this.keyValue, required this.color});
}

class _CustomHexColorDialog extends StatefulWidget {
  final String title;
  final String? sectionLabel;
  final String initialKey;
  final String initialHex;
  final String hintHex;
  final List<_ColorOption> presets;
  final ValueChanged<String> onSelected;

  const _CustomHexColorDialog({
    required this.title,
    this.sectionLabel,
    required this.initialKey,
    required this.initialHex,
    required this.hintHex,
    required this.presets,
    required this.onSelected,
  });

  @override
  State<_CustomHexColorDialog> createState() => _CustomHexColorDialogState();
}

class _CustomHexColorDialogState extends State<_CustomHexColorDialog> {
  late final TextEditingController _hexCtrl;
  String? _hexError;

  @override
  void initState() {
    super.initState();
    _hexCtrl = TextEditingController(
      text: widget.initialHex.toUpperCase().replaceAll('#', ''),
    );
  }

  @override
  void dispose() {
    _hexCtrl.dispose();
    super.dispose();
  }

  void _commitAndClose(String value) {
    FocusScope.of(context).unfocus();
    widget.onSelected(value);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final typedHex = _normalizeHexColor(_hexCtrl.text);
    final previewColor = typedHex != null
        ? AppTheme.hexToColor(typedHex)
        : AppTheme.hexToColor(widget.initialHex);

    return AlertDialog(
      backgroundColor: c.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: c.subtleBorder, width: 1),
      ),
      title: Text(
        widget.title,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 16,
          color: c.textPrimary,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.sectionLabel != null) ...[
              Text(widget.sectionLabel!, style: AppTextStyles.sectionHeader(c)),
              const SizedBox(height: 10),
            ],
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: widget.presets.map((opt) {
                final isSel =
                    opt.keyValue.toLowerCase() == widget.initialKey.toLowerCase();
                return GestureDetector(
                  onTap: () => _commitAndClose(opt.keyValue),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: opt.color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSel ? c.textPrimary : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                    child: isSel
                        ? const Icon(
                            PhosphorIconsBold.check,
                            size: 14,
                            color: Colors.white,
                          )
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: previewColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: c.subtleBorder, width: 1.5),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _hexCtrl,
                    textCapitalization: TextCapitalization.characters,
                    maxLength: 7,
                    onChanged: (_) => setState(() => _hexError = null),
                    style: AppTextStyles.mono(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                    decoration: InputDecoration(
                      counterText: '',
                      prefixText: '#',
                      labelText: 'Custom Hex',
                      hintText: widget.hintHex,
                      errorText: _hexError,
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () {
                    final clean = _normalizeHexColor(_hexCtrl.text);
                    if (clean == null) {
                      setState(() => _hexError = '6 hex chars');
                      return;
                    }
                    _commitAndClose(clean);
                  },
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                  child: const Text('Apply'),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            FocusScope.of(context).unfocus();
            Navigator.pop(context);
          },
          child: Text('Close', style: TextStyle(color: c.textSecondary)),
        ),
      ],
    );
  }
}
