import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import '../../models/fuel_log.dart';
import '../../models/service_log.dart';
import '../../models/trip.dart';
import '../../providers/garage_provider.dart';
import '../../services/cache_service.dart';
import '../../services/trip_cost_calculator.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/custom_snackbar.dart';
import '../../widgets/mode_toggle_bar.dart';
import '../../widgets/service_editor.dart';
import '../../widgets/tadren_refresh_indicator.dart';
import '../../widgets/vehicle_appbar_title.dart';
import '../upload/upload_view.dart';
import 'trip_detail_sheet.dart';

enum _LogFilter { all, fuel, service, trips }

class LogsView extends StatefulWidget {
  final ValueNotifier<bool>? serviceModeNotifier;
  final ValueNotifier<int>? filterNotifier;

  const LogsView({
    super.key,
    this.serviceModeNotifier,
    this.filterNotifier,
  });

  @override
  State<LogsView> createState() => _LogsViewState();
}

class _LogsViewState extends State<LogsView> {
  late _LogFilter _filter;
  bool _syncingExternalNotifier = false;

  _LogFilter _filterFromIndex(int idx) {
    switch (idx) {
      case 1:
        return _LogFilter.fuel;
      case 2:
        return _LogFilter.service;
      case 3:
        return _LogFilter.trips;
      default:
        return _LogFilter.all;
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.filterNotifier != null) {
      _filter = _filterFromIndex(widget.filterNotifier!.value);
    } else {
      _filter = (widget.serviceModeNotifier?.value ?? false)
          ? _LogFilter.service
          : _LogFilter.all;
    }
    widget.serviceModeNotifier?.addListener(_onExternalModeChange);
    widget.filterNotifier?.addListener(_onExternalFilterChange);
  }

  @override
  void didUpdateWidget(covariant LogsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.serviceModeNotifier != widget.serviceModeNotifier) {
      oldWidget.serviceModeNotifier?.removeListener(_onExternalModeChange);
      if (widget.serviceModeNotifier?.value == true) {
        _filter = _LogFilter.service;
      }
      widget.serviceModeNotifier?.addListener(_onExternalModeChange);
    }
    if (oldWidget.filterNotifier != widget.filterNotifier) {
      oldWidget.filterNotifier?.removeListener(_onExternalFilterChange);
      if (widget.filterNotifier != null) {
        _filter = _filterFromIndex(widget.filterNotifier!.value);
      }
      widget.filterNotifier?.addListener(_onExternalFilterChange);
    }
  }

  @override
  void dispose() {
    widget.serviceModeNotifier?.removeListener(_onExternalModeChange);
    widget.filterNotifier?.removeListener(_onExternalFilterChange);
    super.dispose();
  }

  void _onExternalModeChange() {
    if (_syncingExternalNotifier) return;
    final serviceOn = widget.serviceModeNotifier?.value ?? false;
    final next = serviceOn ? _LogFilter.service : _LogFilter.all;
    if (mounted && next != _filter) {
      setState(() => _filter = next);
    }
  }

  void _onExternalFilterChange() {
    if (_syncingExternalNotifier) return;
    final idx = widget.filterNotifier?.value ?? 0;
    final next = _filterFromIndex(idx);
    if (mounted && next != _filter) {
      setState(() => _filter = next);
    }
  }

  void _setFilter(_LogFilter next) {
    if (_filter == next) return;
    HapticFeedback.selectionClick();
    setState(() => _filter = next);
    _syncingExternalNotifier = true;
    try {
      if (widget.filterNotifier != null) {
        widget.filterNotifier!.value = next.index;
      }
      if (widget.serviceModeNotifier != null) {
        final wantService = next == _LogFilter.service;
        if (widget.serviceModeNotifier!.value != wantService) {
          widget.serviceModeNotifier!.value = wantService;
        }
      }
    } finally {
      _syncingExternalNotifier = false;
    }
  }

  void _openLogModal(
    BuildContext context, {
    bool initialIsService = false,
    int? initialModeIndex,
  }) {
    final c = context.appColors;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: c.canvasBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        side: BorderSide(color: Colors.transparent, width: 1),
      ),
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.93,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          child: UploadView(
            initialIsService: initialIsService,
            initialModeIndex: initialModeIndex,
            isModalSheet: true,
          ),
        ),
      ),
    );
  }

  void _showDeleteDialog(BuildContext context, FuelLog log) {
    final c = context.appColors;
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: c.surfaceCard,
          title: Row(
            children: [
              Icon(
                PhosphorIconsRegular.trashSimple,
                color: c.accentPrimary,
                size: 20,
              ),
              const SizedBox(width: 8),
              const Text(
                'Delete Log?',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          content: Text(
            'Delete Entry #${log.runId} (${Formatters.shortDate(log.date)}, ${Formatters.liters(log.litersToFill)})? Intervals will automatically recalculate.',
            style: TextStyle(fontSize: 13, color: c.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                final ok =
                    await context.read<GarageProvider>().deleteFuelLog(log.id);
                if (context.mounted) {
                  if (ok) {
                    showCustomSnackBar(context, 'Entry #${log.runId} deleted.');
                  } else {
                    showCustomSnackBar(
                      context,
                      'Failed to delete log.',
                      isError: true,
                    );
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: c.accentPrimary,
                foregroundColor: Colors.white,
              ),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
  }

  void _showEditDialog(BuildContext context, FuelLog log) {
    final c = context.appColors;
    final garage = context.read<GarageProvider>();
    String editDate = log.date;
    final List<String> availableFuelTypes = List<String>.from(garage.fuelTypes);
    final rawLogFuel = log.fuelType.trim();
    if (rawLogFuel.isNotEmpty &&
        !availableFuelTypes.any(
          (ft) => ft.toLowerCase() == rawLogFuel.toLowerCase(),
        )) {
      availableFuelTypes.insert(0, rawLogFuel);
    }
    String editFuelType = rawLogFuel.isNotEmpty
        ? availableFuelTypes.firstWhere(
            (ft) => ft.toLowerCase() == rawLogFuel.toLowerCase(),
            orElse: () => availableFuelTypes.isNotEmpty
                ? availableFuelTypes.first
                : rawLogFuel,
          )
        : (availableFuelTypes.isNotEmpty
            ? availableFuelTypes.first
            : log.fuelType);
    String? editCardId = garage.fuelCards.any((fc) => fc.id == log.fuelCardId)
        ? log.fuelCardId
        : null;

    final dateCtrl = TextEditingController(text: editDate);
    final costCtrl = TextEditingController(text: log.fuelCost.toString());
    final litersCtrl = TextEditingController(text: log.litersToFill.toString());
    final odoText = log.fromOdometer % 1 == 0
        ? log.fromOdometer.toInt().toString()
        : log.fromOdometer.toString();
    final odoCtrl = TextEditingController(text: odoText);
    final stationCtrl = TextEditingController(text: log.stationName ?? '');
    final remarkCtrl = TextEditingController(text: log.remark ?? '');
    final stations = garage.stationSuggestions;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            return AlertDialog(
              backgroundColor: c.surfaceCard,
              title: Row(
                children: [
                  Icon(
                    PhosphorIconsRegular.pencilSimple,
                    color: c.accentPrimary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Edit Entry #${log.runId}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: () async {
                        final initial =
                            DateTime.tryParse(editDate) ?? DateTime.now();
                        final picked = await showDatePicker(
                          context: dialogCtx,
                          initialDate: initial,
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null) {
                          setDialogState(() {
                            editDate = DateFormat('yyyy-MM-dd').format(picked);
                            dateCtrl.text = editDate;
                          });
                        }
                      },
                      child: IgnorePointer(
                        child: TextField(
                          controller: dateCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Date (YYYY-MM-DD)',
                            prefixIcon: Icon(
                              PhosphorIconsRegular.calendar,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (availableFuelTypes.isNotEmpty) ...[
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        value: availableFuelTypes.contains(editFuelType)
                            ? editFuelType
                            : availableFuelTypes.first,
                        decoration: const InputDecoration(
                          labelText: 'Fuel Type',
                          prefixIcon: Icon(
                            PhosphorIconsRegular.gasPump,
                            size: 18,
                          ),
                        ),
                        items: availableFuelTypes
                            .map(
                              (ft) => DropdownMenuItem(
                                value: ft,
                                child: Text(
                                  ft,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() => editFuelType = val);
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (garage.fuelCards.isNotEmpty) ...[
                      DropdownButtonFormField<String?>(
                        isExpanded: true,
                        value: editCardId,
                        decoration: const InputDecoration(
                          labelText: 'Fuel Card (Optional)',
                          prefixIcon: Icon(
                            PhosphorIconsRegular.creditCard,
                            size: 18,
                          ),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('None'),
                          ),
                          ...garage.fuelCards.map(
                            (fc) => DropdownMenuItem<String?>(
                              value: fc.id,
                              child: Text(
                                '${fc.cardName} (${Formatters.currency(fc.remaining)})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (val) =>
                            setDialogState(() => editCardId = val),
                      ),
                      const SizedBox(height: 10),
                    ],
                    TextField(
                      controller: costCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Total Cost (₹)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: litersCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Litres Filled (L)',
                        prefixIcon: Icon(PhosphorIconsRegular.drop, size: 18),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: odoCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Odometer (km)',
                        prefixIcon: Icon(PhosphorIconsRegular.gauge, size: 18),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: stationCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Fuel Station (Optional)',
                        prefixIcon: Icon(PhosphorIconsRegular.mapPin, size: 18),
                      ),
                    ),
                    if (stations.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: stations.map((st) {
                            final sel = stationCtrl.text.trim().toLowerCase() ==
                                st.toLowerCase();
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label:
                                    Text(st, style: const TextStyle(fontSize: 11)),
                                selected: sel,
                                visualDensity: VisualDensity.compact,
                                onSelected: (_) => setDialogState(() {
                                  stationCtrl.text = sel ? '' : st;
                                }),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextField(
                      controller: remarkCtrl,
                      textCapitalization: TextCapitalization.sentences,
                      maxLength: 160,
                      decoration: const InputDecoration(
                        labelText: 'Remark (Optional)',
                        prefixIcon: Icon(PhosphorIconsRegular.note, size: 18),
                        counterText: '',
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final newCost =
                        double.tryParse(costCtrl.text.trim()) ?? log.fuelCost;
                    final newLiters =
                        double.tryParse(litersCtrl.text.trim()) ??
                            log.litersToFill;
                    final newOdo =
                        double.tryParse(odoCtrl.text.trim()) ?? log.fromOdometer;
                    final cleanStation = stationCtrl.text.trim();
                    final cleanRemark = remarkCtrl.text.trim();

                    Navigator.pop(ctx);
                    final ok =
                        await context.read<GarageProvider>().updateFuelLog(
                      log.id,
                      {
                        'date': editDate,
                        'fuel_type': editFuelType,
                        'fuel_cost': newCost,
                        'liters_to_fill': newLiters,
                        'from_odometer': newOdo,
                        'station_name':
                            cleanStation.isNotEmpty ? cleanStation : null,
                        'remark': cleanRemark.isNotEmpty ? cleanRemark : null,
                        'fuel_card_id': editCardId,
                      },
                    );

                    if (context.mounted) {
                      if (ok) {
                        showCustomSnackBar(
                          context,
                          'Entry #${log.runId} updated!',
                        );
                      } else {
                        showCustomSnackBar(
                          context,
                          'Failed to update log.',
                          isError: true,
                        );
                      }
                    }
                  },
                  child: const Text('Save Changes'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// F4 Option A: Tap card to open Log Detail Pop-Up
  /// (user inputs + Mileage only, keeping fuel_consumed/distance/cost_per_km hidden)
  void _showLogDetailSheet(BuildContext context, FuelLog log) {
    final c = context.appColors;
    final garage = context.read<GarageProvider>();
    final fuelColor =
        AppTheme.hexToColor(CacheService.getFuelColorHex(log.fuelType));
    final linkedCard = garage.fuelCardById(log.fuelCardId);
    final String mileageText = log.isPartial
        ? 'Partial Fill (Cycle Open)'
        : (log.calculatedMileage > 0
            ? Formatters.mileage(log.calculatedMileage)
            : 'In Tank (Active)');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          decoration: BoxDecoration(
            color: c.surfaceCard,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border(top: BorderSide(color: c.subtleBorder, width: 1)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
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
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Text(
                        'Entry #${log.runId}',
                        style: AppTextStyles.mono(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: (log.isPartial ? c.costAmber : c.mileageGreen)
                              .withOpacity(0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          log.isPartial ? 'PARTIAL' : 'FULL TANK',
                          style: TextStyle(
                            color:
                                log.isPartial ? c.costAmber : c.mileageGreen,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: Icon(
                          PhosphorIconsRegular.xCircle,
                          color: c.textSecondary,
                        ),
                        onPressed: () => Navigator.pop(sheetCtx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: c.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.subtleBorder),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          PhosphorIconsRegular.gauge,
                          color: (!log.isPartial && log.calculatedMileage > 0)
                              ? c.accentPrimary
                              : c.textSecondary,
                          size: 19,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Mileage',
                          style: TextStyle(fontSize: 13, color: c.textSecondary),
                        ),
                        const Spacer(),
                        Text(
                          mileageText,
                          style: AppTextStyles.mono(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: (!log.isPartial && log.calculatedMileage > 0)
                                ? c.textPrimary
                                : c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _DetailRow(
                    label: 'Date',
                    value: Formatters.shortDate(log.date),
                  ),
                  _DetailRow(
                    label: 'Fuel Type',
                    value: log.fuelType,
                    leadingDotColor: fuelColor,
                  ),
                  if (log.stationName != null && log.stationName!.isNotEmpty)
                    _DetailRow(label: 'Fuel Station', value: log.stationName!),
                  if (linkedCard != null)
                    _DetailRow(label: 'Fuel Card', value: linkedCard.cardName),
                  _DetailRow(
                    label: 'Total Cost',
                    value: Formatters.currency(log.fuelCost, decimals: true),
                  ),
                  _DetailRow(
                    label: 'Volume Filled',
                    value: Formatters.liters(log.litersToFill, compact: false),
                  ),
                  if (log.costPerLtr > 0)
                    _DetailRow(
                      label: 'Cost / Litre',
                      value: Formatters.currencyPerLiter(log.costPerLtr),
                    ),
                  _DetailRow(
                    label: 'Odometer',
                    value: Formatters.odometer(log.fromOdometer),
                  ),
                  if (log.fuelDensity > 0)
                    _DetailRow(
                      label: 'Fuel Density',
                      value: '${log.fuelDensity.toStringAsFixed(1)} kg/m³',
                    ),
                  if (log.remark != null && log.remark!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.surfaceElevated,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: c.subtleBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Remark',
                            style: TextStyle(fontSize: 11, color: c.textMuted),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            log.remark!,
                            style: TextStyle(
                              fontSize: 13,
                              color: c.textPrimary,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetCtx);
                            _showDeleteDialog(context, log);
                          },
                          icon: Icon(
                            PhosphorIconsRegular.trashSimple,
                            size: 17,
                            color: c.accentPrimary,
                          ),
                          label: Text(
                            'Delete',
                            style: TextStyle(
                              color: c.accentPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: c.accentPrimary),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetCtx);
                            _showEditDialog(context, log);
                          },
                          icon: const Icon(
                            PhosphorIconsRegular.pencilSimple,
                            size: 17,
                          ),
                          label: const Text('Edit Entry'),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<_TimelineEvent> _buildTimelineEvents(
    List<FuelLog> fuelLogs,
    List<ServiceLog> serviceLogs,
    List<Trip> trips,
    GarageProvider garage,
  ) {
    final events = <_TimelineEvent>[];
    if (_filter == _LogFilter.all || _filter == _LogFilter.fuel) {
      for (final f in fuelLogs) {
        events.add(_TimelineEvent.fuel(f));
      }
    }
    if (_filter == _LogFilter.all || _filter == _LogFilter.service) {
      for (final s in serviceLogs) {
        events.add(_TimelineEvent.service(s));
      }
    }
    if (_filter == _LogFilter.all || _filter == _LogFilter.trips) {
      for (final t in trips) {
        events.add(_TimelineEvent.trip(t, garage.tripCostBreakdown(t)));
      }
    }
    events.sort((a, b) {
      final dc = b.date.compareTo(a.date);
      if (dc != 0) return dc;
      if (a.isTrip && b.isTrip) {
        final ts = b.trip!.startedAt.compareTo(a.trip!.startedAt);
        if (ts != 0) return ts;
      }
      return b.sortOdo.compareTo(a.sortOdo);
    });
    return events;
  }

  String _monthKey(String dateStr) {
    final parsed = DateTime.tryParse(dateStr.trim());
    if (parsed != null) {
      return DateFormat('yyyy-MM').format(parsed);
    }
    return dateStr.length >= 7 ? dateStr.substring(0, 7) : 'Unknown';
  }

  String _monthTitle(String ym) {
    final parsed = DateTime.tryParse('$ym-01');
    if (parsed != null) {
      return DateFormat('MMMM yyyy').format(parsed).toUpperCase();
    }
    return ym.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final garage = context.watch<GarageProvider>();
    final fuelLogs = garage.fuelLogs;
    final serviceLogs = garage.serviceLogs;
    final trips = garage.trips;
    final events = _buildTimelineEvents(fuelLogs, serviceLogs, trips, garage);

    return Scaffold(
      appBar: AppBar(
        title: const VehicleAppBarTitle(title: 'Marks'),
      ),
      body: TadrenRefreshIndicator(
        onRefresh: () => garage.loadGarage(),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                  child: CockpitSegmentedBar<_LogFilter>(
                    value: _filter,
                    height: 38,
                    onChanged: _setFilter,
                    segments: [
                      CockpitSegment<_LogFilter>(
                        value: _LogFilter.all,
                        label: 'All',
                        activeColor: c.accentPrimary,
                      ),
                      CockpitSegment<_LogFilter>(
                        value: _LogFilter.fuel,
                        label: 'Fuel',
                        activeColor: c.accentPrimary,
                      ),
                      CockpitSegment<_LogFilter>(
                        value: _LogFilter.service,
                        label: 'Service',
                        activeColor: c.accentPrimary,
                      ),
                      CockpitSegment<_LogFilter>(
                        value: _LogFilter.trips,
                        label: 'Trips',
                        activeColor: c.accentPrimary,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: events.isEmpty
                      ? _buildEmptyState(context, garage, c)
                      : _buildTimelineList(context, events, c),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(
    BuildContext context,
    GarageProvider garage,
    AppSemanticColors c,
  ) {
    final bool isService = _filter == _LogFilter.service;
    final bool isTrips = _filter == _LogFilter.trips;
    final String title = isTrips
        ? 'No Trips Recorded'
        : (isService ? 'No Service Logs Recorded' : 'No Fill-Up Logs Recorded');
    final IconData emptyIcon = isTrips
        ? PhosphorIconsRegular.mapTrifold
        : (isService
            ? PhosphorIconsRegular.wrench
            : PhosphorIconsRegular.gasPump);
    final String btnLabel = isTrips
        ? '+ Log Trip'
        : (isService ? 'Log First Service' : 'Log First Fill-Up');

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Container(
        height: MediaQuery.sizeOf(context).height * 0.56,
        alignment: Alignment.center,
        padding: EdgeInsets.fromLTRB(
          24,
          24,
          24,
          100 + MediaQuery.viewPaddingOf(context).bottom,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(emptyIcon, size: 54, color: c.textMuted),
            const SizedBox(height: 16),
            Text(
              title,
              style: TextStyle(
                fontSize: 17.5,
                fontWeight: FontWeight.w700,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isTrips
                  ? 'No trips logged for \'${garage.activeVehicleName}\' yet.'
                  : 'No logs recorded for \'${garage.activeVehicleName}\' yet.',
              textAlign: TextAlign.center,
              style: TextStyle(color: c.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: () => _openLogModal(
                context,
                initialIsService: isService,
                initialModeIndex: isTrips ? 2 : (isService ? 1 : 0),
              ),
              icon: Icon(emptyIcon, size: 17, color: Colors.white),
              label: Text(btnLabel),
              style: ElevatedButton.styleFrom(
                backgroundColor: c.accentPrimary,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimelineList(
    BuildContext context,
    List<_TimelineEvent> events,
    AppSemanticColors c,
  ) {
    // Build grouped rows by month with pre-computed monthly totals
    final List<String> months = [];
    final Map<String, List<_TimelineEvent>> byMonth = {};
    for (final e in events) {
      final mk = _monthKey(e.date);
      if (!byMonth.containsKey(mk)) {
        months.add(mk);
        byMonth[mk] = [];
      }
      byMonth[mk]!.add(e);
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        12,
        8,
        12,
        100 + MediaQuery.viewPaddingOf(context).bottom,
      ),
      itemCount: months.length,
      itemBuilder: (context, mIdx) {
        final mk = months[mIdx];
        final list = byMonth[mk]!;
        final double totalSpend =
            list.fold<double>(0.0, (sum, e) => sum + e.cost);
        final double totalKm = list.fold<double>(
          0.0,
          (sum, e) {
            if (_filter == _LogFilter.trips && e.isTrip) {
              final d = e.trip?.distanceKm ?? 0.0;
              return d > 0 ? sum + d : sum;
            }
            if (!e.isService && !e.isTrip && (e.fuelLog?.distanceTraveled ?? 0) > 0) {
              return sum + e.fuelLog!.distanceTraveled;
            }
            return sum;
          },
        );
        final summaryText = totalKm > 0
            ? '${Formatters.km(totalKm.round()).toUpperCase()} • ${Formatters.currency(totalSpend)}'
            : Formatters.currency(totalSpend);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(4, mIdx == 0 ? 6 : 14, 4, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _monthTitle(mk),
                      style: AppTextStyles.mono(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                  Text(
                    summaryText,
                    style: AppTextStyles.mono(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: c.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            for (int i = 0; i < list.length; i++)
              _TimelineRow(
                isFirst: i == 0,
                isLast: i == list.length - 1,
                dotColor: list[i].nodeColor(c),
                child: list[i].isTrip
                    ? TripTimelineCard(
                        trip: list[i].trip!,
                        breakdown: list[i].tripBreakdown!,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          TripDetailSheet.show(context, list[i].trip!);
                        },
                      )
                    : (list[i].isService
                        ? ServiceLogCard(
                            log: list[i].serviceLog!,
                            onTap: () => showServiceLogDetailModal(
                              context,
                              list[i].serviceLog!,
                            ),
                          )
                        : _FuelTimelineCard(
                            log: list[i].fuelLog!,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              _showLogDetailSheet(context, list[i].fuelLog!);
                            },
                          )),
              ),
          ],
        );
      },
    );
  }
}

class _TimelineEvent {
  final FuelLog? fuelLog;
  final ServiceLog? serviceLog;
  final Trip? trip;
  final TripCostBreakdown? tripBreakdown;

  _TimelineEvent.fuel(this.fuelLog)
      : serviceLog = null,
        trip = null,
        tripBreakdown = null;
  _TimelineEvent.service(this.serviceLog)
      : fuelLog = null,
        trip = null,
        tripBreakdown = null;
  _TimelineEvent.trip(this.trip, this.tripBreakdown)
      : fuelLog = null,
        serviceLog = null;

  bool get isService => serviceLog != null;
  bool get isTrip => trip != null;
  String get date => isTrip
      ? DateFormat('yyyy-MM-dd').format(trip!.startedAt.toLocal())
      : (isService ? serviceLog!.serviceDate : fuelLog!.date);
  double get cost => isTrip
      ? (tripBreakdown?.totalTripCost ?? trip!.totalTripCost)
      : (isService ? serviceLog!.totalCost : fuelLog!.fuelCost);
  double get sortOdo => isTrip
      ? trip!.startOdometer
      : (isService ? serviceLog!.odometer : fuelLog!.fromOdometer);

  Color nodeColor(AppSemanticColors c) {
    if (isTrip) return c.distanceBlue;
    if (isService) return c.costAmber;
    return AppTheme.hexToColor(
      CacheService.getFuelColorHex(fuelLog!.fuelType),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  final bool isFirst;
  final bool isLast;
  final Color dotColor;
  final Widget child;

  const _TimelineRow({
    required this.isFirst,
    required this.isLast,
    required this.dotColor,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 16,
            child: Column(
              children: [
                SizedBox(
                  height: 15,
                  child: isFirst
                      ? null
                      : VerticalDivider(
                          width: 1,
                          thickness: 1,
                          color: c.subtleBorder,
                        ),
                ),
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: c.canvasBg, width: 1.5),
                  ),
                ),
                Expanded(
                  child: isLast
                      ? const SizedBox.shrink()
                      : VerticalDivider(
                          width: 1,
                          thickness: 1,
                          color: c.subtleBorder,
                        ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

class _FuelTimelineCard extends StatelessWidget {
  final FuelLog log;
  final VoidCallback onTap;

  const _FuelTimelineCard({
    required this.log,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final hasMileage = !log.isPartial && log.calculatedMileage > 0;
    final String mileageText = log.isPartial
        ? 'Partial'
        : (hasMileage ? Formatters.mileage(log.calculatedMileage) : 'In Tank');
    final Color mileageColor = c.textSecondary;
    final station = log.stationName?.trim() ?? '';
    final hasStation = station.isNotEmpty;
    final compactDate = Formatters.compactDate(log.date);
    final fuelColor =
        AppTheme.hexToColor(CacheService.getFuelColorHex(log.fuelType));
    final leftStat = log.distanceTraveled > 0
        ? '+${Formatters.km(log.distanceTraveled.round())}'
        : 'ODO ${Formatters.odometer(log.fromOdometer)}';

    return Material(
      color: c.surfaceCard,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: c.cardBoxBorder,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Text(
                          '#${log.runId} ',
                          style: AppTextStyles.mono(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: c.textSecondary,
                          ),
                        ),
                        if (hasStation) ...[
                          Flexible(
                            flex: 3,
                            child: Text(
                              station,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: c.textPrimary,
                              ),
                            ),
                          ),
                          Flexible(
                            flex: 2,
                            child: Text(
                              ' • $compactDate',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: c.textSecondary,
                              ),
                            ),
                          ),
                        ] else
                          Flexible(
                            child: Text(
                              compactDate,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: c.textPrimary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    mileageText,
                    style: AppTextStyles.mono(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: mileageColor,
                    ),
                  ),
                ],
              ),
              Divider(height: 14, color: c.subtleBorder),
              Row(
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 88),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        leftStat,
                        style: AppTextStyles.mono(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Container(
                          width: 6.5,
                          height: 6.5,
                          decoration: BoxDecoration(
                            color: fuelColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            log.fuelType,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: c.textSecondary,
                            ),
                          ),
                        ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 64),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              ' • ${Formatters.liters(log.litersToFill)}',
                              style: AppTextStyles.mono(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: c.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 74),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        Formatters.currency(log.fuelCost),
                        style: AppTextStyles.mono(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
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
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? leadingDotColor;

  const _DetailRow({
    required this.label,
    required this.value,
    this.leadingDotColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text(label, style: TextStyle(fontSize: 13, color: c.textSecondary)),
          const Spacer(),
          if (leadingDotColor != null) ...[
            Container(
              width: 8,
              height: 8,
              decoration:
                  BoxDecoration(color: leadingDotColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppTextStyles.mono(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: c.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
