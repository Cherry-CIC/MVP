import 'package:cherry_mvp/core/config/app_strings.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

class DonationChartEntry {
  final String id;
  final String label;
  final double amount;
  final Color color;

  const DonationChartEntry({
    required this.id,
    required this.label,
    required this.amount,
    required this.color,
  });
}

class DonationChart extends StatelessWidget {
  final double totalAmount;
  final Map<String, double> donations;
  final Map<String, Color> colors;
  final List<DonationChartEntry>? entries;
  final String? title;
  final String? subtitle;
  final bool showSubtitle;

  const DonationChart({
    super.key,
    required this.totalAmount,
    this.donations = const {},
    this.colors = const {},
    this.entries,
    this.title,
    this.subtitle,
    this.showSubtitle = true,
  });

  List<DonationChartEntry> _resolvedEntries(Color fallbackColor) {
    final explicitEntries = entries;
    if (explicitEntries != null) {
      return explicitEntries;
    }
    return donations.entries
        .map(
          (entry) => DonationChartEntry(
            id: entry.key,
            label: entry.key,
            amount: entry.value,
            color: colors[entry.key] ?? fallbackColor,
          ),
        )
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final fallbackColor = Theme.of(context).colorScheme.onSurfaceVariant;
    final resolvedEntries = _resolvedEntries(fallbackColor);
    final effectiveSubtitle =
        showSubtitle ? (subtitle ?? AppStrings.profileGenerosityChangesLives) : null;

    final sections = resolvedEntries
        .map(
          (entry) => PieChartSectionData(
            color: entry.color,
            value: entry.amount,
            title: '',
            radius: 15,
          ),
        )
        .toList(growable: false);

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(title ?? AppStrings.profileYourDonationImpact),
          titleTextStyle: Theme.of(context).textTheme.titleLarge,
          subtitle: effectiveSubtitle != null ? Text(effectiveSubtitle) : null,
          subtitleTextStyle: Theme.of(context).textTheme.bodySmall,
          textColor: fallbackColor,
        ),
        const SizedBox(height: 32),
        Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              height: 180,
              child: PieChart(
                PieChartData(
                  sections: sections,
                  centerSpaceRadius: 90,
                  sectionsSpace: 3,
                ),
              ),
            ),
            Column(
              children: [
                Text(
                  AppStrings.profileUserDonationTotal,
                  style: TextStyle(color: fallbackColor),
                ),
                Text(
                  '£${totalAmount.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: fallbackColor,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 32),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 16,
          runSpacing: 8,
          children: resolvedEntries
              .map(
                (entry) => LegendItem(
                  '${entry.label} £${entry.amount.toStringAsFixed(2)}',
                  entry.color,
                ),
              )
              .toList(growable: false),
        ),
      ],
    );
  }
}

class LegendItem extends StatelessWidget {
  final String label;
  final Color color;

  const LegendItem(this.label, this.color, {super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
          ),
          width: 12,
          height: 12,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w400,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 14,
            ),
          ),
        ),
      ],
    );
  }
}
