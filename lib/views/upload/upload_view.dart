import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import '../../providers/garage_provider.dart';
import '../../services/cache_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/custom_snackbar.dart';
import '../../widgets/mode_toggle_bar.dart';
import '../../widgets/service_editor.dart';
import '../../widgets/vehicle_appbar_title.dart';

enum _FuelNumericField { cost, liters, odometer }

class UploadView extends StatefulWidget {
  final bool initialIsService;
  final bool isModalSheet;

  const UploadView({
    super.key,
    this.initialIsService = false,
    this.isModalSheet = false,
  });

  @override
  State<UploadView> createState() => _UploadViewState();
}

class _UploadViewState extends State<UploadView> {
  final _formKey = GlobalKey<FormState>();

  final _snoController = TextEditingController();
  final _dateController = TextEditingController();
  final _costController = TextEditingController();
  final _litersController = TextEditingController();
  final _odoController = TextEditingController();
  final _densityController = TextEditingController();
  final _stationController = TextEditingController();
  final _remarkController = TextEditingController();

  final _costFocus = FocusNode();
  final _litersFocus = FocusNode();
  final _odoFocus = FocusNode();

  late bool _isServiceMode;
  String _selectedFuelType = 'Standard petrol';
  String? _selectedFuelCardId;
  String _fillFlag = 'F';
  bool _isUploading = false;
  bool _editingEntryNum = false;
  bool _showOptional = false;
  bool _useCustomKeypad = true;
  _FuelNumericField _activeField = _FuelNumericField.cost;

  @override
  void initState() {
    super.initState();
    _isServiceMode = widget.initialIsService;
    final garage = context.read<GarageProvider>();
    _snoController.text = garage.summary.nextSno.toString();
    _dateController.text = DateFormat('yyyy-MM-dd').format(DateTime.now());
    if (garage.summary.isCycleOpen) {
      _fillFlag = 'P';
    }
    if (garage.fuelTypes.isNotEmpty) {
      _selectedFuelType = garage.fuelTypes.first;
    }
  }

  @override
  void dispose() {
    _snoController.dispose();
    _dateController.dispose();
    _costController.dispose();
    _litersController.dispose();
    _odoController.dispose();
    _densityController.dispose();
    _stationController.dispose();
    _remarkController.dispose();
    _costFocus.dispose();
    _litersFocus.dispose();
    _odoFocus.dispose();
    super.dispose();
  }

  TextEditingController get _activeController {
    switch (_activeField) {
      case _FuelNumericField.cost:
        return _costController;
      case _FuelNumericField.liters:
        return _litersController;
      case _FuelNumericField.odometer:
        return _odoController;
    }
  }

  FocusNode get _activeFocusNode {
    switch (_activeField) {
      case _FuelNumericField.cost:
        return _costFocus;
      case _FuelNumericField.liters:
        return _litersFocus;
      case _FuelNumericField.odometer:
        return _odoFocus;
    }
  }

  String get _activeFieldLabel {
    switch (_activeField) {
      case _FuelNumericField.cost:
        return 'COST (₹)';
      case _FuelNumericField.liters:
        return 'LITRES (L)';
      case _FuelNumericField.odometer:
        return 'ODOMETER (km)';
    }
  }

  void _selectField(_FuelNumericField field) {
    HapticFeedback.selectionClick();
    setState(() => _activeField = field);
    if (!_useCustomKeypad) {
      _activeFocusNode.requestFocus();
    }
  }

  void _cycleNextField() {
    final next = switch (_activeField) {
      _FuelNumericField.cost => _FuelNumericField.liters,
      _FuelNumericField.liters => _FuelNumericField.odometer,
      _FuelNumericField.odometer => _FuelNumericField.cost,
    };
    _selectField(next);
  }

  void _onKeypadTap(String key) {
    HapticFeedback.lightImpact();
    final ctrl = _activeController;
    var text = ctrl.text;

    if (key == 'BACKSPACE') {
      if (text.isNotEmpty) {
        text = text.substring(0, text.length - 1);
      }
    } else if (key == '.') {
      if (text.contains('.')) return;
      text = text.isEmpty ? '0.' : '$text.';
    } else {
      if (text == '0') {
        text = key;
      } else {
        text = '$text$key';
      }
    }

    setState(() {
      ctrl.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    });
  }

  void _toggleKeyboardMode() {
    HapticFeedback.selectionClick();
    setState(() => _useCustomKeypad = !_useCustomKeypad);
    if (!_useCustomKeypad) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _activeFocusNode.requestFocus();
      });
    } else {
      FocusScope.of(context).unfocus();
    }
  }

  void _setFillMode(String mode) {
    HapticFeedback.selectionClick();
    setState(() {
      _fillFlag = mode;
      if (_snoController.text.trim().isEmpty) {
        _snoController.text =
            context.read<GarageProvider>().summary.nextSno.toString();
      }
    });
  }

  Future<void> _selectDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_dateController.text) ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        _dateController.text = DateFormat('yyyy-MM-dd').format(picked);
      });
    }
  }

  void _syncForActiveVehicle() {
    final garage = context.read<GarageProvider>();
    setState(() {
      _snoController.text = garage.summary.nextSno.toString();
      _fillFlag = garage.summary.isCycleOpen ? 'P' : 'F';
      if (garage.fuelTypes.isNotEmpty &&
          !garage.fuelTypes.contains(_selectedFuelType)) {
        _selectedFuelType = garage.fuelTypes.first;
      }
    });
  }

  void _showManageFuelTypesDialog() {
    final c = context.appColors;
    final addCtrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          final garage = dialogCtx.watch<GarageProvider>();
          final types = garage.fuelTypes;
          return AlertDialog(
            backgroundColor: c.surfaceCard,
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
                            controller: addCtrl,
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
                            final name = addCtrl.text.trim();
                            if (name.isEmpty) return;
                            garage.addCustomFuelType(name);
                            addCtrl.clear();
                            setState(() => _selectedFuelType = name);
                            setDialogState(() {});
                          },
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 14,
                            ),
                          ),
                          child: const Text('Add'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Tap a row to select or tap the color dot to customize.',
                      style: TextStyle(fontSize: 11.5, color: c.textSecondary),
                    ),
                    const SizedBox(height: 8),
                    ...types.map((ft) {
                      final colorHex = CacheService.getFuelColorHex(ft);
                      final ftColor = AppTheme.hexToColor(colorHex);
                      final canDelete = types.length > 1;
                      final isSel = ft == _selectedFuelType;
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _pickFuelColor(
                            dialogCtx,
                            ft,
                            garage,
                            setDialogState,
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
                          style: TextStyle(
                            fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                            color: c.textPrimary,
                          ),
                        ),
                        trailing: canDelete
                            ? IconButton(
                                tooltip: 'Delete $ft',
                                icon: Icon(
                                  PhosphorIconsRegular.trashSimple,
                                  color: c.accentPrimary,
                                  size: 18,
                                ),
                                onPressed: () {
                                  garage.removeCustomFuelType(ft);
                                  if (mounted &&
                                      !garage.fuelTypes
                                          .contains(_selectedFuelType) &&
                                      garage.fuelTypes.isNotEmpty) {
                                    setState(() {
                                      _selectedFuelType =
                                          garage.fuelTypes.first;
                                    });
                                  }
                                  setDialogState(() {});
                                },
                              )
                            : Icon(
                                PhosphorIconsRegular.lock,
                                size: 15,
                                color: c.textMuted,
                              ),
                        onTap: () {
                          setState(() => _selectedFuelType = ft);
                          Navigator.pop(dialogCtx);
                        },
                      );
                    }),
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
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('Done'),
              ),
            ],
          );
        },
      ),
    ).then((_) => addCtrl.dispose());
  }

  void _pickFuelColor(
    BuildContext parentCtx,
    String fuelType,
    GarageProvider garage,
    void Function(void Function()) setParentState,
  ) {
    final c = parentCtx.appColors;
    final currentHex = CacheService.getFuelColorHex(fuelType);
    showDialog<void>(
      context: parentCtx,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surfaceCard,
        title: Text(
          'Color for "$fuelType"',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        content: Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: CacheService.fuelColorPalette.map((hex) {
            final isSel = hex.toLowerCase() == currentHex.toLowerCase();
            final swatch = AppTheme.hexToColor(hex);
            return GestureDetector(
              onTap: () {
                garage.updateFuelTypeColor(fuelType, hex);
                setParentState(() {});
                if (mounted) setState(() {});
                Navigator.pop(ctx);
              },
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: swatch,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSel ? c.textPrimary : Colors.transparent,
                    width: 2.8,
                  ),
                ),
                child: isSel
                    ? const Icon(
                        PhosphorIconsBold.check,
                        size: 16,
                        color: Colors.white,
                      )
                    : null,
              ),
            );
          }).toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Close', style: TextStyle(color: c.textSecondary)),
          ),
        ],
      ),
    );
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) {
      final cost = double.tryParse(_costController.text.trim()) ?? 0;
      final liters = double.tryParse(_litersController.text.trim()) ?? 0;
      if (cost <= 0) {
        _selectField(_FuelNumericField.cost);
      } else if (liters <= 0) {
        _selectField(_FuelNumericField.liters);
      } else if (_fillFlag == 'F') {
        _selectField(_FuelNumericField.odometer);
      }
      return;
    }

    final runId = int.tryParse(_snoController.text.trim()) ?? 1;
    final date = _dateController.text.trim();
    final cost = double.tryParse(_costController.text.trim()) ?? 0.0;
    final liters = double.tryParse(_litersController.text.trim()) ?? 0.0;
    final odo = double.tryParse(_odoController.text.trim()) ?? 0.0;
    final density = double.tryParse(_densityController.text.trim()) ?? 0.0;
    final station = _stationController.text.trim();
    final remark = _remarkController.text.trim();

    HapticFeedback.lightImpact();
    setState(() => _isUploading = true);

    final ok = await context.read<GarageProvider>().addFuelLog(
          runId: runId,
          date: date,
          fuelType: _selectedFuelType,
          fuelCost: cost,
          litersToFill: liters,
          fromOdometer: odo,
          fuelDensity: density,
          fuelFillFlag: _fillFlag,
          stationName: station.isNotEmpty ? station : null,
          remark: remark.isNotEmpty ? remark : null,
          fuelCardId: _selectedFuelCardId,
        );

    if (!mounted) return;
    setState(() => _isUploading = false);

    if (ok) {
      showCustomSnackBar(context, 'Fill-up marked!');
      Navigator.pop(context);
    } else {
      showCustomSnackBar(
        context,
        'Failed to save fill-up. Please try again.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final garage = context.watch<GarageProvider>();
    final isFull = _fillFlag == 'F';
    final stations = garage.stationSuggestions;

    final double cost = double.tryParse(_costController.text) ?? 0.0;
    final double liters = double.tryParse(_litersController.text) ?? 0.0;
    final double odo = double.tryParse(_odoController.text) ?? 0.0;
    double prevOdo = garage.summary.latestOdometer;
    for (final l in garage.fuelLogs) {
      if (l.fromOdometer > prevOdo) prevOdo = l.fromOdometer;
      if (l.toOdometer > prevOdo) prevOdo = l.toOdometer;
    }
    final double cpl = liters > 0 && cost > 0 ? (cost / liters) : 0.0;
    final double dist = (odo > prevOdo && prevOdo > 0) ? (odo - prevOdo) : 0.0;
    final double expectedMileage =
        (isFull && dist > 0 && liters > 0) ? (dist / liters) : 0.0;

    final headerWidget = widget.isModalSheet
        ? Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 10, 8),
            decoration: BoxDecoration(
              color: c.canvasBg,
              border: Border(bottom: BorderSide(color: c.subtleBorder, width: 1)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: c.subtleBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: VehicleAppBarTitle(
                        title: _isServiceMode ? 'Log Service' : 'Log Fill-Up',
                        onSwitched: (_) => _syncForActiveVehicle(),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      icon: Icon(
                        PhosphorIconsRegular.xCircle,
                        color: c.textSecondary,
                        size: 22,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ],
            ),
          )
        : null;

    final bodyContent = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ModeToggleBar(
                isService: _isServiceMode,
                onChanged: (val) => setState(() => _isServiceMode = val),
              ),
              const SizedBox(height: 12),
              if (_isServiceMode)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: c.surfaceCard,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.subtleBorder, width: 1),
                  ),
                  child: ServiceFormBody(
                    onSaved: () {
                      if (mounted) Navigator.pop(context);
                    },
                  ),
                )
              else
                Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (garage.summary.isCycleOpen)
                        Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: c.costAmber.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: c.costAmber.withOpacity(0.45),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                PhosphorIconsRegular.warningCircle,
                                color: c.costAmber,
                                size: 17,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Entry #${garage.summary.nextSno} is open with partial fill(s).',
                                  style: TextStyle(
                                    color: c.costAmber,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                      // Compact Metadata Strip: Full Tank / Partial + Date + Entry #
                      Row(
                        children: [
                          Expanded(
                            child: CockpitSegmentedBar<String>(
                              value: _fillFlag,
                              height: 36,
                              onChanged: _setFillMode,
                              segments: [
                                CockpitSegment<String>(
                                  value: 'F',
                                  label: 'Full Tank',
                                  activeColor: c.mileageGreen,
                                  activeForeground: context.isDarkTheme
                                      ? const Color(0xFF0B0B0C)
                                      : Colors.white,
                                ),
                                CockpitSegment<String>(
                                  value: 'P',
                                  label: 'Partial Fill',
                                  activeColor: c.costAmber,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          _CompactChipButton(
                            icon: PhosphorIconsRegular.calendar,
                            label: Formatters.compactDate(_dateController.text),
                            onTap: _selectDate,
                          ),
                          const SizedBox(width: 6),
                          _CompactChipButton(
                            icon: PhosphorIconsRegular.pencilSimple,
                            label: '#${_snoController.text.isEmpty ? garage.summary.nextSno : _snoController.text}',
                            onTap: () => setState(
                              () => _editingEntryNum = !_editingEntryNum,
                            ),
                          ),
                        ],
                      ),

                      if (_editingEntryNum) ...[
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _snoController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Entry Number *',
                            isDense: true,
                          ),
                          validator: (v) =>
                              (v == null || v.trim().isEmpty) ? 'Required *' : null,
                        ),
                      ],

                      const SizedBox(height: 10),

                      // 1-Tap Fuel Type Chips + Manage Gear Button
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 34,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: garage.fuelTypes.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(width: 6),
                                itemBuilder: (_, idx) {
                                  final ft = garage.fuelTypes[idx];
                                  final selected = ft == _selectedFuelType;
                                  final dotColor = AppTheme.hexToColor(
                                    CacheService.getFuelColorHex(ft),
                                  );
                                  return GestureDetector(
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      setState(() => _selectedFuelType = ft);
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                      ),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? c.surfaceElevated
                                            : c.surfaceCard,
                                        borderRadius: BorderRadius.circular(17),
                                        border: Border.all(
                                          color: selected
                                              ? dotColor
                                              : c.subtleBorder,
                                          width: selected ? 1.2 : 1,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 7,
                                            height: 7,
                                            decoration: BoxDecoration(
                                              color: dotColor,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            ft,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: selected
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                              color: selected
                                                  ? c.textPrimary
                                                  : c.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Tooltip(
                            message: 'Manage Fuel Types',
                            child: InkWell(
                              borderRadius: BorderRadius.circular(9),
                              onTap: _showManageFuelTypesDialog,
                              child: Container(
                                height: 34,
                                width: 34,
                                decoration: BoxDecoration(
                                  color: c.surfaceCard,
                                  borderRadius: BorderRadius.circular(9),
                                  border: Border.all(color: c.subtleBorder),
                                ),
                                child: Icon(
                                  PhosphorIconsRegular.gear,
                                  size: 16,
                                  color: c.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      if (garage.fuelCards.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String?>(
                          isExpanded: true,
                          value: garage.fuelCards.any(
                                  (fc) => fc.id == _selectedFuelCardId)
                              ? _selectedFuelCardId
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'Fuel Card',
                            isDense: true,
                            prefixIcon: Icon(
                              PhosphorIconsRegular.creditCard,
                              size: 17,
                            ),
                          ),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('None', overflow: TextOverflow.ellipsis),
                            ),
                            ...garage.fuelCards.map(
                              (fc) => DropdownMenuItem<String?>(
                                value: fc.id,
                                child: Text(
                                  '${fc.cardName} (${Formatters.currency(fc.remaining)})',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                            ),
                          ],
                          onChanged: (val) =>
                              setState(() => _selectedFuelCardId = val),
                        ),
                      ],

                      const SizedBox(height: 12),

                      // Primary 3 Digital Telemetry Inputs
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _DigitalInputTile(
                              label: 'COST',
                              unit: '₹',
                              hint: '0',
                              controller: _costController,
                              focusNode: _costFocus,
                              active: _activeField == _FuelNumericField.cost,
                              readOnly: _useCustomKeypad,
                              onTap: () => _selectField(_FuelNumericField.cost),
                              onChanged: (_) => setState(() {}),
                              validator: (v) => (v == null ||
                                      double.tryParse(v) == null ||
                                      double.parse(v) <= 0)
                                  ? 'Required *'
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _DigitalInputTile(
                              label: 'LITRES',
                              unit: 'L',
                              hint: '0.00',
                              controller: _litersController,
                              focusNode: _litersFocus,
                              active: _activeField == _FuelNumericField.liters,
                              readOnly: _useCustomKeypad,
                              onTap: () => _selectField(_FuelNumericField.liters),
                              onChanged: (_) => setState(() {}),
                              validator: (v) => (v == null ||
                                      double.tryParse(v) == null ||
                                      double.parse(v) <= 0)
                                  ? 'Required *'
                                  : null,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 10),

                      _DigitalInputTile(
                        label: isFull ? 'ODOMETER' : 'ODOMETER (OPTIONAL)',
                        unit: 'km',
                        hint: prevOdo > 0
                            ? 'PREV ${Formatters.odometer(prevOdo)}'
                            : '0 km',
                        trailingBadge: dist > 0
                            ? '+${dist.toStringAsFixed(0)} km TRIP'
                            : (prevOdo > 0
                                ? 'PREV ${prevOdo.toStringAsFixed(0)}'
                                : null),
                        controller: _odoController,
                        focusNode: _odoFocus,
                        active: _activeField == _FuelNumericField.odometer,
                        readOnly: _useCustomKeypad,
                        onTap: () => _selectField(_FuelNumericField.odometer),
                        onChanged: (_) => setState(() {}),
                        validator: (v) {
                          if (!isFull) {
                            if (v == null ||
                                v.trim().isEmpty ||
                                v.trim() == '0') {
                              return null;
                            }
                            final n = double.tryParse(v.trim());
                            if (n == null || n < 0) {
                              return 'Valid odometer number required';
                            }
                            return null;
                          }
                          if (v == null || v.trim().isEmpty) {
                            return 'Odometer required *';
                          }
                          final n = double.tryParse(v.trim());
                          if (n == null || n < 0) return 'Valid number *';
                          if (prevOdo > 0 && n <= prevOdo) {
                            return 'Must exceed ${Formatters.odometer(prevOdo)}';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 10),

                      // Live Telemetry Bar
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: c.surfaceCard,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: c.subtleBorder, width: 1),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: _LiveStatPair(
                                  label: 'RATE',
                                  value: cpl > 0
                                      ? Formatters.currencyPerLiter(cpl)
                                      : '--',
                                  valueColor: cpl > 0 ? c.costAmber : c.textMuted,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.center,
                                child: _LiveStatPair(
                                  label: 'TRIP',
                                  value: dist > 0
                                      ? '+${dist.toStringAsFixed(0)} km'
                                      : '--',
                                  valueColor:
                                      dist > 0 ? c.distanceBlue : c.textMuted,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: _LiveStatPair(
                                  label: 'EST. km/L',
                                  value: expectedMileage > 0
                                      ? expectedMileage.toStringAsFixed(1)
                                      : '--',
                                  valueColor: expectedMileage > 0
                                      ? c.mileageGreen
                                      : c.textMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 8),

                      // Collapsible Optional Accordion
                      Container(
                        decoration: BoxDecoration(
                          color: c.surfaceCard,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: c.subtleBorder, width: 1),
                        ),
                        child: Column(
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () =>
                                  setState(() => _showOptional = !_showOptional),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 9,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Optional: Station · Density · Remark',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: c.textSecondary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(
                                      _showOptional
                                          ? PhosphorIconsRegular.caretDown
                                          : PhosphorIconsRegular.caretRight,
                                      size: 14,
                                      color: c.textMuted,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (_showOptional) ...[
                              Divider(height: 1, color: c.subtleBorder),
                              Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    TextFormField(
                                      controller: _stationController,
                                      textCapitalization:
                                          TextCapitalization.words,
                                      decoration: const InputDecoration(
                                        labelText: 'Fuel Station',
                                        hintText: 'e.g. Shell, IndianOil',
                                        isDense: true,
                                        prefixIcon: Icon(
                                          PhosphorIconsRegular.mapPin,
                                          size: 17,
                                        ),
                                      ),
                                    ),
                                    if (stations.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      SingleChildScrollView(
                                        scrollDirection: Axis.horizontal,
                                        child: Row(
                                          children: stations.map((st) {
                                            final sel = _stationController.text
                                                    .trim()
                                                    .toLowerCase() ==
                                                st.toLowerCase();
                                            return Padding(
                                              padding: const EdgeInsets.only(
                                                right: 6,
                                              ),
                                              child: ChoiceChip(
                                                label: Text(
                                                  st,
                                                  style: const TextStyle(
                                                    fontSize: 11.5,
                                                  ),
                                                ),
                                                selected: sel,
                                                visualDensity:
                                                    VisualDensity.compact,
                                                onSelected: (_) => setState(
                                                  () => _stationController.text =
                                                      sel ? '' : st,
                                                ),
                                              ),
                                            );
                                          }).toList(),
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: TextFormField(
                                            controller: _densityController,
                                            keyboardType: const TextInputType
                                                .numberWithOptions(
                                              decimal: true,
                                            ),
                                            inputFormatters: [
                                              FilteringTextInputFormatter.allow(
                                                RegExp(r'^\d*\.?\d*'),
                                              ),
                                            ],
                                            decoration: const InputDecoration(
                                              labelText: 'Density (kg/m³)',
                                              hintText: '745.5',
                                              isDense: true,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          flex: 2,
                                          child: TextFormField(
                                            controller: _remarkController,
                                            textCapitalization:
                                                TextCapitalization.sentences,
                                            maxLength: 160,
                                            decoration: const InputDecoration(
                                              labelText: 'Remark',
                                              hintText: 'Highway run, City',
                                              counterText: '',
                                              isDense: true,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: 10),

                      // Keypad Toolbar + Toggle + Numeric Grid
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'ACTIVE: $_activeFieldLabel',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.mono(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: c.accentPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          TextButton(
                            onPressed: _cycleNextField,
                            style: TextButton.styleFrom(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              'Next Field →',
                              style: AppTextStyles.mono(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: c.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: _toggleKeyboardMode,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: _useCustomKeypad
                                    ? c.surfaceCard
                                    : c.accentPrimary.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: _useCustomKeypad
                                      ? c.subtleBorder
                                      : c.accentPrimary,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    PhosphorIconsRegular.keyboard,
                                    size: 15,
                                    color: _useCustomKeypad
                                        ? c.textSecondary
                                        : c.accentPrimary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _useCustomKeypad ? 'System' : 'Cockpit',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: _useCustomKeypad
                                          ? c.textSecondary
                                          : c.accentPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),

                      if (_useCustomKeypad) ...[
                        const SizedBox(height: 8),
                        _CockpitNumericKeypad(onKey: _onKeypadTap),
                      ],

                      const SizedBox(height: 12),

                      SizedBox(
                        height: 48,
                        child: ElevatedButton(
                          onPressed: _isUploading ? null : _submitForm,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: c.accentPrimary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: _isUploading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Mark Fill-Up',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    if (widget.isModalSheet) {
      return Material(
        color: c.canvasBg,
        child: Column(
          children: [
            if (headerWidget != null) headerWidget,
            Expanded(child: bodyContent),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: VehicleAppBarTitle(
          title: _isServiceMode ? 'Log Service' : 'Log Fill-Up',
          onSwitched: (_) => _syncForActiveVehicle(),
        ),
      ),
      body: bodyContent,
    );
  }
}

class _CompactChipButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _CompactChipButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(
          color: c.surfaceCard,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: c.subtleBorder, width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13.5, color: c.textSecondary),
            const SizedBox(width: 5),
            Text(
              label,
              style: AppTextStyles.mono(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DigitalInputTile extends StatelessWidget {
  final String label;
  final String unit;
  final String hint;
  final String? trailingBadge;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool active;
  final bool readOnly;
  final VoidCallback onTap;
  final ValueChanged<String> onChanged;
  final String? Function(String?) validator;

  const _DigitalInputTile({
    required this.label,
    required this.unit,
    required this.hint,
    this.trailingBadge,
    required this.controller,
    required this.focusNode,
    required this.active,
    required this.readOnly,
    required this.onTap,
    required this.onChanged,
    required this.validator,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 8),
        decoration: BoxDecoration(
          color: c.surfaceCard,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: active ? c.accentPrimary : c.subtleBorder,
            width: active ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      color: active ? c.accentPrimary : c.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                if (trailingBadge != null)
                  Text(
                    trailingBadge!,
                    style: AppTextStyles.mono(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: trailingBadge!.startsWith('+')
                          ? c.distanceBlue
                          : c.textMuted,
                    ),
                  )
                else
                  Text(
                    unit,
                    style: AppTextStyles.mono(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: c.textMuted,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            TextFormField(
              controller: controller,
              focusNode: focusNode,
              readOnly: readOnly,
              showCursor: true,
              onTap: onTap,
              onChanged: onChanged,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
              ],
              validator: validator,
              style: AppTextStyles.mono(
                fontSize: 21,
                fontWeight: FontWeight.w700,
                color: c.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: AppTextStyles.mono(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: c.textMuted.withOpacity(0.7),
                ),
                isDense: true,
                filled: false,
                contentPadding: const EdgeInsets.symmetric(vertical: 2),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                errorStyle: TextStyle(
                  fontSize: 10.5,
                  color: c.accentPrimary,
                  height: 1.0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveStatPair extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _LiveStatPair({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label ',
          style: AppTextStyles.mono(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: c.textMuted,
          ),
        ),
        Text(
          value,
          style: AppTextStyles.mono(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}

class _CockpitNumericKeypad extends StatelessWidget {
  final ValueChanged<String> onKey;

  const _CockpitNumericKeypad({required this.onKey});

  @override
  Widget build(BuildContext context) {
    const rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['.', '0', 'BACKSPACE'],
    ];

    return Column(
      children: [
        for (int r = 0; r < rows.length; r++) ...[
          Row(
            children: [
              for (int col = 0; col < 3; col++) ...[
                Expanded(
                  child: _KeypadCell(
                    keyToken: rows[r][col],
                    onTap: () => onKey(rows[r][col]),
                  ),
                ),
                if (col < 2) const SizedBox(width: 6),
              ],
            ],
          ),
          if (r < rows.length - 1) const SizedBox(height: 6),
        ],
      ],
    );
  }
}

class _KeypadCell extends StatelessWidget {
  final String keyToken;
  final VoidCallback onTap;

  const _KeypadCell({required this.keyToken, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final isBackspace = keyToken == 'BACKSPACE';

    return Material(
      key: Key('keypad_$keyToken'),
      color: c.surfaceCard,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: c.subtleBorder, width: 1),
          ),
          child: isBackspace
              ? Icon(
                  PhosphorIconsRegular.backspace,
                  size: 19,
                  color: c.textSecondary,
                )
              : Text(
                  keyToken,
                  style: AppTextStyles.mono(
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
        ),
      ),
    );
  }
}
