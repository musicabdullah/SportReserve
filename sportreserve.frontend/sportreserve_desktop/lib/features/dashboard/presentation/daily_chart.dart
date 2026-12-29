import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../data/dashboard.dart';

/// Broj rezervacija po danu termina: jedan stubac za svaki dan perioda.
class DailyChart extends StatelessWidget {
  const DailyChart({super.key, required this.days});

  static const double _height = 280;

  // Mjesto za oznaku "28.12." s razmakom; kad ih ne stane koliko i dana, prikaže se svaka n-ta.
  static const double _dayLabelWidth = 56;
  static const double _countLabelWidth = 40;

  // Najviše ovoliko podjela ose, da brojevi ostanu cijeli i čitljivi.
  static const int _axisSteps = 4;

  static const double _barShare = 0.6;
  static const double _maxBarWidth = 32;

  final List<DailyCount> days;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final labelStyle = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: colors.textSecondary);
    final highest = days.map((day) => day.count).reduce(max);
    final step = max(1, (highest / _axisSteps).ceil());

    return SizedBox(
      height: _height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final dayWidth =
              (constraints.maxWidth - _countLabelWidth) / days.length;
          final labelStep = max(1, (_dayLabelWidth / dayWidth).ceil());
          return BarChart(
            BarChartData(
              minY: 0,
              maxY: (step * (highest / step).ceil()).toDouble(),
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: step.toDouble(),
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: colors.border, strokeWidth: 1),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: _countLabelWidth,
                    interval: step.toDouble(),
                    getTitlesWidget: (value, _) =>
                        Text('${value.toInt()}', style: labelStyle),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: AppSpacing.xl,
                    getTitlesWidget: (value, meta) {
                      final index = value.toInt();
                      return index % labelStep == 0
                          ? SideTitleWidget(
                              meta: meta,
                              child: Text(
                                _dayAndMonth(days[index].date),
                                style: labelStyle,
                              ),
                            )
                          : const SizedBox.shrink();
                    },
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipColor: (_) => colors.textPrimary,
                  getTooltipItem: (group, _, _, _) {
                    final day = days[group.x];
                    return BarTooltipItem(
                      '${DateFormatter.date(day.date)}\n'
                      'Rezervacije: ${day.count}',
                      TextStyle(color: colors.onPrimary),
                    );
                  },
                ),
              ),
              barGroups: [
                for (final (index, day) in days.indexed)
                  BarChartGroupData(
                    x: index,
                    barRods: [
                      BarChartRodData(
                        toY: day.count.toDouble(),
                        color: colors.primary,
                        width: min(dayWidth * _barShare, _maxBarWidth),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(AppSpacing.xs),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// `28.12.`: dan i mjesec iz `28.12.2026.`.
  static String _dayAndMonth(DateTime date) =>
      DateFormatter.date(date).substring(0, 6);
}
