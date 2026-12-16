import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:provider/provider.dart';
import '../../models/fuel_card.dart';
import '../../providers/garage_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/custom_snackbar.dart';
import '../../widgets/tadren_refresh_indicator.dart';

/// Dedicated Fuel Cards tracker page (F9 / P7.7): manages monthly budgets & resets.
class FuelCardsView extends StatelessWidget {
  const FuelCardsView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final garage = context.watch<GarageProvider>();
    final cards = garage.fuelCards;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Fuel Cards'),
      ),
      body: TadrenRefreshIndicator(
        onRefresh: () => garage.loadGarage(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        PhosphorIconsRegular.creditCard,
                        color: c.textSecondary,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Manage monthly spending limits & auto-resets',
                          style: TextStyle(fontSize: 12.5, color: c.textSecondary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  if (cards.isEmpty)
                    _EmptyFuelCardsState(
                      onAddTap: () => showCardEditorSheet(context),
                    )
                  else ...[
                    ...cards.map(
                      (card) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _FuelCardItem(
                          card: card,
                          onTap: () => showCardEditorSheet(context, existing: card),
                          onSetPrimary: card.isPrimary
                              ? null
                              : () async {
                                  HapticFeedback.selectionClick();
                                  final ok = await garage.setPrimaryFuelCard(card.id);
                                  if (context.mounted && ok) {
                                    showCustomSnackBar(
                                      context,
                                      '${card.cardName} set as primary card',
                                    );
                                  }
                                },
                          onToggleOverlimit: (val) async {
                            HapticFeedback.selectionClick();
                            final ok = await garage.setFuelCardOverlimit(card.id, val);
                            if (context.mounted) {
                              showCustomSnackBar(
                                context,
                                ok
                                    ? '${card.cardName}: Over-Limit ${val ? 'enabled' : 'disabled'}'
                                    : (garage.lastFuelCardError ??
                                        'Failed to update over-limit setting'),
                                isError: !ok,
                              );
                            }
                          },
                          onLongPress: () => confirmDeleteCard(context, card),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    OutlinedButton.icon(
                      onPressed: () => showCardEditorSheet(context),
                      icon: const Icon(PhosphorIconsRegular.plus, size: 17),
                      label: const Text('Add Fuel Card'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static Future<void> showCardEditorSheet(
    BuildContext context, {
    FuelCard? existing,
  }) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appColors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        side: BorderSide(color: context.appColors.subtleBorder, width: 1),
      ),
      builder: (_) => _FuelCardEditorSheet(existing: existing),
    );
  }

  static Future<void> confirmDeleteCard(
    BuildContext context,
    FuelCard card,
  ) async {
    final c = context.appColors;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Fuel Card?'),
        content: Text(
          'Remove "${card.cardName}"? Your existing fill-up logs will remain intact.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Delete', style: TextStyle(color: c.accentPrimary)),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      final deleted = await context.read<GarageProvider>().deleteFuelCard(card.id);
      if (context.mounted) {
        showCustomSnackBar(
          context,
          deleted ? '${card.cardName} removed' : 'Failed to delete card',
          isError: !deleted,
        );
      }
    }
  }
}

class _FuelCardItem extends StatelessWidget {
  final FuelCard card;
  final VoidCallback onTap;
  final VoidCallback? onSetPrimary;
  final ValueChanged<bool> onToggleOverlimit;
  final VoidCallback onLongPress;

  const _FuelCardItem({
    required this.card,
    required this.onTap,
    required this.onSetPrimary,
    required this.onToggleOverlimit,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final status = card.balanceStatus;
    final bool isNegative = card.remaining < 0;
    final bool isOverLimit =
        isNegative || (card.cardLimit > 0 && card.limitUsed > card.cardLimit);
    final progressColor = isOverLimit
        ? c.accentPrimary
        : switch (status) {
            FuelCardStatus.healthy => c.accentPrimary,
            FuelCardStatus.low => c.costAmber,
            FuelCardStatus.critical => c.accentPrimary,
          };
    final remainColor = isOverLimit
        ? c.accentPrimary
        : switch (status) {
            FuelCardStatus.healthy => c.textPrimary,
            FuelCardStatus.low => c.costAmber,
            FuelCardStatus.critical => c.accentPrimary,
          };
    final remainingText = Formatters.signedCurrency(
      card.remaining,
      decimals: card.remaining % 1 != 0,
    );
    final usedText = card.limitUsed <= 0
        ? '₹0'
        : Formatters.currency(
            card.limitUsed,
            decimals: card.limitUsed % 1 != 0,
          );
    final pct = (card.usagePercent * 100).round();
    final nextResetStr = DateFormat('d MMM').format(card.nextResetDate());

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Icon(
                          PhosphorIconsRegular.creditCard,
                          size: 18,
                          color: card.isPrimary ? c.accentPrimary : c.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            card.cardName,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: c.textPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (card.isPrimary)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: c.accentPrimary.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(PhosphorIconsRegular.checkCircle, size: 13, color: c.accentPrimary),
                          const SizedBox(width: 3),
                          Text(
                            'PRIMARY',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: c.accentPrimary,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    InkWell(
                      onTap: onSetPrimary,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(PhosphorIconsRegular.sparkle, size: 14, color: c.textMuted),
                            const SizedBox(width: 3),
                            Text(
                              'Set primary',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: c.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),

              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Remaining',
                              style: TextStyle(fontSize: 11, color: c.textMuted),
                            ),
                            if (isOverLimit)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: c.accentPrimary.withOpacity(0.14),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  'OVER LIMIT',
                                  style: AppTextStyles.mono(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: c.accentPrimary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            remainingText,
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              color: remainColor,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('Monthly Limit', style: TextStyle(fontSize: 11, color: c.textMuted)),
                      const SizedBox(height: 2),
                      Text(
                        Formatters.currency(card.cardLimit),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),

              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: LinearProgressIndicator(
                  value: card.usagePercent.clamp(0.0, 1.0),
                  minHeight: 7,
                  backgroundColor: c.surfaceElevated,
                  valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                ),
              ),
              const SizedBox(height: 10),

              Row(
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Used: $usedText ($pct%)',
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isOverLimit ? c.accentPrimary : c.textSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(PhosphorIconsRegular.arrowsClockwise, size: 13, color: c.textMuted),
                            const SizedBox(width: 4),
                            Text(
                              'Resets ${card.resetDayOrdinal} • Next $nextResetStr',
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(fontSize: 11.5, color: c.textMuted),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Divider(height: 18, color: c.subtleBorder),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Allow Over-Limit',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: c.textPrimary,
                          ),
                        ),
                        Text(
                          card.allowOverlimit
                              ? 'Permits spend beyond limit (negative balance)'
                              : 'Blocks fill-ups exceeding monthly limit',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Switch(
                    value: card.allowOverlimit,
                    activeThumbColor: Colors.white,
                    activeTrackColor: c.accentPrimary,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onChanged: onToggleOverlimit,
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

class _EmptyFuelCardsState extends StatelessWidget {
  final VoidCallback onAddTap;

  const _EmptyFuelCardsState({required this.onAddTap});

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
        child: Column(
          children: [
            Icon(
              PhosphorIconsRegular.creditCard,
              size: 32,
              color: c.textMuted,
            ),
            const SizedBox(height: 12),
            Text(
              'No Fuel Cards Added',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Add HPCL, BPCL, or fleet cards to track monthly fuel spending limits and automatic resets.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: c.textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: onAddTap,
              icon: const Icon(PhosphorIconsRegular.plus, size: 17),
              label: const Text('Add Fuel Card'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FuelCardEditorSheet extends StatefulWidget {
  final FuelCard? existing;

  const _FuelCardEditorSheet({this.existing});

  @override
  State<_FuelCardEditorSheet> createState() => _FuelCardEditorSheetState();
}

class _FuelCardEditorSheetState extends State<_FuelCardEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _limitCtrl;
  late final TextEditingController _usedCtrl;
  late int _resetDay;
  late bool _isPrimary;
  late bool _allowOverlimit;
  bool _isSaving = false;
  bool _submittedOnce = false;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    final garage = context.read<GarageProvider>();
    _nameCtrl = TextEditingController(text: ex?.cardName ?? '');
    _limitCtrl = TextEditingController(
      text: ex != null ? _numStr(ex.cardLimit) : '',
    );
    _usedCtrl = TextEditingController(
      text: ex != null ? _numStr(ex.limitUsed) : '0',
    );
    _resetDay = ex?.resetDayOfMonth ?? 1;
    _isPrimary = ex?.isPrimary ?? garage.fuelCards.isEmpty;
    _allowOverlimit = ex?.allowOverlimit ?? false;
  }

  String _numStr(double val) {
    return val % 1 == 0 ? val.toInt().toString() : val.toStringAsFixed(2);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _limitCtrl.dispose();
    _usedCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    _submittedOnce = true;
    if (!_formKey.currentState!.validate() || _isSaving) return;
    setState(() => _isSaving = true);
    HapticFeedback.lightImpact();

    final garage = context.read<GarageProvider>();
    final name = _nameCtrl.text.trim();
    final limit = double.tryParse(_limitCtrl.text.trim()) ?? 0.0;
    final used = double.tryParse(_usedCtrl.text.trim()) ?? 0.0;

    bool ok;
    if (widget.existing == null) {
      ok = await garage.addFuelCard(
        cardName: name,
        cardLimit: limit,
        limitUsed: used,
        resetDayOfMonth: _resetDay,
        isPrimary: _isPrimary,
        allowOverlimit: _allowOverlimit,
      );
    } else {
      ok = await garage.updateFuelCard(
        widget.existing!.id,
        cardName: name,
        cardLimit: limit,
        limitUsed: used,
        resetDayOfMonth: _resetDay,
        isPrimary: _isPrimary,
        allowOverlimit: _allowOverlimit,
      );
    }

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (ok) {
      Navigator.pop(context);
      showCustomSnackBar(
        context,
        widget.existing == null ? 'Fuel card added!' : 'Fuel card updated!',
      );
    } else {
      showCustomSnackBar(
        context,
        garage.lastFuelCardError ?? 'Failed to save fuel card',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    const presetDays = [1, 5, 10, 15, 20, 28];
    final parsedLimit = double.tryParse(_limitCtrl.text.trim());
    final parsedUsed = double.tryParse(_usedCtrl.text.trim());
    final bool usedExceedsWithoutOverlimit = !_allowOverlimit &&
        parsedLimit != null &&
        parsedLimit > 0 &&
        parsedUsed != null &&
        parsedUsed > parsedLimit;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, bottomInset + 20),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: c.subtleBorder,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  widget.existing == null ? 'Add Fuel Card' : 'Edit Fuel Card',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),

                TextFormField(
                  controller: _nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Card Name *',
                    hintText: 'e.g. HPCL Card, BPCL Petro',
                    prefixIcon: Icon(PhosphorIconsRegular.creditCard, size: 18),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Card name is required' : null,
                ),
                const SizedBox(height: 12),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _limitCtrl,
                        onChanged: (_) => setState(() {}),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Monthly Limit (₹) *',
                          hintText: 'e.g. 5000',
                          errorMaxLines: 2,
                        ),
                        validator: (v) {
                          final val = double.tryParse((v ?? '').trim());
                          if (val == null || val <= 0) return 'Enter limit > 0';
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _usedCtrl,
                        onChanged: (_) => setState(() {}),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Already Used (₹)',
                          errorMaxLines: 2,
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return null;
                          final val = double.tryParse(v.trim());
                          if (val == null || val < 0) return 'Invalid amount';
                          final limit = double.tryParse(_limitCtrl.text.trim());
                          if (!_allowOverlimit &&
                              limit != null &&
                              limit > 0 &&
                              val > limit) {
                            return 'Exceeds limit';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                if (usedExceedsWithoutOverlimit) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Already Used exceeds Monthly Limit. Enable Allow Over-Limit below or reduce Already Used.',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: c.accentPrimary,
                    ),
                  ),
                ],
                const SizedBox(height: 14),

                Text(
                  'Monthly Auto-Reset Day',
                  style: TextStyle(fontSize: 12, color: c.textSecondary),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: presetDays.map((day) {
                    final sel = _resetDay == day;
                    return ChoiceChip(
                      label: Text(_ordinal(day), style: const TextStyle(fontSize: 12)),
                      selected: sel,
                      selectedColor: c.accentPrimary,
                      labelStyle: TextStyle(
                        color: sel ? Colors.white : c.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                      onSelected: (_) => setState(() => _resetDay = day),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int>(
                  value: _resetDay,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Exact Reset Day (1–31)',
                    prefixIcon: Icon(PhosphorIconsRegular.arrowsClockwise, size: 18),
                  ),
                  items: List.generate(31, (i) => i + 1)
                      .map(
                        (d) => DropdownMenuItem<int>(
                          value: d,
                          child: Text(
                            'Day $d (${_ordinal(d)} of each month)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _resetDay = val);
                  },
                ),
                const SizedBox(height: 6),
                Text(
                  'Days 29–31 automatically reset on the last day of shorter months.',
                  style: TextStyle(fontSize: 11, color: c.textMuted),
                ),
                const SizedBox(height: 8),

                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Set as Primary Card'),
                  subtitle: const Text(
                    'Displayed in Home Fuel Card Limit tile',
                    style: TextStyle(fontSize: 12),
                  ),
                  value: _isPrimary,
                  onChanged: (val) => setState(() => _isPrimary = val),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Allow Over-Limit'),
                  subtitle: Text(
                    'Permit spend beyond monthly limit and display negative balance',
                    style: TextStyle(fontSize: 12, color: c.textSecondary),
                  ),
                  value: _allowOverlimit,
                  onChanged: (val) {
                    setState(() => _allowOverlimit = val);
                    if (_submittedOnce) {
                      _formKey.currentState?.validate();
                    }
                  },
                ),
                const SizedBox(height: 14),

                if (widget.existing != null)
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isSaving
                              ? null
                              : () async {
                                  Navigator.pop(context);
                                  await FuelCardsView.confirmDeleteCard(
                                    context,
                                    widget.existing!,
                                  );
                                },
                          icon: Icon(PhosphorIconsRegular.trashSimple, size: 17, color: c.accentPrimary),
                          label: Text(
                            'Delete',
                            style: TextStyle(
                              color: c.accentPrimary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: c.accentPrimary.withOpacity(0.5)),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: _isSaving ? null : _submit,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: _isSaving
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Save Changes'),
                        ),
                      ),
                    ],
                  )
                else
                  ElevatedButton(
                    onPressed: _isSaving ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Save Fuel Card'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _ordinal(int d) {
    if (d >= 11 && d <= 13) return '${d}th';
    switch (d % 10) {
      case 1:
        return '${d}st';
      case 2:
        return '${d}nd';
      case 3:
        return '${d}rd';
      default:
        return '${d}th';
    }
  }
}
