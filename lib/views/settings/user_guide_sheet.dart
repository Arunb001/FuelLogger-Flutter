import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../../theme/app_theme.dart';

class UserGuideSheet extends StatelessWidget {
  const UserGuideSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const UserGuideSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: BoxDecoration(
        color: c.surfaceCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        border: Border(top: BorderSide(color: c.subtleBorder, width: 1)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 12, left: 20, right: 16, bottom: 8),
            child: Column(
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: c.subtleBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(
                      PhosphorIconsRegular.bookOpenText,
                      color: c.accentPrimary,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'User Guide & FAQs',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: c.textPrimary),
                          ),
                          Text(
                            'Fuel, service, trips, documents & reports guide',
                            style: TextStyle(fontSize: 12, color: c.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(PhosphorIconsRegular.xCircle, color: c.textSecondary, size: 22),
                      onPressed: () => Navigator.pop(context),
                      tooltip: 'Close',
                    ),
                  ],
                ),
              ],
            ),
          ),
          Divider(color: c.subtleBorder, height: 1),

          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                24 + MediaQuery.viewPaddingOf(context).bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSectionHeader(
                    context,
                    icon: PhosphorIconsRegular.gasPump,
                    iconColor: c.accentPrimary,
                    title: '1. Fuel Cycles (F vs. P)',
                  ),
                  const SizedBox(height: 8),
                  _buildGuideCard(
                    context,
                    title: 'Full Tank (F) — Real-World Mileage',
                    titleColor: c.textPrimary,
                    content:
                        '• Fill to the brim and enter your odometer reading in + Log → Fuel.\n'
                        '• Your newest fill displays In Tank until the next Full Tank (F) refill closes the run.\n'
                        '• Tadren pairs each closed full-tank interval to compute exact mileage (km/l) and cost per km.',
                  ),
                  const SizedBox(height: 10),
                  _buildGuideCard(
                    context,
                    title: 'Partial Fill (P) — Open Cycle Accumulation',
                    titleColor: c.costAmber,
                    content:
                        '• Use Partial (P) whenever you top up without filling to the brim (odometer is optional).\n'
                        '• Partial litres and costs roll automatically into the next Full Tank (F) cycle.\n'
                        '• Tap any card in Marks to inspect station, density, remarks, edit fields, or delete.',
                  ),
                  const SizedBox(height: 20),

                  _buildSectionHeader(
                    context,
                    icon: PhosphorIconsRegular.wrench,
                    iconColor: c.costAmber,
                    title: '2. Service Logs & Due Reminders',
                  ),
                  const SizedBox(height: 8),
                  _buildGuideCard(
                    context,
                    title: 'Maintenance Logs & km / Month Alerts',
                    titleColor: c.textPrimary,
                    content:
                        '• Record maintenance in + Log → Service with service name, center, odometer, and total cost.\n'
                        '• Set optional Next Due targets by distance (km) and/or duration (months).\n'
                        '• Tadren alerts you in Notifications and Insights when service is due soon or overdue.',
                  ),
                  const SizedBox(height: 20),

                  _buildSectionHeader(
                    context,
                    icon: PhosphorIconsRegular.mapTrifold,
                    iconColor: c.accentPrimary,
                    title: '3. Trips Cost Accounting',
                  ),
                  const SizedBox(height: 8),
                  _buildGuideCard(
                    context,
                    title: 'Route Builder & Strict 1-Trip Lock',
                    titleColor: c.textPrimary,
                    content:
                        '• Start a trip in + Log → Trips with Trip Name, Trip Date, Start Location, Start Odometer, and optional Round Trip.\n'
                        '• Append sequential stops (+ Location or 1-tap Return), categorized expenses (Parking, Food, Stay, Toll, Other), and Fuel or Service logs.\n'
                        '• Equal Cost Split: In History → Trip, split Whole Trip or Selected Items equally across 2–99 people and copy a share summary.\n'
                        '• Each Fuel or Service log can link to only 1 trip so spend is never double-counted.',
                  ),
                  const SizedBox(height: 10),
                  _buildGuideCard(
                    context,
                    title: 'Used Fuel Cost vs. Pump Spend',
                    titleColor: c.costAmber,
                    content:
                        '• Closing a trip with End Odometer computes Trip Distance = End Odo − Start Odo.\n'
                        '• Exact Closed-Run Overlap: Uses linked full-tank run ₹/km across overlapping odometer km — unused tank remainder is excluded.\n'
                        '• Open Tank Estimate & Override: Open runs use an estimated cost/km (auto-updated when the run closes), or set a manual Used Fuel Override anytime.',
                  ),
                  const SizedBox(height: 20),

                  _buildSectionHeader(
                    context,
                    icon: PhosphorIconsRegular.shieldCheck,
                    iconColor: c.accentPrimary,
                    title: '4. Utilities Glovebox & Compliance',
                  ),
                  const SizedBox(height: 8),
                  _buildGuideCard(
                    context,
                    title: 'Commercial & Vehicle Document Alerts',
                    titleColor: c.textPrimary,
                    content:
                        '• Road Tax (Commercial): Tracks validity dates with a 30-day expiry warning.\n'
                        '• Permits (Commercial): Tracks multiple route/trip permits with dynamic alerting (<15d short permits alert 5 days prior; ≥15d permits alert 15 days prior).\n'
                        '• Insurance Policies: Sorted by soonest expiry with a lowest-days-left banner (15-day alert).\n'
                        '• Vehicle FC (30d), PUC (15d) & Driving Licences (30d): Track renewals with clear days Left badges.',
                  ),
                  const SizedBox(height: 20),

                  _buildSectionHeader(
                    context,
                    icon: PhosphorIconsRegular.creditCard,
                    iconColor: c.costAmber,
                    title: '5. Fuel Cards & Over-Limit Tracking',
                  ),
                  const SizedBox(height: 8),
                  _buildGuideCard(
                    context,
                    title: 'Monthly Resets & Allow Over-Limit Toggle',
                    titleColor: c.textPrimary,
                    content:
                        '• Set monthly limits and custom auto-reset days (1–31; days 29–31 adjust automatically in shorter months).\n'
                        '• Link a card in + Log → Fuel to track spend automatically; set a Primary card for the Home gauge.\n'
                        '• Allow Over-Limit: Toggle on per card to permit spending past the limit and show negative balances (e.g. -₹450) in Signal Red; leave off to prevent over-limit entries.',
                  ),
                  const SizedBox(height: 20),

                  _buildSectionHeader(
                    context,
                    icon: PhosphorIconsRegular.filePdf,
                    iconColor: c.accentPrimary,
                    title: '6. Reports & CSV Import/Export',
                  ),
                  const SizedBox(height: 8),
                  _buildGuideCard(
                    context,
                    title: 'PDF & CSV Across Fuel, Service & Trips',
                    titleColor: c.textPrimary,
                    content:
                        '• In Utilities → Reports & Data Backup, pick This Month, Last Month, or a custom From – To range.\n'
                        '• Combine any mix of Fuel, Service, and Trips to preview live matched counts.\n'
                        '• Export printable A4 PDF reports (with Trips KPIs & route breakdown) or multi-section CSV sheets, plus bulk CSV fuel import (Append or Full Replace).',
                  ),
                  const SizedBox(height: 20),

                  _buildSectionHeader(
                    context,
                    icon: PhosphorIconsRegular.globe,
                    iconColor: c.costAmber,
                    title: '7. Cloud Sync, Themes & Gesture Refresh',
                  ),
                  const SizedBox(height: 8),
                  _buildGuideCard(
                    context,
                    title: 'Light, Dark, Black Mode & Tachometer PTR',
                    titleColor: c.textPrimary,
                    content:
                        '• Themes: Switch between Light, Dark (Soft Dark Slate), or System in Settings, and toggle Black Mode for pure #000000 OLED surfaces.\n'
                        '• Tachometer Pull-to-Refresh: Pull down on Home, Marks, Insights, or Utilities to sync fresh data with the Signal-Red tachometer.\n'
                        '• Cloud Sync & Offline Cache: Vehicles, logs, trips, fuel cards, and glovebox records load instantly from cache and sync securely across devices.',
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(
    BuildContext context, {
    required IconData icon,
    required Color iconColor,
    required String title,
  }) {
    final c = context.appColors;
    return Row(
      children: [
        Icon(icon, color: iconColor, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: c.textPrimary),
          ),
        ),
      ],
    );
  }

  Widget _buildGuideCard(
    BuildContext context, {
    required String title,
    required Color titleColor,
    required String content,
  }) {
    final c = context.appColors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: c.cardBoxBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: titleColor),
          ),
          const SizedBox(height: 6),
          Text(
            content,
            style: TextStyle(fontSize: 12, color: c.textSecondary, height: 1.45),
          ),
        ],
      ),
    );
  }
}
