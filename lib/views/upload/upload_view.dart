import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import '../../models/fuel_log.dart';
import '../../providers/garage_provider.dart';
import '../../services/cache_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/custom_snackbar.dart';
import '../../widgets/fuel_type_manager_dialog.dart';
import '../../widgets/keyboard_input_hud.dart';
import '../../widgets/mode_toggle_bar.dart';
import '../../widgets/service_editor.dart';
import '../../widgets/vehicle_appbar_title.dart';
import 'trips_upload_body.dart';

enum _UploadMode { fuel, service, trips }

enum _FuelNumericField { cost, liters, odometer }

enum _UploadInputField { cost, liters, odometer, sno, station, density, remark }

class UploadView extends StatefulWidget {
  final bool initialIsService;
  final bool isModalSheet;
  final int? initialModeIndex;

  const UploadView({
    super.key,
    this.initialIsService = false,
    this.isModalSheet = false,
    this.initialModeIndex,
  });

  @override
  State<UploadView> createState() => _UploadViewState();
}

class _UploadViewState extends State<UploadView> {
  final _formKey = GlobalKey<FormState>();
  final _scrollController = ScrollController();
  final _optionalKey = GlobalKey();
  final _serviceHudNotifier = ValueNotifier<KeyboardHudData?>(null);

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
  final _snoFocus = FocusNode();
  final _stationFocus = FocusNode();
  final _densityFocus = FocusNode();
  final _remarkFocus = FocusNode();

  late _UploadMode _mode;
  String _selectedFuelType = FuelLog.defaultFuelType;
  String? _selectedFuelCardId;
  String _fillFlag = 'F';
  bool _isUploading = false;
  bool _showOptional = false;
  bool _useCustomKeypad = true;
  _FuelNumericField _activeField = _FuelNumericField.cost;
  _UploadInputField? _focusedInputField;

  bool get _isServiceMode => _mode == _UploadMode.service;
  bool get _isTripsMode => _mode == _UploadMode.trips;

  @override
  void initState() {
    super.initState();
    final resolvedIndex =
        (widget.initialModeIndex ?? (widget.initialIsService ? 1 : 0))
            .clamp(0, 2);
    _mode = _UploadMode.values[resolvedIndex];
    final garage = context.read<GarageProvider>();
    _snoController.text = garage.summary.nextSno.toString();
    _dateController.text = DateFormat('yyyy-MM-dd').format(DateTime.now());
    if (garage.summary.isCycleOpen) {
      _fillFlag = 'P';
    }
    if (garage.fuelTypes.isNotEmpty) {
      _selectedFuelType = garage.fuelTypes.first;
    }

    _attachFocus(_costFocus, _UploadInputField.cost);
    _attachFocus(_litersFocus, _UploadInputField.liters);
    _attachFocus(_odoFocus, _UploadInputField.odometer);
    _attachFocus(_snoFocus, _UploadInputField.sno);
    _attachFocus(_stationFocus, _UploadInputField.station);
    _attachFocus(_densityFocus, _UploadInputField.density);
    _attachFocus(_remarkFocus, _UploadInputField.remark);
  }

  void _attachFocus(FocusNode node, _UploadInputField field) {
    node.addListener(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (node.hasFocus) {
          setState(() {
            _focusedInputField = field;
            if (field == _UploadInputField.cost) {
              _activeField = _FuelNumericField.cost;
            } else if (field == _UploadInputField.liters) {
              _activeField = _FuelNumericField.liters;
            } else if (field == _UploadInputField.odometer) {
              _activeField = _FuelNumericField.odometer;
            }
          });
          final ctx = node.context;
          if (ctx != null) {
            Scrollable.ensureVisible(
              ctx,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              alignment: 0.35,
            );
          }
        } else if (_focusedInputField == field) {
          setState(() => _focusedInputField = null);
        }
      });
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _serviceHudNotifier.dispose();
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
    _snoFocus.dispose();
    _stationFocus.dispose();
    _densityFocus.dispose();
    _remarkFocus.dispose();
    super.dispose();
  }

  List<_UploadInputField> get _hudFields => _showOptional
      ? const [
          _UploadInputField.cost,
          _UploadInputField.liters,
          _UploadInputField.odometer,
          _UploadInputField.sno,
          _UploadInputField.station,
          _UploadInputField.density,
          _UploadInputField.remark,
        ]
      : const [
          _UploadInputField.cost,
          _UploadInputField.liters,
          _UploadInputField.odometer,
        ];

  String _hudLabel(_UploadInputField f) {
    switch (f) {
      case _UploadInputField.cost:
        return 'Cost (₹)';
      case _UploadInputField.liters:
        return 'Litres (L)';
      case _UploadInputField.odometer:
        return 'Odometer (km)';
      case _UploadInputField.sno:
        return 'Entry #';
      case _UploadInputField.station:
        return 'Fuel Station';
      case _UploadInputField.density:
        return 'Density (kg/m³)';
      case _UploadInputField.remark:
        return 'Remark';
    }
  }

  TextEditingController _hudController(_UploadInputField f) {
    switch (f) {
      case _UploadInputField.cost:
        return _costController;
      case _UploadInputField.liters:
        return _litersController;
      case _UploadInputField.odometer:
        return _odoController;
      case _UploadInputField.sno:
        return _snoController;
      case _UploadInputField.station:
        return _stationController;
      case _UploadInputField.density:
        return _densityController;
      case _UploadInputField.remark:
        return _remarkController;
    }
  }

  FocusNode _hudFocusNode(_UploadInputField f) {
    switch (f) {
      case _UploadInputField.cost:
        return _costFocus;
      case _UploadInputField.liters:
        return _litersFocus;
      case _UploadInputField.odometer:
        return _odoFocus;
      case _UploadInputField.sno:
        return _snoFocus;
      case _UploadInputField.station:
        return _stationFocus;
      case _UploadInputField.density:
        return _densityFocus;
      case _UploadInputField.remark:
        return _remarkFocus;
    }
  }

  void _focusHudField(_UploadInputField f) {
    HapticFeedback.selectionClick();
    final needsSystemInput = f == _UploadInputField.cost ||
        f == _UploadInputField.liters ||
        f == _UploadInputField.odometer;
    setState(() {
      if (needsSystemInput && _useCustomKeypad) {
        _useCustomKeypad = false;
      }
      _focusedInputField = f;
      if (f == _UploadInputField.cost) {
        _activeField = _FuelNumericField.cost;
      } else if (f == _UploadInputField.liters) {
        _activeField = _FuelNumericField.liters;
      } else if (f == _UploadInputField.odometer) {
        _activeField = _FuelNumericField.odometer;
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _hudFocusNode(f).requestFocus();
    });
  }

  KeyboardHudData _buildFuelHudData() {
    final active = _focusedInputField ??
        (_activeField == _FuelNumericField.cost
            ? _UploadInputField.cost
            : _activeField == _FuelNumericField.liters
                ? _UploadInputField.liters
                : _UploadInputField.odometer);
    final order = _hudFields;
    final idx = order.indexOf(active);
    return KeyboardHudData(
      label: _hudLabel(active),
      value: _hudController(active).text,
      onPrev: idx > 0 ? () => _focusHudField(order[idx - 1]) : null,
      onNext: (idx >= 0 && idx < order.length - 1)
          ? () => _focusHudField(order[idx + 1])
          : null,
      onDone: () {
        FocusScope.of(context).unfocus();
        setState(() => _focusedInputField = null);
      },
    );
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

  void _selectField(_FuelNumericField field) {
    HapticFeedback.selectionClick();
    setState(() {
      _activeField = field;
      if (_useCustomKeypad) {
        _focusedInputField = null;
      }
    });
    if (!_useCustomKeypad) {
      _activeFocusNode.requestFocus();
    } else {
      FocusScope.of(context).unfocus();
    }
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
    showManageFuelTypesDialog(
      context,
      selectedFuelType: _selectedFuelType,
      onSelected: (ft) {
        if (mounted) setState(() => _selectedFuelType = ft);
      },
      onChanged: () {
        if (mounted) setState(() {});
      },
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

    final garage = context.read<GarageProvider>();
    final selectedCard = _selectedFuelCardId != null
        ? garage.fuelCardById(_selectedFuelCardId)
        : null;
    if (selectedCard != null &&
        !selectedCard.allowOverlimit &&
        garage.wouldExceedFuelCardLimit(selectedCard.id, cost)) {
      HapticFeedback.heavyImpact();
      final remStr = Formatters.signedCurrency(
        selectedCard.remaining,
        decimals: selectedCard.remaining % 1 != 0,
      );
      showCustomSnackBar(
        context,
        'Exceeds ${selectedCard.cardName} monthly limit ($remStr left). Enable Allow Over-Limit on this card to continue.',
        isError: true,
      );
      return;
    }

    HapticFeedback.lightImpact();
    setState(() => _isUploading = true);

    final ok = await garage.addFuelLog(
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
        garage.lastFuelCardError ?? 'Failed to save fill-up. Please try again.',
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
    final viewportHeight = MediaQuery.sizeOf(context).height;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final bool compactViewport = viewportHeight <= 810;
    final double keyHeight = compactViewport ? 36.0 : 42.0;

    final activeVehicle = garage.activeVehicle;
    final activeVehicleColor = activeVehicle != null
        ? AppTheme.resolveVehicleColor(
            activeVehicle.colorKey,
            fallback: c.accentPrimary,
          )
        : c.accentPrimary;
    final activeVehicleIcon = activeVehicle != null
        ? (AppTheme.vehicleIcons[activeVehicle.iconKey] ??
            PhosphorIconsRegular.car)
        : PhosphorIconsRegular.car;

    final selectedCard = _selectedFuelCardId != null
        ? garage.fuelCardById(_selectedFuelCardId)
        : null;
    final cardChipColor = selectedCard != null
        ? (selectedCard.remaining < 0
            ? c.accentPrimary
            : selectedCard.balanceStatus.color(c))
        : c.textSecondary;

    Widget buildModeSegmentedBar(AppSemanticColors colors) {
      final tripsFg =
          context.isDarkTheme ? const Color(0xFF0B0B0C) : Colors.white;
      return CockpitSegmentedBar<_UploadMode>(
        value: _mode,
        onChanged: (val) {
          if (_mode == val) return;
          FocusScope.of(context).unfocus();
          setState(() => _mode = val);
        },
        segments: [
          CockpitSegment<_UploadMode>(
            value: _UploadMode.fuel,
            label: 'Fuel',
            icon: PhosphorIconsRegular.gasPump,
            activeColor: colors.accentPrimary,
          ),
          CockpitSegment<_UploadMode>(
            value: _UploadMode.service,
            label: 'Service',
            icon: PhosphorIconsRegular.wrench,
            activeColor: colors.costAmber,
          ),
          CockpitSegment<_UploadMode>(
            value: _UploadMode.trips,
            label: 'Trips',
            icon: PhosphorIconsRegular.mapTrifold,
            activeColor: colors.distanceBlue,
            activeForeground: tripsFg,
          ),
        ],
      );
    }

    Widget buildVehiclePill({double pillHeight = 36}) {
      return InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: activeVehicle == null
            ? null
            : () => VehicleAppBarTitle.showVehiclePickerSheet(
                  context,
                  garage: garage,
                  vehicles: garage.vehicles,
                  active: activeVehicle,
                  onSwitched: (_) => _syncForActiveVehicle(),
                ),
        child: Container(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          alignment: Alignment.centerLeft,
          child: Container(
            height: pillHeight,
            padding: const EdgeInsets.symmetric(horizontal: 11),
            decoration: BoxDecoration(
              color: c.surfaceCard,
              borderRadius: BorderRadius.circular(18),
              border: c.cardBoxBorder,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: activeVehicleColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Icon(
                  activeVehicleIcon,
                  size: 13.5,
                  color: c.textSecondary,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    garage.activeVehicleName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 3),
                Icon(
                  PhosphorIconsRegular.caretDown,
                  size: 12,
                  color: c.textSecondary,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final headerWidget = widget.isModalSheet
        ? Container(
            padding: const EdgeInsets.fromLTRB(12, 5, 12, 6),
            decoration: BoxDecoration(
              color: c.canvasBg,
              border: Border(
                bottom: BorderSide(color: c.subtleBorder, width: 1),
              ),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wideHeader = constraints.maxWidth >= 500;
                final hasOpenTrip = garage.openTripForActiveVehicle != null;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Center(
                      child: Container(
                        width: 34,
                        height: 3.5,
                        margin: const EdgeInsets.only(bottom: 4),
                        decoration: BoxDecoration(
                          color: c.subtleBorder,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    if (wideHeader)
                      Row(
                        children: [
                          Flexible(child: buildVehiclePill()),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 280,
                            child: buildModeSegmentedBar(c),
                          ),
                        ],
                      )
                    else ...[
                      Row(
                        children: [
                          Flexible(child: buildVehiclePill(pillHeight: 34)),
                          if (hasOpenTrip) ...[
                            const Spacer(),
                            const SizedBox(width: 8),
                            InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => setState(() => _mode = _UploadMode.trips),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minWidth: 44,
                                  minHeight: 44,
                                ),
                                child: Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: c.mileageGreen.withOpacity(0.14),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: c.mileageGreen.withOpacity(0.45),
                                        width: 1,
                                      ),
                                    ),
                                    child: Text(
                                      'OPEN TRIP',
                                      maxLines: 1,
                                      softWrap: false,
                                      style: AppTextStyles.mono(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: c.mileageGreen,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      buildModeSegmentedBar(c),
                    ],
                  ],
                );
              },
            ),
          )
        : null;

    final bodyContent = SingleChildScrollView(
      controller: _scrollController,
      padding: EdgeInsets.fromLTRB(12, compactViewport ? 7 : 10, 12, compactViewport ? 8 : 10),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!widget.isModalSheet) ...[
                buildModeSegmentedBar(c),
                const SizedBox(height: 10),
              ],
              if (_isTripsMode)
                const TripsUploadBody()
              else if (_isServiceMode)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: c.surfaceCard,
                    borderRadius: BorderRadius.circular(12),
                    border: c.cardBoxBorder,
                  ),
                  child: ServiceFormBody(
                    hudNotifier: _serviceHudNotifier,
                    onSaved: () {
                      if (mounted && widget.isModalSheet) {
                        Navigator.pop(context);
                      }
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
                          margin: const EdgeInsets.only(bottom: 7),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: c.costAmber.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(8),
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
                                size: 15,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Entry #${garage.summary.nextSno} is open with partial fill(s).',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: c.costAmber,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                      // Row 2: Balanced full-width [Full Tank | Partial] + [Fuel Card ▾] + [Date]
                      SizedBox(
                        height: 44,
                        child: LayoutBuilder(
                          builder: (context, rowConstraints) {
                            final hasCards = garage.fuelCards.isNotEmpty;
                            final maxChipsW = rowConstraints.maxWidth *
                                (hasCards ? 0.45 : 0.62);
                            final maxDateW = rowConstraints.maxWidth * 0.25;
                            return Row(
                              children: [
                                ConstrainedBox(
                                  constraints: BoxConstraints(maxWidth: maxChipsW),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: _FillFlagChips(
                                      isFull: isFull,
                                      onChanged: _setFillMode,
                                    ),
                                  ),
                                ),
                                if (hasCards) ...[
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: PopupMenuButton<String?>(
                                      initialValue: garage.fuelCards.any(
                                              (fc) => fc.id == _selectedFuelCardId)
                                          ? _selectedFuelCardId
                                          : null,
                                      color: c.surfaceCard,
                                      onSelected: (val) =>
                                          setState(() => _selectedFuelCardId = val),
                                      itemBuilder: (_) => [
                                        const PopupMenuItem<String?>(
                                          value: null,
                                          child: Text('None'),
                                        ),
                                        ...garage.fuelCards.map(
                                          (fc) {
                                            final remText =
                                                Formatters.signedCurrency(
                                              fc.remaining,
                                              decimals: fc.remaining % 1 != 0,
                                            );
                                            final isNegative = fc.remaining < 0;
                                            return PopupMenuItem<String?>(
                                              value: fc.id,
                                              child: Text.rich(
                                                TextSpan(
                                                  text: '${fc.cardName} (',
                                                  style: TextStyle(
                                                    color: c.textPrimary,
                                                  ),
                                                  children: [
                                                    TextSpan(
                                                      text: remText,
                                                      style: TextStyle(
                                                        color: (isNegative ||
                                                                fc.isOverLimit)
                                                            ? c.accentPrimary
                                                            : c.textSecondary,
                                                        fontWeight: isNegative
                                                            ? FontWeight.w700
                                                            : FontWeight.w500,
                                                        fontFeatures: const [
                                                          FontFeature
                                                              .tabularFigures(),
                                                        ],
                                                      ),
                                                    ),
                                                    TextSpan(
                                                      text: ')',
                                                      style: TextStyle(
                                                        color: c.textPrimary,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            );
                                          },
                                        ),
                                      ],
                                      child: Container(
                                        height: 44,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                        ),
                                        decoration: BoxDecoration(
                                          color: selectedCard != null
                                              ? c.surfaceElevated
                                              : c.surfaceCard,
                                          borderRadius: BorderRadius.circular(8),
                                          border: selectedCard != null
                                              ? Border.all(
                                                  color: cardChipColor
                                                      .withOpacity(0.65),
                                                  width: 1,
                                                )
                                              : c.cardBoxBorder,
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              PhosphorIconsRegular.creditCard,
                                              size: 12.5,
                                              color: cardChipColor,
                                            ),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: selectedCard == null
                                                  ? Text(
                                                      'Fuel Card',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 11.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: c.textPrimary,
                                                      ),
                                                    )
                                                  : FittedBox(
                                                      fit: BoxFit.scaleDown,
                                                      alignment:
                                                          Alignment.centerLeft,
                                                      child: ConstrainedBox(
                                                        constraints:
                                                            const BoxConstraints(
                                                          maxWidth: 160,
                                                        ),
                                                        child: Row(
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: [
                                                            Flexible(
                                                              child: Text(
                                                                selectedCard
                                                                    .cardName,
                                                                maxLines: 1,
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                                style:
                                                                    TextStyle(
                                                                  fontSize: 11.5,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                  color:
                                                                      cardChipColor,
                                                                ),
                                                              ),
                                                            ),
                                                            const SizedBox(
                                                              width: 4,
                                                            ),
                                                            Text(
                                                              Formatters
                                                                  .signedCurrency(
                                                                selectedCard
                                                                    .remaining,
                                                                decimals:
                                                                    selectedCard.remaining %
                                                                            1 !=
                                                                        0,
                                                              ),
                                                              maxLines: 1,
                                                              softWrap: false,
                                                              style: AppTextStyles
                                                                  .mono(
                                                                fontSize: 10.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                color: (selectedCard
                                                                            .remaining <
                                                                        0)
                                                                    ? c.accentPrimary
                                                                    : cardChipColor,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                            ),
                                            const SizedBox(width: 2),
                                            Icon(
                                              PhosphorIconsRegular.caretDown,
                                              size: 10,
                                              color: c.textMuted,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ] else
                                  const Spacer(),
                                const SizedBox(width: 5),
                                ConstrainedBox(
                                  constraints: BoxConstraints(maxWidth: maxDateW),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerRight,
                                    child: _CompactChipButton(
                                      icon: PhosphorIconsRegular.calendar,
                                      label: Formatters.compactDate(
                                        _dateController.text,
                                      ),
                                      onTap: _selectDate,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),

                      if (garage.fuelTypes.length > 1) ...[
                        SizedBox(height: compactViewport ? 6 : 9),

                        // Row 3: 1-Tap Fuel Type Chips + Manage Gear Button
                        Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 44,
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
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        setState(() => _selectedFuelType = ft);
                                      },
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          minWidth: 44,
                                          minHeight: 44,
                                        ),
                                        child: Center(
                                          child: Container(
                                            height: 38,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 11,
                                            ),
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: selected
                                                  ? c.surfaceElevated
                                                  : c.surfaceCard,
                                              borderRadius:
                                                  BorderRadius.circular(19),
                                              border: selected
                                                  ? Border.all(
                                                      color: dotColor,
                                                      width: 1,
                                                    )
                                                  : c.cardBoxBorder,
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Container(
                                                  width: 6.5,
                                                  height: 6.5,
                                                  decoration: BoxDecoration(
                                                    color: dotColor,
                                                    shape: BoxShape.circle,
                                                  ),
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  ft,
                                                  style: TextStyle(
                                                    fontSize: 11.5,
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
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Tooltip(
                              message: 'Manage Fuel Types',
                              child: InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: _showManageFuelTypesDialog,
                                child: Container(
                                  height: 44,
                                  width: 44,
                                  decoration: BoxDecoration(
                                    color: c.surfaceCard,
                                    borderRadius: BorderRadius.circular(10),
                                    border: c.cardBoxBorder,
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
                      ],

                      SizedBox(height: compactViewport ? 6 : 10),

                      // Primary 3 Digital Telemetry Inputs (equal height Cost + Litres)
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _DigitalInputTile(
                                label: 'COST (₹) *',
                                unit: '₹',
                                hint: '0',
                                controller: _costController,
                                focusNode: _costFocus,
                                active: _activeField == _FuelNumericField.cost,
                                readOnly: _useCustomKeypad,
                                compact: compactViewport,
                                onTap: () =>
                                    _selectField(_FuelNumericField.cost),
                                onChanged: (_) => setState(() {}),
                                validator: (v) => (v == null ||
                                        double.tryParse(v) == null ||
                                        double.parse(v) <= 0)
                                    ? 'Required *'
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _DigitalInputTile(
                                label: 'LITRES (L) *',
                                unit: 'L',
                                hint: '0.00',
                                controller: _litersController,
                                focusNode: _litersFocus,
                                active:
                                    _activeField == _FuelNumericField.liters,
                                readOnly: _useCustomKeypad,
                                compact: compactViewport,
                                onTap: () =>
                                    _selectField(_FuelNumericField.liters),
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
                      ),

                      SizedBox(height: compactViewport ? 6 : 8),

                      _DigitalInputTile(
                        label: isFull
                            ? 'ODOMETER (KM) *'
                            : 'ODOMETER (KM) OPTIONAL',
                        unit: 'km',
                        hint: prevOdo > 0
                            ? Formatters.odometer(prevOdo)
                                .replaceAll(' km', '')
                            : '0',
                        trailingPrev: prevOdo > 0
                            ? 'PREV ${Formatters.odometer(prevOdo).toUpperCase()}'
                            : null,
                        trailingTripBadge: dist > 0
                            ? '+${dist.toStringAsFixed(0)} KM TRIP'
                            : null,
                        controller: _odoController,
                        focusNode: _odoFocus,
                        active: _activeField == _FuelNumericField.odometer,
                        readOnly: _useCustomKeypad,
                        compact: compactViewport,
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

                      SizedBox(height: compactViewport ? 6 : 8),

                      // Lightweight Inline Telemetry Row (borderless)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 4,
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
                                  valueColor: cpl > 0
                                      ? c.textPrimary
                                      : c.textMuted,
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
                                  valueColor: dist > 0
                                      ? c.textPrimary
                                      : c.textMuted,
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
                                      ? expectedMileage.toStringAsFixed(2)
                                      : '--',
                                  valueColor: expectedMileage > 0
                                      ? c.textPrimary
                                      : c.textMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      SizedBox(height: compactViewport ? 6 : 8),

                      // Collapsible Optional Accordion (Entry # inside Optional)
                      Container(
                        key: _optionalKey,
                        decoration: BoxDecoration(
                          color: c.surfaceCard,
                          borderRadius: BorderRadius.circular(10),
                          border: c.cardBoxBorder,
                        ),
                        child: Column(
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () {
                                final nextOpen = !_showOptional;
                                setState(() => _showOptional = nextOpen);
                                if (nextOpen) {
                                  WidgetsBinding.instance
                                      .addPostFrameCallback((_) {
                                    final ctx = _optionalKey.currentContext;
                                    if (mounted && ctx != null) {
                                      Scrollable.ensureVisible(
                                        ctx,
                                        duration:
                                            const Duration(milliseconds: 220),
                                        curve: Curves.easeOut,
                                        alignment: 0.2,
                                      );
                                    }
                                  });
                                }
                              },
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(minHeight: 44),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 9,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'More Details (Station, Notes, #${_snoController.text.isEmpty ? garage.summary.nextSno : _snoController.text})',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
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
                                        size: 13.5,
                                        color: c.textMuted,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            if (_showOptional) ...[
                              Divider(height: 1, color: c.subtleBorder),
                              Padding(
                                padding: const EdgeInsets.all(11),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (garage.fuelTypes.length <= 1) ...[
                                      InkWell(
                                        key: const Key('upload_single_grade_manage_row'),
                                        borderRadius: BorderRadius.circular(8),
                                        onTap: _showManageFuelTypesDialog,
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(minHeight: 44),
                                          child: Row(
                                            children: [
                                              Container(
                                                width: 8,
                                                height: 8,
                                                decoration: BoxDecoration(
                                                  color: AppTheme.hexToColor(
                                                    CacheService.getFuelColorHex(_selectedFuelType),
                                                  ),
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  'Fuel Grade: $_selectedFuelType',
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: c.textPrimary,
                                                  ),
                                                ),
                                              ),
                                              Text(
                                                'Manage Grades ›',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  color: c.accentPrimary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                    ],
                                    Row(
                                      children: [
                                        SizedBox(
                                          width: 84,
                                          child: TextFormField(
                                            controller: _snoController,
                                            focusNode: _snoFocus,
                                            scrollPadding:
                                                const EdgeInsets.only(
                                                    bottom: 120),
                                            keyboardType: TextInputType.number,
                                            inputFormatters: [
                                              FilteringTextInputFormatter
                                                  .digitsOnly,
                                            ],
                                            onChanged: (_) => setState(() {}),
                                            decoration: const InputDecoration(
                                              labelText: 'Entry # *',
                                              isDense: true,
                                            ),
                                            validator: (v) =>
                                                (v == null || v.trim().isEmpty)
                                                    ? 'Req *'
                                                    : null,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: TextFormField(
                                            controller: _stationController,
                                            focusNode: _stationFocus,
                                            scrollPadding:
                                                const EdgeInsets.only(
                                                    bottom: 120),
                                            onChanged: (_) => setState(() {}),
                                            textCapitalization:
                                                TextCapitalization.words,
                                            decoration: const InputDecoration(
                                              labelText: 'Fuel Station',
                                              hintText: 'e.g. Shell, IndianOil',
                                              isDense: true,
                                              prefixIcon: Icon(
                                                PhosphorIconsRegular.mapPin,
                                                size: 16,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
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
                                                  () =>
                                                      _stationController.text =
                                                          sel ? '' : st,
                                                ),
                                              ),
                                            );
                                          }).toList(),
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: TextFormField(
                                            controller: _densityController,
                                            focusNode: _densityFocus,
                                            scrollPadding:
                                                const EdgeInsets.only(
                                                    bottom: 120),
                                            onChanged: (_) => setState(() {}),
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
                                        const SizedBox(width: 8),
                                        Expanded(
                                          flex: 2,
                                          child: TextFormField(
                                            controller: _remarkController,
                                            focusNode: _remarkFocus,
                                            scrollPadding:
                                                const EdgeInsets.only(
                                                    bottom: 120),
                                            onChanged: (_) => setState(() {}),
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
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    final showFuelHud = !_isServiceMode &&
        !_isTripsMode &&
        (bottomInset > 0 ||
            _snoFocus.hasFocus ||
            _stationFocus.hasFocus ||
            _densityFocus.hasFocus ||
            _remarkFocus.hasFocus ||
            (!_useCustomKeypad &&
                (_costFocus.hasFocus ||
                    _litersFocus.hasFocus ||
                    _odoFocus.hasFocus)));
    final fuelHudData = showFuelHud ? _buildFuelHudData() : null;

    final Widget bottomPinnedFooter = _isTripsMode
        ? (widget.isModalSheet && bottomInset > 0
            ? SizedBox(height: bottomInset)
            : const SizedBox.shrink())
        : _isServiceMode
        ? ValueListenableBuilder<KeyboardHudData?>(
            valueListenable: _serviceHudNotifier,
            builder: (context, hudData, _) {
              final hasBottomPad = widget.isModalSheet && bottomInset > 0;
              final showServiceHud = hudData != null && bottomInset > 0;
              if (!showServiceHud && !hasBottomPad) {
                return const SizedBox.shrink();
              }
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (showServiceHud)
                    KeyboardInputHud(
                      label: hudData.label,
                      value: hudData.value,
                      placeholder: hudData.placeholder,
                      onPrev: hudData.onPrev,
                      onNext: hudData.onNext,
                      onDone: hudData.onDone,
                    ),
                  if (hasBottomPad) SizedBox(height: bottomInset),
                ],
              );
            },
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: c.canvasBg,
                  border: Border(
                    top: BorderSide(color: c.subtleBorder, width: 1),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Align(
                    heightFactor: 1.0,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          12,
                          compactViewport ? 6 : 9,
                          12,
                          compactViewport ? 7 : 10,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_useCustomKeypad && bottomInset == 0) ...[
                              _CockpitNumericKeypad(
                                onKey: _onKeypadTap,
                                keyHeight: keyHeight,
                              ),
                              SizedBox(height: compactViewport ? 6 : 9),
                            ],
                            Row(
                              children: [
                                Tooltip(
                                  message: _useCustomKeypad
                                      ? 'Use System Keyboard'
                                      : 'Use Cockpit Keypad',
                                  child: Material(
                                    key: const Key('toggle_keyboard_btn'),
                                    color: _useCustomKeypad
                                        ? c.surfaceCard
                                        : c.surfaceElevated,
                                    borderRadius: BorderRadius.circular(12),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: _toggleKeyboardMode,
                                      child: Container(
                                        width: 44,
                                        height: 44,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: _useCustomKeypad
                                              ? c.cardBoxBorder
                                              : Border.all(
                                                  color: c.accentPrimary,
                                                  width: 1,
                                                ),
                                        ),
                                        child: Icon(
                                          PhosphorIconsRegular.keyboard,
                                          size: 19,
                                          color: _useCustomKeypad
                                              ? c.textSecondary
                                              : c.accentPrimary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: SizedBox(
                                    height: 44,
                                    child: ElevatedButton.icon(
                                      onPressed:
                                          _isUploading ? null : _submitForm,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: c.accentPrimary,
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        shape: const StadiumBorder(),
                                      ),
                                      icon: _isUploading
                                          ? const SizedBox.shrink()
                                          : const Icon(
                                              PhosphorIconsBold.check,
                                              size: 17,
                                              color: Colors.white,
                                            ),
                                      label: _isUploading
                                          ? const SizedBox(
                                              height: 18,
                                              width: 18,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.2,
                                                color: Colors.white,
                                              ),
                                            )
                                          : const Text(
                                              'Mark Fill-Up',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (fuelHudData != null)
                KeyboardInputHud(
                  label: fuelHudData.label,
                  value: fuelHudData.value,
                  onPrev: fuelHudData.onPrev,
                  onNext: fuelHudData.onNext,
                  onDone: fuelHudData.onDone,
                ),
              if (widget.isModalSheet && bottomInset > 0)
                SizedBox(height: bottomInset),
            ],
          );

    if (widget.isModalSheet) {
      return Material(
        color: c.canvasBg,
        child: Column(
          children: [
            if (headerWidget != null) headerWidget,
            Expanded(child: bodyContent),
            bottomPinnedFooter,
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: VehicleAppBarTitle(
          title: _isTripsMode
              ? 'Log Trip'
              : (_isServiceMode ? 'Log Service' : 'Log Fill-Up'),
          onSwitched: (_) => _syncForActiveVehicle(),
        ),
      ),
      body: Column(
        children: [
          Expanded(child: bodyContent),
          bottomPinnedFooter,
        ],
      ),
    );
  }
}

class _FillFlagChips extends StatelessWidget {
  final bool isFull;
  final ValueChanged<String> onChanged;

  const _FillFlagChips({required this.isFull, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Container(
      height: 44,
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: c.surfaceCard,
        borderRadius: BorderRadius.circular(8),
        border: c.cardBoxBorder,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged('F'),
            child: Container(
              height: double.infinity,
              constraints: const BoxConstraints(minWidth: 44),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isFull ? c.surfaceElevated : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: isFull ? c.accentPrimary : Colors.transparent,
                  width: 1,
                ),
              ),
              child: Text(
                'Full Tank',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isFull ? FontWeight.w700 : FontWeight.w500,
                  color: isFull ? c.accentPrimary : c.textSecondary,
                ),
              ),
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged('P'),
            child: Container(
              height: double.infinity,
              constraints: const BoxConstraints(minWidth: 44),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: !isFull ? c.surfaceElevated : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: !isFull ? c.costAmber : Colors.transparent,
                  width: 1,
                ),
              ),
              child: Text(
                'Partial',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: !isFull ? FontWeight.w700 : FontWeight.w500,
                  color: !isFull ? c.costAmber : c.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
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
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        height: 44,
        constraints: const BoxConstraints(minWidth: 44),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: c.surfaceCard,
          borderRadius: BorderRadius.circular(8),
          border: c.cardBoxBorder,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12.5, color: c.textSecondary),
            const SizedBox(width: 4),
            Text(
              label,
              style: AppTextStyles.mono(
                fontSize: 11,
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
  final String? trailingPrev;
  final String? trailingTripBadge;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool active;
  final bool readOnly;
  final bool compact;
  final VoidCallback onTap;
  final ValueChanged<String> onChanged;
  final String? Function(String?) validator;

  const _DigitalInputTile({
    required this.label,
    required this.unit,
    required this.hint,
    this.trailingPrev,
    this.trailingTripBadge,
    required this.controller,
    required this.focusNode,
    required this.active,
    required this.readOnly,
    this.compact = false,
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
        padding: EdgeInsets.fromLTRB(
          11,
          compact ? 7 : 9,
          11,
          compact ? 6 : 8,
        ),
        decoration: BoxDecoration(
          color: c.surfaceCard,
          borderRadius: BorderRadius.circular(10),
          border: active
              ? Border.all(color: c.accentPrimary, width: 1.4)
              : c.cardBoxBorder,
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
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.9,
                      color: active ? c.accentPrimary : c.textSecondary,
                    ),
                  ),
                ),
                if (trailingPrev != null) ...[
                  const SizedBox(width: 6),
                  Text(
                    trailingPrev!,
                    style: AppTextStyles.mono(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color: c.textMuted,
                    ),
                  ),
                ],
                if (trailingTripBadge != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: c.surfaceElevated,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: c.subtleBorder, width: 1),
                    ),
                    child: Text(
                      trailingTripBadge!,
                      style: AppTextStyles.mono(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 1),
            TextFormField(
              controller: controller,
              focusNode: focusNode,
              scrollPadding: const EdgeInsets.only(bottom: 120),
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
                fontSize: compact ? 19.5 : 21,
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
                contentPadding: const EdgeInsets.symmetric(vertical: 1),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                errorStyle: TextStyle(
                  fontSize: 10,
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
            fontSize: 9.5,
            fontWeight: FontWeight.w600,
            color: c.textMuted,
          ),
        ),
        Text(
          value,
          style: AppTextStyles.mono(
            fontSize: 11.5,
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
  final double keyHeight;

  const _CockpitNumericKeypad({
    required this.onKey,
    this.keyHeight = 38,
  });

  @override
  Widget build(BuildContext context) {
    const rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['.', '0', 'BACKSPACE'],
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int r = 0; r < rows.length; r++) ...[
          Row(
            children: [
              for (int col = 0; col < 3; col++) ...[
                Expanded(
                  child: _KeypadCell(
                    keyToken: rows[r][col],
                    height: keyHeight,
                    onTap: () => onKey(rows[r][col]),
                  ),
                ),
                if (col < 2) const SizedBox(width: 5),
              ],
            ],
          ),
          if (r < rows.length - 1) const SizedBox(height: 5),
        ],
      ],
    );
  }
}

class _KeypadCell extends StatelessWidget {
  final String keyToken;
  final double height;
  final VoidCallback onTap;

  const _KeypadCell({
    required this.keyToken,
    required this.height,
    required this.onTap,
  });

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
          height: height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: c.cardBoxBorder,
          ),
          child: isBackspace
              ? Icon(
                  PhosphorIconsRegular.backspace,
                  size: 18,
                  color: c.textSecondary,
                )
              : Text(
                  keyToken,
                  style: AppTextStyles.mono(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
        ),
      ),
    );
  }
}
