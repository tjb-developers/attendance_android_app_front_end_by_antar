import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../shared/widgets/portal_widgets.dart';

class ReportPeriod extends StatelessWidget {
  const ReportPeriod({
    super.key,
    required this.period,
    required this.onPick,
    required this.hours,
    required this.secondary,
    required this.value,
  });
  final String period, hours, secondary, value;
  final VoidCallback onPick;
  @override
  Widget build(BuildContext context) => PortalCard(
    gradient: portalGradient,
    border: Colors.transparent,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: onPick,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                const Icon(
                  Icons.date_range_outlined,
                  color: Colors.white,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    period,
                    style: portalType(
                      14,
                      color: Colors.white,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
                const Icon(Icons.expand_more, color: Colors.white),
              ],
            ),
          ),
        ),
        const Divider(height: 26, color: Colors.white24),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final pair in [('Working hours', hours), (secondary, value)])
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pair.$1,
                      style: portalType(12, color: const Color(0xffcfe2ec)),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      pair.$2,
                      style: portalType(
                        23,
                        color: Colors.white,
                        weight: FontWeight.w700,
                        figures: true,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

class ReportFigures extends StatelessWidget {
  const ReportFigures(this.title, this.rows, {super.key});
  final String title;
  final List<(String, String)> rows;
  @override
  Widget build(BuildContext context) => PortalCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PortalHeading(title, icon: Icons.analytics_outlined),
        const SizedBox(height: 6),
        for (final row in rows) ...[
          const Divider(height: 18, color: portalLine),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: Text(row.$1, style: portalType(13, color: portalMuted)),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    row.$2,
                    textAlign: TextAlign.end,
                    style: portalType(13, weight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    ),
  );
}

class HoursChart extends StatelessWidget {
  const HoursChart(this.title, this.points, {super.key, required this.year});
  final String title;
  final List<(String, double)> points;
  final bool year;
  @override
  Widget build(BuildContext context) {
    final step = year ? 50.0 : 4.0;
    final peak = points.fold<double>(0, (m, p) => math.max(m, p.$2));
    final maxY = math.max(step * 2, (peak / step).ceil() * step);
    return PortalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PortalHeading(title, icon: Icons.bar_chart),
          const SizedBox(height: 20),
          SizedBox(
            height: 158,
            child: BarChart(
              BarChartData(
                maxY: maxY,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: maxY / 2,
                  getDrawingHorizontalLine: (_) =>
                      const FlLine(color: portalLine, strokeWidth: 1),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: maxY / 2,
                      reservedSize: 34,
                      getTitlesWidget: (v, m) => Text(
                        '${v.round()}h',
                        style: portalType(9, color: portalMuted),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      reservedSize: 20,
                      getTitlesWidget: (v, m) {
                        final i = v.toInt();
                        if (i < 0 ||
                            i >= points.length ||
                            (year ? i.isOdd : i % 5 != 0))
                          return const SizedBox.shrink();
                        return Text(
                          points[i].$1,
                          style: portalType(9, color: portalMuted),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < points.length; i++)
                    BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: points[i].$2,
                          width: year ? 10 : 5,
                          color: portalTeal,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(3),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
