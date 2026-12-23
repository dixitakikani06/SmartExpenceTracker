import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_colors.dart';

/// One slice of the donut.
class DonutSlice {
  const DonutSlice(this.value, this.color);
  final double value;
  final Color color;
}

/// Ring chart with small gaps between slices and an optional label in the middle.
class DonutChart extends StatelessWidget {
  const DonutChart({super.key, required this.slices, this.size = 124, this.center});
  final List<DonutSlice> slices;
  final double size;
  final Widget? center;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _DonutPainter(slices),
          child: center == null ? null : Center(child: center),
        ),
      );
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.slices);
  final List<DonutSlice> slices;

  @override
  void paint(Canvas canvas, Size size) {
    final total = slices.fold<double>(0, (s, e) => s + e.value);
    final stroke = size.width * 0.15;
    final rect = Offset(stroke / 2, stroke / 2) & Size(size.width - stroke, size.height - stroke);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    if (total <= 0) {
      canvas.drawArc(rect, 0, math.pi * 2, false, paint..color = AppColors.border);
      return;
    }
    const gap = 0.05;
    var start = -math.pi / 2;
    for (final s in slices) {
      final sweep = s.value / total * math.pi * 2;
      final visible = slices.length == 1 ? sweep : math.max(0.0, sweep - gap);
      if (visible > 0) canvas.drawArc(rect, start + (sweep - visible) / 2, visible, false, paint..color = s.color);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => old.slices != slices;
}

/// One bar per day of the month. The tallest day and [highlight] are darker.
class DailyBars extends StatelessWidget {
  const DailyBars({super.key, required this.values, this.highlight, this.height = 110});
  final List<double> values;
  final int? highlight;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _BarsPainter(values, highlight)),
      );
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.values, this.highlight);
  final List<double> values;
  final int? highlight;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final maxV = values.reduce(math.max);
    final slot = size.width / values.length;
    final barW = math.min(10.0, slot * 0.62);
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      final h = maxV <= 0 ? 4.0 : math.max(4.0, v / maxV * size.height);
      final x = i * slot + (slot - barW) / 2;
      final color = i == highlight
          ? AppColors.primary
          : (maxV > 0 && v >= maxV * 0.8)
              ? AppColors.primary.withValues(alpha: 0.55)
              : AppColors.mint.withValues(alpha: v > 0 ? 0.65 : 0.25);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x, size.height - h, barW, h),
          topLeft: Radius.circular(barW / 2),
          topRight: Radius.circular(barW / 2),
          bottomLeft: const Radius.circular(1),
          bottomRight: const Radius.circular(1),
        ),
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.values != values || old.highlight != highlight;
}

/// Spent vs received for a few months, as pairs of bars with month labels.
class TrendBars extends StatelessWidget {
  const TrendBars({super.key, required this.months, this.height = 110});

  /// (label, spent, received), oldest first. The last one is the current month.
  final List<(String, double, double)> months;
  final double height;

  @override
  Widget build(BuildContext context) {
    final maxV = months.fold<double>(0, (m, e) => math.max(m, math.max(e.$2, e.$3)));
    double h(double v) => maxV <= 0 ? 4 : math.max(4, v / maxV * height);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 0; i < months.length; i++)
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: height,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _bar(h(months[i].$2), AppColors.primary.withValues(alpha: i == months.length - 1 ? 1 : 0.45)),
                    const SizedBox(width: 3),
                    _bar(h(months[i].$3), AppColors.mint.withValues(alpha: 0.8)),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                months[i].$1,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: i == months.length - 1 ? FontWeight.w700 : FontWeight.w500,
                  color: i == months.length - 1 ? AppColors.textPrimary : AppColors.textSecondary,
                ),
              ),
            ],
          ),
      ],
    );
  }

  static Widget _bar(double height, Color color) => Container(
        width: 10,
        height: height,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
      );
}

/// A small coloured key: "■ Spent".
class ChartLegend extends StatelessWidget {
  const ChartLegend(this.label, this.color, {super.key, this.round = false});
  final String label;
  final Color color;
  final bool round;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color,
              shape: round ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: round ? null : BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.textSecondary),
          ),
        ],
      );
}
